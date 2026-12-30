class_name ReelFight
extends Node2D
## THE FIGHT (Kong, 2026-10-01: "make the reel feel really good; it's the core
## mechanic"). What used to be a still pause between the press and the catch
## card: the fish is played in, on the water, in the same time.
##
## The line is live (game/fishing_line.gd), so it runs to the fish: from where
## the line went in, the fish's shadow is drawn in toward the boat under the
## surface, thrashing against a taut, humming line, the water boiling over
## it, the rod nodding, the reel ratcheting. Then it is LANDED (Kong,
## 2026-12-30: it looked like it was going back into the ocean, then that it
## "flips into the boat kinda weird"): she lifts the rod and it comes up out of
## the water by its mouth, hangs on the line, swings in and is let down behind
## the boat's near side. A PERFECT comes higher, with a gold splash.
## (port_rules fishMouth: which way each picture faces, and where the line ties.)
## A MISS: the line goes limp and the shadow darts away into the deep. A
## SNAG: the line parts with a crack and both halves spring away.
##
## EACH KIND ITS OWN WAY (Kong, 2026-12-26; port_rules fishFights, else by
## size): skitter (tiny: quick darts, small rings), thrash (the plain fight),
## run (tuna, marlin, mackerel: long sweeps across the line), heavy (the
## massive: it drags the line out before it comes), glide (rays, flatfish:
## wide slow circles), coil (eels: it snakes), ink (squid: dark clouds left in
## the water), spark (the Electric Eel), glow (the deep's own lights). A big
## fish is a big shadow, and leaps as one.
##
## Presentation only: the result was decided by the press, and the rules run
## after it as before.

var boat: Boat
var result: String = "catch"
var fish_art: Texture2D
var crate: bool = false
## The species caught (its row), for how it fights and how big it is.
var fish: Dictionary = {}
var length_s: float = 0.62

var _t: float = 0.0
var _at: Vector2
var _to: Vector2
var _shadow: Sprite2D
var _leaper: Sprite2D
## When (0 to 1) it leaves the water.
var _up_at: float = 0.5
var _boil_t: float = 0.0
var _sc: float = 1.0
var _style: String = "thrash"
var _light: Sprite2D
var _ink: GPUParticles2D
var _arcs: Array = []
var _arc_t: float = 0.0
var _now_at: Vector2
var _mouth: Vector2 = Vector2(0.0, 0.5)

const SIZE: Dictionary = { "tiny": 0.62, "small": 0.8, "medium": 1.0, "large": 1.3, "massive": 1.75 }
const GLOW: Color = Color(0.35, 0.95, 0.85)
const SPARK: Color = Color(0.6, 0.88, 1.0)


## How this species comes in.
static func style_of(f: Dictionary) -> String:
	var t: Dictionary = Js.obj(Rules.data().get("fishFights"))
	for s: String in t:
		if (t[s] as Array).has(f.get("name")):
			return s
	match size_of(f):
		"tiny":
			return "skitter"
		"massive":
			return "heavy"
	return "thrash"


## Its size class (the Ancient Deep's have none: by their length).
static func size_of(f: Dictionary) -> String:
	if f.get("size_category") != null:
		return str(f["size_category"])
	var l: float = Js.num(f.get("length_max_in"))
	return "medium" if l <= 0.0 else "tiny" if l < 10.0 else "small" if l < 18.0 else "medium" if l < 40.0 else "large" if l < 100.0 else "massive"


func _ready() -> void:
	z_index = 3
	_at = boat.hook_at()
	_up_at = 0.5 if result == "perfect" else 0.3
	# In under the rod, just off the hull.
	_to = boat.position + Vector2((_at.x - boat.position.x) * 0.35, 38.0)
	_shadow = Sprite2D.new()
	_shadow.texture = fish_art
	if fish_art != null:
		_sc = 64.0 / float(fish_art.get_width())
		if not fish.is_empty():
			_sc *= float(SIZE.get(size_of(fish), 1.0))
			_style = style_of(fish)
	if fish_art != null and not crate:
		var m: Variant = (Rules.data()["fishMouth"] as Dictionary).get(fish_art.resource_path.get_file().get_basename())
		if m != null:
			_mouth = Vector2(float(m[0]), float(m[1]))
	_shadow.scale = Vector2(_sc, _sc) * 0.8
	_shadow.modulate = Color(0.02, 0.06, 0.08, 0.35)
	_shadow.position = _at
	# Under the surface (the sea's under-water layer refracts it).
	if boat.field != null:
		boat.field.under_world.add_child(_shadow)
	else:
		add_child(_shadow)
	_now_at = _at
	_dress()
	var sk: Skipper = boat.skipper
	sk.line_target = _global(_at)
	match result:
		"penalty":
			Sound.snap()
			sk.line_snap_t = sk.line_clock
			if boat.field != null:
				boat.field.drop(_at, 60.0, 1.2)
		"miss":
			Sound.slack()
		_:
			Sound.reel_clicks(length_s * 0.85)
	if boat.field != null:
		boat.field.drop(_at, 46.0, 1.5)


func _global(world: Vector2) -> Vector2:
	return boat.get_parent().to_global(world)


## What it carries: a squid's ink, the deep's light.
func _dress() -> void:
	var under: Node = boat.field.under_world if boat.field != null else self
	if _style == "ink":
		_ink = GPUParticles2D.new()
		_ink.amount = 26
		_ink.lifetime = 1.5
		_ink.local_coords = false
		_ink.texture = Glow.radial(64, Color.WHITE)
		var m: ParticleProcessMaterial = ParticleProcessMaterial.new()
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		m.emission_sphere_radius = 9.0
		m.gravity = Vector3.ZERO
		m.spread = 180.0
		m.initial_velocity_min = 6.0
		m.initial_velocity_max = 26.0
		m.damping_min = 8.0
		m.damping_max = 14.0
		m.scale_min = 0.5
		m.scale_max = 1.0
		var grow: Curve = Curve.new()
		grow.add_point(Vector2(0.0, 0.35))
		grow.add_point(Vector2(1.0, 1.0))
		var gt: CurveTexture = CurveTexture.new()
		gt.curve = grow
		m.scale_curve = gt
		var g: Gradient = Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.15, 0.6, 1.0])
		g.colors = PackedColorArray([Color(0.03, 0.02, 0.07, 0.0), Color(0.03, 0.02, 0.07, 0.75), Color(0.05, 0.04, 0.1, 0.45), Color(0.06, 0.05, 0.12, 0.0)])
		var ramp: GradientTexture1D = GradientTexture1D.new()
		ramp.gradient = g
		m.color_ramp = ramp
		_ink.process_material = m
		_ink.position = _at
		under.add_child(_ink)
	elif _style == "glow" or _style == "spark":
		_light = Sprite2D.new()
		_light.texture = Glow.radial(128, GLOW if _style == "glow" else SPARK)
		var add: CanvasItemMaterial = CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_light.material = add
		_light.position = _at
		_light.modulate.a = 0.0
		add_child(_light)


## Where the pull takes it off the straight way in: across the line, and
## along it (negative: back out to sea). e, how far it has come.
func _pull(e: float, k: float) -> Vector2:
	var left: float = 1.0 - e
	match _style:
		"skitter":
			return Vector2(sin(_t * 17.0) * 9.0 + sin(_t * 29.0) * 4.0, sin(_t * 23.0) * 4.0) * left
		"run":
			return Vector2(sin(k * TAU * 1.25) * 62.0 * left, -10.0 * sin(k * PI))
		"heavy":
			return Vector2(sin(_t * 3.6) * 9.0 * left, -78.0 * sin(minf(1.0, k / 0.62) * PI) * left)
		"glide":
			return Vector2(sin(k * TAU * 1.1) * 36.0, (cos(k * TAU * 1.1) - 1.0) * 17.0) * left
		"coil":
			return Vector2(sin(_t * 10.0) * 17.0 + sin(_t * 5.0) * 8.0, 0.0) * left
		"ink":
			# In pulses, as squid swim.
			return Vector2(sin(_t * 4.0) * 12.0, -16.0 * absf(sin(_t * 7.0))) * left
	return Vector2(sin(_t * 6.5) * 11.0 * left, 0.0)


func _show_dress(at: Vector2, k: float) -> void:
	if _ink != null:
		_ink.position = at
		_ink.emitting = k < 0.8
	if _light != null:
		_light.position = at
		var up: float = smoothstep(0.0, 0.15, k) * (1.0 - smoothstep(0.85, 1.0, k))
		var beat: float = 0.75 + 0.25 * sin(_t * 5.0) if _style == "glow" else 0.35 + 0.3 * randf()
		if _style == "spark" and GameSettings.calm():
			beat = 0.3
		_light.modulate.a = up * beat * (0.5 if _style == "glow" else 0.8)
		_light.scale = Vector2(1.0, 0.6) * (1.0 if _style == "glow" else 1.15)
	if _style == "spark":
		_arc_t -= get_process_delta_time()
		if _arc_t <= 0.0:
			_arc_t = 0.16 if GameSettings.calm() else 0.07
			_arcs.clear()
			for i: int in 4 if k < 0.9 else 0:
				var a: float = randf() * TAU
				var p: Vector2 = at + Vector2.from_angle(a) * 10.0
				var line: PackedVector2Array = PackedVector2Array([p])
				for s: int in randi_range(3, 5):
					p += Vector2.from_angle(a + randf_range(-0.9, 0.9)) * randf_range(7.0, 14.0) * Vector2(1.0, 0.65)
					line.append(p)
				_arcs.append(line)
			queue_redraw()


func _draw() -> void:
	for line: PackedVector2Array in _arcs:
		draw_polyline(line, Color(SPARK, 0.3), 5.0, true)
		draw_polyline(line, Color(0.93, 0.98, 1.0, 0.9), 1.6, true)


func _exit_tree() -> void:
	if _ink != null and is_instance_valid(_ink) and _ink.is_inside_tree():
		# The cloud stays in the water, and thins.
		_ink.emitting = false
		_ink.get_tree().create_timer(_ink.lifetime).timeout.connect(_ink.queue_free)
	if _shadow != null and is_instance_valid(_shadow):
		_shadow.queue_free()


## The rod nods with each pull, the line's end with it.
func _nod(amount: float) -> void:
	boat.skipper.rod_pull = amount


func _process(delta: float) -> void:
	_t += delta
	var k: float = clampf(_t / maxf(0.05, length_s), 0.0, 1.0)
	var sk: Skipper = boat.skipper
	match result:
		"perfect", "catch":
			# Drawn in: slow against the pull at first, then coming, twisting.
			var ks: float = k if crate else minf(1.0, k / _up_at)
			var e: float = ks * ks * (3.0 - 2.0 * ks)
			var side: Vector2 = (_to - _from_dir()).orthogonal().normalized()
			# It pulls side to side against the line, slowly enough to read.
			# (A fish comes up well short of the hull, so its way in is seen.)
			var pull: Vector2 = _pull(e, ks)
			var here: Vector2 = _at.lerp(_to, e * (0.85 if crate else 0.3)) + side * pull.x + (_to - _at).normalized() * pull.y
			var swam: Vector2 = here - _now_at
			_now_at = here
			if _leaper == null:
				_shadow.position = here
				var dir: Vector2 = (_to - _at).normalized() + side * cos(_t * 6.5) * 0.5
				if _style in ["run", "heavy", "glide", "coil"] and swam.length() > 0.4:
					# These point the way they are really going.
					dir = swam.normalized()
				_shadow.flip_h = (dir.x < 0.0) == (_mouth.x > 0.5)
				_shadow.rotation = (dir.angle() + PI if dir.x < 0.0 else dir.angle()) * 0.6
				_shadow.scale = Vector2(_sc, _sc) * (0.8 + 0.3 * e)
				_shadow.modulate.a = 0.35 + 0.3 * e
				sk.line_target = _global(here)
				sk.line_slack = 0.0
			else:
				sk.line_target = Vector2(_leaper.global_position.x, minf(_leaper.global_position.y, _rail()))
			_show_dress(here, 1.0 if _leaper != null else ks)
			_boil_t -= delta
			if _boil_t <= 0.0 and boat.field != null and _leaper == null:
				_boil_t = 0.2
				var big: float = { "skitter": 0.55, "heavy": 2.0, "run": 1.3, "glide": 1.3 }.get(_style, 1.0)
				boat.field.drop(here, (20.0 + 12.0 * e) * big, 0.9, 0.55 + 0.25 * e)
			var haul: float = { "heavy": 2.2, "run": 1.5, "skitter": 0.5 }.get(_style, 1.0)
			if _leaper == null or crate:
				_nod((sin(_t * 6.5) * 0.02 - 0.04) * (1.0 - e) * haul)
			if _leaper == null and k >= _up_at and (result == "perfect" or not crate):
				_leap(here)
		"miss":
			# Limp, and gone: the shadow darts off away from the boat.
			var away: Vector2 = (_at - boat.position).normalized()
			_shadow.position = _at + away * 240.0 * k * k
			_shadow.flip_h = (away.x < 0.0) == (_mouth.x > 0.5)
			_shadow.modulate.a = 0.35 * (1.0 - k)
			_show_dress(_shadow.position, k)
			sk.line_slack = minf(1.0, k * 2.5)
		_:
			# Snapped: the rod springs, the shadow sinks away.
			_nod(-0.08 * (1.0 - k) * sin(_t * 30.0))
			_shadow.modulate.a = 0.3 * (1.0 - minf(1.0, k * 3.0))
	if k >= 1.0:
		queue_free()


func _from_dir() -> Vector2:
	return _at


## The top of the boat's near side (global y), at the bow where it comes in.
func _rail() -> float:
	var sk: Skipper = boat.skipper
	return sk.to_global(sk.sheet_point("wait", Vector2(368, 640))).y


## Nothing of it is drawn under this line: the water it is coming out of, then
## the side of the boat it is let down behind.
const CUT: String = """shader_type canvas_item;
uniform float under = 1000000.0;
varying float gy;
void vertex() { gy = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y; }
void fragment() { if (gy > under) { discard; } }"""
static var _cut: Shader


## Lifted out by the mouth, swung in on the line, and let down into the boat.
func _leap(at: Vector2) -> void:
	var perfect: bool = result == "perfect"
	boat.splash(perfect, at)
	_shadow.visible = false
	_leaper = Sprite2D.new()
	if crate or fish_art == null:
		_leaper.position = at
		add_child(_leaper)
		return
	_leaper.texture = fish_art
	if _cut == null:
		_cut = Shader.new()
		_cut.code = CUT
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _cut
	_leaper.material = mat
	# It turns about its mouth, and hangs with the rest of it plumb below.
	var size: Vector2 = fish_art.get_size()
	var body: Vector2 = (Vector2(0.5, 0.5) - _mouth) * size
	_leaper.offset = body
	var plumb: float = PI / 2.0 - body.angle()
	var holder: Node2D = Node2D.new()
	holder.scale = Vector2(1.0, 1.0 / Chart.GROUND)
	add_child(holder)
	holder.add_child(_leaper)
	var out: float = _sc * 1.1
	# However big, it clears the side as it comes over.
	var home: float = minf(out, minf(34.0 / maxf(1.0, body.length()), 74.0 / maxf(size.x, size.y)))
	var dirx: float = -1.0 if (at.x - boat.position.x) < 0.0 else 1.0
	var from: Vector2 = (at - boat.position) * Vector2(1.0, Chart.GROUND)
	var top: float = -66.0 if perfect else -58.0
	var lift: float = deg_to_rad(33.0 if perfect else 27.0)
	var pull0: float = boat.skipper.rod_pull
	var water_y: float = _global(at).y
	var fly: Callable = func(u: float) -> void:
		# Off her as she sails: it lands in the boat wherever she is by then.
		holder.position = boat.position
		var x: float = lerpf(from.x, dirx * 62.0, smoothstep(0.0, 0.5, u))
		x = lerpf(x, dirx * 36.0, smoothstep(0.4, 0.76, u))
		var y: float = lerpf(from.y + 4.0, top, sin(minf(1.0, u / 0.46) * PI / 2.0))
		var down: float = clampf((u - 0.7) / 0.3, 0.0, 1.0)
		y = lerpf(y, 22.0, down * down)
		_leaper.position = Vector2(x, y)
		# Its tail trails out behind the swing, then comes under it; it kicks.
		var trail: float = 0.5 * smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.4, 0.82, u)) - 0.16 * sin(clampf((u - 0.62) / 0.38, 0.0, 1.0) * PI)
		var kick: float = 0.13 * sin(_t * 27.0) * (1.0 - smoothstep(0.65, 0.95, u))
		_leaper.rotation = plumb - dirx * trail + kick
		_leaper.scale = Vector2.ONE * lerpf(out, home, smoothstep(0.05, 0.5, u))
		mat.set_shader_parameter("under", lerpf(water_y, _rail(), smoothstep(0.5, 0.66, u)))
		# Up with the rod, and down to where she holds it resting.
		boat.skipper.rod_pull = lerpf(lerpf(pull0, lift, smoothstep(0.0, 0.42, u)), deg_to_rad(Skipper.REST_OVER_WAIT), smoothstep(0.6, 1.0, u))
	fly.call(0.0)
	var tw: Tween = create_tween()
	tw.tween_method(fly, 0.0, 1.0, length_s * (1.0 - _up_at) * 0.96)
	tw.tween_callback(func() -> void:
		_leaper.visible = false
		# She takes the weight: a ring off the hull.
		if boat.field != null:
			boat.field.drop(boat.position + Vector2(dirx * 20.0, 34.0), 70.0, 1.3, 0.6))
