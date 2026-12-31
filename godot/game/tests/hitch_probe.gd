extends "res://tests/soak.gd"
## WHERE A FRAME IS LATE (2026-12-31): every screen opened and shut twice on a
## long-played captain, then a sail across the whole sea, a cast and a fight,
## in a real window. For each: the slowest frames, and when they came. The
## first open is what a player meets once a sitting; the second what they meet
## all evening.
##
##   HITCH=menus (or sea; both without it)
##   godot --audio-driver Dummy --disable-vsync --path godot/game -s tests/hitch_probe.gd -- [save.json]

const LATE: float = 25.0
var _rec: Array = []
var _t0: int = 0
var _last: int = 0


func _process(delta: float) -> bool:
	played += delta
	Engine.max_fps = 120
	var now: int = Time.get_ticks_usec()
	_rec.append([(now - _last) / 1000.0, (now - _t0) / 1e6])
	_last = now
	return false


func _init() -> void:
	var boot: int = Time.get_ticks_usec()
	Captains.dir_override = "user://hitch/captains"
	Charter.dir_override = "user://hitch/charters"
	DirAccess.make_dir_recursive_absolute(Captains.dir_override)
	for f: String in DirAccess.get_files_at(Captains.dir_override):
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	for a: String in OS.get_cmdline_user_args():
		if a.ends_with(".json"):
			var got: Dictionary = SaveFile.deserialize(FileAccess.get_file_as_string(a), [])
			DirAccess.copy_absolute(a, "%s/%s.json" % [Captains.dir_override, got["save"]["uid"]])
	var t1: int = Time.get_ticks_usec()
	Main.straight_to_sea = true
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	print("  main loaded and the sea drawn in %.0f ms (%.0f ms before it)" % [(Time.get_ticks_usec() - t1) / 1000.0, (t1 - boot) / 1000.0])
	await _pass(2.0)
	var sea: Sea = _sea()
	var only: String = OS.get_environment("HITCH")
	for lap: String in ["first", "again"] if only != "sea" else []:
		for t: String in TABS:
			await _time("locker %s, %s" % [t, lap], func() -> void: sea._open_locker(t, ""))
			await _tidy()
			await _pass(0.6)
		await _time("chart, %s" % lap, func() -> void: sea._open_chart())
		await _tidy()
		await _pass(0.6)
		for d: String in DOORS:
			await _time("%s, %s" % [d, lap], func() -> void: sea._enter_room(d))
			await _look_in(sea._room_layer, d)
		for q: String in PORTS:
			await _time("%s, %s" % [q, lap], func() -> void: sea._dock(q))
			await _look_in(sea._room_layer, q)
		for e: String in ["crew", "recruit", "ship"]:
			await _time("%s, %s" % [e, lap], func() -> void: sea._open_expedition(e))
			await _look_in(sea._room_layer, e)
	if only == "menus":
		Clock.install(Callable())
		quit()
		return
	# Across the water, faster than any boat, so everything comes in once.
	await _time("a cast", func() -> void:
		sea._boat.position = Vector2(0, 2600)
		sea._hud.refresh()
		sea._hud.cast(), 4.0)
	await _tidy()
	for lap2: String in ["first", "again"]:
		var i: int = 0
		for leg: Array in [[Vector2(0, 2600), Vector2(3000, 9000)], [Vector2(3000, 9000), Vector2(-3000, 16000)], [Vector2(0, -2600), Vector2(2500, -9000)], [Vector2(2500, -9000), Vector2(-2500, -16000)]]:
			i += 1
			sea._boat.position = leg[0]
			await _pass(0.6)
			var at: Array = [0.0]
			var began: float = played
			await _time("sailing leg %d, %s" % [i, lap2], Callable(), 6.0, func() -> void:
				at[0] = minf(1.0, (played - began) / 6.0)
				sea._boat.position = (leg[0] as Vector2).lerp(leg[1], at[0]))
	sea._boat.position = Vector2(0, 2600)
	await _pass(1.0)
	for lap3: String in ["first", "again"]:
		await _time("a fight opens, %s" % lap3, func() -> void: sea._launch(RAID, ""), 3.0)
		var bs: BattleStage = _stage()
		if bs != null:
			bs.autoplay = true
			if not bs._busy:
				bs._await_plan()
			await _time("a fight goes on, %s" % lap3, Callable(), 25.0)
			await _until(func() -> bool: return _stage() == null, 200.0)
			await _pass(3.0)
	Clock.install(Callable())
	quit()


func _time(label: String, what: Callable, secs: float = 1.2, each: Callable = Callable()) -> void:
	await process_frame
	_rec.clear()
	_t0 = Time.get_ticks_usec()
	_last = _t0
	if what.is_valid():
		what.call()
	while Time.get_ticks_usec() - _t0 < int(secs * 1e6):
		if each.is_valid():
			each.call()
		await process_frame
	var slow: Array = _rec.filter(func(x: Array) -> bool: return x[0] > LATE)
	slow.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var all: Array = _rec.map(func(x: Array) -> float: return x[0])
	all.sort()
	print("  %-28s med %5.1f  worst %6.1f  late %2d   %s" % [label, all[all.size() / 2], all.back(), slow.size(), ", ".join(PackedStringArray(slow.slice(0, 5).map(func(x: Array) -> String: return "%.0f at %.2fs" % [x[0], x[1]])))])
