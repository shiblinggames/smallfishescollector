extends SceneTree
## SAVINGS AT HOME (core/savings.gd): what goes in, what comes back and when,
## early, late and again; the money never made or lost; shared by a crew.

var bad: int = 0
var _now: float = 1.8e12


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://savings_check_captains"
	Charter.dir_override = "user://savings_check_charters"
	for d: String in [Captains.dir_override, Charter.dir_override]:
		if DirAccess.dir_exists_absolute(d):
			for f: String in DirAccess.get_files_at(d):
				DirAccess.remove_absolute("%s/%s" % [d, f])
	await process_frame
	Clock.install(func() -> float: return _now)
	HomeBoosts.skew = 0.0
	var hour: float = 3600000.0
	var made: Dictionary = Captains.create(Captains.new_id())
	var s: Session = Session.new(made["save"], made["carried"])
	var db: CaptainStore = s.store
	var p: Dictionary = s.profile()
	p["doubloons"] = 2000000.0
	for o: Array in [[1.0, 0.0], [2.0, 100000.0], [3.0, 250000.0], [4.0, 500000.0], [5.0, 1000000.0]]:
		db.save["homestead"] = { "house": o[0] }
		check(Savings.cap(db) == o[1], "house %d holds %d (%d)" % [o[0], o[1], Savings.cap(db)])
	db.save["homestead"] = { "house": 1.0 }
	check((await s.act("savingsIn", [1000.0, 0.0])).has("error"), "not in the cottage")
	db.save["homestead"] = { "house": 2.0, "name": "Here" }
	for o: Array in [[100001.0, 0.0], [0.0, 0.0], [-5.0, 0.0], [10.5, 0.0], [NAN, 0.0], [1000.0, 2.0], [1000.0, -1.0], [1.0, 0.0]]:
		check((await s.act("savingsIn", o)).has("error") and p["doubloons"] == 2000000.0, "refused: %s" % [o])
	check((await s.act("savingsOut", [false])).has("error"), "nothing to take out")

	# ── A day of it ──
	var r: Dictionary = await s.act("savingsIn", [100000.0, 1.0])
	check(r.get("back") == 107000.0 and p["doubloons"] == 1900000.0, "in, and 107,000 to come (%s)" % r)
	check((await s.act("savingsIn", [1000.0, 0.0])).has("error"), "one at a time")
	Homestead.rename(db, s.uid, "There")
	check(Savings.of(db).get("n") == 100000.0, "other things done at home leave it be")
	_now += hour * 23.99
	check(not Savings.done(db) and (await s.act("savingsOut", [true])).has("error"), "not a minute early")
	_now += hour * 0.02
	check(Savings.done(db), "done after 24 hours")
	_now += hour * 500.0
	r = await s.act("savingsOut", [true])
	check(r.get("again") == true and p["doubloons"] == 1907000.0 and Savings.of(db)["back"] == 107000.0 and not Savings.done(db), "left long past, it earned the once; then straight back in (%s)" % r)
	r = await s.act("savingsOut", [false])
	check(r.get("got") == 100000.0 and p["doubloons"] == 2007000.0 and Savings.of(db).is_empty(), "early, all of it back and no interest")
	check((await s.act("savingsOut", [false])).has("error") and p["doubloons"] == 2007000.0, "and only once")
	await s.act("savingsIn", [5000.0, 0.0])
	_now += hour * 5.5
	check(not Savings.done(db), "a sea week is seven sea days")
	_now += hour * 0.11
	r = await s.act("savingsOut", [false])
	check(r.get("got") == 5100.0, "a week pays 2%% (%s)" % r)
	# Kept in the file.
	await s.act("savingsIn", [5000.0, 0.0])
	var back: Dictionary = SaveFile.deserialize(SaveFile.serialize(s.save, s.carried), s.save["species"])
	check(back["save"]["homestead"]["savings"]["back"] == 5100.0, "saved with the captain")

	# ── A crew ──
	var c: Charter = Charter.found("The Savings Test", false, "a", "Anna")
	var a: Session = c.session_for("a")
	var b: Session = c.add_member("b", "Ben")
	c.set_sail()
	c._shared()["save"]["homestead"] = { "house": 2.0 }
	c._shared()["profile"]["doubloons"] = 50000.0
	c._spread("")
	r = await c.run(a, "savingsIn", [40000.0, 1.0])
	check(r.has("ok") and Savings.of(b.store).get("n") == 40000.0, "one deposit, seen by all (%s)" % r)
	check((await c.run(b, "savingsIn", [1000.0, 0.0])).has("error"), "and Ben can't make a second")
	_now += hour * 24.0
	r = await c.run(b, "savingsOut", [false])
	check(r.get("got") == 42800.0 and a.profile()["doubloons"] == 52800.0 and Savings.of(a.store).is_empty(), "Ben takes it out, into the crew's purse (%s, %s)" % [r, a.profile()["doubloons"]])
	check((await c.run(a, "savingsOut", [false])).has("error"), "never twice")
	c.close()
	Clock.install(Callable())
	print("savings_check: %s" % ("ok" if bad == 0 else "%d wrong" % bad))
	quit(0 if bad == 0 else 1)
