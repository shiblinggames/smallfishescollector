extends SceneTree
## THE STUDIO MARK (game/studio_card.gd): it goes by itself, any press sends it
## away at once, that press reaches nothing under it, and a Main a test brings
## up has none.
##
##   godot --headless --path godot/game -s tests/studio_card_check.gd

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://studio_check_captains"
	Charter.dir_override = "user://studio_check_charters"
	await process_frame
	var pressed: Array = [0]
	var b: Button = Button.new()
	b.pressed.connect(func() -> void: pressed[0] += 1)
	root.add_child(b)
	b.grab_focus()
	for skip: bool in [true, false]:
		var card: StudioCard = StudioCard.new()
		root.add_child(card)
		var at: int = Time.get_ticks_msec()
		await create_timer(0.3).timeout
		check(is_instance_valid(card), "it is up")
		if skip:
			for down: bool in [true, false]:
				var e: InputEventKey = InputEventKey.new()
				e.keycode = KEY_SPACE
				e.physical_keycode = KEY_SPACE
				e.pressed = down
				root.push_input(e)
			check(pressed[0] == 0, "the press that skips it goes no further")
		while is_instance_valid(card) and Time.get_ticks_msec() - at < 8000:
			await process_frame
		var took: float = (Time.get_ticks_msec() - at) / 1000.0
		check(took < 1.8 if skip else (took > 2.8 and took < 5.0), "gone in time (%.1fs)" % took)
	for down: bool in [true, false]:
		var e2: InputEventKey = InputEventKey.new()
		e2.keycode = KEY_SPACE
		e2.physical_keycode = KEY_SPACE
		e2.pressed = down
		root.push_input(e2)
	check(pressed[0] == 1, "and the screen under it has its keys back")
	b.queue_free()
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await process_frame
	check(not m.get_children().any(func(n: Node) -> bool: return n is StudioCard), "a test's game opens straight on the title")
	m.queue_free()
	await process_frame
	print("studio_card_check: %s" % ("ok" if bad == 0 else "%d wrong" % bad))
	quit(1 if bad > 0 else 0)
