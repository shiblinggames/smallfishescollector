extends SceneTree
## THE HOMESTEAD (core/homestead.gd): the house built a rung at a time for its
## price, the slots and rooms it opens, furnishing (bought once, found pieces
## refused, put back free), the name's rules, the gallery's six, the badges.
##
##   godot --headless --path godot/game -s tests/homestead_check.gd

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


## Every good the next house wants, and its feat (tests/home_works_check.gd
## brings them one by one).
func _bring_all(db: CaptainStore) -> void:
	var got: Dictionary = {}
	var hands: Array = []
	for good: String in HomeWorks.plan(db)["goods"]:
		got[good] = float(HomeWorks.need(db, good))
		for i: int in HomeWorks.need(db, good) if good.begins_with("hand:") else 0:
			hands.append({ "good": good, "from": 0.0, "until": 1.0 })
	var h: Dictionary = Homestead.of(db).duplicate(true)
	h["works"] = { "house": Homestead.tier(h) + 1, "size": 1, "by": {}, "got": got, "hands": hands }
	Homestead._write(db, h)
	var f: Dictionary = Js.obj(HomeWorks.plan(db)["feat"])
	if f.get("kind") == "isles":
		db.save["discoveries"] = range(int(f["of"])).map(func(i: int) -> String: return "isle%d" % i)
	elif f.get("kind") == "raid":
		(db.save["clears"] as Array).append(f["raid"])


func _init() -> void:
	Captains.dir_override = "user://homestead_check"
	Charter.dir_override = Captains.dir_override + "_charters"
	if DirAccess.dir_exists_absolute(Captains.dir_override):
		for f: String in DirAccess.get_files_at(Captains.dir_override):
			DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	await process_frame
	var c: Charter = Charter.found("Home check", false, "h0", "Captain 0")
	var s: Session = c.session_for("h0")
	var db: CaptainStore = s.store
	var uid: String = s.uid
	var p: Dictionary = db.me(uid)
	p["doubloons"] = 400000.0
	check(Homestead.open_slots(Homestead.of(db)).size() == 1, "a lean-to has one slot")
	check(Homestead.furnish(db, uid, "floor-kelp").has("error"), "no floor in a lean-to")
	check(Homestead.build(db, uid).has("error") and Js.num(db.me(uid).get("doubloons")) == 400000.0, "no cottage before its goods are there")
	_bring_all(db)
	var cost: float = HomeWorks.cost(db)
	var r: Dictionary = Homestead.build(db, uid)
	var left: float = 400000.0
	check(cost > 0.0 and r.get("ok", false) and Js.num(db.me(uid).get("doubloons")) == left, "a cottage for its goods, its %d doubloons already in" % int(cost))
	r = Homestead.furnish(db, uid, "floor-kelp")
	check(r.get("ok", false) and Js.num(db.me(uid).get("doubloons")) == left - 12000.0, "kelp weave for 12,000")
	Homestead.furnish(db, uid, "floor-board")
	check(Homestead.furnish(db, uid, "floor-kelp").get("spent", -1.0) == 0.0, "an owned piece goes back free")
	check(Homestead.furnish(db, uid, "floor-abyssal").has("error"), "a found piece is not for sale")
	check(Homestead.rename(db, uid, "  Salt   Hollow ").get("ok", false) and Homestead.of(db)["name"] == "Salt Hollow", "named, spaces tidied")
	check(Homestead.rename(db, uid, "<b>x</b>").has("error"), "markup refused")
	check(Homestead.pin(db, uid, ["unbroken"]).has("error"), "no gallery before the longhouse")
	_bring_all(db)
	check(Homestead.build(db, uid).get("ok", false), "a longhouse for its goods")
	p = db.me(uid)
	p["unlocked_badges"] = ["unbroken", "saltlung"]
	Homestead.pin(db, uid, ["unbroken", "saltlung", "not_earned"])
	check(Homestead.of(db)["pinned"] == ["unbroken", "saltlung"], "only earned badges hang")
	var got: Array = Achievements.sweep(db, uid)
	check(got.has("roof_of_your_own") and got.has("the_longhouse") and got.has("name_on_the_chart") and not got.has("the_great_hall"), "the house badges (%s)" % str(got))
	# Every furnishing has its spot and its picture, every pet its place.
	var plan: Dictionary = Rules.data()["homeRooms"]
	for f: Dictionary in Homestead.data()["furniture"]:
		check((plan["spots"] as Dictionary).has(f["slot"]), "a spot for %s" % f["slot"])
		for o: Dictionary in f["options"]:
			check(o.get("art") == null or ResourceLoader.exists("res://art%s" % o["art"]), "a picture of %s" % o["id"])
	for id: String in (Homestead.data()["menagerie"] as Dictionary):
		check((plan["pets"] as Dictionary).has(id) and (plan["petBox"] as Dictionary).has(id.get_slice("_", 0)), "a place for %s" % id)
	print("  homestead check: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(0 if bad == 0 else 1)
