extends SceneTree
## The aim bar's marks are honest: every shape ends exactly where the hit zone
## does and stays inside the track, every fleet has one, and each edge is judged
## as it is drawn.
var bad: int = 0


func ok(yes: bool, what: String) -> void:
	if not yes:
		bad += 1
		print("  FAILED ", what)


func _initialize() -> void:
	await process_frame
	var seen: Dictionary = {}
	for f: String in AimBar.MARKS:
		var kind: String = AimBar.MARKS[f][0]
		ok(not seen.has(kind), "%s is used twice" % kind)
		seen[kind] = true
		for w: float in [39.6, 20.0, 70.0]:
			var lo: Vector2 = Vector2.INF
			var hi: Vector2 = -Vector2.INF
			var p: Array = AimMark.parts(kind, w, 20.0)
			for v: PackedVector2Array in p[0]:
				ok(not Geometry2D.triangulate_polygon(v).is_empty(), "%s has a piece that can't be filled" % kind)
				for q: Vector2 in v:
					lo = lo.min(q)
					hi = hi.max(q)
			for v2: PackedVector2Array in p[2]:
				for q2: Vector2 in v2:
					lo = lo.min(q2 - Vector2(2.5, 2.5))
					hi = hi.max(q2 + Vector2(2.5, 2.5))
			ok(absf(hi.x - w) < 0.3 and absf(lo.x + w) < 0.3, "%s at %.0f runs %.1f to %.1f" % [kind, w, lo.x, hi.x])
			ok(lo.y >= -20.3 and hi.y <= 20.3, "%s at %.0f is %.1f to %.1f tall" % [kind, w, lo.y, hi.y])
	for r: String in AimBar.FLEETS:
		ok(AimBar.MARKS.has(AimBar.FLEETS[r]), "%s has no mark" % r)
	ok(AimBar.face_for("", "davy") == "deep" and AimBar.face_for("", "don") == "don", "the gauntlets' marks")
	# Pressed just inside and just outside each edge.
	for t: Array in [[0.0, "critical"], [Battle.CRIT_W + 0.002, "hit"], [Battle.HIT_W - 0.002, "hit"], [Battle.HIT_W + 0.002, "graze"], [Battle.HIT_W + Battle.GRAZE_W + 0.002, "miss"]]:
		var b: AimBar = AimBar.new()
		root.add_child(b)
		b.set_process(false)
		b._zone = 0.5
		b._seam = 0.0
		b._pos = 0.5 + float(t[0])
		b.lock()
		ok(b._flash == t[1], "%.3f off is a %s, not a %s" % [t[0], b._flash, t[1]])
		b.queue_free()
	print("aim mark check: %s" % ("ok" if bad == 0 else "FAILED"))
	quit(1 if bad else 0)
