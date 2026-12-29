class_name DialTricks
extends RefCounted
## THE DIAL'S TRICKS (Kong, 2026-12-26: the dial stays; what happens ON it is
## the variety). Part of Dial: how each trick plays out over time, and its
## look, laid on the dial in layers. Tried out in tests/dial_lab.tscn. Which
## fish has which: port_rules fishTricks, always the same for a species, so
## how a fish fights can be learned; common fish are plain.
##
##   rock     the ring rocks gently (28 degrees either way, 2.8s)
##   sway     rock, harder (40 degrees, 2.1s): a great fish's second wind
##   turn     the ring turns slowly (38 degrees a second)
##   ink      ink lands over part of the ring, runs and thins, again and again
##   lantern  dark, but for a light at the needle's point
##   reverse  the needle skids and turns back now and then
##   run      the needle quickens the longer it is left (The Runaway)
##   flicker  the lantern stutters and goes out for a moment (Nightlight)
##
## The Ancient Deep's gyre and drift are rock and turn at full strength, and
## wear the same water. A Dial can carry several at once ("ink+turn").

const TURN: Dictionary = { "turn": 38.0, "drift": 80.0, "surge": 80.0 }
const ROCK: Dictionary = { "rock": [28.0, 2.8], "sway": [40.0, 2.1], "gyre": [46.0, 1.5] }
## The whole dial is seen for this long before ink or dark comes.
const LOOK_S: float = 0.6
const INK_S: float = 3.2
const INK_GAP_S: float = 1.2
const DARK_S: float = 0.8
const TURN_BACK_S: float = 0.2
## The needle never turns back in the catch zone, or this close before it.
const TURN_CLEAR: float = 40.0
## Running, the needle comes to this much faster again, most of it in RUN_S.
const RUN: float = 0.8
const RUN_S: float = 6.0
## The lantern out for this long, this often (a stutter first).
const OUT_S: float = 0.75
const OUT_EVERY: Array = [1.7, 3.0]
const LAMP_R: float = 78.0
const BLOTS: int = 14
## What each water is under the glass (fx/dial_glass.gdshader).
const WATERS: Dictionary = { "shallows": 0, "open_waters": 1, "deep": 2, "abyss": 3, "ancient_deep": 4 }
const CRACK_S: float = 0.7

## An ordinary fish's jumps come this often a tick, never as the needle is in
## the catch zone; its window breathes by less, and slower; its blackouts are
## rarer (the Ancient Deep's own are untouched).
const EASY_JUMP: float = 0.13
const EASY_BREATH: Array = [8.0, 1.9]
const EASY_DARK: float = 0.05
## Said in the Log, on a species' page.
const SAYS: Dictionary = {
	"rock": "Rocks the dial", "turn": "Turns the dial", "reverse": "Turns the needle back", "ink": "Inks the dial", "lantern": "Puts out the light",
	"shrink": "Closes the catch zone", "split": "Shows two perfects", "blackout": "Blacks out the dial", "randomize": "Makes the catch zone jump",
}

static var _of: Dictionary = {}

var d: Dial
## The needle's way round: 1 forward, -1 back, easing between in a skid.
var way: float = 1.0
var _to: float = 1.0
var _turn_left: float = 0.0
## 0 to 1: how far the dark has closed.
var dark: float = 0.0
## Seconds into this ink (-1: none on the glass).
var ink_t: float = -1.0
var _ink_next: float = LOOK_S
var _out_t: float = -1.0
var _out_next: float = 2.0
var _live: float = 0.0
var _t: float = 0.0
var _spin: float = 0.0
var _water: ColorRect
var _slosh: ColorRect
var _ink: ColorRect
var _lamp: ColorRect
var _spray: GPUParticles2D
var _glass: ColorRect
var _sky: ColorRect
var _frost: ColorRect
## THE WEATHER over the line, 0 to 1 each (fed by the fishing loop).
var rain: float = 0.0
var fog: float = 0.0
var flash: float = 0.0
## How far a blackout has fallen, and the widest the window has been (frost).
var _black: float = 0.0
var _wide: float = 0.0
## Cracks in the glass, where the ring last jumped to: [age, lines].
var _cracks: Array = []


## The trick this species has, or "".
static func of(fish_name: String) -> String:
	if _of.is_empty():
		var t: Dictionary = Js.obj(Rules.data().get("fishTricks"))
		for trick: String in t:
			for n: String in t[trick]:
				_of[n] = trick
	return _of.get(fish_name, "")


func _init(dial: Dial) -> void:
	d = dial


## The layers, in the dial's order: the pool behind it; the water in its
## middle under the needle; then ink and dark over all of it.
func behind() -> void:
	_water = _layer("dial_water", 180.0)
	_water.show_behind_parent = true


func under_needle() -> void:
	_glass = _layer("dial_glass", 104.0)
	_frost = _layer("dial_frost", 108.0)
	_slosh = _layer("dial_slosh", 58.0)


func over() -> void:
	_spray = _make_spray()
	d.add_child(_spray)
	_sky = _layer("dial_weather", 112.0)
	_ink = _layer("dial_ink", 130.0)
	_lamp = _layer("dial_lantern", 190.0)


func _layer(shader: String, half: float) -> ColorRect:
	var r: ColorRect = ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://game/fx/%s.gdshader" % shader)
	m.set_shader_parameter("half_units", half)
	r.material = m
	r.set_meta("half", half)
	r.visible = false
	d.add_child(r)
	return r


func place() -> void:
	for r: ColorRect in [_water, _slosh, _ink, _lamp, _glass, _sky, _frost]:
		var h: float = float(r.get_meta("half")) * d._k()
		r.size = Vector2.ONE * h * 2.0
		r.position = d.size / 2.0 - Vector2.ONE * h


func _make_spray() -> GPUParticles2D:
	var p: GPUParticles2D = GPUParticles2D.new()
	p.amount = 18
	p.lifetime = 0.5
	p.one_shot = true
	p.explosiveness = 0.9
	p.emitting = false
	p.texture = Glow.radial(16, Color.WHITE)
	var m: ParticleProcessMaterial = ParticleProcessMaterial.new()
	m.gravity = Vector3(0, 160, 0)
	m.spread = 32.0
	m.initial_velocity_min = 60.0
	m.initial_velocity_max = 170.0
	m.scale_min = 0.25
	m.scale_max = 0.6
	var g: Gradient = Gradient.new()
	g.colors = PackedColorArray([Color(0.88, 0.96, 0.95, 0.95), Color(0.3, 0.62, 0.68, 0.0)])
	var ramp: GradientTexture1D = GradientTexture1D.new()
	ramp.gradient = g
	m.color_ramp = ramp
	p.process_material = m
	return p


## A new bite, stage or spin: everything from its start.
func reset() -> void:
	way = 1.0
	_to = 1.0
	_turn_left = randf_range(1.1, 2.4)
	dark = 0.0
	ink_t = -1.0
	_ink_next = LOOK_S
	_out_t = -1.0
	_out_next = 2.0
	_wide = 0.0
	_cracks.clear()
	_t = 0.0


## The needle's speed now, as a part of its sweep.
func advance(delta: float) -> void:
	_t += delta
	if d.has("reverse"):
		_turn_left -= delta
		if _turn_left <= 0.0 and way == _to and _clear_to_turn():
			_to = -_to
			_turn_left = randf_range(1.3, 2.9)
			_skid()
		way = move_toward(way, _to, delta * 2.0 / TURN_BACK_S)
	elif d.has("run"):
		way = 1.0 + RUN * (1.0 - exp(-_t / RUN_S))
	for m: String in TURN:
		if d.has(m):
			d.zone_rot = fposmod(d.zone_rot + float(TURN[m]) * delta, 360.0)
			_spin += deg_to_rad(float(TURN[m])) * delta
	for m: String in ROCK:
		if d.has(m):
			d.zone_rot = fposmod(d._gyre_base + rock_at(m), 360.0)
	if d.has("lantern") and _t > LOOK_S:
		dark = minf(1.0, dark + delta / DARK_S)
	if d.has("flicker"):
		if _out_t >= 0.0:
			_out_t += delta
			if _out_t >= OUT_S:
				_out_t = -1.0
				_out_next = randf_range(OUT_EVERY[0], OUT_EVERY[1])
		else:
			_out_next -= delta
			if _out_next <= 0.0:
				_out_t = 0.0
	if d.has("ink"):
		if ink_t >= 0.0:
			ink_t += delta
			if ink_t >= INK_S:
				ink_t = -1.0
				_ink_next = INK_GAP_S
		else:
			_ink_next -= delta
			if _ink_next <= 0.0:
				_splat()


## How much of the lantern shows: a stutter, out, and up again.
func lamp() -> float:
	if _out_t < 0.0:
		return 1.0
	if _out_t < 0.2:
		return 0.35 + 0.5 * absf(sin(_out_t * 32.0))
	return smoothstep(OUT_S - 0.14, OUT_S, _out_t)


func rock_at(m: String) -> float:
	return float(ROCK[m][0]) * sin(d._mech_t / float(ROCK[m][1]) * TAU)


## Never at the captain's cost: not in the catch zone, nor just short of it.
func _clear_to_turn() -> bool:
	var at: float = 0.0
	while at <= TURN_CLEAR:
		if d.zone_at(d.angle + at * way) in ["catch", "perfect"]:
			return false
		at += 4.0
	return true


func _skid() -> void:
	Sound.needle_turn()
	if _spray == null:
		return
	var dir: Vector2 = Vector2.from_angle(d._ang(d.angle))
	var on: Vector2 = dir.orthogonal() * -_to
	_spray.position = d.size / 2.0 + dir * 84.0 * d._k()
	(_spray.process_material as ParticleProcessMaterial).direction = Vector3(on.x, on.y, 0)
	_spray.restart()


## Ink over about a third of the ring; two in three land on the catch zone,
## or it would mostly fall where it does not matter.
func _splat() -> void:
	ink_t = 0.0
	var mid: float = randf() * 360.0
	if randf() < 0.67:
		mid = Dial.CATCH_CENTER + d.zone_rot + randf_range(-30.0, 30.0)
	var b: PackedVector4Array = PackedVector4Array()
	for i: int in BLOTS:
		var big: bool = i < 6
		var a: float = mid + ((i - 2.5) * 16.0 + randf_range(-5.0, 5.0) if big else randf_range(-85.0, 85.0))
		var at: Vector2 = Vector2.from_angle(d._ang(a)) * (randf_range(70.0, 86.0) if big else randf_range(30.0, 104.0))
		b.append(Vector4(at.x, at.y, randf_range(11.0, 16.0) if big else randf_range(1.6, 4.0), 0.0))
	if _ink != null:
		var m: ShaderMaterial = _ink.material
		m.set_shader_parameter("blots", b)
		m.set_shader_parameter("seed", randf() * 50.0)
	Sound.ink_splat()


## Each frame: the looks follow. On a strike the ink and the dark lift at
## once, so what it landed on is always seen.
func show(delta: float) -> void:
	_live = move_toward(_live, 1.0 if d.spinning else 0.0, delta / 0.16)
	var k: float = d._k()
	var turning: bool = TURN.keys().any(d.has)
	var rocking: bool = ROCK.keys().any(d.has)
	for r: ColorRect in [_water, _slosh]:
		r.visible = turning or rocking
	if turning or rocking:
		var lean: float = 0.0
		for m: String in ROCK:
			if d.has(m):
				lean = rock_at(m)
		# (The pool turns with the ring; it stays through a strike, still.)
		for r: ColorRect in [_water, _slosh]:
			var w: ShaderMaterial = r.material
			w.set_shader_parameter("swirl", 1.0 if turning else 0.0)
			w.set_shader_parameter("rot", _spin if turning else deg_to_rad(lean))
			w.set_shader_parameter("t", d._t)
			w.set_shader_parameter("sea", Color(0.17, 0.2, 0.33) if d.water == "ancient_deep" else Color(0.13, 0.4, 0.47))
			w.set_shader_parameter("strength", minf(1.0, _t / 0.5))
		# The water keeps level late: it tips against the rock.
		(_slosh.material as ShaderMaterial).set_shader_parameter("tilt", deg_to_rad(lean * 0.55))
	_show_glass(delta)
	_ink.visible = ink_t >= 0.0 and _live > 0.0
	if _ink.visible:
		var i: ShaderMaterial = _ink.material
		i.set_shader_parameter("grow", 1.0 - pow(1.0 - minf(1.0, ink_t / 0.14), 3.0))
		i.set_shader_parameter("run", smoothstep(0.15, INK_S, ink_t))
		i.set_shader_parameter("thin", smoothstep(INK_S * 0.5, INK_S, ink_t))
		i.set_shader_parameter("strength", _live)
	_black = move_toward(_black, 1.0 if d._dark > 0.0 else 0.0, delta / 0.14)
	_lamp.visible = maxf(dark, _black) > 0.0 and _live > 0.0
	if _lamp.visible:
		var l: ShaderMaterial = _lamp.material
		l.set_shader_parameter("lamp", Vector2.from_angle(d._ang(d.angle)) * LAMP_R)
		l.set_shader_parameter("dark", smoothstep(0.0, 1.0, maxf(dark, _black)) * _live)
		# A blackout: no lamp, and thin enough to feel for the zones through.
		var out: bool = _black > 0.0 and dark <= 0.0
		l.set_shader_parameter("reach", 0.0 if out else 44.0 * lamp())
		l.set_shader_parameter("depth", 0.9 if out else 0.965)
		l.set_shader_parameter("t", d._t)


## What is under the glass and on it: the water fished in, the weather over
## it, and the frost on a shrinking window.
func _show_glass(delta: float) -> void:
	_glass.visible = WATERS.has(d.water)
	if _glass.visible:
		var g: ShaderMaterial = _glass.material
		g.set_shader_parameter("water", WATERS[d.water])
		g.set_shader_parameter("t", d._t)
	_sky.visible = rain > 0.02 or fog > 0.02 or flash > 0.01
	if _sky.visible:
		var s: ShaderMaterial = _sky.material
		s.set_shader_parameter("rain", rain)
		s.set_shader_parameter("fog", fog)
		s.set_shader_parameter("flash", flash)
		s.set_shader_parameter("t", d._t)
	var icy: bool = d.has("shrink")
	_frost.visible = icy
	if icy:
		var a0: float = 360.0
		var a1: float = 0.0
		for z: Array in d.zones:
			if z[2] in ["catch", "perfect"]:
				a0 = minf(a0, float(z[0]))
				a1 = maxf(a1, float(z[1]))
		_wide = maxf(_wide, a1 - a0)
		var f: ShaderMaterial = _frost.material
		f.set_shader_parameter("mid", d._ang((a0 + a1) / 2.0 + d.zone_rot))
		f.set_shader_parameter("span", deg_to_rad((a1 - a0) / 2.0))
		f.set_shader_parameter("bite", clampf((_wide - (a1 - a0)) / 18.0, 0.0, 1.0))
		f.set_shader_parameter("strength", minf(1.0, _t / 0.4))
	for i: int in range(_cracks.size() - 1, -1, -1):
		_cracks[i][0] += delta
		if _cracks[i][0] > CRACK_S:
			_cracks.remove_at(i)


## The ring jumped: the glass cracks where the perfect came to rest.
func crack() -> void:
	Sound.glass_tick()
	var hit: Vector2 = Vector2.from_angle(d._ang(Dial.CATCH_CENTER + d.zone_rot)) * 78.0
	var lines: Array = []
	var arms: int = 6
	var turn: float = randf() * TAU
	for i: int in arms:
		var at: Vector2 = hit
		var way_out: float = turn + TAU * i / arms + randf_range(-0.3, 0.3)
		var line: PackedVector2Array = PackedVector2Array([at])
		for s: int in randi_range(3, 5):
			at += Vector2.from_angle(way_out + randf_range(-0.55, 0.55)) * randf_range(6.0, 13.0)
			# The glass ends at the rim.
			line.append(at.limit_length(103.0))
		lines.append(line)
	_cracks.append([0.0, lines])
	if _cracks.size() > 3:
		_cracks.remove_at(0)


func draw_cracks(ci: CanvasItem, c: Vector2, k: float) -> void:
	for cr: Array in _cracks:
		var u: float = float(cr[0]) / CRACK_S
		var seen: float = minf(1.0, u / 0.1)
		var fade: float = 1.0 - smoothstep(0.35, 1.0, u)
		for line: PackedVector2Array in cr[1]:
			var n: int = maxi(2, ceili(line.size() * seen))
			for i: int in n - 1:
				var a: Vector2 = c + line[i] * k
				var b: Vector2 = c + line[i + 1] * k
				var w: float = (1.5 - 1.0 * i / line.size()) * k
				ci.draw_line(a + Vector2(0.8, 1.0) * k, b + Vector2(0.8, 1.0) * k, Color(0.1, 0.14, 0.18, 0.4 * fade), w, true)
				ci.draw_line(a, b, Color(0.97, 1.0, 1.0, 0.8 * fade), w, true)


## The needle's wake, which way it is going being the thing to read.
func draw_wake(ci: CanvasItem, c: Vector2, k: float) -> void:
	if not d.has("reverse") and not d.has("run"):
		return
	var length: float = clampf(absf(d.sweep * way) * 0.22, 0.0, 80.0)
	var n: int = 16
	for i: int in n:
		var a0: float = d.angle - signf(way) * length * i / n
		var a1: float = d.angle - signf(way) * length * (i + 1.0) / n
		var f: float = 1.0 - float(i) / n
		ci.draw_arc(c, 78.0 * k, d._ang(minf(a0, a1)), d._ang(maxf(a0, a1)), 4, Color(0.13, 0.4, 0.48, 0.5 * f * f), (6.0 + 20.0 * f) * k, false)
