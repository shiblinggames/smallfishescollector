extends SceneTree
## BAKES port_art/finn_portrait.png: the Finn on the water (FinnHull._look),
## rod and parrot and all, for the story scenes, which draw him from a picture.
## Run it with a window after his look changes, then node tools/setup.mjs.
##   godot --path . -s tests/finn_picture.gd


func _init() -> void:
	await process_frame
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1400, 1200)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var sk: Skipper = Skipper.new()
	sk.box_scale = 5.0
	sk.position = Vector2(760, 760)
	vp.add_child(sk)
	sk.set_look(FinnHull._look())
	# (The line is a live thing, and comes out as a thick grey bar in a picture.)
	for c: Node in sk.get_children():
		if c is FishingLine:
			(c as FishingLine).visible = false
	for i: int in 30:
		await process_frame
	var im: Image = vp.get_texture().get_image()
	im = im.get_region(im.get_used_rect().grow(4))
	im.convert(Image.FORMAT_RGBA8)
	# A see-through viewport darkens what is half clear (the rod's glow): undone.
	for y: int in im.get_height():
		for x: int in im.get_width():
			var c: Color = im.get_pixel(x, y)
			if c.a > 0.0 and c.a < 1.0:
				im.set_pixel(x, y, Color(minf(1.0, c.r / c.a), minf(1.0, c.g / c.a), minf(1.0, c.b / c.a), c.a))
	print(im.get_size(), " ", im.save_png("res://port_art/finn_portrait.png"))
	quit()
