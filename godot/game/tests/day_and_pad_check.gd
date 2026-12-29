extends SceneTree
## SEA DAYS, THE FIRST MORNING, A CONTROLLER IN A FIGHT, AND THE TIP AFTER A
## LOSS (Kong, 2026-12-29). Days turn at sunrise and thirty make a month; a new
## captain (and a new Charter) starts just after dawn and keeps that hour; a
## whole turn of a fight is played with pad buttons only; a loss says one
## thing that would make the ship stronger.
##   godot --headless --path godot/game -s tests/day_and_pad_check.gd


var bad: int = 0
var sea: Sea = null


func check(ok: bool, what: String) -> void:
	print("  %s: %s" % ["ok" if ok else "FAILED", what])
	if not ok:
		bad += 1


func _until(ok: Callable, secs: float) -> bool:
	var t0: float = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		if ok.call():
			return true
		await process_frame
	return ok.call()


func _stage() -> BattleStage:
	for c: Node in sea._hud_layer.get_children():
		if c is BattleStage and not c.is_queued_for_deletion():
			return c
	return null


func _press(b: JoyButton) -> void:
	for down: bool in [true, false]:
		var e: InputEventJoypadButton = InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
		await process_frame


func _days() -> void:
	var rise: float = SeaClock.CYCLE_MS * 3000.0 + SeaClock.SUNRISE_MS
	check(SeaClock.day(rise) == SeaClock.day(rise - 1.0) + 1, "a day turns at sunrise")
	check(SeaClock.month(rise) == 100 and SeaClock.month(rise + 30.0 * SeaClock.CYCLE_MS) == 101, "thirty make a month")
	check(SeaClock.next_month(rise) == "in 30 sea days" and SeaClock.next_month(rise + 29.0 * SeaClock.CYCLE_MS) == "at sunrise", "the next month is told in sea days")
	Clock.install(func() -> float: return rise + 1000.0)
	var puzzle: String = ChartRoom.week()
	var chips: String = Casino.day_start()
	check(puzzle > "w9999999", "the new months sort after the old dates and weeks")
	check(chips == Js.iso(rise), "the chip count starts over at sunrise")
	Clock.install(func() -> float: return rise + SeaClock.CYCLE_MS * 30.0 + 1000.0)
	check(ChartRoom.week() > puzzle and Casino.day_start() > chips, "and both move on")
	Clock.install(Callable())


func _init() -> void:
	_days()
	Captains.dir_override = "user://day_pad_captains"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Captains.make("Morning")
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	sea = main.get_child(main.get_child_count() - 1)
	var sky: Dictionary = SeaClock.at(Clock.now_ms())
	check(Clock.shift > 0.0 and is_equal_approx(Clock.shift, float(sea.session.save["sky_shift"])), "a new captain has their own hour")
	check(float(sky["darkness"]) == 0.0 and float(sky["t"]) > 0.7 and float(sky["t"]) < 0.8, "and it is morning (%.3f)" % float(sky["t"]))
	var again: Dictionary = SaveFile.deserialize(SaveFile.serialize(sea.session.save), [])
	check(is_equal_approx(float(again["save"]["sky_shift"]), Clock.shift), "the save keeps it")

	# A fight, on the pad alone.
	var p: Dictionary = sea.session.profile()
	p["ship_tier"] = 2.0
	p["raid_node_progress"] = { "cleared": ["intro"] }
	sea._campaign.refresh()
	sea._launch("reef_skirmish", "")
	check(await _until(func() -> bool: return _stage() != null and not _stage().b.is_empty() and not _stage()._busy, 20.0), "a fight opens")
	var bs: BattleStage = _stage()
	if not Battle.legal(bs.b, bs.b["seats"][bs.me])["fire"]:
		await _press(JOY_BUTTON_X)
		check(bs._plan.get("action") == "reload" or bs._busy, "X reloads")
		await _until(func() -> bool: return not bs._busy and Battle.legal(bs.b, bs.b["seats"][bs.me])["fire"], 20.0)
	await _press(JOY_BUTTON_A)
	check(Pad.on, "the pad is heard")
	check(await _until(func() -> bool: return not bs.find_children("", "AimBar", true, false).is_empty(), 4.0), "A fires: the aim bar comes up")
	var bar: AimBar = bs.find_children("", "AimBar", true, false)[0]
	await _until(func() -> bool: return false, 0.5)
	await _press(JOY_BUTTON_A)
	check(bar._done, "A locks the shot")
	check(await _until(func() -> bool: return not is_instance_valid(bs) or (not bs._busy and bs.find_children("", "AimBar", true, false).is_empty()), 20.0), "the turn plays")
	await _press(JOY_BUTTON_B)
	check(bs._busy or bs._plan.get("action") == "dodge", "B dodges")
	check(_stage() == bs and sea._chart == null and sea._locker == null, "and nothing else opened")
	check(await _until(func() -> bool: return not bs._busy, 20.0), "that turn plays too")
	var k: InputEventKey = InputEventKey.new()
	k.keycode = KEY_SHIFT
	k.pressed = true
	Input.parse_input_event(k)
	await process_frame
	await process_frame
	check(not Pad.on, "a key puts the keys back")

	# A card over the fight (a tide), with nothing picked on it: the pad picks.
	bs._busy = true
	var tide: Dictionary = Rules.data()["tides"][0] if Rules.data().get("tides") is Array else { "id": "x", "title": "A tide", "choices": [{ "id": "a", "label": "Take it", "description": "Good." }] }
	var tc: TideCard = TideCard.new()
	tc.tide = tide
	var got: Array = []
	tc.chosen.connect(func(id: String) -> void: got.append(id))
	bs.add_child(tc)
	await _until(func() -> bool: return false, 0.6)
	await _press(JOY_BUTTON_DPAD_LEFT)
	check(root.gui_get_focus_owner() is BaseButton, "the D-pad picks something on a card")
	await _press(JOY_BUTTON_A)
	check(await _until(func() -> bool: return not got.is_empty(), 3.0), "and A takes it")
	bs._busy = false

	# Lost: the line comes once she is home.
	var before: String = NextStep._last_tip
	await bs._lost()
	check(await _until(func() -> bool: return NextStep._last_tip != before, 10.0) or NextStep.stronger(sea.session.store, sea.session.uid) == "", "a loss brings a tip if there is one: %s" % NextStep._last_tip)
	await _until(func() -> bool: return _stage() == null, 12.0)
	# What it says for a ship with something to do.
	p["raid_items"] = [str(Rules.data()["raidItems"][0]["id"])]
	p["equipped_raid_items"] = []
	check(NextStep.to_fit(sea.session.store, sea.session.uid) and "raid item" in NextStep.stronger(sea.session.store, sea.session.uid), "an unmounted item is pointed out")
	p["raid_items"] = []
	p["doubloons"] = 1.0e9
	p["expedition_xp"] = 1.0e9
	var one: String = NextStep.stronger(sea.session.store, sea.session.uid)
	var two: String = NextStep.stronger(sea.session.store, sea.session.uid)
	check("afford" in one + two and two != one, "a rich captain is told what to buy, not the same thing twice")
	# The Esc menu, from the pad: opened, something picked, a page opened with A.
	await _until(func() -> bool: return _stage() == null and not sea._hud.busy(), 15.0)
	await _press(JOY_BUTTON_START)
	check(main._menu_layer != null and is_instance_valid(main._menu_layer), "Start opens the menu")
	await _until(func() -> bool: return false, 0.5)
	if root.gui_get_focus_owner() == null:
		await _press(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner() is BaseButton, "with something picked on it")
	await _press(JOY_BUTTON_A)
	check(await _until(func() -> bool: return not is_instance_valid(main._menu_layer) or main._menu_layer == null or main._menu_layer.is_queued_for_deletion() or main._menu_layer.get_child_count() == 0 or main._menu_layer.get_child(0).get_child_count() > 0, 3.0), "and A presses it")
	print("DAY AND PAD: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(0 if bad == 0 else 1)
