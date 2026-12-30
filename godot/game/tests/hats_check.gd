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
	# The crates: a legendary turns up at its own small chance, owned or not the rest.
	check(CrateLoot.legendaries().size() == 2, "two legendaries")
	var all: Array = (Rules.data()["hats"] as Array).map(func(h: Dictionary) -> String: return h["id"])
	for rest: bool in [false, true]:
		var n: int = 0
		var own: Array = all.filter(func(i: String) -> bool: return not i in ["santa_aurora", "tricorn_ghost"]) if rest else []
		for i: int in 20000:
			var e: Dictionary = Js.obj(CrateLoot.roll("ancient", { "skins": [], "boats": [], "hats": own })["outcome"].get("entry"))
			if e.get("id") in ["santa_aurora", "tricorn_ghost"]:
				n += 1
		print("  legendaries in 20,000 ancient crates: %d" % n)
		check(n > 50 and n < 160, "one in 200 or so (%d)" % n)
	print("hats: %d failed" % bad)
	quit(1 if bad else 0)
