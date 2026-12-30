extends SceneTree
## TWO CAPTAINS' ELEMENTS IN A CO-OP RAID (Godot port): with a crewmate's fire
## on the ship a critical always lands your ice (and every other pair the catch
## knows), a hit that is no critical only by its usual chance, never against
## your own fire, never for a captain alone; a blast or a leap with nobody else
## afloat falls on the ship itself; and what a captain could set off is told.
##
##   godot --headless --path godot/game -s tests/raid_reaction_check.gd

const Coop = preload("res://core/battle_coop.gd")
const Seat = preload("res://core/battle_seat.gd")

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _seat(n: String, items: Array) -> Dictionary:
	return { "uid": n, "key": n, "name": n, "tier": 3.0, "hp": 900.0, "max": 900.0, "speed": 5.0, "shipMin": 20.0, "power": 30.0, "nav": 10.0,
		"fortune": 5.0, "dmgMult": 1.0, "maxCharges": 3.0, "crew": [], "used": [], "items": items, "fx": Battle.item_fx(items) }


func _raid(items: Array) -> Dictionary:
	var seats: Array = []
	for i: int in items.size():
		seats.append(_seat("S%d" % i, items[i]))
	var b: Dictionary = Battle.begin("captain_krust", seats, "coop" if items.size() > 1 else "normal")
	var e: Dictionary = b["foes"][0] if b.has("foes") else b["enemy"]
	b["enemy"] = e
	e["hp"] = 5000.0
	e["max"] = 5000.0
	return b


## How often a hit by seat 1 leaves `kind`'s event, of 200.
func _rate(b: Dictionary, crit: bool, kind: String, lay: Callable) -> int:
	var n: int = 0
	for k: int in 200:
		var e: Dictionary = b["enemy"]
		e["statuses"] = {}
		e["burn"] = {}
		e["freeze"] = 0.0
		e["frozenNow"] = false
		e["elBy"] = {}
		lay.call(e)
		var ev: Array = []
		Seat._on_hit(b, 1, 100.0, crit, ev)
		if ev.any(func(x: Dictionary) -> bool: return x["t"] == kind):
			n += 1
	return n


func _init() -> void:
	Dice.install(Dice.Mulberry32.new(7))
	var fire: Array = ["incendiary_cannonball"]
	var ice: Array = ["frozen_cannonball"]
	var rack: Array = ["chain_shot"]
	var b: Dictionary = _raid([fire, ice])
	var burning: Callable = func(by: int) -> Callable:
		return func(e: Dictionary) -> void:
			e["burn"] = { "turns": 2.0, "dmg": 10.0, "by": float(by) }
			Coop._el(b, e, "fire", by)
	check(_rate(b, true, "eIced", burning.call(0)) == 200, "a critical always freezes what a crewmate set burning")
	var soft: int = _rate(b, false, "eIced", burning.call(0))
	check(soft > 10 and soft < 60, "a plain hit keeps its usual chance (%d of 200)" % soft)
	var own: int = _rate(b, true, "eIced", burning.call(1))
	check(own < 60, "your own fire does not count (%d of 200)" % own)
	b = _raid([fire, rack])
	check(_rate(b, true, "rack", burning.call(0)) == 200, "a critical always corrodes what a crewmate set burning")
	b = _raid([ice, fire])
	check(_rate(b, true, "eAblaze", func(e: Dictionary) -> void:
		e["freeze"] = 1.0
		Coop._el(b, e, "ice", 0)) == 200, "a critical always burns what a crewmate froze")
	check(_rate(b, true, "eAblaze", func(_e: Dictionary) -> void: pass) == 200, "a critical with fire aboard always lights the ship")
	check(_rate(_raid([fire, ice]), true, "eIced", func(_e: Dictionary) -> void: pass) < 60, "ice never opens for certain")
	var weak: int = _rate(_raid([rack, ice]), true, "eIced", func(e: Dictionary) -> void:
		Battle.apply_status(e["statuses"], "weaken", 0.2, 2.0))
	check(weak < 60, "ice is never certain on a weakened ship (%d of 200)" % weak)
	# The blow itself, through the same door a shot uses, on a ship alone.
	b = _raid([fire, ice])
	var e1: Dictionary = b["enemy"]
	b["foes"] = [e1]
	burning.call(0).call(e1)
	b["seats"][1]["charges"] = 3.0
	var could: Array = Coop.could_react(b, 1, e1)
	check(not could.is_empty() and could[1] == 0 and could[3] == "powder_keg", "a full rack is told of the powder keg (%s)" % [could])
	var ev: Array = []
	var was: float = float(e1["hp"]) + float(e1["shield"])
	Coop._reactions(b, 1, e1, "volley", 100.0, ev)
	check(ev.size() >= 1 and ev[0]["t"] == "reaction" and was - float(e1["hp"]) - float(e1["shield"]) == 40.0, "a keg with nobody near blows on the ship itself")
	b["turn"] = float(b["turn"]) + 1.0
	burning.call(0).call(e1)
	b["seats"][1]["charges"] = 1.0
	check(str(Coop.could_react(b, 1, e1)[3]) == "fog_bank", "ice aboard is told of the fire")
	Battle.apply_status(e1["statuses"], "corrode", 0.3, 2.0)
	Coop._el(b, e1, "corrode", 1)
	ev = []
	Coop._reactions(b, 1, e1, "fire", 100.0, ev)
	check(ev[0]["id"] == "greek_fire" and float(e1["burn"]["turns"]) == 4.0, "greek fire with nowhere to go burns two turns longer")
	# A captain alone: nothing is written, nothing told.
	var solo: Dictionary = _raid([fire + ice])
	Coop._el(solo, solo["enemy"], "fire", 0)
	check(not (solo["enemy"] as Dictionary).has("elBy") and Coop.could_react(solo, 0, solo["enemy"]).is_empty(), "alone, there is none of this")
	print("  raid reactions: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(1 if bad else 0)
