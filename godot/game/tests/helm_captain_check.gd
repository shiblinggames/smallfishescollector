extends SceneTree
## The captain stands aboard the expedition ship in their own look, on every
## ship, in every view; a new hat shows at once; an enemy's ship has nobody.
var bad: int = 0

func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: ", what)

func _initialize() -> void:
	await process_frame
	var who: Skipper = Skipper.new()
	who.set_look({ "color": "blue", "hat": "golden" })
	root.add_child(who)
	for sd: Dictionary in Rules.data()["ships"]:
		var r: HullRig = HullRig.new()
		r.tex = Skipper.tex(str(sd["seaImageUrl"]).trim_prefix("/"))
		r.captain = who
		root.add_child(r)
		for v: Vector2 in [Vector2.RIGHT, Vector2(0.4, 1), Vector2(0.4, -1)]:
			r.aim(v, true)
			await process_frame
			await process_frame
			var parts: Array = r._helm.get_children()
			check(parts.size() == 2, "%s %s: the captain and their hat" % [sd["seaImageUrl"], r._shown])
			var body: Sprite2D = parts[0]
			check(body.texture.resource_path.contains("blue"), "in their own color")
			var pic: Vector2 = r._hull.texture.get_size()
			var at: Vector2 = body.transform * body.get_rect().get_center() / pic
			check(at.x > 0.03 and at.x < 0.4 and at.y > 0.2 and at.y < 0.85, "at the stern, aboard (%s)" % at)
		r.queue_free()
	var mine: HullRig = HullRig.new()
	mine.tex = Skipper.tex("ship-hero/sloop_v3.png")
	mine.captain = who
	root.add_child(mine)
	await process_frame
	who.set_look({ "color": "ruby" })
	await process_frame
	await process_frame
	check(mine._helm.get_child_count() == 1 and (mine._helm.get_child(0) as Sprite2D).texture.resource_path.contains("ruby"), "a new look shows at once")
	var foe: HullRig = HullRig.new()
	foe.tex = Skipper.tex("ship-hero/sloop_v3.png")
	root.add_child(foe)
	await process_frame
	check(foe._helm == null, "nobody on an enemy's")
	print("captain aboard: ", "ok" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad > 0 else 0)
