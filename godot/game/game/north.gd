class_name North
extends RefCounted
## NORTH OF THE SEAM: the expedition side's water (Kong, 2026-10-02: "build out
## the northern region now, with the Crew Hall and everything else").
##
## THE SEAM (Kong, 2026-12-30: "I never liked the separation between the two
## waters with the rocks"): no wall. The warm fishing sea and the cold northern
## one meet along a wandering line of foam and weed (seam_y), and she may cross
## it anywhere. Crossing it changes the boat under you to your expedition ship
## and the HUD with it, and back again coming home (ship_water, SeaPorts.ship_side).
## Lantern buoys ride it (buoys, SeamLights).
##
## THE ANCHORAGE is the water beyond it, with the islands expeditions are run
## from (the Crew Hall, the Posting House and the Forge, the Gunwharf and the
## Charterhouse by the way out). NO WALL (Kong, 2026-12-30: "without needing that
## semicircle of rocks"): it is open sea, with THE SEA GATE's two headlands due
## north to steer by and a few stacks about. Until a crew is seated a bank of fog
## lies all round it (edge_r, ExpFog) and turns her back; with one aboard it
## parts and she may leave any way she likes, to the campaign's water.

## Where home's own road north crosses it.
const GATE_X: float = -900.0
## How far past the seam she goes before the boat changes, either way: drifting
## along it never flips her back and forth.
const SEAM_SLACK: float = 130.0
const EXP_ORIGIN: Vector2 = Explore.HOME_ORIGIN
const EXP_EDGE: float = Explore.HOME_EDGE
const SEA_GATE: Vector2 = Vector2(0.0, Explore.NORTH_WALL - Explore.HOME_EDGE)
const SEA_GATE_HALF: float = 620.0
## How far off the fog a hull's centre keeps.
const KEEP: float = 150.0

## The headlands and the stacks about the anchorage: older, darker basalt.
const WALL: Array = [["sea/north-wall-1.png", 480.0, 660.0], ["sea/north-wall-2.png", 240.0, 330.0], ["sea/north-wall-3.png", 420.0, 580.0], ["sea/north-wall-4.png", 420.0, 560.0]]
const WALL_SHINGLE: Array = [["sea/north-wall-5.png", 170.0, 320.0], ["sea/north-wall-3.png", 160.0, 280.0], ["sea/north-reef-8.png", 180.0, 300.0]]
## The Sea Gate's rocks: which wall picture, where from the gate, how wide.
const HEADLANDS: Array = [
	[2, -960.0, -110.0, 430.0], [1, -1290.0, -230.0, 600.0], [5, -1250.0, 30.0, 270.0], [3, -1720.0, -130.0, 500.0], [5, -2060.0, 20.0, 300.0], [4, -2420.0, -160.0, 360.0],
	[2, 930.0, -60.0, 400.0], [4, 1210.0, -200.0, 520.0], [1, 1580.0, -330.0, 520.0], [5, 1470.0, -40.0, 240.0], [3, 1960.0, -480.0, 400.0], [5, 2500.0, -420.0, 230.0],
]
## WHERE THE TWO SEAS MEET. NORTH_WALL is where the fog's grids meet; the seam bends away from it: a little north beside home
## (inside the anchorage, which has no fog), and up to fifteen hundred south far out
## (where the fishing sea's fog covers it). fx/seam_line.gdshaderinc is the
## same sum, for the water and the chart: change both or neither.
static func seam_y(x: float) -> float:
	var ax: float = absf(x)
	var far: float = smoothstep(4900.0, 8200.0, ax)
	var near: float = (1.0 - smoothstep(3300.0, 4700.0, ax)) * smoothstep(1000.0, 2300.0, absf(x - GATE_X))
	var s: float = 0.5 + 0.275 * sin(x / 3100.0 + 0.6) + 0.15 * sin(x / 1270.0 + 2.2) + 0.075 * sin(x / 520.0 + 4.1)
	return Explore.NORTH_WALL + far * 1550.0 * s - near * 1000.0 * s


## Where the anchorage's water gives out, on a bearing (p, from its middle):
## the near edge of the fog that lies round it. No true circle: it bellies out
## to the west, pinches in and runs wide again before it meets the seam, and
## stands back behind the Sea Gate's headlands.
static func edge_r(p: Vector2) -> float:
	var t: float = angle_difference(-PI / 2.0, (p - EXP_ORIGIN).angle()) / (PI / 2.0)
	t = clampf(t, -1.1, 1.1)
	return EXP_EDGE + 800.0 * (1.0 - smoothstep(0.24, 0.44, absf(t))) + smoothstep(0.16, 0.44, absf(t)) * (420.0 + 480.0 * sin(t * 4.1 + 2.4) + 230.0 * sin(t * 9.7 + 0.6) + 90.0 * sin(t * 23.0))


## In the anchorage?
static func in_anchorage(p: Vector2) -> bool:
	return p.distance_to(EXP_ORIGIN) <= edge_r(p)


## Is this point north of the seam?
static func is_north(p: Vector2) -> bool:
	return p.y < seam_y(p.x)


## The expedition ship's water, for a boat that is on her ship already or not.
static func ship_water(p: Vector2, on_ship: bool) -> bool:
	return p.y < seam_y(p.x) + (SEAM_SLACK if on_ship else -SEAM_SLACK)


## The xorshift the web rolls the rock with.
class Roll:
	extends RefCounted
	var s: int

	func _init(seed: int) -> void:
		s = seed

	func next() -> float:
		s = (s ^ (s << 13)) & 0xFFFFFFFF
		s = s ^ (s >> 17)
		s = (s ^ (s << 5)) & 0xFFFFFFFF
		return float(s) / 4294967296.0


static func _pick(list: Array, rnd: Roll) -> Array:
	return list[mini(list.size() - 1, int(floor(rnd.next() * list.size())))]


static var _rocks: Array = []
static var _stacks: Array = []


## Every rock on the water: [art, x, y, width], far (north) first, so the
## nearer ones draw over them.
static func rocks() -> Array:
	if not _rocks.is_empty():
		return _rocks
	var out: Array = []
	for s: Dictionary in stacks():
		out.append([s["art"], s["x"], s["y"], s["wide"]])
	out.sort_custom(func(p: Array, q: Array) -> bool: return float(p[2]) < float(q[2]))
	_rocks = out
	return out


## THE LOOSE ROCK, solid to a hull: the Sea Gate, and stacks about the
## anchorage. { art, x, y, wide, r }.
static func stacks() -> Array:
	if not _stacks.is_empty():
		return _stacks
	var rnd: Roll = Roll.new(0x3c6ef372)
	var out: Array = []
	# THE SEA GATE: a broken headland either side of the way out, no two alike.
	for h: Array in HEADLANDS:
		out.append({ "art": "sea/north-wall-%d.png" % h[0], "x": SEA_GATE.x + h[1], "y": SEA_GATE.y + h[2], "wide": float(h[3]), "r": float(h[3]) * 0.36 })
	# And a few stacks about the anchorage's edge, some in, most out in the fog.
	for st: Array in [[-79.0, 260.0], [-66.0, 700.0], [-57.0, -480.0], [-38.0, 330.0], [31.0, 420.0], [49.0, -380.0], [61.0, 610.0], [82.0, 180.0]]:
		var way: Vector2 = Vector2.from_angle(-PI / 2.0 + deg_to_rad(float(st[0])))
		var c2: Vector2 = EXP_ORIGIN + way * (edge_r(EXP_ORIGIN + way) + float(st[1]))
		for i: int in 1 + int(rnd.next() * 2.8):
			var w: Array = _pick(WALL if i == 0 else WALL_SHINGLE, rnd)
			var wd: float = (float(w[1]) + rnd.next() * (float(w[2]) - float(w[1]))) * (0.7 if i == 0 else 0.9)
			var a2: Vector2 = c2 + (Vector2.ZERO if i == 0 else Vector2.from_angle(rnd.next() * TAU) * (190.0 + 150.0 * rnd.next()))
			out.append({ "art": w[0], "x": a2.x, "y": a2.y, "wide": wd, "r": wd * 0.36 })
	_stacks = out
	return out


static var _buoys: Array = []


## THE LANTERN BUOYS along the seam: closer together by home, few and far
## between further out, never evenly.
static func buoys() -> Array:
	if not _buoys.is_empty():
		return _buoys
	var rnd: Roll = Roll.new(0x51ed270b)
	var x: float = -Chart.LAST_OUTER + 1800.0
	while x < Chart.LAST_OUTER - 1800.0:
		_buoys.append(Vector2(x, seam_y(x) + (rnd.next() - 0.5) * 90.0))
		x += 560.0 + 720.0 * rnd.next() if absf(x) < 5200.0 else 1300.0 + 1500.0 * rnd.next()
	return _buoys


## Push a hull off any of those.
static func off_stacks(at: Vector2) -> Dictionary:
	if at.y > 900.0:
		return { "at": at, "hit": false }
	for s: Dictionary in stacks():
		var c: Vector2 = Vector2(float(s["x"]), float(s["y"]))
		var shore: float = float(s["r"]) + Chart.HULL
		if absf(at.x - c.x) < shore and at.distance_to(c) < shore:
			var d: Vector2 = at - c
			return { "at": c + (d.normalized() if d.length() > 0.001 else Vector2.DOWN) * shore, "hit": true }
	return { "at": at, "hit": false }


## Whether the Sea Gate lets her out: only with somebody seated to fight
## (the Sea sets it from the raid party).
static var gate_open: bool = true
## How far out the campaign's water runs, from RAID_ORIGIN.
const RAID_ORIGIN: Vector2 = Explore.RAID_ORIGIN
const RAID_EDGE: float = Explore.RAID_EDGE


## Where a hull moving from `from` to `to` may go. The seam is open water;
## with no crew aboard the fog turns her back at the anchorage's edge, and at
## the seam itself beyond it (coming home is always open); the campaign's water
## runs to RAID_EDGE. { at, hit, why } with why "" / "gate" / "edge".
static func hold(from: Vector2, to: Vector2) -> Dictionary:
	var out: Vector2 = to
	var why: String = ""
	if is_north(out):
		var lim: float = edge_r(out) - KEEP
		var fogged: bool = not gate_open and out.distance_to(EXP_ORIGIN) > lim
		var past: bool = out.distance_to(RAID_ORIGIN) > RAID_EDGE
		if not is_north(from):
			if fogged or past:
				why = "gate" if fogged else "edge"
				out.y = seam_y(out.x) + 2.0
		elif fogged and in_anchorage(from):
			why = "gate"
			out = EXP_ORIGIN + (out - EXP_ORIGIN).normalized() * lim
		elif past:
			why = "edge"
			out = RAID_ORIGIN + (out - RAID_ORIGIN).normalized() * RAID_EDGE
	return { "at": out, "hit": why != "", "why": why }


## What each northern building will be (shown on mooring until it is built).
const COMING: Dictionary = {
	"crew_hall": "Your crew sleep, drill and are signed on here: recruiting, the roster, the bunks and who sails in which seat.",
	"gunwharf": "Where your ship lies at her berth, is refitted and armed for the campaign.",
}


## EACH CHAPTER SAILS IN ITS GANG'S COLOURS (Kong, 2026-10-06: bosses "should
## be wearing their dropped hull cosmetic"; the whole chapter fleet; on the v3
## ships): the v3 ships recoloured in each bay's hull (tools/hulls.py bakes
## art/fleet/<bay>_<ship>.png). Finn's own red ship is his already.
const FLEET_BAYS: Array = ["thread", "sunken_hand", "the_coffers", "the_last_fathom"]
const FLEET_SHIPS: Array = ["man-o-war", "brigantine", "schooner", "galleon", "sloop"]
static var _raid_bay: Dictionary = {}


## The bay a raid belongs to (by the anchored ship that leads to it, else by
## the chapter hull it drops), or "".
static func raid_bay(raid_id: String) -> String:
	if _raid_bay.is_empty():
		var by_node: Dictionary = {}
		for n: Dictionary in Campaign.nodes():
			if n.get("raidId") != null:
				by_node[str(n["id"])] = str(n["raidId"])
		for enc: Dictionary in Js.list(Js.obj(Rules.data().get("campaignWater")).get("encounters")):
			var rid: String = str(by_node.get(str(enc.get("node", "")), ""))
			if rid != "":
				_raid_bay[rid] = str(enc.get("bay", ""))
		var drops: Dictionary = { "finndicate_hull": "thread", "chartmaker_hull": "sunken_hand", "coffers_hull": "the_coffers", "last_fathom_hull": "the_last_fathom" }
		for rid2: Variant in Js.obj(Rules.data().get("raids")):
			if _raid_bay.has(rid2):
				continue
			var base: String = str(rid2).trim_suffix("_challenge")
			if _raid_bay.has(base):
				_raid_bay[rid2] = _raid_bay[base]
				continue
			for row: Dictionary in Js.list(Js.obj(Rules.data()["raids"][rid2]).get("loot")):
				if drops.has(str(row.get("id", ""))) and not _raid_bay.has(rid2):
					_raid_bay[rid2] = drops[str(row["id"])]
		_raid_bay["_built"] = ""
	return str(_raid_bay.get(raid_id, ""))


## A chapter ship's painting in its bay's colours: the same v3 ship. Anything
## that is not a plain ship (Finn's) is kept.
static func fleet_art(image: Variant, bay: String) -> String:
	var path: String = str(image)
	if not FLEET_BAYS.has(bay):
		return path
	var file: String = path.get_file()
	if not (path.contains("ship-hero/") or file.begins_with("enemychapter")):
		return path
	for ship: String in FLEET_SHIPS:
		if file.contains(ship):
			return "fleet/%s_%s.png" % [bay, ship]
	return path


## A captain's expedition ship as the web's chart draws it (lib/ships.ts; a
## skin's hull if worn): the rules' row and the picture.
static func ship_art(ship_tier: Variant, skin: Variant) -> Dictionary:
	var tier: int = clampi(int(Js.num(ship_tier)), 2, 6)
	var def: Dictionary = {}
	for sd: Dictionary in Js.list(Rules.data().get("ships")):
		if int(sd["tier"]) == tier:
			def = sd
	var art: String = str(def.get("seaImageUrl", ""))
	for sk: Dictionary in Js.list(Rules.data().get("shipSkins")):
		# A skin shows on the Man-o-War only (docs ship.md).
		if sk["id"] == skin and tier >= Hulls.SKIN_TIER and sk.get("imageByTier") != null:
			var by: Dictionary = sk["imageByTier"]
			if by.has(str(tier)):
				art = str(by[str(tier)])
	return { "def": def, "art": art }
