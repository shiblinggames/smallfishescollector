class_name Maelstrom
extends Node2D
## THE TWO MAELSTROMS (a port of app/(app)/sea/seaMaelstrom.ts): the
## gauntlets' doors on the campaign's water. Painted as the sea round them is
## (fx/whirl.gdshader; Kong, 2026-12-28: the old painting and its glowing
## layers did not match): a funnel seen from the very angle the islands are,
## so you look down its far wall and its near lip hides what is under it. The lip throws spray, which arcs and falls (GPU particles); the
## theme's spirits rise from (Davy) or sink into (the Don) the eye; the keeper
## (Davy Jones, Don's Ghost) stands at the floor and climbs as you come in.
##
## (No wreckage now: Kong, 2026-10-05, the debris fields "look cheap"; the
## rigid bodies that carried it round the bowl are gone with it.) The hull
## still feels the pull (Boat, whirl).
##
## Everything is quiet from across the water and rouses as the camera nears;
## out of sight it rests.

var info: Dictionary = {}
var gather: bool = false
var why: String = ""
## Whose face may stand in the door (the Don's only once the Throne is down).
var show_keeper: bool = true

## The funnel, as whirl.gdshader has it: how deep, how steeply it falls, and
## how far down the plane a fall of 1 shows. EYE is where its bottom shows.
const DEEP: float = 0.62
const SLANT: float = 1.405
const EYE: float = 0.62
## The painting's half-width, in radii.
const SPAN: float = 1.6
const DEPTH_FAR: float = 0.74
const DEPTH_NEAR: float = 1.14
const SPIRIT_N: int = 40

const THEMES: Dictionary = {
	"davy": { "mid": Color("#18383e"), "deep": Color("#112a33"), "foam": Color("#bfdbd4"), "core": Color("#8cd9d6"),
		"spirit": Color("#9cf0ff"), "speed": 0.5, "rise": true, "face": "davyjones.png" },
	"don": { "mid": Color("#1b322a"), "deep": Color("#12251f"), "foam": Color("#ccc7a3"), "core": Color("#ccad5c"),
		"spirit": Color("#d6b25c"), "speed": 0.4, "rise": false, "face": "donsgauntlet.png" },
}

var _th: Dictionary
var _r: float = 640.0
var _t: float = 0.0
var _g: float = 0.0
var _spd: float = 0.5
var _paint: MeshInstance2D
var _paint_mat: ShaderMaterial
var _turn: float = 0.0
var _keeper: Sprite2D
var _keeper_mat: ShaderMaterial
var _spray: GPUParticles2D
var _spray_h: Node2D
var _spirit_layer: Spirits
var _spirits: Array = []
var _label: Label
var _sub: Label
var _name_holder: Node2D
var _awake: bool = true

static var _mote: Texture2D

const GHOST_SHADER: String = """shader_type canvas_item;
uniform float solid = 0.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 g = min(vec3(1.0), (c.rgb * 0.5 + l * 0.5) * 0.8 + 50.0 / 255.0);
	c.rgb = mix(g, c.rgb, solid);
	float from = mix(0.5, 0.62, solid);
	c.a *= 1.0 - smoothstep(from, 1.0, UV.y);
	COLOR = c * COLOR;
}
"""


func _ready() -> void:
	position = Vector2(float(info["x"]), float(info["y"]))
	z_index = -1
	_r = float(info["r"])
	_th = THEMES.get(str(info.get("id", "davy")), THEMES["davy"])
	_spd = float(_th["speed"])
	_textures()
	var foam: Color = _th["foam"]
	_paint = MeshInstance2D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * _r * SPAN * 2.0
	_paint.mesh = quad
	var white: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	_paint.texture = ImageTexture.create_from_image(white)
	_paint_mat = ShaderMaterial.new()
	_paint_mat.shader = preload("res://game/fx/whirl.gdshader")
	# Its lip is the very water it lies in.
	_paint_mat.set_shader_parameter("u_sea", Chart.sea_at(position, 0.0)[1])
	for k: Array in [["u_mid", "mid"], ["u_deep", "deep"], ["u_foam", "foam"], ["u_eye", "core"]]:
		_paint_mat.set_shader_parameter(k[0], _th[k[1]])
	# They turn opposite ways, each the way it pulls the hull (CampaignWater.whirl).
	_paint_mat.set_shader_parameter("u_flip", -1.0 if str(info.get("id", "")) == "don" else 1.0)
	_paint.material = _paint_mat
	add_child(_paint)
	# Spray off the lip: GPU particles that arc and fall under gravity, in an
	# upright holder (the plane is squashed; the air above it is not).
	_spray_h = Node2D.new()
	_spray_h.scale = Vector2(1.0, 1.0 / Chart.GROUND)
	add_child(_spray_h)
	_spray = GPUParticles2D.new()
	_spray.amount = 70
	_spray.lifetime = 1.1
	_spray.preprocess = 1.0
	_spray.texture = _mote
	_spray.local_coords = true
	_spray.visibility_rect = Rect2(-_r * 2.0, -_r * 2.0, _r * 4.0, _r * 4.0)
	var add: CanvasItemMaterial = CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_spray.material = add
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
	var pts: Image = Image.create(128, 1, false, Image.FORMAT_RGF)
	for k: int in 128:
		var a: float = k / 128.0 * TAU
		var lp: Vector2 = on_wall(a, _r * 0.97)
		pts.set_pixel(k, 0, Color(lp.x, lp.y * Chart.GROUND, 0.0))
	pm.emission_point_texture = ImageTexture.create_from_image(pts)
	pm.emission_point_count = 128
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 24.0
	pm.initial_velocity_min = 90.0
	pm.initial_velocity_max = 220.0
	pm.gravity = Vector3(0, 380, 0)
	pm.radial_accel_min = -40.0
	pm.radial_accel_max = -10.0
	pm.scale_min = 0.18
	pm.scale_max = 0.42
	var g: Gradient = Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	g.colors = PackedColorArray([Color(foam, 0.0), Color(foam, 0.7), Color(foam, 0.0)])
	var gt: GradientTexture1D = GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	_spray.process_material = pm
	_spray_h.add_child(_spray)
	_keeper = Sprite2D.new()
	_keeper.texture = Skipper.tex(str(_th["face"]))
	_keeper.centered = false
	_keeper_mat = ShaderMaterial.new()
	_keeper_mat.shader = _shader(GHOST_SHADER)
	_keeper.material = _keeper_mat
	add_child(_keeper)
	_spirit_layer = Spirits.new()
	_spirit_layer.owner_m = self
	add_child(_spirit_layer)
	for k3: int in SPIRIT_N:
		_spirits.append({ "ang": 0.0, "r": 0.0, "h": 0.0, "age": randf() * 3.0, "life": 2.2 + randf() * 2.2, "size": 8.0 + randf() * 12.0 })
	# The name over it.
	var holder: Node2D = Node2D.new()
	holder.scale = Vector2(1.0, 1.0 / Chart.GROUND)
	holder.position = Vector2(0, _r * 1.28)
	holder.z_index = 6
	add_child(holder)
	_name_holder = holder
	# Lettering on the water: the one ink (the name, its line under in INK_2).
	_label = Kit.lift(Kit.text(holder, str(info.get("name", "")), "heading", Kit.SEA_INK))
	_label.add_theme_font_size_override("font_size", 54)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.resized.connect(func() -> void: _label.position = Vector2(-_label.size.x / 2.0, 0))
	_sub = Kit.lift(Kit.text(holder, "", "small", Kit.INK_2))
	_sub.add_theme_font_size_override("font_size", 30)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.modulate.a = 0.0
	_sub.resized.connect(func() -> void: _sub.position = Vector2(-_sub.size.x / 2.0, 72))


## The night undone for its name (Sea's lift, through CampaignWater): words on
## the water stay bright when the world dims.
func set_lift(c: Color) -> void:
	if _name_holder != null:
		_name_holder.modulate = c


# ── Made once ─────────────────────────────────────────────────────────────────

static func _shader(code: String) -> Shader:
	var s: Shader = Shader.new()
	s.code = code
	return s


static func _textures() -> void:
	if _mote == null:
		_mote = _radial([[0.0, Color(1, 1, 1, 1)], [0.4, Color(1, 1, 1, 0.6)], [1.0, Color(1, 1, 1, 0)]], 32)


static func _radial(stops: Array, size: int = 256) -> GradientTexture2D:
	var g: Gradient = Gradient.new()
	g.offsets = PackedFloat32Array(stops.map(func(s: Array) -> float: return s[0]))
	g.colors = PackedColorArray(stops.map(func(s: Array) -> Color: return s[1]))
	var t: GradientTexture2D = GradientTexture2D.new()
	t.gradient = g
	t.width = size
	t.height = size
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


## A point on the funnel's water: ang round it, rad out from its middle.
func on_wall(ang: float, rad: float) -> Vector2:
	var fall: float = DEEP * pow(maxf(0.0, 1.0 - rad / _r / 1.25), 2.7)
	return Vector2(cos(ang) * rad, sin(ang) * rad + fall * SLANT * _r)


static func depth_k(s: float) -> float:
	return DEPTH_FAR + (DEPTH_NEAR - DEPTH_FAR) * (s + 1.0) / 2.0


# ── Each frame ────────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	_t += delta
	_g = move_toward(_g, 1.0 if gather else 0.0, delta * 2.0)
	if _sub != null:
		# The line under the name eases in and out (lettering on the water
		# never pops); the words change only while it shows something.
		var line: String = why if why != "" else ("Dive alone or with your crew" if gather else "")
		if line != "":
			_sub.text = line
		_sub.modulate.a = Motion.near(_sub.modulate.a, line != "", delta)
	var cam: Camera2D = get_viewport().get_camera_2d()
	var cp: Vector2 = cam.get_screen_center_position() if cam != null else global_position
	# The camera in the world's own units (the world is squashed).
	var world: Node2D = get_parent() as Node2D
	var camw: Vector2 = world.to_local(cp) if world != null else cp
	var off: Vector2 = camw - position
	var on: bool = visible and off.length() < _r * 9.0
	if on != _awake:
		_awake = on
		_spray.emitting = on
	if not on:
		return
	# How roused it is: by how near the camera is.
	var dd: float = off.length()
	var g: float = clampf(1.0 - (dd - _r) / (_r * 1.5), 0.0, 1.0)
	g = maxf(g, _g * 0.8)
	var gg: float = g * g
	var quiet: float = 0.6 if why != "" else 1.0
	var spd: float = _spd * (1.0 + 0.9 * gg) * quiet
	_turn = fposmod(_turn + delta * spd * 0.12, 1.0)
	_paint_mat.set_shader_parameter("u_turn", _turn)
	_paint_mat.set_shader_parameter("u_rouse", gg)
	_spray.amount_ratio = 0.35 + 0.65 * gg
	_spray.speed_scale = 0.8 + 0.5 * gg
	# The keeper stands at the eye and climbs as you come.
	var fpos: Vector2 = Vector2(0.0, _r * EYE)
	_keeper.visible = show_keeper and _keeper.texture != null
	if _keeper.visible:
		var kw: float = _r * 0.52
		var ks: float = kw / float(_keeper.texture.get_width())
		_keeper.scale = Vector2(ks, ks / Chart.GROUND)
		var kh: float = _keeper.texture.get_height() * ks / Chart.GROUND
		_keeper.position = Vector2(fpos.x - kw / 2.0, fpos.y * (1.0 - 0.85 * gg) - (10.0 * sin(_t * 0.8)) / Chart.GROUND - kh)
		_keeper.modulate.a = (0.35 + 0.45 * gg) * (0.85 + 0.15 * sin(_t * 0.9))
	# The spirits.
	var rise: bool = _th["rise"]
	for s: Dictionary in _spirits:
		s["age"] = float(s["age"]) + delta * (1.0 + 0.5 * gg)
		if float(s["age"]) >= float(s["life"]):
			s["age"] = 0.0
			s["life"] = 2.2 + randf() * 2.2
			s["ang"] = randf() * TAU
			s["r"] = _r * (0.08 + randf() * 0.2) if rise else _r * (0.95 + randf() * 0.2)
		var su: float = float(s["age"]) / float(s["life"])
		if rise:
			s["ang"] = float(s["ang"]) - delta * 0.9
			s["r"] = float(s["r"]) + delta * _r * 0.2
			s["h"] = su * su * (220.0 + 180.0 * gg)
			s["a"] = sin(su * PI) * (0.45 + 0.35 * gg)
		else:
			var k2: float = _r / maxf(float(s["r"]), 50.0)
			s["ang"] = float(s["ang"]) + delta * spd * 1.6 * k2
			s["r"] = float(s["r"]) - delta * _r * 0.28
			s["h"] = (1.0 - su) * 36.0
			s["a"] = (0.25 + 0.55 * maxf(0.0, sin(_t * 7.0 + float(s["ang"]) * 3.0))) * sin(su * PI)
	_spirit_layer.queue_redraw()


## The spirits rising out of (or sinking into) the eye.
class Spirits:
	extends Node2D
	var owner_m: Maelstrom

	func _ready() -> void:
		var m: CanvasItemMaterial = CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m
		z_index = 4

	func _draw() -> void:
		var m: Maelstrom = owner_m
		var col: Color = m._th["spirit"]
		for s: Dictionary in m._spirits:
			if not s.has("a"):
				continue
			var ang: float = float(s["ang"])
			var p: Vector2 = m.on_wall(ang, float(s["r"])) - Vector2(0.0, float(s["h"]) / Chart.GROUND)
			var sz: float = float(s["size"]) * Maelstrom.depth_k(sin(ang))
			draw_texture_rect(Maelstrom._mote, Rect2(p - Vector2(sz, sz / Chart.GROUND) / 2.0, Vector2(sz, sz / Chart.GROUND)), false, Color(col, clampf(float(s["a"]), 0.0, 1.0)))
