class_name Sightings
extends RefCounted
## WHAT PASSES BY (Kong, 2026-12-26: big sea life, "Ok"). The animals of the
## open sea and the shadow in the Ancient Deep: which there are, where and when
## each is about, and what a captain has seen (the profile's "sightings").
##
## A PASSING is rolled from the clock and the stretch of water alone, as the
## weather is, so every crewmate sees the same whale in the same place. The
## chart is cut into CELL squares and time into SLOT_S; each square may have one
## passing a slot, along a slow curve that keeps to its water and off the land.
##
## Looks only: seeing one pays nothing and moves no odds. game/sea_beasts.gd
## draws them; the Log's Sightings page (game/almanac.gd) keeps them.

const CELL: float = 3600.0
const SLOT_S: float = 120.0
## The chance a square has one, a slot, by water: about one on the screen every
## half hour in each (Kong, 2026-12-27: "rare. Like Easter eggs"). The Shallows
## are tight with land, so most rolls there come to nothing and it needs more.
const CHANCE: Dictionary = { "shallows": 0.15, "open_waters": 0.032, "deep": 0.023, "abyss": 0.02, "ancient_deep": 0.032 }

## time: day, night or any. n: least and most together. speed px/s, dur s,
## w: weight among the others that could be there, r: the room it needs.
const LIST: Array = [
	{ "id": "turtle", "name": "Sea Turtle", "art": "sea/life/turtle.png", "waters": ["shallows"], "time": "day", "when": "The Shallows, by day",
		"line": "Older than most ships, and in no hurry to pass you.", "n": [1, 2], "speed": 26.0, "dur": 110.0, "w": 3.0, "r": 90.0 },
	{ "id": "dolphins", "name": "Dolphins", "art": "sea/life/dolphin.png", "waters": ["shallows", "open_waters"], "time": "day", "when": "The Shallows and Open Waters, by day",
		"line": "They will race any hull that is moving. They have never lost, and they are good about it.", "n": [4, 6], "speed": 110.0, "dur": 80.0, "w": 8.0, "r": 140.0 },
	{ "id": "rays", "name": "A Fever of Rays", "art": "sea/life/ray.png", "waters": ["open_waters", "deep"], "time": "any", "when": "Open Waters and the Deep, day or night",
		"line": "A fever is the proper word for a lot of them. They fly, only lower down.", "n": [6, 9], "speed": 48.0, "dur": 95.0, "w": 1.5, "r": 200.0 },
	{ "id": "humpback", "name": "Humpback Whale", "art": "sea/life/humpback.png", "waters": ["open_waters", "deep"], "time": "day", "when": "Open Waters and the Deep, by day",
		"line": "First the breath, then the back, then the tail. Then the sea is very quiet.", "n": [1, 2], "speed": 40.0, "dur": 104.0, "w": 3.0, "r": 280.0 },
	{ "id": "orcas", "name": "Orcas", "art": "sea/life/orca.png", "waters": ["deep"], "time": "day", "when": "The Deep, by day",
		"line": "They travel as a family. If you are being looked at, all of them are looking.", "n": [3, 5], "speed": 88.0, "dur": 85.0, "w": 2.5, "r": 200.0 },
	{ "id": "jellies", "name": "Moon Jellies", "art": "sea/life/jelly.png", "waters": ["deep", "abyss"], "time": "night", "when": "The Deep and the Abyss, by night",
		"line": "On dark nights they come up by the dozen and light the water from underneath.", "n": [12, 17], "speed": 5.0, "dur": 112.0, "w": 5.0, "r": 340.0 },
	{ "id": "blue", "name": "Blue Whale", "art": "sea/life/blue.png", "waters": ["abyss"], "time": "any", "when": "The Abyss, day or night",
		"line": "It goes by underneath you, and it takes a while to finish.", "n": [1, 1], "speed": 42.0, "dur": 104.0, "w": 2.5, "r": 420.0 },
	{ "id": "shadow", "name": "A Shadow Below", "art": "sea/life/mosasaur.png", "waters": ["ancient_deep"], "time": "any", "when": "The Ancient Deep, day or night",
		"line": "The gulls knew first. Whatever it was, it did not look up.", "n": [1, 1], "speed": 86.0, "dur": 60.0, "w": 1.0, "r": 700.0 },
]

static var _rolled: Dictionary = {}
## Passings put in by hand (the checks and tests/shot.gd).
static var forced: Array = []


static func def(id: String) -> Dictionary:
	for k: Dictionary in LIST:
		if k["id"] == id:
			return k
	return {}


static func _u(k: int, cell: int, n: int) -> float:
	return Weather._unit(Weather._hash(Weather._hash(k, cell), n))


## The passing in this square and slot, or {}: { key, id, t0 (ms), dur, at,
## dir, ph, n, seed }.
static func _roll(cx: int, cy: int, k: int, off: float) -> Dictionary:
	var key: String = "%d,%d,%d" % [cx, cy, k]
	if _rolled.has(key):
		return _rolled[key]
	if _rolled.size() > 800:
		_rolled.clear()
	var out: Dictionary = {}
	_rolled[key] = out
	var cell: int = (cx + 64) * 128 + cy + 64
	var at: Vector2 = Vector2(cx + 0.1 + 0.8 * _u(k, cell, 1), cy + 0.1 + 0.8 * _u(k, cell, 2)) * CELL
	var water: String = str(Chart.water_at(at).get("id", ""))
	if water == "" or _u(k, cell, 0) >= float(CHANCE.get(water, 0.0)):
		return out
	var start: float = k * SLOT_S * 1000.0 - off
	var night: bool = float(SeaClock.at(start + SLOT_S * 500.0)["darkness"]) > 0.5
	var could: Array = LIST.filter(func(d: Dictionary) -> bool:
		return water in d["waters"] and (d["time"] == "any" or (d["time"] == "night") == night))
	var sum: float = 0.0
	for d: Dictionary in could:
		sum += float(d["w"])
	var pick: float = _u(k, cell, 3) * sum
	for d: Dictionary in could:
		pick -= float(d["w"])
		if pick < 0.0:
			var e: Dictionary = { "key": key, "id": d["id"], "t0": start + _u(k, cell, 4) * (SLOT_S - float(d["dur"])) * 1000.0,
				"dur": float(d["dur"]), "at": at, "dir": 0.0, "ph": _u(k, cell, 6) * TAU,
				"n": int(d["n"][0]) + int(_u(k, cell, 7) * (int(d["n"][1]) - int(d["n"][0]) + 1)), "seed": Weather._hash(k, cell) & 0xFFFF }
			# A few ways it might be going, till one keeps to its water.
			for i: int in 8:
				e["dir"] = _u(k, cell, 20 + i) * TAU
				if _clear(e, d):
					out.merge(e)
					break
			break
	return out


## It keeps to its own water, and off the land, the whole way.
static func _clear(e: Dictionary, d: Dictionary) -> bool:
	for i: int in 9:
		var p: Vector2 = pos(e, float(e["dur"]) * i / 8.0)
		if p.y < 700.0 or not (str(Chart.water_at(p).get("id", "")) in d["waters"]):
			return false
		for land: Dictionary in Chart.ports() + (Rules.data()["isles"] as Array):
			if p.distance_to(Vector2(float(land["x"]), float(land["y"]))) < float(land["r"]) * Chart.SHORE + float(d["r"]) + 60.0:
				return false
	return true


## Where it is, s seconds into its passing.
static func pos(e: Dictionary, s: float) -> Vector2:
	var way: Vector2 = Vector2.from_angle(float(e["dir"]))
	# (at is the middle of its road.)
	var go: float = float(def(e["id"])["speed"]) * (s - float(e["dur"]) / 2.0)
	return (e["at"] as Vector2) + way * go + way.orthogonal() * (sin(go / 620.0 + float(e["ph"])) - sin(float(e["ph"]))) * 90.0


static func heading(e: Dictionary, s: float) -> float:
	return (pos(e, s + 0.5) - pos(e, s - 0.5)).angle()


## Every passing going on now that comes within reach of a point.
static func near(at: Vector2, now: float, reach: float = 2600.0) -> Array:
	var out: Array = []
	for e: Dictionary in forced:
		if now >= float(e["t0"]) and now < float(e["t0"]) + float(e["dur"]) * 1000.0:
			out.append(e)
	var c0: Vector2i = Vector2i((at / CELL).floor())
	for dx: int in range(-3, 4):
		for dy: int in range(-3, 4):
			var cx: int = c0.x + dx
			var cy: int = c0.y + dy
			# Each square's slots start at their own moment.
			var off: float = _u(7, (cx + 64) * 128 + cy + 64, 11) * SLOT_S * 1000.0
			var e: Dictionary = _roll(cx, cy, int(floor((now + off) / (SLOT_S * 1000.0))), off)
			if e.is_empty() or now < float(e["t0"]) or now >= float(e["t0"]) + float(e["dur"]) * 1000.0:
				continue
			if pos(e, (now - float(e["t0"])) / 1000.0).distance_to(at) < reach:
				out.append(e)
	return out


## The captain has seen one: { ok, first }.
static func see(db: CaptainStore, uid: String, id: String) -> Dictionary:
	if def(id).is_empty():
		return { "error": "No such thing in the sea" }
	var seen: Dictionary = Js.obj(db.me(uid).get("sightings")).duplicate(true)
	var had: Dictionary = Js.obj(seen.get(id))
	var now: String = Js.iso(Clock.now_ms())
	seen[id] = { "n": Js.num(had.get("n")) + 1.0, "first": Js.nz(had.get("first"), now), "last": now }
	db.update_profile(uid, { "sightings": seen })
	return { "ok": true, "first": had.is_empty() }
