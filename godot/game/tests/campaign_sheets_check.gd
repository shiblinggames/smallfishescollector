extends SceneTree
## THE CAMPAIGN'S STOPS AND THE RAID'S READY SCREEN, PRESSED (Godot port):
## every kind of stop opened locked, open and done, and its button pressed the
## way a captain presses it. The rules themselves are tests/campaign_check.gd's.
##
##   godot --headless --path godot/game -s tests/campaign_sheets_check.gd

var bad: int = 0
var sea: Sea
var p: Dictionary


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://campaign_sheets_check"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	sea = main.get_child(main.get_child_count() - 1)
	p = sea.session.profile()
	p["doubloons"] = 5000000.0
	p["expedition_xp"] = 3000000.0
	p["ship_tier"] = 6.0
	# Every stop opens in every state, and says something on both sides.
	for n: Dictionary in Campaign.nodes():
		if n["type"] in ["story", "skirmish"]:
			continue
		for st: String in ["locked", "available", "cleared"]:
			NodeSheet._intro_seen[n["id"]] = true
			if n["type"] == "berth" and st != "locked":
				continue
			sea._campaign.status[n["id"]] = st
			var ns: NodeSheet = await _open(n["id"])
			check(ns._right != null and ns._right.find_children("", "TextureRect", true, false).any(func(t: Node) -> bool: return (t as TextureRect).texture != null), "%s, %s, shows a picture" % [n["id"], st])
			check(_says(ns, str(n["label"])), "%s, %s, says its name" % [n["id"], st])
			await _shut(ns)

	# ── Each kind, pressed ──
	_upto("syndicate")
	var s: NodeSheet = await _open("bilge_milestone")
	var purse: float = p["doubloons"]
	await _press(s, "Pay them")
	check(_done("bilge_milestone") and p["doubloons"] == purse - 1000.0, "the toll is paid")
	await _gone(s)
	s = await _open("quartermaster")
	await _press(s, "Navigator's Compass")
	await _press(s, "Take it")
	check(not _done("quartermaster"), "a cache only asks first")
	await _press(s, "Not yet")
	await _press(s, "Take it")
	await _press(s, "Take the Navigator's Compass")
	check(_done("quartermaster") and Js.list(p["raid_items"]).has("navigators_compass") and not Js.list(p["raid_items"]).has("quartermasters_anchor"), "one of the cache's two is taken")
	await _gone(s)
	s = await _open("quartermaster")
	check(_says(s, "What you took") and _says(s, "Navigator's Compass"), "and the stop remembers which")
	await _shut(s)
	_upto("chapter_1_close")
	s = await _open("chapter_1_class")
	await _press(s, "Ironside")
	await _press(s, "Choose Ironside")
	await _press(s, "Sail as the Ironside")
	check(_done("chapter_1_class") and Js.obj(p["ship_classes"]).values().has("ironside"), "a class is chosen")
	await _gone(s)
	_upto("last_cache")
	s = await _open("cartographer_reveal")
	await _press(s, "Take the navigator's logs")
	await _press(s, "Make this call")
	_button(s, "", "Sack the hold").pressed.emit()
	await _wait()
	check(not _done("cartographer_reveal") and _has(s, "Make this call"), "picking another takes the question back")
	_button(s, "", "Take the navigator's logs").pressed.emit()
	await _wait()
	await _press(s, "Make this call")
	await _tag(s, "Take the navigator's logs")
	check(_done("cartographer_reveal"), "the call is made")
	await _gone(s)
	_upto("gullet_cipher")
	s = await _open("gullet_bones")
	await _press(s, "Pull the manifests")
	await _press(s, "Throw the bones")
	check(_done("gullet_bones") and s.find_children("", "Control", true, false).any(func(n: Node) -> bool: return n is NodeSheet.DiceFace), "the bones are thrown")
	for f: int in 2000:
		if not _button(s, "Sail on").disabled:
			break
		await process_frame
	check(_says(s, "for your Navigation makes"), "and the throw is added up")
	await _press(s, "Sail on")
	await _gone(s)
	_upto("coffers_heading")
	s = await _open("coffers_fork")
	await _press(s, "Pay 10,000")
	check(_done("coffers_fork"), "the gate is paid")
	await _gone(s)
	_upto("throne_locks")
	s = await _open("blockade_muster")
	check(_says(s, "Kat shakes her head") and not _has(s, "Muster the crew"), "a short crew does not pass")
	await _shut(s)
	_upto("the_long_quiet")
	s = await _open("spoils_of_the_hand")
	await _press(s, "The Sixth Mount")
	await _press(s, "Take it")
	await _press(s, "Take The Sixth Mount")
	check(p.get("finn_spoil_free") == "nav", "the first spoil is free")
	await _shut(s)
	s = await _open("spoils_of_the_hand")
	purse = p["doubloons"]
	if sea._campaign.status["spoils_of_the_hand"] != "cleared":
		await _press(s, "The Deep Reel")
		await _press(s, "Buy it for")
		check(p.get("finn_spoil_paid") == "fishing" and p["doubloons"] < purse, "the other has a price")
	await _shut(s)
	_upto(str(Campaign.node("smugglers_chart")["requiresNode"]))
	s = await _open("smugglers_chart")
	await _press(s, "Crack it")
	var bd: Array = s.get_children().filter(func(n: Node) -> bool: return n is PuzzleBoard)
	check(bd.size() == 1 and not s._field.visible, "the board has the screen to itself")
	(bd[0] as PuzzleBoard).finished.emit(false)
	await _wait()
	check(s._field.visible and not _done("smugglers_chart"), "put down, the stop is back")
	await _shut(s)

	# ── A raid, and its ready screen ──
	_upto("chapter_1_class")
	s = await _open("pete")
	check(_says(s, "Barnacle Pete") and _says(s, "Reef Raider") and _says(s, "Corsair Cannon"), "a raid shows its boss, who sails with him and the crate")
	await _press(s, "Corsair Cannon")
	check(_says(s, "Boss damage") and _says(s, "Gunwharf") and _has(s, "Back to Barnacle Pete"), "a drop pressed says what it does")
	await _press(s, "Finndicate Hull")
	check(_says(s, "Paint for your ship"), "and a hull says it is only paint")
	await _press(s, "Back to Barnacle Pete")
	check(not _says(s, "Paint for your ship") and _has(s, "Take them on again"), "and back to the boss")
	await _press(s, "Take them on again")
	await _gone(s)
	var rs: ReadyScreen = _find("ReadyScreen")
	check(rs != null and _says(rs, "Barnacle Pete") and _says(rs, "%"), "the ready screen opens on his boss and the odds")
	await _press(rs, "Corsair's Prime Cannon")
	check(_says(rs, "20%") and _says(rs, "Boss damage") and _has(rs, "Sail"), "a drop on the ready screen says what it does, Sail still there")
	check(rs._step_back() and _says(rs, "Barnacle Pete") and not _says(rs, "Boss damage"), "Esc puts it away, not the screen")
	for raid_id: String in Rules.data()["raids"]:
		for o: Dictionary in Js.list(Rules.data()["raids"][raid_id].get("loot")):
			if NodeSheet.loot(str(o["id"]))[0] != null:
				check(SideMenu.prize_tip(str(o["id"])).split("\n")[-1].length() > 8, "%s says what it does" % o["id"])
	check(_button(rs, "", "Co-op").disabled, "Co-op waits for a second captain")
	rs.close()
	await _until(func() -> bool: return _find("ReadyScreen") == null)
	check(sea.stage == null and _find("ReadyScreen") == null, "and leaves the sea as it was")
	# In a line of two: Anna calls, Ben is not ready yet.
	var rt: RaidTable = RaidTable.new()
	root.add_child(rt)
	var card: Dictionary = RaidTable.card_of(sea.session, "corsairs_reckoning")
	var mem: Array = [{ "key": "a", "name": "Anna", "ready": true, "card": card }, { "key": "b", "name": "Ben", "ready": false, "card": card }]
	var st0: Dictionary = { "phase": "muster", "seq": 1.0, "raidId": "corsairs_reckoning", "nodeId": "pete", "by": "a", "tier": "coop", "members": mem, "crew": [{ "key": "c", "name": "Cal", "can": "", "state": "" }], "tiers": RaidTable.tiers_open(mem) }
	rt._state(st0)
	rs = ReadyScreen.new()
	rs.sea = sea
	rs.table = rt
	rs.my_key = "a"
	sea._hud_layer.add_child(rs)
	await _wait()
	check(_says(rs, "Waiting on Ben") and _button(rs, "Sail").disabled and _has(rs, "Disband"), "the caller waits on whoever is not ready")
	check(_says(rs, "Cal") and _has(rs, "Invite"), "a crewmate on the water can be asked")
	var st1: Dictionary = st0.duplicate(true)
	st1["members"][1]["ready"] = true
	st1["seq"] = 2.0
	rt._state(st1)
	await _wait()
	check(not _button(rs, "Sail").disabled, "all ready, and she can sail")
	var st2: Dictionary = st1.duplicate(true)
	st2["seq"] = 3.0
	st2["count"] = { "n": 1.0, "secs": 3.0 }
	st2["left"] = 3.0
	rt._state(st2)
	await _wait()
	check(not _has(rs, "Sail") and _has(rs, "Disband"), "the count stands where the button was, with the way out open")
	rt._state({ "phase": "done", "seq": 4.0, "result": "called off" })
	var id: int = rs.get_instance_id()
	await _until(func() -> bool: return not is_instance_id_valid(id))
	check(not is_instance_id_valid(id), "called off, it closes")
	print("campaign sheets ok" if bad == 0 else "campaign sheets: %d FAILED" % bad)
	main.queue_free()
	rt.queue_free()
	await _wait(3)
	quit(1 if bad > 0 else 0)


## Every stop up to and with this one behind her.
func _upto(id: String) -> void:
	var db: CaptainStore = sea.session.store
	var cl: Array = []
	db.save["raidClears"] = []
	for n: Dictionary in Campaign.nodes():
		if n["type"] == "raid":
			db.add_clear(sea.session.uid, str(n["raidId"]), 200000.0)
		elif n["type"] == "skirmish":
			p["has_completed_practice_raid"] = true
		else:
			cl.append(n["id"])
		if n["id"] == id:
			break
	p["raid_node_progress"] = { "cleared": cl, "choices": Js.obj(Js.obj(p.get("raid_node_progress")).get("choices")) }
	sea._campaign.refresh()


func _done(id: String) -> bool:
	return Js.list(Js.obj(p.get("raid_node_progress")).get("cleared")).has(id)


func _find(what: String) -> Node:
	for n: Node in sea._hud_layer.get_children():
		if (n is ReadyScreen if what == "ReadyScreen" else n is NodeSheet) and not Motion.closing(n as Control):
			return n
	return null


func _open(id: String) -> NodeSheet:
	NodeSheet._intro_seen[id] = true
	var ns: NodeSheet = NodeSheet.new()
	ns.sea = sea
	ns.node_id = id
	sea._hud_layer.add_child(ns)
	for f: int in 600:
		if ns._field != null:
			break
		await process_frame
	await _wait(2)
	return ns


func _shut(ns: NodeSheet) -> void:
	ns.queue_free()
	await _wait(2)


func _gone(ns: Variant) -> void:
	for f: int in 1200:
		if not is_instance_valid(ns):
			return
		await process_frame
	check(false, "the sheet closes behind it")


## The first button that begins with this, or a list's row whose name is `row`.
func _button(menu: Node, words: String, row: String = "") -> Button:
	for n: Node in menu.find_children("", "Button", true, false):
		if row != "" and n is Side.Row and n.find_children("", "Label", true, false).any(func(l: Node) -> bool: return (l as Label).text == row):
			return n
		if row == "" and (n as Button).text.begins_with(words):
			return n
	return null


func _tag(menu: Node, words: String) -> void:
	var b: Button = _button(menu, words)
	check(b != null, "there is a \"%s\" button" % words)
	if b != null:
		b.pressed.emit()
	await _wait()


## Until this is so, or ten seconds have gone.
func _until(done: Callable, ms: int = 10000) -> void:
	var end: int = Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end and not done.call():
		await process_frame


func _has(menu: Node, words: String) -> bool:
	return menu.find_children("", "Button", true, false).any(func(b: Node) -> bool: return (b as Button).text.begins_with(words))


func _wait(n: int = 4) -> void:
	for f: int in n:
		await process_frame


## Press the first button that says this (its own words, or a label on it);
## the words must start with it.
func _press(menu: Node, words: String) -> void:
	for n: Node in menu.find_children("", "Button", true, false):
		var b: Button = n
		var hit: bool = b.text.begins_with(words)
		for l: Node in b.find_children("", "Label", true, false):
			hit = hit or (l as Label).text.begins_with(words)
		if hit:
			check(not b.disabled, "\"%s\" can be pressed" % words)
			b.pressed.emit()
			await _wait()
			return
	check(false, "there is a \"%s\" to press" % words)


func _says(menu: Node, words: String) -> bool:
	for l: Node in menu.find_children("", "Label", true, false):
		if (l as Label).text.contains(words):
			return true
	return menu.find_children("", "Button", true, false).any(func(b: Node) -> bool: return (b as Button).text.contains(words))
