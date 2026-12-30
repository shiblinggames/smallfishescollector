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
	# Her shore straight up from the middle: the painted one (Shore.coast).
	var shore: float = c.y - Shore.nearest(isle, c - Vector2(0.0, 2000.0), Chart.HULL).y

	# Along it: steering 45 degrees onto the shore, off its middle, she keeps most of her way.
	b.position = c + Vector2(55.0 - 260.0, -shore - 260.0)
	b.heading = PI / 4.0
	var touched: int = 0
	var slowest: float = INF
	var last: float = 0.0
	var was: bool = false
	var jerk: float = 0.0
	for k: int in 600:
		b.steer(Vector2(0.7, 0.7), DT)
		var d: float = Shore.gap(isle, b.position)
		check(d >= Chart.HULL - 2.0, "never ashore (%.1f)" % d) if d < Chart.HULL - 2.0 else null
		var on: bool = d < Chart.HULL + 2.0
		if on:
			touched += 1
			slowest = minf(slowest, b.velocity.length())
			# (Frame to frame while she is on it; meeting it costs her once.)
			if was:
				jerk = maxf(jerk, absf(b.velocity.length() - last))
			last = b.velocity.length()
		was = on
	check(touched > 12, "she runs along the shore (%d frames)" % touched)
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

	# TYING UP (Kong, 2026-12-30): from any side of every port, whoever she sails
	# in, and she ends clear of the land with its menu opened. The helm lets go.
	for port: Dictionary in Chart.lands():
		var mid: Vector2 = Vector2(float(port["x"]), float(port["y"]))
		var sides: int = 0
		for k: int in 16:
			var off: Vector2 = Shore.nearest(port, mid + Vector2.from_angle(k * TAU / 16.0) * 3000.0, 200.0)
			if Chart.off_shore(off)["hit"]:
				continue
			var got: Dictionary = Chart.berth_at(off)
			if got.get("on", got.get("id")) == port["id"]:
				sides += 1
		check(sides >= 13, "%s: tie up from any side (%d of 16)" % [port["name"], sides])
	# On the home harbor each building answers off its own stretch.
	for port: Dictionary in Chart.ports():
		var quay: Vector2 = Vector2(float(port["berth"]["x"]), float(port["berth"]["y"]))
		check(Chart.berth_at(quay).get("id") == port["id"] and not Chart.off_shore(quay)["hit"] or port["id"] == "home" or North.is_north(quay), "%s answers at its quay" % port["name"])
	check(Chart.door_at(Chart.port("mainland"), Vector2(1250, 200)).get("door") == "chart_room", "the Chart Room answers off the lighthouse")
	# The stronghold's inlet: open to a ship from its mouth to the quay at its head.
	var keep: Dictionary = Chart.port("gunwharf")
	# (Measured from the island's middle, so it may be moved.)
	var mid: Vector2 = Vector2(float(keep["x"]), float(keep["y"]))
	var inlet: Array = [mid + Vector2(-200, 1200), mid + Vector2(-180, 800), mid + Vector2(-150, 500), mid + Vector2(-120, 320)]
	for k: int in inlet.size() - 1:
		for t: int in 11:
			var q: Vector2 = (inlet[k] as Vector2).lerp(inlet[k + 1], t / 10.0)
			check(not Shore.inside(keep, q, Chart.HULL * 2.4), "a ship fits up the inlet at %s (room %d)" % [q, Shore.gap(keep, q)])
	check(Chart.berth_at(inlet[3]).get("id") == "crew_hall", "the inlet's head is the Crew Hall's")
	# THE LEVEL WALL holds from the north too, now the seam is open all along.
	b.level_wall = { "r": 9000.0, "line": "x" }
	for from_y: float in [-900.0, 900.0]:
		b.target = null
		b.velocity = Vector2.ZERO
		b.heading = PI / 2.0 if from_y < 0.0 else PI
		b.position = Vector2(-12000.0, North.seam_y(-12000.0) + from_y) if from_y < 0.0 else Vector2(-8700.0, 900.0)
		for k: int in 400:
			b.steer(Vector2.DOWN if from_y < 0.0 else Vector2.LEFT, 1.0 / 60.0)
		check(North.is_north(b.position) or b.position.length() < 9000.0, "no way past the level wall from %s (%s)" % ["the north" if from_y < 0.0 else "home", b.position])
	b.level_wall = { "r": INF, "line": "" }
	var home: Dictionary = Chart.port("mainland")
	b.target = null
	b.velocity = Vector2.ZERO
	b.position = Shore.nearest(home, Vector2(-3000, -300), 330.0)
	var opened: Array = [0]
	b.glide_to(Shore.nearest(home, b.position, b.clear() + 8.0), func() -> void: opened[0] += 1)
	var run: float = 0.0
	while opened[0] == 0 and run < 3.0:
		b.steer(Vector2.ZERO, DT)
		run += DT
	check(opened[0] == 1 and run < 1.2 and absf(Shore.gap(home, b.position) - Chart.HULL) < 40.0, "she eases in and it opens (%.1f s, %.0f off)" % [run, Shore.gap(home, b.position)])
	b.position = Shore.nearest(home, Vector2(-3000, -300), 330.0)
	b.glide_to(Shore.nearest(home, b.position, b.clear() + 8.0), func() -> void: opened[0] += 1)
	for k: int in 90:
		b.steer(Vector2(-1, 0) if k > 6 else Vector2.ZERO, DT)
	check(opened[0] == 1, "and steering away lets her go")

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
