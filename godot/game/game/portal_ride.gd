class_name PortalRide
extends Node
## THROUGH A PORTAL (Kong, 2026-12-28: "a satisfying animation when you use
## them"), for the Home Portal, the Ways Home, the recall and every other
## passage. The well wakes and draws her round and in, faster and smaller,
## until the light has her; the water closes over the view and rushes past; it
## opens on where she is going, and she is thrown up out of a well there, with
## the sea off both sides. About two and a half seconds, and she has her helm
## as soon as she lands. Where there is no well to take her, one opens.

const IN: float = 0.95
const CLOSE: float = 0.30
const RUSH: float = 0.42
const OPEN: float = 0.42
const UP: float = 0.55
const PASSAGE: Shader = preload("res://game/fx/passage.gdshader")

var sea: Sea
var _veil: ColorRect
var _mat: ShaderMaterial
var _run: float = 0.0
var _speed: float = 1.0


func _process(delta: float) -> void:
	_run += delta * _speed
	if _mat != null:
		_mat.set_shader_parameter("u_run", _run)


static func go(o: Sea, x: float, y: float, accent: Color) -> void:
	var me: PortalRide = PortalRide.new()
	me.sea = o
	o.add_child(me)
	await me._ride(Vector2(x, y), accent)
	me.queue_free()


func _ride(to: Vector2, accent: Color) -> void:
	var b: Boat = sea._boat
	b.velocity = Vector2.ZERO
	b.target = null
	b.hold_still = true
	_veil = ColorRect.new()
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_mat = ShaderMaterial.new()
	_mat.shader = PASSAGE
	_mat.set_shader_parameter("u_glow", accent)
	_mat.set_shader_parameter("u_size", sea.get_viewport_rect().size)
	_veil.material = _mat
	sea._room_layer.add_child(_veil)
	Rumble.buzz([14, 60, 22, 60, 30])
	Sound.portal()

	# Drawn in: round and round, quicker the nearer the middle.
	var well: WellPaint = _well_here(b.position)
	var own: bool = well == null
	if own:
		well = _open_well(b.position, accent)
	var mid: Vector2 = _at(well)
	var from: Vector2 = b.position - mid
	if from.length() < 60.0:
		from = Vector2(-b.facing() * 60.0, 0.0)
	_motes(mid, accent)
	var tw: Tween = create_tween()
	tw.tween_method(func(t: float) -> void:
		var e: float = t * t
		b.position = b.position.lerp(mid + from.rotated(e * TAU * 1.35) * (1.0 - e), 0.35 + 0.65 * t)
		b.scale = Vector2.ONE * lerpf(1.0, 0.16, e * t)
		b.modulate = Color.WHITE.lerp(accent.lightened(0.5), e * 0.8)
		# She turns with the water: the side she shows is the way she goes.
		var going: float = cos(from.angle() + e * TAU * 1.35 + PI / 2.0)
		if absf(going) > 0.25 and signf(going) != b.facing():
			b.face_to(going)
		well.rush = e
		sea.punch_at = mid
		sea.punch = 0.38 * e, 0.0, 1.0, IN)
	await tw.finished
	b.visible = false
	sea._field.ring(mid, 170.0, 1.4, 0.9)
	Sound.whoosh()

	# The water closes over the view, and rushes by.
	_mat.set_shader_parameter("u_at", _on_screen(mid))
	_speed = 1.6
	await _slide("u_cover", 0.0, 1.35, CLOSE, Tween.EASE_IN)
	sea.punch = 0.0
	well.rush = 0.0
	if own:
		well.queue_free()
	_mat.set_shader_parameter("u_at", sea.get_viewport_rect().size / 2.0)
	_mat.set_shader_parameter("u_cover", 3.0)
	b.position = to
	b.velocity = Vector2.ZERO
	b.target = null
	sea._camera.position = Vector2(to.x, to.y * Chart.GROUND)
	sea._camera.reset_smoothing()
	sea._trader_cell = ""
	var out: WellPaint = _open_well(to, accent)
	out.rush = 1.0
	await get_tree().create_timer(RUSH).timeout

	# And opens where she comes up.
	_slide("u_hole", 0.0, 1.5, OPEN, Tween.EASE_IN)
	await get_tree().create_timer(OPEN * 0.45).timeout
	b.visible = true
	b.scale = Vector2.ONE * 0.2
	b.modulate = accent.lightened(0.5)
	Rumble.buzz([0, 30, 20, 60])
	Sound.splash()
	b._spray(true)
	sea._field.ring(to, 260.0, 2.0, 1.0)
	var up: Tween = create_tween().set_parallel()
	up.tween_property(b, "scale", Vector2.ONE, UP).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	up.tween_property(b, "modulate", Color.WHITE, UP)
	# Thrown clear of the water, and down on it again.
	up.tween_method(func(t: float) -> void: b.position = to - Vector2(0.0, sin(t * PI) * 90.0), 0.0, 1.0, UP)
	await up.finished
	b.position = to
	b.scale = Vector2.ONE
	b.modulate = Color.WHITE
	b.hold_still = false
	sea._field.ring(to, 190.0, 1.8, 0.8)
	_veil.queue_free()
	_mat = null
	# The well shuts behind her in its own time.
	var shut: Tween = out.create_tween()
	shut.tween_property(out, "scale", Vector2.ONE * 0.05, 0.9).set_delay(0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	shut.tween_callback(out.queue_free)


## The well she is sitting in, if there is one.
func _well_here(at: Vector2) -> WellPaint:
	for w: Node in get_tree().get_nodes_in_group("wells"):
		var p: WellPaint = w as WellPaint
		if p != null and p.is_visible_in_tree() and _at(p).distance_to(at) < p.radius * 1.4:
			return p
	return null


func _at(w: WellPaint) -> Vector2:
	return (w.get_parent() as Node2D).position if w.is_in_group("wells") else w.position


## A well of its own opening on the water.
func _open_well(at: Vector2, accent: Color) -> WellPaint:
	var w: WellPaint = WellPaint.new(230.0, Chart.sea_at(at, 0.0)[1], accent)
	w.position = at
	w.z_index = -1
	w.alone = true
	w.scale = Vector2.ONE * 0.05
	sea._world.add_child(w)
	w.create_tween().tween_property(w, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return w


func _on_screen(at: Vector2) -> Vector2:
	return sea.get_viewport().get_canvas_transform() * Vector2(at.x, at.y * Chart.GROUND)


func _slide(what: String, a: float, z: float, secs: float, ease_: Tween.EaseType) -> void:
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void: _mat.set_shader_parameter(what, v), a, z, secs).set_trans(Tween.TRANS_QUAD).set_ease(ease_)
	await tw.finished


## Flecks of light on the water, drawn round and in with her.
func _motes(at: Vector2, accent: Color) -> void:
	var p: CPUParticles2D = CPUParticles2D.new()
	p.amount = 46
	p.lifetime = 0.8
	p.one_shot = true
	p.explosiveness = 0.25
	p.texture = Glow.radial(32, Color(1, 1, 1), false)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_POINTS
	var pts: PackedVector2Array = PackedVector2Array()
	for k: int in 64:
		pts.append(Vector2.from_angle(k * TAU / 64.0) * randf_range(190.0, 270.0))
	p.emission_points = pts
	p.gravity = Vector2.ZERO
	p.spread = 180.0
	p.initial_velocity_max = 20.0
	p.orbit_velocity_min = 0.35
	p.orbit_velocity_max = 0.6
	p.radial_accel_min = -900.0
	p.radial_accel_max = -650.0
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.6
	var ramp: Gradient = Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	var c: Color = accent.lightened(0.55)
	ramp.colors = PackedColorArray([Color(c, 0.0), Color(c, 0.9), Color(c, 0.8), Color(c, 0.0)])
	p.color_ramp = ramp
	p.position = at
	p.z_index = 3
	sea._world.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
