extends SceneTree
## THE BOUNTY BOARD, THE TRAWL HARBOR AND THE VOYAGE BOARD, PRESSED (Godot
## port): each opened shut, open and done, an order claimed and swapped, a
## milestone collected, a hand sent and their haul brought in, a crew seated,
## sent off and heard out, the way a captain presses them. The rules are
## tests/bounty_check.gd's, trawl_check.gd's and voyage_check.gd's.
##
##   godot --headless --path godot/game -s tests/port_boards_check.gd

var bad: int = 0
var s: Session
var p: Dictionary


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://port_boards_check"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	s = sea.session
	p = s.profile()
	await _bounties()
	await _trawls()
	# The sea stands still from here: water charted under a drifting boat pays
	# Navigation XP on a timer, and it once landed in the middle of this.
	sea.process_mode = Node.PROCESS_MODE_DISABLED
	await _wait(8)
	await _voyages()
	print("port boards ok" if bad == 0 else "port boards: %d wrong" % bad)
	quit(0 if bad == 0 else 1)


func _bounties() -> void:
	for o: Dictionary in Bounties.data()["bounties"] + Bounties.CREW_ORDERS:
		check(BountyBoard.art_of(str(o["id"])) != null, "a picture for %s" % o["id"])
	for r: Dictionary in Bounties.data()["ranks"]:
		check(BountyBoard._medal(r) != null, "a medal for %s" % r["title"])
	var b: SideMenu = await _open(BountyBoard.new())
	check(_says(b, "Clear Chapter I"), "shut before Chapter I")
	b.close()
	for raid: String in ["captain_krust", "tollmasters_cut", "the_quartermaster", "the_throne"]:
		s.store.add_clear(s.uid, raid, 400000.0)
	p["bounty_points"] = 24.0
	b = await _open(BountyBoard.new())
	check(_says(b, "The board now posts 4 orders"), "the new rung is said once")
	check(_tag(b, "Collect") == null, "nothing to collect at 24 points")
	# Every order opened.
	for o: Dictionary in b._st["bounties"]:
		check(_says(b, str(o["desc"])) or _hovers(b, str(o["desc"])), "%s says what to do" % o["id"])
	var ids: Array = (b._st["bounties"] as Array).map(func(o: Dictionary) -> String: return str(o["id"]))
	_press(b._wall._by_id[ids[1]], "Swap it")
	await create_timer(1.2).timeout
	check(str(b._st["bounties"][1]["id"]) != ids[1] and b._wall._by_id.has(str(b._st["bounties"][1]["id"])), "the swap puts a new order in its place, and nails it up")
	check(_tag(b, "Swap it") == null, "one swap a board")
	# The first order done, by hand, and claimed.
	var row: Dictionary = p["bounty_board"]
	row["ids"][0] = "krust_down"
	s.store.add_clear(s.uid, "captain_krust", 300000.0)
	await b._load()
	var had: float = Js.num(p.get("doubloons"))
	_press(b, "Claim")
	await create_timer(2.2).timeout
	check(b._tab == "rank" and Js.num(p.get("doubloons")) > had and _says(b, "You are a Freebooter now"), "the claim pays and gives the rank")
	_press(b, "Collect")
	await _wait(8)
	check(_says(b, "Collected: 5,000") and int(p["bounty_milestones_claimed"]) == 1, "the milestone is collected")
	b._tab = "board"
	b._paint()
	check(not b._wall._by_id.has("krust_down") and b._wall._by_id.size() == b._st["bounties"].size() - 1, "a paid order is off the wall")
	b.close()


func _trawls() -> void:
	var h: SideMenu = await _open(TrawlHarbor.new())
	# How it works is on the "?" by the title: the mouse finds it, and with a
	# pad in hand it is written out instead.
	var asks: Array = h.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Side.Ask)
	check(asks.size() == 1 and not _says(h, "Send a crew to fish"), "one ? by the title, and no sentence")
	var mm: InputEventMouseMotion = InputEventMouseMotion.new()
	mm.position = root.get_final_transform() * ((asks[0] as Control).get_global_transform_with_canvas() * ((asks[0] as Control).size / 2.0))
	mm.global_position = mm.position
	root.notification(Node.NOTIFICATION_WM_MOUSE_ENTER)
	root.push_input(mm)
	await process_frame
	var under: Control = root.gui_get_hovered_control()
	if OS.get_environment("ASK_SHOT") != "":
		Input.warp_mouse(mm.position)
		for f: int in 60:
			await process_frame
		under = root.gui_get_hovered_control()
		root.get_texture().get_image().save_png(OS.get_environment("ASK_SHOT"))
	check(under == asks[0] and under.tooltip_text.contains("Send a crew"), "pointing at it says how (%s)" % under)
	Pad.on = true
	h._paint()
	check(_says(h, "Send a crew to fish"), "a pad reads it on the page")
	Pad.on = false
	h._paint()
	check(_says(h, "first hand") and (_tag(h, "Send a hand") == null or _tag(h, "Send a hand").disabled), "nobody goes before Fishing %d" % Trawls.UNLOCK_LEVEL)
	h.close()
	p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[59])
	p["expedition_xp"] = 1.0e9
	var cards: Array = Crew.cards()
	for k: int in 3:
		(s.store.save["crew"] as Array).append({ "id": s.store.next_id(), "card_id": cards[k * 7]["id"], "rarity": 2.0, "power": 10.0, "dodge": 40.0 - k, "fortune": 30.0, "effects": [], "pending_trait": null, "voyage_slot": null, "raid_slot": null, "xp": 4000.0 * k, "nickname": null, "recruited_at": "2026-10-01T00:00:00.000Z", "died_at": null })
	h = await _open(TrawlHarbor.new())
	for z: Dictionary in Trawls.ZONES:
		h._choose(str(z["key"]))
		await _wait()
		check(TrawlHarbor._isle(str(z["key"])) != null and _says(h, str(z["label"])), "%s is shown" % z["label"])
	h._choose("shallows")
	_press(h, "Send a hand")
	await _wait()
	check(_says(h, "Who fishes the Shallows"), "the hands are listed")
	check(h._step_back() and h._picking == "", "a step back leaves them")
	_press(h, "Send a hand")
	_press(h, "Send them out")
	await _wait(8)
	check(_says(h, "Out fishing the Shallows") and _says(h, "Back"), "the hand is out")
	(s.store.save["trawls"] as Array)[0]["ends_ms"] = Clock.now_ms() - 1000.0
	h._paint()
	var had: float = Js.num(p.get("fishing_xp"))
	_press(h, "Bring them in")
	await _wait(8)
	check(Js.num(p.get("fishing_xp")) > had and _tag(h, "Stow the catch") != null, "the haul comes in")
	_press(h, "Stow the catch")
	await _wait()
	check(_tag(h, "Send a hand") != null, "and the water is free again")
	h.close()


func _voyages() -> void:
	p["ship_tier"] = 4.0
	p["expedition_xp"] = 0.0
	s.store.save["trawls"] = []
	var b: SideMenu = await _open(VoyageBoard.new())
	for key: String in Voyages.ROUTES:
		check(VoyageBoard._mark(key) != null, "a picture for %s" % key)
		b._choose(key)
		await _wait()
		check(_says(b, str(Voyages.route(key)["name"])), "%s is shown" % key)
		check(key == "coastal" or _bar(b, "Navigation") == [1.0, float(Voyages.route(key)["minLevel"])], "%s says when it opens" % key)
		check(key == "coastal" or _tag(b, "Set sail") == null, "%s cannot be sailed yet" % key)
	b._choose("coastal")
	await _wait()
	check(_tag(b, "Seat a hand first") != null and _tag(b, "Seat a hand first").disabled, "nobody aboard, no sailing")
	# Two hands seated, one taken out again: a seat pressed, then who takes it,
	# and the tray goes on to the next empty seat by itself.
	_row(b, "Empty")
	await _wait()
	for k: int in 2:
		check(b._seat == k and _says(b, b._seat_name(k)), "the hands are listed for seat %d" % k)
		var free: Array = b._free_hands().filter(func(h: Dictionary) -> bool: return h["voyage"] == null)
		_row(b, str(free[0]["name"]))
		await _wait(8)
		check(float(b._in_seat(k).get("id", -1.0)) == float(free[0]["id"]), "they have seat %d" % k)
	b._seat = 1
	b._paint()
	_press(b, "Empty the seat")
	await _wait(8)
	check(b._in_seat(1).is_empty(), "the seat is empty again")
	_press(b, "Set sail")
	await _wait(8)
	check(not Voyages.out(s.store).is_empty() and _says(b, "Home in about"), "they are out")
	var v: Dictionary = Voyages.out(s.store)
	v["created_ms"] = Clock.now_ms() - float(v["duration_ms"]) + 60000.0
	b._paint()
	check(_says(b, "Back today, in 1m"), "the last day is told in minutes")
	v["created_ms"] = Clock.now_ms() - float(v["duration_ms"])
	b._clock[1] = Clock.now_ms()
	b._tick = 30.0
	await _wait()
	var had: float = Js.num(p.get("doubloons"))
	_press(b, "Hear their tale")
	await _wait(8)
	check(Js.num(p.get("doubloons")) > had and _says(b, str(v["events"][0]["title"])), "the tale is told and paid")
	_press(b, "Empty the hold")
	await _wait()
	check(b._tabs().size() == 2 and _says(b, "Who sails"), "back at the board, with past voyages")
	b._tab = "past"
	b._paint()
	check(_says(b, str(v["events"][0]["narrative"])), "the last one is kept")
	check(b._step_back() and b._tab == "board", "a step back returns to the board")
	b.close()


## Press the first thing in the field with this name on it.
func _row(b: Node, words: String) -> void:
	for n: Node in b.find_children("", "Button", true, false):
		if n is Side.Row and _says(n, words):
			(n as Button).pressed.emit()
			return
	check(false, "\"%s\" is there to press" % words)


func _open(m: SideMenu) -> SideMenu:
	m.session = s
	root.add_child(m)
	await _wait(6)
	return m


func _tag(b: Node, words: String) -> Button:
	for n: Node in b.find_children("", "Button", true, false):
		if n is Side.Tag and (n as Button).text.begins_with(words):
			return n
	return null


func _press(b: Node, words: String) -> void:
	var t: Button = _tag(b, words)
	check(t != null and not t.disabled, "\"%s\" can be pressed" % words)
	if t != null and not t.disabled:
		t.pressed.emit()


## A bar of this (Side.Climb draws its own words): how far along, or null.
func _bar(menu: Node, what: String) -> Variant:
	for n: Node in menu.find_children("", "Control", true, false):
		if n is Side.Climb and (n as Side.Climb).what == what:
			return [(n as Side.Climb).have, (n as Side.Climb).want]
	return null


func _wait(n: int = 3) -> void:
	for f: int in n:
		await process_frame


func _says(b: Node, words: String) -> bool:
	return b.find_children("", "Label", true, false).any(func(l: Node) -> bool: return (l as Label).text.contains(words))


## On the hover of something under n (Side.hush folds it into lines).
func _hovers(n: Node, t: String) -> bool:
	if n is Control and (n as Control).tooltip_text.replace("\n", " ").contains(t.replace("\n", " ")):
		return true
	return n.get_children().any(func(c: Node) -> bool: return _hovers(c, t))
