extends SceneTree
## HOW SHE SAILS (Kong, 2026-12-28: "fun and smooth and satisfying"): she
## slides along a shore instead of sticking to it, comes to rest quietly when
## she is run straight at one, throws water in a hard turn, and her painted
## wake follows her, bends, breaks at a jump and is gone when she stops.
##
##   godot --headless --path godot/game -s tests/sailing_check.gd

const DT: float = 1.0 / 60.0
var bad: int = 0


## (The wake is laid near the corner of the screen, where it is drawn.)
func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	await process_frame
	Rules.data()
	var b: Boat = Boat.new()
	root.add_child(b)
	await process_frame
	var isle: Dictionary = {}
	for i: Dictionary in Rules.data()["isles"]:
		if i["band"] == "shallows" and float(i["y"]) > 1500.0:
			isle = i
			break
	var c: Vector2 = Vector2(float(isle["x"]), float(isle["y"]))
	var shore: float = float(isle["r"]) * Chart.SHORE + Chart.HULL

	# Along it: steering 45 degrees onto the shore, off its middle, she keeps most of her way.
	b.position = c + Vector2(-shore * 0.29 - 260.0, -shore - 260.0)
	b.heading = PI / 4.0
	var touched: int = 0
	var slowest: float = INF
	var last: float = 0.0
	var was: bool = false
	var jerk: float = 0.0
	for k: int in 600:
		b.steer(Vector2(0.7, 0.7), DT)
		var d: float = b.position.distance_to(c)
		check(d >= shore - 0.6, "never ashore") if d < shore - 0.6 else null
		var on: bool = d < shore + 0.6
		if on:
			touched += 1
			slowest = minf(slowest, b.velocity.length())
			# (Frame to frame while she is on it; meeting it costs her once.)
			if was:
				jerk = maxf(jerk, absf(b.velocity.length() - last))
			last = b.velocity.length()
		was = on
	check(touched > 20, "she runs along the shore (%d frames)" % touched)
	check(slowest > Boat.SPEED * 0.5, "and is not stuck on it (slowest %.0f)" % slowest)
	print("  along the shore: %d frames, slowest %.0f, most lost in a frame %.0f" % [touched, slowest, jerk])
	check(jerk < 40.0, "nor jerked about (%.1f in a frame)" % jerk)
	check(b.position.distance_to(c) > shore + 200.0, "and gets past")

	# Straight at it, by a click: she settles against it and stays.
	b.position = c + Vector2(0.0, -shore - 500.0)
	b.velocity = Vector2.ZERO
	b.heading = PI / 2.0
	b.target = c
	for k: int in 500:
		b.steer(Vector2.ZERO, DT)
	var at: Vector2 = b.position
	for k: int in 60:
		b.steer(Vector2.ZERO, DT)
	check(at.distance_to(b.position) < 6.0, "run at the shore, she rests there (%.1f)" % at.distance_to(b.position))

	# A hard turn at speed throws water; a straight course hardly any.
	b.target = null
	b.position = Vector2(-1500, 2600)
	b.velocity = Vector2.ZERO
	b.heading = 0.0
	for k: int in 120:
		b.steer(Vector2(1, 0), DT)
	var calm: float = b._bow.amount_ratio
	var most: float = 0.0
	for k: int in 50:
		b.steer(Vector2(0, 1), DT)
		most = maxf(most, b._bow.amount_ratio)
	check(calm < 0.4 and most > calm + 0.25, "a turn throws water (%.2f, then %.2f)" % [calm, most])

	# The wake.
	var w: WakePaint = WakePaint.new()
	root.add_child(w)
	var p: Vector2 = Vector2.ZERO
	for k: int in 120:
		p += Vector2.from_angle(k * 0.02) * 5.0
		w.lay("me", p, p, k * 0.02, 1.0, 1.0, DT)
		w.step(DT)
	check((w._by["me"]["pts"] as Array).size() > 25 and w._mesh.get_surface_count() == 1, "a ribbon follows her")
	w.lay("me", p + Vector2(5000, 0), p + Vector2(5000, 0), 0.0, 1.0, 1.0, DT)
	w.step(DT)
	check(w._loose.size() == 1 and (w._by["me"]["pts"] as Array).size() == 1, "a jump through a portal starts another")
	w.lay("me", p, p, 0.0, 0.0, 1.0, DT)
	for k: int in 240:
		w.step(DT)
	check(w._by.is_empty() and w._loose.is_empty() and w._mesh.get_surface_count() == 0, "and at rest it breaks up and is gone")

	# The sound of it.
	var s: Sound = Sound.new()
	root.add_child(s)
	await process_frame
	for k: int in 60:
		Sound.sailing(1.0, 0.0)
		s._process(DT)
	check(s._sail.playing and s._sail_is > 0.5, "water runs along her side")
	for k: int in 240:
		s._process(DT)
	check(not s._sail.playing, "and falls quiet when she stops")
	for n: Node in [s, w, b]:
		n.queue_free()
	await create_timer(0.3).timeout
	print("sailing_check: %s" % ("ok" if bad == 0 else "%d wrong FAILED" % bad))
	quit(1 if bad > 0 else 0)
