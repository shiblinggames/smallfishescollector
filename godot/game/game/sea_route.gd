class_name SeaRoute
extends RefCounted
## GPS FOR THE SEA (Godot, 2026-10-01). A course from where she is to anywhere
## on the chart, round every island: Godot's AStarGrid2D over the whole sea in
## 160px cells, the islands (their shores, with room for a hull) blocked, kelp
## beds costing more so a course goes round them when that is cheap, then
## pulled taut by line of sight so it reads as a course a captain would sail,
## not a staircase. A destination on land is moved to the water: the near
## side of a port or an isle, or the nearest open water.
##
## The water follows the same lines the hull is held by (North.hold,
## CampaignWater.hold): the fishing grounds out to Chart.LAST_OUTER (widened by
## SeaScale), the seam open all along, the anchorage left only with a
## crew aboard (North.gate_open), and the campaign's water out to
## North.RAID_EDGE.

const CELL: float = 160.0
## How far from a shore a course keeps (on top of the hull's own clearance).
const KEEP_OFF: float = 90.0

## The grid's bounds, set by _bounds() when the grid is built (after the rules
## have widened the chart, so they follow LAST_OUTER).
static var _x0: float = -22800.0
static var _y0: float = -6600.0
static var _x1: float = 22800.0
static var _y1: float = 22800.0

static var _grid: AStarGrid2D
## The anchorage's edge: open water in the grid, shut while the gate is
## (North.gate_open changes as a crew is seated, so it is laid per plan).
static var _gate_cells: Array[Vector2i] = []
## Cells made solid by what changes as the campaign goes (its shown isles, its
## shut bays, the gate): undone and laid again before each plan.
static var _live: Array[Vector2i] = []


static func _bounds() -> void:
	var half: float = maxf(Chart.LAST_OUTER, North.RAID_EDGE + absf(North.RAID_ORIGIN.x)) + CELL
	_x0 = -half
	_x1 = half
	_y0 = North.RAID_ORIGIN.y - North.RAID_EDGE - CELL
	_y1 = Chart.LAST_OUTER + CELL


static func _cell(p: Vector2) -> Vector2i:
	return Vector2i(int(floor((p.x - _x0) / CELL)), int(floor((p.y - _y0) / CELL)))


static func _centre(c: Vector2i) -> Vector2:
	return Vector2(_x0 + (c.x + 0.5) * CELL, _y0 + (c.y + 0.5) * CELL)


## Where the fog turns her back while there is no crew to sail with: the edge
## of the anchorage, and the seam itself beyond it.
static func _on_wall(p: Vector2) -> bool:
	var past: float = p.distance_to(North.EXP_ORIGIN) - North.edge_r(p)
	if North.is_north(p) and absf(past) < North.KEEP + CELL * 0.5:
		return true
	return past > -North.KEEP and absf(p.y - North.seam_y(p.x)) < CELL


## The sea before any island: inside the fishing water's rim south of the
## seam, inside the campaign's edge north of it. Kept half a
## cell in from every line so a course along cell centres clears it.
static func _sea(p: Vector2) -> bool:
	var m: float = CELL * 0.5
	if not North.is_north(p):
		return p.length() < Chart.LAST_OUTER - 100.0
	return p.distance_to(North.RAID_ORIGIN) < North.RAID_EDGE - m


## Open sea: on the water (_sea), through the Sea Gate only while it is open,
## and clear of every island and shut bay.
static func open_at(p: Vector2) -> bool:
	if not _sea(p):
		return false
	if not North.gate_open and _on_wall(p):
		return false
	for isl: Dictionary in Chart.lands() + (Rules.data()["isles"] as Array) + CampaignWater.solid:
		if Shore.inside(isl, p, Chart.HULL + KEEP_OFF):
			return false
	for st: Dictionary in North.stacks():
		if p.distance_to(Vector2(float(st["x"]), float(st["y"]))) < float(st["r"]) + Chart.HULL + KEEP_OFF:
			return false
	for b: Dictionary in CampaignWater.shut:
		var bc: Vector2 = Vector2(float(b["centre"]["x"]), float(b["centre"]["y"]))
		if p.distance_to(bc) < float(b["r"]) + CampaignWater.SKIN + KEEP_OFF:
			return false
	return true


## The land has changed (the home island grown): laid out afresh when next asked.
static func again() -> void:
	_grid = null
	_stops.clear()


static func grid() -> AStarGrid2D:
	if _grid != null:
		return _grid
	# The rules first: reading them applies SeaScale, which widens LAST_OUTER.
	Rules.data()
	_bounds()
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(0, 0, int(ceil((_x1 - _x0) / CELL)), int(ceil((_y1 - _y0) / CELL)))
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	_gate_cells.clear()
	_live.clear()
	# The rim: everything that is not sea.
	for y: int in _grid.region.size.y:
		for x: int in _grid.region.size.x:
			var cell: Vector2i = Vector2i(x, y)
			var at: Vector2 = _centre(cell)
			if not _sea(at):
				_grid.set_point_solid(cell, true)
			elif _on_wall(at):
				_gate_cells.append(cell)
	# Each island stamps out its own shore; each kelp bed weighs its cells.
	for isl: Dictionary in Chart.lands() + (Rules.data()["isles"] as Array):
		_stamp_land(isl)
	for st: Dictionary in North.stacks():
		_stamp(Vector2(float(st["x"]), float(st["y"])), float(st["r"]) + Chart.HULL + KEEP_OFF, -1.0)
	for k: Dictionary in SeaFlow.flow()["kelp"]:
		_stamp(Vector2(float(k["x"]), float(k["y"])), float(k["r"]), 2.5)
	return _grid


## What changes as the campaign goes, laid fresh on the grid: the Sea Gate
## shut while no crew is seated, the campaign's shown isles and its shut bays.
static func _lay_live() -> void:
	var g: AStarGrid2D = grid()
	for c: Vector2i in _live:
		g.set_point_solid(c, false)
	_live.clear()
	if not North.gate_open:
		for c: Vector2i in _gate_cells:
			if not g.is_point_solid(c):
				g.set_point_solid(c, true)
				_live.append(c)
	for isl: Dictionary in CampaignWater.solid:
		_stamp_land(isl, true)
	for b: Dictionary in CampaignWater.shut:
		_stamp(Vector2(float(b["centre"]["x"]), float(b["centre"]["y"])), float(b["r"]) + CampaignWater.SKIN + KEEP_OFF, -1.0, true)


## Every cell on an island, or too near its shore for a course.
static func _stamp_land(land: Dictionary, live: bool = false) -> void:
	var box: Rect2 = Shore.coast(land, Chart.HULL + KEEP_OFF)["box"]
	var lo: Vector2i = _cell(box.position)
	var hi: Vector2i = _cell(box.end)
	for y: int in range(lo.y, hi.y + 1):
		for x: int in range(lo.x, hi.x + 1):
			var cell: Vector2i = Vector2i(x, y)
			if _grid.region.has_point(cell) and not _grid.is_point_solid(cell) and Shore.inside(land, _centre(cell), Chart.HULL + KEEP_OFF):
				_grid.set_point_solid(cell, true)
				if live:
					_live.append(cell)


## Every cell whose centre is within `r` of `c`: solid (weight < 0) or weighted.
## A `live` stamp records the cells it shut so _lay_live can open them again.
static func _stamp(c: Vector2, r: float, weight: float, live: bool = false) -> void:
	var lo: Vector2i = _cell(c - Vector2(r, r))
	var hi: Vector2i = _cell(c + Vector2(r, r))
	for y: int in range(lo.y, hi.y + 1):
		for x: int in range(lo.x, hi.x + 1):
			var cell: Vector2i = Vector2i(x, y)
			if not _grid.region.has_point(cell) or _centre(cell).distance_to(c) > r:
				continue
			if weight < 0.0:
				if live:
					if not _grid.is_point_solid(cell):
						_grid.set_point_solid(cell, true)
						_live.append(cell)
				else:
					_grid.set_point_solid(cell, true)
			elif not _grid.is_point_solid(cell):
				_grid.set_point_weight_scale(cell, weight)


## Where to actually sail for a point the captain chose: the side of a port or
## an isle nearest where she comes from (she can tie up anywhere along it), or
## open water nearest the point.
static func landfall(p: Vector2, from: Vector2) -> Vector2:
	for land: Dictionary in Chart.lands() + (Rules.data()["isles"] as Array) + CampaignWater.solid:
		# (On the big island, the shore by what was asked for; its bay is water.)
		var big: bool = float(land["r"]) > 500.0
		if Shore.inside(land, p, Chart.HULL) if big else p.distance_to(Vector2(float(land["x"]), float(land["y"]))) < float(land["r"]) * 1.1:
			var aim: Vector2 = p if big else from
			var best: Vector2 = Vector2.INF
			for ring: PackedVector2Array in Shore.coast(land, Chart.HULL + KEEP_OFF + 25.0)["rings"]:
				for v: Vector2 in ring:
					if v.distance_squared_to(aim) < best.distance_squared_to(aim) and open_at(v):
						best = v
			if best != Vector2.INF:
				return best
	if open_at(p):
		return p
	# Walk out from the point until the water is open.
	for ring: int in range(1, 40):
		for k: int in 16:
			var q: Vector2 = p + Vector2.from_angle(k * TAU / 16.0) * ring * 60.0
			if open_at(q):
				return q
	return p


static func _clear_line(a: Vector2, b: Vector2) -> bool:
	var g: AStarGrid2D = grid()
	var steps: int = maxi(1, int(a.distance_to(b) / (CELL * 0.5)))
	for i: int in steps + 1:
		var c: Vector2i = _cell(a.lerp(b, float(i) / steps))
		if not g.region.has_point(c) or g.is_point_solid(c):
			return false
	return true


static func _open_near(g: AStarGrid2D, a: Vector2i) -> Vector2i:
	if not g.is_point_solid(a):
		return a
	var best: Vector2i = a
	var bd: float = INF
	for dy: int in range(-4, 5):
		for dx: int in range(-4, 5):
			var c: Vector2i = a + Vector2i(dx, dy)
			if g.region.has_point(c) and not g.is_point_solid(c) and Vector2(dx, dy).length() < bd:
				bd = Vector2(dx, dy).length()
				best = c
	return best


## The course from `from` to `to` (world px), pulled taut. Empty if there is
## no way through.
static func plan(from: Vector2, to: Vector2) -> PackedVector2Array:
	var g: AStarGrid2D = grid()
	_lay_live()
	var a: Vector2i = _cell(from)
	var land: Vector2 = landfall(to, from)
	var b: Vector2i = _cell(land)
	if not g.region.has_point(a) or not g.region.has_point(b):
		return PackedVector2Array()
	# Either end inside a blocked cell (moored close in, or a berth hard by its
	# shore): the nearest open one, and the last stretch straight.
	a = _open_near(g, a)
	b = _open_near(g, b)
	if g.is_point_solid(b):
		return PackedVector2Array()
	var cells: Array[Vector2i] = g.get_id_path(a, b)
	if cells.is_empty():
		return PackedVector2Array()
	var raw: PackedVector2Array = PackedVector2Array([from])
	for c: Vector2i in cells:
		raw.append(_centre(c))
	raw.append(land)
	# Pull it taut: from each kept point, jump to the furthest one still in
	# plain sight.
	var out: PackedVector2Array = PackedVector2Array([raw[0]])
	var i: int = 0
	while i < raw.size() - 1:
		var j: int = raw.size() - 1
		while j > i + 1 and not _clear_line(raw[i], raw[j]):
			j -= 1
		out.append(raw[j])
		i = j
	return out


static func length_of(path: PackedVector2Array) -> float:
	var n: float = 0.0
	for k: int in range(1, path.size()):
		n += path[k - 1].distance_to(path[k])
	return n


# ── The quickest way ──────────────────────────────────────────────────────────
# THE WATCHTOWER AT LEVEL 3 (Kong, 2026-12-31: "the quickest route to get
# somewhere"): plan() is the shortest way; this one also rides the currents
# (game/sea_flow.gd) wherever that gets her there sooner. The lanes are sampled
# as points; the way between any two of them is open water at her own speed, or
# down the lane with the water's push on top; the best chain of those is then
# laid properly round the land by plan(), timed, and only kept if it wins.

## The lanes' points a course may join or leave at: [{ at, lane, i }].
static var _stops: Array = []


## Seconds over the ground from a to b at v, with the water's push and the kelp
## as they are along it (Boat._flow).
static func secs_over(a: Vector2, b: Vector2, v: float) -> float:
	var long: float = a.distance_to(b)
	if long < 1.0:
		return 0.0
	var n: int = maxi(1, int(ceil(long / 240.0)))
	var d: Vector2 = (b - a) / long
	var push: float = float(SeaFlow.flow()["push"]) * Boat.SPEED
	var drag: float = 1.0 - float(SeaFlow.flow()["keep"])
	var t: float = 0.0
	for i: int in n:
		var at: Vector2 = a + d * long * ((i + 0.5) / n)
		var own: float = v * (1.0 - drag * SeaFlow.kelp_at(at.x, at.y))
		var cur: Dictionary = SeaFlow.current_at(at.x, at.y)
		var c: Vector2 = (cur["u"] as Vector2) * float(cur["k"]) * push
		# She points up into a cross current to hold her line.
		var across: float = c.cross(d)
		var over: float = c.dot(d) + sqrt(maxf(0.0, own * own - across * across))
		t += long / n / maxf(over, v * 0.15)
	return t


static func secs_of(path: PackedVector2Array, v: float) -> float:
	var t: float = 0.0
	for k: int in range(1, path.size()):
		t += secs_over(path[k - 1], path[k], v)
	return t


static func _lay_stops() -> void:
	var lanes: Array = SeaFlow.flow()["currents"]
	for li: int in lanes.size():
		var pts: Array = lanes[li]["pts"]
		for i: int in pts.size():
			var at: Vector2 = Vector2(float(pts[i][0]), float(pts[i][1]))
			if open_at(at):
				_stops.append({ "at": at, "lane": li, "i": i })


## { path, secs, saved }: the quickest course, how long it takes, and how much
## sooner that is than the shortest one (0 where that is the quickest too).
static func quickest(from: Vector2, to: Vector2, v: float) -> Dictionary:
	var plain: PackedVector2Array = plan(from, to)
	if plain.size() < 2:
		return { "path": plain, "secs": 0.0, "saved": 0.0 }
	var slow: float = secs_of(plain, v)
	if _stops.is_empty():
		_lay_stops()
	# Dijkstra over the stops: 0 is her, 1 the end, then every stop.
	var at: PackedVector2Array = PackedVector2Array([from, plain[plain.size() - 1]])
	for s: Dictionary in _stops:
		at.append(s["at"])
	var n: int = at.size()
	var best: PackedFloat64Array = PackedFloat64Array()
	best.resize(n)
	best.fill(INF)
	best[0] = 0.0
	var by: PackedInt32Array = PackedInt32Array()
	by.resize(n)
	by.fill(-1)
	var done: PackedByteArray = PackedByteArray()
	done.resize(n)
	while true:
		var u: int = -1
		for k: int in n:
			if done[k] == 0 and (u < 0 or best[k] < best[u]):
				u = k
		if u < 0 or u == 1 or best[u] >= slow:
			break
		done[u] = 1
		var here: Vector2 = at[u]
		var b: float = best[u]
		for k: int in n:
			if done[k] == 0:
				var t: float = b + here.distance_to(at[k]) / v
				if t < best[k]:
					best[k] = t
					by[k] = u
		if u >= 2 and u + 1 < n:
			var s0: Dictionary = _stops[u - 2]
			var s1: Dictionary = _stops[u - 1]
			if s0["lane"] == s1["lane"] and int(s1["i"]) == int(s0["i"]) + 1:
				var ride: float = b + secs_over(here, at[u + 1], v)
				if ride < best[u + 1]:
					best[u + 1] = ride
					by[u + 1] = u
	if by[1] <= 0:
		return { "path": plain, "secs": slow, "saved": 0.0 }
	var chain: Array[int] = [1]
	while chain[0] != 0:
		chain.push_front(by[chain[0]])
	var path: PackedVector2Array = PackedVector2Array([from])
	for k: int in range(1, chain.size()):
		var a: int = chain[k - 1]
		var c: int = chain[k]
		if a >= 2 and c == a + 1 and _stops[a - 2]["lane"] == _stops[c - 2]["lane"]:
			path.append(at[c])
			continue
		var leg: PackedVector2Array = plan(at[a], at[c])
		if leg.size() < 2:
			return { "path": plain, "secs": slow, "saved": 0.0 }
		path.append_array(leg.slice(1))
	var quick: float = secs_of(path, v)
	# (A second or two isn't worth a longer line on the water.)
	if quick > slow - 3.0:
		return { "path": plain, "secs": slow, "saved": 0.0 }
	return { "path": path, "secs": quick, "saved": slow - quick }
