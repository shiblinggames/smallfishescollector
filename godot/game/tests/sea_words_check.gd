extends SceneTree
## THE WORDS ON THE SEA (2026-12-28): a name keeps its size on the screen however
## far the view is drawn back, says what they are only near, and a crewmate's is
## always up; a note comes in at the top right and stays on the screen; the
## follow card shows who is still in the fight, goes on, and can be put away.
##
##   godot --headless --path godot/game -s tests/sea_words_check.gd

const SeaFolk = preload("res://game/sea_folk.gd")
const SeaAtmos = preload("res://game/sea_atmos.gd")
const RaidT = preload("res://game/raid_table.gd")
var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func frames(n: int) -> void:
	for f: int in n:
		await process_frame


func _init() -> void:
	Captains.dir_override = "user://sea_words_captains"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(5)
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	var hud: FishingHud = sea._hud

	# Two crewmates side by side: one size on the screen, and never overprinted.
	var ms: Array = []
	for i: int in 2:
		var m: Shipmate = sea._mate("mate%d" % i)
		m.set_mate_name(["Ben_the_Bold", "Cleopatra"][i])
		m.state({ "x": sea._boat.position.x + 60.0 * i, "y": sea._boat.position.y, "pose": "rest", "do": "Fishing the Reef" })
		ms.append(m)
	for z: float in [Sea.ZOOM_MAX, Sea.ZOOM_MIN]:
		sea._zoom_to = z
		await frames(200)
		sea._plates_apart()
		await frames(60)
		var real: float = sea._camera.zoom.x
		var pl: Control = ms[0]._plate
		check(absf(pl.scale.x * real - 1.0) < 0.08, "a name keeps its size at zoom %.2f (%.2f)" % [real, pl.scale.x * real])
		check(pl.modulate.a > 0.9 and pl._sub.modulate.a > 0.8, "a crewmate's name and doings are up")
		check(absf(ms[0].plate_drop - ms[1].plate_drop) > 20.0, "two names side by side step apart")

	# A stranger: the name fades with distance, what they are shows near.
	var w: Wanderer = Wanderer.new()
	w.info = { "name": "Meg", "x": 0.0, "y": 0.0, "driftR": 1.0, "driftRate": 0.001, "driftPhase": 0.0, "look": {} }
	w.role = "One of the regulars"
	sea._world.add_child(w)
	w.set_process(false)
	for o: Array in [[100.0, true, true], [700.0, true, false], [2500.0, false, false]]:
		w.global_position = sea._camera.get_screen_center_position() + Vector2(o[0], 0)
		for f: int in 30:
			w._plate.hold(0.05, Color.WHITE)
		check((w._plate.modulate.a > 0.5) == o[1], "a stranger's name at %d" % int(o[0]))
		check((w._plate._sub.modulate.a > 0.5) == o[2], "what they are at %d" % int(o[0]))
	w.done = true
	check(w._plate._sub.text == "Traded today", "dealt with today says so")

	# Finn hears of the night as everyone does (he did not: his name went dim
	# and his lantern stayed out).
	SeaFolk.wanderers(sea, Clock.now_ms(), SeaClock.at(Clock.now_ms()), Color(1.7, 1.7, 1.7))
	SeaAtmos.night_water(sea, 0.8, Vector2.ZERO)
	check(sea._finn.lift.r > 1.5 and is_equal_approx(sea._finn.night, 0.8), "Finn's name and lantern are lit at night")

	# THE NEWS. It waits while a fish is on, gathers, and comes by kind.
	var notes: RefCounted = hud._notes
	notes.told.clear()
	notes._news_q.clear()
	notes._to_show.clear()
	notes._note_t = 0.0
	hud.phase = "reeling"
	hud.news("feats", "First Mate", "Recruit a hand.")
	hud.news("feats", "Deep Pockets", "Hold 100 fish.")
	hud.news("feats", "Old Salt", "Fish for a while.")
	hud.news("feats", "Night Owl", "Fish at night.")
	hud.news("finds", "That is the fish", "Step 2 of 4. Take it to the captain who lost a compass off the western shelf, and ask what they saw there.")
	await create_timer(1.0).timeout
	check(notes._news_q.size() == 5 and notes._to_show.is_empty(), "news waits while the line is out")
	check(hud._news_btn.visible and hud._news_btn.text == "News  ·  5 new", "but is counted (%s)" % hud._news_btn.text)
	hud.phase = "idle"
	await frames(20)
	var note: Control = notes._badge_note
	check(note != null and is_instance_valid(note), "then it comes in")
	if note != null:
		var said_n: Array = note.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
		check(said_n[0] == "4 achievements" and str(said_n[1]).ends_with("and 1 more"), "one note for a kind (%s)" % [said_n])
		var r: Rect2 = note.get_global_rect()
		check(Rect2(Vector2.ZERO, hud.size).encloses(r), "all on the screen %s" % r)
		check(r.size.y < 260.0, "no taller than it should be (%d)" % int(r.size.y))
		check(hud.notes_bottom() >= r.end.y, "what sits under it knows where it ends")
	await create_timer(4.4).timeout
	check(not is_instance_valid(note), "it folds away")
	check(is_instance_valid(notes._badge_note), "and the next kind has its turn")
	var many: Array = notes.told_as([{ "kind": "feats", "title": "A", "art": null }, { "kind": "crew", "title": "B", "art": null }, { "kind": "sea", "title": "C", "art": null }])
	check(many.size() == 1 and many[0]["title"] == "3 pieces of news", "many kinds come as one note")
	# All of it, by kind.
	hud.open_news()
	await frames(10)
	var sheet: Control = hud._modal
	check(sheet != null and hud._news_btn.text == "News", "the menu opens, and having looked clears the count")
	if sheet != null:
		var lines: Array = sheet.find_children("*", "Button", true, false).filter(func(x: Node) -> bool: return x is Side.Row)
		check(lines.size() == 2, "a line for each kind there is (%d)" % lines.size())
		(lines[0] as Button).pressed.emit()
		await frames(3)
		var all_said: String = " ".join(sheet.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
		check(all_said.contains("Night Owl") and all_said.contains("First Mate"), "and pressing one shows all of it")
		sheet.close()
		await frames(3)
	GameSettings.set_value("news", "count")
	hud.news("crew", "Ben is on the water")
	await create_timer(1.0).timeout
	check(notes._news_q.is_empty() and hud._news_btn.text == "News  ·  1 new", "set to count only, it is only counted")
	GameSettings.set_value("news", "show")

	# The follow card.
	var t: Node = RaidT.new()
	root.add_child(t)
	var s0: Dictionary = Battle.seat_for(sea.session.store, sea.session.uid, "Anna")
	var seats: Array = []
	for nm: Array in [["anna", "Anna"], ["ben", "Ben"], ["cal", "Cal"]]:
		var c: Dictionary = s0.duplicate(true)
		c["key"] = nm[0]
		c["name"] = nm[1]
		seats.append(c)
	var b: Dictionary = Battle.begin("corsairs_reckoning", seats, "coop")
	b["seats"][0]["fled"] = true
	var ce: Control = (load("res://game/crew_ending.gd") as GDScript).new()
	ce.set("sea", sea)
	ce.set("my_key", "anna")
	ce.set("tables", [[t, "raidTable"]])
	sea._hud_layer.add_child(ce)
	await process_frame
	var st: Dictionary = { "phase": "plan", "seq": 4, "rid": "r1", "raidId": "corsairs_reckoning", "b": b, "gone": { "anna": true }, "result": "", "members": [] }
	t.call("_state", st)
	await frames(20)
	var card: Control = ce.get("_card")
	check(card != null, "the follow card comes up")
	if card != null:
		check(absf(card.get_global_rect().get_center().x - hud.size.x / 2.0) < 3.0, "in the middle of the screen")
		var said: String = " ".join(card.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
		check(said.contains("Ben") and said.contains("Cal") and not said.contains("Anna"), "it shows who is still in it (%s)" % said)
		check(said.contains("fight 1 of"), "and which fight (%s)" % said)
		var kids: Array = card.get_children()
		await frames(5)
		check(card.get_children() == kids, "it is not built again for nothing")
		(card.find_children("*", "Button", true, false)[0] as Button).pressed.emit()
		await frames(3)
		check(ce.get("_card") == null, "Hide puts it away")
	print("  sea words check: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(1 if bad > 0 else 0)
