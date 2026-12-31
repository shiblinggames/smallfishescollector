extends SceneTree
## THE FORGE AND THE GUNWHARF, PRESSED (Godot port): the two menus on a fresh
## captain given raid items, crew and coin. It presses what a captain presses
## (pictures at the left, seats and buttons on the sea) and checks the rules
## were asked for the right thing; the rules themselves are parity's.
##
##   godot --headless --path godot/game -s tests/yard_menus_check.gd

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://yard_menus_check"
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
	p["expedition_xp"] = 3000000.0
	p["gauntlet_upgrades"] = ["forge", "cannonball_rack"]
	p["dons_gauntlet_upgrades"] = ["dg_abyssal_forge", "dg_abyssal_accel"]
	p["gauntlet_fathoms"] = 340.0
	p["forge_scrap"] = 90.0
	p["raid_items"] = ["incendiary_cannonball", "frozen_cannonball", "gunners_sight", "reinforced_hull", "reinforced_hull", "corsair_cannon", "corsair_cannon", "navigators_compass", "war_drum"]
	p["equipped_raid_items"] = ["gunners_sight"]

	# ── The Forge ──
	var fb: ForgeBench = ForgeBench.new()
	fb.session = s
	sea._room_layer.add_child(fb)
	await _wait()
	await _press(fb, "Incendiary Cannonball")
	check(fb._slots[0] == "incendiary_cannonball" and fb._slots[1] == "", "the first item goes on the anvil")
	await _press(fb, "Gunner's Sight")
	check(fb._outcome.get("fused") != true, "a pair that does not take says so")
	await _press(fb, "Frozen Cannonball")
	check(fb._slots == ["incendiary_cannonball", "frozen_cannonball"], "a third takes the last one's place (%s)" % str(fb._slots))
	check(fb._outcome.get("fused") == true and _says(fb, "Emberfrost Cannonball"), "the two fuse, and what comes out is shown")
	await _press(fb, "Forge it")
	check(fb._work.striking, "the hammer falls")
	await create_timer(2.4).timeout
	check(fb._made == "emberfrost_cannonball" and not fb._work.striking, "and what it made lies on the anvil")
	check(Js.list(p["raid_items"]).has("emberfrost_cannonball") and not Js.list(p["raid_items"]).has("frozen_cannonball"), "Forge it takes both and gives the result")
	check(fb._slots == ["", ""], "the anvil is clear after")
	await _press(fb, "Corsair Cannon")
	await _press(fb, "Corsair Cannon")
	check(fb._outcome.get("kind") == "transmute", "two copies show the legendary")
	await _press(fb, "Transmute it")
	await create_timer(2.4).timeout
	check(Js.list(p["raid_items"]).has("corsair_prime_cannon") and Js.num(p["forge_scrap"]) == 90.0 - Forge.TRANSMUTE_SCRAP, "transmuted, for its scrap")
	await _press(fb, "War Drum")
	await _press(fb, "War Drum")
	check(fb._slots == ["", ""], "a single copy pressed again comes off")
	await _press(fb, "Recipe book")
	check(_bar(fb, "Recipes found")[0] == 1.0, "the book counts what is found")
	await _press(fb, "Buy a hint")
	check(Js.obj(p.get("forge_notes")).size() == 1 and Js.num(p["gauntlet_fathoms"]) == 340.0 - Forge.NOTE_COST, "a hint is bought and shown")
	check(_says(fb, "These two fuse"), "the hint is in the list")
	await _press(fb, "Your items")
	await _press(fb, "Reinforced Hull")
	await _press(fb, "Temper to +1")
	check(Js.num(Js.obj(p.get("raid_item_grades")).get("reinforced_hull")) == 1.0, "tempered to +1")
	await _press(fb, "War Drum")
	await _press(fb, "Break one down")
	check(Js.list(p["raid_items"]).has("war_drum"), "the last copy is asked about first")
	await _press(fb, "Your only one")
	check(not Js.list(p["raid_items"]).has("war_drum"), "then broken down")
	await _press(fb, "Gunner's Sight")
	check(not _says(fb, "Break one down"), "a mounted last copy cannot be")
	fb.close()
	await _wait(20)

	# ── The Gunwharf ──
	var gw: GunwharfSheet = GunwharfSheet.new()
	gw.session = s
	sea._room_layer.add_child(gw)
	await _wait()
	await _press(gw, "Man-o-War")
	check(_says(gw, "First the Schooner"), "a hull out of turn says what comes first")
	for name: String in ["Schooner", "Brigantine", "Galleon", "Man-o-War"]:
		await _press(gw, name)
		await _press(gw, "Buy for")
	check(Hulls.tier_of(p) == 6, "every hull bought in turn (tier %d)" % Hulls.tier_of(p))
	var field: LineEdit = gw.find_children("", "LineEdit", true, false)[0]
	field.text = "Saucy Sue"
	await _press(gw, "Name your ship")
	check(p.get("ship_name") == "Saucy Sue" and _says(gw, "Saucy Sue"), "named")
	await _press(gw, "Your ship")
	var fit: FitOut = gw._fit
	check(p["equipped_raid_items"] == ["gunners_sight"], "the armory opens as she sails")
	for name: String in ["Reinforced Hull", "Emberfrost Cannonball", "Navigator's Compass"]:
		if fit.open == "":
			fit._spots["item:1"].pressed.emit()
			await _wait()
		await _press(gw, name)
	check(Js.list(p["equipped_raid_items"]).size() == 4, "four mounts filled (%s)" % str(p["equipped_raid_items"]))
	fit.show_place("item:%d" % p["equipped_raid_items"].find("gunners_sight"))
	await _wait()
	var was: String = JSON.stringify(s.save)
	_hold(gw, "Corsair's Prime Cannon")
	check(_says(gw, "In place of Gunner's Sight"), "a full ship says what comes off")
	check(JSON.stringify(s.save) == was, "holding over a choice changes nothing")
	fit._compare({ "hull": fit._now["hull"], "damage": fit._now["damage"], "least": fit._now["least"], "most": fit._now["most"], "dodge": fit._now["dodge"] - 3.0, "fortune": fit._now["fortune"] + 8.0 })
	check(fit._cells["fortune"]["next"].visible and int(fit._cells["fortune"]["next"].text) == int(fit._now["fortune"]) + 8 and not fit._cells["hull"]["next"].visible, "a number that would change shows what it turns into, and no other does")
	await _press(gw, "Corsair's Prime Cannon")
	check(Js.list(p["equipped_raid_items"]).has("corsair_prime_cannon") and not Js.list(p["equipped_raid_items"]).has("gunners_sight"), "and it does")
	fit.show_place("item:0")
	await _wait()
	_hold(gw, "Take it off")
	await _press(gw, "Take it off")
	check(Js.list(p["equipped_raid_items"]).size() == 3, "taken off")
	# The Primeval Maw rides tagged with its level: it must stay when another
	# item is changed.
	p["finn_spoil_free"] = "nav"
	p["raid_items"].append("borrowed_jaw")
	p["equipped_raid_items"].append("borrowed_jaw")
	gw._paint()
	fit.show_place("item:3")
	await _wait()
	await _press(gw, "Gunner's Sight")
	check(fit._spots.has("last") and fit._stood.get("last") == "borrowed_jaw", "the Maw stands on the last mount")
	check(gw._step_back() and fit.open == "" and not gw._step_back(), "Esc puts the tray away, then leaves")
	check(Js.list(p["equipped_raid_items"]).has("borrowed_jaw") and Js.list(p["equipped_raid_items"]).has("gunners_sight"), "the Maw stays on (%s)" % str(p["equipped_raid_items"]))
	await _press(gw, "Repair kit")
	await _press(gw, "Buy for")
	check(p.get("equipped_repair_kit") == "reinforced_repair_kit", "the next repair kit is bought and carried")
	await _press(gw, "Basic Repair Kit")
	await _press(gw, "Carry it")
	check(p.get("equipped_repair_kit") == "basic_repair_kit", "an owned kit can be carried")
	await _press(gw, "Ultimate")
	check(_says(gw, "First, beat the Quartermaster"), "an ultimate out of reach says what is needed")
	s.store.add_clear(s.uid, "the_quartermaster", 1000.0)
	s.store.add_clear(s.uid, "the_blockade", 1000.0)
	s.store.add_clear(s.uid, "the_throne", 1000.0)
	gw._paint()
	await _press(gw, "Barrage")
	await _press(gw, "Build it")
	check(_says(gw, "Ready in"), "the Barrage is being built")
	await _press(gw, "Nuke")
	await _press(gw, "Build this one instead")
	check(str(Js.obj(RulesApi.run(s.store, s.uid, "getUltimateState", [])["build"]).get("id")) == "nuke", "changed to the Nuke")
	p["ship_classes"] = { "thread": "ironside", "sunken_hand": "ironside_ii_a" }
	await _press(gw, "Refits")
	await _press(gw, "Buy for")
	check(p.get("has_sixth_berth") == true, "the Sixth Berth is fitted")
	await _press(gw, "The Refit")
	await _press(gw, "Choose again")
	await _press(gw, "Helmsman")
	await _press(gw, "Choose Helmsman")
	await _press(gw, "Fat Purse")
	await _press(gw, "Choose Fat Purse")
	await _press(gw, "Refit for")
	check(Js.obj(p["ship_classes"]).get("thread") == "helmsman" and Js.obj(p["ship_classes"]).get("sunken_hand") == "helmsman_ii_b", "the Refit is made (%s)" % str(p["ship_classes"]))
	# Two different fish aboard, then seated by pressing them.
	var st: Dictionary = await s.act("getCrewState")
	# Ang and Anglerr, the one pair whose names start alike, Anglerr on top.
	var pair: Array = Crew.cards().filter(func(m: Dictionary) -> bool: return Crew.display_name(str(m.get("slug", "")), str(m.get("name", ""))) in ["Ang", "Anglerr"])
	pair.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Crew.display_name(str(a["slug"]), str(a["name"])).length() < Crew.display_name(str(b["slug"]), str(b["name"])).length())
	for i: int in 2:
		s.save["recruits"][i].merge({ "card_id": float(pair[i]["id"]), "rarity": 1.0 + i }, true)
	st = await s.act("getCrewState")
	var names: Array = []
	for c: Dictionary in Js.list(st.get("board")):
		if names.size() < 2 and not names.has(str(c["name"])):
			await s.act("recruitCrew", [c["id"]])
			names.append(str(c["name"]))
	await _press(gw, "Your ship")
	fit = gw._fit
	fit._spots["crew:0"].pressed.emit()
	await _wait()
	for n: String in names:
		await _press(gw, n)
	st = RulesApi.run(s.store, s.uid, "getCrewState", [])
	var seated: Array = Js.list(st["roster"]).filter(func(m: Dictionary) -> bool: return m.get("raidSlot") != null)
	check(seated.size() == names.size() and names.size() > 0, "pressing crew seats them (%d of %d)" % [seated.size(), names.size()])
	fit.show_place("crew:0")
	await _wait()
	await _press(gw, "Send ")
	st = RulesApi.run(s.store, s.uid, "getCrewState", [])
	check(Js.list(st["roster"]).filter(func(m: Dictionary) -> bool: return m.get("raidSlot") != null).size() == names.size() - 1, "and one is sent back")
	p["owned_ship_skins"] = ["galaxy_hull"]
	await _press(gw, "Paint")
	await _press(gw, "Galaxy Hull")
	await _press(gw, "Use this paint")
	check(p.get("equipped_ship_skin") == "galaxy_hull", "painted")
	gw.close()
	await create_timer(1.0).timeout
	check(not is_instance_valid(gw), "the Gunwharf closes")
	print("yard menus ok" if bad == 0 else "yard menus: %d FAILED" % bad)
	main.queue_free()
	await _wait(3)
	quit(1 if bad > 0 else 0)


## A bar of this (Side.Climb draws its own words): how far along, or null.
func _bar(menu: Node, what: String) -> Variant:
	for n: Node in menu.find_children("", "Control", true, false):
		if n is Side.Climb and (n as Side.Climb).what == what:
			return [(n as Side.Climb).have, (n as Side.Climb).want]
	return null


func _wait(n: int = 4) -> void:
	for f: int in n:
		await process_frame


## Press the first button that says this (its own words, or a label on it);
## the words must start with it.
func _press(menu: Node, words: String) -> void:
	# One that says exactly this first: "Ang" is not "Anglerr".
	for exact: bool in [true, false]:
		for b: Button in menu.find_children("", "Button", true, false):
			var says: Array = b.find_children("", "Label", true, false).map(func(l: Label) -> String: return l.text)
			says.append(b.text)
			if says.any(func(t: String) -> bool: return t == words if exact else t.begins_with(words)):
				check(not b.disabled, "\"%s\" can be pressed" % words)
				b.pressed.emit()
				await _wait()
				return
	check(false, "there is a \"%s\" to press" % words)


## Hold the pointer over the first button that says this.
func _hold(menu: Node, words: String) -> void:
	for b: Button in menu.find_children("", "Button", true, false):
		if b.text.begins_with(words) or b.find_children("", "Label", true, false).any(func(l: Label) -> bool: return l.text.begins_with(words)):
			b.mouse_entered.emit()
			return


func _says(menu: Node, words: String) -> bool:
	for l: Node in menu.find_children("", "Label", true, false):
		if (l as Label).text.contains(words):
			return true
	return menu.find_children("", "Button", true, false).any(func(b: Node) -> bool: return (b as Button).text.contains(words))
