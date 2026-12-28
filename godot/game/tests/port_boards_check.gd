extends SceneTree
## THE BOUNTY BOARD AND THE TRAWL HARBOR, PRESSED (Godot port): each opened
## shut, open and done, an order claimed and swapped, a milestone collected, a
## hand sent and their haul brought in, the way a captain presses them. The
## rules are tests/bounty_check.gd's and tests/trawl_check.gd's.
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
		b._choose(str(o["id"]))
		await _wait()
		check(_says(b, str(o["desc"])), "%s says what to do" % o["id"])
	var ids: Array = (b._st["bounties"] as Array).map(func(o: Dictionary) -> String: return str(o["id"]))
	b._choose(ids[1])
	_press(b, "Swap it")
	await _wait(8)
	check(str(b._st["bounties"][1]["id"]) != ids[1] and str(b._picks[""]) == str(b._st["bounties"][1]["id"]), "the swap puts a new order in its place, and shows it")
	check(_tag(b, "Swap it") == null, "one swap a board")
	# The first order done, by hand, and claimed.
	var row: Dictionary = p["bounty_board"]
	row["ids"][0] = "krust_down"
	s.store.add_clear(s.uid, "captain_krust", 300000.0)
	await b._load()
	b._choose("krust_down")
	var had: float = Js.num(p.get("doubloons"))
	_press(b, "Claim")
	await _wait(8)
	check(Js.num(p.get("doubloons")) > had and _says(b, "You are a Freebooter now"), "the claim pays and gives the rank")
	_press(b, "Collect")
	await _wait(8)
	check(_says(b, "Collected: 5,000") and int(p["bounty_milestones_claimed"]) == 1, "the milestone is collected")
	b.close()


func _trawls() -> void:
	var h: SideMenu = await _open(TrawlHarbor.new())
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


func _wait(n: int = 3) -> void:
	for f: int in n:
		await process_frame


func _says(b: Node, words: String) -> bool:
	return b.find_children("", "Label", true, false).any(func(l: Node) -> bool: return (l as Label).text.contains(words))
