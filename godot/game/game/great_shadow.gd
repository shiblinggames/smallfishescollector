class_name GreatShadow
extends Node2D
## A GREAT FISH, SEEN FROM ABOVE (core/great_fish.gd): only its shape, dark
## under the water, going round its patch at its own pace, with a ring on the surface
## now and then. It goes down when it is on the line. The chart marks it with
## the same shape (`shape`), and shows it on a brushed piece of its water
## beside the map (View).

const LONG: float = 430.0
## Each shape's ring round its patch: how far out, and radians a second.
const SWIMS: Dictionary = { "catfish": [135.0, 0.2], "tuna": [190.0, 0.46], "marlin": [175.0, 0.34], "angler": [95.0, 0.11], "grouper": [150.0, 0.07] }
## Its water beside the chart.
const WATERS: Dictionary = { "shallows": Color(0.15, 0.4, 0.45), "open_waters": Color(0.12, 0.33, 0.46), "deep": Color(0.13, 0.23, 0.42), "abyss": Color(0.18, 0.17, 0.36) }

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
		o._great = put(o, want)


static func put(o: Sea, want: Dictionary) -> GreatShadow:
	var g: GreatShadow = GreatShadow.new()
	g.d = want
	g.sea = o
	g.position = GreatFish.spot(want)
	g.z_index = -1
	o._world.add_child(g)
	return g


func _long() -> float:
	return float(d.get("long", LONG))


func _ready() -> void:
	_deep = Node2D.new()
	_deep.position = position
	_deep.draw.connect(func() -> void: shape(_deep, _at(), _t * _swim()[1] + PI / 2.0, _long() * 1.04, Color(0, 0, 0, _a), _t, str(d["shape"])))
	sea._field.under_world.add_child(_deep)


func _exit_tree() -> void:
	if is_instance_valid(_deep):
		_deep.queue_free()


## Whether a line put in from here finds it.
func near(at: Vector2) -> bool:
	return position.distance_to(at) <= float(d["r"])


func _process(delta: float) -> void:
	_t += delta
	# (The crew's fish stays up through its fight, and churns.)
	var crew: bool = d.has("long")
	var fought: bool = crew and sea.net != null and sea.net.hunt.phase() == "fight"
	var down: bool = not crew and sea._hud.phase in ["hooked", "reeling"]
	_a = move_toward(_a, 0.0 if down else 1.0, delta / (0.5 if down else 1.6))
	_ring -= delta
	if _ring <= 0.0 and _a > 0.5:
		_ring = 0.7 if fought else 4.5
		sea._field.ring(position + _at() + (Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 260.0 if fought else Vector2.ZERO), 150.0 if not crew else 340.0, 3.4, 0.26)
	queue_redraw()
	_deep.queue_redraw()


func _swim() -> Array:
	return SWIMS[d["shape"]]


func _at() -> Vector2:
	return Vector2.from_angle(_t * _swim()[1]) * float(_swim()[0])


func _draw() -> void:
	shape(self, _at(), _t * _swim()[1] + PI / 2.0, _long(), Color(0.02, 0.09, 0.12, 0.36 * _a), _t, str(d["shape"]))


## Head first along `ang`, by its kind (port_rules greatFish: shape).
static func shape(on: CanvasItem, at: Vector2, ang: float, long: float, c: Color, t: float, kind: String) -> void:
	match kind:
		"tuna":
			_tuna(on, at, ang, long, c, t)
		"marlin":
			_tuna(on, at, ang, long, c, t, true)
		"angler":
			_angler(on, at, ang, long, c, t)
		"grouper":
			_grouper(on, at, ang, long, c, t)
		_:
			_catfish(on, at, ang, long, c, t)


## A spear: thick in the shoulder, a wrist at the tail, long fins swept back,
## and only the tail beating. A marlin is the same, slimmer, behind its bill.
static func _tuna(on: CanvasItem, at: Vector2, ang: float, long: float, c: Color, t: float, bill: bool = false) -> void:
	var fwd: Vector2 = Vector2.from_angle(ang)
	var side: Vector2 = fwd.orthogonal()
	const N: int = 24
	var left: PackedVector2Array = PackedVector2Array()
	var right: PackedVector2Array = PackedVector2Array()
	var tail: Vector2 = at
	var beat: float = 3.6 if bill else 5.0
	var nose: float = 0.24 if bill else 0.5
	for i: int in N:
		var s: float = i / float(N - 1)
		tail = at + fwd * long * (nose - (nose + 0.43) * s) + side * long * 0.045 * pow(s, 3.0) * sin(t * beat)
		var w: float = long * maxf((0.078 if bill else 0.105) * pow(sin(PI * pow(s, 0.62)), 0.85), 0.008 if i > 0 else 0.0)
		left.append(tail + side * w)
		right.append(tail - side * w)
	# The tail's crescent, in the one outline with the body.
	var back: Vector2 = fwd.rotated(0.3 * cos(t * beat - 0.6))
	var out: Vector2 = back.orthogonal()
	var body: PackedVector2Array = PackedVector2Array()
	if bill:
		body.append(at + fwd * long * 0.62)
		left[0] = at + fwd * long * nose + side * long * 0.012
		right[0] = at + fwd * long * nose - side * long * 0.012
	body.append_array(left)
	for p: Array in [[0.02, 0.03], [-0.035, 0.09], [-0.1, 0.135], [-0.045, 0.06], [-0.02, 0.0], [-0.045, -0.06], [-0.1, -0.135], [-0.035, -0.09], [0.02, -0.03]]:
		body.append(tail + back * long * float(p[0]) + out * long * float(p[1]))
	right.reverse()
	body.append_array(right)
	on.draw_colored_polygon(body, c)
	for w: float in [-1.0, 1.0]:
		var root: Vector2 = at + fwd * long * (0.02 if bill else 0.2) + side * w * long * (0.073 if bill else 0.098)
		on.draw_colored_polygon(PackedVector2Array([root + fwd * long * 0.02, root + side * w * long * (0.1 + 0.008 * sin(t * 1.4)) - fwd * long * 0.13, root - fwd * long * 0.045]), c)


## Round and slow, a small ragged tail, and its own light held out in front.
static func _angler(on: CanvasItem, at: Vector2, ang: float, long: float, c: Color, t: float) -> void:
	var fwd: Vector2 = Vector2.from_angle(ang)
	var side: Vector2 = fwd.orthogonal()
	const N: int = 26
	var left: PackedVector2Array = PackedVector2Array()
	var right: PackedVector2Array = PackedVector2Array()
	for i: int in N:
		var s: float = i / float(N - 1)
		var mid: Vector2 = at + fwd * long * (0.26 - 0.66 * s) + side * long * 0.05 * s * s * sin(t * 1.3)
		var w: float = long * (0.2 * pow(sin(PI * pow(minf(s / 0.86, 1.0), 0.62)), 0.7) + 0.03 * smoothstep(0.55, 0.75, s) + 0.075 * smoothstep(0.82, 1.0, s)) + (long * 0.012 * (i % 2) if i > 20 else 0.0)
		left.append(mid + side * w)
		right.append(mid - side * w)
	right.reverse()
	left.append_array(right)
	on.draw_colored_polygon(left, c)
	for w: float in [-1.0, 1.0]:
		var root: Vector2 = at + side * w * long * 0.18 - fwd * long * 0.06
		var flap: Vector2 = side.rotated(0.18 * w * sin(t * 1.1)) * w
		on.draw_colored_polygon(PackedVector2Array([root + fwd * long * 0.03, root + flap * long * 0.1 + fwd * long * 0.01, root + flap * long * 0.085 - fwd * long * 0.06, root - fwd * long * 0.06]), c)
	var stalk: PackedVector2Array = PackedVector2Array()
	var thin: PackedFloat32Array = PackedFloat32Array()
	for j: int in 8:
		var u: float = j / 7.0
		stalk.append(at + fwd * long * (0.22 + 0.24 * u) + side * long * (0.05 * sin(u * PI) + 0.02 * u * sin(t * 0.9)))
		thin.append(maxf(1.2, long * 0.011 * (1.0 - 0.5 * u)))
	FxSheet.ribbon(on, stalk, thin, c)
	on.draw_circle(stalk[7], long * 0.024, Color(0.98, 0.8, 0.42, minf(1.0, c.a * 1.7) * (0.85 + 0.15 * sin(t * 2.3))))


## A barrel: blunt in front, hardly narrowing, round fins and a fan of a tail,
## and the mooring post still standing in its back.
static func _grouper(on: CanvasItem, at: Vector2, ang: float, long: float, c: Color, t: float) -> void:
	var fwd: Vector2 = Vector2.from_angle(ang)
	var side: Vector2 = fwd.orthogonal()
	const N: int = 30
	var left: PackedVector2Array = PackedVector2Array()
	var right: PackedVector2Array = PackedVector2Array()
	for i: int in N:
		var s: float = i / float(N - 1)
		var mid: Vector2 = at + fwd * long * (0.46 - 0.94 * s) + side * long * 0.045 * s * s * sin(t * 0.9)
		var w: float = long * (0.155 * pow(sin(PI * pow(minf(s / 0.84, 1.0), 0.6)), 0.6) + 0.032 * smoothstep(0.6, 0.78, s) + 0.07 * smoothstep(0.82, 0.97, s) + (0.02 if i == 0 else 0.0))
		left.append(mid + side * w)
		right.append(mid - side * w)
	right.reverse()
	left.append_array(right)
	on.draw_colored_polygon(left, c)
	for w: float in [-1.0, 1.0]:
		var root: Vector2 = at + side * w * long * 0.142 + fwd * long * 0.12
		var fan: PackedVector2Array = PackedVector2Array([root + fwd * long * 0.02])
		for j: int in 7:
			fan.append(root + (side * w).rotated(-w * (0.15 + 0.17 * j + 0.1 * sin(t * 0.8))) * long * (0.085 + 0.02 * sin(PI * j / 6.0)))
		fan.append(root - fwd * long * 0.05)
		on.draw_colored_polygon(fan, c)
	on.draw_circle(at + fwd * long * 0.1, long * 0.02, Color(0.62, 0.56, 0.45, minf(1.0, c.a * 1.5)))


## Broad in the head, narrowing to the tail, swaying.
static func _catfish(on: CanvasItem, at: Vector2, ang: float, long: float, c: Color, t: float) -> void:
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
	var d: Dictionary

	func _init(fish: Dictionary, wide: float) -> void:
		d = fish
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(wide, wide * 0.5)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var w: float = custom_minimum_size.x
		var tall: float = custom_minimum_size.y
		# (A plain strip of its water, a few level strokes on it.)
		var water: Color = WATERS[d["zone"]]
		draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, tall * 0.03), Vector2(w * 0.985, tall), Vector2(w * 0.012, tall * 0.97)]), water)
		for i: int in 11:
			var h: float = FxSheet._h(i * 5.1)
			var at: Vector2 = Vector2(w * lerpf(0.05, 0.62, FxSheet._h(i * 2.7 + 1.0)), tall * (0.07 + 0.86 * i / 10.0))
			FxSheet.stroke(self, at, at + Vector2(w * lerpf(0.12, 0.3, h), 0), tall * 0.035, water.lightened(0.09) if i % 2 == 0 else water.darkened(0.12), true)
		GreatShadow.shape(self, Vector2(w * 0.5, tall * 0.5), -0.2, w * 0.72, Color(0.03, 0.14, 0.18, 0.9), _t, str(d["shape"]))
