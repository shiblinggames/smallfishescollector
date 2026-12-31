extends SceneTree
## NOTHING SHIFTS (Kong, 2026-12-30: "I don't like the UI shifting for no
## reason"). Every menu is opened, every tab of it, and everything on the list
## pressed in turn: within a tab the picture and the name under it must stand in
## one place, whatever is picked.
##
##   godot --headless --path godot/game -s tests/still_check.gd [-- all]
##
## "all" prints every page's figures, for choosing how tall a menu's picture is.

var bad: int = 0
var loud: bool = false
## menu/tab -> { "picture y, name y": [picks] }
var seen: Dictionary = {}
var spare: Dictionary = {}


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	loud = OS.get_cmdline_user_args().has("all")
	Captains.dir_override = "user://still_check"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	# A headless window is square: the page is held to the shape it is drawn for.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size = Vector2i(1600, 900)
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	var s: Session = sea.session
	_rich(s)
	await _wait()
	check(root.get_visible_rect().size == Vector2(1600, 900), "the page is the size it is drawn for")

	for o: Array in [["Homestead", HomesteadRoom.new()], ["Bounties", BountyBoard.new()], ["Voyages", VoyageBoard.new()], ["Trawls", TrawlHarbor.new()],
		["Forge", ForgeBench.new()], ["Gunwharf", GunwharfSheet.new()], ["Shipyard", ShipyardRoom.new()], ["Journal", Journal.new()], ["Log", CaptainsLog.new()],
		["Levels", LevelsSheet.new()], ["Crew hall", CrewHall.new()], ["Tackle", TackleRoom.new()], ["Market", MarketRoom.new()], ["Chest", CrewChest.new()], ["Portals", PortalSheet.new()], ["Title", Title.new()]] + _nodes(sea):
		var room: Control = o[1]
		if room is NodeSheet:
			_up_to(s, (room as NodeSheet).node_id)
			sea._campaign.refresh()
		room.set("session", s)
		room.set("store", s.store)
		room.set("uid", s.uid)
		sea._room_layer.add_child(room)
		await _wait()
		await _through(o[0], room)
		if is_instance_valid(room):
			room.queue_free()
		await process_frame
	# Two on the anvil, and what they would make.
	var fb: ForgeBench = ForgeBench.new()
	fb.session = s
	sea._room_layer.add_child(fb)
	await _wait()
	for two: Array in [["gunners_sight", "gunners_sight"], ["war_drum", "war_drum"], ["corsair_prime_cannon", "corsair_prime_cannon"], ["corsair_prime_cannon", "gunners_sight"], ["reinforced_hull", "reinforced_hull"], ["frozen_cannonball", "incendiary_cannonball"]]:
		fb._slots = two.duplicate()
		fb._try()
		await _wait()
		if fb._outcome.get("result") != null:
			_note("Forge / anvil", fb, str(fb._outcome["result"]))
	fb.queue_free()
	sea._open_locker("loadout", "")
	await _wait()
	await _through("Locker", sea._locker)
	await _through("Almanac", sea._locker._almanac)

	sea._locker.close()
	for i: int in 60:
		await process_frame
	_up_to(s, "")
	sea._campaign.refresh()
	s.profile()["ship_tier"] = 6.0
	s.profile()["gauntlet_deepest"] = 9.0
	s.profile()["dons_gauntlet_deepest"] = 5.0
	for raid: String in ["captain_krust", "tollmasters_cut", "the_quartermaster", "the_throne", "the_sunken_hand"]:
		s.store.add_clear(s.uid, raid, 400000.0)
	for variant: String in ["davy", "don"]:
		sea._boat.position = GauntletTable.maelstrom_of(variant) + Vector2(-1150, 950)
		sea.open_gauntlet(variant)
		for i: int in 60:
			await process_frame
		await _wait()
		for n: Node in sea._hud_layer.get_children():
			if n is GauntletMuster and is_instance_valid((n as GauntletMuster)._screen):
				await _through("Gauntlet " + variant, (n as GauntletMuster)._screen)
				(n as GauntletMuster)._screen.queue_free()
		if sea._solo_dive != null and is_instance_valid(sea._solo_dive):
			sea._solo_dive.queue_free()
		for n: Node in sea._hud_layer.get_children():
			if n is GauntletMuster:
				n.queue_free()
		await _wait()
	for key: String in seen:
		var at: Dictionary = seen[key]
		if loud:
			print("%s  spare %d" % [key, spare.get(key, 999)])
			for k: String in at:
				print("      %-34s %s" % [k, ", ".join(at[k].slice(0, 7))])
		check(at.size() == 1, "%s stands still (%s)" % [key, "  |  ".join(at.keys())])
	print("still check ok, %d pages" % seen.size() if bad == 0 else "still check: %d of %d pages FAILED" % [bad, seen.size()])
	quit(1 if bad > 0 else 0)


## The campaign's places with something to pick between, one of each kind.
func _nodes(sea: Sea) -> Array:
	var out: Array = []
	var kinds: Array = []
	for n: Dictionary in Campaign.nodes():
		if kinds.count(n["type"]) < 2:
			kinds.append(n["type"])
			var sh: NodeSheet = NodeSheet.new()
			sh.sea = sea
			sh.node_id = n["id"]
			NodeSheet._intro_seen[n["id"]] = true
			out.append(["Node %s %s" % [n["type"], n["id"]], sh])
	return out


## The story cleared up to a place, and no further.
func _up_to(s: Session, id: String) -> void:
	var done: Array = []
	for n: Dictionary in Campaign.nodes():
		if n["id"] == id:
			break
		done.append(n["id"])
	s.save["clears"] = []
	s.profile()["has_completed_practice_raid"] = done.has("skirmish")
	s.profile()["raid_node_progress"] = { "cleared": done }


func _wait() -> void:
	for i: int in 4:
		await process_frame


## A captain with something of everything.
func _rich(s: Session) -> void:
	var p: Dictionary = s.profile()
	var db: CaptainStore = s.store
	var now: String = Js.iso(Clock.now_ms())
	p["home_seen"] = true
	p["doubloons"] = 90000000.0
	p["expedition_xp"] = 50000000.0
	p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[90])
	p["unlocked_hats"] = ["golden", "straw"]
	p["unlocked_boats"] = ["fire"]
	p["unlocked_pets"] = ["parrot_red", "seal_brown"]
	p["unlocked_badges"] = ["unbroken", "saltlung", "beginners_luck", "crate_digger"]
	p["ancient_catches"] = [143.0, 145.0]
	p["crate_stash"] = { "wooden": 2.0, "gold": 1.0 }
	p["gauntlet_upgrades"] = ["forge"]
	p["dons_gauntlet_upgrades"] = ["dg_abyssal_forge", "dg_abyssal_accel"]
	p["gauntlet_fathoms"] = 340.0
	p["forge_scrap"] = 600.0
	p["raid_items"] = ["gunners_sight", "reinforced_hull", "reinforced_hull", "war_drum", "war_drum", "corsair_prime_cannon", "corsair_prime_cannon", "corsair_prime_cannon", "davys_hand_cannon", "frozen_cannonball", "incendiary_cannonball"]
	p["equipped_raid_items"] = ["corsair_prime_cannon", "gunners_sight"]
	p["raid_item_grades"] = { "corsair_prime_cannon": 1.0 }
	p["forge_recipes_learned"] = ["heavy_gunners_sight", "dreadnought_cannon"]
	p["bounty_points"] = 140.0
	p["crew_notices"] = { "harbor_bill": 2.0, "captains_proclamation": 1.0 }
	for raid: String in ["captain_krust", "tollmasters_cut", "the_quartermaster", "the_throne"]:
		db.add_clear(s.uid, raid, 400000.0)
	var nth: int = 0
	for f: Dictionary in s.save["species"]:
		nth += 1
		if nth % 3 != 0:
			var k: String = Js.key(f["id"])
			s.save["lifetime"][k] = { "n": 9.0, "first": now, "last": now }
			s.save["collection"][k] = { "catch_count": 4.0, "first_caught_at": now, "last_caught_at": now, "is_golden": nth % 11 == 0 }
			if nth % 5 == 0:
				s.save["hold"][k] = 3.0
	for gi: int in 3:
		(s.save["shinies"] as Array).append({ "id": "g%d" % gi, "fish_id": float([4, 9, 22][gi]), "size_in": 8.0 + gi * 5.0, "caught_at": now, "status": "kept" })
	for d: int in 4:
		var st: Dictionary = RulesApi.run(db, s.uid, "getCrewState", [])
		for c: Dictionary in st["board"]:
			RulesApi.run(db, s.uid, "recruitCrew", [c["id"]])
		p["last_free_recruit_date"] = "old%d" % d
	s.save["homestead"] = { "house": 3.0, "timber": 40.0, "iron": 30.0, "yards": { "smokehouse": { "level": 3.0 }, "smithy": { "level": 3.0 } } }
	s.save["charter"] = { "name": "The Salt Ledger", "me": "a", "crew": ["Ann", "Ben"], "ledger": [], "founder": true, "members": [{ "key": "a", "name": "Ann" }, { "key": "b", "name": "Ben" }],
		"chest": { "items": { "corsair_cannon": 3.0, "war_drum": 1.0 }, "rods": { "carbon": 1.0 }, "scrap": 140.0, "log": [] } }


## Every tab, and on each everything on the list.
func _through(menu: String, room: Control) -> void:
	var by: String = "_tab"
	var tabs: Array = []
	if room is TackleRoom:
		by = "section"
		tabs = TackleRoom.SHELVES.map(func(a: Array) -> String: return a[0])
	elif room is CrewHall:
		by = "room"
		tabs = ["bunks", "roster", "hall", "trunk", "book"]
	elif room is MarketRoom:
		by = "_advanced"
		tabs = [false, true]
	else:
		tabs = room.call("_tabs").map(func(a: Array) -> String: return str(a[0]))
		if tabs.is_empty():
			tabs = [room.get(by)]
	for t: Variant in tabs:
		if room is Locker:
			room.call("_show_tab", t)
		else:
			room.set(by, t)
			_again(room)
		await _wait()
		var key: String = "%s / %s" % [menu, t]
		_note(key, room, "first")
		var n: int = _rows(room).size()
		for i: int in mini(n, 26):
			var rows: Array = _rows(room)
			if i >= rows.size() or not is_instance_valid(room):
				break
			# Spread over a long list.
			var r: Side.Row = rows[i if n <= 26 else int(float(i) * n / 26.0) % rows.size()]
			var said: Label = null
			for l: Label in r.find_children("*", "Label", true, false):
				if said == null:
					said = l
			var what: String = said.text if said != null else str(i)
			# (Joining a friend is a form of its own.)
			if r.disabled or what == "Join a friend":
				continue
			r.pressed.emit()
			await _wait()
			if not is_instance_valid(room) or not room.is_inside_tree():
				return
			if room.get(by) != t:
				room.set(by, t)
				_again(room)
				await _wait()
				continue
			# (A prize looked at takes the host's place: a page of its own.)
			_note(key + (" prize" if room is SideMenu and str((room as SideMenu)._prize) != "" and str(t) == "dive" else ""), room, what)


func _again(room: Control) -> void:
	room.call("_paint" if room.has_method("_paint") else ("_draw_room" if room is CrewHall else "rebuild"))


func _rows(room: Control) -> Array:
	var f: Control = room.get("_field") if is_instance_valid(room) else null
	if f == null:
		return []
	return f.find_children("*", "", true, false).filter(func(c: Node) -> bool: return c is Side.Row and (c as Control).is_visible_in_tree())


## Where the picture and the name stand now.
func _note(key: String, room: Control, what: String) -> void:
	var right: Control = room.get("_right")
	if right == null or not right.is_visible_in_tree():
		return
	for v: Node in right.get_children():
		if not v is VBoxContainer or v.get_child_count() == 0:
			continue
		var pic: Control = null
		var name: Label = null
		for c: Node in v.get_children():
			if c is VBoxContainer and name == null and pic == null:
				for l: Node in c.get_children():
					if name == null and l is Label:
						name = l
			if name == null and pic == null and c is TextureRect:
				pic = c
			if name == null and c is Label and (c as Label).has_theme_font_size_override("font_size") and (c as Label).get_theme_font_size("font_size") >= 36:
				name = c
		if pic == null and name == null:
			return
		var at: String = "%s name %s" % ["picture %d, %d tall," % [int(pic.position.y), int(pic.size.y)] if pic != null else "no picture,", int(name.global_position.y - (v as Control).global_position.y) if name != null else "none"]
		if not seen.has(key):
			seen[key] = {}
		if not seen[key].has(at):
			seen[key][at] = []
		seen[key][at].append(what)
		var over: float = (v as Control).size.y - (v as Control).get_combined_minimum_size().y + (pic.custom_minimum_size.y if pic != null else 0.0)
		spare[key] = mini(spare.get(key, 999), int(over))
		return
