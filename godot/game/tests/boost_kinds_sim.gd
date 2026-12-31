extends "res://tests/raid_coop_tuner.gd"
## WHAT EACH BOOST FROM HOME IS WORTH (core/home_boosts.gd, 2026-12-31), with the
## captains the story really brings to a raid (raid_coop_tuner): one alone for whom
## it is a close raid (WANT of 100 won with no boost), then the same raids with
## each boost at its weakest and strongest, and the sets a captain could take.
## A captain at the_throne or later sails a Man-o-War with the Nuke and fires it when loaded. Not a pass/fail
## check.
##
##   godot --headless --path godot/game -s tests/boost_kinds_sim.gd -- the_throne [captains tier] [--runs=150]
##   ONLY=none,powder25 for some of them; WANT=50.

var give: Dictionary = {}


func _build(rid: String, i: int) -> Dictionary:
	var s: Dictionary = super(rid, i)
	if int(s["tier"]) >= int(Armory.aug()["tier"]):
		s["mega"] = Armory.augment("nuke")
		s["maxCharges"] = maxf(float(s["maxCharges"]), float(Armory.aug()["megaCost"]))
	for k: String in give:
		var n: float = give[k]
		match k:
			"hull":
				s["max"] = float(Js.round(float(s["max"]) * (1.0 + n)))
				s["hp"] = s["max"]
			"guns":
				s["boostDmg"] = ceil(float(Battle.shot_range(float(s["shipMin"]), float(s["power"]))["pmax"]) * n)
			"powder":
				s["boostMega"] = n
			"harpoon":
				s["boostBoss"] = n
			"match":
				s["boostLoaded"] = n
			"tar":
				s["repairMult"] = float(s["repairMult"]) * (1.0 + n)
			"flags":
				s["boostXfire"] = n
			"mixed":
				s["boostReact"] = n
	return s


func _plan(b: Dictionary, si: int, answered: Array, healed: Array) -> Dictionary:
	var p: Dictionary = super(b, si, answered, healed)
	# A captain with the big gun saves up for it, except when a ship is nearly gone.
	var s: Dictionary = b["seats"][si]
	# (In a line they fire volleys, which is what sets a combo off.)
	if (b["seats"] as Array).size() == 1 and not Js.obj(s.get("mega")).is_empty() and p["action"] in ["fire", "volley", "reload"]:
		var foe: Dictionary = Battle.foes(b)[int(p["target"])]
		var lg: Dictionary = Battle.legal(b, s)
		if lg["mega"]:
			p["action"] = "mega"
		elif float(foe["hp"]) > float(foe["max"]) * 0.4 and lg["reload"]:
			p["action"] = "reload"
	return p


func _init() -> void:
	var a: PackedStringArray = []
	var runs: int = 150
	for x: String in OS.get_cmdline_user_args():
		if x.begins_with("--runs="):
			runs = int(x.trim_prefix("--runs="))
		else:
			a.append(x)
	var rid: String = a[0]
	var n: int = int(a[1]) if a.size() > 1 else 1
	var tier: String = a[2] if a.size() > 2 else "normal"
	elements = n > 1
	# SKILL=2: a practised hand, who lands the critical a third of the time.
	skill = int(OS.get_environment("SKILL")) if OS.get_environment("SKILL") != "" else 1
	var want: float = (float(OS.get_environment("WANT")) if OS.get_environment("WANT") != "" else 50.0) / 100.0
	var lo: float = 0.4
	var hi: float = 2.6
	# EDGE: the captain already found (parts run side by side); FIND: only find them.
	var known: String = OS.get_environment("EDGE")
	for it: int in 0 if known != "" else 7:
		edge = (lo + hi) / 2.0
		if float(measure(rid, n, tier, 50, 1000)["w"]) >= want:
			hi = edge
		else:
			lo = edge
	edge = float(known) if known != "" else snappedf((lo + hi) / 2.0, 0.01)
	if OS.get_environment("FIND") != "":
		var one: Dictionary = _build(rid, 0)
		print("E %s %d %s %.2f hull %d tier %d mega %s" % [rid, n, tier, edge, int(one["max"]), int(one["tier"]), one["mega"].get("id", "none")])
		quit()
		return
	var each: Array = [["none", {}], ["hull8", { "hull": .08 }], ["hull12", { "hull": .12 }], ["guns3", { "guns": .03 }], ["guns7", { "guns": .07 }],
		["match", { "match": 1.0 }], ["tar30", { "tar": .3 }], ["tar40", { "tar": .4 }], ["tar50", { "tar": .5 }], ["tar80", { "tar": .8 }], ["harpoon8", { "harpoon": .08 }], ["harpoon10", { "harpoon": .10 }], ["harpoon12", { "harpoon": .12 }], ["harpoon16", { "harpoon": .16 }]]
	if n == 1:
		each += [["powder12", { "powder": .12 }], ["powder20", { "powder": .2 }], ["hull+powder20", { "hull": .12, "powder": .2 }], ["tar50+boss16", { "tar": .5, "harpoon": .16 }], ["powder15", { "powder": .15 }], ["powder25", { "powder": .25 }], ["hull+guns", { "hull": .12, "guns": .07 }], ["hull+boss", { "hull": .12, "harpoon": .12 }], ["tar+boss", { "tar": .8, "harpoon": .12 }], ["hull+powder", { "hull": .12, "powder": .25 }]]
	else:
		each = [["none", {}], ["hull12", { "hull": .12 }], ["harpoon12", { "harpoon": .12 }], ["flags30", { "flags": .3 }], ["flags50", { "flags": .5 }], ["flags1", { "flags": .01 }], ["flags15", { "flags": .15 }], ["flags25", { "flags": .25 }], ["flags100", { "flags": 1.0 }], ["flags150", { "flags": 1.5 }], ["mixed30", { "mixed": .3 }], ["mixed50", { "mixed": .5 }], ["mixed100", { "mixed": 1.0 }], ["mixed150", { "mixed": 1.5 }], ["hull+boss+flags", { "hull": .12, "harpoon": .16, "flags": .15 }]]
	# Any other set as it is written: ONLY=hull.10+harpoon.13+flags.10
	for w: String in OS.get_environment("ONLY").split(",", false):
		if w.contains("."):
			var of: Dictionary = {}
			for bit: String in w.split("+"):
				of[bit.get_slice(".", 0)] = float("0." + bit.get_slice(".", 1))
			each.append([w, of])
	for e: Array in each:
		if OS.get_environment("ONLY") != "" and not OS.get_environment("ONLY").split(",").has(e[0]):
			continue
		give = e[1]
		reacted = {}
		var m: Dictionary = measure(rid, n, tier, runs, 50000)
		print("K %s %d %s x%.2f %-16s won %3d%%  rounds %.0f%s" % [rid, n, tier, edge, e[0], int(round(100.0 * float(m["w"]))), m["rounds"], "" if n == 1 else "  combos %s" % [reacted]])
	quit()
