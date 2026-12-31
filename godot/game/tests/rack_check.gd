extends SceneTree
## THE SMOKEHOUSE (core/rack.gd): kept fish that no batch touches, the rack at
## home, and the price the rack sells at by itself.

const DAY: float = 48.0 * 60000.0
var bad: int = 0
var clock: Array = [1.8e12]


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://rack_check_captains"
	await process_frame
	Clock.install(func() -> float: return clock[0])
	var made: Dictionary = Captains.create(Captains.new_id())
	var s: Session = Session.new(made["save"], made["carried"])
	var db: CaptainStore = s.store
	var uid: String = s.uid
	var p: Dictionary = s.profile()
	var home: Callable = func(lv: float) -> void:
		db.save["homestead"] = { "house": 3.0, "yards": { "smokehouse": { "level": lv } } }
	var ids: Array = []
	for f: Dictionary in db.save["species"]:
		if Js.num(f["sell_value"]) >= 40.0 and ids.size() < 3:
			ids.append(float(f["id"]))
	var a: float = ids[0]
	var b: float = ids[1]
	var fill: Callable = func() -> void:
		db.save["hold"] = { Js.key(a): 10.0, Js.key(b): 6.0 }

	# ── Keeping ──
	home.call(0.0)
	fill.call()
	check(Rack.keep(db, uid, a).has("error"), "no Smokehouse, nothing kept")
	home.call(1.0)
	check(Rack.keep(db, uid, a).get("kept") == true and Rack.keep(db, uid, 99999.0).has("error"), "kept")
	check(Rack.hang(db, uid, a).has("error"), "no rack at level 1")
	var r: Variant = Selling.sell_entire_hold(db, uid)
	check(r["fishSold"] == 6.0 and db.save["hold"] == { Js.key(a): 10.0 }, "Sell everything leaves them (%s)" % r)
	check(str(Selling.sell_entire_hold(db, uid).get("error")).contains("keeping"), "and says so when that is all there is")
	fill.call()
	r = Selling.sell_to_resident(db, uid, "shallows")
	check(r.get("ok") == true and db.hold_count(uid) == 10.0, "so does a buyer")
	check(r["earned"] == floor(Js.num(db.species_value(b)) * 6.0 * float(r["rate"])), "who pays for what they took")
	fill.call()
	p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[98])
	r = Selling.quick_sell_hold(db, uid)
	check(r.get("fishSold") == 6.0 and db.hold_count(uid) == 10.0, "and Quick Sell (%s)" % r)
	check(HomeBoosts.fish_for(db, uid).is_empty(), "and a boost")
	check(Selling.market_sell_fish(db, uid, a, 2.0).has("earned") and db.hold_count(uid) == 8.0, "picked by hand they sell")
	home.call(0.0)
	check(not Rack.kept(db, uid, a), "only with the Smokehouse")
	home.call(1.0)
	check(Rack.keep(db, uid, a).get("kept") == false and Selling.sell_entire_hold(db, uid)["fishSold"] == 8.0, "and let go again")

	# ── The rack ──
	home.call(2.0)
	fill.call()
	check(Rack.hang(db, uid, a).get("hung") == 10.0 and Rack.count(db) == 10 and db.hold_count(uid) == 6.0, "hung, and out of the hold")
	check(Rack.ask(db, uid, a, 100.0).has("error"), "no prices at level 2")
	db.save["hold"] = { Js.key(b): 50.0 }
	check(Rack.hang_all(db, uid).get("hung") == 30.0 and Rack.count(db) == 40 and db.hold_count(uid) == 20.0, "never more than it takes")
	check(Rack.hang(db, uid, b).has("error"), "full is full")
	db.save["hold"] = { Js.key(b): float(HomeWorks.hold(db, p)) - 4.0 }
	check(Rack.take(db, uid, a).get("taken") == 4.0 and Rack.row(db, a)["n"] == 6, "back aboard, as far as there is room")
	check(Rack.take(db, uid, a).has("error"), "and no further")
	var had: float = Js.num(p["doubloons"])
	r = Rack.sell(db, uid, a)
	check(r["fishSold"] == 6.0 and r["earned"] == 6.0 * Rack.today(db, a) and Js.num(p["doubloons"]) == had + r["earned"], "sold at home at the day's price")
	check(Rack.sell(db, uid)["fishSold"] == 30.0 and Rack.sell(db, uid).has("error"), "then the lot, once")

	# ── A price of its own ──
	home.call(3.0)
	db.save["hold"] = { Js.key(a): 10.0, Js.key(b): 6.0 }
	Rack.hang_all(db, uid)
	check(not Rack.due(db), "nothing to look for")
	var lo: Array = Rack.bounds(db, a)
	check(Rack.ask(db, uid, a, 1.0)["ask"] == lo[0] and lo[0] > Rack.today(db, a), "never under today's price")
	check(Rack.ask(db, uid, a, 1.0e9)["ask"] == lo[1], "nor over what is ever paid")
	Rack.ask(db, uid, b, 0.0)
	check(Rack.sell(db, uid)["fishSold"] == 6.0 and Rack.row(db, a)["n"] == 10, "sold together, never one waiting for its price")
	var sold: int = 0
	var early: int = 0
	var shut: int = 0
	# Many markets: looked at each morning, and once after a long time away, the
	# two sell on the same day for the same.
	for k: int in 40:
		db.save["rack"] = { "fish": {}, "seen": null }
		db.save["hold"] = { Js.key(a): 5.0 }
		Rack.hang(db, uid, a)
		var ask: float = Rack.ask(db, uid, a, Rack.first_ask(db, a))["ask"]
		var kept: Dictionary = db.save["rack"].duplicate(true)
		var won: Dictionary = {}
		for d: int in 12:
			clock[0] += DAY
			check(Rack.due(db), "each morning it looks")
			r = Rack.settle(db, uid)
			check(not Rack.due(db), "once")
			if r["fishSold"] > 0.0 and won.is_empty():
				won = r
				check(r["what"][0]["each"] >= ask and r["what"][0]["each"] == Rack.today(db, a) and r["earned"] == 5.0 * Rack.today(db, a), "at that day's price, no less than asked")
				check(Rack.row(db, a).is_empty(), "and gone from the rack")
			elif won.is_empty() and Rack.today(db, a) >= ask:
				early += 1
			if won.is_empty():
				continue
			break
		db.save["rack"] = kept
		var late: Dictionary = Rack.settle(db, uid)
		if (late["fishSold"] > 0.0) != (not won.is_empty()) or (not won.is_empty() and absf(late["earned"] - won["earned"]) > 0.001):
			shut += 1
		sold += 0 if won.is_empty() else 1
	check(sold > 5 and sold < 40, "some sell and some still wait (%d of 40)" % sold)
	check(early == 0, "never passed over (%d)" % early)
	check(shut == 0, "away from the game, the same sale (%d)" % shut)
	print("  the first price offered sells within 12 sea days: %d in 40" % sold)
	# A very long time away: the last of it only, and no error.
	db.save["hold"] = { Js.key(a): 5.0 }
	db.save["rack"] = { "fish": {}, "seen": null }
	Rack.hang(db, uid, a)
	Rack.ask(db, uid, a, 1.0)
	clock[0] += DAY * 5000.0
	check(Rack.settle(db, uid).get("ok") == true, "a year away")
	var text: String = SaveFile.serialize(s.save, s.carried)
	check(text.contains("\"rack\""), "written with the captain")
	Clock.install(Callable())
	print("rack_check: %s" % ("ok" if bad == 0 else "%d wrong" % bad))
	quit(0 if bad == 0 else 1)
