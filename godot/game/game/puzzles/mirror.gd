extends PuzzleBoard
## THE MIRROR RUN (port of expeditions/MirrorRunPuzzle). Turn the mirrors
## ('/' and '\') to bend the lantern's beam through every lens in one fired
## shot. A prism splits the beam into its two perpendicular directions, so the
## beam is a branching tree; walls stop it; lenses let it pass straight. The
## beam is hidden while planning; a miss shows only which lenses lit. Burn
## every fire in the budget without a hit and the mirrors reset to their start.

const REFLECT: Dictionary = {
	"/": { "right": "up", "up": "right", "left": "down", "down": "left" },
	"\\": { "right": "down", "down": "right", "left": "up", "up": "left" },
}
const STEP: Dictionary = {
	"up": Vector2i(0, -1), "down": Vector2i(0, 1), "left": Vector2i(-1, 0), "right": Vector2i(1, 0),
}
const PERP: Dictionary = {
	"right": ["up", "down"], "left": ["up", "down"], "up": ["left", "right"], "down": ["left", "right"],
}
## Cells a second the beam's front runs (the web's 0.42 px/ms at its ~35 px cell).
const SPEED: float = 12.0

var _lvl: Dictionary = {}
var _cell: float = 60.0
var _dealt: Dictionary = {}
var _orient: Dictionary = {}
## The shown tilt of each mirror (eases toward its orientation).
var _tilt: Dictionary = {}
var _walls: Dictionary = {}
var _fixed: Dictionary = {}
var _prisms: Dictionary = {}
var _targets: Dictionary = {}
var _trace: Dictionary = {}
var _hover: String = ""
var _revealed: bool = false
var _firing: bool = false
var _failed: bool = false
var _fires_used: int = 0
var _front: float = 0.0
var _total: float = 0.0
var _fade_at: float = -10.0
var _fade_trace: Dictionary = {}
var _fire_b: Side.Tag
var _pics: Dictionary = {}


# ── The rules ─────────────────────────────────────────────────────────────────

static func key(x: int, y: int) -> String:
	return "%d,%d" % [x, y]


## The beam tree for a layout and the mirrors' orientations ("x,y" -> "/" or
## "\"). Reflect at mirrors, split at prisms into two perpendicular beams,
## pass through lenses, stop at walls and the edge. A global (cell, dir) seen
## set and the guard bound the tree. Returns strokes ([{pts (cell centers, in
## cell units), start (distance along the tree where it begins)}]), crossed
## (lens key -> true) and hit (every lens crossed). The web's trace exactly.
static func trace(lvl: Dictionary, orient: Dictionary) -> Dictionary:
	var cols: int = int(Js.num(lvl["cols"]))
	var rows: int = int(Js.num(lvl["rows"]))
	var need: Dictionary = {}
	for tg: Dictionary in lvl.get("targets", []):
		need[key(int(tg["x"]), int(tg["y"]))] = true
	var walls: Dictionary = {}
	for w: Dictionary in lvl.get("walls", []):
		walls[key(int(w["x"]), int(w["y"]))] = true
	var mirrors: Dictionary = {}
	for m: Dictionary in lvl.get("mirrors", []):
		mirrors[key(int(m["x"]), int(m["y"]))] = true
	var prisms: Dictionary = {}
	var pr: Variant = lvl.get("prisms")
	if pr is Array:
		for p: Dictionary in pr:
			prisms[key(int(p["x"]), int(p["y"]))] = true
	var crossed: Dictionary = {}
	var seen: Dictionary = {}
	var strokes: Array = []
	var src: Dictionary = lvl["source"]
	var queue: Array = [{ "x": int(src["x"]), "y": int(src["y"]), "dir": str(src["dir"]), "first": true, "start": 0.0 }]
	var guard: int = cols * rows * 16
	while not queue.is_empty():
		var go: bool = guard > 0
		guard -= 1
		if not go:
			break
		var b: Dictionary = queue.pop_front()
		var x: int = b["x"]
		var y: int = b["y"]
		var dir: String = b["dir"]
		var first: bool = b["first"]
		var pts: PackedVector2Array = PackedVector2Array([Vector2(x + 0.5, y + 0.5)])
		var length: float = 0.0
		while true:
			var go2: bool = guard > 0
			guard -= 1
			if not go2:
				break
			var k: String = key(x, y)
			if not first and mirrors.has(k):
				dir = REFLECT[str(orient.get(k, "/"))][dir]
			if not first and prisms.has(k):
				for nd: String in PERP[dir]:
					queue.append({ "x": x, "y": y, "dir": nd, "first": true, "start": float(b["start"]) + length })
				break
			if need.has(k):
				crossed[k] = true
			var state: String = "%s,%s" % [k, dir]
			if seen.has(state):
				break
			seen[state] = true
			first = false
			var s: Vector2i = STEP[dir]
			var nx: int = x + s.x
			var ny: int = y + s.y
			if nx < 0 or ny < 0 or nx >= cols or ny >= rows:
				break
			if walls.has(key(nx, ny)):
				break
			x = nx
			y = ny
			length += 1.0
			pts.append(Vector2(x + 0.5, y + 0.5))
		if pts.size() >= 2:
			strokes.append({ "pts": pts, "start": float(b["start"]) })
	return { "strokes": strokes, "crossed": crossed, "hit": crossed.size() == need.size() }


## The start orientations of a layout.
static func start_orient(lvl: Dictionary) -> Dictionary:
	var o: Dictionary = {}
	for m: Dictionary in lvl.get("mirrors", []):
		o[key(int(m["x"]), int(m["y"]))] = str(m["init"])
	return o


static func flip(o: String) -> String:
	return "\\" if o == "/" else "/"


static func length_of(pts: PackedVector2Array) -> float:
	var l: float = 0.0
	for i: int in range(1, pts.size()):
		l += pts[i].distance_to(pts[i - 1])
	return l


## The polyline cut at a distance along it.
static func cut(pts: PackedVector2Array, upto: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	if upto <= 0.0 or pts.size() < 2:
		return out
	out.append(pts[0])
	var acc: float = 0.0
	for i: int in range(1, pts.size()):
		var seg: float = pts[i].distance_to(pts[i - 1])
		if acc + seg <= upto:
			out.append(pts[i])
			acc += seg
		else:
			out.append(pts[i - 1].lerp(pts[i], (upto - acc) / seg if seg > 0.0 else 0.0))
			break
	return out


# ── The board ─────────────────────────────────────────────────────────────────

func board_name() -> String:
	return "The Mirror Run"


func how_to() -> String:
	return "Press a mirror to turn it. Bend the lantern's beam through all %d lenses in one shot. The prism splits the beam in two, so both branches must land. The beam stays hidden until you fire; plan it, then fire." % _targets.size()


func board_size() -> Vector2:
	return Vector2(int(Js.num(_lvl["cols"])), int(Js.num(_lvl["rows"]))) * _cell


func build() -> void:
	_lvl = puzzle.get("mirror", {})
	var cols: int = int(Js.num(_lvl["cols"]))
	var rows: int = int(Js.num(_lvl["rows"]))
	_cell = floor(minf(84.0, 750.0 / float(maxi(cols, rows))))
	for k: String in ["rock", "lantern", "lens", "lens_lit", "prism", "mirror"]:
		_pics[k] = art(k)
	_dealt = start_orient(_lvl)
	_orient = _dealt.duplicate()
	for k: String in _orient:
		_tilt[k] = _angle_of(str(_orient[k]))
	for w: Dictionary in _lvl.get("walls", []):
		_walls[key(int(w["x"]), int(w["y"]))] = true
	for m: Dictionary in _lvl.get("mirrors", []):
		if m.get("fixed", false):
			_fixed[key(int(m["x"]), int(m["y"]))] = true
	var pr: Variant = _lvl.get("prisms")
	if pr is Array:
		for p: Dictionary in pr:
			_prisms[key(int(p["x"]), int(p["y"]))] = true
	for tg: Dictionary in _lvl.get("targets", []):
		_targets[key(int(tg["x"]), int(tg["y"]))] = true
	_retrace()


func _budget() -> int:
	return int(Js.num(_lvl["fireBudget"])) if _lvl.get("fireBudget") != null else -1


func _retrace() -> void:
	_trace = trace(_lvl, _orient)
	_total = 0.0
	for s: Dictionary in _trace["strokes"]:
		_total = maxf(_total, float(s["start"]) + length_of(s["pts"]))


func _angle_of(o: String) -> float:
	# The mirror's line, from vertical: '/' leans right, '\' leans left.
	return PI / 4.0 if o == "/" else -PI / 4.0


func extra(box: VBoxContainer) -> void:
	_fire_b = _button(box, "Fire the lantern", _fire)
	_fire_b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_fire_b.tooltip_text = "Space or Enter fires too"


func words() -> void:
	var b: int = _budget()
	var lens: int = _targets.size()
	var solved_now: bool = _revealed and bool(_trace["hit"])
	var lit: int = (_trace["crossed"] as Dictionary).size() if _revealed else 0
	var each: Array = [["%d of %d" % [lit, lens], "lenses lit"]]
	if b >= 0:
		each.append([maxi(0, b - _fires_used), "shot left" if b - _fires_used == 1 else "shots left", b - _fires_used <= 1 and not solved_now])
	tally(each)
	var col: Color = Side.ink(true)
	var says: String = "Plan the path, then fire."
	if solved_now:
		says = "The beam strikes true."
		col = GOLD
	elif _failed:
		says = "Out of fires. The mirrors reset. Plan it through."
		col = RED
	elif _revealed:
		says = "Lit %d of %d lenses. Turn the mirrors and fire again." % [(_trace["crossed"] as Dictionary).size(), lens]
		col = RED
	note(says, col)
	if _fire_b != null:
		_fire_b.disabled = solved_now or _firing or _failed
		_fire_b.text = ("Lens lit" if solved_now else "Resetting" if _failed else "Firing" if _firing else "Fire again" if _revealed else "Fire the lantern")


func on_reset() -> void:
	# The mirrors back to their start; fires spent stay spent.
	if _firing or _failed:
		return
	_orient = _dealt.duplicate()
	_revealed = false
	_retrace()


func on_key(e: InputEvent) -> bool:
	if e.is_action_pressed("fish_act"):
		_fire()
		return true
	return false


func _fire() -> void:
	if won or _firing or _failed:
		return
	Rumble.tap(18)
	Sound.cannon()
	_fires_used += 1
	_revealed = false
	_firing = true
	_front = 0.0
	words()


func _finish() -> void:
	_firing = false
	_revealed = true
	if bool(_trace["hit"]):
		win()
	else:
		_fade_at = t
		_fade_trace = _trace
		Sound.slack()
		var b: int = _budget()
		if b >= 0 and _fires_used >= b:
			_failed = true
			shake()
			get_tree().create_timer(1.2).timeout.connect(_after_bust)
	words()


func _after_bust() -> void:
	_orient = _dealt.duplicate()
	_fires_used = 0
	_revealed = false
	_failed = false
	_retrace()
	words()


func _cell_key(p: Vector2) -> String:
	var x: int = int(floor(p.x / _cell))
	var y: int = int(floor(p.y / _cell))
	if x < 0 or y < 0 or x >= int(Js.num(_lvl["cols"])) or y >= int(Js.num(_lvl["rows"])):
		return ""
	return key(x, y)


func board_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var k: String = _cell_key((e as InputEventMouseMotion).position)
		_hover = k if _orient.has(k) and not _fixed.has(k) else ""
		canvas.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _hover != "" else Control.CURSOR_ARROW
	elif e is InputEventMouseButton:
		var mb: InputEventMouseButton = e
		if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
			return
		var k2: String = _cell_key(mb.position)
		if k2 == "" or not _orient.has(k2) or _fixed.has(k2):
			return
		if won or _firing or _failed:
			return
		Rumble.tap(12)
		Sound.plip()
		_orient[k2] = flip(str(_orient[k2]))
		_revealed = false
		_retrace()
		words()


func tick(delta: float) -> void:
	var k: float = 1.0 - exp(-delta * 18.0)
	for m: String in _orient:
		_tilt[m] = lerp_angle(float(_tilt[m]), _angle_of(str(_orient[m])), k)
	if _firing:
		var dur: float = clampf(_total / SPEED, 0.7, 2.1)
		_front += delta * (_total / dur if dur > 0.0 else 1.0)
		if _front >= _total:
			_front = _total
			_finish()


func _pts(cells: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in cells:
		out.append(p * _cell)
	return out


func _beam(tr: Dictionary, front: float, col: Color, alpha: float, head: bool) -> void:
	for s: Dictionary in tr["strokes"]:
		var vis: float = front - float(s["start"])
		if vis <= 0.0:
			continue
		var pts: PackedVector2Array = _pts(cut(s["pts"], vis))
		if pts.size() < 2:
			continue
		canvas.draw_polyline(pts, Color(col, 0.1 * alpha), 22.0, true)
		canvas.draw_polyline(pts, Color(col, 0.22 * alpha), 10.0, true)
		canvas.draw_polyline(pts, Color(col.lerp(Color.WHITE, 0.3), 0.95 * alpha), 3.4, true)
		if head and vis < length_of(s["pts"]):
			var hp: Vector2 = pts[pts.size() - 1]
			glow(hp, 16.0, col, 1.0)
			canvas.draw_circle(hp, 4.0, Color.WHITE)


func draw_board() -> void:
	var cols: int = int(Js.num(_lvl["cols"]))
	var rows: int = int(Js.num(_lvl["rows"]))
	var cs: Vector2 = Vector2(_cell, _cell)
	for y: int in rows:
		for x: int in cols:
			var hot: bool = _hover == key(x, y) and not (won or _firing)
			square(Rect2(Vector2(x, y) * _cell + Vector2(1.5, 1.5), cs - Vector2(3, 3)), 1.0 if hot else 0.0)
	var crossed: Dictionary = _trace["crossed"]
	for k: String in _walls:
		piece(_pics["rock"], _centre(k), _cell * 0.94)
	# The beam goes under the glass and the mirrors it meets.
	if _firing:
		_beam(_trace, _front, HOT, 1.0, true)
	elif won:
		_beam(_trace, _total + 1.0, GOLD, 0.85 + 0.15 * sin(t * 5.0), false)
	elif t - _fade_at < 0.35 and not _fade_trace.is_empty():
		_beam(_fade_trace, 9999.0, HOT, 1.0 - (t - _fade_at) / 0.35, false)
	# The lantern, and which way it shines.
	var src: Dictionary = _lvl["source"]
	var sc: Vector2 = (Vector2(int(src["x"]), int(src["y"])) + Vector2(0.5, 0.5)) * _cell
	var sd: Vector2 = Vector2(STEP[str(src["dir"])])
	glow(sc, _cell * 0.9, GOLD, 0.5 + 0.08 * sin(t * 4.0))
	if not _firing and not won:
		var tip: Vector2 = sc + sd * _cell * 0.74
		var side_way: Vector2 = Vector2(-sd.y, sd.x) * _cell * 0.12
		canvas.draw_colored_polygon(PackedVector2Array([tip, tip - sd * _cell * 0.17 + side_way, tip - sd * _cell * 0.17 - side_way]), GOLD)
	piece(_pics["lantern"], sc, _cell * 0.94)
	for k: String in _prisms:
		piece(_pics["prism"], _centre(k), _cell * 0.92)
	# Lenses: lit when the last shot crossed them.
	for k: String in _targets:
		var c: Vector2 = _centre(k)
		var lit: bool = _revealed and crossed.has(k)
		var bounce: float = 0.0
		if won:
			bounce = sin(clampf((t - won_at) / 0.46, 0.0, 1.0) * PI) * 0.2
		if lit:
			glow(c, _cell * (0.95 + bounce), GOLD, 0.75)
		piece(_pics["lens_lit" if lit else "lens"], c, _cell * 0.8 * (1.0 + bounce))
	# Mirrors: stood on their pivots; one that will not turn is dull.
	for k: String in _orient:
		piece(_pics["mirror"], _centre(k), _cell * 1.16, float(_tilt[k]), Color(0.55, 0.58, 0.62) if _fixed.has(k) else Color.WHITE)


func _centre(k: String) -> Vector2:
	var p: PackedStringArray = k.split(",")
	return (Vector2(int(p[0]), int(p[1])) + Vector2(0.5, 0.5)) * _cell
