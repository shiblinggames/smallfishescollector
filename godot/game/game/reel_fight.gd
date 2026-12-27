class_name ReelFight
extends Node2D
## THE FIGHT (Kong, 2026-10-01: "make the reel feel really good; it's the core
## mechanic"). What used to be a still pause between the press and the catch
## card: the fish is played in, on the water, in the same time.
##
## The line is live (game/fishing_line.gd), so it runs to the fish: from where
## the line went in, the fish's shadow is drawn in toward the boat under the
## surface, thrashing against a taut, humming line, the water boiling over
## it, the rod nodding, the reel ratcheting. A PERFECT: the fish breaks the
## surface in a short leap beside the boat, the line following it up, and
## drops back in a splash. A CATCH: it comes up under the hull in a splash.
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
var _boil_t: float = 0.0
var _rod_rot: float = 0.0
var _rod_seen: Sprite2D
var _sc: float = 1.0
var _style: String = "thrash"
var _light: Sprite2D
var _ink: GPUParticles2D
var _arcs: Array = []
var _arc_t: float = 0.0
var _now_at: Vector2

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
	# In under the rod, just off the hull.
	_to = boat.position + Vector2((_at.x - boat.position.x) * 0.35, 38.0)
	_shadow = Sprite2D.new()
	_shadow.texture = fish_art
	if fish_art != null:
		_sc = 64.0 / float(fish_art.get_width())
		if not fish.is_empty():
			_sc *= float(SIZE.get(size_of(fish), 1.0))
			_style = style_of(fish)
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
				boat.field.ring(_at, 90.0, 0.8, 0.8)
		"miss":
			Sound.slack()
		_:
			Sound.reel_clicks(length_s * 0.85)
	if boat.field != null:
		boat.field.ring(_at, 70.0, 1.1, 0.6)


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
	if _rod_seen != null and is_instance_valid(_rod_seen):
		_rod_seen.rotation = _rod_rot


## The rod nods with each pull (looked up afresh: a pose change rebuilds her).
func _nod(amount: float) -> void:
	var rod: Variant = boat.skipper._roles.get("rod")
	if rod == null or not is_instance_valid(rod):
		return
	if rod != _rod_seen:
		_rod_seen = rod
		_rod_rot = (rod as Sprite2D).rotation
	(rod as Sprite2D).rotation = _rod_rot + amount


func _process(delta: float) -> void:
	_t += delta
	var k: float = clampf(_t / maxf(0.05, length_s), 0.0, 1.0)
	var sk: Skipper = boat.skipper
	match result:
		"perfect", "catch":
			# Drawn in: slow against the pull at first, then coming, twisting.
			var e: float = k * k * (3.0 - 2.0 * k)
			var side: Vector2 = (_to - _from_dir()).orthogonal().normalized()
			# It pulls side to side against the line, slowly enough to read.
			var pull: Vector2 = _pull(e, k)
			var here: Vector2 = _at.lerp(_to, e * 0.85) + side * pull.x + (_to - _at).normalized() * pull.y
			var swam: Vector2 = here - _now_at
			_now_at = here
			if _leaper == null:
				_shadow.position = here
				var dir: Vector2 = (_to - _at).normalized() + side * cos(_t * 6.5) * 0.5
				if _style in ["run", "heavy", "glide", "coil"] and swam.length() > 0.4:
					# These point the way they are really going.
					dir = swam.normalized()
				_shadow.flip_h = dir.x < 0.0
				_shadow.rotation = (dir.angle() + PI if dir.x < 0.0 else dir.angle()) * 0.6
				_shadow.scale = Vector2(_sc, _sc) * (0.8 + 0.3 * e)
				_shadow.modulate.a = 0.35 + 0.3 * e
				sk.line_target = _global(here)
				sk.line_slack = 0.0
			else:
				sk.line_target = _leaper.global_position
			_show_dress(here, k)
			_boil_t -= delta
			if _boil_t <= 0.0 and boat.field != null and _leaper == null:
				_boil_t = 0.08
				var big: float = { "skitter": 0.55, "heavy": 2.0, "run": 1.3, "glide": 1.3 }.get(_style, 1.0)
				boat.field.ring(here, (18.0 + 12.0 * e) * big, 0.6, (0.4 + 0.2 * e) * minf(big, 1.4))
			var haul: float = { "heavy": 2.2, "run": 1.5, "skitter": 0.5 }.get(_style, 1.0)
			_nod((sin(_t * 6.5) * 0.02 - 0.04) * (1.0 - e) * haul)
			if result == "perfect" and k > 0.55 and _leaper == null:
				_leap(here)
		"miss":
			# Limp, and gone: the shadow darts off away from the boat.
			var away: Vector2 = (_at - boat.position).normalized()
			_shadow.position = _at + away * 240.0 * k * k
			_shadow.flip_h = away.x < 0.0
			_shadow.modulate.a = 0.35 * (1.0 - k)
			_show_dress(_shadow.position, k)
			sk.line_slack = minf(1.0, k * 2.5)
		_:
			# Snapped: the rod springs, the shadow sinks away.
			_nod(-0.08 * (1.0 - k) * sin(_t * 30.0))
			_shadow.modulate.a = 0.3 * (1.0 - minf(1.0, k * 3.0))
	if k >= 1.0:
		# A crate's splash is CrateSurface's own, as it breaks the surface.
		if result == "catch" and not crate:
			boat.splash(false, _shadow.position)
		queue_free()


func _from_dir() -> Vector2:
	return _at


## A perfect: it breaks the surface in a short leap and drops back, with a
## splash going out and coming down; the line follows it up.
func _leap(at: Vector2) -> void:
	boat.splash(true, at)
	_shadow.visible = false
	_leaper = Sprite2D.new()
	if crate or fish_art == null:
		_leaper.position = at
		add_child(_leaper)
		return
	_leaper.texture = fish_art
	var holder: Node2D = Node2D.new()
	holder.position = at
	holder.scale = Vector2(1.0, 1.0 / Chart.GROUND)
	add_child(holder)
	_leaper.scale = Vector2(_sc, _sc) * 1.1
	var dirx: float = -1.0 if (at.x - boat.position.x) < 0.0 else 1.0
	_leaper.flip_h = dirx < 0.0
	holder.add_child(_leaper)
	var hop: float = length_s * 0.42
	var tw: Tween = create_tween()
	tw.tween_method(func(u: float) -> void:
		_leaper.position = Vector2(dirx * 30.0 * u, -sin(u * PI) * 78.0)
		_leaper.rotation = (-0.75 + 1.5 * u) * dirx, 0.0, 1.0, hop)
	tw.tween_callback(func() -> void:
		boat.splash(true, at + Vector2(dirx * 30.0, 0.0))
		_leaper.visible = false)
