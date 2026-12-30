extends SceneTree
## THE LONG CAST'S PORT JOBS, through the rules (Godot port): the ladder with
## the port's eight slotted in (and the web's 32 alone under parity), every job
## worked from first meeting to the last giant on a scratch captain, the new
## types counted only by their own catches (the fish he describes, the light
## and weather at the cast's spot, a shoal, a trophy), and the description
## veiled.
##
##   godot --headless --path godot/game -s tests/finn_check.gd

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://finn_captains"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	# Midday on the sea (the conditions jobs must not be met by the hour the
	# test happens to run at: at night an ordinary catch is a night catch).
	var cycle: float = SeaClock.CYCLE_MS
	var noon: float = floor(Time.get_unix_time_from_system() * 1000.0 / cycle) * cycle + cycle * 0.1
	Clock.install(func() -> float: return noon)
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	var db: CaptainStore = sea.session.store
	var uid: String = sea.session.uid
	var ladder: Array = Finn.quests()
	check(ladder.size() == 45, "the ladder is the web's 32 and the port's 13 (%d)" % ladder.size())
	var ids: Array = ladder.map(func(q: Dictionary) -> String: return q["id"])
	check(ids.find("p1") == ids.find("q3") + 1, "p1 follows q3")
	var p1: Dictionary = Finn.quest_by_id("p1")
	check(p1.has("hint") and not str(p1["hint"]).to_lower().contains("walleye"), "the fish he describes is not named (%s)" % str(p1.get("hint", "")))
	check(str(p1["give"]).contains("40 years"), "he says the description (in his own words)")
	# The story opens the water (Finn.water_lock).
	var ch1: Array = Finn.chapter_quests("the_hand").map(func(q: Dictionary) -> String: return q["id"])
	check(Finn.water_lock("shallows", 1, []) == "", "the Shallows are open from the start")
	check(Finn.water_lock("open_waters", 14, ch1).contains("Fishing 15"), "Open Waters wants its level first")
	check(Finn.water_lock("open_waters", 40, []).contains("Finish The Hand on the Rod"), "and Finn's first chapter")
	check(Finn.water_lock("open_waters", 15, ch1) == "", "both, and it is open")
	check(Finn.water_lock("deep", 90, ch1).contains("Past the Shelf"), "the Deep waits on Chapter II")
	# A captain past Chapter I before the port added jobs to it (kingkong, 2026-12-29).
	var old: Dictionary = { "species": [{ "id": 7.0, "habitat": "abyss" }], "lifetime": { "7": { "n": 1.0 } }, "profile": { "finn_quests_done": ["q1", "q2", "q3", "q21", "q22", "q23"], "finn_quest": { "id": "q4" } } }
	var crewed: Dictionary = old.duplicate(true)
	Finn.keep_waters(old, true)
	Finn.keep_waters(crewed, false)
	var was: Array = old["profile"]["finn_quests_done"]
	check(Finn.water_lock("open_waters", 40, was) != "" and Finn.water_lock("open_waters", 40, was, old["profile"]["waters_kept"]) == "", "a water his job is in stays open")
	check(old["profile"]["waters_kept"] == ["open_waters", "abyss"], "and so does one fished before (%s)" % [old["profile"]["waters_kept"]])
	check(crewed["profile"]["waters_kept"] == ["open_waters"], "but a crew's log opens nothing for one of them")
	check(Finn.water_lock("open_waters", 10, was, ["open_waters"]).contains("Fishing 15"), "the level still counts")
	var green: Dictionary = { "species": old["species"], "lifetime": {}, "profile": { "finn_quests_done": ["q1"], "finn_quest": { "id": "q2" } } }
	Finn.keep_waters(green, true)
	check(not (green["profile"] as Dictionary).has("waters_kept"), "a new captain still earns each water")
	# The story raises the giants: only the ones he has asked for.
	check((Finn.giants_asked(null, ch1) as Array).is_empty(), "no giant before he asks")
	check(Finn.giants_asked({ "id": "q15" }, ch1) == [144.0], "his open job asks for the Plesiosaurus")
	check(Finn.giants_asked({ "id": "q17" }, ["q15", "q16"]) == [144.0, 145.0, 146.0], "and the ones handed back stay asked")
	# The story waits for its job: Chapter I done below Fishing 15, he says
	# only the gated line and keeps the beat back.
	var row: Dictionary = { "finn_quests_done": ch1, "fishing_xp": 0.0, "finn_seen_beats": [] }
	var rung: Dictionary = Finn._next_rung(db, uid, row)
	check(rung["quest"] == null and (rung["lines"] as Array).size() == 1 and str(rung["lines"][0]) == str(Finn.quest_by_id("q4")["gated"]), "below the level: only the gated line (%s)" % str(rung["lines"]))
	check((rung["seen"] as Array).is_empty(), "and the story kept back")
	# Work the whole ladder.
	var prof: Dictionary = db.me(uid)
	prof["fishing_xp"] = float(Rules.data()["xpTable"][98])
	var handed: int = 0
	for k: int in 200:
		var st: Dictionary = Finn.state(db, uid)
		if st["quest"] == null:
			var r: Variant = Finn.speak(db, uid, float(st["encounters"]))
			st = Finn.state(db, uid)
			if st["quest"] == null:
				break
		var q: Dictionary = Finn.quest_by_id(st["quest"]["id"])
		check(not st["quest"]["done"], "%s starts not done" % q["id"])
		# A rarity job needs a fish of that rarity that can rise before its
		# giant is asked for (the Ancient Deep's only legendaries are giants).
		if q["type"] == "catch_rarity":
			var any: bool = false
			for f: Dictionary in db.save["species"]:
				if f["habitat"] == q.get("zone") and float(f["bite_rarity"]) >= float(q["minRarity"]) and Js.num(f.get("sell_value")) > 0.0:
					any = true
			check(any, "%s asks for a rarity its water can give" % q["id"])
		_work(db, uid, q, sea)
		st = Finn.state(db, uid)
		check(st["quest"]["done"], "%s is done once worked (%s)" % [q["id"], str(st["quest"]["progressText"])])
		var t: Dictionary = Finn.turn_in(db, uid)
		check(not t.has("error"), "%s hands in (%s)" % [q["id"], str(t.get("error", ""))])
		handed += 1
	check(handed == 45, "every job handed in (%d)" % handed)
	# Gone from the south once The Long Quiet has played, and not before; a job
	# still to hand in keeps him.
	load("res://game/sea_folk.gd").finn_refresh(sea)
	check(not sea._finn.gone and sea._finn.near(sea._finn.position), "his jobs done, he is still there to hail")
	prof["raid_node_progress"] = { "cleared": ["the_long_quiet"] }
	var last_id: Variant = (prof["finn_quests_done"] as Array).pop_back()
	load("res://game/sea_folk.gd").finn_refresh(sea)
	check(not sea._finn.gone, "a job still to hand in keeps him")
	(prof["finn_quests_done"] as Array).append(last_id)
	load("res://game/sea_folk.gd").finn_refresh(sea)
	check(sea._finn.gone and sea._finn.mark == "", "after The Long Quiet he is gone")
	check(not sea._finn.near(sea._finn.position), "and nobody is there to hail")
	check(not sea._finn.skipper._roles.has("skin") and sea._finn.skipper._hull_sprite != null, "only his boat is left")
	print("  finn check: %s (%d jobs)" % ["ok" if bad == 0 else "%d FAILED" % bad, handed])
	quit(0 if bad == 0 else 1)


## Do what a job asks, the way a catch would; and check the port's types are
## not done by the wrong catches first.
func _work(db: CaptainStore, uid: String, q: Dictionary, sea: Sea) -> void:
	var prof: Dictionary = db.me(uid)
	var target: float = float(q["target"])
	match q["type"]:
		"catch_ancient":
			prof["ancient_catches"] = Js.list(prof.get("ancient_catches")) + [q["ancientId"]]
		"catch_species":
			# Another fish of the same water does not count.
			_land(db, uid, _other_species(db, q))
			check(not Finn.state(db, uid)["quest"]["done"], "%s: the wrong fish does not count" % q["id"])
			_land(db, uid, float(q["speciesId"]))
		"catch_distinct":
			var kinds: Array = []
			for f: Dictionary in db.save["species"]:
				if f["habitat"] == q["zone"] and kinds.size() < int(target):
					kinds.append(float(f["id"]))
			Finn.on_catch(db, uid, { "fish": { "habitat": q["zone"], "id": kinds[0] } })
			Finn.on_catch(db, uid, { "fish": { "habitat": q["zone"], "id": kinds[0] } })
			check(Finn.state(db, uid)["quest"]["have"] == 1.0, "%s: the same kind twice counts once" % q["id"])
			Finn.on_catch(db, uid, { "fish": { "habitat": "shallows", "id": 1.0 } })
			check(Finn.state(db, uid)["quest"]["have"] == 1.0, "%s: another water does not count" % q["id"])
			for id: float in kinds:
				Finn.on_catch(db, uid, { "fish": { "habitat": q["zone"], "id": id } })
		"catch_great":
			# The same kind, caught as any other, is not him.
			Finn.on_catch(db, uid, { "fish": { "habitat": q["zone"], "id": GreatFish.def(q["great"])["speciesId"] } })
			check(Finn.state(db, uid)["quest"]["have"] == 0.0, "%s: another of its kind does not count" % q["id"])
			Finn.on_catch(db, uid, { "fish": { "habitat": q["zone"] }, "great": q["great"] })
		"catch_condition", "catch_hotspot", "catch_trophy", "catch_big":
			# A catch in the water, not under the condition: nothing. (At a
			# moment the condition is not on: the weather follows the clock.)
			prof["finn_cast_at"] = { "x": 0.0, "y": 99999.0 }
			if q["type"] == "catch_condition":
				var t0: float = Clock.now_ms()
				for k: int in 400:
					if not FishBias.conditions(Vector2(0.0, 99999.0), t0 + k * 600000.0).has(str(q.get("cond", ""))):
						t0 += k * 600000.0
						break
				var fixed: float = t0
				Clock.install(func() -> float: return fixed)
			Finn.on_catch(db, uid, { "fish": { "habitat": q["zone"] }, "sizeTier": "small" })
			check(Finn.state(db, uid)["quest"]["have"] == 0.0, "%s: an ordinary catch does not count" % q["id"])
			if q["type"] == "catch_big":
				Finn.on_catch(db, uid, { "fish": { "habitat": q["zone"] }, "sizeTier": "large" })
				check(Finn.state(db, uid)["quest"]["have"] == 1.0, "%s: a large one does" % q["id"])
			Clock.install(Callable())
			var tally: Dictionary = Js.obj(prof.get("finn_tally")).duplicate()
			tally[Finn.tally_key(q)] = Js.num(tally.get(Finn.tally_key(q))) + target
			prof["finn_tally"] = tally
		_:
			var zone: String = str(q.get("zone", "shallows"))
			var pick: float = -1.0
			for f: Dictionary in db.save["species"]:
				if f["habitat"] == zone and float(f["bite_rarity"]) >= float(q.get("minRarity", 0)):
					pick = float(f["id"])
					break
			for i: int in int(target):
				_land(db, uid, pick)
			var zp: Dictionary = Js.obj(prof.get("zone_perfects")).duplicate()
			zp[zone] = Js.num(zp.get(zone)) + target
			prof["zone_perfects"] = zp
			prof["current_perfect_streak"] = target


func _land(db: CaptainStore, uid: String, id: float) -> void:
	db.me(uid)
	var lt: Dictionary = db.save["lifetime"]
	var k: String = Js.key(id)
	var n: float = Js.num((lt.get(k, {}) as Dictionary).get("n")) if lt.get(k) is Dictionary else 0.0
	lt[k] = { "n": n + 1.0, "last": "2026-10-03T00:00:00.000Z" }


func _other_species(db: CaptainStore, q: Dictionary) -> float:
	for f: Dictionary in db.save["species"]:
		if f["habitat"] == q["zone"] and float(f["id"]) != float(q["speciesId"]):
			return float(f["id"])
	return -1.0
