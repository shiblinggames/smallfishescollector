extends SceneTree
## BOOSTS FROM HOME (core/home_boosts.gd; Kong, 2026-12-28), in one process:
## what each place gives by what stands in it, the fish it takes, one on each
## side, the time (running out, stopped while nobody plays, a crewmate's clock),
## each boost counting where it should and nowhere else, a raid keeping what it
## took aboard, a crew sharing one, and the page and the row pressed through.
##
##   godot --headless --path godot/game -s tests/home_boosts_check.gd

var bad: int = 0
var clock: Array = [1.8e12]


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func fish(s: Session, n: float) -> void:
	for f: Dictionary in s.store.save["species"]:
		if f["habitat"] == "shallows" and Js.num(f.get("sell_value")) > 0.0:
			s.store.save["hold"][Js.key(f["id"])] = n
			return


func land(s: Session, keep: float, rx: float) -> Dictionary:
	var f: Dictionary = {}
	for x: Dictionary in s.store.save["species"]:
		if x["habitat"] == "shallows":
			f = x
			break
	return FishingRules.land_fish({ "profile": s.profile(), "fish": f, "result": "good", "baitType": "worm",
		"rod": Rules.effective_rod(0.0, null), "eye": Rules.eye_from_profile(s.profile()), "renownXpMult": rx, "keepBait": keep,
		"doubleCatch": false, "jackpotMult": 1.0, "lockedCatchQty": 1.0, "holdCount": 0.0, "holdCapacity": 100.0 })


func _init() -> void:
	Captains.dir_override = "user://boost_check_captains"
	Charter.dir_override = "user://boost_check_charters"
	for d: String in [Captains.dir_override, Charter.dir_override]:
		if DirAccess.dir_exists_absolute(d):
			for f: String in DirAccess.get_files_at(d):
				DirAccess.remove_absolute("%s/%s" % [d, f])
	await process_frame
	Clock.install(func() -> float: return clock[0])
	var made: Dictionary = Captains.create(Captains.new_id())
	var s: Session = Session.new(made["save"], made["carried"])
	var db: CaptainStore = s.store
	s.profile()["doubloons"] = 9000000.0

	# ── The lean-to's hearth, for nothing but fish ──
	check(HomeBoosts.strength(db, s.uid, "hearth") == 3.0, "the free hearth gives 3 hull")
	check(HomeBoosts.strength(db, s.uid, "floor") == 0.0, "the floor waits for a cottage")
	check((await s.act("homeBoost", ["hearth"])).has("error"), "no fish, no stew")
	fish(s, 12.0)
	var plain: Dictionary = Battle.seat_for(db, s.uid)
	check((await s.act("homeBoost", ["floor"])).has("error"), "nothing there yet")
	check((await s.act("homeBoost", ["nonsense"])).has("error"), "no such boost")
	check((await s.act("homeBoost", ["hearth"])).get("ok") == true and db.hold_stacks(s.uid)[0]["quantity"] == 7.0, "five fish make the stew")
	var fed: Dictionary = Battle.seat_for(db, s.uid)
	check(float(fed["max"]) == float(plain["max"]) + 3.0 and fed["hp"] == fed["max"], "3 more hull (%s, %s)" % [plain["max"], fed["max"]])
	check(fed["dmgMult"] == plain["dmgMult"], "and nothing else")
	check(HomeBoosts.active(db)[0]["left"] == 20.0 * 60000.0, "twenty minutes in the lean-to")

	# ── The time ──
	HomeBoosts.tick(db.save["homestead"])
	for k: int in 60:
		clock[0] += 5000.0
		HomeBoosts.tick(db.save["homestead"])
	check(HomeBoosts.active(db)[0]["left"] == 15.0 * 60000.0, "five minutes played are gone")
	clock[0] += 86400000.0 * 3.0
	HomeBoosts.tick(db.save["homestead"])
	check(HomeBoosts.active(db)[0]["left"] == 15.0 * 60000.0, "three days away take nothing (%s)" % [HomeBoosts.active(db)])
	HomeBoosts.skew = 7000.0
	check(HomeBoosts.active(db)[0]["left"] == 15.0 * 60000.0 + 7000.0, "a clock running ahead is allowed for")
	HomeBoosts.skew = 0.0
	HomeBoosts.aboard(db, s.uid)
	for k: int in 180:
		clock[0] += 5000.0
		HomeBoosts.tick(db.save["homestead"])
	check(HomeBoosts.active(db).is_empty() and Battle.seat_for(db, s.uid)["max"] == plain["max"], "then it is over")
	HomeBoosts.tick(db.save["homestead"])
	clock[0] += 86400000.0
	HomeBoosts.tick(db.save["homestead"])
	check(HomeBoosts.active(db).is_empty(), "and does not come back")

	# ── A better house and better things ──
	# (The first two are raised from goods: tests/home_works_check.gd.)
	var home: Dictionary = Homestead.of(db)
	home["house"] = 2.0
	db.save["homestead"] = home
	for k: int in 2:
		await s.act("homesteadBuild", [])
	check(HomeBoosts.minutes(Homestead.tier(Homestead.of(db))) == 60, "an hour at the Estate")
	for id: String in ["hearth-iron", "mount-oar"]:
		check(not Homestead.furnishing(id).is_empty(), "%s is a furnishing" % id)
	for slot: String in ["mount", "cornerL", "cornerR", "floor", "hearth"]:
		var opts: Array = Homestead.slot_def(slot)["options"]
		var least: Dictionary = {}
		for o: Dictionary in opts:
			for base: float in [35.0, 52.0, 400.0]:
				var got: float = HomeBoosts.amount(slot, HomeBoosts.of_item(o["id"]), base)
				check(got >= float(least.get(base, 0.0)), "each %s is no weaker than the last on %d" % [slot, base])
				least[base] = got
		check((await s.act("homesteadFurnish", [opts[2]["id"]])).has("ok"), "a %s is bought" % opts[2]["name"])
	check(HomeBoosts.strength(db, s.uid, "mount") == 0.03 and HomeBoosts.strength(db, s.uid, "gallery") == 0.0, "the wall gives 3%%, the empty gallery nothing")

	# ── One on each side ──
	fish(s, 500.0)
	await s.act("homeBoost", ["hearth"])
	await s.act("homeBoost", ["floor"])
	await s.act("homeBoost", ["mount"])
	var on: Array = HomeBoosts.active(db).map(func(b: Dictionary) -> String: return b["slot"])
	check(on == ["mount", "floor"], "blades take the stew's place, the rest stays (%s)" % [on])
	var armed: Dictionary = Battle.seat_for(db, s.uid)
	check(armed["dmgMult"] == plain["dmgMult"] and armed["boostDmg"] == 1.0, "one more on every shot, and nothing multiplies it (%s)" % [armed.get("boostDmg")])

	# ── Raids: XP, crew XP and coin, held to the raid's end ──
	var raid: Dictionary = Battle.raid_def("corsairs_reckoning")
	var foe: String = str(raid["sequence"][0])
	s.profile()["run_boost"] = null
	var p0: Dictionary = RaidRun.award_kill(db, s.uid, raid, foe, false)
	await s.act("homeBoost", ["cornerR"])
	check(RaidRun.award_kill(db, s.uid, raid, foe, false)["xp"] == p0["xp"], "a raid already sailing gets nothing new")
	HomeBoosts.aboard(db, s.uid)
	clock[0] += 3600000.0 * 2.0
	check(HomeBoosts.on(db, "cornerR") == 0.0, "its time has run out")
	check(RaidRun.award_kill(db, s.uid, raid, foe, false)["xp"] == float(Js.round(float(p0["xp"]) * 1.10)), "but the raid that took it aboard keeps it")
	HomeBoosts.aboard(db, s.uid)
	check(RaidRun.award_kill(db, s.uid, raid, foe, false)["xp"] == p0["xp"], "the next raid does not")
	s.profile()["ancient_catches"] = [143.0, 144.0]
	check(HomeBoosts.strength(db, s.uid, "trophy") == 0.14, "two giants, 14%%")
	await s.act("homeBoost", ["trophy"])
	HomeBoosts.aboard(db, s.uid)
	check(RaidRun.award_kill(db, s.uid, raid, foe, false)["doubloons"] == p0["doubloons"], "and no more coin")
	var c0: Dictionary = RaidRun.crate_odds(raid, 0.0, {}, [])
	var c1: Dictionary = RaidRun.crate_odds(raid, 0.0, HomeBoosts.lift({}, HomeBoosts.run_mult(db, s.uid, "trophy")), [])
	check(not (c0["items"] as Array).is_empty() and c1["coinMax"] == c0["coinMax"], "the crate's coin is as it was")
	for i: int in (c0["items"] as Array).size():
		check(is_equal_approx(float(c1["items"][i]["chance"]), float(c0["items"][i]["chance"]) * 1.14), "each item 14%% likelier")

	# ── Fishing ──
	check(land(s, 0.0, 1.0)["baitSaved"] == false and land(s, 1.0, 1.0)["baitSaved"] == true, "the tackle box keeps bait")
	var n: int = 0
	for k: int in 2000:
		n += 1 if land(s, 0.10, 1.0)["baitSaved"] else 0
	check(n > 140 and n < 260, "about one time in ten (%d of 2000)" % n)
	s.profile()["unlocked_pets"] = ["a", "b", "c"]
	check(HomeBoosts.strength(db, s.uid, "menagerie") == 0.09, "three pets, 9%%")
	var boat: Boat = Boat.new()
	boat.set_fit(s.profile())
	var sp: float = boat.boat_speed
	boat.fair_wind = 1.09
	boat.set_fit(s.profile())
	check(is_equal_approx(boat.boat_speed, sp * 1.09), "the wind is in her sails")
	boat.free()
	s.persist()
	var back: Dictionary = Captains.open(Captains.list()[0])
	check(Js.obj(back["save"]["homestead"]).has("boosts"), "the save keeps them")

	# ── The page and the row ──
	await s.act("homeBoost", ["cornerL"])
	for t: float in [0.0, 1.0, 4.0]:
		db.save["homestead"]["house"] = t
		var m: HomesteadRoom = HomesteadRoom.new()
		m.session = s
		root.add_child(m)
		await process_frame
		for slot: String in HomeBoosts.kinds():
			m._tab = "boosts"
			m._picks["boosts"] = slot
			m._paint()
			await process_frame
		for tab: String in ["main", "gallery", "menagerie", "trophy", "build"]:
			m._tab = tab
			m._paint()
			await process_frame
		if t == 4.0:
			await m._boosts._light("hearth")
			check(HomeBoosts.on(db, "hearth") > 0.0, "the page's button sets it going")
		m.queue_free()
		await process_frame
	var row: BoostRow = BoostRow.new(s)
	var gone: Array = []
	row.ended.connect(func(x: String) -> void: gone.append(x))
	root.add_child(row)
	await process_frame
	check(row.visible and row._cells.size() == 2, "the row shows both")
	check((row._cells["hearth"].get_meta("time") as Label).text == "60:00", "with the time left (%s)" % (row._cells["hearth"].get_meta("time") as Label).text)
	clock[0] += 61.0 * 60000.0
	await process_frame
	await process_frame
	check(not row.visible and gone.has("hearth") and gone.has("cornerL"), "and says when they end")
	row.queue_free()

	# ── A crew: one captain sets it going for all ──
	var c: Charter = Charter.found("The Boost Test", false, "a", "Anna")
	var a: Session = c.session_for("a")
	var b2: Session = c.add_member("b", "Ben")
	c.set_sail()
	fish(a, 9.0)
	check((await c.run(a, "homeBoost", ["hearth"])).has("ok"), "Anna makes a stew")
	check(HomeBoosts.on(b2.store, "hearth") == 3.0 and Battle.seat_for(b2.store, b2.uid).has("boost"), "Ben has it too")
	check((await c.run(b2, "homeBoost", ["hearth"])).has("error"), "Ben has no fish for another")
	c.close()
	Clock.install(Callable())
	print("home_boosts_check: %s" % ("ok" if bad == 0 else "%d wrong FAILED" % bad))
	quit(1 if bad > 0 else 0)
