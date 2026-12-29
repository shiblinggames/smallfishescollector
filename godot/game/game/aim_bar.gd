class_name AimBar
extends Control
## THE AIM BAR (Godot port of RaidCombat's AimBarInline): a brass needle runs
## along a wooden rail and back (the web's 0.006 of the rail a frame at 60, a
## sweep in 2.8 s) while the target zone drifts at the enemy's speed, slowed
## by your Navigation. Press (Space, Enter, or a click) and the shot is judged
## where the needle IS: raw, no settling (the web's law). The gold band is the
## crit (a Sharpshot widens it), green the hit, the pale fringe a graze.
## Emits locked(result) with "critical", "hit", "graze" or "miss".
##
## ITS LOOK (Kong, 2026-12-29: "too many variations of the aim bar can be a bit
## too distracting"): ONE plain dark bar in every fight, and the green mark on it
## shaped after whose fight it is (AimMark, MARKS). The hit green, the critical a
## slim gold lozenge standing through it, the graze a faint green round it; the
## band under the needle at full strength. The needle is the fishing dial's, hung
## from the bar's edge. A lock breaks the mark into its own green or gold pieces,
## rings out once and throws embers; a critical strokes of gold along the track.
## FIRE or VOLLEY bold under it with its key. It floats free over the water.
##
## WHAT THE ENEMY DOES TO IT (Battle.aim_for): the zone's speed stack (up to
## four times), a crit seam that drifts inside the zone (Rolling Plate), fog
## rolling over the rail, and an affliction for a pass or two:
##   DECOYS     a false court: two gilded bands sliding on their own; lock on
##              one and the shot fumbles ("fumble").
##   HARDENED   iron shutters over the rail: the first press only cracks them
##              (sparks), the second judges.
##   SQUALL     the needle pitches with the gusts and rain streaks the bar.
## And two statuses on the captain (Battle.aim_for):
##   BLINDED    the bar is dark but for a window round the needle: find the
##              zone as the needle passes it.
##   NARROWED   every band (crit, hit, graze) smaller, judged the same.

## Whose fight it is: the mark's shape, and the color of the bits their hull
## throws up when a ball lands (BattleFx.burst).
const MARKS: Dictionary = {
	"": ["roundel", Color(0.8, 0.72, 0.58)],
	"planks": ["arrows", Color(0.72, 0.5, 0.3)],
	"barnacle": ["shell", Color(0.8, 0.86, 0.79)],
	"chart": ["star", Color(0.93, 0.87, 0.72)],
	"gullet": ["jaws", Color(0.86, 0.42, 0.42)],
	"coffers": ["coins", Color(0.95, 0.78, 0.36)],
	"ledger": ["tally", Color(0.9, 0.87, 0.79)],
	"mangrove": ["chain", Color(0.52, 0.66, 0.32)],
	"don": ["crown", Color(0.95, 0.78, 0.36)],
	"deep": ["eye", Color(0.68, 0.92, 0.9)],
}
const FLEETS: Dictionary = { "reef_skirmish": "planks", "corsairs_reckoning": "planks", "captain_krust": "barnacle", "cartographer": "chart", "tollmasters_cut": "gullet", "coffers_fleet": "coffers", "the_quartermaster": "ledger", "the_quartermasters_ghost": "ledger", "the_blockade": "mangrove", "the_throne": "don" }
var face: String = ""
## Two criticals in a row or more: small flames stand along the card's head.
var hot: bool = false


func _draw_fire(rail: Rect2) -> void:
	for k: int in 44:
		var fx: float = rail.position.x + rail.size.x * (k + 0.5 + 0.5 * sin(k * 5.1)) / 44.0
		var lick: float = 0.55 + 0.45 * sin(_t * (6.0 + k % 5) + k * 2.3)
		var at: Vector2 = Vector2(fx, rail.position.y - 11.0)
		var tip: Vector2 = at + Vector2(4.0 * sin(_t * 4.0 + k), -6.0 - (8.0 + 9.0 * absf(sin(k * 1.9))) * lick)
		# Wide low down, a point at the head.
		FxSheet.ribbon(self, PackedVector2Array([at + Vector2(0, 2), at.lerp(tip, 0.3), at.lerp(tip, 0.65), tip]), PackedFloat32Array([10.0, 13.0, 7.0, 0.0]), Color(0.93, 0.45, 0.18, 0.9))
		FxSheet.ribbon(self, PackedVector2Array([at + Vector2(0, 2), at.lerp(tip, 0.2), at.lerp(tip, 0.6)]), PackedFloat32Array([5.0, 7.0, 0.0]), Color(LIT_COL[3], 0.95))


## The face for a fight: its raid's fleet, or whose gauntlet it is.
static func face_for(raid: String, gauntlet: String = "") -> String:
	if gauntlet != "":
		return "don" if gauntlet.begins_with("don") else "deep"
	return str(FLEETS.get(raid.trim_suffix("_challenge"), ""))


signal locked(result: String)
## The lock's feedback has played out (the result word, the ring, the embers):
## the stage clears the bar on this, not on `locked`.
signal settled

var _shade: Texture2D
var _face: ColorRect
var _burst: float = 0.0
var _burst_col: Color = Color(1.0, 0.85, 0.4)
var _burst_x: float = 0.5
var _embers: Array = []
var _trail: Array = []
## A lock's shockwave: its age (negative when none).
var _ring: float = -1.0

var enemy_speed: float = 4.0
var nav: float = 0.0
var crit_w: float = Battle.CRIT_W
## The hit and graze half-widths (the bar's own; the dial scales them).
var hit_w: float = Battle.HIT_W
var graze_w: float = Battle.GRAZE_W
var volley: bool = false
## Battle.aim_for's read for this pass.
var zone_stack: float = 1.0
var needle_mult: float = 1.0
var crit_drift: float = 0.0
var fog: float = 0.0
var afflict: String = ""
var decoy_n: int = 0
## Blinded: the half-width of sight round the needle (0: sighted).
var blind: float = 0.0
## Narrowed: the bands' scale (1: whole).
var narrow: float = 1.0

const DECOY_HALF: float = 0.06 * 0.62

var _seam: float = 0.0
var _seam_dir: float = 1.0
var _decoys: Array = []
var _cracked: bool = false
var _gust_ph: float = 0.0
var _sparks: Array = []
var _rain: Array = []

var _pos: float = 0.0
var _dir: float = 1.0
var _zone: float = 0.5
var _zdir: float = 1.0
var _done: bool = false
var _flash: String = ""
var _flash_t: float = 0.0
var _t: float = 0.0
var _settled: bool = false
## How long a lock's feedback plays before `settled`.
const SETTLE: float = 0.55


func _ready() -> void:
	custom_minimum_size = Vector2(720, 142)
	_face = ColorRect.new()
	_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.show_behind_parent = true
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = preload("res://game/fx/aim_bar.gdshader")
	_face.material = m
	add_child(_face)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	_zone = 0.3 + randf() * 0.4
	_zdir = -1.0 if randf() < 0.5 else 1.0
	var max_off: float = maxf(0.0, (hit_w + graze_w) * narrow - crit_w)
	_seam = (randf() * 2.0 - 1.0) * max_off * 0.8
	_seam_dir = -1.0 if randf() < 0.5 else 1.0
	_gust_ph = randf() * TAU
	var lo2: float = 0.098
	var hi2: float = 0.902
	for k: int in decoy_n:
		var at: float = lo2 + (hi2 - lo2) * ((0.32 + randf() * 0.36) if decoy_n == 1 else float(k) / float(decoy_n - 1))
		_decoys.append({ "p": at, "dir": 1.0 if k % 2 == 0 else -1.0, "k": k })
	for k: int in 40:
		_rain.append(Vector2(randf(), randf()))
	grab_focus.call_deferred()


func _process(delta: float) -> void:
	_t += delta
	if not _done:
		var f: float = delta * 60.0
		var gust: float = 1.0 + 0.38 * sin(Time.get_ticks_msec() / 440.0 + _gust_ph) if afflict == "squall" else 1.0
		_pos += 0.006 * needle_mult * gust * _dir * f
		if _pos >= 1.0:
			_pos = 2.0 - _pos
			_dir = -1.0
		elif _pos <= 0.0:
			_pos = -_pos
			_dir = 1.0
		var zs: float = enemy_speed * 0.0008 / (1.0 + nav * 0.015) * minf(4.0, zone_stack)
		# The crit seam rolls inside the zone; the false court's bands slide.
		if crit_drift > 0.0:
			var max_off2: float = maxf(0.0, (hit_w + graze_w) * narrow - crit_w)
			_seam += 0.0022 * crit_drift * _seam_dir * f
			if absf(_seam) > max_off2:
				_seam = signf(_seam) * max_off2
				_seam_dir = -_seam_dir
		for d: Dictionary in _decoys:
			var dsp: float = zs * (1.25 + (int(d["k"]) % 2) * 0.55) * 0.38
			d["p"] = float(d["p"]) + dsp * float(d["dir"]) * f
			if float(d["p"]) > 0.902 or float(d["p"]) < 0.098:
				d["p"] = clampf(float(d["p"]), 0.098, 0.902)
				d["dir"] = -float(d["dir"])
		var lo: float = (hit_w + graze_w) * narrow
		_zone += zs * _zdir * f
		if _zone >= 1.0 - lo:
			_zone = 2.0 * (1.0 - lo) - _zone
			_zdir = -1.0
		elif _zone <= lo:
			_zone = 2.0 * lo - _zone
			_zdir = 1.0
	else:
		_flash_t += delta
		if not _settled and _flash_t >= SETTLE:
			_settled = true
			settled.emit()
	for sp: Dictionary in _sparks:
		sp["t"] = float(sp["t"]) + delta
		sp["p"] = (sp["p"] as Vector2) + (sp["v"] as Vector2) * delta
		sp["v"] = (sp["v"] as Vector2) + Vector2(0, 600.0 * delta)
	_sparks = _sparks.filter(func(sp: Dictionary) -> bool: return float(sp["t"]) < 0.6)
	_burst = maxf(0.0, _burst - delta * 2.2)
	if _ring >= 0.0:
		_ring += delta
		if _ring > 0.6:
			_ring = -1.0
	for em: Dictionary in _embers:
		em["t"] = float(em["t"]) + delta
		em["p"] = (em["p"] as Vector2) + (em["v"] as Vector2) * delta
		em["v"] = (em["v"] as Vector2) * (1.0 - delta * 2.0) + Vector2(0, 260.0 * delta)
	for bt: Dictionary in _bits:
		bt["t"] = float(bt["t"]) + delta
		bt["p"] = (bt["p"] as Vector2) + (bt["v"] as Vector2) * delta
		bt["v"] = (bt["v"] as Vector2) * (1.0 - delta * 1.6) + Vector2(0, 720.0 * delta)
		bt["a"] = float(bt["a"]) + float(bt["w"]) * delta
	_bits = _bits.filter(func(bt: Dictionary) -> bool: return float(bt["t"]) < float(bt["life"]))
	_embers = _embers.filter(func(em: Dictionary) -> bool: return float(em["t"]) < float(em["life"]))
	if not _done:
		_trail.push_front(_pos)
		if _trail.size() > 7:
			_trail.pop_back()
	_feed()
	if afflict == "squall":
		for i: int in _rain.size():
			_rain[i] = Vector2(fmod(_rain[i].x + delta * 0.35, 1.0), fmod(_rain[i].y + delta * 2.2, 1.0))
	queue_redraw()


## Where the needle meets the track (the dial overrides it).
func _needle_point() -> Vector2:
	var rr: Rect2 = _rail()
	return Vector2(rr.position.x + rr.size.x * _pos, rr.get_center().y)


## The track, in the bar's own box.
func _rail() -> Rect2:
	return Rect2(30, 26, size.x - 60, 48)


## Which band the needle is over: 3 the crit, 2 the hit, 1 the graze, 0 none.
func _lit() -> int:
	if absf(_pos - (_zone + _seam)) <= crit_w:
		return 3
	var dz: float = absf(_pos - _zone)
	if dz <= hit_w * narrow:
		return 2
	if dz <= (hit_w + graze_w) * narrow:
		return 1
	return 0


## THE bar's one palette (none, graze, hit, crit): the needle, the mark, the
## pieces and the result word all read it. The graze is a pale green, not amber:
## yellow means the critical and nothing else.
const LIT_COL: Array = [BattleLook.CREAM, Color(0.68, 0.8, 0.7), BattleLook.ALLY, Kit.GOLD_HI]
## The result word for a miss or a fumble.
const MISS_COL: Color = BattleLook.FOE


func _feed() -> void:
	if _face == null:
		return
	var m: ShaderMaterial = _face.material
	var r: Rect2 = _rail()
	m.set_shader_parameter("u_size", size)
	m.set_shader_parameter("u_track", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		lock()


func _unhandled_input(e: InputEvent) -> void:
	if _done or not is_visible_in_tree():
		return
	if e is InputEventJoypadButton:
		if e.is_pressed() and (e as InputEventJoypadButton).button_index == JOY_BUTTON_A:
			get_viewport().set_input_as_handled()
			lock()
		return
	if e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo and (e as InputEventKey).keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		lock()


func lock() -> void:
	if _done:
		return
	# Iron shutters: the first knock only cracks them.
	if afflict == "hardened" and not _cracked:
		_cracked = true
		for k: int in 18:
			_sparks.append({ "p": _needle_point(), "v": Vector2(randf_range(-220, 220), randf_range(-260, -60)), "t": 0.0 })
		Sound.impact(false)
		Rumble.tap(14)
		return
	_done = true
	# A false court: locked on a decoy, the shot never leaves.
	for d: Dictionary in _decoys:
		if absf(_pos - float(d["p"])) <= DECOY_HALF:
			_flash = "fumble"
			Rumble.tap(20)
			Sound.slack()
			locked.emit("fumble")
			return
	# The crit is judged at the seam (it may drift); the rest at the zone.
	var res: String
	if absf(_pos - (_zone + _seam)) <= crit_w:
		res = "critical"
	else:
		var dz: float = absf(_pos - _zone)
		res = "hit" if dz <= hit_w * narrow else ("graze" if dz <= (hit_w + graze_w) * narrow else "miss")
	_flash = res
	_lock_burst(res)
	Rumble.tap(18 if res == "critical" else 10)
	match res:
		"critical":
			Sound.perfect()
		"hit":
			Sound.plip()
		_:
			Sound.slack()
	locked.emit(res)


## The lock: embers thrown from the needle in the result's colour, the paper
## washed with it for a moment.
func _lock_burst(res: String) -> void:
	var col: Color = { "critical": LIT_COL[3], "hit": LIT_COL[2], "graze": LIT_COL[1] }.get(res, Color(0.7, 0.68, 0.64))
	var n: int = { "critical": 30, "hit": 16, "graze": 8 }.get(res, 5)
	var r: Rect2 = _rail()
	var at: Vector2 = Vector2(r.position.x + r.size.x * _pos, r.position.y - 2.0)
	for k: int in n:
		var a: float = randf_range(-PI * 0.95, -PI * 0.05)
		_embers.append({ "p": at, "v": Vector2.from_angle(a) * randf_range(120, 340 if res == "critical" else 220), "t": 0.0, "life": randf_range(0.45, 0.9), "c": col, "r": randf_range(2.0, 4.5) })
	_throw(res, at)
	_burst = 1.0
	_burst_col = col
	_burst_x = _pos
	_ring = 0.0


## A good shot breaks the mark: its own green pieces, or gold on a critical.
var _bits: Array = []


func _throw(res: String, at: Vector2) -> void:
	for k: int in int({ "critical": 20, "hit": 8 }.get(res, 0)):
		_bits.append({ "p": at + Vector2(randf_range(-14, 14), 10), "v": Vector2.from_angle(randf_range(-PI * 0.92, -PI * 0.08)) * randf_range(150, 430 if res == "critical" else 270), "t": 0.0, "life": randf_range(0.6, 1.1), "a": randf() * TAU, "w": randf_range(-9, 9), "s": randf_range(4.0, 8.0), "c": LIT_COL[3] if res == "critical" and k % 3 else LIT_COL[2] })


func _draw_bits() -> void:
	for b: Dictionary in _bits:
		var u: float = float(b["t"]) / float(b["life"])
		var s: float = b["s"]
		draw_set_transform(b["p"], b["a"], Vector2(1.0, 0.35 + 0.65 * absf(cos(float(b["a"]) * 1.7))))
		draw_colored_polygon(PackedVector2Array([Vector2(-s, s * 0.5), Vector2(-s * 0.2, -s), Vector2(s, -s * 0.1), Vector2(s * 0.3, s * 0.8)]), Color(b["c"], 1.0 - smoothstep(0.6, 1.0, u)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


const UNDER: Color = Color(0.07, 0.06, 0.055)


## The mark on the track: the faint graze, the green shape, the gold through it.
## Struck, it flares, swells and is gone (its pieces are already in the air).
func _draw_mark(rail: Rect2) -> void:
	var lit: int = _lit() if blind <= 0.0 else 0
	var y: float = rail.get_center().y
	var at: Vector2 = Vector2(rail.position.x + rail.size.x * _zone, y)
	var gold: Vector2 = Vector2(rail.position.x + rail.size.x * (_zone + _seam), y)
	var hw: float = hit_w * narrow * rail.size.x
	var gw: float = (hit_w + graze_w) * narrow * rail.size.x
	var hh: float = rail.size.y / 2.0 - 4.0
	var kind: String = MARKS[face][0]
	var struck: bool = _flash == "hit" or _flash == "critical"
	var u: float = 1.0 - _burst if struck else 0.0
	var fade: float = 1.0 - smoothstep(0.15, 0.7, u)
	AimMark.lozenge(self, at, gw, hh, 0.4, Color(LIT_COL[2], (0.34 if lit == 1 else 0.15) * fade))
	if fade <= 0.0:
		return
	var g: Color = UNDER.lerp(LIT_COL[2], 1.0 if lit >= 2 else 0.8)
	var c: Color = LIT_COL[3]
	var grow: float = 1.0
	if struck:
		g = g.lerp(Color.WHITE, 0.7 * (1.0 - u))
		c = c.lerp(Color.WHITE, 0.7 * (1.0 - u))
		grow = 1.0 + 0.3 * u
	elif _done:
		g = UNDER.lerp(LIT_COL[2], 0.4)
		c = UNDER.lerp(LIT_COL[3], 0.5)
	AimMark.draw(self, kind, at, hw * grow, hh * grow, Color(g, fade), Color(UNDER, fade))
	# The gold: a dark edge to stand it off the green, then itself.
	var cw: float = maxf(4.0, crit_w * rail.size.x) * grow
	var ch: float = (rail.size.y / 2.0 + 7.0) * grow
	AimMark.lozenge(self, gold, cw + 3.0, ch + 5.0, 0.0, Color(UNDER, 0.9 * fade))
	AimMark.lozenge(self, gold, cw, ch, 0.0, Color(c, fade))


## The needle, as the fishing dial's: a tapering stroke down across the track
## from a hub riding the card's edge, its point the color of the band it is on.
func _draw_needle(x: float, rail: Rect2, col: Color) -> void:
	var top: float = rail.position.y - 13.0
	var foot: float = rail.end.y + 4.0
	var blade: PackedVector2Array = PackedVector2Array([Vector2(x - 5.0, top), Vector2(x - 2.4, rail.get_center().y), Vector2(x, foot), Vector2(x + 2.4, rail.get_center().y), Vector2(x + 5.0, top)])
	var shade: PackedVector2Array = PackedVector2Array()
	for v: Vector2 in blade:
		shade.append(v + Vector2(2.5, 2.0))
	draw_colored_polygon(shade, Color(0, 0, 0, 0.4))
	var pale: Color = Color(0.96, 0.93, 0.86)
	draw_polygon(blade, PackedColorArray([pale, pale.lerp(col, 0.75), col, pale.lerp(col, 0.75), pale]))
	draw_circle(Vector2(x + 1.5, top + 1.5), 9.0, Color(0, 0, 0, 0.35))
	draw_circle(Vector2(x, top), 9.0, pale, true, -1.0, true)
	draw_circle(Vector2(x, top), 4.0, col if _lit() > 0 else Color(0.17, 0.15, 0.19), true, -1.0, true)


## A critical: strokes of gold thrown along the track both ways from the shot.
func _draw_flare(x: float, rail: Rect2) -> void:
	var u: float = 1.0 - _burst
	for k: int in 10:
		var side: float = -1.0 if k % 2 == 0 else 1.0
		var a: float = (k / 2 - 2) * 0.3
		var d: Vector2 = Vector2(side * cos(a), sin(a))
		var from: float = 18.0 + 150.0 * u * (0.7 + 0.3 * (k % 3))
		var c: Vector2 = Vector2(x, rail.get_center().y)
		FxSheet.stroke(self, c + d * from, c + d * (from + 70.0 * _burst), 7.0 * _burst, Color(LIT_COL[3], 0.9 * _burst), true)


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var rail: Rect2 = _rail()
	var px: Callable = func(u: float) -> float: return rail.position.x + rail.size.x * u
	_draw_mark(rail)
	# The false court: hollow red marks of the same shape (yellow is only ever
	# the critical).
	for d: Dictionary in _decoys:
		var dx: float = px.call(float(d["p"]))
		var dw: float = rail.size.x * DECOY_HALF * 2.0
		AimMark.draw(self, MARKS[face][0], Vector2(dx, rail.get_center().y), dw / 2.0, rail.size.y / 2.0 - 6.0, UNDER.lerp(MISS_COL, 0.62 + 0.12 * sin(_t * 5.0 + float(d["k"]))), UNDER)
	# Fog rolling over the rail.
	if fog > 0.0:
		# Banks of mist drifting along the rail, kept inside it.
		var rr: float = rail.size.y * 0.5
		for k: int in 14:
			var fx: float = fposmod(k * 0.071 + _t * (0.025 + 0.01 * (k % 3)), 1.0)
			var cx: float = clampf(px.call(fx), rail.position.x + rr, rail.end.x - rr)
			var cy: float = rail.position.y + rr + sin(_t * 0.9 + k) * rr * 0.25
			var wide: float = rr * (3.4 + 0.6 * sin(_t + k))
			var x0: float = maxf(rail.position.x, cx - wide)
			draw_texture_rect(_glow_tex(), Rect2(x0, cy - rr * 1.1, minf(rail.end.x, cx + wide) - x0, rr * 2.2), false, Color(0.82, 0.86, 0.9, fog * 0.42))
	# Iron shutters, until knocked.
	if afflict == "hardened":
		var open: float = 1.0 if _cracked else 0.0
		for k: int in 6:
			var sx: float = rail.position.x + rail.size.x * k / 6.0
			var sw: float = rail.size.x / 6.0
			var r2: Rect2 = Rect2(sx + 1, rail.position.y - 4 + (rail.size.y + 8) * open * (0.7 if k % 2 == 0 else 0.5), sw - 2, (rail.size.y + 8) * (1.0 - open * 0.75))
			draw_rect(r2, Color(0.22, 0.24, 0.27, 0.9 if not _cracked else 0.45))
			draw_rect(r2, Color(0.5, 0.5, 0.5, 0.5), false, 1.0)
	# A squall: rain driving across.
	if afflict == "squall":
		for rp: Vector2 in _rain:
			var a: Vector2 = Vector2(w * rp.x, h * rp.y)
			draw_line(a, a + Vector2(-8, 16), Color(0.75, 0.85, 0.95, 0.4), 1.2, true)
	for sp: Dictionary in _sparks:
		draw_circle(sp["p"], 2.0, Color(1.0, 0.75, 0.35, 1.0 - float(sp["t"]) / 0.6))

	# Blinded: dark over the rail but for a soft window round the needle.
	if blind > 0.0 and not _done:
		var wx0: float = px.call(_pos - blind)
		var wx1: float = px.call(_pos + blind)
		var dark: Color = Color(0.05, 0.04, 0.035, 0.97)
		var top: float = rail.position.y - 6.0
		var hgt: float = rail.size.y + 12.0
		draw_rect(Rect2(rail.position.x - 6.0, top, maxf(0.0, wx0 - rail.position.x + 6.0), hgt), dark)
		draw_rect(Rect2(wx1, top, maxf(0.0, rail.end.x + 6.0 - wx1), hgt), dark)
		# The window's soft edges: one gradient each side, not stepped strips.
		draw_texture_rect(_edge_tex(), Rect2(wx0, top, 24.0, hgt), false, dark)
		draw_texture_rect(_edge_tex(), Rect2(wx1, top, -24.0, hgt), false, dark)
	# The needle: a flat bar in the colour of the band it is over (gold:
	# press now for a crit), flat brackets above and below, a faint trail.
	var nx: float = px.call(_pos)
	var ncol: Color = LIT_COL[_lit()] if blind <= 0.0 else LIT_COL[0]
	for k: int in range(_trail.size() - 1, 0, -1):
		var tx: float = px.call(float(_trail[k]))
		draw_rect(Rect2(tx - 1.0, rail.position.y + 4, 2.0, rail.size.y - 8), Color(ncol, 0.12 * (1.0 - float(k) / _trail.size())))
	if hot and not _done:
		_draw_fire(rail)
	if _flash == "critical" and _burst > 0.0:
		_draw_flare(nx, rail)
	_draw_needle(nx, rail, ncol)
	_draw_bits()
	# A lock's shockwave out from the needle.
	if _ring >= 0.0:
		var ru: float = _ring / 0.6
		var rr: float = 16.0 + ru * 120.0
		FxSheet.brush_ring(self, Vector2(px.call(_burst_x), rail.get_center().y), rr, 9.0 * (1.0 - ru) + 2.0, Color(_burst_col, 0.8 * (1.0 - ru)), 3.0)
	# The embers of a lock.
	if true:
		for em: Dictionary in _embers:
			var eu: float = float(em["t"]) / float(em["life"])
			var er: float = float(em["r"]) * (1.0 - eu * 0.5)
			draw_texture_rect(_glow_tex(), Rect2(em["p"] - Vector2(er, er) * 3.0, Vector2(er, er) * 6.0), false, Color(em["c"], 0.5 * (1.0 - eu)))
			draw_circle(em["p"], er * 0.6, Color(Color(em["c"]).lightened(0.4), 1.0 - eu))
	var f: Font = Kit.font("cinzel", 800)
	if _flash != "":
		var word: String = { "critical": "Critical!", "hit": "Hit", "graze": "Graze", "miss": "Miss", "fumble": "False colors!" }[_flash]
		var c2: Color = { "critical": LIT_COL[3], "hit": LIT_COL[2], "graze": LIT_COL[1] }.get(_flash, MISS_COL)
		# A fixed size, popped by scale (whole-pixel size steps jumped).
		var u: float = clampf(_flash_t / 0.5, 0.0, 1.0)
		var fs: int = 40
		var tw: float = f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var sc: float = lerpf(1.25, 1.0, 1.0 - pow(1.0 - u, 3.0))
		draw_set_transform(Vector2(nx, rail.position.y - 32), 0.0, Vector2.ONE * sc)
		draw_string_outline(f, Vector2(-tw / 2.0, 0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, 0.7))
		draw_string(f, Vector2(-tw / 2.0, 0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c2)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		# The order in the deck key's own words (Cinzel), its key drawn as the
		# deck's keys are, and what the enemy is doing to the bar under them.
		var word: String = "Volley" if volley else "Fire"
		var wf: Font = Kit.font("cinzel", 700)
		var fs2: int = 34
		var ww: float = wf.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		var kw: float = Kit.font("karla", 800).get_string_size(Pad.word("Space"), HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 14.0
		var x0: float = w / 2.0 - (ww + 12.0 + kw) / 2.0
		var by: float = rail.end.y + 52.0
		BattleLook.say(self, wf, x0 + ww / 2.0, by, word, fs2, BattleLook.CREAM, 5)
		BattleLook.keycap(self, Vector2(x0 + ww + 12.0 + kw / 2.0, by - 10.0), Pad.word("Space"))
		var hint: String = ""
		if blind > 0.0:
			hint = "Blinded: you see only near the needle"
		elif narrow < 0.99:
			hint = "Narrowed: a smaller mark to hit"
		if afflict == "hardened" and not _cracked:
			hint = "Iron shutters: knock once to crack them"
		elif afflict == "decoys":
			hint = "A false court: only the green zone is real"
		elif afflict == "squall":
			hint = "A squall: the needle pitches with the gusts"
		if hint != "":
			BattleLook.say(self, Kit.font("karla", 700), w / 2.0, by + 30.0, hint, 22, Color(0.98, 0.8, 0.66), 5)


## The perfect's four-pointed star.
func _star(at: Vector2, s: float, col: Color) -> void:
	for o: Array in [[Vector2(1, 2), Color(0, 0, 0, 0.5)], [Vector2.ZERO, col]]:
		var pts: PackedVector2Array = PackedVector2Array()
		for k: int in 8:
			pts.append(at + o[0] + Vector2.from_angle(TAU * k / 8.0) * s * (1.0 if k % 2 == 0 else 0.34))
		draw_colored_polygon(pts, o[1])


static var _gt: Texture2D
static var _et: Texture2D


## A soft edge: opaque at its left, clear at its right (drawn flipped for the
## other side).
static func _edge_tex() -> Texture2D:
	if _et == null:
		var g: Gradient = Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var gt: GradientTexture2D = GradientTexture2D.new()
		gt.gradient = g
		gt.width = 64
		gt.height = 1
		_et = gt
	return _et


static func _glow_tex() -> Texture2D:
	if _gt == null:
		_gt = Glow.radial(64, Color.WHITE)
	return _gt
