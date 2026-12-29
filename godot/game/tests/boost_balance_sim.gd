extends "res://tests/raid_balance_sim.gd"
## What a boost from home does to a raid (core/home_boosts.gd): a captain for
## whom it is an even fight (STRONG as in raid_balance_sim; STACK, a multiplier
## on every shot, for a late captain's stacked guns), with no boost, more hull, damage on everything
## (pct) and damage from the plain guns alone (flat). Not a pass/fail check.
##
##   godot --headless --path godot/game -s tests/boost_balance_sim.gd -- the_throne --runs=150

var hull: float = 0.0
var pct: float = 0.0
var flat: float = 0.0
var stack: float = 1.0
## The hull that makes this raid an even fight without a boost.
var fit: float = 1.0


func _build(rid: String, i: int) -> Dictionary:
	var s: Dictionary = super(rid, i)
	s["max"] = float(Js.round(float(s["max"]) * fit * (1.0 + hull)))
	s["hp"] = s["max"]
	s["dmgMult"] = float(s["dmgMult"]) * (1.0 + pct) * stack
	if flat > 0.0:
		s["boostDmg"] = ceil(float(Battle.shot_range(float(s["shipMin"]), float(s["power"]))["pmax"]) * flat)
	return s


func _init() -> void:
	var runs: int = 150
	var rid: String = "captain_krust"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.trim_prefix("--runs="))
		else:
			rid = a
	stack = float(OS.get_environment("STACK")) if OS.get_environment("STACK") != "" else 1.0
	strength = float(OS.get_environment("STRONG")) if OS.get_environment("STRONG") != "" else 0.5
	var lo: float = 0.15
	var hi: float = 3.0
	for it: int in 7:
		fit = (lo + hi) / 2.0
		if float(rate(rid, 1, "normal", 40)["w"]) < 0.5:
			lo = fit
		else:
			hi = fit
	var plain: Dictionary = _build(rid, 0)
	print("%s x%.1f (hull %d, best plain hit %d)" % [rid, stack, int(plain["max"]), int(float(Battle.shot_range(float(plain["shipMin"]), float(plain["power"]))["pmax"]) * float(plain["dmgMult"]))])
	for m: Array in [["none", 0, 0, 0], ["hull4", .04, 0, 0], ["hull8", .08, 0, 0], ["hull12", .12, 0, 0], ["hull15", .15, 0, 0], ["pct3", 0, .03, 0], ["pct10", 0, .10, 0], ["flat3", 0, 0, .03], ["flat5", 0, 0, .05], ["flat7", 0, 0, .07]]:
		if OS.get_environment("ONLY") != "" and not OS.get_environment("ONLY").split(",").has(m[0]):
			continue
		hull = m[1]
		pct = m[2]
		flat = m[3]
		var r: Dictionary = rate(rid, 1, "normal", runs)
		print("   %-7s won %3d%%  rounds %.1f%s" % [m[0], int(round(100.0 * float(r["w"]))), float(r["rounds"]), "  (+%d a shot)" % int(_build(rid, 0)["boostDmg"]) if flat > 0.0 else ""])
	quit()
