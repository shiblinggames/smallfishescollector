class_name Finds
extends RefCounted
## THINGS TO FIND AT SEA (Kong, 2026-12-27: "not pay out but just be
## interesting things you can find...random stories or notes"): a rowboat with
## a letter in it, somebody on a raft, lanterns, wrecks, a door.
##
## NOTHING HERE PAYS, ever. What there is and what it says is port_rules
## "seaFinds"; this rolls where each one floats, from the clock and the square
## of sea (as core/sightings.gd does, so a crew sees the same ones), and keeps
## how far into each story a captain has read: the profile's "finds",
## { kind: { "read": [ISO time per part, or null], "last": key, "part": n } }.
## game/sea_finds.gd draws them (FindNode) and the Log's Stories page keeps
## them (game/almanac.gd).

## Wide squares: the screen shows some 3,500 of sea across, and one of these
## is rare, an Easter egg (Kong, 2026-12-27).
const CELL: float = 6400.0
const SLOT_S: float = 600.0
## By water, so it is as rare in each: about one on the screen every 40 minutes.
const CHANCE: Dictionary = { "shallows": 0.35, "open_waters": 0.16, "deep": 0.11, "abyss": 0.08, "ancient_deep": 0.05 }
const REACH: float = 210.0
## Clear of the harbor's own water, and of any land.
const NORTH: float = 2100.0
const LAND_GAP: float = 300.0

static var _rolled: Dictionary = {}
## Put in by hand (the checks and tests/shot.gd).
static var forced: Array = []


static func list() -> Array:
	return Js.list(Rules.data().get("seaFinds"))


static func def(id: String) -> Dictionary:
	for k: Dictionary in list():
		if k["id"] == id:
			return k
	return {}


static func parts_total() -> int:
	var n: int = 0
	for k: Dictionary in list():
		n += (k["parts"] as Array).size()
	return n


static func _cell(cx: int, cy: int) -> int:
	return (cx + 64) * 128 + cy + 64


static func _off(cell: int) -> float:
	return Sightings._u(13, cell, 41) * SLOT_S * 1000.0


## What floats in this square this slot, or {}: { key, id, at, t0, dur, seed, water }.
static func _roll(cx: int, cy: int, k: int) -> Dictionary:
	var key: String = "%d,%d,%d" % [cx, cy, k]
	if _rolled.has(key):
		return _rolled[key]
	if _rolled.size() > 600:
		_rolled.clear()
	var out: Dictionary = {}
	_rolled[key] = out
	var c: int = _cell(cx, cy)
	var start: float = k * SLOT_S * 1000.0 - _off(c)
	var night: bool = float(SeaClock.at(start + SLOT_S * 500.0)["darkness"]) > 0.5
	# A few places in the square, till one is open water.
	for i: int in 6:
		var at: Vector2 = Vector2(cx + 0.08 + 0.84 * Sightings._u(k, c, 50 + i), cy + 0.08 + 0.84 * Sightings._u(k, c, 60 + i)) * CELL
		var water: String = str(Chart.water_at(at).get("id", ""))
		if water == "" or not _clear(at):
			continue
		if Sightings._u(k, c, 31) >= float(CHANCE.get(water, 0.0)):
			break
		var could: Array = list().filter(func(d: Dictionary) -> bool:
			return water in d["waters"] and (d["time"] == "any" or (d["time"] == "night") == night))
		var sum: float = 0.0
		for d: Dictionary in could:
			sum += float(d["w"])
		var pick: float = Sightings._u(k, c, 33) * sum
		for d: Dictionary in could:
			pick -= float(d["w"])
			if pick < 0.0:
				out.merge({ "key": key, "id": d["id"], "at": at, "t0": start, "dur": SLOT_S, "seed": Weather._hash(k, c) & 0xFFFF, "water": water })
				break
		break
	return out


static func _clear(at: Vector2) -> bool:
	if at.y < NORTH:
		return false
	for land: Dictionary in Chart.ports() + (Rules.data()["isles"] as Array):
		if at.distance_to(Vector2(float(land["x"]), float(land["y"]))) < float(land["r"]) + LAND_GAP:
			return false
	# Nor on top of anyone moored out there.
	for m: Dictionary in Js.list(Js.obj(Rules.data().get("regulars")).get("moorings")):
		if at.distance_to(Vector2(float(m["x"]), float(m["y"]))) < 700.0:
			return false
	return true


## Every one afloat within reach of a point.
static func near(at: Vector2, now: float, reach: float = 4000.0) -> Array:
	var out: Array = forced.duplicate()
	var c0: Vector2i = Vector2i((at / CELL).floor())
	for dx: int in range(-1, 2):
		for dy: int in range(-1, 2):
			var cx: int = c0.x + dx
			var cy: int = c0.y + dy
			var e: Dictionary = _roll(cx, cy, int(floor((now + _off(_cell(cx, cy))) / (SLOT_S * 1000.0))))
			if not e.is_empty() and (e["at"] as Vector2).distance_to(at) < reach:
				out.append(e)
	return out


## The one a key names, if it is out there now (or only just gone).
static func from_key(key: String, now: float) -> Dictionary:
	for e: Dictionary in forced:
		if e["key"] == key:
			return e
	var p: PackedStringArray = key.split(",")
	if p.size() != 3 or not p[0].is_valid_int() or not p[1].is_valid_int() or not p[2].is_valid_int():
		return {}
	var cx: int = p[0].to_int()
	var cy: int = p[1].to_int()
	if absi(cx) > 60 or absi(cy) > 60:
		return {}
	var k: int = int(floor((now + _off(_cell(cx, cy))) / (SLOT_S * 1000.0)))
	return _roll(cx, cy, p[2].to_int()) if p[2].to_int() in [k, k - 1] else {}


static func state(profile: Dictionary, id: String) -> Dictionary:
	return Js.obj(Js.obj(profile.get("finds")).get(id))


## When part i was first read (ISO), or null.
static func read_at(profile: Dictionary, id: String, i: int) -> Variant:
	var r: Array = Js.list(state(profile, id).get("read"))
	return r[i] if i < r.size() else null


static func count(profile: Dictionary, id: String = "") -> int:
	var n: int = 0
	for k: Dictionary in list():
		if id == "" or k["id"] == id:
			for i: int in (k["parts"] as Array).size():
				n += 1 if read_at(profile, k["id"], i) != null else 0
	return n


## Which part this one holds for this captain: the one it already gave them,
## else the next not yet read that belongs in this water, else an old one.
static func part_for(profile: Dictionary, e: Dictionary) -> int:
	var s: Dictionary = state(profile, e["id"])
	var parts: Array = def(e["id"])["parts"]
	if s.get("last") == e["key"]:
		return clampi(int(Js.num(s.get("part"))), 0, parts.size() - 1)
	var here: Array[int] = []
	for i: int in parts.size():
		if not (parts[i] as Dictionary).has("waters") or e["water"] in parts[i]["waters"]:
			if read_at(profile, e["id"], i) == null:
				return i
			here.append(i)
	return here[int(e["seed"]) % here.size()] if not here.is_empty() else 0


## Read what is in it: { ok, id, part, first }.
static func open(db: CaptainStore, uid: String, key: String) -> Dictionary:
	var e: Dictionary = from_key(key, Clock.now_ms())
	if e.is_empty():
		return { "ok": false, "error": "It has drifted off." }
	var p: Dictionary = db.me(uid)
	var id: String = e["id"]
	var i: int = part_for(p, e)
	var first: bool = read_at(p, id, i) == null
	var all: Dictionary = Js.obj(p.get("finds")).duplicate(true)
	var s: Dictionary = Js.obj(all.get(id))
	var read: Array = Js.list(s.get("read")).duplicate()
	while read.size() <= i:
		read.append(null)
	if first:
		read[i] = Js.iso(Clock.now_ms())
	all[id] = { "read": read, "last": key, "part": i }
	db.update_profile(uid, { "finds": all })
	return { "ok": true, "id": id, "part": i, "first": first }
