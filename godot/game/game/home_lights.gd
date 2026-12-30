class_name HomeLights
extends Node2D
## THE CASTLE'S LIGHTS (Kong, 2026-12-29: the whole island lit at night, for a
## home with everything built). Strings of bulbs hang between its towers day and
## night; after dark every window is lit, a lantern burns by each building,
## along the path and on the dock, and the water round the shore is warm with
## it. Nothing moves and nothing is paid for: it is there to be seen from the
## sea. (port_rules homeWorks.lanterns: where they burn, in parts of the island.)

const WARM: Color = Color(1.0, 0.66, 0.3)
## The strings, in the castle picture's own pixels: from, to, how far it hangs.
const STRINGS: Array = [
	[Vector2(647, 259), Vector2(800, 389), 34.0], [Vector2(949, 389), Vector2(1045, 768), 60.0],
	[Vector2(192, 455), Vector2(14, 797), 60.0], [Vector2(407, 457), Vector2(387, 240), 0.0],
]

var _lit: Sprite2D
var _bulbs: Node2D
var _pools: Node2D
var _lamp: PointLight2D


## Put up, or taken away, by the house that stands.
static func place(o: Sea) -> void:
	if o._home_lights != null and is_instance_valid(o._home_lights):
		o._home_lights.queue_free()
	o._home_lights = null
	if o._home_house == null or not is_instance_valid(o._home_house) or not HomeWorks.has(o.session.store, "lights"):
		return
	var l: HomeLights = HomeLights.new()
	o._home_lights = l
	l._hang(o)


func _hang(o: Sea) -> void:
	var add: CanvasItemMaterial = CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	# On the house itself, so it keeps the house's place among what stands there.
	var house: Sprite2D = o._home_house
	house.add_child(self)
	_lit = Sprite2D.new()
	_lit.texture = Skipper.tex("sea/home-house-6-lit.png")
	_lit.offset = house.offset
	_lit.material = add
	add_child(_lit)
	var size: Vector2 = house.texture.get_size()
	var corner: Vector2 = Vector2(-size.x / 2.0, -size.y)
	var pts: PackedVector2Array = []
	for s: Array in STRINGS:
		var rope: Line2D = Line2D.new()
		rope.width = 2.5
		rope.default_color = Color(0.13, 0.1, 0.09)
		var a: Vector2 = corner + s[0]
		var b: Vector2 = corner + s[1]
		var n: int = maxi(4, int(a.distance_to(b) / 26.0))
		for k: int in n + 1:
			var t: float = float(k) / n
			var p: Vector2 = a.lerp(b, t) + Vector2(0, 4.0 * t * (1.0 - t) * float(s[2]))
			rope.add_point(p)
			if k > 0 and k < n:
				pts.append(p + Vector2(0, 5))
		add_child(rope)
	for p: Vector2 in pts:
		var bulb: Sprite2D = _glow(p, 9.0, Color(1.0, 0.93, 0.72))
		bulb.texture = Glow.radial(32, Color.WHITE)
		add_child(bulb)
	_bulbs = Node2D.new()
	add_child(_bulbs)
	for p: Vector2 in pts:
		_bulbs.add_child(_glow(p, 34.0, Color(WARM, 0.6), add))
	# The lanterns stand on the island, not on the house.
	var port: Dictionary = Chart.port("home")
	var d: float = float(port["r"]) * 2.0
	# (Off the world's squash, so squashed here: what stands stays upright.)
	var flat: Vector2 = Vector2(1.0, Chart.GROUND)
	var c: Vector2 = Vector2(float(port["x"]), float(port["y"])) * flat
	# (Posts and glows keep their size on the bigger island.)
	var sz: float = 920.0
	_pools = Node2D.new()
	_pools.top_level = true
	_pools.position = c
	_pools.z_index = 1
	add_child(_pools)
	for at: Array in HomeWorks.cfg()["lanterns"]:
		var w: Vector2 = (Vector2(float(at[0]), float(at[1])) / 100.0 - Vector2(0.5, 0.5)) * d * flat
		var post: Line2D = Line2D.new()
		post.top_level = true
		post.z_index = 1
		post.width = sz * 0.004
		post.default_color = Color(0.2, 0.13, 0.09)
		post.points = [c + w, c + w - Vector2(0, sz * 0.032)]
		add_child(post)
		_pools.add_child(_glow(w, sz * 0.15, Color(WARM, 0.26), add))
		_pools.add_child(_glow(w - Vector2(0, sz * 0.034), sz * 0.024, Color(1.0, 0.84, 0.5), add))
	_lamp = PointLight2D.new()
	_lamp.texture = Glow.radial(256, Kit.LAMP, true)
	_lamp.texture_scale = d * 1.2 / 256.0
	_lamp.color = Kit.LAMP
	_lamp.top_level = true
	_lamp.position = c + Vector2(0, d * 0.02)
	add_child(_lamp)
	night(0.0)


func _glow(at: Vector2, wide: float, col: Color, mat: Material = null) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.texture = Glow.radial(64, Color.WHITE)
	s.scale = Vector2.ONE * wide / float(s.texture.get_width())
	s.position = at
	s.modulate = col
	s.material = mat
	return s


## How dark it is (0 to 1). (Unshaded, so the night does not dim them.)
func night(dark: float) -> void:
	var on: bool = dark > 0.02
	for n: CanvasItem in [_lit, _bulbs, _pools]:
		n.visible = on
		n.modulate = Color(1, 1, 1, dark)
	_lamp.visible = on
	_lamp.energy = dark * 0.85


## Where the shore's water shines with it.
static func on_water() -> Array:
	var port: Dictionary = Chart.port("home")
	var d: float = float(port["r"]) * 2.0
	var c: Vector2 = Vector2(float(port["x"]), float(port["y"]))
	return [c + Vector2(-0.3, 0.34) * d, c + Vector2(0.02, 0.46) * d, c + Vector2(0.4, 0.34) * d]
