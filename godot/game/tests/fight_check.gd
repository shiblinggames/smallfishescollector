extends SceneTree
## EACH KIND OF FISH'S FIGHT (game/reel_fight.gd), in the real sea: every way
## of coming in, landed, missed and snagged, ends where it should and leaves
## nothing behind.
##   godot --headless --path godot/game -s tests/fight_check.gd

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://fight_captains"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	var boat: Boat = sea._boat
	boat.set_pose("wait")
	for i: int in 5:
		await process_frame
	var by_name: Dictionary = {}
	for f: Dictionary in sea.session.save["species"]:
		by_name[f["name"]] = f
	var fights: Dictionary = Rules.data()["fishFights"]
	for s: String in fights:
		for n: String in fights[s]:
			check(by_name.has(n) and ReelFight.style_of(by_name[n]) == s, "%s fights as %s" % [n, s])
	for w: Array in [["Bluegill", "skitter"], ["Arapaima", "heavy"], ["Largemouth Bass", "thrash"], ["Megalodon", "heavy"], ["Sea Pig", "skitter"]]:
		check(ReelFight.style_of(by_name[w[0]]) == w[1], "%s: %s" % [w[0], w[1]])
	var under: Node = boat.field.under_world
	var before: int = under.get_child_count()
	for n: String in ["Bluegill", "Largemouth Bass", "Arapaima", "Wahoo", "Manta Ray", "Moray Eel", "Giant Squid", "Electric Eel", "Anglerfish"]:
		for result: String in ["perfect", "catch", "miss", "penalty"]:
			var r: ReelFight = ReelFight.new()
			r.boat = boat
			r.result = result
			r.length_s = 0.25
			r.fish = by_name[n]
			r.fish_art = Skipper.tex("fish/%s" % ResultCard.fish_art_path(n).get_file())
			boat.get_parent().add_child(r)
			var last: Vector2 = r._at
			var step: float = 0.0
			while is_instance_valid(r) and not r.is_queued_for_deletion():
				if result == "catch":
					step = maxf(step, r._now_at.distance_to(last))
					last = r._now_at
				await process_frame
			if result == "catch":
				check(last.distance_to(r._to if is_instance_valid(r) else last) < 60.0, "%s comes to the boat" % n)
			await process_frame
			check(not is_instance_valid(r), "%s, %s: the fight ends" % [n, result])
	await create_timer(1.8).timeout
	check(under.get_child_count() <= before, "nothing is left in the water (%d, was %d)" % [under.get_child_count(), before])
	print("  fight check: %s" % ("ok" if bad == 0 else "FAILED %d" % bad))
	quit(1 if bad > 0 else 0)
