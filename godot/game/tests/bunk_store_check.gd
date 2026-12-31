extends SceneTree
## THE BUNKHOUSE (core/bunks.gd: again, the line, the bunks that fill
## themselves) and THE STOREHOUSE (core/harbour.gd: bait kept, the runner).

var bad: int = 0
var _now: float = 0.0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://bunk_store_check_captains"
	await process_frame
	var made: Dictionary = Captains.create(Captains.new_id())
	var s: Session = Session.new(made["save"], made["carried"])
	var db: CaptainStore = s.store
	var uid: String = s.uid
	var p: Dictionary = s.profile()
	_now = Clock.now_ms()
	Clock.install(func() -> float: return _now)
	var home: Callable = func(b: String, lv: float) -> void:
		db.save["homestead"] = { "house": 1.0, "yards": { b: { "level": lv } } }
	p["crew_hall_tier"] = 3.0
	p["crew_drill_level"] = 1.0
	p["crew_stores_level"] = 1.0
	p["navigation_xp"] = 0.0
	var card: float = float(Crew.cards()[0]["id"])
	db.save["crew"] = []
	for k: int in 6:
		db.save["crew"].append({ "id": 900.0 + k, "card_id": card, "rarity": 1.0, "power": 1.0, "dodge": 1.0, "fortune": 1.0, "xp": 0.0, "nickname": "Hand %d" % k, "effects": [], "recruited_at": Js.iso(_now), "died_at": null })
	var bunks: int = int(Crew.hall_def(3.0)["bunks"])
	var hour: float = 3600000.0
	var stint: float = Bunks.cap_hours(1.0) * hour
	var pay: float = floor(Bunks.rate_per_hour(1.0) * Bunks.cap_hours(1.0))
	var xp: Callable = func(id: float) -> float: return Js.num(Bunks._member(db, id).get("xp"))
	var clear: Callable = func() -> void:
		db.save["bunks"] = []
		db.save["bunk_line"] = []
		for c: Dictionary in db.save["crew"]:
			c["xp"] = 0.0
			c["raid_slot"] = null

	# ── Train again ──
	check(not Bunks.bunk(db, uid, 900.0, 0.0, null).has("error"), "in a bunk")
	_now += stint
	check(Bunks.train_again(db, uid, 900.0).has("error") and xp.call(900.0) == 0.0, "not without the Bunkhouse")
	home.call("bunkhouse", 1.0)
	var r: Dictionary = Bunks.train_again(db, uid, 900.0)
	check(r.get("again") == true and xp.call(900.0) == pay and not Bunks.stint_done(Bunks.bunk_of(db, 900.0)["since"], _now, Bunks.cap_hours(1.0)), "paid, and back in")
	r = Bunks.train_again(db, uid, 900.0)
	check(r.get("again") != true and xp.call(900.0) == pay, "nothing while they sleep")
	check(Bunks.line_up(db, uid, 901.0).has("error"), "no line yet")

	# ── A line ──
	clear.call()
	home.call("bunkhouse", 2.0)
	Bunks.bunk(db, uid, 900.0, 0.0, null)
	check(not Bunks.line_up(db, uid, 901.0).has("error") and not Bunks.line_up(db, uid, 902.0).has("error"), "two in line")
	check(Bunks.line_up(db, uid, 900.0).has("error"), "not one who is in a bunk")
	Bunks._member(db, 901.0)["raid_slot"] = 0.0
	_now += stint
	check(not Bunks.settle_due(db, uid), "level 2 waits for the captain")
	r = Bunks.collect(db, uid, 900.0)
	check(r.get("next") == "Hand 2" and Bunks.line(db).size() == 1, "a busy one keeps their place, the next goes (%s)" % r.get("next"))
	Bunks.line_up(db, uid, 901.0)
	check(Bunks.line(db).is_empty(), "and out of the line")

	# ── By themselves, from the clock ──
	clear.call()
	home.call("bunkhouse", 3.0)
	for slot: int in bunks:
		Bunks.bunk(db, uid, 900.0 + slot, float(slot), null)
	var t0: float = _now
	for k: int in range(bunks, 6):
		Bunks.line_up(db, uid, 900.0 + k)
	var waiting: int = Bunks.line(db).size()
	check(waiting == 6 - bunks and not Bunks.settle_due(db, uid), "every bunk is taken")
	_now += stint * 1.5
	check(Bunks.settle_due(db, uid), "due")
	r = Bunks.settle(db, uid)
	check((r["went"] as Array).size() == mini(waiting, bunks) and xp.call(900.0) == pay, "the next are in (%s)" % [r["went"]])
	check(absf(Js.parse_ms(Bunks.bunk_of(db, 900.0 + bunks)["since"]) - (t0 + stint)) < 2.0, "from the moment the bunk came free")
	# The same again, but with the game closed all along: the same end.
	_now += stint * 10.0
	Bunks.settle(db, uid)
	check(Bunks.line(db).is_empty(), "the line runs out")
	check(not Bunks.settle_due(db, uid) and (Bunks.settle(db, uid)["went"] as Array).is_empty(), "and then it's quiet")
	# Joining late is not paid for what was over before.
	clear.call()
	Bunks.bunk(db, uid, 900.0, 0.0, null)
	_now += stint * 5.0
	Bunks.line_up(db, uid, 901.0)
	Bunks.settle(db, uid)
	check(absf(Js.parse_ms(Bunks.bunk_of(db, 901.0)["since"]) - _now) < 2.0, "in from when they joined, not before")

	# ── Bait ──
	home.call("storehouse", 0.0)
	p["doubloons"] = 1000000.0
	p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[60])
	var bait: Dictionary = {}
	for b: Dictionary in Rules.data()["baits"]:
		if float(b["shopCost"]) > 0.0 and b["type"] != "worm":
			bait = b
			break
	var ty: String = bait["type"]
	db.save["bait"] = { ty: 10.0 }
	check(Harbour.keep_bait(db, ty, 50.0).has("error"), "not without the Storehouse")
	home.call("storehouse", 1.0)
	Harbour.keep_bait(db, ty, 50.0)
	check(not Harbour.top_up_due(db, uid, true) and Harbour.top_up_due(db, uid, false), "at a port, not at sea yet")
	r = Harbour.top_up(db, uid, false)
	check(Js.num(db.save["bait"][ty]) == 50.0 and r["spent"] == 40.0 * float(bait["shopCost"]) and p["doubloons"] == 1000000.0 - r["spent"], "topped up at the usual price (%s)" % r)
	home.call("storehouse", 2.0)
	db.save["bait"][ty] = 13.0
	check(not Harbour.top_up_due(db, uid, true), "not until it's low")
	db.save["bait"][ty] = 12.0
	p["doubloons"] = 3.0 * float(bait["shopCost"])
	Harbour.top_up(db, uid, true)
	check(Js.num(db.save["bait"][ty]) == 15.0 and p["doubloons"] == 0.0, "as far as the purse goes")
	check(not Harbour.top_up_due(db, uid, false), "nothing with an empty purse")
	Harbour.keep_bait(db, ty, 0.0)
	p["doubloons"] = 5000.0
	check(not Harbour.top_up_due(db, uid, false), "and none once it's off")

	# ── The runner ──
	var f: Dictionary = (db.save["species"] as Array)[0]
	home.call("storehouse", 3.0)
	db.save["hold"] = { Js.key(f["id"]): float(HomeWorks.hold(db, p)) - 1.0 }
	check(Harbour.send_runner(db, uid).has("error"), "only with a full hold")
	db.save["hold"] = { Js.key(f["id"]): float(HomeWorks.hold(db, p)) }
	home.call("storehouse", 2.0)
	check(Harbour.send_runner(db, uid).has("error"), "only at level 3")
	home.call("storehouse", 3.0)
	db.save["hold"] = { Js.key(f["id"]): float(HomeWorks.hold(db, p)) }
	r = Harbour.send_runner(db, uid)
	check(Js.num(r.get("fishSold")) == float(HomeWorks.hold(db, p)) and db.hold_count(uid) == 0.0 and p["doubloons"] == 5000.0 + r["earned"], "off it goes (%s)" % r)
	db.save["hold"] = { Js.key(f["id"]): float(HomeWorks.hold(db, p)) }
	check(not Harbour.runner_ready(db, uid), "once a day")
	_now += SeaClock.CYCLE_MS
	check(Harbour.runner_ready(db, uid), "back at sunrise")
	Clock.install(Callable())
	print("bunk_store_check: %s" % ("ok" if bad == 0 else "%d wrong" % bad))
	quit(0 if bad == 0 else 1)
