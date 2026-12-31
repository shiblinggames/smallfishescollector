extends SceneTree
## THE HOMESTEAD AND THE TAVERN, PRESSED (Godot port): the two menus on a fresh
## captain given coin, badges, pets and a giant. It presses what a captain
## presses and checks the rules were asked for the right thing; the rules
## themselves are tests/homestead_check.gd's.
##
##   godot --headless --path godot/game -s tests/home_menus_check.gd

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://home_menus_check"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	var s: Session = sea.session
	var p: Dictionary = s.profile()
	p["doubloons"] = 9000000.0
	p["unlocked_badges"] = ["unbroken", "saltlung", "beginners_luck", "crate_digger", "dead_eye", "roof_of_your_own", "the_longhouse"]
	p["unlocked_pets"] = ["parrot_red", "seal_brown"]
	p["ancient_catches"] = [143.0]

	# ── The Homestead ──
	var hr: HomesteadRoom = HomesteadRoom.new()
	hr.session = s
	sea._room_layer.add_child(hr)
	await _wait()
	check(not _has(hr, "Gallery"), "a lean-to has no gallery")
	check(_says(hr, "Make this place yours") and s.profile().get("home_seen") == true, "the first visit says what it is for")
	await _press(hr, "Let's build")
	check(not _says(hr, "Make this place yours") and _says(hr, "26%") == false and _says(hr, "0% built"), "and then the house to build")
	await _press(hr, "Furniture")
	await _press(hr, "Iron brazier")
	check(Homestead.in_slot(_home(s), "hearth")["id"] == "hearth-stone", "a piece picked is only tried in the room")
	await _press(hr, "Buy for")
	check(Homestead.in_slot(_home(s), "hearth")["id"] == "hearth-iron" and Js.num(s.profile()["doubloons"]) == 8985000.0, "the brazier is bought and stands there")
	await _press(hr, "Stone hearth")
	await _press(hr, "Put it here")
	check(Homestead.in_slot(_home(s), "hearth")["id"] == "hearth-stone", "the old one goes back free")
	await _press(hr, "An abyssal firestone")
	check(not _has(hr, "Buy for") and _says(hr, "Nobody sells this"), "a found piece is not for sale")
	await _press(hr, "Build")
	# The picture stands still, whatever is picked and whatever is said over it.
	var stood: Dictionary = {}
	for pick: String in ["house", "feat", "home"] + Js.obj(HomeWorks.plan(s.store)["goods"]).keys():
		for say: String in ["", "12,000 ⟡ in", "The Longhouse is up! Everyone who helped has a new bandana in their Locker. And then some more words after it."]:
			hr._picks["build"] = pick
			hr._say(say)
			hr._paint()
			await _wait()
			for c: Node in hr._right.get_children():
				if c is VBoxContainer:
					var pic: Control = c.get_child(0)
					stood["%d, %d tall" % [int(pic.global_position.y), int(pic.size.y)]] = pick
	check(stood.size() == 1, "the picture never moves (%s)" % str(stood))
	hr._say("")
	hr._picks["build"] = "house"
	hr._paint()
	await _wait()
	await _one_press(hr, s)
	# Each is raised with goods (tests/home_works_check.gd brings them).
	for k: int in 4:
		check(not _has(hr, "Raise it"), "house %d wants its goods first" % (k + 1))
		var got: Dictionary = {}
		var hands: Array = []
		for good: String in HomeWorks.plan(s.store)["goods"]:
			got[good] = float(HomeWorks.need(s.store, good))
			for i: int in HomeWorks.need(s.store, good) if good.begins_with("hand:") else 0:
				hands.append({ "good": good, "from": 0.0, "until": 1.0 })
		var kept: Dictionary = Homestead.of(s.store).duplicate(true)
		kept["works"] = { "house": k + 1, "size": 1, "by": {}, "got": got, "hands": hands }
		Homestead._write(s.store, kept)
		var f: Dictionary = Js.obj(HomeWorks.plan(s.store)["feat"])
		if f.get("kind") == "isles":
			s.store.save["discoveries"] = range(int(f["of"])).map(func(i: int) -> String: return "isle%d" % i)
		elif f.get("kind") == "raid":
			(s.store.save["clears"] as Array).append(f["raid"])
		hr._paint()
		await _wait()
		await _press(hr, "Raise it")
	check(Homestead.tier(_home(s)) == 4, "every house built in turn (%d)" % Homestead.tier(_home(s)))
	# The last one asks for something from every part of the game.
	check(HomeWorks.feat_defs(s.store).size() == 5, "five feats for the Castle")
	for w: String in ["What the Castle needs", "All six buildings", "0 of 18", "The story's end", "Depth 30", "30 bounties", "25 voyages"]:
		check(_says(hr, w), "the Castle's page says %s" % w)
	await _press(hr, "Depth 30")
	check(_says(hr, "Reach depth 30 in a gauntlet"), "a feat opens")
	var last: Dictionary = Homestead.of(s.store).duplicate(true)
	last["house"] = 5.0
	Homestead._write(s.store, last)
	hr._picks["build"] = ""
	hr._home = Homestead.of(s.store)
	hr._paint()
	await _wait()
	# With every house up, the page goes on to the buildings round it.
	check(_says(hr, "Around the house") and _says(hr, "What the Smokehouse needs"), "and then the buildings")
	await _press(hr, Homestead.name_of(_home(s)))
	var field: LineEdit = hr.find_children("", "LineEdit", true, false)[0]
	field.text = "Salt Hollow"
	await _press(hr, "Name it")
	check(_home(s)["name"] == "Salt Hollow" and _says(hr, "Salt Hollow"), "the island is named")
	await _press(hr, "Gallery")
	var defs: Array = Achievements.defs().filter(func(d: Dictionary) -> bool: return Js.list(s.profile()["unlocked_badges"]).has(d["id"]))
	for d: Dictionary in defs.slice(0, 6):
		await _press(hr, str(d["name"]))
	check((_home(s)["pinned"] as Array).size() == 6, "six badges hang (%d)" % (_home(s)["pinned"] as Array).size())
	await _press(hr, str(defs[6]["name"]))
	check((_home(s)["pinned"] as Array).size() == 6 and _says(hr, "The rail holds 6"), "a seventh is refused, and says why")
	await _press(hr, str(defs[0]["name"]))
	check((_home(s)["pinned"] as Array).size() == 5, "pressed again, one comes down")
	await _press(hr, "Menagerie")
	check(_says(hr, "2/20"), "the pets are counted")
	await _press(hr, "Trophies")
	# A giant not landed gives nothing away: no name, no picture, no shape.
	for f: Dictionary in s.store.save["species"]:
		if f["habitat"] == "ancient_deep" and Js.num(f.get("sell_value")) == 0.0 and not Js.list(p.get("ancient_catches")).has(f["id"]):
			var tex: Texture2D = Skipper.fish_thumb(str(f["name"]))
			check(tex != null and hr.find_children("*", "TextureRect", true, false).all(func(t: TextureRect) -> bool: return t.texture != tex), "the trophy room shows %s before it is landed" % f["name"])
	check(_says(hr, "1/6"), "the giants are counted")
	hr.close()
	await create_timer(1.0).timeout
	check(not is_instance_valid(hr), "the Homestead closes")

	# ── The island grows with the Castle, and shrinks back for another captain ──
	var land: Dictionary = Chart.port("home")
	var grown: Dictionary = Homestead.of(s.store).duplicate(true)
	sea._boat.position = Vector2(float(Chart.port("home")["berth"]["x"]), float(Chart.port("home")["berth"]["y"]))
	for hv: float in [5.0, 0.0, 5.0]:
		grown["house"] = hv
		Homestead._write(s.store, grown)
		sea.refresh_home()
		check(float(land["r"]) == (760.0 if hv == 5.0 else 460.0), "the island for house %d (%s)" % [hv, land["r"]])
		var quay: Vector2 = Vector2(float(land["berth"]["x"]), float(land["berth"]["y"]))
		check((sea._berths["home"] as Node2D).position == quay and SeaRoute.open_at(quay), "its berth is by its dock, in open water")
		check(sea._boat.position.distance_to(Vector2(float(land["x"]), float(land["y"]))) >= float(land["r"]) * Chart.SHORE + Chart.HULL, "no boat left on the land")
		check(hv != 5.0 or Chart.berth_at(sea._boat.position).get("id") == "home", "and she can still tie up")
		check((sea._home_lights != null) == (hv == 5.0), "lit only for the Castle")

	# ── Every house is bigger on the sea than the one before it ──
	var was: Vector2 = Vector2.ZERO
	var was_land: float = 0.0
	var homes: Array = Rules.data()["homeHouses"]
	for hi: int in homes.size():
		var pic: Image = (load("res://art" + str(homes[hi]["art"])) as Texture2D).get_image()
		# The island grows where it stands (its own list once stayed behind when it moved).
		var row0: Array = Rules.data()["homeLand"][hi]
		var at0: Array = Rules.data()["portAt"]["home"]
		check(Vector2(float(row0[0]), float(row0[1])).distance_to(Vector2(float(at0[0]), float(at0[1]))) <= float(row0[2]) - 330.0, "house %d: the island is still where home is" % hi)
		var wide: float = float(Rules.data()["homeLand"][hi][2]) * 2.0
		var big: Vector2 = Vector2(pic.get_size()) * wide * float(homes[hi]["scale"]) / float(pic.get_width())
		check(big.x > was.x and (hi < 3 or big.y > was.y * 1.2) and wide >= was_land, "house %d is bigger than the one before (%s after %s)" % [hi, big, was])
		was = big
		was_land = wide

	# ── The Watchtower's three sights ──
	var spots: Callable = func() -> int: return sea._chart._all_marks().filter(func(m: Dictionary) -> bool: return m["kind"] == "hotspot").size()
	sea._open_chart()
	await _wait()
	var ridge: Callable = func() -> bool: return sea._compass._gather().any(func(m: Dictionary) -> bool: return m.get("id") == "hotspot")
	var tower: Callable = func(lv: int) -> void:
		var hh: Dictionary = Homestead.of(s.store).duplicate(true)
		hh["yards"] = { "watchtower": { "level": float(lv) } }
		Homestead._write(s.store, hh)
	tower.call(0)
	var now_n: int = spots.call()
	check(not ridge.call(), "no hotspot on the compass without the tower")
	p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[99])
	p["waters_kept"] = Hotspots.at_time(Clock.now_ms()).map(func(h: Dictionary) -> String: return str(h["zoneId"]))
	tower.call(1)
	# (Pinned, so one already in sight still counts: the time of day decides.)
	sea._compass.pinned = "hotspot"
	check(ridge.call() == (Hotspots.at_time(Clock.now_ms()).size() > 0) and spots.call() == now_n, "level 1 marks the nearest on the compass only")
	tower.call(2)
	check(spots.call() == now_n + Hotspots.coming(Clock.now_ms()).size() and Hotspots.coming(Clock.now_ms()).size() > 0, "level 2 charts the next ones")
	tower.call(3)
	sea._chart.queue_free()
	await _wait()

	# ── The Tavern ──
	var f0: Dictionary = Folk.roster()[2]
	Folk._ensure(s.store, f0["id"])
	Folk._row(s.store, f0["id"])["points"] = 16.0
	sea._enter_room("tavern")
	await _wait()
	var tv: TavernRoom = sea._room_layer.get_child(sea._room_layer.get_child_count() - 1)
	var hear: Callable = func(key: Array) -> void:
		(tv._floor._seats[str(key)] as Button).pressed.emit()
		await _wait()
	var talk: Array = Tavern.overheard(s.uid, Clock.now_ms())
	for i: int in talk.size():
		await hear.call(["talk", i])
		check(_says(tv, str(talk[i]["say"][-1])), "table %d is overheard" % i)
	for f: Dictionary in Folk.roster():
		await hear.call(["folk", str(f["id"])])
		check(_says(tv, str(f["name"])), "%s is shown" % f["short"])
	await hear.call(["folk", str(f0["id"])])
	check(_says(tv, "Good company"), "where you stand with a regular is said")
	await hear.call(["crew", "you"])
	check(_says(tv, "Just you"), "alone, it says so")
	tv.close()
	# (By the clock: it closes over a moment, however fast the frames go.)
	await create_timer(1.0).timeout
	check(not is_instance_valid(tv), "the Tavern closes")
	print("home menus ok" if bad == 0 else "home menus: %d FAILED" % bad)
	main.queue_free()
	await _wait(3)
	quit(1 if bad > 0 else 0)


## One press drops off the plain goods and leaves the rare fish aboard; and the
## buildings round the house open in place, all they need in view.
func _one_press(hr: HomesteadRoom, s: Session) -> void:
	var was: Dictionary = s.store.save["homestead"].duplicate(true) if s.store.save.get("homestead") is Dictionary else {}
	var p: Dictionary = s.profile()
	var hold0: Variant = s.store.save.get("hold")
	var plain: float = 0.0
	var legend: float = 0.0
	for f: Dictionary in s.store.save["species"]:
		if f["habitat"] == "shallows":
			if int(Js.num(f["bite_rarity"])) <= 2 and plain == 0.0:
				plain = float(f["id"])
			elif int(Js.num(f["bite_rarity"])) >= 5:
				legend = float(f["id"])
	s.store.save["hold"] = { Js.key(plain): 3.0, Js.key(legend): 2.0 }
	p["timber"] = 4.0
	p["iron"] = 1.0
	hr._paint()
	await _wait()
	check(_says(hr, "+4") and _says(hr, "+5"), "what you can bring is marked")
	await _press(hr, "Drop off 3 fish, 4 timber and 1 iron")
	await _wait(8)
	check(Js.num(p["timber"]) == 0.0 and Js.num(p["iron"]) == 0.0 and HomeWorks.got(s.store, "fish:shallows") == 3, "one press brings the plain goods")
	check(HomeWorks.mine(s.store, s.uid, "fish:shallows") == 2, "and leaves the rare fish")
	check(_says(hr, "3 fish, 4 timber and 1 iron in"), "one line says what went in")
	check(not _has(hr, "Drop off"), "nothing plain is left to drop off")
	# A longhouse, so the buildings have two levels to go.
	var h: Dictionary = Homestead.of(s.store).duplicate(true)
	h["house"] = 2.0
	h["yards"] = { "storehouse": { "level": 2.0 } }
	Homestead._write(s.store, h)
	hr._picks["build"] = "house"
	hr._paint()
	await _wait()
	for w: String in ["Keep your fish", "Hotspots on the compass", "Can build", "Level 2. A runner to the Market", "Needs the great hall"]:
		check(_says(hr, w), "the buildings say %s" % w)
	for id: String in ["watchtower", "smokehouse", "bunkhouse", "watchtower"]:
		hr._raise._go(id)
		await _wait()
		var view: Rect2 = hr._scroll.get_global_rect().grow(2.0)
		var line: Rect2 = (hr._raise._lines[id] as Control).get_global_rect()
		var last: Rect2 = hr._raise._open_end.get_global_rect()
		check(line.position.y >= view.position.y and last.end.y <= view.end.y, "%s opens in view with all it needs (%s to %s in %s)" % [id, line.position.y, last.end.y, view])
	s.store.save["homestead"] = was
	s.store.save["hold"] = hold0 if hold0 != null else {}
	hr._raise.site = ""
	hr._picks["build"] = "house"
	hr._paint()
	await _wait()


func _home(s: Session) -> Dictionary:
	return Homestead.of(s.store)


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
