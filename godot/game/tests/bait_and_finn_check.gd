extends SceneTree
## THE BAIT PICKER AND FINN'S WORDS FOR A GIANT, pressed through (2026-12-28):
## the picker opens with every bait aboard, says what each does, puts the one
## pressed on the line and goes; Finn's lines come one after another and end.
##
##   godot --headless --path godot/game -s tests/bait_and_finn_check.gd

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://bait_finn_captains"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for f: int in 5:
		await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	var hud: FishingHud = sea._hud
	for b: String in ["worm", "minnow", "anglers_formula"]:
		sea.session.store.add_bait(sea.session.uid, b, 7.0)
	hud.refresh()
	hud._toggle_bait_picker()
	for f: int in 20:
		await process_frame
	var pk: Control = hud._bait_picker._picker
	check(pk != null, "the picker opens")
	if pk != null:
		var row: Array = pk.find_children("*", "Button", true, false)
		check(row.size() == hud.session.baits().size(), "every bait aboard is there (%d)" % row.size())
		for t: Button in row:
			t.mouse_entered.emit()
			await process_frame
			check(hud._bait_picker._about.get_child_count() == 2, "%s says what it does" % t.get_meta("bait"))
		var last: Button = row[row.size() - 1]
		var want: String = str(last.get_meta("bait"))
		last.pressed.emit()
		check(str(hud._bait) == want, "the one pressed is on the line")
		check(hud._bait_picker._picker == null, "and the picker goes")
	var a: AncientScenes = AncientScenes.new()
	a.kind = "finn"
	a.data = { "id": 146.0, "name": "Mosasaurus", "beat": (Rules.data()["finnAncientBeats"] as Dictionary)["146"] }
	var over: Array = [false]
	a.done.connect(func() -> void: over[0] = true)
	hud.add_child(a)
	var n: int = a._lines.size()
	check(n > 0, "Finn has words")
	for i: int in n:
		check(a._line_i == i and not over[0], "line %d is up" % i)
		a._press()
		await process_frame
		await process_frame
		check(a._text.text == AncientScenes._plain(str(a._lines[i]["text"])), "a press finishes line %d" % i)
		check(a._text.get_line_count() <= 3, "line %d fits its strip (%d lines)" % [i, a._text.get_line_count()])
		a._press()
	check(over[0], "and after the last he is done")
	print("  bait and finn check: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(1 if bad > 0 else 0)
