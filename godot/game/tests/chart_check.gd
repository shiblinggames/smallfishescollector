extends SceneTree
## THE SEA CHART (game/world_map.gd): the side says the sea at a glance, any
## mark can be picked and says what it is, a course and a pin are set from it,
## and the view keeps to the water the side leaves clear.
##   godot --headless --path game -s tests/chart_check.gd

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _wait(n: int = 4) -> void:
	for f: int in n:
		await process_frame


func _says(n: Node, t: String) -> bool:
	return n.find_children("", "Label", true, false).any(func(l: Node) -> bool: return (l as Label).text.contains(t))


func _press(n: Node, t: String) -> bool:
	for b: Node in n.find_children("", "Button", true, false):
		if (b as Button).text == t and not (b as Button).disabled:
			(b as Button).pressed.emit()
			return true
	return false


func _init() -> void:
	Captains.dir_override = "user://chart_check"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait()
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	var p: Dictionary = sea.session.profile()
	var xp: Array = Rules.data()["xpTable"]
	# A new captain: what the skills still want is a bar, not a course.
	p["fishing_xp"] = 0.0
	sea._open_chart()
	await _wait(10)
	var ch: WorldMap = sea._chart
	check(_says(ch._side, "The Chart") and _says(ch._side, "Storm Glass"), "the sea at a glance")
	check(ch.find_children("", "Control", true, false).filter(func(c: Node) -> bool: return c is WorldMap.Share).size() >= Chart.WATERS.size(), "every water has its bar")
	var port: Dictionary = ch._all_marks().filter(func(m: Dictionary) -> bool: return m["kind"] == "port")[0]
	ch._show(port)
	check(_says(ch._side, str(port["name"])) and not _press(ch._side, "Set course"), "no course before the skill")
	ch._show({})
	# An old hand: every kind of mark there is.
	p["fishing_xp"] = float(xp[95])
	ch._pins = [{ "x": 500.0, "y": 3000.0, "name": "Pin: here" }]
	await _wait()
	var kinds: Dictionary = {}
	for m: Dictionary in ch._all_marks():
		if kinds.has(m["kind"]):
			continue
		kinds[m["kind"]] = true
		ch._show(m)
		await _wait(2)
		check(ch._side.find_children("", "Label", true, false).size() >= 2, "%s says what it is" % m["kind"])
		check(_says(ch._side, str(m["data"].get("name", m["name"])) if m["kind"] == "salter" else str(m["name"])), "%s is named" % m["kind"])
	for k: String in ["port", "regular", "buyer", "hotspot", "pin"]:
		check(kinds.has(k), "%s was on the chart to look at" % k)
	# The weather through a day, every line of it.
	var real: Vector2 = sea._boat.position
	for f: Dictionary in Weather.ahead(Clock.now_ms(), 2):
		check(str(f["name"]) != "" and ch._stirs(f) != null, "a front is read")
	check(sea._boat.position == real, "and she has not moved")
	# A course, a pin.
	ch._show(port)
	check(_press(ch._side, "Set course") and sea._course.active() and ch._shown.is_empty(), "a course is set")
	check(_says(ch._side, "On course") and _says(ch._side, str(port["name"])), "and said")
	check(_press(ch._side, "Clear the course") and not sea._course.active(), "and cleared")
	var had: int = ch._pins.size()
	ch._show(port)
	_press(ch._side, "Drop a pin here")
	check(ch._pins.size() == had + 1, "a pin is dropped")
	ch._show(ch._all_marks().filter(func(m: Dictionary) -> bool: return m["kind"] == "pin")[-1])
	_press(ch._side, "Remove the pin")
	check(ch._pins.size() == had, "and taken up")
	# What is shown.
	_press(ch._side, "People")
	check(not ch._layers["people"] and ch._all_marks().all(func(m: Dictionary) -> bool: return m["kind"] != "regular"), "people are put away")
	# The view.
	check(ch.to_screen(ch.to_world(Vector2(900, 300))).distance_to(Vector2(900, 300)) < 0.5, "the chart reads its own places")
	check(ch.to_screen(ch._center).x > WorldMap.WIDE + 100.0, "its middle is clear of the side")
	ch._pins = []
	ch._save_pins()
	ch.close()
	await _wait(30)
	check(sea._chart == null, "and it closes")
	print("  chart check: ok" if bad == 0 else "  chart check: %d FAILED" % bad)
	quit(0 if bad == 0 else 1)
