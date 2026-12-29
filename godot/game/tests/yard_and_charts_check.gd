extends SceneTree
## THE SHIPYARD AND THE CHART ROOM, PRESSED (Godot port): the two rooms on a
## captain with coin and levels, each pressed as a captain presses it and each
## board played to where it ends. The rules themselves are other files'.
##
##   godot --headless --path godot/game -s tests/yard_and_charts_check.gd

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://yard_and_charts_check"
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
	p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[90])
	p["unlocked_hats"] = ["golden"]

	# ── The Shipyard ──
	var yd: ShipyardRoom = ShipyardRoom.new()
	yd.session = s
	sea._room_layer.add_child(yd)
	await _wait()
	check(ShipyardRoom.LADDERS.all(func(l: Array) -> bool: return _says(yd, l[2]) and _says(yd, ShipyardRoom._value(l[0], 0))), "all five stand there with what they give")
	_fit(yd, "lantern").pressed.emit()
	await _wait()
	check(_has(yd, "Pay ") and Js.num(p.get("lantern_tier")) == 0.0 and _says(yd, "cannot be undone"), "the first press only asks")
	await _press(yd, "Not yet")
	check(_fit(yd, "lantern") != null and not _has(yd, "Pay "), "Not yet goes back")
	for t: int in 4:
		_fit(yd, "lantern").pressed.emit()
		await _wait()
		await _press(yd, "Pay ")
	check(Js.num(s.profile().get("lantern_tier")) == 4.0 and _says(yd, "As far as she goes"), "every lantern is fitted, and it says so")
	check(yd._error == "", "no refit was refused (%s)" % yd._error)
	await _press(yd, "Your rig")
	await _press(yd, "Hat")
	await _press(yd, "Golden")
	check(s.profile().get("equipped_hat") == "golden", "a hat is worn")
	await _press(yd, "No hat")
	check(s.profile().get("equipped_hat") == null and _says(yd, "No hat"), "and taken off")
	var yd_id: int = yd.get_instance_id()
	yd.close()
	await _until(func() -> bool: return not is_instance_id_valid(yd_id))
	check(not is_instance_valid(yd), "the Shipyard closes")

	# ── The Chart Room ──
	var cr: ChartStudy = ChartStudy.new()
	cr.session = s
	sea._room_layer.add_child(cr)
	await _wait()
	var m: ChartMatch = cr._view
	await _until(func() -> bool: return not m._busy)
	m._left = 1
	m.play_for_shot("")
	await _until(func() -> bool: return m._over and _has(m, "Play again"))
	check(_has(m, "Play again") and _says(m, "Tier "), "a run ends with its tier (%s)" % m._msg.text)
	await _press(m, "Play again")
	check(m._left == 25 and not _says(m, "Tier "), "and starts afresh")
	await _until(func() -> bool: return not m._busy)

	await _press(cr, "The Minefield")
	var mf: ChartMines = cr._view
	var layout: Dictionary = ChartRoom._minefield_board(s.store)
	var mines: Array = (layout["mines"] as Array).map(func(x: Variant) -> int: return int(x))
	await mf._flag(mines[1])
	check(mf._flags_l.text == "1", "a flag is counted")
	await mf._reveal(mines[0])
	check(mf._busts_l.text == "1" and mf._msg.text.contains("Boom"), "a mine is a strike")
	await _press(mf, "Flag mode is off")
	check(_has(mf, "Flag mode is on"), "flag mode turns on")
	for i: int in mf._cols * mf._rows:
		if not mines.has(i) and not mf._adj.has(i):
			await mf._reveal(i)
	check(mf._left_l.text == "0" and mf._msg.text.contains("Harbour cleared"), "every safe tile clears the harbour (%s left)" % mf._left_l.text)
	check(Js.num(s.profile().get("puzzle_points")) > 0.0, "and banks its points")

	await _press(cr, "Lay the Rigging")
	var rg: ChartRigging = cr._view
	rg.play_for_shot("set")
	await _wait()
	check(int(rg._squares_l.text) < rg._cols * rg._rows, "a rope covers squares")
	await _press(rg, "Take up every rope")
	check(int(rg._squares_l.text) == rg._cols * rg._rows, "and is taken up")

	await _press(cr, "The Hold")
	var hd: ChartHold = cr._view
	var sol: String = ChartRoom._sudoku_board(s.store)["easy"]["solution"]
	var first: int = hd._givens.find(".")
	hd._sel = first
	await _press(hd, str(int(sol[first]) % 9 + 1))
	await _press(hd, "Tally")
	check(hd._msg.text.contains("marks 1 wrong"), "a tally marks the wrong lot (%s)" % hd._msg.text)
	for i: int in 81:
		if hd._givens[i] == ".":
			hd._sel = i
			hd._put(int(sol[i]))
	await _until(func() -> bool: return hd._msg.text.contains("Stowed"))
	check(hd._msg.text.contains("Stowed") and _has(hd, "Skiff, stowed"), "a full hold is stowed (%s)" % hd._msg.text)
	await _press(hd, "Galleon")
	check(hd._d != "easy", "the next hold opens")

	s.profile()["puzzle_points"] = 100000.0
	cr.refresh_strip(false)
	await _press(cr, "The World Chart")
	var wc: ChartWorld = cr._view
	for i: int in ChartRoom.landmarks().size():
		await _press(wc, "Claim")
		await _until(func() -> bool: return not wc._busy)
	check(_says(wc, "The whole sea is charted") and not _has(wc, "Claim"), "every landmark claimed charts the whole sea")
	var cr_id: int = cr.get_instance_id()
	cr.close()
	await _until(func() -> bool: return not is_instance_id_valid(cr_id))
	check(not is_instance_valid(cr), "the Chart Room closes")
	print("yard and charts ok" if bad == 0 else "yard and charts: %d FAILED" % bad)
	main.queue_free()
	await _wait(3)
	quit(1 if bad > 0 else 0)


## Until this is so, or ten seconds have gone.
func _until(done: Callable) -> void:
	var end: int = Time.get_ticks_msec() + 10000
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


## The button in a refit's own row.
func _fit(yd: Node, key: String) -> Button:
	for b: Node in yd.find_children("", "Button", true, false):
		if b.get_meta("key", "") == "fit/" + key:
			return b
	return null
