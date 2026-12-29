extends SceneTree
## GOING ASHORE, THE CATCH AND THE TALKS, pressed the way a player presses
## them: the six doors, the note that must stay long enough to read, a word
## with Finn from his first line to a job taken and handed back, a regular's
## friendship moment, and an isle's card.
##   godot --headless --path . -s tests/talk_check.gd

const Cam = preload("res://game/sea_camera.gd")

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://talk_captains"
	if DirAccess.dir_exists_absolute(Captains.dir_override):
		for f: String in DirAccess.get_files_at(Captains.dir_override):
			DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	var hud: FishingHud = sea._hud
	hud.refresh()

	# Six doors; the Market's goes to the Market.
	sea._go_ashore()
	await process_frame
	var a: Ashore = _of(sea._hud_layer, Ashore)
	check(a != null, "going ashore opens the picker")
	var doors: Array = a.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return b is Ashore.Door)
	check(doors.size() == 6, "six doors (%d)" % doors.size())
	for b: Button in doors:
		if b.get_meta("key") == "market":
			b.pressed.emit()
	await process_frame
	await process_frame
	check(not is_instance_valid(a) or a.is_queued_for_deletion(), "the picker is gone")
	var market: Control = null
	for c: Node in sea._room_layer.get_children() + sea._hud_layer.get_children():
		if c is MarketRoom:
			market = c
	check(market != null, "the Market's door goes in")
	if market != null:
		market.close()
	for i: int in 30:
		await process_frame

	# The everyday note: up, read, and gone.
	hud._loop._catch_note({ "fish": sea.session.store.species(4.0), "sizeIn": 7.4, "isNewSpecies": true, "catchQty": 1.0 }, true)
	await create_timer(1.6).timeout
	var note: Control = null
	for c: Node in hud.get_children():
		if c is HBoxContainer and c.get_child_count() == 2 and c.get_child(0) is TextureRect:
			note = c
	check(note != null and note.modulate.a > 0.95, "the catch note is still there to read after a second and a half")
	await create_timer(2.4).timeout
	check(not is_instance_valid(note), "and then it goes")

	# Finn: his lines, the job taken; then the job done and handed over.
	sea._open_finn()
	check(await _through(sea, "Take the job"), "Finn gives a job and it is taken")
	var q: Variant = sea.session.profile().get("finn_quest")
	var st: Dictionary = await sea.session.act("finnState")
	check(st.get("quest") is Dictionary, "the job is on (%s)" % str(q))
	sea._finn_st = st.duplicate(true)
	var scene: FinnScene = FinnScene.new()
	scene.session = sea.session
	scene.st = st.duplicate(true)
	scene.st["questReady"] = true
	sea._hold(scene, sea._hud_layer)
	await process_frame
	await process_frame
	check(scene._slip != null, "a finished job shows its slip")
	scene._line.finish()
	await process_frame
	check(scene._choices.get_child_count() == 1, "and one thing to do, hand it over")
	scene.close()
	check(Motion.closing(scene), "Leave closes it")
	for i: int in 30:
		await process_frame

	# A regular: the friendship moment, dropped by its button, words waiting.
	var f: FolkScene = FolkScene.new()
	f.session = sea.session
	f.folk = Folk.by_id("meg")
	f.rap = { "points": 0.0, "tier": 0 }
	sea._hold(f, sea._hud_layer)
	await process_frame
	f._line.finish()
	await process_frame
	check(f._choices.get_child_count() >= 3, "Meg can be asked things (%d)" % f._choices.get_child_count())
	f._raise_crest(1, "All right.")
	await process_frame
	check(f._crest != null and not f._field.visible, "the friendship moment has the screen")
	f._back()
	check(f._crest == null and f._field.visible, "Back lets it go first")
	f._back()
	check(Motion.closing(f), "then leaves")

	# An isle's card, shut by its button.
	var p: Control = SeaFinds.panel(sea._room_layer, "sea/isle-chest-open.png", "Ashore", "A rock", ["Words."], [[120.0, "doubloons"]])
	await process_frame
	(p.find_children("*", "Button", true, false)[0] as Button).pressed.emit()
	check(Motion.closing(p), "Back to the water shuts it")
	for i: int in 30:
		await process_frame
	check(not is_instance_valid(p), "and it is gone")

	# The land's foam goes with the land in a fight.
	sea._stage_last = { "shift": Vector2.ZERO, "zoom": 1.0 }
	sea._stage_k = 1.0
	Cam.fight_clear(sea)
	check(float(sea._water.get_shader_parameter("u_land")) < 0.01, "no land, no foam")
	sea._stage_k = 0.0
	Cam.fight_clear(sea)
	check(float(sea._water.get_shader_parameter("u_land")) > 0.99, "the land is back, and its foam")

	print("  talk check: %s" % ("ok" if bad == 0 else "%d failed" % bad))
	quit(0 if bad == 0 else 1)


## Press on through a talk until the choice that starts with `want` is pressed
## and the talk has closed.
func _through(sea: Sea, want: String) -> bool:
	var took: bool = false
	for i: int in 900:
		await process_frame
		var sc: FinnScene = _of(sea._hud_layer, FinnScene)
		if sc == null:
			return took
		var ch: ChapterCard = _of(sc, ChapterCard)
		if ch != null:
			ch._go()
			continue
		if sc._line.typing:
			sc._line.finish()
			continue
		if sc._busy or sc._choices.get_child_count() == 0:
			continue
		var b: Button = sc._choices.get_child(0)
		var words: Array = b.find_children("*", "Label", true, false)
		if (words[0] as Label).text == want:
			took = true
		b.pressed.emit()
	return false


func _of(n: Node, type: Variant) -> Variant:
	for c: Node in n.get_children():
		if is_instance_of(c, type) and not Motion.closing(c):
			return c
	return null
