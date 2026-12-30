class_name North
extends RefCounted
## NORTH OF THE REEF (Kong, 2026-10-02: "build out the northern region now,
## with the Crew Hall and everything else"; places first). A port of the
## reef, the anchorage and the Sea Gate in app/(app)/sea/chart.ts and the rock
## that draws them (reefRocks, anchorageRocks in SeaMap.tsx).
##
## THE REEF runs the whole width of the chart, bending about NORTH_WALL
## (reef_y), rock all the way, with one gap: the arch at GATE_X. Sailing through it is how you leave the
## fishing grounds, and under the sign in the passage the boat changes under
## you to your expedition ship (crossing back, the fishing boat again).
##
## THE ANCHORAGE is the harbour beyond it: the top half of the circle home is
## (Explore.HOME_EDGE round EXP_ORIGIN, on the reef itself), walled in rock, with
## the islands expeditions are run from (the Crew Hall with the Posting House
## and the Forge either side, the Gunwharf and the Charterhouse flanking the
## way out). THE SEA GATE is that way out, due north, dead opposite the arch;
## past it is the campaign's water (CampaignWater), open once a crew is seated.

const GATE_X: float = -900.0
const GATE_HALF: float = 430.0
const GATE_SIGN_Y: float = Explore.NORTH_WALL - 210.0
const EXP_ORIGIN: Vector2 = Explore.HOME_ORIGIN
const EXP_EDGE: float = Explore.HOME_EDGE
const SEA_GATE: Vector2 = Vector2(0.0, Explore.NORTH_WALL - Explore.HOME_EDGE)
const SEA_GATE_HALF: float = 620.0
## How far off the rock a hull's centre keeps.
const KEEP: float = 150.0

## The port's own rock (Godot over the web baseline; Kong 2026-10-02: the
## web's pale side-on crags did not fit), painted from the camera's angle in
## the islands' plain grey slabs (redrawn 2026-12-28): [art, least width, most width].
const BOULDERS: Array = [["sea/north-reef-1.png", 480.0, 660.0], ["sea/north-reef-2.png", 400.0, 560.0], ["sea/north-reef-3.png", 300.0, 400.0], ["sea/north-reef-4.png", 420.0, 580.0], ["sea/north-reef-5.png", 400.0, 540.0], ["sea/north-reef-6.png", 380.0, 520.0], ["sea/north-reef-9.png", 460.0, 620.0], ["sea/north-reef-10.png", 360.0, 480.0]]
const SHINGLE: Array = [["sea/north-reef-7.png", 160.0, 300.0], ["sea/north-reef-8.png", 200.0, 340.0], ["sea/north-reef-2.png", 150.0, 260.0], ["sea/north-reef-5.png", 150.0, 240.0]]
## The anchorage's wall: older, darker basalt.
const WALL: Array = [["sea/north-wall-1.png", 480.0, 660.0], ["sea/north-wall-2.png", 240.0, 330.0], ["sea/north-wall-3.png", 420.0, 580.0], ["sea/north-wall-4.png", 420.0, 560.0]]
const WALL_SHINGLE: Array = [["sea/north-wall-5.png", 170.0, 320.0], ["sea/north-wall-3.png", 160.0, 280.0], ["sea/north-reef-8.png", 180.0, 300.0]]
## The arch: one picture over the passage; its opening is 0.26 to 0.83 of its
## width, and its far (right) footing stands higher in the picture than the near.
const ARCH: String = "sea/north-arch.png"
const ARCH_WIDE: float = 1600.0
const ARCH_GAP: Vector2 = Vector2(0.26, 0.80)


## THE REEF WANDERS (Kong, 2026-12-30: "a perfect line of rocks ... too
## artificial"). NORTH_WALL is still where the arch stands and where the fog's
## grids meet; the rock itself bends away from it: a little north beside home
## (inside the anchorage, which has no fog), and up to fifteen hundred south far out
## (where the fishing sea's fog covers it). fx/reef_line.gdshaderinc is the
## same sum, for the chart: change both or neither.
static func reef_y(x: float) -> float:
	var ax: float = absf(x)
	var far: float = smoothstep(4900.0, 8200.0, ax)
	var near: float = (1.0 - smoothstep(3300.0, 4700.0, ax)) * smoothstep(1000.0, 2300.0, absf(x - GATE_X))
	var s: float = 0.5 + 0.275 * sin(x / 3100.0 + 0.6) + 0.15 * sin(x / 1270.0 + 2.2) + 0.075 * sin(x / 520.0 + 4.1)
	return Explore.NORTH_WALL + far * 1550.0 * s - near * 420.0 * s


## How far the rock spreads either side of its line: thin in places, a broad
## shelf in others. What a hull is held off by.
static func reef_half(x: float) -> float:
	var s: float = 0.5 + 0.3 * sin(x / 1630.0 + 1.3) + 0.2 * sin(x / 690.0 + 5.0)
	return KEEP * 0.5 + 230.0 * s * smoothstep(900.0, 2200.0, absf(x - GATE_X))


## The anchorage's wall, bent the same way: how far out it stands on a bearing
## (p, from its middle). True to the circle only at the Sea Gate: it bellies out
## to the west, pinches in and runs wide again before it meets the reef.
static func edge_r(p: Vector2) -> float:
	var t: float = angle_difference(-PI / 2.0, (p - EXP_ORIGIN).angle()) / (PI / 2.0)
	t = clampf(t, -1.1, 1.1)
	return EXP_EDGE + smoothstep(0.16, 0.44, absf(t)) * (420.0 + 480.0 * sin(t * 4.1 + 2.4) + 230.0 * sin(t * 9.7 + 0.6) + 90.0 * sin(t * 23.0))


## Inside the anchorage's wall?
static func in_anchorage(p: Vector2) -> bool:
	return p.distance_to(EXP_ORIGIN) <= edge_r(p)


## Is this point north of the reef (the anchorage)?
static func is_north(p: Vector2) -> bool:
	return p.y < reef_y(p.x)


## Past the sign in the arch: the expedition ship's water.
static func ship_water(p: Vector2) -> bool:
	return p.y < GATE_SIGN_Y if absf(p.x - GATE_X) < GATE_HALF + 100.0 else is_north(p)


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


## Every rock of the reef and the anchorage's wall: [art, x, y, width], far
## (north) first, so the nearer ones draw over them. A crest of uneven rocks
## along the line, near enough each other to bar the way, more of them and
## bigger where the reef is broad (reef_half), and shingle between.
static func rocks() -> Array:
	if not _rocks.is_empty():
		return _rocks
	var out: Array = []
	var out_r: float = Chart.LAST_OUTER
	var nw: float = Explore.NORTH_WALL
	var rnd: Roll = Roll.new(0x7f4a7c15)
	var on_reef: Callable = func(u: float, off: float) -> Vector2: return Vector2(u, reef_y(u) + off)
	_strew(out, rnd, -out_r - 500.0, out_r + 500.0, on_reef, reef_half, BOULDERS, SHINGLE,
		func(u: float) -> float: return absf(u - GATE_X) - GATE_HALF)
	# The arch over the passage, and a stack behind either footing.
	out.append([ARCH, GATE_X - ARCH_WIDE * 0.045, nw + 60.0, ARCH_WIDE])
	for side: float in [-1.0, 1.0]:
		out.append(["sea/north-reef-3.png", GATE_X + side * (ARCH_WIDE * 0.5 + 120.0), nw - 120.0, 380.0])
	# The anchorage's wall, along its rim, with the Sea Gate's gap at the middle.
	var half_way: float = PI / 2.0 * EXP_EDGE
	var at: Callable = func(u: float, off: float) -> Vector2:
		var way: Vector2 = Vector2.from_angle(-PI / 2.0 + u / EXP_EDGE)
		return EXP_ORIGIN + way * (edge_r(EXP_ORIGIN + way) + off)
	var rnd2: Roll = Roll.new(0x1f83d9ab)
	var wall: Array = []
	_strew(wall, rnd2, -half_way - 300.0, half_way + 300.0, at, wall_half, WALL, WALL_SHINGLE + SHINGLE,
		func(u: float) -> float: return absf(u) - SEA_GATE_HALF)
	# (It ends where it meets the reef.)
	out.append_array(wall.filter(func(r: Array) -> bool: return float(r[2]) < reef_y(float(r[1])) + 60.0))
	for side: float in [-1.0, 1.0]:
		var g: Vector2 = at.call(side * (SEA_GATE_HALF + 370.0), 40.0)
		out.append(["sea/north-wall-2.png", g.x, g.y, 440.0])
		var c: Vector2 = at.call(side * (SEA_GATE_HALF + 640.0), -140.0)
		out.append(["sea/north-wall-1.png", c.x, c.y, 560.0])
	for s: Dictionary in stacks():
		out.append([s["art"], s["x"], s["y"], s["wide"]])
	out.sort_custom(func(p: Array, q: Array) -> bool: return float(p[2]) < float(q[2]))
	_rocks = out
	return out


## How far the anchorage's wall spreads, along its rim (u, from the Sea Gate).
static func wall_half(u: float) -> float:
	return 70.0 + 190.0 * (0.5 + 0.3 * sin(u / 900.0 + 0.4) + 0.2 * sin(u / 390.0 + 2.0)) * smoothstep(1300.0, 2300.0, absf(u))


## Rock along a line: `at` (along, off) gives a place, `half` the spread there,
## `clear` how far a place is from the gap's edge.
static func _strew(out: Array, rnd: Roll, from: float, to: float, at: Callable, half: Callable, big: Array, small: Array, clear: Callable) -> void:
	# The crest: each rock a different step on from the last, by its own size.
	var u: float = from
	while u < to:
		var h: float = half.call(u)
		var broad: float = clampf((h - 75.0) / 230.0, 0.0, 1.0)
		var b: Array = _pick(big, rnd)
		var r: float = rnd.next()
		var wide: float = (float(b[1]) + r * (float(b[2]) - float(b[1]))) * lerpf(0.62, 1.22, clampf(broad * 0.7 + rnd.next() * 0.45, 0.0, 1.0))
		if float(clear.call(u)) >= 480.0:
			var p: Vector2 = at.call(u, (rnd.next() - 0.5) * h * 1.1)
			out.append([b[0], p.x, p.y, wide])
			# Some lean together, one before the other.
			if rnd.next() < 0.18 + 0.5 * broad:
				var b2: Array = _pick(big, rnd)
				var p2: Vector2 = at.call(u + (rnd.next() - 0.5) * wide, (h * (0.45 + 0.5 * rnd.next())) * (1.0 if rnd.next() < 0.5 else -1.0))
				out.append([b2[0], p2.x, p2.y, wide * (0.45 + 0.4 * rnd.next())])
		u += wide * (0.62 + 0.42 * rnd.next())
	# The shingle: in drifts, thick here and gone there.
	u = from
	while u < to:
		if float(clear.call(u)) >= 260.0:
			var h2: float = half.call(u)
			for k: int in int(rnd.next() * rnd.next() * 5.0):
				var sp: Array = _pick(small, rnd)
				var r2: float = rnd.next()
				var q: Vector2 = at.call(u + (rnd.next() - 0.5) * 380.0, (rnd.next() + rnd.next() - 1.0) * (h2 + 70.0))
				if float(clear.call(u)) >= 480.0:
					out.append([sp[0], q.x, q.y, float(sp[1]) * 0.8 + r2 * r2 * (float(sp[2]) - float(sp[1]))])
		u += 190.0


## ROCKS THAT GOT AWAY: a stack or a small family of them standing off the reef
## here and there, either side, that a hull goes round. { art, x, y, wide, r }.
static func stacks() -> Array:
	if not _stacks.is_empty():
		return _stacks
	# (Clear of every place anybody sails to.)
	var keep: Array = []
	var d: Dictionary = Rules.data()
	for p: Dictionary in Chart.ports() + (d["isles"] as Array) + Js.list(d.get("digSites")) + Js.list(Js.obj(d.get("campaignWater")).get("isles")):
		keep.append(Vector2(float(p["x"]), float(p["y"])))
	for e: Dictionary in Js.list(Js.obj(d.get("campaignWater")).get("encounters")):
		keep.append(Vector2(float(e["at"]["x"]), float(e["at"]["y"])))
		keep.append(Vector2(float(e["dock"]["x"]), float(e["dock"]["y"])))
	var rnd: Roll = Roll.new(0x3c6ef372)
	var out: Array = []
	var u: float = -Chart.LAST_OUTER + 1500.0
	while u < Chart.LAST_OUTER - 1500.0:
		var side: float = 1.0 if rnd.next() < 0.5 else -1.0
		var off: float = reef_half(u) + 330.0 + 560.0 * rnd.next()
		var c: Vector2 = Vector2(u, reef_y(u) + side * off)
		var n: int = 1 + int(rnd.next() * rnd.next() * 4.0)
		var ok: bool = absf(u) > 7200.0 and not keep.any(func(k: Vector2) -> bool: return k.distance_to(c) < 1100.0)
		for i: int in n:
			var b: Array = _pick(BOULDERS if i == 0 else SHINGLE, rnd)
			var wide: float = (float(b[1]) + rnd.next() * (float(b[2]) - float(b[1]))) * (0.7 if i == 0 else 0.9)
			var at: Vector2 = c + (Vector2.ZERO if i == 0 else Vector2.from_angle(rnd.next() * TAU) * (170.0 + 150.0 * rnd.next()))
			if ok:
				out.append({ "art": b[0], "x": at.x, "y": at.y, "wide": wide, "r": wide * 0.36 })
		u += 900.0 + 3400.0 * rnd.next() * rnd.next() + 500.0 * rnd.next()
	# And off the anchorage's wall, outside it: broken pillars of the same rock.
	for deg: float in [-76.0, -69.0, -47.0, -31.0, 27.0, 52.0, 58.0, 79.0]:
		var way: Vector2 = Vector2.from_angle(-PI / 2.0 + deg_to_rad(deg + (rnd.next() - 0.5) * 7.0))
		var c2: Vector2 = EXP_ORIGIN + way * (edge_r(EXP_ORIGIN + way) + 560.0 + 520.0 * rnd.next())
		for i: int in 1 + int(rnd.next() * 2.6):
			var w: Array = _pick(WALL if i == 0 else WALL_SHINGLE, rnd)
			var wd: float = (float(w[1]) + rnd.next() * (float(w[2]) - float(w[1]))) * (0.6 if i == 0 else 0.9)
			var a2: Vector2 = c2 + (Vector2.ZERO if i == 0 else Vector2.from_angle(rnd.next() * TAU) * (160.0 + 130.0 * rnd.next()))
			out.append({ "art": w[0], "x": a2.x, "y": a2.y, "wide": wd, "r": wd * 0.36 })
	_stacks = out
	return out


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


## Where a hull moving from `from` to `to` may go: the reef stops it except in
## the arch; the anchorage's wall stops it, from either side, except in the
## Sea Gate's mouth (and there only with a crew aboard); past it, the
## campaign's water runs to RAID_EDGE.
## { at, hit, why } with why "" / "reef" / "wall" / "gate" / "edge".
static func hold(from: Vector2, to: Vector2) -> Dictionary:
	var line: float = reef_y(to.x)
	var half: float = reef_half(to.x)
	var south: bool = from.y >= reef_y(from.x)
	var out: Vector2 = to
	var why: String = ""
	# Through the reef only in the arch.
	var crossing: bool = south != (to.y >= line) or absf(to.y - line) < half
	if crossing and absf(to.x - GATE_X) > GATE_HALF - 60.0:
		out.y = line + (half if south else -half)
		why = "reef"
	if out.y < line:
		var d: Vector2 = out - EXP_ORIGIN
		var mouth: bool = out.distance_to(SEA_GATE) < SEA_GATE_HALF + KEEP
		var rim: float = edge_r(out)
		var thick: float = KEEP + wall_half(angle_difference(-PI / 2.0, d.angle()) * EXP_EDGE) - 70.0
		if in_anchorage(from):
			# Inside the anchorage's wall.
			var lim: float = rim - thick
			if d.length() > lim and not (mouth and gate_open and absf(out.x - SEA_GATE.x) < SEA_GATE_HALF - KEEP * 0.5):
				why = "gate" if mouth else "wall"
				out = EXP_ORIGIN + d.normalized() * lim
		else:
			# Out on the campaign's water: the wall from outside, and the edge.
			var lim2: float = rim + thick
			if d.length() < lim2 and not mouth:
				why = "wall"
				out = EXP_ORIGIN + d.normalized() * lim2
			elif out.distance_to(RAID_ORIGIN) > RAID_EDGE:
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
