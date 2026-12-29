extends SceneTree
## THE GUN ANSWERS THE PRESS, and the ball that sinks her knows it (2026-12-29):
## a real fight on the sea, an enemy on her last point, the aim locked dead on.
## The gun must be off within a quarter second of the press (it waited out the
## aim bar's 0.55 before), the round must play on under the bar, and the game's
## clock must be back to normal once the slow breath is over.
##   BOSS=1, ACT=volley   a boss's end, and three balls.
##   SNAP=prefix   (windowed) photographs of the press, the blow and the sinking.

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://kill_shot_captains%s%s" % [OS.get_environment("BOSS"), OS.get_environment("ACT")]
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for f: int in 5:
		await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	var p: Dictionary = sea.session.profile()
	p["expedition_xp"] = 2000.0
	check(sea._chart_fx != null, "the sea has its charting words (the path that broke)")
	sea._launch("corsairs_reckoning", "")
	var bst: BattleStage = null
	for f: int in 20:
		await process_frame
		for n: Node in sea._hud_layer.get_children():
			if n is BattleStage:
				bst = n
		if bst != null:
			break
	check(bst != null, "the raid opens its fight screen")
	while bst._busy:
		await process_frame
	var foe: Dictionary = bst.b["enemy"]
	bst.b["seats"][0]["charges"] = 3.0
	bst.b["seats"][0]["nav"] = 999.0
	foe["hp"] = 1.0
	foe["shield"] = 0.0
	foe["charges"] = 0.0
	bst.autoplay = false
	# BOSS=1 plays the raid's last fight's sinking; ACT=volley, three balls.
	if OS.get_environment("BOSS") == "1":
		for k: int in 12:
			if Battle.fight_at(bst._raid, k).get("boss", false):
				bst.b["fight"] = float(k)
				break
	bst._choose(OS.get_environment("ACT") if OS.get_environment("ACT") != "" else "fire")
	await process_frame
	await process_frame
	var bar: AimBar = bst._aiming
	check(bar != null, "the bar is up")
	bar._pos = bar._zone + bar._seam
	bar.lock()
	var t0: int = Time.get_ticks_msec()
	var gun: int = -1
	var blow: int = -1
	var down: int = -1
	var slowest: float = 1.0
	var over_bar: bool = false
	var snaps: Array = [100, 400, 720, 1100, 1300, 1450, 1600, 1750, 1950, 2300, 2700, 3200]
	var shots: Dictionary = {}
	while Time.get_ticks_msec() - t0 < 5000:
		await process_frame
		var now: int = Time.get_ticks_msec() - t0
		if gun < 0 and bst._fx._balls.any(func(bl: Dictionary) -> bool: return not bl.get("quiet", false)):
			gun = now
			over_bar = is_instance_valid(bar) and not bar.is_queued_for_deletion()
		if gun >= 0 and blow < 0 and Engine.time_scale < 1.0:
			blow = now
		slowest = minf(slowest, Engine.time_scale)
		if down < 0 and is_instance_valid(bst._enemy) and float(bst._enemy.sink) > 0.02:
			down = now
		if OS.get_environment("SNAP") != "" and not snaps.is_empty() and now >= int(snaps[0]):
			# (Written out afterwards: saving one takes longer than a frame.)
			shots[snaps.pop_front()] = root.get_texture().get_image()
	for k: int in shots:
		(shots[k] as Image).save_png("%s%d.png" % [OS.get_environment("SNAP"), k])
	print("  press to gun %d ms, to the blow %d ms, going down at %d ms" % [gun, blow, down])
	# (She may go first; all she can do unarmed is load or dodge.)
	check(gun >= 0 and gun < 450, "the gun answers the press")
	check(over_bar, "the bar's word plays on over the shot")
	check(blow > gun and slowest < 0.1, "the killing ball holds")
	check(down > blow, "she goes down")
	check(is_equal_approx(Engine.time_scale, 1.0), "the clock is back to normal")
	check(not is_instance_valid(bar), "the bar has gone")
	check(not bst._killing, "the mark of the killing shot is cleared")
	print("  kill shot check: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(1 if bad > 0 else 0)
