extends SceneTree
## Pictures of fish coming aboard (game/reel_fight.gd), a row a fish:
##   godot --path godot/game --audio-driver Dummy --fixed-fps 60 -s tests/lift_shot.gd -- out.png "Giant Squid" "Manta Ray" ...

func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	Captains.dir_override = "user://lift_captains"
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	var boat: Boat = sea._boat
	boat.position = Vector2(400, 2750)
	sea._zoom_to = 2.0
	sea._camera.zoom = Vector2(2, 2)
	sea._hud.visible = false
	boat.set_pose("wait")
	for i: int in 90:
		await process_frame
	var by: Dictionary = {}
	for f: Dictionary in sea.session.save["species"]:
		by[f["name"]] = f
	var out: Image = null
	var cols: int = 9
	var cell: Vector2i = Vector2i(420, 380)
	var names: PackedStringArray = args.slice(1)
	for row: int in names.size():
		boat.set_pose("wait")
		var r: ReelFight = ReelFight.new()
		r.boat = boat
		r.result = "catch"
		r.length_s = 0.85
		r.fish = by[names[row]]
		r.fish_art = Skipper.tex("fish/%s" % ResultCard.fish_art_path(names[row]).get_file())
		boat.get_parent().add_child(r)
		for i: int in 17:
			await process_frame
		for c: int in cols:
			await RenderingServer.frame_post_draw
			var im: Image = root.get_texture().get_image()
			if out == null:
				out = Image.create(cols * cell.x, names.size() * cell.y, false, im.get_format())
			var at: Vector2 = (boat.get_parent() as CanvasItem).get_global_transform_with_canvas() * boat.position
			out.blit_rect(im, Rect2i(Vector2i(at) - Vector2i(150, 250), cell), Vector2i(c * cell.x, row * cell.y))
			for i: int in 4:
				await process_frame
		while is_instance_valid(r):
			await process_frame
		boat.set_pose("rest")
		for i: int in 40:
			await process_frame
	out.resize(out.get_width() / 2, out.get_height() / 2)
	out.save_png(args[0])
	quit()
