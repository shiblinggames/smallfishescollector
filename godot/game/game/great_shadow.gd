class_name GreatShadow
extends Node2D
## A GREAT FISH, SEEN FROM ABOVE (core/great_fish.gd): only its shape, dark
## under the water, going slowly round its patch, with a ring on the surface
## now and then. It goes down when it is on the line. The chart marks it with
## the same shape (`shape`), and shows it on a brushed piece of its water
## beside the map (View).

const LONG: float = 430.0
const ROUND: float = 135.0

var d: Dictionary = {}
var sea: Sea
var _t: float = 0.0
var _a: float = 0.0
var _ring: float = 2.0
## The same shape in the layer the water is laid over (SeaField.under_world).
var _deep: Node2D


## Called each second: the one Finn is waiting on, on the water, and only it.
static func refresh(o: Sea) -> void:
	var want: Dictionary = GreatFish.asked(o.session.profile())
	var now: GreatShadow = o._great
	if now != null and now.d.get("id") != want.get("id"):
		now.queue_free()
		o._great = null
		now = null
	if now == null and not want.is_empty():
		var g: GreatShadow = GreatShadow.new()
		g.d = want
		g.sea = o
		g.position = GreatFish.spot(want)
		g.z_index = -1
		o._world.add_child(g)
		o._great = g


func _ready() -> void:
	_deep = Node2D.new()
	_deep.position = position
	_deep.draw.connect(func() -> void: shape(_deep, _at(), _t * 0.2 + PI / 2.0, LONG * 1.04, Color(0, 0, 0, _a), _t))
	sea._field.under_world.add_child(_deep)


func _exit_tree() -> void:
	if is_instance_valid(_deep):
		_deep.queue_free()


## Whether a line put in from here finds it.
func near(at: Vector2) -> bool:
	return position.distance_to(at) <= float(d["r"])


func _process(delta: float) -> void:
	_t += delta
	var down: bool = sea._hud.phase in ["hooked", "reeling"]
	_a = move_toward(_a, 0.0 if down else 1.0, delta / (0.5 if down else 1.6))
	_ring -= delta
	if _ring <= 0.0 and _a > 0.5:
		_ring = 4.5
		sea._field.ring(position + _at(), 150.0, 3.4, 0.26)
	queue_redraw()
	_deep.queue_redraw()


func _at() -> Vector2:
	return Vector2.from_angle(_t * 0.2) * ROUND


func _draw() -> void:
	shape(self, _at(), _t * 0.2 + PI / 2.0, LONG, Color(0.02, 0.09, 0.12, 0.36 * _a), _t)


## Head first along `ang`: broad in the head, narrowing to the tail, swaying.
static func shape(on: CanvasItem, at: Vector2, ang: float, long: float, c: Color, t: float) -> void:
	var fwd: Vector2 = Vector2.from_angle(ang)
	var side: Vector2 = fwd.orthogonal()
	var spine: PackedVector2Array = PackedVector2Array()
	var wide: PackedFloat32Array = PackedFloat32Array()
	const N: int = 22
	for i: int in N:
		var s: float = i / float(N - 1)
		spine.append(at + fwd * long * (0.5 - s) + side * long * 0.075 * pow(s, 1.4) * sin(t * 1.7 - s * 4.2))
		# Snout, the broad flat head, the long taper, the wrist of the tail.
		wide.append(long * 0.115 * (sqrt(clampf(s / 0.12, 0.0, 1.0)) * (1.0 - 0.86 * smoothstep(0.16, 0.86, s))) + long * 0.07 * smoothstep(0.86, 1.0, s))
	var left: PackedVector2Array = PackedVector2Array()
	var right: PackedVector2Array = PackedVector2Array()
	for i: int in N:
		var along: Vector2 = (spine[maxi(i - 1, 0)] - spine[mini(i + 1, N - 1)]).normalized()
		left.append(spine[i] + along.orthogonal() * wide[i])
		right.append(spine[i] - along.orthogonal() * wide[i])
	right.reverse()
	# The tail's notch, and the two fins behind the head, in one outline each.
	var body: PackedVector2Array = left.duplicate()
	body.append(spine[N - 1] + (spine[N - 2] - spine[N - 1]).normalized() * long * 0.035)
	body.append_array(right)
	on.draw_colored_polygon(body, c)
	for w: float in [-1.0, 1.0]:
		var root: Vector2 = spine[5] + side * w * wide[5] * 0.96
		var flap: float = 0.12 * sin(t * 1.3)
		on.draw_colored_polygon(PackedVector2Array([root + fwd * long * 0.03, root + side.rotated(-w * flap) * w * long * 0.1 - fwd * long * 0.05, root - fwd * long * 0.05]), c)
		# Its whiskers, trailing back and out.
		for k: int in 2:
			var line: PackedVector2Array = PackedVector2Array()
			var ww: PackedFloat32Array = PackedFloat32Array()
			for j: int in 9:
				var u: float = j / 8.0
				line.append(spine[0] + side * w * long * (0.03 + (0.15 - 0.055 * k) * pow(u, 0.75)) + fwd * long * (0.02 + 0.035 * k) * sin(u * PI) - fwd * long * (0.02 + (0.15 - 0.1 * k) * u * u) + side * long * 0.012 * u * sin(t * 1.9 + k + w))
				ww.append(maxf(1.0, long * 0.0075 * (1.0 - 0.75 * u)))
			FxSheet.ribbon(on, line, ww, c)


## Its picture beside the chart: the shape itself, on a brushed bit of sea.
class View:
	extends Control
	var _t: float = 0.0

	func _init(wide: float) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(wide, wide * 0.5)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var w: float = custom_minimum_size.x
		var tall: float = custom_minimum_size.y
		# (A plain strip of its water, a few level strokes on it.)
		var water: Color = Color(0.15, 0.4, 0.45)
		draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, tall * 0.03), Vector2(w * 0.985, tall), Vector2(w * 0.012, tall * 0.97)]), water)
		for i: int in 11:
			var h: float = FxSheet._h(i * 5.1)
			var at: Vector2 = Vector2(w * lerpf(0.05, 0.62, FxSheet._h(i * 2.7 + 1.0)), tall * (0.07 + 0.86 * i / 10.0))
			FxSheet.stroke(self, at, at + Vector2(w * lerpf(0.12, 0.3, h), 0), tall * 0.035, water.lightened(0.09) if i % 2 == 0 else water.darkened(0.12), true)
		GreatShadow.shape(self, Vector2(w * 0.5, tall * 0.5), -0.2, w * 0.72, Color(0.03, 0.14, 0.18, 0.9), _t)
