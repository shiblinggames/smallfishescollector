extends SceneTree
## THE CREW HALL'S LINE (game/crew_line.gd): three at the wall; one pressed
## steps up; hired, they walk off, are aboard and leave a gap; a notice picked
## shows its own words and, posted, brings three more; a full roster asks who
## to let go; the other rooms still open and come back.
##
##   godot --headless --path godot/game -s tests/crew_line_check.gd

var bad: int = 0
var ch: CrewHall


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _wait(secs: float) -> void:
	await create_timer(secs).timeout


func _says(t: String) -> bool:
	return ch.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.contains(t) and l.is_visible_in_tree() and not l.is_queued_for_deletion())


func _press(t: String) -> bool:
	for b: Button in ch.find_children("*", "Button", true, false):
		if b.text.begins_with(t) and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			b.pressed.emit()
			return true
	return false


func _init() -> void:
	Captains.dir_override = "user://crew_line_check"
	Charter.dir_override = Captains.dir_override + "_charters"
	if DirAccess.dir_exists_absolute(Captains.dir_override):
		for f: String in DirAccess.get_files_at(Captains.dir_override):
			DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	await process_frame
	var c: Charter = Charter.found("Crew line check", false, "c0", "Captain 0")
	var s: Session = c.session_for("c0")
	s.store.me(s.uid)["crew_notices"] = { "harbor_bill": 4.0 }
	ch = CrewHall.new()
	ch.session = s
	root.add_child(ch)
	await _wait(0.8)
	var line: CrewLine = ch._stand
	check(line != null and line._hands.size() == 3, "three stand at the wall")
	check(not ch._field.visible, "and no list")
	var board: Array = Js.list(ch._state["board"])
	(line._hands[board[1]["id"]] as Button).pressed.emit()
	await _wait(0.4)
	var up: Control = line._hands[board[1]["id"]]
	var other: Control = line._hands[board[0]["id"]]
	check(ch._pick["id"] == board[1]["id"] and up.scale.x > 1.1 and other.scale.x < 0.95, "the one pressed steps up, the rest step back")
	var n: int = Js.list(ch._state["roster"]).size()
	check(_press("Hire "), "and can be hired")
	await _wait(0.5)
	check(ch._flying, "they walk off")
	_press("Hire ")
	await _wait(1.6)
	check(not ch._flying and Js.list(ch._state["roster"]).size() == n + 1, "one more aboard, and only one")
	check(ch._stand._hands.size() == 2 and _says("Aboard"), "their place is empty")
	# The notices.
	ch._pick = { "id": "harbor_bill" }
	ch._pick_kind = "notice"
	ch._draw_room()
	check(_says("Three new faces"), "a notice says what it brings")
	check(_press("Post it"), "and can be posted")
	await _wait(0.6)
	check(ch._stage != null and not ch._stand.visible, "the cards have the sea to themselves")
	ch._stage.skip()
	await _wait(0.6)
	if ch._stage != null:
		ch._settle()
	await _wait(0.8)
	check(ch._stand.visible and ch._stand._hands.size() == 3 and ch._right.visible, "and three new faces stand there")
	# Post all: the next board, and stop.
	check(_press("Post all 3"), "three held can go in a row")
	await _wait(0.6)
	ch._stage.skip()
	await _wait(0.6)
	if ch._stage != null:
		ch._settle()
	await _wait(0.3)
	check(_says("Board 1 of 3") and ch._next_btn != null, "which board this is")
	check(_press("Stop here"), "and it can stop")
	check(_says("Post a notice"), "back to the notices")
	# The rooms.
	for r: String in ["roster", "hall", "trunk", "book"]:
		ch.room = r
		ch._pick = {}
		ch._draw_room()
		check(ch._stand == null and ch._field.visible, "%s keeps its list" % r)
	ch.room = "recruit"
	ch._pick = {}
	ch._draw_room()
	await _wait(0.6)
	check(ch._stand != null and not ch._field.visible, "and the line is back")
	# A full roster.
	ch._state["capacity"] = float(Js.list(ch._state["roster"]).size())
	check(_press("Hire ") and not ch._ask.is_empty() and ch._field.visible, "a full roster asks who to let go")
	check(_press("Keep everyone") and ch._stand != null and not ch._field.visible, "and keeping them comes back to the line")
	ch.queue_free()
	await process_frame
	print("crew line ok" if bad == 0 else "crew line: %d wrong" % bad)
	quit(0 if bad == 0 else 1)
