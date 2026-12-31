extends SceneTree
## THE QUICKEST ROUTE (SeaRoute.quickest, the Watchtower at level 3): never
## slower than the shortest, always over open water, quick to work out; and that
## she really gets there sooner is sailed here, by the same push the boat feels.

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


## Sail a path as the boat does: at v toward a point 320 ahead, pushed by the
## water where she is. Seconds taken.
func _sail(path: PackedVector2Array, v: float) -> float:
	var at: Vector2 = path[0]
	var k: int = 1
	var t: float = 0.0
	var dt: float = 0.05
	var push: float = float(SeaFlow.flow()["push"]) * Boat.SPEED
	while t < 3000.0:
		while k < path.size() - 1 and (at.distance_to(path[k]) < 200.0 or (at - path[k]).dot(path[k + 1] - path[k]) > 0.0):
			k += 1
		if at.distance_to(path[path.size() - 1]) < 220.0:
			return t
		var left: float = 320.0
		var aim: Vector2 = path[path.size() - 1]
		var from: Vector2 = at
		for j: int in range(k, path.size()):
			var seg: float = from.distance_to(path[j])
			if seg >= left:
				aim = from.move_toward(path[j], left)
				break
			left -= seg
			from = path[j]
		var c: Dictionary = SeaFlow.current_at(at.x, at.y)
		at += ((aim - at).normalized() * v * (1.0 - 0.4 * SeaFlow.kelp_at(at.x, at.y)) + (c["u"] as Vector2) * float(c["k"]) * push) * dt
		t += dt
	return t


func _init() -> void:
	await process_frame
	Rules.data()
	SeaRoute.grid()
	seed(7)
	for v: float in [Boat.SPEED * 0.92, Boat.SPEED * 1.6]:
		var won: int = 0
		var tried: int = 0
		var gain: float = 0.0
		var most: int = 0
		var worse: int = 0
		while tried < 40:
			var a: Vector2 = Vector2.from_angle(randf_range(0.1, PI - 0.1)) * randf_range(2500.0, Chart.LAST_OUTER - 900.0)
			var b: Vector2 = Vector2.from_angle(randf_range(0.1, PI - 0.1)) * randf_range(2500.0, Chart.LAST_OUTER - 900.0)
			if not SeaRoute.open_at(a) or not SeaRoute.open_at(b) or a.distance_to(b) < 4000.0:
				continue
			tried += 1
			var plain: PackedVector2Array = SeaRoute.plan(a, b)
			var t0: int = Time.get_ticks_usec()
			var q: Dictionary = SeaRoute.quickest(a, b, v)
			most = maxi(most, Time.get_ticks_usec() - t0)
			var p: PackedVector2Array = q["path"]
			check(p[0] == a and p[p.size() - 1].distance_to(plain[plain.size() - 1]) < 1.0, "the same two ends")
			for k: int in range(1, p.size()):
				check(SeaRoute._clear_line(p[k - 1], p[k]), "over open water")
			check(q["secs"] <= SeaRoute.secs_of(plain, v) + 0.01, "never slower")
			if q["saved"] > 0.0:
				won += 1
				var s0: float = _sail(plain, v)
				var s1: float = _sail(p, v)
				gain += (s0 - s1) / s0
				if s1 > s0:
					worse += 1
				check(absf(s1 - q["secs"]) < 6.0 + s1 * 0.08, "the time it says is the time it takes (%.0f, sailed %.0f)" % [q["secs"], s1])
		check(won > 5, "it finds some (%d)" % won)
		check(worse == 0, "sailed, it really is sooner (%d not)" % worse)
		print("  at %d: quicker on %d of %d trips, by %d%% on those; %d ms at the most" % [int(v), won, tried, int(100.0 * gain / maxf(1.0, won)), most / 1000])
	print("quick_route_check: %s" % ("ok" if bad == 0 else "%d wrong" % bad))
	quit(0 if bad == 0 else 1)
