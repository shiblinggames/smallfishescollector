extends SceneTree
## THE THROW: the hook goes back behind her, flies out and lands where the
## waiting line goes in, on both facings; the rod turns with it and comes to rest.

var bad: int = 0


func ok(yes: bool, what: String) -> void:
	print(("ok      " if yes else "FAILED  ") + what)
	if not yes:
		bad += 1


func _initialize() -> void:
	await process_frame
	for f: float in [1.0, -1.0]:
		var s: Skipper = Skipper.new()
		s.scale.x = f
		root.add_child(s)
		s.set_look({ "color": "default", "rodSlug": "driftwood" })
		for i: int in 5:
			await process_frame
		var rest: Vector2 = s.line_end_prev
		s.set_frame("cast")
		var back: float = 0.0
		while s.line_clock - s.frame_at < Motion.CAST_BACK_S:
			await process_frame
			back = maxf(back, (s.line_end_prev.x - rest.x) * f)
		ok(back > 80.0, "the hook swings back behind her (%d)" % back)
		ok(s.rod_swing > 0.4, "the rod leans back with it")
		s.set_frame("wait")
		ok(s.flight() >= 0.0, "let go, it is in the air")
		var step: float = 0.0
		var last: Vector2 = s.line_end_prev
		while s.flight() >= 0.0:
			last = s.line_end_prev
			await process_frame
			step = maxf(step, last.distance_to(s.line_end_prev))
		var end: Vector2 = s.to_global(s.sheet_point("wait", FishingLine.PTS["wait"][1]))
		ok(s.line_end_prev.distance_to(end) < 2.0, "it lands where the line waits (%.1f)" % s.line_end_prev.distance_to(end))
		await create_timer(0.4).timeout
		ok(s.rod_swing == 0.0, "the rod comes to rest")
		s.set_frame("rest")
		s.set_frame("wait")
		ok(s.flight() < 0.0, "a line put straight in is not thrown")
		s.queue_free()
	print("cast_check: %s" % ("all well" if bad == 0 else "%d wrong" % bad))
	quit(1 if bad > 0 else 0)
