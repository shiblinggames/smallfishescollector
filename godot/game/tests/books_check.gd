extends SceneTree
## THE THREE BOOKS (2026-12-28): the Fishing Guide, the Journal and the
## Captain's Log in the side menu. Every tab opens, every row can be picked,
## nothing not yet open is named, and what is spent is spent.
##   godot --headless --path game -s tests/books_check.gd

var bad: int = 0
var p: Dictionary


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://books_check"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var s: Session = (main.get_child(main.get_child_count() - 1) as Sea).session
	p = s.profile()
	p["username"] = "Anna"
	p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[18])
	await _guide(s)
	await _journal(s)
	await _log(s)
	print("  books check: ok" if bad == 0 else "  books check: %d FAILED" % bad)
	quit(0 if bad == 0 else 1)


func _wait() -> void:
	for f: int in 3:
		await process_frame


func _says(n: Node, t: String) -> bool:
	return n.find_children("", "Label", true, false).any(func(l: Node) -> bool: return (l as Label).text.contains(t))


func _bar(n: Node, what: String) -> Variant:
	for c: Node in n.find_children("", "Control", true, false):
		if c is Side.Climb and (c as Side.Climb).what == what:
			return [(c as Side.Climb).have, (c as Side.Climb).want]
	return null


func _guide(s: Session) -> void:
	var g: LevelsSheet = LevelsSheet.new()
	g.session = s
	root.add_child(g)
	await _wait()
	check(g._picks["levels"] == 20 and _bar(g, "Fishing") == [19.0, 20.0], "the guide opens at the next level")
	for n: int in range(2, 101):
		for l: Array in LevelUp.level_lines(n):
			check(LevelsSheet.art_of(l) != null, "a picture for level %d: %s" % [n, l[1]])
	g._choose(2)
	await _wait()
	check(_says(g, "Yours."), "a level passed is yours")
	g._tab = "skills"
	for sk: Dictionary in Rules.skills():
		g._choose(str(sk["id"]))
		check(_says(g, str(sk["text"])), "%s says what it does" % sk["name"])
	g._tab = "renown"
	g._paint()
	check(_bar(g, "Opens at Fishing") == [19.0, 100.0], "Renown waits for level 100")
	p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[99]) + 400000.0
	p["doubloons"] = Renown.RESPEC_COST
	g._paint()
	await _wait()
	var had: int = int(_words(g, "points to spend"))
	check(had >= 3, "the points to spend are counted")
	_step(g, "more/bounty").pressed.emit()
	_step(g, "more/bounty").pressed.emit()
	_step(g, "more/wisdom").pressed.emit()
	await _wait()
	check(int(_words(g, "to spend")) == had - 3 and _says(g, "+3%"), "points put in count down, and the gain goes up")
	_step(g, "less/wisdom").pressed.emit()
	await _wait()
	check(int(_words(g, "to spend")) == had - 2, "a pencilled point comes back out")
	check(Js.obj(p.get("fishing_renown_alloc")).is_empty(), "nothing is spent until it is kept")
	_tag(g, "Undo").pressed.emit()
	await _wait()
	check(int(_words(g, "to spend")) == had, "undo gives them all back")
	_step(g, "more/bounty").pressed.emit()
	await _wait()
	_tag(g, "Keep this point").pressed.emit()
	await _wait()
	check(Js.num(Js.obj(p.get("fishing_renown_alloc")).get("bounty")) == 1.0, "a point is kept")
	check(_step(g, "less/bounty").disabled, "a kept point needs a token")
	check(Renown.commit(s.store, s.uid, "fishing", { "bounty": 99.0 }).has("error"), "no more than there are")
	g._act("buyRenownRespec", [])
	await _wait()
	g._act("respecRenown", ["fishing"])
	await _wait()
	check(Js.num(Js.obj(p.get("fishing_renown_alloc")).get("bounty")) == 0.0 and Js.num(p.get("doubloons")) == 0.0, "and taken back for a token")
	g._tab = "achievements"
	for d: Dictionary in Achievements.defs().slice(0, 12):
		g._choose(str(d["id"]))
		check(_says(g, str(d["description"])), "%s says what it is for" % d["name"])
	g._earned = true
	g._paint()
	g.close()
	p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[18])
	await _wait()


func _step(g: Node, key: String) -> Button:
	for b: Node in g.find_children("", "Button", true, false):
		if b.get_meta("key", "") == key:
			return b
	return null


func _tag(g: Node, t: String) -> Button:
	for b: Node in g.find_children("", "Button", true, false):
		if (b as Button).text == t:
			return b
	return null


## The figure standing before these words.
func _words(g: Node, t: String) -> String:
	for l: Node in g.find_children("", "Label", true, false):
		if (l as Label).text.ends_with(t):
			return (l.get_parent().get_child(l.get_index() - 1) as Label).text
	return ""


func _journal(s: Session) -> void:
	var j: Journal = Journal.new()
	j.session = s
	root.add_child(j)
	await _wait()
	for ch: Dictionary in Finn.chapters():
		j._choose(str(ch["id"]))
		await _wait()
		var open: bool = 19 >= int(ch["minLevel"])
		check(_says(j, str(ch["title"])) == open, "Chapter %s is named only when open" % ch["romanNumeral"])
		check(open or _bar(j, "Fishing") == [19.0, float(ch["minLevel"])], "a chapter not open shows how far")
	Folk._ensure(s.store, "meg")
	Folk._row(s.store, "meg")["points"] = 6.0
	j._tab = "people"
	for f: Dictionary in Folk.roster():
		j._choose(str(f["id"]))
		await _wait()
		check(_says(j, str(f["short"])) == (f["id"] == "meg"), "%s is named only when met" % f["id"])
	j.close()
	await _wait()


func _log(s: Session) -> void:
	p["raid_node_progress"] = { "cleared": Campaign.nodes().slice(0, 5).map(func(n: Dictionary) -> String: return n["id"]) }
	var l: CaptainsLog = CaptainsLog.new()
	l.store = s.store
	l.uid = s.uid
	root.add_child(l)
	await _wait()
	check(_bar(l, "Fishing") == [19.0, 100.0] and _says(l, "Anna"), "the captain is there")
	l._tab = "story"
	l._paint()
	var st: Dictionary = Journey.story(s.store, s.uid)
	check((st["done"] as Array).size() > 0 and _bar(l, "The Finndicate")[0] == float((st["done"] as Array).size()), "the stops cleared are counted")
	for d: Dictionary in st["done"]:
		l._choose(str(d["id"]))
		check(NodeSheet.face_of(d["node"]) != null and (str(d["text"]) == "" or _says(l, str(d["text"]))), "%s is told" % d["label"])
	l._tab = "journey"
	for g: Dictionary in Journey.groups(s.store, s.uid):
		l._group = ""
		l._choose(str(g["title"]))
		check(_bar(l, "Goals met") != null, "%s is counted" % g["title"])
		l._group = str(g["title"])
		l._paint()
		check(_says(l, str(CaptainsLog._nearest(g["goals"])[0]["desc"])), "%s opens at the nearest goal" % g["title"])
	check(l._step_back() and l._group == "" and not l._step_back(), "Esc goes back one step first")
	l.close()
	var o: CaptainsLog = CaptainsLog.new()
	o.own = false
	o.store = s.store
	o.uid = s.uid
	root.add_child(o)
	await _wait()
	check(o._tabs().is_empty() and _says(o, "Anna's papers"), "a crewmate's papers are the one page")
	o.close()
	await _wait()
