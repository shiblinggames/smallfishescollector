extends SceneTree
## THE CREW'S TRIPS (core/trips.gd): home from the cottage on, again with the
## Boathouse, from anywhere, and by themselves, never more than three waiting.

var bad: int = 0
var clock: Array = [1.8e12]


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://trips_check_captains"
	await process_frame
	Clock.install(func() -> float: return clock[0])
	var made: Dictionary = Captains.create(Captains.new_id())
	var s: Session = Session.new(made["save"], made["carried"])
	var db: CaptainStore = s.store
	var p: Dictionary = s.profile()
	p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[59])
	p["expedition_xp"] = 1.0e9
	p["ship_tier"] = 4.0
	p["doubloons"] = 0.0
	p["finn_quests_done"] = Finn.chapter_quests(str(Finn.chapters()[0]["id"])).map(func(q: Dictionary) -> Variant: return q["id"])
	var cards: Array = Crew.cards()
	var ids: Array = []
	for k: int in 4:
		ids.append(db.next_id())
		(db.save["crew"] as Array).append({ "id": ids[k], "card_id": cards[k * 7]["id"], "rarity": 2.0, "power": 60.0, "dodge": 40.0, "fortune": 60.0, "effects": [], "pending_trait": null, "voyage_slot": null, "raid_slot": null, "xp": 90000.0, "nickname": null, "recruited_at": "2026-10-01T00:00:00.000Z", "died_at": null })
	var home: Callable = func(house: float, boat: float) -> void:
		db.save["homestead"] = { "house": house, "yards": { "boathouse": { "level": boat } } }
	var run: float = Trawls.run_ms("shallows")

	home.call(0.0, 0.0)
	check(not Trips.from_home(db) and Trips.repeat(db, s.uid, "all").has("error"), "no house, no trips from home")
	home.call(1.0, 0.0)
	check(Trips.from_home(db) and not Trips.again(db), "the cottage sends them from home")
	check(not Trawls.deploy(db, s.uid, "shallows", ids[0]).has("error"), "a hand goes out")
	check(Trawls.row_of(db, "shallows").get("again") == null, "and comes home to stay")
	clock[0] += run * 9.0
	var r: Dictionary = Trawls.collect(db, s.uid, "shallows")
	check(r.get("ok") != false and not r.has("hauls") and Trawls.row_of(db, "shallows").is_empty(), "one haul, however long they sat")
	check(Trips.repeat(db, s.uid, "trawl", "shallows").has("error"), "no Boathouse, no again")

	home.call(1.0, 1.0)
	check(Trips.repeat(db, s.uid, "trawl", "shallows").get("sent") == 1.0 and Js.num(Trawls.row_of(db, "shallows")["crew_id"]) == ids[0], "again: the same hand, the same water")
	check(Trips.repeat(db, s.uid, "trawl", "shallows").has("error"), "not twice")
	check(Trips.repeat(db, s.uid, "trawl", "deep").has("error"), "nobody has fished there")
	check(not Trips.anywhere(db), "not from anywhere yet")
	for k: int in 2:
		Crew.assign(db, s.uid, ids[k + 1], "voyage", float(k))
	check(Voyages.send(db, s.uid, "coastal").has("ok"), "a voyage goes")
	check(Voyages.out(db).get("again") == null, "once")
	clock[0] += maxf(run, float(Voyages.out(db)["duration_ms"])) + 1.0
	Trawls.collect(db, s.uid, "shallows")
	r = Voyages.reveal(db, s.uid, float(Voyages.out(db)["id"]))
	check(r.get("ok") == true and Voyages.out(db).is_empty(), "and is told")
	r = Trips.repeat(db, s.uid, "all")
	check(r.get("sent") == 2.0 and not Voyages.out(db).is_empty(), "everyone again in one press (%s)" % r)
	home.call(2.0, 2.0)
	check(Trips.anywhere(db), "the second level: anywhere")
	clock[0] += 1.0e9
	Trawls.collect(db, s.uid, "shallows")
	Voyages.reveal(db, s.uid, float(Voyages.out(db)["id"]))

	# ── By themselves ──
	home.call(3.0, 3.0)
	Trawls.deploy(db, s.uid, "shallows", ids[0])
	var t0: float = clock[0]
	clock[0] = t0 + run * 1.5
	var row: Dictionary = Trawls.row_of(db, "shallows")
	var d: Dictionary = Trawls.due_of(db, row)
	check(d["n"] == 1 and not d["home"] and d["ends"] == t0 + run * 2.0, "one home, and back out (%s)" % d)
	r = Trawls.collect(db, s.uid, "shallows")
	check(r.get("outAgain") == true and not r.has("hauls") and Trawls.row_of(db, "shallows")["ends_ms"] == t0 + run * 2.0, "brought in, and the one they are on goes on")
	check(Trawls.collect(db, s.uid, "shallows").has("error"), "not twice")
	clock[0] = t0 + run * 60.0
	d = Trawls.due_of(db, Trawls.row_of(db, "shallows"))
	check(d["n"] == 3 and d["home"], "never more than three (%s)" % d)
	var xp0: float = Js.num(p["fishing_xp"])
	var got0: float = Js.num(p.get("trawls_collected"))
	r = Trawls.collect(db, s.uid, "shallows")
	check(r["hauls"] == 3 and Js.num(p["fishing_xp"]) == xp0 + r["xpGained"] and Js.num(p.get("trawls_collected")) == got0 + 3.0, "three hauls paid and counted")
	check(Trawls.row_of(db, "shallows")["ends_ms"] == clock[0] + run, "and out again from now")
	# Stopped in the middle: what is home is kept, and this is the last.
	clock[0] += run * 1.25
	check(Trips.keep(db, s.uid, "trawl", "shallows", false).get("ok") == true, "stop after this one")
	d = Trawls.due_of(db, Trawls.row_of(db, "shallows"))
	check(d["n"] == 1 and not d["home"], "one waits, one is out (%s)" % d)
	clock[0] += run * 40.0
	r = Trawls.collect(db, s.uid, "shallows")
	check(r["hauls"] == 2 and Trawls.row_of(db, "shallows").is_empty(), "two in all, and home for good (%s)" % r.get("hauls"))

	# ── Voyages ──
	check(Voyages.risk(db, p, "coastal") == 0.0, "nobody is lost along the coast")
	Voyages.send(db, s.uid, "coastal")
	var v: Dictionary = Voyages.out(db)
	check(v.get("again") == true, "so it goes by itself")
	clock[0] += float(v["duration_ms"]) * 30.0
	check(Voyages.due_of(v)["n"] == 3, "three tales wait")
	for k: int in 3:
		check(Voyages.state(db, s.uid)["home"] == true and Voyages.due_of(Voyages.out(db))["n"] == 3 - k, "%d left (%s)" % [3 - k, Voyages.due_of(Voyages.out(db))])
		r = Voyages.reveal(db, s.uid, float(Voyages.out(db)["id"]))
		check(r.get("ok") == true and Js.num(r["earnedDoubloons"]) >= 0.0, "told")
	check(Voyages.state(db, s.uid)["home"] == false and Voyages.due_of(Voyages.out(db))["ends"] > clock[0], "then out again from now")
	clock[0] += float(Voyages.out(db)["duration_ms"]) * 2.5
	r = Voyages.reveal(db, s.uid, float(Voyages.out(db)["id"]))
	check(r.get("waiting") == 1 and Voyages.due_of(Voyages.out(db))["n"] == 1 and not Voyages.due_of(Voyages.out(db))["home"], "one told, one waits, one is out")
	Trips.keep(db, s.uid, "voyage", "", false)
	clock[0] += 1.0e10
	for k: int in 2:
		r = Voyages.reveal(db, s.uid, float(Voyages.out(db)["id"]))
	check(Voyages.out(db).is_empty(), "stopped: the last two told, and home for good (%s)" % Voyages.out(db))
	# A route that could cost a hand is never sailed alone.
	for c: Dictionary in db.save["crew"]:
		c["fortune"] = 0.0
	var far: String = ""
	for key: String in Voyages.ROUTES:
		if Voyages.risk(db, p, key) > 0.0:
			far = key
	check(far != "" and Voyages.send(db, s.uid, far).has("ok") and Voyages.out(db).get("again") == null, "never by itself where a hand could be lost (%s)" % far)
	check(Trips.keep(db, s.uid, "voyage", "", true).has("error"), "nor told to")

	# ── The portal, by the house ──
	db.save["discoveries"] = ["shallows-0", "open_waters-0", "deep-0"]
	for h: int in 3:
		home.call(float(h), 0.0)
		check(Portal.furthest(db, s.uid) == mini(h, 1) + 1, "house %d reaches %d (%s)" % [h, Portal.furthest(db, s.uid), Portal.wants(db, s.uid, 3)])
	p["waters_kept"] = null
	p["finn_quests_done"] = Finn.chapter_quests(str(Finn.chapters()[0]["id"])).map(func(q: Dictionary) -> Variant: return q["id"]) + Finn.chapter_quests(str(Finn.chapters()[1]["id"])).map(func(q: Dictionary) -> Variant: return q["id"])
	check(Portal.furthest(db, s.uid) == 3, "the longhouse reaches the Deep once Finn has (%s)" % Portal.wants(db, s.uid, 3))
	home.call(0.0, 0.0)
	p["portal_tier"] = 4.0
	check(Portal.furthest(db, s.uid) == 4, "one bought before is kept")
	check(RulesApi.run(db, s.uid, "buyPortalTier", []).has("error"), "and none is sold now")
	check(Portal.bays(db, s.uid).is_empty(), "no bay finished, none named")
	p["raid_node_progress"] = { "cleared": ["chapter_1_class"] }
	check(Portal.bays(db, s.uid).size() == 1, "a finished one is")
	Clock.install(Callable())
	print("trips_check: %s" % ("ok" if bad == 0 else "%d wrong" % bad))
	quit(0 if bad == 0 else 1)
