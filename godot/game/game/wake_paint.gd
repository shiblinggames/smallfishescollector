class_name WakePaint
extends MeshInstance2D
## THE WAKE YOU SEE (Kong, 2026-12-28: "sailing around feels fun and smooth and
## satisfying ... with the new water style"; fx/wake_paint.gdshader). A ribbon
## laid along every hull's track, so it bends through her turns as one stroke
## and lies still on the water while she sails away from it. (Wake's own marks
## still press the water, in SeaField; they are no longer drawn.) One mesh for
## every hull, rebuilt each frame from the points still young.

const STEP: float = 18.0
const LIFE: float = 3.1
const OPEN: float = 84.0
const JUMP: float = 260.0

## id -> the ribbon being laid. A ribbon: { pts: [[x, y, ang, age, force, scale, along, turn]], on }
var _by: Dictionary = {}
var _loose: Array = []
var _mesh: ArrayMesh = ArrayMesh.new()


func _ready() -> void:
	mesh = _mesh
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = preload("res://game/fx/wake_paint.gdshader")
	material = m


## One hull this frame: where her cutwater is, her heading, how hard she goes
## (0 at rest). keel: under her middle. Her cutwater hops to the other side as
## she turns to face the other way; the ribbon's end eases across instead.
func lay(id: String, cut: Vector2, keel: Vector2, ang: float, force: float, scale_: float, delta: float) -> void:
	var r: Dictionary = _by.get(id, {})
	var at: Vector2 = cut
	if not r.is_empty():
		var ease_: float = 1.0 - exp(-7.0 * delta)
		r["off"] = (r["off"] as Vector2).lerp(cut - keel, ease_)
		at = keel + (r["off"] as Vector2)
		ang = lerp_angle(float(r["way"]), ang, 1.0 - exp(-11.0 * delta))
		r["way"] = ang
	if not r.is_empty() and ((r["last"] as Vector2).distance_to(at) > JUMP or force <= 0.0):
		r.erase("head")
		_loose.append(r)
		_by.erase(id)
		r = {}
	if force <= 0.0:
		return
	if r.is_empty():
		r = { "pts": [], "last": at, "ang": ang, "way": ang, "off": cut - keel, "along": randf() * 40000.0 }
		_by[id] = r
	var last: Vector2 = r["last"]
	var pts: Array = r["pts"]
	var gone: float = last.distance_to(at)
	if pts.size() < 2 or gone >= STEP:
		var bend: float = wrapf(ang - float(r["ang"]), -PI, PI) / maxf(gone, 1.0) * 150.0
		var was: float = float(pts[pts.size() - 1][7]) if not pts.is_empty() else 0.0
		r["along"] = fposmod(float(r["along"]) + gone, 80000.0) if gone < JUMP else r["along"]
		# (The strokes lean the way the water is thrown: off the outside.)
		pts.append([at.x, at.y, ang, 0.0, force, scale_, r["along"], lerpf(was, clampf(-bend, -1.0, 1.0), 0.35)])
		r["last"] = at
		r["ang"] = ang
	r["head"] = [at.x, at.y, ang, 0.0, force, scale_, float(r["along"]) + (r["last"] as Vector2).distance_to(at), float(pts[pts.size() - 1][7])]


func gone(id: String) -> void:
	if _by.has(id):
		(_by[id] as Dictionary).erase("head")
		_loose.append(_by[id])
		_by.erase(id)


func step(delta: float) -> void:
	var v: PackedVector2Array = PackedVector2Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var col: PackedColorArray = PackedColorArray()
	var ix: PackedInt32Array = PackedInt32Array()
	# Only what is on the screen is built.
	var view: Rect2 = (get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()).grow(160.0)
	for r: Dictionary in _by.values() + _loose:
		var pts: Array = r["pts"]
		for p: Array in pts:
			p[3] = float(p[3]) + delta / LIFE
		while not pts.is_empty() and float(pts[0][3]) >= 1.0:
			pts.pop_front()
		var all: Array = pts
		if r.has("head"):
			all = pts + [r["head"]]
		if all.size() < 2:
			continue
		var seen: Rect2 = Rect2(float(all[0][0]), float(all[0][1]), 0.0, 0.0)
		for k: int in range(0, all.size(), 6):
			seen = seen.expand(Vector2(float(all[k][0]), float(all[k][1])))
		if not view.intersects(seen.expand(Vector2(float(all[-1][0]), float(all[-1][1]))).grow(1.0)):
			continue
		var from: int = v.size()
		for k: int in all.size():
			var p: Array = all[k]
			var age: float = minf(1.0, float(p[3]))
			var sc: float = sqrt(float(p[5]))
			var w: float = (5.0 + OPEN * (1.0 - pow(1.0 - age, 1.9)) * (0.5 + 0.5 * float(p[4]))) * sc
			var n: Vector2 = Vector2(-sin(float(p[2])), cos(float(p[2]))) * w
			var c: Color = Color(age, float(p[4]), 0.5 + 0.5 * float(p[7]), minf(1.0, w / 256.0))
			# (Mesh points are on the same flat sea as the hulls.)
			for s: float in [-1.0, 1.0]:
				v.append(Vector2(float(p[0]), float(p[1])) + n * s)
				uv.append(Vector2(float(p[6]) / 100.0, s))
				col.append(c)
			if k > 0:
				var i: int = from + k * 2
				ix.append_array([i - 2, i - 1, i, i - 1, i + 1, i])
	_loose = _loose.filter(func(r: Dictionary) -> bool: return (r["pts"] as Array).size() > 1)
	_mesh.clear_surfaces()
	if ix.is_empty():
		return
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_INDEX] = ix
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
