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


## A LightOccluder2D hugging this sprite's painted shape (a child of it, so it
## takes the sprite's transform).
static func trace(s: Sprite2D) -> void:
	var tex: Texture2D = Lit.diffuse(s.texture)
	if tex == null:
		return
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
	var size: Vector2 = tex.get_size()
	var shift: Vector2 = (-size / 2.0 if s.centered else Vector2.ZERO) + s.offset
	for p: PackedVector2Array in _polys[key]:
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
