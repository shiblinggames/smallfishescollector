extends SceneTree
## DO THE ROUNDS and the steward (core/rounds.gd), and THE OUTFITTING ROOM
## (core/outfits.gd): what one press does, what it leaves alone, and that nothing
## goes on that is not owned.

var bad: int = 0
var _now: float = 1.8e12


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://rounds_check_captains"
	await process_frame
	Clock.install(func() -> float: return _now)
	HomeBoosts.skew = 0.0
	var made: Dictionary = Captains.create(Captains.new_id())
	var s: Session = Session.new(made["save"], made["carried"])
	var db: CaptainStore = s.store
	var uid: String = s.uid
	var p: Dictionary = s.profile()
	p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[59])
	p["expedition_xp"] = 1.0e9
	p["ship_tier"] = 4.0
	p["doubloons"] = 500000.0
	p["crew_hall_tier"] = 3.0
	p["crew_stores_level"] = 1.0
	p["finn_quests_done"] = Finn.chapter_quests(str(Finn.chapters()[0]["id"])).map(func(q: Dictionary) -> Variant: return q["id"])
	db.save["crew"] = []
	for k: int in 4:
		db.save["crew"].append({ "id": 900.0 + k, "card_id": Crew.cards()[k * 7]["id"], "rarity": 2.0, "power": 60.0, "dodge": 40.0, "fortune": 60.0, "effects": [], "voyage_slot": null, "raid_slot": null, "xp": 0.0, "nickname": "Hand %d" % k, "recruited_at": Js.iso(_now), "died_at": null })
	db.save["homestead"] = { "house": 3.0, "yards": { "boathouse": { "level": 1.0 }, "bunkhouse": { "level": 1.0 } }, "gardenAt": HomeWorks._day() }
	check((await s.act("doRounds", [])).has("error"), "not before the Estate")
	db.save["homestead"]["house"] = 4.0
	check(Rounds.on(db) and not HomeWorks.has(db, "steward"), "the Estate has the rounds and no steward")
	await s.act("doRounds", [])
	check((await s.act("doRounds", [])).has("error"), "nothing twice")

	# ── A day away: everything comes due ──
	check(not Trawls.deploy(db, uid, "shallows", 900.0).has("error"), "a trawl out")
	check(not Bunks.bunk(db, uid, 901.0, 0.0, null).has("error"), "one in a bunk")
	check((await s.act("savingsIn", [100000.0, 1.0])).has("ok"), "savings in")
	for k: int in 2:
		Crew.assign(db, uid, 902.0 + k, "voyage", float(k))
	check(Voyages.send(db, uid, "coastal").has("ok"), "a voyage out")
	_now += 48.0 * 3600000.0
	var w: Dictionary = Rounds.waiting(db, uid)
	check(w["haul"] == 1 and w["send"] == 1 and w["garden"] > 0 and w["bunks"] == 1 and w["savings"] == 1, "all of it waits (%s)" % w)
	check(Rounds.due(db, uid), "and is due")
	# One left out stays as it was.
	check((await s.act("skipRound", ["savings"])).has("ok") and (await s.act("skipRound", ["nonsense"])).has("error"), "one left out")
	var coin: float = p["doubloons"]
	var worms: float = Js.num(db.bait_count(uid, "worm"))
	var r: Dictionary = await s.act("doRounds", [])
	check(r.get("ok") == true and r["hauls"] == 1.0 and r["sent"] == 1.0 and r["trained"].size() == 1 and r["interest"] == 0.0, "the rounds (%s)" % r)
	check(p["doubloons"] == coin + r["coin"] and r["coin"] < 100000.0, "paid once, and no savings in it")
	check(Js.num(db.bait_count(uid, "worm")) == worms + r["worms"] and r["worms"] > 0.0, "the bait is in the box")
	check(not Trawls.row_of(db, "shallows").is_empty() and not Trawls.due_of(db, Trawls.row_of(db, "shallows"))["home"], "the trawl is out again")
	check(not Voyages.out(db).is_empty(), "the voyage waits for its tale")
	check(Savings.done(db), "the savings were left")
	check((await s.act("doRounds", [])).has("error"), "all done")
	await s.act("skipRound", ["savings"])
	coin = p["doubloons"]
	r = await s.act("doRounds", [])
	check(r.get("coin") == 107000.0 and r["interest"] == 7000.0 and p["doubloons"] == coin + 107000.0, "savings in with interest (%s)" % r)
	check(Savings.of(db).is_empty(), "and never put back by themselves")
	check(HomeRounds.told(r).size() == 1, "and said in one line")

	# ── The Castle's steward ──
	check(not Rounds.steward_due(db, uid) and (await s.act("stewardRounds", [])).has("error"), "no steward at the Estate")
	db.save["homestead"]["house"] = 5.0
	await s.act("savingsIn", [50000.0, 0.0])
	_now += 48.0 * 3600000.0
	check(Rounds.steward_due(db, uid), "a morning for the steward")
	r = await s.act("stewardRounds", [])
	check(r.get("ok") == true and r["hauls"] == 1.0 and r["sent"] == 1.0 and r["worms"] > 0.0 and r["interest"] == 0.0, "the steward's (%s)" % r)
	check(Savings.done(db), "not the savings")
	check(not Rounds.steward_due(db, uid) and (await s.act("stewardRounds", [])).has("error"), "once a morning")
	_now += SeaClock.CYCLE_MS
	check(Rounds.steward_due(db, uid), "and again the next")

	# ── Outfits ──
	db.save["homestead"]["house"] = 1.0
	check((await s.act("keepOutfit", [-1.0, "One"])).has("error"), "no outfitting room in the cottage")
	db.save["homestead"]["house"] = 2.0
	p["owned_boats"] = []
	var rod: float = Js.num(p.get("rod_tier"))
	check((await s.act("keepOutfit", [-1.0, "  Shallow and very long name "])).get("at") == 0.0, "one kept")
	check(Outfits.list(p)[0]["name"].length() <= Outfits.LONG, "its name fits")
	check(Outfits.same(Outfits.list(p)[0], Outfits.current(p)), "and is what is on")
	(db.save["homestead"] as Dictionary)["house"] = 2.0
	p["equipped_hat"] = "not_a_hat_i_own"
	p["last_used_bait"] = "worm"
	p["outfits"].append({ "name": "Stolen", "rod": 9.0, "special": "auto_caster", "eye": "anglers_patience", "bait": "golden_nothing", "boat": "ghost_ship", "hat": "santa_gold", "pet": "kraken", "bow": "kraken" })
	var was: Dictionary = p.duplicate(true)
	r = await s.act("useOutfit", [1.0])
	check(r.get("ok") == true and not Js.list(r["left"]).is_empty(), "what is not owned is said (%s)" % r)
	for k: String in ["rod_tier", "equipped_special", "equipped_boat", "equipped_pet", "last_used_bait"]:
		check(str(p.get(k)) == str(was.get(k)), "and does not go on: %s (%s)" % [k, p.get(k)])
	check((await s.act("useOutfit", [0.0])).get("ok") == true and p["equipped_hat"] == Outfits.list(p)[0]["hat"] and Js.num(p.get("rod_tier")) == rod, "the first goes back on")
	check((await s.act("nameOutfit", [0.0, "Deep"])).has("ok") and Outfits.list(p)[0]["name"] == "Deep", "renamed")
	for k: int in 3:
		await s.act("keepOutfit", [-1.0, ""])
	check((await s.act("keepOutfit", [-1.0, ""])).has("error") and Outfits.list(p).size() == Outfits.MOST, "five and no more")
	for bad_i: float in [-1.0, 5.0, 99.0]:
		check((await s.act("useOutfit", [bad_i])).has("error") and (await s.act("dropOutfit", [bad_i])).has("error"), "no outfit %d" % int(bad_i))
	check((await s.act("dropOutfit", [0.0])).has("ok") and Outfits.list(p).size() == 4, "one out")
	check((await s.act("pickBait", ["nonsense"])).has("error"), "no such bait")
	print("rounds check: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	Clock.install(Callable())
	quit(1 if bad > 0 else 0)
