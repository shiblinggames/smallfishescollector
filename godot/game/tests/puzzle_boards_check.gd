extends SceneTree
## THE CAMPAIGN'S PUZZLE BOARDS, PLAYED (Godot port): each of the five opened,
## worked with the mouse and the keys, solved, its reveal read and logged; a
## spent budget and putting one down. The rules are tests/puzzle_check.gd's.
##
##   godot --headless --path godot/game -s tests/puzzle_boards_check.gd

var bad: int = 0
var said: Array = []


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	await process_frame
	# The sailing keys, as game/main.gd binds them.
	for k: Array in [["sail_up", KEY_UP], ["sail_down", KEY_DOWN], ["sail_left", KEY_LEFT], ["sail_right", KEY_RIGHT]]:
		if not InputMap.has_action(k[0]):
			InputMap.add_action(k[0])
			var ev: InputEventKey = InputEventKey.new()
			ev.physical_keycode = k[1]
			InputMap.action_add_event(k[0], ev)
	for n: String in ["beacon_lit", "beacon", "dial", "hand", "crate", "crate_on", "wall", "mark", "lantern", "lens", "lens_lit", "prism", "mirror", "rock", "bar", "bolt"]:
		check(PuzzleBoard.art(n) != null, "the piece %s is painted" % n)

	# The beacons: one press from done.
	var b: PuzzleBoard = await _open(Campaign.node("smugglers_chart")["puzzle"])
	var all: Array = []
	all.resize(16)
	all.fill(true)
	b.set("_lit", b.call("tap", all, 4, 4, 5))
	b.words()
	check(_says(b, "11 of 16"), "the beacons are counted")
	_click(b, b.call("_centre", 5))
	check(b.won and _says(b, "16 of 16"), "the last press lights the chain")
	await _finish(b, "The beacons hold")

	# The dials.
	b = await _open(Campaign.node("gullet_cipher")["puzzle"])
	b.set("_turned", [0, 2, 2, 2, 0])
	b.words()
	check(_says(b, "2 of 5"), "the seals are counted")
	_click(b, b.call("_centre", 2))
	check(b.won, "the last turn seals the row")
	await _finish(b, "The seals line up")

	# The mirrors: a miss, then every mirror turned by hand.
	b = await _open(Campaign.node("coffers_lens")["puzzle"])
	_press(b, "Fire the lantern")
	await _until(func() -> bool: return not b.get("_firing"))
	check(not b.won and _says(b, "Lit 0 of 3") and _says(b, "Fire again"), "a miss says how many it lit")
	for k: String in ["3,0", "1,5", "1,7", "6,5", "6,1"]:
		_click(b, b.call("_centre", k))
	_press(b, "Fire")
	await _until(func() -> bool: return b.won)
	check(b.won and _says(b, "3 of 3"), "the beam lights every lens")
	await _finish(b, "The beam lands true")

	# The hold: a budget spent, then two rooms.
	b = await _open({ "kind": "cargo", "reveal": "Every crate is home.", "cargo": { "rooms": [{ "moveBudget": 3, "grid": ["######", "#@$ .#", "######"] }, { "moveBudget": 9, "grid": ["#####", "#@$.#", "#####"] }] } })
	check(b.canvas.get_child_count() == 1, "you stand in the hold")
	_key(b, KEY_RIGHT)
	check(_says(b, "2") and not _tag(b, "Undo").disabled, "a step costs a move and can be taken back")
	_press(b, "Undo")
	check(int(b.get("_moves")) == 0, "Undo gives the move back")
	_key(b, KEY_RIGHT)
	_key(b, KEY_LEFT)
	_key(b, KEY_RIGHT)
	check(b.get("_busy"), "a spent budget stops the hold")
	await _until(func() -> bool: return not b.get("_busy"))
	check(int(b.get("_moves")) == 0 and not b.won, "and it starts over")
	_key(b, KEY_RIGHT)
	_key(b, KEY_RIGHT)
	await _until(func() -> bool: return int(b.get("_room_i")) == 1 and not b.get("_busy"))
	check(_says(b, "2 of 2"), "the next hold comes up")
	_key(b, KEY_RIGHT)
	await _until(func() -> bool: return b.won)
	await _finish(b, "Every crate is home.")

	# The lock: a bar dragged down out of the bolt's row.
	b = await _open({ "kind": "tumbler", "tumbler": { "stages": [{ "moveBudget": 4, "grid": ["ZZ.Q", "...Q", "...."] }] } })
	var cell: float = float(b.get("CELL"))
	_mouse(b, Vector2(3.5, 0.5) * cell, true)
	var mm: InputEventMouseMotion = InputEventMouseMotion.new()
	mm.position = Vector2(3.5, 1.6) * cell
	b.board_input(mm)
	_mouse(b, mm.position, false)
	check(b.get("_bolt_out") and _says(b, "3"), "the bar is out of the way and the bolt runs")
	await _until(func() -> bool: return b.won)
	await _finish(b, "Cracked. Log it")

	# Put down.
	b = await _open(Campaign.node("smugglers_chart")["puzzle"])
	_press(b, "Leave")
	await _wait()
	check(said == [false] and not is_instance_valid(b), "Leave puts it down unsolved")
	print("puzzle boards ok" if bad == 0 else "puzzle boards: %d wrong" % bad)
	quit(0 if bad == 0 else 1)


func _open(pz: Dictionary) -> PuzzleBoard:
	said = []
	var b: PuzzleBoard = PuzzleBoard.make(pz)
	b.finished.connect(func(ok: bool) -> void: said.append(ok))
	root.add_child(b)
	await _wait()
	return b


## The reveal comes up on the field, and Log it closes the board as solved.
func _finish(b: PuzzleBoard, words: String) -> void:
	await _until(func() -> bool: return _says(b, words))
	check(_says(b, words), "the reveal says \"%s\"" % words)
	if _tag(b, "Log it") == null:
		check(false, "there is a Log it")
		b.free()
		return
	_press(b, "Log it")
	await _wait()
	check(said == [true] and not is_instance_valid(b), "logged as solved")


func _click(b: PuzzleBoard, at: Vector2) -> void:
	_mouse(b, at, true)
	_mouse(b, at, false)


func _mouse(b: PuzzleBoard, at: Vector2, down: bool) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	b.board_input(e)


func _key(b: PuzzleBoard, k: Key) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	b.on_key(e)


func _tag(b: PuzzleBoard, words: String) -> Button:
	for n: Node in b.find_children("", "Button", true, false):
		if (n as Button).text.begins_with(words):
			return n
	return null


func _press(b: PuzzleBoard, words: String) -> void:
	var t: Button = _tag(b, words)
	check(t != null and not t.disabled, "\"%s\" can be pressed" % words)
	if t != null:
		t.pressed.emit()


func _wait() -> void:
	for f: int in 3:
		await process_frame


## Until it is so, five seconds at the most.
func _until(so: Callable) -> void:
	var from: int = Time.get_ticks_msec()
	while not so.call() and Time.get_ticks_msec() - from < 5000:
		await process_frame


func _says(b: Node, words: String) -> bool:
	for l: Node in b.find_children("", "Label", true, false):
		if (l as Label).text.contains(words):
			return true
	return b.find_children("", "Button", true, false).any(func(n: Node) -> bool: return (n as Button).text.contains(words))
