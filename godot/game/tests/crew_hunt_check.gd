extends SceneTree
## THE CREW'S GREAT FISH (game/crew_hunt.gd), in one process: who may call it
## and join, the chain only a crewmate can grow, the dark only a crewmate can
## lift, all together at the end of each part, a captain gone mid-fight, the
## clock, the pay and the record; then fights played out by the numbers.
##   godot --headless --path godot/game -s tests/crew_hunt_check.gd

var bad: int = 0
var h: CrewHunt
var c: Charter
var sea_at: Vector2


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func place(k: String, on: bool) -> void:
	var at: Vector2 = CrewHunt.spot() + (Vector2(60, 0) if on else Vector2(3000, 0))
	c.fishing.note_pos(k, { "x": at.x, "y": at.y })


func go(keys: Array) -> void:
	for k: String in ["anna-key", "ben-key", "cal-key"]:
		place(k, keys.has(k))
	var first: bool = true
	for k: String in keys:
		var r: Dictionary = await c.run(c.session_for(k), "crewHunt", ["call" if first else "join", "worm"])
		check(r.get("ok", false), "%s is in (%s)" % [k, r])
		first = false
	h._muster_end = 0
	h.tick()


func finish_part() -> void:
	h._f["left"] = 0.5
	h.struck(h._f["order"][0], "catch")
	check(h._f["pull"], "the strength gone, it takes all of them")
	for k: String in (h._f["order"] as Array).duplicate():
		h.struck(k, "perfect")


func _init() -> void:
	Captains.dir_override = "user://crew_hunt_captains"
	Charter.dir_override = "user://crew_hunt_charters"
	for d: String in [Captains.dir_override, Charter.dir_override]:
		if DirAccess.dir_exists_absolute(d):
			for f: String in DirAccess.get_files_at(d):
				DirAccess.remove_absolute("%s/%s" % [d, f])
	await process_frame
	c = Charter.found("The Landlord Test", false, "anna-key", "Anna")
	var a: Session = c.session_for("anna-key")
	var b: Session = c.add_member("ben-key", "Ben")
	var cal: Session = c.add_member("cal-key", "Cal")
	c.set_sail()
	var cf: CrewFishing = CrewFishing.new()
	cf.charter = c
	c.fishing = cf
	root.add_child(cf)
	h = CrewHunt.new()
	h.set_process(false)
	h.charter = c
	root.add_child(h)
	check((await c.run(a, "crewHunt", ["call", "worm"])).has("error"), "no crew line, no fish")
	c.hunt = h
	var done: Array = Finn.quests().map(func(q: Dictionary) -> String: return q["id"])
	for s: Session in [a, b, cal]:
		check(Finn.water_lock("open_waters", 1, []) != "", "the Open Waters are not for a green captain")
		s.store.me(s.uid)["finn_quests_done"] = done
		s.store.me(s.uid)["fishing_xp"] = float(Rules.data()["xpTable"][19])
		s.store.set_bait_count(s.uid, "worm", 20.0)

	# ── The patch ──
	var at: Vector2 = CrewHunt.spot()
	for k: int in 13:
		var q: Vector2 = at + (Vector2.ZERO if k == 0 else Vector2.from_angle(k * TAU / 12.0) * float(CrewHunt.def()["r"]))
		check(Chart.water_at(q).get("id") == "open_waters" and not Chart.off_shore(q)["hit"] and float(SeaFlow.current_at(q.x, q.y)["k"]) < 0.1 and SeaFlow.kelp_at(q.x, q.y) < 0.1, "a wide patch of still open water")
	check((CrewHunt.def()["stages"] as Array).size() == CrewHunt.PARTS and CrewHunt.DARK_EVERY.size() == CrewHunt.PARTS, "a trick for every part")

	# ── Calling it ──
	place("anna-key", true)
	place("ben-key", false)
	check((await c.run(a, "crewHunt", ["call", "worm"])).has("error"), "not alone")
	check((await c.run(b, "crewHunt", ["call", "worm"])).has("error"), "not from far off")
	place("ben-key", true)
	check((await c.run(b, "crewHunt", ["join", "worm"])).has("error"), "nothing to join yet")
	check((await c.run(a, "crewHunt", ["call", "chum"])).has("error"), "not without the bait")
	check((await c.run(a, "crewHunt", ["call", "worm"])).get("ok", false), "Anna calls the crew")
	place("ben-key", false)
	h._muster_end = 0
	h.tick()
	check(h.phase() == "lost" and h._f.is_empty() and a.store.bait_count(a.uid, "worm") == 20.0, "called off with nobody else, and no bait spent")

	# ── The fight ──
	await go(["anna-key", "ben-key", "cal-key"])
	check(h.phase() == "fight" and b.store.bait_count(b.uid, "worm") == 19.0, "three on the line, a bait each")
	check((await c.run(a, "crewHunt", ["call", "worm"])).has("error"), "one fight at a time")
	check(h.st["full"] == CrewHunt.STRONG * 3.0, "as strong as the crew is big")
	h.struck("anna-key", "perfect")
	h.struck("anna-key", "perfect")
	check(h.st["chain"] == 1, "one captain alone does not grow the chain")
	h.struck("ben-key", "perfect")
	check(h.st["chain"] == 2 and h.st["last"]["off"] == 3.0 * 1.25, "a crewmate's perfect does, and hits harder")
	h.struck("cal-key", "catch")
	check(h.st["chain"] == 2 and h.st["last"]["off"] == 1.0, "a catch holds it")
	h.struck("cal-key", "miss")
	check(h.st["chain"] == 0, "a miss breaks it")
	h.struck("dee-key", "perfect")
	h.struck("anna-key", "nonsense")
	check(h.st["last"]["key"] == "cal-key", "nobody else's strikes count")
	finish_part()
	check(h.st["part"] == 1, "the second part")
	h._dark_at = 0
	h.tick()
	for i: int in 4:
		h._dark_at = 0
		h.tick()
	var dark: Array = Js.list(h.st["rows"]).filter(func(r: Dictionary) -> bool: return r["dark"]).map(func(r: Dictionary) -> String: return r["key"])
	check(dark.size() == 2, "never every captain in the dark (%d)" % dark.size())
	h.struck(dark[0], "perfect")
	check(not h._f["in"][dark[1]]["dark"] and h._f["in"][dark[0]]["dark"], "a perfect lights a crewmate's dial, not one's own")
	# All together, and one short.
	h._f["left"] = 0.5
	h.struck("anna-key", "catch")
	h.struck("anna-key", "perfect")
	h.struck("ben-key", "perfect")
	h._pull_end = 0
	h.tick()
	check(not h.st["pull"] and absf(float(h.st["left"]) - float(h.st["full"]) * CrewHunt.TAKEN_BACK) < 0.01, "one short, and it takes some back")
	# Gone while the rest wait on them.
	h._f["left"] = 0.5
	h.struck("anna-key", "catch")
	h.struck("anna-key", "perfect")
	h.struck("ben-key", "perfect")
	h.drop("cal-key")
	check(h.st["part"] == 2 and h.st["full"] == CrewHunt.STRONG * 2.0, "Cal gone, the other two fight on, and it is no stronger than they are")
	var xp0: float = Js.num(a.profile()["fishing_xp"])
	var coin0: float = Js.num(a.profile().get("doubloons"))
	var cal0: float = Js.num(cal.profile()["fishing_xp"])
	finish_part()
	check(h.phase() == "won" and h._f.is_empty() and h.st["won"]["first"], "landed, the crew's first")
	check(Js.num(a.profile()["fishing_xp"]) > xp0 and Js.num(cal.profile()["fishing_xp"]) == cal0, "it pays those who held on (%s XP)" % (Js.num(a.profile()["fishing_xp"]) - xp0))
	check(Js.num(a.profile()["doubloons"]) == coin0 + 2.0 * CrewHunt.COIN and Js.num(b.profile()["doubloons"]) == Js.num(a.profile()["doubloons"]), "both shares in the crew's purse")
	check(Js.num(Js.obj(Js.obj(cal.save["charter"]).get("crewFish")).get("landed")) == 1.0, "and the whole crew has the record")
	# Lost: the clock, and a crew under two.
	await go(["anna-key", "ben-key"])
	h._clock_end = 0
	h.tick()
	check(h.phase() == "lost" and Js.num(a.profile()["doubloons"]) == coin0 + 2.0 * CrewHunt.COIN, "the clock runs out, and it pays nothing")
	await go(["anna-key", "ben-key"])
	await c.run(b, "crewHunt", ["leave"])
	check(h.phase() == "lost" and h._f.is_empty(), "one captain cannot hold it")

	# ── Played out by the numbers ──
	seed(7)
	for s: Session in [a, b, cal]:
		s.store.set_bait_count(s.uid, "worm", 999.0)
	for crew: Array in [["anna-key", "ben-key"], ["anna-key", "ben-key", "cal-key"]]:
		for skill: Array in [["new", 0.22, 0.45], ["steady", 0.4, 0.4], ["sharp", 0.62, 0.3]]:
			var won: int = 0
			var secs: float = 0.0
			for run: int in 20:
				await go(crew)
				var due: Dictionary = {}
				for k: String in crew:
					due[k] = randf_range(1.0, 3.0)
				var t: float = 0.0
				while not h._f.is_empty():
					t += 0.25
					h.ahead += 250
					for k: String in crew:
						if h._f.is_empty() or t < float(due[k]) or (h._f["pull"] and h._f["in"][k]["pulled"]):
							continue
						var p: float = float(skill[1]) * (0.5 if h._f["in"][k]["dark"] else 1.0)
						var x: float = randf()
						var res: String = "perfect" if x < p else "catch" if x < p + float(skill[2]) else "miss"
						due[k] = t + randf_range(1.6, 3.4) + (1.4 if res == "miss" else 0.7)
						h.struck(k, res)
					if not h._f.is_empty():
						h.tick()
				if h.phase() == "won":
					won += 1
					secs += t
			print("  %d captains, %s: landed %d of 20, in %s" % [crew.size(), skill[0], won, CrewHunt.clock(secs / maxf(1.0, won))])
			check(won >= 10 if skill[0] == "steady" else true, "a steady crew lands it more often than not")
	c.close()
	print("  crew hunt check: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(0 if bad == 0 else 1)
