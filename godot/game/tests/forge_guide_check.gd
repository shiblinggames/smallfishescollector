extends SceneTree
## THE FORGE'S GUIDE ON SCREEN (Godot port): one item on the anvil shows all it
## can become and never names what is not found; a lead pressed lays its other
## part; a pair found says so; an empty anvil shows what is ready.
##
##   godot --headless --path godot/game -s tests/forge_guide_check.gd

var bad: int = 0
var bench: ForgeBench


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _all() -> String:
	var out: String = ""
	for n: Node in bench._right.find_children("*", "Label", true, false):
		if not n.is_queued_for_deletion():
			out += (n as Label).text + "\n"
	return out


func _leads() -> Array:
	return bench._right.find_children("*", "Button", true, false).filter(func(n: Node) -> bool: return n is ForgeWeb.Lead and not n.is_queued_for_deletion())


func _tick(n: int = 4) -> void:
	for i: int in n:
		await process_frame


func _init() -> void:
	Captains.dir_override = "user://forge_guide_check"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	var p: Dictionary = sea.session.profile()
	p["gauntlet_upgrades"] = ["forge"]
	p["forge_recipes_learned"] = ["marauders_cannon"]
	p["raid_items"] = ["corsair_prime_cannon", "davys_hand_cannon", "captains_carapace", "corsair_cannon", "admirals_eye"]
	sea._dock("forge_isle")
	await _tick(12)
	for n: Node in sea._room_layer.get_children():
		if n is ForgeBench:
			bench = n
	check(bench != null, "the forge opens")
	if bench == null:
		quit(1)
		return
	check(_leads().size() == 1 and _all().contains("Marauder's Cannon"), "an empty anvil shows what is ready")
	bench._press("corsair_prime_cannon")
	await _tick()
	check(_leads().size() == 4, "four things it can become (%d)" % _leads().size())
	var said: String = _all()
	check(said.contains("Marauder's Cannon") and said.count("Not found yet") == 3, "one named, three not")
	check(not said.contains("Dreadnought") and not said.contains("Siege") and not said.contains("Warlord"), "nothing unfound is named")
	check(said.contains("Something you hold fits") and said.count("You don't hold the other part yet") == 2, "it says which are worth a try")
	check(bench._work.web._links.size() == 4, "a thread to each")
	bench._press("davys_hand_cannon")
	await _tick()
	check(_all().contains("Marauder's Cannon") and not _all().contains("New recipe"), "a known pair is no news")
	bench._clear()
	bench._press("corsair_prime_cannon")
	bench._press("captains_carapace")
	await _tick()
	check(_all().contains("New recipe found") and _all().contains("Dreadnought Cannon"), "a new pair is")
	check(_all().contains("which could also make"), "and says what it gives up")
	bench._clear()
	bench._press("corsair_prime_cannon")
	await _tick()
	check(bench._shelved().any(func(o: Dictionary) -> bool: return o["id"] == "admirals_eye" and o["no"] and o["sub"] == "Won't fuse"), "nothing left worth trying says so in the tray")
	for l: ForgeWeb.Lead in _leads():
		if l.known:
			l.pressed.emit()
			break
	await _tick()
	check(bench._slots[0] != "" and bench._slots[1] != "", "a lead pressed lays its other part")
	bench._clear()
	bench._press("corsair_cannon")
	await _tick()
	check(_all().contains("Accelerator"), "an epic shows its legendary and what it needs")
	print("  forge guide check: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(0 if bad == 0 else 1)
