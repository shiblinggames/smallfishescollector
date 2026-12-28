extends SceneTree
## THE TITLE SCREEN, PRESSED (Godot port): a captain picked and played, a new
## one named and colored, one retired after asking, a Charter founded, hosted
## and a berth released, a friend's joined, a remembered one refused and
## forgotten. Its captains and Charters are its own, never this machine's.
##
##   godot --headless --path godot/game -s tests/title_check.gd

var bad: int = 0
var got: Array = []


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://title_check"
	Charter.dir_override = "user://title_check_crewed/charters"
	DirAccess.remove_absolute("user://title_check_crewed/joined_charters.cfg")
	InputMap.add_action("fish_back")
	for d: String in [Captains.dir_override, Charter.dir_override]:
		if DirAccess.dir_exists_absolute(d):
			for f: String in DirAccess.get_files_at(d):
				DirAccess.remove_absolute("%s/%s" % [d, f])
	await process_frame
	await _alone()
	await _friends()
	print("title ok" if bad == 0 else "title: %d wrong" % bad)
	quit(0 if bad == 0 else 1)


func _open() -> Title:
	var t: Title = Title.new()
	got = []
	t.play.connect(func(id: String) -> void: got = ["play", id])
	t.new_captain.connect(func(n: String, c: String) -> void: got = ["new", n, c])
	t.host.connect(func(id: String) -> void: got = ["host", id])
	t.found.connect(func(n: String, h: bool, w: String, c: String) -> void: got = ["found", n, h, w, c])
	t.join.connect(func(a: String, w: String) -> void: got = ["join", a, w])
	t.rejoin.connect(func(id: String) -> void: got = ["rejoin", id])
	root.add_child(t)
	return t


func _alone() -> void:
	var t: Title = _open()
	await _wait()
	check(t._tab == "alone" and _says(t, "New captain") and _boxes(t).size() == 1, "with no captains, a new one is asked for")
	var nm: LineEdit = _boxes(t)[0]
	nm.text = "Anna"
	nm.text_changed.emit("Anna")
	_press(t, "blue")
	await _wait()
	check(_boxes(t)[0].text == "Anna", "a color keeps the name")
	_press(t, "Set sail")
	check(got == ["new", "Anna", "blue"], "and she sets sail with both")
	t.free()

	Captains.make("Anna")
	var ben: Session = Captains.make("Ben")
	t = _open()
	await _wait()
	var id: String = ben.profile()["id"]
	_press(t, id)
	await _wait()
	check(_says(t, "Fishing") and _says(t, "Navigation"), "a captain's numbers stand by them")
	_press(t, "Play")
	check(got == ["play", id], "Play sails them")
	_press(t, "retire|" + id)
	await _wait()
	check(Captains.list().size() == 2 and _button(t, "Retire Ben for good?") != null, "Retire asks once")
	var esc: InputEventAction = InputEventAction.new()
	esc.action = "fish_back"
	esc.pressed = true
	t._unhandled_input(esc)
	await _wait()
	check(_button(t, "Retire Ben for good?") == null and not t.is_queued_for_deletion(), "Escape takes it back and stays")
	for k: int in 2:
		_press(t, "retire|" + id)
		await _wait()
	check(Captains.list().size() == 1 and _button(t, id) == null, "and the second press retires him")
	t.note = "The Charter dropped."
	await _wait()
	check(_says(t, "The Charter dropped."), "a word from the game is shown")
	t.free()


func _friends() -> void:
	var t: Title = _open()
	await _wait()
	_press(t, "friends")
	await _wait()
	check(_boxes(t).size() == 2, "with no Charters, one is started")
	_press(t, "Start it")
	await _wait()
	check(got.is_empty() and _says(t, "Name the Charter first."), "a Charter wants a name")
	_boxes(t)[0].text = "The Salt Ledger"
	_boxes(t)[0].text_changed.emit("The Salt Ledger")
	_boxes(t)[1].text = "Anna"
	_boxes(t)[1].text_changed.emit("Anna")
	_press(t, "hardcore")
	await _wait()
	check(_boxes(t)[0].text == "The Salt Ledger" and _boxes(t)[1].text == "Anna", "Hardcore keeps both names")
	_press(t, "Start it")
	check(got == ["found", "The Salt Ledger", true, "Anna", "default"], "and it is founded as it was filled in")
	t.reopen_found("The Salt Ledger", true, "Anna", "pink")
	await _wait()
	check(_boxes(t)[0].text == "The Salt Ledger" and t._color == "pink", "one that could not open comes back as it was")
	_press(t, "join")
	await _wait()
	_boxes(t)[1].text = ""
	_press(t, "Join")
	await _wait()
	check(got[0] != "join" and _says(t, "Name your captain first."), "a blank name does not join")
	_boxes(t)[0].text = "192.168.1.39:24651"
	_boxes(t)[1].text = "Cal"
	_press(t, "Join")
	check(got == ["join", "192.168.1.39:24651", "Cal"], "a named one does")
	t.reopen_join("10.0.0.7", "Cal", "Nobody answered.")
	await _wait()
	check(_boxes(t)[0].text == "10.0.0.7" and _says(t, "Nobody answered."), "a failed join comes back with why")
	t.free()

	var mine: String = SteamLayer.player_key()
	var c: Charter = Charter.found("The Long Haul", true, mine, "Anna")
	c.add_member("ben-key", "Ben")
	var cid: String = c.id()
	c.write()
	c.flush()
	c.close()
	Charter.remember("far", { "name": "The Way Home", "founder": "Cal", "captain": "Anna", "addr": "10.0.0.9", "at": Time.get_unix_time_from_system() })
	t = _open()
	await _wait()
	check(t._tab == "friends", "the tab left open is the one that opens")
	_press(t, "ch:" + cid)
	await _wait()
	check(_says(t, "2 of 4") and _says(t, "Lives left") and _says(t, "Open"), "its crew, lives and open berths")
	_press(t, "Host")
	check(got == ["host", cid], "its founder hosts it")
	for k: int in 2:
		check(_says(t, "2 of 4"), "Ben is aboard until the second press")
		_press(t, "release|%s|ben-key" % cid)
		await _wait()
	check(_says(t, "1 of 4") and _says(t, "Released: Ben"), "then his berth is free")
	_press(t, "re:far")
	await _wait()
	_press(t, "Rejoin")
	check(got == ["rejoin", "far"], "a friend's is rejoined")
	t.card_note("far", "The founder said no.")
	await _wait()
	check(_says(t, "The founder said no."), "why it was refused stands with it")
	for k: int in 2:
		_press(t, "forget|far")
		await _wait()
	check(_button(t, "re:far") == null, "and it can be forgotten")
	t.free()


func _wait() -> void:
	for f: int in 3:
		await process_frame


func _all(n: Node, out: Array = []) -> Array:
	out.append(n)
	for c: Node in n.get_children():
		_all(c, out)
	return out


func _boxes(t: Node) -> Array:
	return _all(t).filter(func(n: Node) -> bool: return n is LineEdit)


func _says(t: Node, words: String) -> bool:
	return _all(t).any(func(n: Node) -> bool: return n is Label and (n as Label).text.contains(words))


## The button with this key, or these words.
func _button(t: Node, what: String) -> Button:
	for n: Node in _all(t):
		if n is Button and (str(n.get_meta("key", "")) == what or (n as Button).text == what):
			return n
	return null


func _press(t: Node, what: String) -> void:
	var b: Button = _button(t, what)
	check(b != null and not b.disabled, "%s can be pressed" % what)
	if b != null:
		b.pressed.emit()
