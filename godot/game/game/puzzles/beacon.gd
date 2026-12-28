extends PuzzleBoard
## THE BEACON CHAIN (port of expeditions/BeaconChainPuzzle; Lights Out). The
## smuggler's lane is marked by signal beacons wired as a tamper failsafe:
## pressing one flips it and the beacons above, below and beside it. Light the
## whole chain at once. The board is scrambled from the all-lit chain by
## random presses, so it is always solvable.

const CELL: float = 164.0
const BETWEEN: float = 10.0

var _fire: Texture2D = art("beacon_lit")
var _cold: Texture2D = art("beacon")
var _cols: int = 4
var _rows: int = 4
var _start: Array = []
var _lit: Array = []
## The light shown in each beacon (eases toward lit or dark).
var _glow: Array = []
var _flip_at: Array = []
var _hover: int = -1
var _taps: int = 0
var _last: int = 0


# ── The rules ─────────────────────────────────────────────────────────────────

## Press beacon i: it and its orthogonal neighbors flip.
static func tap(board: Array, cols: int, rows: int, i: int) -> Array:
	var c: int = i % cols
	var r: int = i / cols
	var next: Array = board.duplicate()
	for d: Vector2i in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		var cc: int = c + d.x
		var rr: int = r + d.y
		if cc < 0 or cc >= cols or rr < 0 or rr >= rows:
			continue
		next[rr * cols + cc] = not next[rr * cols + cc]
	return next


static func dark_count(board: Array) -> int:
	var n: int = 0
	for v: bool in board:
		if not v:
			n += 1
	return n


static func solved(board: Array) -> bool:
	return dark_count(board) == 0


## Scramble from the all-lit chain with random presses; retry until it is
## meaningfully tangled (the web's guard: at least max(6, 35%) dark, else the
## darkest of 16 tries), and never hand back a chain already lit.
static func scramble(cols: int, rows: int, taps: int) -> Array:
	var n: int = cols * rows
	var min_dark: int = maxi(6, int(floor(n * 0.35)))
	var out: Array = []
	while out.is_empty():
		var lit: Array = []
		lit.resize(n)
		lit.fill(true)
		var best: Array = lit.duplicate()
		for attempt: int in 16:
			var s: Array = lit.duplicate()
			for k: int in taps:
				s = tap(s, cols, rows, randi() % n)
			var dark: int = dark_count(s)
			if dark >= min_dark:
				return s
			if dark > dark_count(best):
				best = s
		if dark_count(best) > 0:
			out = best
	return out


# ── The board ─────────────────────────────────────────────────────────────────

func board_name() -> String:
	return "The Beacon Chain"


func how_to() -> String:
	return "Press a beacon to light it or put it out. Each press also flips the beacons above, below, left and right of it. Light every beacon at once."


func board_size() -> Vector2:
	return Vector2(_cols * CELL + (_cols - 1) * BETWEEN, _rows * CELL + (_rows - 1) * BETWEEN)


func build() -> void:
	_cols = int(Js.num(puzzle.get("cols"))) if puzzle.get("cols") != null else 4
	_rows = int(Js.num(puzzle.get("rows"))) if puzzle.get("rows") != null else 4
	var taps: int = int(Js.num(puzzle.get("scrambleTaps"))) if puzzle.get("scrambleTaps") != null else 12
	_start = scramble(_cols, _rows, taps)
	_lit = _start.duplicate()
	for i: int in _lit.size():
		_glow.append(1.0 if _lit[i] else 0.0)
		_flip_at.append(-10.0)


func words() -> void:
	var lit: int = _lit.size() - dark_count(_lit)
	tally([["%d of %d" % [lit, _lit.size()], "lit"], [_taps, "press" if _taps == 1 else "presses"]])
	note("The chain blazes as one." if won else "Light every beacon at once.", GOLD if won else Side.ink(true))


func on_reset() -> void:
	_lit = _start.duplicate()
	_taps = 0
	for i: int in _lit.size():
		_flip_at[i] = t


func _cell_at(p: Vector2) -> int:
	var c: int = int(floor(p.x / (CELL + BETWEEN)))
	var r: int = int(floor(p.y / (CELL + BETWEEN)))
	if c < 0 or r < 0 or c >= _cols or r >= _rows:
		return -1
	if p.x - c * (CELL + BETWEEN) > CELL or p.y - r * (CELL + BETWEEN) > CELL:
		return -1
	return r * _cols + c


func board_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_hover = _cell_at((e as InputEventMouseMotion).position)
	elif e is InputEventMouseButton:
		var mb: InputEventMouseButton = e
		if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed or won:
			return
		var i: int = _cell_at(mb.position)
		if i < 0:
			return
		_press(i)


func _press(i: int) -> void:
	var was: Array = _lit
	_lit = tap(_lit, _cols, _rows, i)
	_taps += 1
	_last = i
	for k: int in _lit.size():
		if _lit[k] != was[k]:
			_flip_at[k] = t
	Rumble.tap(8)
	Sound.plip()
	if solved(_lit):
		win()
	words()


func _neighbors(i: int) -> Array:
	var out: Array = [i]
	var c: int = i % _cols
	var r: int = i / _cols
	if c > 0:
		out.append(i - 1)
	if c < _cols - 1:
		out.append(i + 1)
	if r > 0:
		out.append(i - _cols)
	if r < _rows - 1:
		out.append(i + _cols)
	return out


func tick(delta: float) -> void:
	var k: float = 1.0 - exp(-delta * 10.0)
	for i: int in _lit.size():
		_glow[i] = lerpf(float(_glow[i]), 1.0 if _lit[i] else 0.0, k)


func draw_board() -> void:
	var cross: Array = _neighbors(_hover) if _hover >= 0 and not won else []
	var lc: Vector2 = _centre(_last)
	for i: int in _lit.size():
		var c: Vector2 = _centre(i)
		var g: float = float(_glow[i])
		# The solve: a wave of light out from the last beacon pressed.
		var wave: float = 0.0
		if won:
			var d: float = t - won_at - lc.distance_to(c) / 900.0
			wave = clampf(1.0 - absf(d - 0.15) / 0.25, 0.0, 1.0)
		square(Rect2(c - Vector2(CELL, CELL) / 2.0, Vector2(CELL, CELL)), (1.0 if i == _hover else 0.5) if cross.has(i) else 0.0)
		var pop: float = clampf(1.0 - (t - float(_flip_at[i])) / 0.3, 0.0, 1.0)
		var w: float = CELL * 0.86 * (1.0 + 0.1 * sin(pop * PI) + 0.08 * wave)
		var flick: float = 0.9 + 0.1 * sin(t * 9.0 + i * 1.7) * sin(t * 5.3 + i)
		glow(c + Vector2(0, -CELL * 0.16), CELL * (0.66 + 0.16 * wave), GOLD, g * 0.5 * flick + wave * 0.4)
		piece(_cold, c, w)
		piece(_fire, c, w, 0.0, Color(1, 1, 1, g))


func _centre(i: int) -> Vector2:
	var c: int = i % _cols
	var r: int = i / _cols
	return Vector2(c * (CELL + BETWEEN) + CELL / 2.0, r * (CELL + BETWEEN) + CELL / 2.0)
