extends SceneTree
## THE DIVE'S ENTRY SCREEN, PRESSED (Godot port): the dive, the Locker, the
## Codex and the Records of both descents, alone and in a line of two. The
## rules themselves are tests/gauntlet_check.gd's.
##
##   godot --headless --path godot/game -s tests/dive_entry_check.gd

var bad: int = 0
var sea: Sea
var p: Dictionary


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://dive_entry_check"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	sea = main.get_child(main.get_child_count() - 1)
	p = sea.session.profile()
	p["expedition_xp"] = 3000000.0
	p["ship_tier"] = 6.0
	p["gauntlet_fathoms"] = 1000.0
	p["gauntlet_deepest"] = 9.0
	p["dons_gauntlet_deepest"] = 5.0
	var db: CaptainStore = sea.session.store
	var cl: Array = []
	for n: Dictionary in Campaign.nodes():
		if n["type"] == "raid":
			db.add_clear(sea.session.uid, str(n["raidId"]), 200000.0)
		elif n["type"] == "skirmish":
			p["has_completed_practice_raid"] = true
		else:
			cl.append(n["id"])
	p["raid_node_progress"] = { "cleared": cl, "choices": {} }
	sea._campaign.refresh()

	# Every perk and lure has a picture of its own that is really there.
	for v: String in ["davy", "don"]:
		for u: Dictionary in Gauntlet.upgrades_for(v):
			check(DiveLocker.ART.has(DiveLocker.stem(str(u["id"]))) and DiveLocker.tex_of(str(u["id"])) != null, "%s has a picture" % u["id"])

	# ── Alone, at Davy's ──
	var e: GauntletEntry = await _call("davy")
	if e == null:
		check(false, "the entry screen opens")
		quit(1)
		return
	check(_says(e, "Davy Jones") and _says(e, "your deepest") and _has(e, "Dive"), "alone, the host, your ship and Dive")
	check(_button(e, "", "Co-op").disabled, "Co-op waits for a Charter")
	check(not _says(e, "Held dive"), "nothing held, nothing offered")
	await _tab(e, "Locker")
	await _press(e, "Diving Bell")
	await _tag(e, "Buy for 45 Fathoms")
	check(Js.list(p["gauntlet_upgrades"]).has("diving_bell") and p["gauntlet_fathoms"] == 955.0, "a perk is bought with Fathoms")
	await _tag(e, "Switch it off")
	check(Js.list(p["gauntlet_upgrades_off"]).has("diving_bell") and _has(e, "Switch it on"), "and switched off")
	await _tag(e, "Switch it on")
	check(not Js.list(p["gauntlet_upgrades_off"]).has("diving_bell"), "and on")
	await _press(e, "Swift Sails")
	check(_button(e, "Opens at depth 12").disabled and _says(e, "Your deepest here is 9"), "one too deep says how deep")
	await _press(e, "Golden Lure")
	await _tag(e, "Buy for 20 Fathoms")
	check(Js.num((sea.session.save["bait"] as Dictionary).get("golden")) == 5.0, "lures come by the bundle")
	await _tab(e, "Codex")
	check(_says(e, "0 of 19 found") and _says(e, "Not found yet") and not _says(e, "Thermal Shock"), "what is not found is not named")
	await _tab(e, "Records")
	check(_says(e, "No dive yet"), "no dive, nothing to tell")
	await _press(e, "Deepest solo")
	await _tab(e, "The Dive")
	await _tag(e, "Leave")
	await _until(func() -> bool: return _entry() == null)
	check(_entry() == null and sea.stage == null, "leaving goes back to the sea")

	# ── The Don's, with things found, a dive on record and one held ──
	p["dons_gauntlet_upgrades"] = ["dg_hp"]
	p["gauntlet_confluences_seen"] = ["thermal_shock"]
	p["dons_gauntlet_last_run"] = { "depth": 17.0, "boons": { "wildfire": 2.0 }, "taken": ["thermal_shock"], "takenCv": [], "marks": [1.0], "curses": { "crushing_depth": 1.0 }, "stats": { "shots": 10.0, "crits": 5.0, "dmgDealt": 900.0, "dmgTaken": 80.0, "highestHit": 142.0 }, "crew": ["Ben"], "banked": true, "pot": 9240.0, "at": "2026-10-03T21:00:00.000Z", "ms": 60000.0 }
	p["gauntlet_held"] = { "don": { "status": "held", "depth": 12.0, "pot": 4410.0, "mode": "solo", "keys": ["me"], "names": { "me": "You" }, "at": "2026-10-03T21:00:00.000Z" } }
	e = await _call("don")
	await _press(e, "Held dive")
	check(_says(e, "Resuming at depth 12") and _has(e, "Resume") and _has(e, "End it"), "a held dive is taken up again, or ended")
	await _press(e, "Solo")
	check(_has(e, "Dive") and not _has(e, "End it"), "or left for a new one")
	await _tab(e, "Locker")
	await _press(e, "Deep Lungs")
	check(_says(e, "On, 1 of 3") and _says(e, "Next, Deep Lungs II"), "a perk in steps is one picture, with its next step")
	await _tag(e, "Buy for 240 Fathoms")
	check(Js.list(p["dons_gauntlet_upgrades"]).has("dg_hp_2") and _says(e, "On, 2 of 3"), "the next step is bought")
	await _tag(e, "Switch it off")
	check(Js.list(p["dons_gauntlet_upgrades_off"]).size() == 2, "all its steps switch off together")
	for b: Node in e.find_children("", "Button", true, false):
		if b.get_meta("key", "") == "switch/dg_hp":
			(b as Button).button_pressed = true
			break
	await _wait()
	check(Js.list(p["dons_gauntlet_upgrades_off"]).is_empty() and _says(e, "On, 2 of 3"), "and its own switch turns them all on again")
	await _tab(e, "Codex")
	check(_says(e, "Thermal Shock") and _says(e, "Permafrost") and _says(e, "Wildfire"), "a synergy found shows its two halves")
	await _tab(e, "Records")
	check(_says(e, "Depth 17") and _says(e, "Banked 9,240") and _says(e, "142"), "the last dive is told back")
	await _tag(e, "Leave")
	await _until(func() -> bool: return _entry() == null)

	# ── In a line of two: Anna calls, Ben is not ready yet ──
	var t: GauntletTable = GauntletTable.new()
	root.add_child(t)
	var card: Dictionary = RaidTable.card_of(sea.session, "")
	var ben: Dictionary = { "key": "b", "name": "Ben", "ready": false, "card": card }
	var st0: Dictionary = { "phase": "muster", "seq": 1.0, "variant": "davy", "by": "a", "mode": "coop", "resume": false, "held": {}, "members": [{ "key": "a", "name": "Anna", "ready": true, "card": card }], "crew": [{ "key": "b", "name": "Ben", "can": "", "state": "" }] }
	t._state(st0)
	e = GauntletEntry.new()
	e.sea = sea
	e.table = t
	e.my_key = "a"
	sea._hud_layer.add_child(e)
	await _wait()
	check(_button(e, "Dive").disabled and _says(e, "needs a second captain") and _has(e, "Invite") and _has(e, "Disband"), "Co-op alone says what it needs")
	var st1: Dictionary = st0.duplicate(true)
	st1["members"].append(ben)
	st1["crew"] = []
	st1["seq"] = 2.0
	t._state(st1)
	await _wait()
	check(_button(e, "Dive").disabled and _says(e, "Waiting on Ben"), "the caller waits on whoever is not ready")
	for tab: String in ["Locker", "Codex", "Records"]:
		await _tab(e, tab)
		check(_button(e, "Dive") != null and e.find_children("", "Control", true, false).filter(func(n: Node) -> bool: return n is ReadyScreen.On).size() == 2, "who is ready stays along the foot of the %s" % tab)
	var st2: Dictionary = st1.duplicate(true)
	st2["members"][1]["ready"] = true
	st2["seq"] = 3.0
	t._state(st2)
	await _wait()
	check(not _button(e, "Dive").disabled and e._tab == "records", "all ready, she can dive from any page")
	var st3: Dictionary = st2.duplicate(true)
	st3["seq"] = 4.0
	st3["count"] = { "n": 1.0, "secs": 3.0 }
	st3["left"] = 3.0
	t._state(st3)
	await _wait()
	check(not _has(e, "Dive") and _has(e, "Disband"), "the count stands where the button was, with the way out open")
	t._state({ "phase": "done", "seq": 5.0, "result": "called off" })
	var id: int = e.get_instance_id()
	await _until(func() -> bool: return not is_instance_id_valid(id))
	check(not is_instance_id_valid(id), "called off, it closes")

	# ── The Codex from inside a dive ──
	var cx: GauntletCodex = GauntletCodex.new()
	cx.profile = p
	cx.run_cap = { "boons": { "permafrost": 1.0, "wildfire": 2.0 }, "taken": [], "takenCv": [] }
	sea._hud_layer.add_child(cx)
	await _wait()
	check(_says(cx, "Thermal Shock") and _says(cx, "Ready. A draft will offer it.") and _says(cx, "One away"), "in a dive, what these powers make")
	await _tab(cx, "All synergies")
	check(_says(cx, "1 of 19 found"), "and all of them")
	id = cx.get_instance_id()
	cx.close()
	await _until(func() -> bool: return not is_instance_id_valid(id))
	check(not is_instance_id_valid(id), "the Codex closes")
	print("dive entry ok" if bad == 0 else "dive entry: %d FAILED" % bad)
	main.queue_free()
	t.queue_free()
	await _wait(3)
	quit(1 if bad > 0 else 0)


func _entry() -> GauntletEntry:
	for n: Node in sea._hud_layer.get_children():
		if n is GauntletEntry and not Motion.closing(n as Control):
			return n
	return null


func _call(v: String) -> GauntletEntry:
	sea._boat.position = GauntletTable.maelstrom_of(v) + Vector2(-1150, 950)
	sea.open_gauntlet(v)
	await _until(func() -> bool: return _entry() != null)
	await _wait()
	return _entry()


func _tab(menu: Node, words: String) -> void:
	for n: Node in menu.find_children("", "Button", true, false):
		if n is Side.Say and (n as Side.Say).text == words:
			(n as Side.Say).pressed.emit()
			await _wait()
			return
	check(false, "there is a \"%s\" tab" % words)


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
