extends SceneTree
## A NEW FISH PAINTED INTO THE LOG (game/paint_in.gd), in the real book: it
## plays for a new fish on the page, not for an old or uncaught one, waits
## for one below the fold, and does not play twice.
##   godot --headless --path godot/game -s tests/paint_check.gd
## With PAINT_SHOT=<out.png> (and a window) it saves a picture part way.

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func painters(n: Node) -> Array:
	return n.find_children("*", "PaintIn", true, false).filter(func(p: Node) -> bool: return not p.is_queued_for_deletion())


func _init() -> void:
	Captains.dir_override = "user://paint_captains"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	var s: Session = sea.session
	var p: Dictionary = s.profile()
	var now: float = Clock.now_ms()
	p["almanac_viewed_at"] = Js.iso(now - 60000.0)
	# Two new in the Shallows, one long known, one new in the Abyss (below).
	var shallow: Array = (s.save["species"] as Array).filter(func(f: Dictionary) -> bool: return f["habitat"] == "shallows")
	var deep: Array = (s.save["species"] as Array).filter(func(f: Dictionary) -> bool: return f["habitat"] == "abyss")
	for row: Array in [[shallow[0], now], [shallow[1], now], [shallow[2], now - 9e6], [deep[deep.size() - 1], now]]:
		s.save["lifetime"][Js.key(row[0]["id"])] = { "n": 1.0, "first": Js.iso(float(row[1])), "last": Js.iso(float(row[1])) }
	sea._hud._open_log()
	await create_timer(0.3).timeout
	var book: Almanac = sea._locker._almanac
	var all: Array = painters(book)
	check(all.size() == 3, "three new fish wait to be painted (%d)" % all.size())
	await create_timer(0.6).timeout
	var going: int = painters(book).filter(func(q: PaintIn) -> bool: return q._started).size()
	check(going == 2, "the two in view have begun, the one below has not (%d)" % going)
	if OS.get_environment("PAINT_SHOT") != "":
		await create_timer(0.35).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("PAINT_SHOT"))
	await create_timer(2.0).timeout
	check(painters(book).size() == 1, "painted, they are plain pictures again")
	book._draw_room()
	await create_timer(0.4).timeout
	check(painters(book).size() == 1, "redrawn, they do not play again")
	book._scroll.scroll_vertical = 100000
	await create_timer(2.6).timeout
	check(painters(book).is_empty(), "scrolled to, the last one plays")
	print("  paint check: %s" % ("ok" if bad == 0 else "FAILED %d" % bad))
	quit(1 if bad > 0 else 0)
