extends SceneTree
## THE ESC MENU AND THE SETTINGS, PRESSED (Godot port): every setting shown
## by name alone, a volume, a switch and a choice changed and kept, every tab
## opened, the menu resumed, and leaving a Charter asking before it goes. It
## keeps its settings in a file of its own, never this machine's.
##
##   godot --headless --path godot/game -s tests/settings_menus_check.gd

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://settings_menus_check"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Prefs.path = Captains.dir_override + "/prefs.cfg"
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	await _settings(sea.session)
	await _pause(sea.session)
	print("settings menus ok" if bad == 0 else "settings menus: %d wrong" % bad)
	quit(0 if bad == 0 else 1)


func _settings(session: Session) -> void:
	for key: String in GameSettings.DEFAULTS:
		check(SettingsSheet.WHAT.has(key), "%s is on the page" % key)
	GameSettings.set_value("window_mode", "windowed")
	# From the title there is no captain, so no bite timer.
	var s: SettingsSheet = SettingsSheet.new()
	s._tab = "play"
	root.add_child(s)
	await _wait()
	check(_of(s, "bite_timer", "Switch") == null, "no bite timer without a captain")
	s.close()
	for side: bool in [true, false]:
		s = SettingsSheet.new()
		s.session = session
		s.night = side
		root.add_child(s)
		await _wait()
		for tab: String in SettingsSheet.TABS:
			s._tab = tab
			s._paint()
			for key: String in SettingsSheet.TABS[tab]:
				var w: Array = SettingsSheet.WHAT[key]
				if key != "window_size":
					check(_says(s, w[0]) and (w[1] == "" or _says(s, w[1])), "%s is named" % key)
			# (A scroll area has two of its own, for its edges.)
			check(s._scroll.find_children("", "TextureRect", true, false).all(func(n: Node) -> bool: return n.get_parent() is ScrollContainer), "no pictures in %s" % tab)
			await _wait(2)
			check(s._scroll.get_v_scroll_bar().max_value <= s._scroll.size.y + 1.0, "%s fits without scrolling" % tab)
		s._tab = "controls"
		s._paint()
		check(_says(s, "At sea") and _says(s, "In a fight"), "the keys are listed")
		s._tab = "about"
		s._paint()
		check(_says(s, GameSettings.build()) and _says(s, "Godot Engine"), "the build and the credits")
		s.close()
	s = SettingsSheet.new()
	s.session = session
	root.add_child(s)
	await _wait()
	# A volume.
	var sl: SettingsSheet.Slide = _of(s, "vol_music", "Slide")
	check(sl != null, "the music has a volume")
	sl.value = 0.35
	await _wait()
	check(is_equal_approx(float(GameSettings.value("vol_music")), 0.35) and _says(s, "35%"), "the volume is kept and shown")
	# A choice: it stands picked and keeps the focus.
	s._tab = "display"
	s._paint()
	_say(s, "60").pressed.emit()
	await _wait()
	check(int(GameSettings.value("fps_cap")) == 60 and _say(s, "60").under and _say(s, "60").has_focus(), "the frame limit is kept and shown")
	check(_say(s, "1280×720") != null, "a window has a size")
	_say(s, "Borderless").pressed.emit()
	await _wait()
	check(_say(s, "1280×720") == null, "a full screen has none")
	# Switches: this machine's and this captain's.
	s._tab = "play"
	s._paint()
	for key: String in ["rumble", "bite_timer", "combat_log_open"]:
		var had: bool = bool(s._now(key))
		(_of(s, key, "Switch") as Button).button_pressed = not had
		await _wait(8)
		check(bool(s._now(key)) == not had and (_of(s, key, "Switch") as Button).button_pressed == not had, "%s turns over" % key)
	check(session.profile().get("show_wait_timer") == false, "the bite timer is the captain's own")
	var out: Array = [false]
	s.closed.connect(func() -> void: out[0] = true)
	s.close()
	check(out[0], "it closes")


func _pause(session: Session) -> void:
	var gone: Array = []
	var m: PauseMenu = await _menu(session, gone)
	for t: String in ["Resume", "Settings", "Captains", "Quit to Desktop"]:
		check(_says(m, t), "\"%s\" is there" % t)
	check(_says(m, "Navigation"), "it says where you stand")
	_word(m, "settings").pressed.emit()
	await _wait()
	check(m.get_children().any(func(n: Node) -> bool: return n is SettingsSheet), "the settings open over it")
	_word(m, "resume").pressed.emit()
	check(gone == ["resumed"], "resume goes back")
	# Alone, Captains goes at once; in a Charter it asks first.
	gone.clear()
	m = await _menu(session, gone)
	_word(m, "leave").pressed.emit()
	check(gone == ["captains"], "alone, Captains goes at once")
	gone.clear()
	m = await _menu(session, gone, "Ben goes back to port.")
	_word(m, "leave").pressed.emit()
	await _wait()
	check(gone.is_empty() and _says(m, "Ben goes back to port.") and _says(m, "Close the Charter?"), "leaving a Charter asks")
	check(_word(m, "leave").has_focus(), "and stays under your thumb")
	_word(m, "quit").pressed.emit()
	await _wait()
	check(gone.is_empty() and _says(m, "Quit to Desktop?") and not _says(m, "Close the Charter?"), "quitting asks for itself")
	_word(m, "leave").pressed.emit()
	await _wait()
	check(gone.is_empty(), "and leaving asks again")
	_word(m, "leave").pressed.emit()
	check(gone == ["captains"], "the second press goes")


func _menu(session: Session, gone: Array, ask: String = "") -> PauseMenu:
	var m: PauseMenu = PauseMenu.new()
	m.session = session
	if ask != "":
		m.captains_label = "Close the Charter"
		m.leave_ask = ask
		m.quit_ask = ask
	m.resumed.connect(func() -> void: gone.append("resumed"))
	m.on_captains = func() -> void: gone.append("captains")
	root.add_child(m)
	await _wait()
	return m


func _word(m: PauseMenu, key: String) -> Button:
	for n: Node in m._field.find_children("", "Button", true, false):
		if n is Side.Row and n.get_meta("key", "") == key:
			return n
	return null


func _say(s: SettingsSheet, words: String) -> Side.Say:
	for n: Node in s._scroll.find_children("", "Button", true, false):
		if n is Side.Say and (n as Button).text == words:
			return n
	return null


## The control of a setting: "Slide" or "Switch".
func _of(s: SettingsSheet, key: String, kind: String) -> Control:
	for n: Node in s._scroll.find_children("", "Control", true, false):
		if n.get_meta("key", "") == key and (n is SettingsSheet.Slide if kind == "Slide" else n is SettingsSheet.Switch):
			return n
	return null


func _wait(n: int = 3) -> void:
	for f: int in n:
		await process_frame


func _says(b: Node, words: String) -> bool:
	return b.find_children("", "Label", true, false).any(func(l: Node) -> bool: return (l as Label).text.contains(words))
