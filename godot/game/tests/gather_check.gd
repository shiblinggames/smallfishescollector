extends SceneTree
## HOLD TO GATHER (game/gather.gd) in the real sea: a tap only says how, a hold
## brings logs aboard, letting go keeps the rest there, holding on empties the
## isle; by the key, by the mouse on the button and by the pad.
##   godot --headless --path godot/game -s tests/gather_check.gd

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func until(cond: Callable, seconds: float) -> bool:
	var end: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while not cond.call():
		await process_frame
		if Time.get_ticks_msec() > end:
			return false
	return true


func press(e: InputEvent, down: bool) -> void:
	e.set("pressed", down)
	Input.parse_input_event(e)


func _init() -> void:
	Captains.dir_override = "user://gather_captains"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	var p: Dictionary = sea.session.profile()
	p["fishing_xp"] = float(Rules.data()["xpTable"][90])
	var far: Array = (Rules.data()["isles"] as Array).filter(func(i: Dictionary) -> bool: return i["band"] == "deep")
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_E
	key.physical_keycode = KEY_E
	var pad: InputEventJoypadButton = null
	for e: InputEvent in InputMap.action_get_events("reach"):
		if e is InputEventJoypadButton:
			pad = InputEventJoypadButton.new()
			pad.button_index = (e as InputEventJoypadButton).button_index
	check(pad != null, "the pad has a button for it")
	var ways: Dictionary = { "key": key, "pad": pad, "mouse": null }
	var n: int = 0
	for way: String in ways:
		var isle: Dictionary = far[n]
		n += 1
		sea._boat.position = Vector2(float(isle["x"]), float(isle["y"]) + float(isle["r"]) + 60.0)
		(sea.session.save["discoveries"] as Array).append(isle["id"])
		check(await until(func() -> bool: return sea._hud._reach_btn.visible and sea._hud._reach_text == "Hold to gather timber", 4.0), "%s: the button offers it (%s)" % [way, sea._hud._reach_text])
		var full: float = HomeWorks.isle_left(sea.session.store, sea.session.uid, isle)
		var had: float = Js.num(p.get("timber"))
		var hold: Callable = func(down: bool) -> void:
			if ways[way] != null:
				press(ways[way], down)
				return
			var m: InputEventMouseButton = InputEventMouseButton.new()
			m.button_index = MOUSE_BUTTON_LEFT
			m.position = sea._hud._reach_btn.get_global_rect().get_center()
			m.global_position = m.position
			m.pressed = down
			root.push_input(m, true)
		hold.call(true)
		await process_frame
		hold.call(false)
		await create_timer(1.2).timeout
		check(Gather.running(sea) == null and Js.num(p.get("timber")) == had, "%s: a tap takes nothing" % way)
		hold.call(true)
		check(await until(func() -> bool: return Gather.running(sea) != null and Gather.running(sea).got >= 2, 6.0), "%s: held, logs come aboard" % way)
		hold.call(false)
		await create_timer(0.6).timeout
		var some: float = Js.num(p.get("timber")) - had
		check(some >= 2.0 and some < full and HomeWorks.isle_left(sea.session.store, sea.session.uid, isle) == full - some, "%s: let go, the rest stays (%s of %s)" % [way, some, full])
		hold.call(true)
		check(await until(func() -> bool: return HomeWorks.isle_left(sea.session.store, sea.session.uid, isle) == 0.0, 9.0), "%s: held to the end" % way)
		await create_timer(0.5).timeout
		hold.call(false)
		check(Js.num(p.get("timber")) == had + full and Gather.running(sea) == null, "%s: all of it aboard (%s)" % [way, Js.num(p.get("timber")) - had])
		await create_timer(0.3).timeout
		check(sea._hud._reach_text.begins_with("Look again"), "%s: then it is only a look (%s)" % [way, sea._hud._reach_text])
	print("gather check: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(0 if bad == 0 else 1)
