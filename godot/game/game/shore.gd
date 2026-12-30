class_name Shore
extends RefCounted
## WHERE THE LAND IS (Godot over the web baseline, 2026-10-01): every island's
## painted plate traced into a LightOccluder2D, so Godot's 2D signed distance
## field knows the true shoreline. The water shader reads it for the shallows'
## colour, the foam lapping each beach, and the long shadows islands throw at
## dusk; the sun's shadows reach the boats through the same occluders.
##
## Traced from the plate's own alpha, so the shore is the painting's, not the
## collision circle's. Traced once per picture and cached.

static var _polys: Dictionary = {}


## The painted ground of a picture, in its own pixels.
static func _outline(tex: Texture2D) -> Array:
	var key: String = tex.resource_path
	if not _polys.has(key):
		var img: Image = tex.get_image()
		var out: Array = []
		if img != null:
			if img.is_compressed():
				img.decompress()
			# Traced from a coarse copy (a twelfth): the ground survives and the
			# thin things standing on it (palms, masts, spars) average away, so
			# the shore follows the land and not the treetops.
			var small: Image = img.duplicate()
			small.resize(maxi(8, img.get_width() / 12), maxi(8, img.get_height() / 12), Image.INTERPOLATE_BILINEAR)
			var bm: BitMap = BitMap.new()
			bm.create_from_image_alpha(small, 0.62)
			var k: Vector2 = Vector2(img.get_width(), img.get_height()) / Vector2(small.get_width(), small.get_height())
			for poly: PackedVector2Array in bm.opaque_to_polygons(Rect2i(Vector2i.ZERO, small.get_size()), 1.5):
				var p: PackedVector2Array = PackedVector2Array()
				for v: Vector2 in poly:
					p.append(v * k)
				if p.size() >= 3:
					out.append(p)
		_polys[key] = out
	return _polys[key]


## A LightOccluder2D hugging this sprite's painted shape (a child of it, so it
## takes the sprite's transform).
static func trace(s: Sprite2D) -> void:
	var tex: Texture2D = Lit.diffuse(s.texture)
	if tex == null:
		return
	var size: Vector2 = tex.get_size()
	var shift: Vector2 = (-size / 2.0 if s.centered else Vector2.ZERO) + s.offset
	for p: PackedVector2Array in _outline(tex):
		var o: LightOccluder2D = LightOccluder2D.new()
		var op: OccluderPolygon2D = OccluderPolygon2D.new()
		var moved: PackedVector2Array = PackedVector2Array()
		for v: Vector2 in p:
			moved.append(v + shift)
		op.polygon = moved
		op.cull_mode = OccluderPolygon2D.CULL_DISABLED
		o.occluder = op
		o.sdf_collision = true
		s.add_child(o)


## THE COAST A HULL SAILS ALONG (Kong, 2026-12-30: docking "feels very rigid").
## An island used to be a circle to the hull and one ring of water to its dock;
## it is its painted outline now, on the sea's plane, and the outline let out by
## a hull's room (`clear`), so she follows the real shore and may tie up
## anywhere along it. land: a port or an isle of the rules. Worked out once for
## where and how big it is (the home island grows).
static var _coasts: Dictionary = {}


## { rings: [PackedVector2Array], box: Rect2 } of the land let out by `clear`.
static func coast(land: Dictionary, clear: float) -> Dictionary:
	if land.has("on"):
		return coast(Chart.port(str(land["on"])), clear)
	var key: String = "%s %s %s %s %s" % [land.get("id", ""), land["x"], land["y"], land["r"], clear]
	if _coasts.has(key):
		return _coasts[key]
	var c: Vector2 = Vector2(float(land["x"]), float(land["y"]))
	var r: float = float(land["r"])
	var out: Array = []
	var pl: Dictionary = Js.obj(land.get("plate"))
	var tex: Texture2D = Lit.diffuse(Lit.tex(str(pl["art"]))) if pl.has("art") else null
	if tex != null:
		# As SeaPorts.draw_port and the isles lay the plate.
		var size: Vector2 = tex.get_size()
		var sc: float = r * 2.0 * float(pl.get("width", 1.0)) / size.x
		var mid: Vector2 = c + Vector2(0, (0.5 - float(pl.get("water", 0.42))) * size.y * sc / Chart.GROUND)
		for p: PackedVector2Array in _outline(tex):
			var ring: PackedVector2Array = PackedVector2Array()
			for v: Vector2 in p:
				ring.append(mid + (v - size / 2.0) * Vector2(sc, sc / Chart.GROUND))
			# (Specks of loose rock are not land.)
			var b: Rect2 = _box(ring)
			if b.size.x > minf(r * 0.3, 60.0):
				out.append(ring)
	if out.is_empty():
		var round_: PackedVector2Array = PackedVector2Array()
		for i: int in 48:
			round_.append(c + Vector2.from_angle(i * TAU / 48.0) * r * Chart.SHORE)
		out = [round_]
	if clear > 0.0:
		# Let out further than asked and drawn back in, so a nick in the coast too
		# small for a hull is filled, and she slides by instead of catching in it.
		# (plate.nick: less filled, where there is an inlet to sail up.)
		var nick: float = float(pl.get("nick", NICK))
		var wide: Array = []
		for ring: PackedVector2Array in out:
			for q: PackedVector2Array in _grown(ring, clear + nick):
				wide.append_array(_grown(q, -nick))
		out = wide
	var box: Rect2 = _box(out[0])
	for ring: PackedVector2Array in out:
		box = box.merge(_box(ring))
	_coasts[key] = { "rings": out, "box": box }
	return _coasts[key]


const NICK: float = 160.0


## A ring let out (or in) by `by`: its coast only, a hole inside it filled.
static func _grown(ring: PackedVector2Array, by: float) -> Array:
	var got: Array = Geometry2D.offset_polygon(ring, by, Geometry2D.JOIN_ROUND)
	if got.is_empty():
		return []
	got.sort_custom(func(a: PackedVector2Array, b: PackedVector2Array) -> bool: return _box(a).get_area() > _box(b).get_area())
	var way: bool = Geometry2D.is_polygon_clockwise(got[0])
	return got.filter(func(q: PackedVector2Array) -> bool: return Geometry2D.is_polygon_clockwise(q) == way)


static func _box(ring: PackedVector2Array) -> Rect2:
	var b: Rect2 = Rect2(ring[0], Vector2.ZERO)
	for v: Vector2 in ring:
		b = b.expand(v)
	return b


static func inside(land: Dictionary, at: Vector2, clear: float) -> bool:
	var k: Dictionary = coast(land, clear)
	if not (k["box"] as Rect2).has_point(at):
		return false
	for ring: PackedVector2Array in k["rings"]:
		if Geometry2D.is_point_in_polygon(at, ring):
			return true
	return false


## The nearest point to `at` on the coast let out by `clear`.
static func nearest(land: Dictionary, at: Vector2, clear: float) -> Vector2:
	var best: Vector2 = at
	var bd: float = INF
	for ring: PackedVector2Array in coast(land, clear)["rings"]:
		for i: int in ring.size():
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(at, ring[i], ring[(i + 1) % ring.size()])
			var d: float = q.distance_squared_to(at)
			if d < bd:
				bd = d
				best = q
	return best


## How far `at` is from the painted land (less than nothing ashore).
static func gap(land: Dictionary, at: Vector2) -> float:
	var d: float = nearest(land, at, 0.0).distance_to(at)
	return -d if inside(land, at, 0.0) else d


## The same, but only worked out if it can be under `most` (else INF).
static func gap_within(land: Dictionary, at: Vector2, most: float) -> float:
	return gap(land, at) if (coast(land, 0.0)["box"] as Rect2).grow(most).has_point(at) else INF


const FOOT_COLS: int = 64
static var _feet: Dictionary = {}


## A STANDING ROCK'S FOOT: down each column of its picture, how far down it is
## painted and where it starts, as shares of the height; and the first of them as
## a strip the shader reads (fx/rock_foot.gdshader). gap: the columns (shares of
## the width) that hang over open water and have no foot (the arch's passage).
static func foot_of(tex: Texture2D, gap: Vector2 = Vector2.ZERO) -> Dictionary:
	var key: String = tex.resource_path
	if _feet.has(key):
		return _feet[key]
	var img: Image = tex.get_image()
	if img.is_compressed():
		img.decompress()
	var w: int = img.get_width()
	var h: int = img.get_height()
	var low: PackedFloat32Array = PackedFloat32Array()
	var top: PackedFloat32Array = PackedFloat32Array()
	for i: int in FOOT_COLS:
		var x: int = clampi(int((i + 0.5) / FOOT_COLS * w), 0, w - 1)
		var a: float = -1.0
		var b: float = -1.0
		for y: int in range(h - 1, -1, -2):
			if img.get_pixel(x, y).a > 0.5:
				a = float(y + 1) / h
				break
		for y: int in range(0, h, 2):
			if img.get_pixel(x, y).a > 0.5:
				b = float(y) / h
				break
		var at: float = (i + 0.5) / FOOT_COLS
		if at > gap.x and at < gap.y:
			a = -1.0
		low.append(a)
		top.append(b)
	var strip: Image = Image.create(FOOT_COLS, 1, false, Image.FORMAT_RF)
	for i: int in FOOT_COLS:
		# Over open water: a foot far below, so nothing there is wet.
		strip.set_pixel(i, 0, Color(low[i] if low[i] >= 0.0 else 3.0, 0, 0))
	_feet[key] = { "low": low, "top": top, "strip": ImageTexture.create_from_image(strip) }
	return _feet[key]


## The ground a standing rock covers, for the sea to lap round: a band along
## its foot, not the whole tall picture (which would lap round its peak).
static func trace_foot(s: Sprite2D, gap: Vector2 = Vector2.ZERO) -> void:
	var f: Dictionary = foot_of(s.texture, gap)
	var size: Vector2 = s.texture.get_size()
	var low: PackedFloat32Array = f["low"]
	var top: PackedFloat32Array = f["top"]
	var shift: Vector2 = -size / 2.0 + s.offset
	var deep: float = size.x * 0.16
	var i: int = 0
	while i < FOOT_COLS:
		if low[i] < 0.0:
			i += 1
			continue
		var j: int = i
		while j < FOOT_COLS and low[j] >= 0.0:
			j += 1
		var near: PackedVector2Array = PackedVector2Array()
		var far: PackedVector2Array = PackedVector2Array()
		for k: int in range(i, j, 3):
			var x: float = (k + 0.5) / FOOT_COLS * size.x
			var y: float = low[k] * size.y - 6.0
			near.append(Vector2(x, y) + shift)
			far.append(Vector2(x, maxf(top[k] * size.y + 4.0, y - deep)) + shift)
		far.reverse()
		near.append_array(far)
		if near.size() >= 6:
			var o: LightOccluder2D = LightOccluder2D.new()
			var op: OccluderPolygon2D = OccluderPolygon2D.new()
			op.polygon = near
			op.cull_mode = OccluderPolygon2D.CULL_DISABLED
			o.occluder = op
			o.sdf_collision = true
			s.add_child(o)
		i = j
