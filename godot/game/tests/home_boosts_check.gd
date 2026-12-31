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
	# (Raised from goods: tests/home_works_check.gd.)
	var home: Dictionary = Homestead.of(db)
	home["house"] = 4.0
	db.save["homestead"] = home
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
	var seat0: Dictionary = { "mega": { "id": "x" }, "repairKit": "" }
	var why: Callable = func(id: String, at: Dictionary) -> String: return HomeBoosts.idle(id, at.merged({ "seat": seat0 }))
	check(why.call("bell", {}) != "" and why.call("bell", { "dive": true }) == "", "the deep lungs count in a dive only")
	check(why.call("flags", {}) != "" and why.call("mixed", { "friends": true }) == "", "the crew's two want a friend")
	check(why.call("trophy", { "practice": true }) != "" and why.call("trophy", {}) == "", "practice pays nothing to better")
	check(why.call("powder", {}) == "" and why.call("tar", {}) != "" and why.call("hearth", {}) == "", "powder has its ultimate, tar no kit")
	var home0: Variant = db.save["homestead"].get("boosts")
	var each_: Dictionary = {}
	for id: String in ["bell", "hearth", "harpoon"]:
		each_[id] = { "slot": id, "n": 0.1, "until": clock[0] + 600000.0, "total": 600000.0 }
	db.save["homestead"]["boosts"] = each_
	var fr: BoostRow = BoostRow.new(s, "raid")
	fr.in_fight = true
	fr.held = [{ "slot": "bell", "n": 0.1 }, { "slot": "hearth", "n": 0.1 }, { "slot": "harpoon", "n": 0.1 }]
	fr.at = { "seat": seat0, "boss": false }
	root.add_child(fr)
	await process_frame
	check(fr._cells["bell"].get_meta("pic").modulate.a < 0.5 and fr._cells["harpoon"].get_meta("pic").modulate.a < 0.5 and fr._cells["hearth"].get_meta("pic").modulate.a == 1.0, "what does nothing here is dimmed")
	check((fr._cells["bell"] as Control).tooltip_text.contains("Only in dives"), "and the hover says why")
	check(fr._cells.values().filter(func(c: Control) -> bool: return (c.get_meta("time") as Label).visible).size() == 1, "one time for a set")
	fr.at["boss"] = true
	await process_frame
	check(fr._cells["harpoon"].get_meta("pic").modulate.a == 1.0, "the boss hunter lights up for the boss")
	fr.queue_free()
	db.save["homestead"]["boosts"] = home0

	# ── Won out there: counted off the captain's own record ──
	fish(s, 500.0)
	for id: String in ["powder", "harpoon", "match", "tar", "bell", "flags", "mixed"]:
		check(HomeBoosts.strength(db, s.uid, id) == 0.0 and (await s.act("homeBoost", [id])).has("error"), "%s is not won yet" % id)
	RaidRun.record_tier_clear(db, s.uid, "corsairs_reckoning", "normal", {})
	var got: Array = HomeBoosts.boss_spoils(db, s.uid, "corsairs_reckoning", "normal")
	check(got.size() == 2 and got[0]["id"] == "boss_flags" and got[1]["id"] == "boost:match" and Js.num(s.profile()["boss_flags"]) == 1.0, "the first boss leaves a flag and the slow match (%s)" % [got])
	RaidRun.record_tier_clear(db, s.uid, "corsairs_reckoning", "normal", {})
	check(HomeBoosts.boss_spoils(db, s.uid, "corsairs_reckoning", "normal").size() == 1, "the second only a flag")
	RaidRun.record_tier_clear(db, s.uid, "corsairs_reckoning_challenge", "normal", {})
	got = HomeBoosts.boss_spoils(db, s.uid, "corsairs_reckoning_challenge", "normal")
	check(got.size() == 2 and got[0]["id"] == "black_flags" and got[1]["id"] == "boost:harpoon", "a Challenge: a black flag and the boss hunter (%s)" % [got])
	RaidRun.record_tier_clear(db, s.uid, "captain_krust", "coop", { "coin": 1.0 })
	got = HomeBoosts.boss_spoils(db, s.uid, "captain_krust", "coop").map(func(x: Dictionary) -> String: return str(x["id"]))
	check(got == ["boss_flags", "boost:tar", "boost:flags"], "Krust with a friend gives two (%s)" % [got])
	RaidRun.record_tier_clear(db, s.uid, "captain_krust", "coopc", { "coin": 1.0 })
	got = HomeBoosts.boss_spoils(db, s.uid, "captain_krust", "coopc").map(func(x: Dictionary) -> String: return str(x["id"]))
	check(got == ["black_flags", "boost:mixed"], "and in Co-op Challenge the mixed powder (%s)" % [got])
	for k: int in 2:
		RaidRun.record_tier_clear(db, s.uid, "captain_krust", "normal", {})
	check(HomeBoosts.strength(db, s.uid, "tar") == 0.4 and HomeBoosts.boss_spoils(db, s.uid, "captain_krust", "normal").size() == 2, "Krust's fourth makes the tar stronger")
	s.profile()["gauntlet_deepest"] = 16.0
	got = HomeBoosts.dive_spoils(db, s.uid, 9, 23)
	check(got.size() == 2 and Js.num(s.profile()["dive_idols"]) == 2.0 and got[1]["id"] == "boost:bell", "a dive: two idols and the deep lungs (%s)" % [got])
	check(HomeBoosts.boss_spoils(db, s.uid, "reef_skirmish", "normal").is_empty(), "the practice reef leaves nothing")

	# ── Room for more ──
	db.save["homestead"]["house"] = 2.0
	db.save["homestead"]["boosts"] = {}
	s.profile()["boss_flags"] = 3.0
	check((await s.act("homeBoostSlot", ["raid"])).has("error"), "no room before the great hall")
	db.save["homestead"]["house"] = 4.0
	check((await s.act("homeBoostSlot", ["raid"]))["opened"] == false and Js.num(s.profile()["boss_flags"]) == 0.0 and Js.num(s.profile()["dive_idols"]) == 0.0, "what there is goes in")
	check((await s.act("homeBoostSlot", ["raid"])).has("error") and HomeBoosts.slots(db, "raid") == 1, "nothing more to bring")
	s.profile()["boss_flags"] = 9.0
	check((await s.act("homeBoostSlot", ["raid"]))["opened"] == true and Js.num(s.profile()["boss_flags"]) == 7.0 and HomeBoosts.slots(db, "raid") == 2, "the last two flags open it, the rest stay")
	s.profile()["black_flags"] = 9.0
	check((await s.act("homeBoostSlot", ["raid"])).has("error"), "the third waits for the Castle")

	# ── A set: one of each kind, no more than there is room for ──
	await s.act("homeBoostPack", ["raid", ["hearth", "tar", "harpoon", "match"]])
	check(HomeBoosts.packed(db, s.uid, "raid") == ["tar", "match"], "one of a kind, the last asked for (%s)" % [HomeBoosts.packed(db, s.uid, "raid")])
	await s.act("homeBoostPack", ["raid", ["hearth", "harpoon", "trophy"]])
	check(HomeBoosts.packed(db, s.uid, "raid") == ["harpoon", "trophy"], "and no more than two")
	await s.act("homeBoostPack", ["raid", ["tar", "harpoon"]])
	# (The great hall's larder: three fish a boost.)
	fish(s, 8.0)
	await s.act("homeBoost", ["floor"])
	check((await s.act("homeBoostSet", ["raid"])).has("error"), "two boosts want six fish")
	var bare: float = Battle.seat_for(db, s.uid)["max"]
	fish(s, 30.0)
	var set_: Dictionary = await s.act("homeBoostSet", ["raid"])
	check(set_.get("ok") == true and db.hold_stacks(s.uid)[0]["quantity"] == 24.0, "six fish for both")
	check(HomeBoosts.active(db, "raid").size() == 2 and HomeBoosts.active(db, "fishing").size() == 1, "both run, and the fishing one beside them")
	var two: Dictionary = Battle.seat_for(db, s.uid)
	check(is_equal_approx(two["repairMult"], 1.32) and is_equal_approx(two["boostBoss"], 0.08) and two["max"] == bare and (two["boosts"] as Array).size() == 2, "the seat has both and nothing else")
	HomeBoosts.aboard(db, s.uid)
	check(is_equal_approx(HomeBoosts.run_mult(db, s.uid, "tar"), 1.32) and HomeBoosts.run_mult(db, s.uid, "bell") == 1.0, "the raid takes both aboard")
	await s.act("homeBoost", ["match"])
	check(HomeBoosts.active(db, "raid").map(func(b: Dictionary) -> String: return b["slot"]) == ["tar", "match"], "one by itself takes the place of its own kind")
	check(Battle.begin("corsairs_reckoning", [Battle.seat_for(db, s.uid)])["seats"][0]["charges"] >= 1.0, "and the first shot is loaded")
	check((await s.act("keepBoostSet", [])).has("ok") and (await s.act("keepBoostSet", [])).has("error"), "a set is saved once")
	clock[0] += 3.0 * 3600000.0
	HomeBoosts.skew = 0.0
	check(HomeBoosts.active(db, "raid").is_empty() and Rounds._boosts(db, s.uid) == ["raid", "fishing"], "run out, the rounds would set them going again (%s)" % [Rounds._boosts(db, s.uid)])
	# (An older save has one a side, under the side's name.)
	db.save["homestead"]["boosts"] = { "raid": { "slot": "hearth", "n": 0.08, "until": clock[0] + 60000.0, "total": 60000.0 } }
	check(HomeBoosts.active(db)[0]["slot"] == "hearth", "an older save's boost still runs")
	s.profile()["run_boost"] = { "slot": "gallery", "n": 0.2 }
	check(HomeBoosts.run_mult(db, s.uid, "gallery") == 1.2, "and one aboard still counts")
	for pk: String in ["powder", "tar", "slot:raid", "set:0", "flags"]:
		var m2: HomesteadRoom = HomesteadRoom.new()
		m2.session = s
		root.add_child(m2)
		await process_frame
		m2._tab = "boosts"
		m2._picks["boosts"] = pk
		m2._paint()
		await process_frame
		if pk == "tar":
			await m2._boosts._light_set("raid")
			check(HomeBoosts.active(db, "raid").size() == 2, "the page's one button sets both going")
		m2.queue_free()
		await process_frame

	# ── Alone the crew's do nothing; together a plain hit joins the crossfire ──
	var hits: Dictionary = {}
	for with: float in [0.0, 0.1]:
		Dice.install(Dice.Mulberry32.new(5))
		var ss: Array = [Battle.seat_for(db, s.uid, "One"), Battle.seat_for(db, s.uid, "Two")]
		for x: Dictionary in ss:
			x["boostXfire"] = with
		var bt: Dictionary = Battle.begin("corsairs_reckoning", ss, "coop")
		for x: Dictionary in bt["seats"]:
			x["charges"] = 1.0
		hits[with] = Battle.resolve(bt, [{ "action": "fire", "aim": "critical", "target": 0 }, { "action": "fire", "aim": "hit", "target": 0 }]).filter(func(x: Dictionary) -> bool: return x["t"] == "crossfire").size()
	check(hits[0.0] == 0 and hits[0.1] == 1, "the flags bring a hit into the crossfire (%s)" % [hits])

	# ── Fishing's own ──
	var fdb: CaptainStore = db
	fdb.save["homestead"]["boosts"] = {}
	fdb.save["lifetime"] = {}
	fdb.save["discoveries"] = []
	check(HomeBoosts.strength(fdb, s.uid, "lantern") == 0.0 and HomeBoosts.strength(fdb, s.uid, "woodmap") == 0.0, "neither is won yet")
	var eel: Dictionary = fdb.species(88.0)
	var spoil: Callable = func(rows: Array) -> Array: return rows.map(func(x: Dictionary) -> String: return str(x["id"]))
	fdb.bump_lifetime(s.uid, 88.0, "")
	got = spoil.call(HomeBoosts.fish_spoils(fdb, s.uid, eel))
	check(got == ["boost:lantern"] and HomeBoosts.strength(fdb, s.uid, "lantern") == 0.2, "a rare night fish wins the lantern (%s)" % [got])
	fdb.bump_lifetime(s.uid, 88.0, "")
	check(HomeBoosts.fish_spoils(fdb, s.uid, eel).is_empty(), "the second is not news")
	fdb.save["lifetime"]["40"] = { "n": 8.0 }
	got = spoil.call(HomeBoosts.fish_spoils(fdb, s.uid, fdb.species(40.0)))
	check(got == ["pearls", "boost:lantern"] and HomeBoosts.strength(fdb, s.uid, "lantern") == 0.28, "the tenth, an Epic: a pearl and a stronger lantern (%s)" % [got])
	fdb.save["discoveries"] = ["a", "b", "c", "d", "e"]
	check(spoil.call(HomeBoosts.isle_spoils(fdb, s.uid)) == ["boost:woodmap"], "the fifth island wins the map")
	s.profile()["pearls"] = 10.0
	s.profile()["casket_keys"] = 2.0
	check(spoil.call(HomeBoosts.hunt_spoils(fdb, s.uid)) == ["casket_keys"] and HomeBoosts.hunt_spoils(fdb, s.uid).is_empty() and not HomeBoosts.wanted(fdb, s.uid, "pearls"), "three keys, ten pearls and no more")
	fdb.save["homestead"]["house"] = 3.0
	check((await s.act("homeBoostSlot", ["fishing"])).has("error"), "the second room waits for the Estate")
	fdb.save["homestead"]["house"] = 4.0
	check((await s.act("homeBoostSlot", ["fishing"]))["opened"] == true and HomeBoosts.slots(fdb, "fishing") == 2 and HomeBoosts.next_slot(fdb, "fishing").is_empty(), "then it opens")
	await s.act("homeBoostPack", ["fishing", ["floor", "lantern", "woodmap"]])
	check(HomeBoosts.packed(fdb, s.uid, "fishing") == ["lantern", "woodmap"], "one for fishing, one for sailing")
	fish(s, 30.0)
	check((await s.act("homeBoostSet", ["fishing"])).has("ok"), "both are set going")
	var was_t: float = clock[0]
	clock[0] = floor(clock[0] / SeaClock.CYCLE_MS) * SeaClock.CYCLE_MS + SeaClock.CYCLE_MS * 0.5
	fdb.save["homestead"]["boosts"].values().map(func(x: Dictionary) -> void: x["until"] = clock[0] + SeaClock.CYCLE_MS)
	check(HomeBoosts.idle("lantern", {}) == "" and is_equal_approx(HomeBoosts.catch_mult(fdb), 1.28), "it burns at night")
	s.profile()["isle_timber"] = {}
	s.profile()["timber"] = 0.0
	var plain_t: float = HomeWorks.timber_isle({ "id": "zz", "band": "abyss" })
	var cut_t: float = HomeWorks.take_isle(fdb, s.uid, { "id": "zz", "band": "abyss" }, 99.0)
	check(cut_t >= plain_t * 1.5 and Js.num(s.profile()["timber"]) == cut_t, "half as much timber again (%s of %s)" % [cut_t, plain_t])
	clock[0] += SeaClock.CYCLE_MS * 0.45
	check(HomeBoosts.idle("lantern", {}) == "Only at night" and HomeBoosts.catch_mult(fdb) == 1.0, "and does nothing by day")
	clock[0] = was_t
	for pk: String in ["lantern", "woodmap"]:
		var m3: HomesteadRoom = HomesteadRoom.new()
		m3.session = s
		root.add_child(m3)
		m3._tab = "boosts"
		m3._picks["boosts"] = pk
		m3._paint()
		await process_frame
		m3.queue_free()
		await process_frame

	# ── A crew: one captain sets it going for all ──
	var c: Charter = Charter.found("The Boost Test", false, "a", "Anna")
	var a: Session = c.session_for("a")
	var b2: Session = c.add_member("b", "Ben")
	c.set_sail()
	fish(a, 9.0)
	check((await c.run(a, "homeBoost", ["hearth"])).has("ok"), "Anna makes a stew")
	check(HomeBoosts.on(b2.store, "hearth") == 0.0 and HomeBoosts.on(a.store, "hearth") == 3.0, "it is hers alone")
	check((await c.run(b2, "homeBoost", ["hearth"])).has("error"), "Ben has no fish for his own")
	var sh: CaptainStore = a.store
	sh.save["homestead"]["house"] = 5.0
	sh.save["homestead"]["boostSlots"] = { "raid": { "n": 2.0 } }
	sh.save["homestead"]["boosts"] = {}
	for x: Session in [a, b2]:
		for id: String in ["captain_krust", "captain_krust_challenge", "captain_krust@coop", "captain_krust@coopc"]:
			x.store.add_clear(x.uid, id, 400000.0)
		fish(x, 90.0)
	c._spread("")
	var ran: Callable = func(x: Session) -> Array:
		var l: Array = HomeBoosts.active(x.store, "raid").map(func(o: Dictionary) -> String: return o["slot"])
		l.sort()
		return l
	await c.run(a, "homeBoostPack", ["raid", ["tar", "harpoon", "flags"]])
	await c.run(a, "homeBoostSet", ["raid"])
	check(ran.call(a) == ["flags", "harpoon", "tar"] and ran.call(b2) == ["flags"], "Anna's own are hers, the crew's one is Ben's too (%s, %s)" % [ran.call(a), ran.call(b2)])
	await c.run(b2, "homeBoostPack", ["raid", ["tar", "harpoon"]])
	await c.run(b2, "homeBoostSet", ["raid"])
	check(ran.call(a) == ["flags", "harpoon", "tar"] and ran.call(b2) == ["flags", "harpoon", "tar"], "both can have the same of their own (%s, %s)" % [ran.call(a), ran.call(b2)])
	check(HomeBoosts.crewmates(b2.store).get("slot") == "flags" and HomeBoosts.crewmates(a.store).is_empty(), "the flags are Anna's")
	var pair: Dictionary = Battle.seat_for(b2.store, b2.uid, "Ben", { "friends": true })
	check(is_equal_approx(pair["boostBoss"], 0.06) and is_equal_approx(pair["repairMult"], 1.18) and is_equal_approx(pair["boostXfire"], 0.03), "all three at 60%% (%s)" % [pair["boosts"]])
	check(is_equal_approx(Battle.seat_for(b2.store, b2.uid)["boostBoss"], 0.08), "alone the flags don't count, so 80%%")
	b2.store.save["homestead"] = a.store.save["homestead"].duplicate(true)
	HomeBoosts.pack(b2.store, b2.uid, "raid", ["tar", "mixed"])
	var ch: Dictionary = HomeBoosts.light_set(b2.store, b2.uid, "raid", true)
	check(ch.get("slots") == ["tar"] and HomeBoosts.on(b2.store, "flags") > 0.0, "the rounds leave a friend's crew boost be (%s)" % [ch])
	c._spread("")
	await c.run(b2, "homeBoost", ["mixed"])
	check(ran.call(a) == ["harpoon", "mixed", "tar"] and ran.call(b2).has("mixed") and not ran.call(b2).has("flags"), "a crew has one of its boosts at a time (%s, %s)" % [ran.call(a), ran.call(b2)])
	await c.run(b2, "homeBoost", ["hearth"])
	check(ran.call(a).has("harpoon") and not ran.call(a).has("hearth"), "nothing Ben does touches Anna's own")
	c.close()
	Clock.install(Callable())
	print("home_boosts_check: %s" % ("ok" if bad == 0 else "%d wrong FAILED" % bad))
	quit(1 if bad > 0 else 0)
