class_name Chart
extends RefCounted
## THE CHART'S SHAPE, from web/app/(app)/sea/chart.ts (Godot port, stage 1).
##
## The Mainland is the origin and the five fishing waters are bands fanning
## south from it (docs/systems/ocean-hub.md). World units are the web's pixels;
## the plane is squashed by GROUND on screen so it reads as a surface you look
## across, and anything with height is counter-squashed.

const GROUND: float = 0.58
const HOME: Vector2 = Vector2(130, 480)
## Every port's plate, town and berth come from the rules (ports(), exported
## from chart.ts).
## The hull stops HULL short of an island's painted shore (Shore.coast); SHORE x
## r is an island with no picture, and a rough stand-in for one.
const SHORE: float = 0.72
const HULL: float = 55.0
## How near a boat must be to hail someone on the water.
const HAIL_RANGE: float = 260.0
## What the dock prompt says at a port, where it is not "Go ashore at <name>".
const DOCK_LABEL: Dictionary = {
	"gunwharf": "See to your ship at the Gunwharf",
	"charterhouse": "Read the voyage board",
	"trawl_fleet": "Send a trawl out",
}


## Every port on the chart: id, name, blurb, x, y, r, its plate (art, width,
## water, aspect), its buildings (art, x%, y%, scale), and its berth (x, y, r).
static func ports() -> Array:
	return Rules.data()["ports"]


## Every port with land of its own (three stand on the Mainland: "on").
static func lands() -> Array:
	return ports().filter(func(p: Dictionary) -> bool: return not p.has("on"))


static func port(id: String) -> Dictionary:
	for p: Dictionary in ports():
		if p["id"] == id:
			return p
	return {}


## How near a shore she can tie up from: anywhere along it (Kong, 2026-12-30).
const MOOR: float = 380.0


## The port she can tie up at from here, the nearest shore first, or {}.
static func berth_at(at: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = MOOR
	for p: Dictionary in lands():
		var d: float = Shore.gap_within(p, at, MOOR)
		if d < bd:
			bd = d
			best = p
	if best.is_empty():
		return best
	# On a shared island: whose stretch of shore this is, by the nearest quay.
	var id: String = best["id"]
	bd = INF
	for p: Dictionary in ports():
		if p["id"] == id or p.get("on") == id:
			var q: float = at.distance_squared_to(Vector2(float(p["berth"]["x"]), float(p["berth"]["y"])))
			if q < bd:
				bd = q
				best = p
	return best


## A room with a stretch of the port's shore to itself: { door, name } or {}.
static func door_at(p: Dictionary, at: Vector2) -> Dictionary:
	for d: Dictionary in Js.list(p.get("doors")):
		if at.distance_to(Vector2(float(d["x"]), float(d["y"]))) < at.distance_to(Vector2(float(p["berth"]["x"]), float(p["berth"]["y"]))):
			return d
	return {}


static func in_berth(at: Vector2) -> bool:
	return berth_at(at).get("id") == "mainland"


static func dock_label(p: Dictionary) -> String:
	return DOCK_LABEL.get(p["id"], "Go ashore at %s" % p["name"])


## Push a point out of every island's shore (the hull's collision): the ports
## and the fishing isles.
static func off_shore(at: Vector2, clear: float = HULL) -> Dictionary:
	for p: Dictionary in lands() + (Rules.data()["isles"] as Array) + CampaignWater.solid:
		if absf(at.x - float(p["x"])) > float(p["r"]) * 1.6 + clear or absf(at.y - float(p["y"])) > float(p["r"]) * 2.2 + clear:
			continue
		if Shore.inside(p, at, clear):
			return { "at": Shore.nearest(p, at, clear), "hit": true }
	return North.off_stacks(at)


## The buyer out in each water (chart.ts RESIDENTS): where they moor, their
## rate, their line and their look, from the rules.
static func residents() -> Array:
	return Rules.data()["residents"]


## roamR x 0.6: how far a buyer drifts from their mooring, kept clear of the
## band's edges.
static func drift_r(at: Vector2, zone_id: String) -> float:
	for w: Dictionary in WATERS:
		if w["id"] == zone_id:
			var r: float = at.length()
			var slack: float = minf(r - float(w["inner"]), float(w["outer"]) - r)
			return clampf(slack - 180.0, 140.0, 520.0) * 0.6
	return 240.0 * 0.6

## The five waters, inside out. `sea` is the palette: deep, middle, lit.
## (Widened by core/sea_scale.gd when the port's rules load.)
static var WATERS: Array[Dictionary] = [
	{ "id": "shallows", "name": "The Shallows", "blurb": "Calm water, common fish", "inner": 1400.0, "outer": 3800.0, "sea": ["#123b44", "#2a6a70", "#60b9af"] },
	{ "id": "open_waters", "name": "Open Waters", "blurb": "Further out, better catches", "inner": 3800.0, "outer": 6900.0, "sea": ["#0e2937", "#244f64", "#4c8fb4"] },
	{ "id": "deep", "name": "The Deep", "blurb": "Long waits, real weight", "inner": 6900.0, "outer": 10900.0, "sea": ["#0a1e2d", "#183c55", "#3a6b91"] },
	{ "id": "abyss", "name": "The Abyss", "blurb": "Where the dark begins", "inner": 10900.0, "outer": 16000.0, "sea": ["#060f1b", "#10263a", "#254660"] },
	{ "id": "ancient_deep", "name": "The Ancient Deep", "blurb": "Giants, and worse", "inner": 16000.0, "outer": 22600.0, "sea": ["#07101a", "#16202f", "#31363f"] },
]
const OPEN_SEA: Array[String] = ["#0f3547", "#1f5b70", "#56949f"]
## North of the seam: cold and dark, the expedition side's water.
const ANCHORAGE_SEA: Array[String] = ["#0c1a26", "#1d3040", "#4a6070"]
static var LAST_OUTER: float = 22600.0
static var SHELF: Vector2 = Vector2(1400.0, 22600.0)
static var _widened: bool = false


## Push every water's rings out by d (SeaScale.apply, once).
static func widen(d: float) -> void:
	if _widened:
		return
	_widened = true
	for w: Dictionary in WATERS:
		w["inner"] = float(w["inner"]) + d
		w["outer"] = float(w["outer"]) + d
	LAST_OUTER += d
	SHELF = Vector2(SHELF.x + d, SHELF.y + d)


## The water this point is in, or {} on no fishing water.
## THE LEVEL WALL (Kong, 2026-10-16: sailing into water you cannot fish
## was allowed): the radius where the first water not yet open begins (its
## level, or Finn's chapter before it: Finn.water_lock), and its line;
## { r: INF } when every water is open.
static func level_wall(level: int, done: Array = [], kept: Variant = null) -> Dictionary:
	for w: Dictionary in WATERS:
		var lock: String = Finn.water_lock(str(w["id"]), level, done, kept)
		if lock != "":
			return { "r": float(w["inner"]), "line": lock }
	return { "r": INF, "line": "" }


static func water_at(p: Vector2) -> Dictionary:
	if p.y <= 0:
		return {}
	var r: float = p.length()
	for w: Dictionary in WATERS:
		if r >= float(w["inner"]) and r < float(w["outer"]):
			return w
	return {}


## seaAt: the three stops (deep, middle, lit) for this position and this hour,
## blended across the bands so no edge is ever visible, and pulled toward cold
## blue at night. side: 0 the fishing sea's, 1 the north's, whichever side of the
## seam p is; else blended across it as she nears it.
static func sea_at(p: Vector2, darkness: float, side: int = -1) -> Array[Color]:
	var w_sum: float = 0.18
	var acc: Array[Color] = []
	for k: int in 3:
		acc.append(Color(OPEN_SEA[k]) * 0.18)
	var r: float = minf(p.length(), LAST_OUTER)
	var past: float = clampf((North.seam_y(p.x) + 420.0 - p.y) / 840.0, 0.0, 1.0)
	past = past * past * (3.0 - 2.0 * past) if side < 0 else float(side)
	var south: float = 1.0 - past
	for w: Dictionary in WATERS:
		var mid: float = (float(w["inner"]) + float(w["outer"])) / 2.0
		var half: float = maxf(1.0, (float(w["outer"]) - float(w["inner"])) / 2.0)
		var d: float = absf(r - mid) / half
		var d2: float = d * d
		var weight: float = south / (1.0 + d2 * d2)
		w_sum += weight
		for k: int in 3:
			acc[k] += Color((w["sea"] as Array)[k]) * weight
	# Past the Sea Gate: each campaign bay's own water, deepest at its heart
	# and fading out over 1,600 past its rim (bayWaterCss), the anchorage's
	# slate between them.
	var bay_w: float = 0.0
	var bay_c: Array[Color] = [Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0)]
	if past > 0.0 and p.y < -6000.0:
		for b: Dictionary in Rules.data()["campaignWater"]["bays"]:
			var d: float = p.distance_to(Vector2(float(b["centre"]["x"]), float(b["centre"]["y"])))
			var wgt: float = 1.0 - smoothstep(float(b["r"]) * 0.7, float(b["r"]) + 1600.0, d)
			if wgt > 0.0:
				for k: int in 3:
					bay_c[k] += Color((b["sea"] as Array)[k]) * wgt
				bay_w += wgt
	var out: Array[Color] = []
	for k: int in 3:
		var c: Color = (acc[k] / w_sum).lerp(Color(ANCHORAGE_SEA[k]), past)
		if bay_w > 0.0:
			c = c.lerp(bay_c[k] / bay_w, minf(1.0, bay_w))
		c.a = 1.0
		# Night takes from the water what it takes from the land (sea_atmos's
		# night light): a dark blue painting, not a black hole round it.
		out.append(c.lerp(Color(c.r * 0.36 + 0.012, c.g * 0.42 + 0.020, c.b * 0.60 + 0.070), darkness))
	return out
