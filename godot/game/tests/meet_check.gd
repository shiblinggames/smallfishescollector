extends SceneTree
## FACE TO FACE (SeaFolk.meet): from either side she eases in bow to bow with
## Finn, on the side she came from, both turned to each other; the talk opens;
## and when it is over he goes back to his beat.
##   godot --headless --path godot/game -s tests/meet_check.gd

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://meet_captains"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	var boat: Boat = sea._boat
	var finn: FinnHull = sea._finn
	for side: float in [-1.0, 1.0]:
		boat.velocity = Vector2.ZERO
		boat.position = finn.position + Vector2(120.0 * side, 150.0)
		for i: int in 3:
			await process_frame
		var opened: Array = [false]
		sea.meet(finn, func() -> void: opened[0] = true)
		var crossed: bool = false
		var turned: bool = false
		var n: int = 0
		while not opened[0] and n < 400:
			n += 1
			crossed = crossed or signf(boat.position.x - finn.position.x) != side
			turned = turned or finn._facing == -side
			await process_frame
		check(opened[0], "the talk opens")
		check(not crossed, "she never crosses him")
		check(absf(absf(boat.position.x - finn.position.x) - 215.0) < 12.0, "in front of him, not on him")
		check(boat._facing == -side, "she faces him")
		check(turned, "he faces her")
		check(finn.near(boat.position), "still in hail of him")
		for i: int in 200:
			await process_frame
		check(sea._met == null and finn.met == null, "let go after")
		var h: Dictionary = Finn.haunt(0, 1)
		check(finn.position.distance_to(Vector2(float(h["x"]), float(h["y"]))) < 6.0, "and back on his beat")
	print("  meet check: %s" % ("ok" if bad == 0 else "FAILED %d" % bad))
	quit(1 if bad > 0 else 0)
