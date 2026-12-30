extends SceneTree
## HATS THAT ARE NOT BANDANAS (portHats, Skipper.body_tex, tools/bare_heads.py):
## one is bought, one is earned on the campaign, and under each the painted
## bandana is off, in every colour and pose.
##
##   godot --headless --path godot/game -s tests/hats_check.gd

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://hats_check"
	Charter.dir_override = Captains.dir_override + "_charters"
	await process_frame
	var s: Session = Charter.found("Hat check", false, "a0", "Captain 0").session_for("a0")
	var db: CaptainStore = s.store
	var p: Dictionary = db.me(s.uid)
	p["doubloons"] = 25000.0
	check(Loadout.buy_hat(db, s.uid, "santa").get("ok") == true, "the Santa hat is for sale")
	check(Js.num(db.me(s.uid)["doubloons"]) == 5000.0 and str(db.me(s.uid)["equipped_hat"]) == "santa", "20,000 paid, and it is on")
	check(Loadout.buy_hat(db, s.uid, "tricorn").has("error"), "the tricorn is not for sale")
	check(not Achievements.sweep(db, s.uid).has("hat:tricorn"), "a fresh captain has no tricorn")
	db.update_profile(s.uid, { "raid_node_progress": { "cleared": ["chapter_1_close"] } })
	check(Achievements.sweep(db, s.uid).has("hat:tricorn"), "chapter one done: the tricorn")
	check(Js.includes(Js.list(db.me(s.uid)["unlocked_hats"]), "tricorn"), "it is in the Locker")
	check(not Achievements.sweep(db, s.uid).has("hat:tricorn"), "told once")
	for h: Dictionary in Rules.data()["hats"]:
		check(Skipper.tex(h["restImageUrl"]) != null, "%s has a picture" % h["id"])
	for c: Dictionary in Rules.data()["characterColors"]:
		for pose: String in Skipper.BARE_AT:
			var plain: Texture2D = Skipper.body_tex(c["id"], pose, null)
			var t: Texture2D = Skipper.body_tex(c["id"], pose, "santa")
			check(t != plain and t.get_size() == plain.get_size(), "%s %s has a bare head" % [c["id"], pose])
	check(Skipper.body_tex("ruby", "rest", "golden") == Skipper.body_tex("ruby", "rest", null), "a bandana keeps the sheet")
	# The rest of the earned: a real achievement each, and it hands the hat over.
	var won: int = 0
	for h: Dictionary in Rules.data()["portHats"]:
		if h.get("badge") == null:
			continue
		won += 1
		check(Achievements.CHECKED.has(h["badge"]) or Achievements.EXPEDITION.has(h["badge"]), "%s can be earned (%s)" % [h["id"], h["badge"]])
		check(Loadout.buy_hat(db, s.uid, h["id"]).has("error"), "%s is not for sale" % h["id"])
		check(not Js.includes(Js.list(db.me(s.uid)["unlocked_hats"]), h["id"]), "%s not yet" % h["id"])
		db.grant_badge(s.uid, h["badge"])
		check(Achievements.sweep(db, s.uid).has("hat:%s" % h["id"]), "%s with its feat" % h["id"])
	check(won == 9, "nine by feats")
	# The dropped (hatDrops): in the raid's crate and the gauntlet's chest until owned.
	var hd: Dictionary = Rules.data()["hatDrops"]
	for id: String in (hd["raids"] as Dictionary):
		for raid: String in hd["raids"][id]:
			for key: String in [raid, raid + "_challenge"]:
				var rd: Dictionary = (Rules.data()["raids"][key] as Dictionary).merged({ "raidId": key }, true)
				var odds: Array = Js.list(RaidRun.crate_odds(rd, 0.0)["items"]).filter(func(o: Dictionary) -> bool: return o["id"] == "hat:" + id)
				check(odds.size() == 1 and is_equal_approx(float(odds[0]["chance"]), 0.1 if key != raid else 0.05), "%s in %s" % [id, key])
				check(NodeSheet.loot("hat:" + id)[0] != null and SideMenu.prize_name("hat:" + id) == odds[0]["label"], "%s has a face there" % id)
				check(Js.list(RaidRun.crate_odds(rd, 0.0, {}, ["hat:" + id])["items"]).all(func(o: Dictionary) -> bool: return o["id"] != "hat:" + id), "%s not twice" % id)
	var r0: Dictionary = Rules.data()["raids"]["corsairs_reckoning"]
	var tries: int = 0
	while not Js.includes(Js.list(db.me(s.uid)["unlocked_hats"]), "horned") and tries < 400:
		tries += 1
		RaidRun.open_crate(db, s.uid, r0, 0.0)
	check(tries < 400, "a raid's crate gives its hat (%d crates)" % tries)
	for v: String in ["davy", "don"]:
		var id2: String = "hat:" + str(hd["gauntlets"][v])
		var got: int = 0
		for i: int in 400:
			got += 1 if Js.list(Gauntlet.haul(30, 30, v, 1000.0, false, 0.0, [], {})["skins"]).has(id2) else 0
			check(not Js.list(Gauntlet.haul(30, 30, v, 1000.0, false, 0.0, [id2], {})["skins"]).has(id2), "%s not twice" % id2)
		var said: Array = Gauntlet.chest_odds(30, v, false, 0.0, [], []).filter(func(o: Dictionary) -> bool: return o["id"] == id2)
		check(got > 0 and said.size() == 1, "%s from the %s chest (%d of 400)" % [id2, v, got])
		check(Gauntlet.chest_odds(8, v, false, 0.0, [], []).all(func(o: Dictionary) -> bool: return o["id"] != id2), "%s not from a shallow one" % id2)
	for e: Dictionary in (Rules.data()["crate"] as Dictionary)["cosmeticPool"]:
		check(e["kind"] != "hat" or Skipper._find("hats", e["id"]).get("earned") != true, "%s is not in a crate" % e["id"])
	var listed: int = 0
	for k: Array in Skipper.hats_by_kind():
		listed += (k[2] as Array).size()
	check(listed == (Rules.data()["hats"] as Array).size(), "every hat has a kind")
	print("  hats check: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(1 if bad else 0)
