extends SceneTree
## THE GREAT FISH (core/great_fish.gd): only while Finn wants it, only on its
## own patch, always there, lost without cost but the bait, landed once and
## never kept; and the whole of it
## played: the cast, each stage on the dial, the landing.
##   godot --headless --path godot/game -s tests/great_fish_check.gd
## GREAT_ONLY=runaway: just that one (run them side by side; each is played out).

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://great_fish_check"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	var now: Array = [Time.get_unix_time_from_system() * 1000.0]
	Clock.install(func() -> float: return now[0])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	var db: CaptainStore = sea.session.store
	var uid: String = sea.session.uid
	var p: Dictionary = db.me(uid)
	p["fishing_xp"] = float(Rules.data()["xpTable"][98])
	p["finn_seen_beats"] = []
	var done: Array = []
	for ch: Dictionary in Finn.chapters():
		var jobs: Array = Finn.chapter_quests(str(ch["id"]))
		for q: Dictionary in jobs:
			p["finn_quests_done"] = done.duplicate()
			done.append(q["id"])
			if q["type"] != "catch_great" or not OS.get_environment("GREAT_ONLY") in ["", str(q["great"])]:
				continue
			check(q["id"] == jobs.back()["id"], "%s ends its chapter" % q["id"])
			# (The fight before this one was played on the real clock.)
			now[0] = maxf(now[0], Time.get_unix_time_from_system() * 1000.0)
			Clock.install(func() -> float: return now[0])
			_one(sea, db, uid, p, q, now)
			await _fight(sea, q)
	Clock.install(Callable())
	main.queue_free()
	for f: int in 3:
		await process_frame
	print("  great fish check: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(0 if bad == 0 else 1)


func _one(sea: Sea, db: CaptainStore, uid: String, p: Dictionary, q: Dictionary, now: Array) -> void:
	var d: Dictionary = GreatFish.def(q["great"])
	var at: Vector2 = GreatFish.spot(d)
	var here: Dictionary = { "x": at.x + 100.0, "y": at.y }
	var away: Dictionary = { "x": at.x + float(d["r"]) + 30.0, "y": at.y }
	var bait: String = str(Rules.data()["baits"][0].get("type", "worm")) if Rules.data().get("baits") is Array else "worm"
	db.set_bait_count(uid, bait, 50.0)
	check(Chart.water_at(at).get("id") == d["zone"] and d["zone"] == q["zone"], "%s keeps to its own water" % d["name"])
	check(not Chart.off_shore(at)["hit"] and Chart.berth_at(at).is_empty(), "%s: open water" % d["name"])
	for k: int in 9:
		var q2: Vector2 = at + (Vector2.ZERO if k == 0 else Vector2.from_angle(k * TAU / 8.0) * float(d["r"]))
		check(float(SeaFlow.current_at(q2.x, q2.y)["k"]) < 0.1 and SeaFlow.kelp_at(q2.x, q2.y) < 0.1, "%s: still water, no kelp" % d["name"])
	var fm: Dictionary = Finn.haunt(0.0, 1)
	check(at.distance_to(Vector2(fm["x"], fm["y"])) > 900.0, "%s is clear of Finn" % d["name"])
	var cast: Callable = func(where: Dictionary) -> Dictionary:
		var r: Dictionary = RulesApi.run(db, uid, "castLine", [bait, d["zone"], where])
		now[0] += 60000.0
		return r
	var reel: Callable = func(s: Dictionary, result: String) -> Dictionary:
		return RulesApi.run(db, uid, "reelIn", [float(s["fishId"]), result, bait])
	p["finn_quest"] = null
	var s0: Dictionary = cast.call(here)
	check(not s0.has("error") and not s0.has("great"), "nothing there before Finn asks (%s)" % str(s0.get("error", "")))
	reel.call(s0, "miss")
	p["finn_quest"] = { "id": q["id"], "tally0": 0.0 }
	for i: int in 6:
		var s1: Dictionary = cast.call(here)
		check(s1.get("great") == q["great"], "it always bites on its patch")
		check(reel.call(s1, ["miss", "penalty"][i % 2]).get("caught") == false, "missed, it is gone")
	check(not (cast.call(away) as Dictionary).has("great"), "and not off it")
	# A line left out elsewhere does not stand in for it.
	var s2: Dictionary = cast.call(here)
	check(s2.get("great") == q["great"], "an ordinary line left out does not stand in for it")
	var hold: float = db.hold_count(uid)
	var life: float = Finn.lifetime_catches(db, uid)
	var xp: float = Js.num(p["fishing_xp"])
	var r2: Dictionary = reel.call(s2, "perfect")
	check(r2.get("caught") == true and r2.get("great") == q["great"] and (r2["fish"] as Dictionary)["name"] == d["name"], "landed, by its name")
	check(Js.num(p["fishing_xp"]) > xp and Js.num(p["fishing_xp"]) - xp < 5000.0, "a catch's XP")
	check(db.hold_count(uid) == hold and Finn.lifetime_catches(db, uid) == life and r2["isShiny"] == false, "nothing kept, nothing logged")
	check(str((db.species(float(d["speciesId"])) as Dictionary)["name"]) != d["name"], "its kind keeps its own name")
	check(Finn.state(db, uid)["questReady"] == true, "the job is done")
	check(not (cast.call(here) as Dictionary).has("great"), "and it is gone from there")
	p["pending_cast"] = null
	p["finn_tally"] = {}


func _fight(sea: Sea, q: Dictionary) -> void:
	var d: Dictionary = GreatFish.asked(sea.session.profile())
	var hud: FishingHud = sea._hud
	sea._boat.position = GreatFish.spot(d)
	load("res://game/sea_folk.gd").finn_refresh(sea)
	check(sea._great != null and sea._great.near(sea._boat.position), "its shape is on the water")
	# Played through as a captain would: cast, each stage struck, landed.
	Clock.install(Callable())
	var db: CaptainStore = sea.session.store
	db.set_bait_count(sea.session.uid, "worm", 50.0)
	hud.refresh()
	sea._spot_t = 0.0
	for f: int in 5:
		await process_frame
	check(hud._great == d["name"], "the button names it (%s)" % hud._great)
	hud._loop.cast()
	var stages: Array = d["stages"]
	for i: int in stages.size():
		for f: int in 4000:
			if hud.phase == "hooked" and int(hud._boss.get("stage", 0)) == i + 1:
				break
			await process_frame
		check(hud.phase == "hooked" and hud._dial.mechanic == stages[i], "stage %d is %s (%s)" % [i + 1, stages[i], hud._dial.mechanic])
		for f: int in 4000:
			if hud._dial.zone_at(hud._dial.angle) == "catch":
				break
			await process_frame
		hud._dial.strike()
	var scene: Variant = null
	for f: int in 4000:
		if hud._modal is AncientScenes:
			scene = hud._modal
			break
		await process_frame
	check(scene != null and (scene as AncientScenes).kind == "great", "landed: it comes up out of the water")
	if scene != null:
		(scene as AncientScenes)._finish()
	for f: int in 90:
		await process_frame
	check(hud._modal == null, "and the sea is back")
	load("res://game/sea_folk.gd").finn_refresh(sea)
	await process_frame
	check(sea._great == null and sea._finn.mark == "!", "its shape gone, Finn waiting on you")
