extends SceneTree
## THE SIX BUILDINGS ROUND THE HOUSE (core/home_works.gd yards): each raised
## through its three levels in a Charter from what its captains bring, what the
## house must be first, and what every one of them gives.

var bad: int = 0
var clock: float = 1798588800000.0
var c: Charter
var cids: float = 1000.0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func shared(k: String, v: Variant) -> void:
	c._shared()["save"][k] = v
	c._spread("")


func _init() -> void:
	Captains.dir_override = "user://home_yards_check"
	Charter.dir_override = Captains.dir_override + "_charters"
	Clock.install(func() -> float: return clock)
	await process_frame
	for d: String in [Captains.dir_override, Charter.dir_override]:
		if DirAccess.dir_exists_absolute(d):
			for f: String in DirAccess.get_files_at(d):
				DirAccess.remove_absolute("%s/%s" % [d, f])
	c = Charter.found("Yards", false, "h0", "Captain 0")
	var s: Session = c.session_for("h0")
	c.set_sail()
	var db: CaptainStore = s.store
	var uid: String = s.uid
	var p: Dictionary = s.profile()
	var home: Callable = func(t: int) -> void:
		var h: Dictionary = Homestead.of(db)
		h["house"] = float(t)
		shared("homestead", h)
	c._shared()["profile"]["doubloons"] = 90000000.0
	c._spread("")
	p["timber"] = 90000.0
	p["iron"] = 90000.0

	check(HomeWorks.yards().size() == 6, "six of them")
	for y: Dictionary in HomeWorks.yards():
		check((y["levels"] as Array).size() == 3, "%s has three levels" % y["id"])
		for l: Dictionary in y["levels"]:
			check(Skipper.tex(str(l["image"])) != null, "a picture of %s" % l["image"])
			for g: String in l["goods"]:
				check(not HomeWorks.good_def(g).is_empty(), "%s is a good" % g)

	home.call(0)
	check((await c.run(s, "homesteadBring", ["timber", 5.0, null, "smithy"])).has("error"), "nothing before the cottage")
	check(p["timber"] == 90000.0, "and nothing is taken")
	home.call(1)
	var hold0: int = HomeWorks.hold(db, p)
	var r: Dictionary = await c.run(s, "homesteadBring", ["timber", 5.0, null, "smithy"])
	check(r.get("ok") == true and HomeWorks.got(db, "timber", "smithy") == 5 and HomeWorks.got(db, "timber") == 0, "timber for the smithy goes to the smithy only")
	check((await c.run(s, "homesteadBring", ["fish:abyss", 5.0, null, "smithy"])).has("error"), "a good it doesn't want")
	check((await c.run(s, "homesteadRaise", ["smithy"])).has("error"), "not raised half done")
	check((await c.run(s, "homesteadRaise", ["castle"])).has("error"), "no such building")
	# A house going up at the same time keeps its own goods.
	await c.run(s, "homesteadBring", ["coin", 1000.0, null])
	check(HomeWorks.got(db, "coin") == 1000 and HomeWorks.got(db, "coin", "smithy") == 0, "the house keeps its own")

	for lv: int in [1, 2, 3]:
		home.call(lv)
		for y: Dictionary in HomeWorks.yards():
			var id: String = y["id"]
			check(HomeWorks.shut(db, id) == "", "%s %d may be begun" % [id, lv])
			await _fill(s, id)
			check(HomeWorks.missing(db, id) == "", "%s %d has everything (%s)" % [id, lv, HomeWorks.missing(db, id)])
			r = await c.run(s, "homesteadRaise", [id])
			check(r.get("level") == float(lv) and HomeWorks.level(db, id) == lv, "%s stands at %d (%s)" % [id, lv, r])
			if lv == 1:
				check(HomeWorks.got(db, "coin") == 1000, "the house's own bar never moved")
			if lv < 3:
				check(HomeWorks.shut(db, id) != "", "%s %d waits on the house" % [id, lv + 1])
	check((await c.run(s, "homesteadRaise", ["smithy"])).has("error"), "no fourth level")

	# ── What they give ──
	home.call(1)
	check(HomeWorks.hold(db, p) == hold0 + 50, "room for 50 more")
	check(HomeWorks.can_want(db) and HomeWorks.gives(db, "smithy") == 0.0, "pins, and no percent off scrap")
	check(Bunks.fills(db) and HomeWorks.gives(db, "bunkhouse") == 0.0, "bunks that fill themselves, and no percent on the XP")
	check(Harbour.keeps_bait(db) and Harbour.has_runner(db), "bait kept, and a runner")
	check(Rack.keeps(db) and Rack.prices(db) and Rack.room(db) == 80, "keeping, a rack for 80, and prices")
	var f: Dictionary = (db.save["species"] as Array)[0]
	db.save["hold"] = { Js.key(f["id"]): 10.0 }
	var each: float = Market.price_each(float(f["sell_value"]), Market.multiplier(db.save, float(f["id"])))
	r = await c.run(s, "marketSellFish", [f["id"], 1.0])
	check(r.get("earned") == each, "the Market pays the Market's price (%s, %s)" % [r, each])
	# A captain's rack is their own, on a Charter too, and it is sold from it.
	r = await c.run(s, "rackHang", [f["id"]])
	check(r.get("hung") == 9.0 and Rack.count(db) == 9, "hung, aboard a Charter (%s)" % r)
	r = await c.run(s, "rackSell", [])
	check(r.get("fishSold") == 9.0 and Rack.count(db) == 0, "and sold (%s)" % r)

	# ── The next hotspots are the ones that come ──
	var next: Array = Hotspots.coming(clock).duplicate(true)
	clock += Hotspots.WINDOW_MS
	check(str(Hotspots.at_time(clock)) == str(next), "the hotspots come where the tower said")

	# ── Kept in the Charter's own save, and a captain alone does the same ──
	check(HomeWorks.level(c.session_for("h0").store, "boathouse") == 3, "kept")
	var made: Dictionary = Captains.create(Captains.new_id())
	var solo: Session = Session.new(made["save"], made["carried"])
	solo.save["homestead"] = Homestead.of(solo.store)
	solo.save["homestead"]["house"] = 1.0
	solo.profile()["timber"] = 500.0
	check(HomeWorks.need(solo.store, "coin", "boathouse") == 12000, "a captain alone brings 40%%")
	await solo.act("homesteadBring", ["timber", 500.0, null, "boathouse"])
	check(solo.profile()["timber"] == 484.0, "never more than it needs (%s)" % solo.profile()["timber"])
	var text: String = SaveFile.serialize(solo.save, solo.carried)
	var back: Dictionary = SaveFile.deserialize(text, Captains._species())
	check(HomeWorks.got(CaptainStore.new(back["save"]), "timber", "boathouse") == 16, "and it is there next time")
	Clock.install(Callable())
	print("home_yards_check: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(1 if bad > 0 else 0)


## Everything a building's next level wants, brought the way a captain would;
## the rare fish, the items and the crew handed to them first.
func _fill(s: Session, id: String) -> void:
	var db: CaptainStore = s.store
	for good: String in (HomeWorks.plan(db, id)["goods"] as Dictionary).keys():
		var n: int = HomeWorks.left(db, good, id)
		if good.begins_with("hand:"):
			for k: int in n:
				cids += 1.0
				var cid: float = cids
				db.save["crew"] = Js.list(db.save.get("crew")) + [{ "id": cid, "card_id": float(Crew.cards()[0]["id"]), "rarity": 4.0, "power": 5.0, "dodge": 5.0, "fortune": 5.0, "effects": [], "xp": 0.0, "voyage_slot": null, "raid_slot": null, "nickname": null, "died_at": null, "pending_trait": null }]
				var hr: Dictionary = await c.run(s, "homesteadBring", [good, 1.0, cid, id])
				check(hr.has("ok"), "%s works on %s (%s)" % [good, id, hr])
			clock += 3.1 * SeaClock.CYCLE_MS
			continue
		var which: Variant = null
		if good == "scrap":
			s.profile()["forge_scrap"] = float(n)
		elif HomeWorks.water_of(good) != "":
			for f: Dictionary in db.save["species"]:
				if f["habitat"] == HomeWorks.water_of(good) and (not good.begins_with("rare:") or Js.num(f["bite_rarity"]) >= 5.0):
					which = f["id"]
			db.save["hold"] = { Js.key(which): float(n) }
		var r: Dictionary = await c.run(s, "homesteadBring", [good, float(n), which, id])
		check(r.get("gave") == float(n), "%d %s for %s (%s)" % [n, good, id, r])
