class_name SeaScale
extends RefCounted
## THE SEA, WIDENED (Kong, 2026-10-02: "the Shallows start too close to the
## Mainland; an overall expansion is fine"). Everything on the fishing side
## past the Mainland's own water (1,400 out) moves port_rules seaExpand
## (1,000) further out along its own bearing: the five waters keep their
## widths and the calm water round the Mainland grows. Applied once, when the
## port's rules load (Rules.data), to the tables (isles, sites, regulars,
## buyers, currents, kelp, the traders' reach) and to the waters' rings; the
## parity run (web tables alone) never sees it. North of the seam nothing moves.

const HARBOUR: float = 1400.0
static var d: float = 0.0


## A point on the fishing side, widened.
static func expand(p: Vector2) -> Vector2:
	if d <= 0.0 or p.y <= Explore.NORTH_WALL:
		return p
	var r: float = p.length()
	if r <= HARBOUR:
		return p
	var q: Vector2 = p * ((r + d) / r)
	if q.y < Explore.NORTH_WALL + 100.0:
		q.y = Explore.NORTH_WALL + 100.0
	return q


static func _xy(o: Dictionary) -> void:
	var q: Vector2 = expand(Vector2(float(o["x"]), float(o["y"])))
	o["x"] = q.x
	o["y"] = q.y


## Widen the rules' tables and the waters, once.
static func apply(data: Dictionary) -> void:
	d = Js.num(data.get("seaExpand"))
	if d <= 0.0:
		return
	# THE ISLES, STREWN (Kong, 2026-12-30: "too rigid ... more naturally placed
	# and spread apart"): the web laid each water's in an even fan. port_rules
	# isleAt gives each its place, already on the widened sea.
	var strewn: Dictionary = Js.obj(data.get("isleAt"))
	# And its size, with its own picture where it has one (isleShape).
	var shape: Dictionary = Js.obj(data.get("isleShape"))
	for si: Dictionary in Js.list(data.get("isles")) + Js.list(Js.obj(data.get("campaignWater")).get("isles")):
		si.merge(Js.obj(shape.get(si["id"])), true)
	var was: Dictionary = {}
	for i: Dictionary in Js.list(data.get("isles")):
		was[Vector2(float(i["x"]), float(i["y"]))] = i
		if strewn.has(i["id"]):
			i["x"] = float(strewn[i["id"]][0])
			i["y"] = float(strewn[i["id"]][1])
		else:
			_xy(i)
	for ci: Dictionary in Js.list(Js.obj(data.get("campaignWater")).get("isles")):
		if strewn.has(ci["id"]):
			ci["x"] = float(strewn[ci["id"]][0])
			ci["y"] = float(strewn[ci["id"]][1])
	# The home harbor and the northern stronghold: one island each, with their
	# buildings on it (port_rules harbor and stronghold; tools/harbor.py,
	# tools/stronghold.py).
	var harbor: Dictionary = Js.obj(data.get("harbor")).duplicate()
	harbor.merge(Js.obj(data.get("stronghold")))
	for hp: Dictionary in Js.list(data.get("ports")):
		if harbor.has(hp["id"]):
			was[Vector2(float(hp["x"]), float(hp["y"]))] = hp
			hp.merge(harbor[hp["id"]], true)
	# The anchorage's own islands, out of their mirrored rows (portAt; a berth
	# goes with its island).
	var ports: Dictionary = Js.obj(data.get("portAt"))
	for pt: Dictionary in Js.list(data.get("ports")):
		if ports.has(pt["id"]):
			was[Vector2(float(pt["x"]), float(pt["y"]))] = pt
			var by: Vector2 = Vector2(float(ports[pt["id"]][0]) - float(pt["x"]), float(ports[pt["id"]][1]) - float(pt["y"]))
			pt["x"] = float(pt["x"]) + by.x
			pt["y"] = float(pt["y"]) + by.y
			pt["berth"]["x"] = float(pt["berth"]["x"]) + by.x
			pt["berth"]["y"] = float(pt["berth"]["y"]) + by.y
	for s: Dictionary in Js.list(data.get("digSites")):
		_xy(s)
	for r: Dictionary in Js.list(data.get("residents")):
		_xy(r)
	for m: Dictionary in Js.list(Js.obj(data.get("regulars")).get("moorings")):
		_xy(m)
	var flow: Dictionary = Js.obj(data.get("flow"))
	for lane: Dictionary in Js.list(flow.get("currents")):
		var pts: Array = lane["pts"]
		for k: int in pts.size():
			var q: Vector2 = expand(Vector2(float(pts[k][0]), float(pts[k][1])))
			pts[k] = [q.x, q.y]
	for kp: Dictionary in Js.list(flow.get("kelp")):
		_xy(kp)
	var tr: Dictionary = Js.obj(data.get("traders"))
	if tr.has("outerEdge"):
		tr["outerEdge"] = float(tr["outerEdge"]) + d
	# The traders sail round the isles where they are now, and keep off the
	# reef, which wanders south of its old line (North.seam_y).
	for s: Array in Js.list(tr.get("solids")):
		var old: Vector2 = Vector2(float(s[0]), float(s[1]))
		if was.has(old):
			s[0] = was[old]["x"]
			s[1] = was[old]["y"]
			if shape.has(was[old].get("id")):
				s[2] = was[old]["r"]
	if tr.has("northWall"):
		tr["northWall"] = 400.0
	if tr.has("doorstep"):
		tr["doorstep"] = float(tr["doorstep"]) + d
	Chart.widen(d)
