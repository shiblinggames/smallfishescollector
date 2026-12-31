extends RefCounted
## HOW THE STORY'S TEST CAPTAIN FIGHTS (tests/story_run.gd): the co-op tuner's
## average player (tests/raid_coop_tuner.gd _plan and raid_balance_sim's under
## it, copied, since those two are programs of their own). They learn an
## enemy's pattern by facing it, keep a hand for a boss who asks, and mend in
## a lull. `skill` 0 to 2 is how well they aim and read.

const FLAGS: Dictionary = {
	"mender": ["heal"], "abyssal_tide": ["heal", "shield", "brace"], "snare": ["snare"], "anchor": ["brace"],
	"leviathan": ["burst", "snare"], "blitz": ["burst", "snare"], "foresight": ["brace", "shield", "snare", "heal", "burst"],
	"vengeance": ["brace", "shield"], "requiem": ["snare", "burst"],
}
const SUPPORT: Array = ["mender", "abyssal_tide", "anchor", "vengeance"]
const ATTACK: Array = ["sharpshot", "navigator", "leviathan", "blitz", "requiem", "snare"]
const AIM: Array = [[0.10, 0.50, 0.25], [0.18, 0.54, 0.18], [0.35, 0.50, 0.12]]
const READS: Array = [0.4, 0.5, 0.6]
const READ_MOST: float = 0.95

var skill: int = 1
var green: bool = false
var crit_at: float = 0.10
## What they have learned of each enemy, kept from raid to raid.
var seen: Dictionary = {}


func _fair(b: Dictionary, si: int, answered: Array, healed: Array) -> Dictionary:
	var s: Dictionary = b["seats"][si]
	var lg: Dictionary = Battle.legal(b, s)
	var fs: Array = Battle.foes(b)
	var t: int = 0
	if fs.size() > 1:
		t = -1
		for j: int in fs.size():
			if Battle.foe_up(fs[j]) and (t < 0 or float(fs[j]["hp"]) < float(fs[t]["hp"])):
				t = j
		t = maxi(0, t)
	var keep: Dictionary = b["enemy"]
	if fs.size() > 1:
		b["enemy"] = fs[t]
	var r: float = Dice.next()
	var aim: String = "critical" if r < crit_at else ("hit" if r < 0.60 else ("graze" if r < 0.85 else "miss"))
	var nxt: String = Battle.predict(b, 1)[0]
	b["enemy"] = keep
	var act: String = "reload"
	if nxt == "dodge":
		act = "reload" if lg["reload"] else "fire"
	elif (nxt == "volley" or (nxt == "fire" and float(s["hp"]) < float(s["max"]) * 0.35)) and lg["dodge"]:
		act = "dodge"
	elif lg["volley"]:
		act = "volley"
	elif lg["fire"]:
		act = "fire"
	var plan: Dictionary = { "action": act, "aim": aim, "target": t }
	# A boss's check: the first captain who can, answers it.
	var ck: Dictionary = Js.obj(Js.obj(b.get("enemy")).get("check"))
	if not ck.is_empty() and answered.is_empty():
		var resp: Array = Js.list(Js.obj(ck.get("def")).get("responses"))
		for c: Dictionary in s["crew"]:
			if Battle.ability_ok(b, s, c["id"]) == "" and (FLAGS.get(c["cls"], []) as Array).any(func(f: String) -> bool: return resp.has(f)):
				plan["ability"] = { "crew": c["id"], "target": si }
				answered.append(si)
				return plan
	# The lowest ship in the line, under half: healed or shielded by one captain.
	var low: int = -1
	for i: int in (b["seats"] as Array).size():
		var x: Dictionary = b["seats"][i]
		if Battle.alive(b).has(x) and float(x["hp"]) < float(x["max"]) * 0.5 and (low < 0 or float(x["hp"]) / float(x["max"]) < float(b["seats"][low]["hp"]) / float(b["seats"][low]["max"])):
			low = i
	if low >= 0 and not healed.has(low):
		for c2: Dictionary in s["crew"]:
			if SUPPORT.has(c2["cls"]) and Battle.ability_ok(b, s, c2["id"]) == "":
				plan["ability"] = { "crew": c2["id"], "target": low }
				healed.append(low)
				break
	return plan


func plan(b: Dictionary, si: int, answered: Array, healed: Array) -> Dictionary:
	var plan: Dictionary = _fair(b, si, answered, healed)
	var s: Dictionary = b["seats"][si]
	var boss: bool = Js.obj(b["enemy"]).get("boss", false)
	var r: float = Dice.next()
	var c0: float = AIM[skill][0]
	var c1: float = c0 + float(AIM[skill][1])
	plan["aim"] = "critical" if r < c0 else ("hit" if r < c1 else ("graze" if r < c1 + float(AIM[skill][2]) else "miss"))
	var two: Array = _next(b, int(plan["target"]))
	var nxt: String = two[0]
	# No dodge twice running: a small shot is taken when a big one is next.
	var save_it: bool = nxt == "fire" and two[1] in ["volley", "ultimate"]
	var foe: Dictionary = Battle.foes(b)[int(plan["target"])]
	var known: String = "%s%d" % [foe["id"], int(foe["phase"])]
	seen[known] = float(seen.get(known, 0.0)) + 1.0 / (b["seats"] as Array).size()
	if Dice.next() < (0.25 if green else minf(READ_MOST, float(READS[skill]) + 0.1 * float(seen[known]))):
		var lg: Dictionary = Battle.legal(b, s)
		if nxt in ["fire", "volley", "ultimate"] and lg["dodge"] and not save_it:
			plan["action"] = "dodge"
		elif nxt == "dodge" and lg["reload"]:
			plan["action"] = "reload"
		elif lg["volley"]:
			plan["action"] = "volley"
		else:
			plan["action"] = "fire" if lg["fire"] else "reload"
	# The kit, once a fight: when the hull has room for most of it, in a lull.
	if Battle.legal(b, s)["repair"] and float(s["max"]) - float(s["hp"]) >= Battle.repair_range(s).y * 0.8 and (plan["action"] == "reload" or (plan["action"] == "fire" and nxt in ["reload", "dodge"] and float(foe["hp"]) < float(foe["max"]) * 0.35)):
		plan["action"] = "repair"
	# A raid whose boss asks for hands: they are kept for him once no rest is
	# left to bring them back (a boss's check costs up to three quarters of a hull).
	var asks: bool = JSON.stringify(Battle.raid_def(str(b["raidId"]))["enemies"]).contains("responses")
	var ck: bool = not Js.obj(b["enemy"].get("check")).is_empty()
	if asks and not ck and (b.get("rested", false) or boss or Js.list(Battle.raid_def(str(b["raidId"])).get("sequence")).size() < 4):
		plan.erase("ability")
	if not asks and not plan.has("ability") and boss and Js.obj(b["enemy"].get("check")).is_empty():
		for c: Dictionary in s["crew"]:
			if ATTACK.has(c["cls"]) and Battle.ability_ok(b, s, c["id"]) == "":
				plan["ability"] = { "crew": c["id"], "target": si }
				break
	if Battle.order_ok(s) == "" and Battle.alive(b).has(s):
		var o: String = str(s["cls"]["order"])
		if o == "field_surgery":
			for i: int in (b["seats"] as Array).size():
				var x: Dictionary = b["seats"][i]
				if Battle.alive(b).has(x) and float(x["hp"]) < float(x["max"]) * 0.45:
					return { "action": "order", "ally": i, "aim": "hit", "target": plan["target"] }.merged({ "ability": plan["ability"] } if plan.has("ability") else {})
		elif boss:
			return { "action": "order", "ally": si, "aim": "hit", "target": plan["target"] }.merged({ "ability": plan["ability"] } if plan.has("ability") else {})
	return plan


## What the target does this round and the next, as one who knows its pattern
## and counts its balls reads it: short of balls for the shot, it reloads first.
func _next(b: Dictionary, t: int) -> Array:
	var keep: Dictionary = b["enemy"]
	var e: Dictionary = Battle.foes(b)[t]
	b["enemy"] = e
	var pat: Array = Battle.predict(b, 4)
	b["enemy"] = keep
	var ch: float = float(e["charges"])
	var need: Dictionary = { "fire": 1.0, "volley": float(Battle.VOLLEY_COST), "ultimate": float(e["mag"]) }
	var out: Array = []
	var i: int = 0
	for k: int in 2:
		var a: String = pat[i]
		if need.has(a) and ch < float(need[a]):
			a = "reload"
		elif a == "reload" and ch >= float(e["mag"]):
			a = "fire"
			i += 1
		else:
			i += 1
		ch = ch + 1.0 if a == "reload" else ch - float(need.get(a, 0.0))
		out.append(a)
	return out
