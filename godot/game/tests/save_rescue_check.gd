extends SceneTree
## A save caught between its two names (SaveFile.rescue) comes back; one that
## never finished does not.
##   godot --headless --path . -s tests/save_rescue_check.gd

var bad: int = 0


func _init() -> void:
	var d: String = "user://test_rescue"
	DirAccess.make_dir_recursive_absolute(d)
	for f: String in DirAccess.get_files_at(d):
		DirAccess.remove_absolute("%s/%s" % [d, f])
	Captains.dir_override = d
	for id: String in ["lost", "both", "torn"]:
		var made: Dictionary = Captains.create(id)
		(made["save"]["profile"] as Dictionary)["doubloons"] = 77.0
		Captains.write(made["save"], made["carried"])
	DirAccess.rename_absolute("%s/lost.json" % d, "%s/lost.json.tmp" % d)
	DirAccess.copy_absolute("%s/both.json" % d, "%s/both.json.tmp" % d)
	var half: String = FileAccess.get_file_as_string("%s/torn.json" % d)
	DirAccess.remove_absolute("%s/torn.json" % d)
	FileAccess.open("%s/torn.json.tmp" % d, FileAccess.WRITE).store_string(half.left(half.length() >> 1))
	var here: Array = Captains.list()
	here.sort()
	check(here == ["both", "lost"], "the lost captain is back and the torn one is not (%s)" % str(here))
	check(Js.num(Captains.open("lost").get("save", {}).get("profile", {}).get("doubloons")) == 77.0, "with everything aboard")
	check(not FileAccess.file_exists("%s/both.json.tmp" % d), "a write beside its save is cleared away")
	print("  save rescue: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(0 if bad == 0 else 1)


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)
