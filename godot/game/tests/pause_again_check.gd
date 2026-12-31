extends SceneTree
## Esc shuts the pause menu and the settings, also for a captain taken up
## again from the title (2026-12-31: the second sea took every Esc).
##   godot --headless --path . -s tests/pause_again_check.gd

var bad: int = 0


func _init() -> void:
	Captains.dir_override = "user://test_pause_again"
	Prefs.path = "user://test_pause_again/prefs.cfg"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Captains.dir_override))
	Main.straight_to_sea = true
	var m: Main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await _wait(60)
	for round_n: int in 2:
		var at: String = "first time out" if round_n == 0 else "out again"
		# (A new captain is met by something first: that is shut on the way.)
		for i: int in 6:
			if not m.menu_open():
				await _esc()
		check(m.menu_open(), "%s: Esc opens the menu" % at)
		if not m.menu_open():
			break
		var pm: PauseMenu = m._menu_layer.get_child(0)
		pm._settings()
		pm._settings()
		check(_sheets(pm) == 1, "%s: one settings page, however often it is asked for" % at)
		await _esc()
		check(_sheets(pm) == 0 and m.menu_open(), "%s: Esc shuts the settings and leaves the menu" % at)
		await _esc()
		check(not m.menu_open(), "%s: Esc shuts the menu" % at)
		if round_n == 0:
			var s: Session = (m._screen as Sea).session
			m._sea(Session.new(s.save, s.carried), false)
			await _wait(60)
	print("  pause again: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(0 if bad == 0 else 1)


func _sheets(pm: Node) -> int:
	return pm.get_children().filter(func(n: Node) -> bool: return n is SettingsSheet).size()


func _wait(n: int) -> void:
	for i: int in n:
		await process_frame


func _esc() -> void:
	for down: bool in [true, false]:
		var e: InputEventKey = InputEventKey.new()
		e.keycode = KEY_ESCAPE
		e.physical_keycode = KEY_ESCAPE
		e.pressed = down
		Input.parse_input_event(e)
	var t: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 700:
		await process_frame


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)
