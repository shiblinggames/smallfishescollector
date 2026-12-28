extends PuzzleBoard
## THE CIPHER DIALS (port of expeditions/CipherDialsPuzzle). A manifest is
## sealed behind a row of wax dials, rigged so a turn of one also turns the
## dials on either side of it. Line every seal to the brass index at the top
## (position 0) at once. Scrambled from the aligned row by random turns, so it
## is always solvable. State is the running turn count per dial (dials only
## ever turn forward); a dial is aligned when its count is a whole multiple of
## the positions.

const DIAL: float = 154.0
const BETWEEN: float = 14.0
const TOP: float = 46.0

var _face: Texture2D = art("dial")
var _hand: Texture2D = art("hand")
var _n: int = 5
var _positions: int = 3
var _start: Array = []
var _turned: Array = []
## The shown angle of each pointer and its spin (a spring toward the count).
var _ang: Array = []
var _vel: Array = []
var _hover: int = -1
var _turns: int = 0


# ── The rules ─────────────────────────────────────────────────────────────────

## Turn dial i one notch: its immediate neighbors turn with it (an end dial
## has only the one).
static func turn(state: Array, n: int, i: int) -> Array:
	var next: Array = state.duplicate()
	for j: int in [i - 1, i, i + 1]:
		if j >= 0 and j < n:
			next[j] = int(next[j]) + 1
	return next


static func aligned(v: int, positions: int) -> bool:
	return v % positions == 0


static func aligned_count(state: Array, positions: int) -> int:
	var n: int = 0
	for v: int in state:
		if aligned(v, positions):
			n += 1
	return n


static func solved(state: Array, positions: int) -> bool:
	return aligned_count(state, positions) == state.size()


## Scramble from the aligned row with random turns; retry until at least one
## seal is off the index (the web's guard), and never hand back a solved row.
static func scramble(n: int, positions: int, turns: int) -> Array:
	while true:
		for attempt: int in 16:
			var s: Array = []
			s.resize(n)
			s.fill(0)
			for k: int in turns:
				s = turn(s, n, randi() % n)
			if not solved(s, positions):
				return s
	return []


# ── The board ─────────────────────────────────────────────────────────────────

func board_name() -> String:
	return "The Cipher Dials"


func how_to() -> String:
	return "Press a dial to turn it one notch. Turning one also turns the dials on either side of it. Line every seal up with the gold mark at the top."


func board_size() -> Vector2:
	return Vector2(_n * DIAL + (_n - 1) * BETWEEN, DIAL + TOP)


func build() -> void:
	_n = int(Js.num(puzzle.get("dials"))) if puzzle.get("dials") != null else 5
	_positions = int(Js.num(puzzle.get("positions"))) if puzzle.get("positions") != null else 3
	var turns: int = int(Js.num(puzzle.get("scrambleTurns"))) if puzzle.get("scrambleTurns") != null else 9
	_start = scramble(_n, _positions, turns)
	_turned = _start.duplicate()
	for i: int in _n:
		_ang.append(_target(i))
		_vel.append(0.0)


func _target(i: int) -> float:
	return float(_turned[i]) * TAU / float(_positions)


func words() -> void:
	tally([["%d of %d" % [aligned_count(_turned, _positions), _n], "sealed"], [_turns, "turn" if _turns == 1 else "turns"]])
	note("The cipher reads true." if won else "A lit dial is a seal on its mark.", GOLD if won else Side.ink(true))


func on_reset() -> void:
	# Back to the scramble this board was dealt; the pointers wind on round
	# to it, never backward.
	for i: int in _n:
		var now: int = int(_turned[i])
		var want: int = int(_start[i])
		while posmod(now, _positions) != posmod(want, _positions):
			now += 1
		_turned[i] = now
	_start = _turned.duplicate()
	_turns = 0


func _dial_at(p: Vector2) -> int:
	var i: int = int(floor(p.x / (DIAL + BETWEEN)))
	if i < 0 or i >= _n:
		return -1
	if p.distance_to(_centre(i)) > DIAL * 0.5:
		return -1
	return i


func _centre(i: int) -> Vector2:
	return Vector2(i * (DIAL + BETWEEN) + DIAL / 2.0, TOP + DIAL / 2.0)


func board_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_hover = _dial_at((e as InputEventMouseMotion).position)
	elif e is InputEventMouseButton:
		var mb: InputEventMouseButton = e
		if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed or won:
			return
		var i: int = _dial_at(mb.position)
		if i < 0:
			return
		_turned = turn(_turned, _n, i)
		_turns += 1
		Rumble.tap(8)
		Sound.plip()
		for j: int in [i - 1, i, i + 1]:
			if j >= 0 and j < _n and aligned(int(_turned[j]), _positions):
				Sound.job_tick(aligned_count(_turned, _positions) * 2)
				break
		if solved(_turned, _positions):
			win()
		words()


func tick(delta: float) -> void:
	# A springy turn that overshoots a touch and settles.
	for i: int in _n:
		var a: float = float(_ang[i])
		var v: float = float(_vel[i])
		v += (_target(i) - a) * 320.0 * delta
		v *= exp(-delta * 19.0)
		_ang[i] = a + v * delta
		_vel[i] = v


func draw_board() -> void:
	for i: int in _n:
		var c: Vector2 = _centre(i)
		var on: bool = aligned(int(_turned[i]), _positions)
		var r: float = DIAL * 0.5
		var sweep: float = 0.0
		if won:
			sweep = clampf(1.0 - absf(t - won_at - 0.12 * i - 0.2) / 0.3, 0.0, 1.0)
		glow(c, r * 1.55, GOLD, (0.6 if on else 0.0) + sweep * 0.4)
		var near: bool = _hover >= 0 and not won and absi(i - _hover) <= 1
		if near:
			canvas.draw_circle(c, r + (7.0 if i == _hover else 4.0), Color(0.86, 0.93, 0.92, 0.75 if i == _hover else 0.3), true, -1.0, true)
		piece(_face, c, DIAL, 0.0, Color.WHITE if on or won else Color(0.74, 0.76, 0.8))
		# A notch in the wax for each place it can stop.
		for k: int in _positions:
			var d: Vector2 = Vector2.from_angle(-PI / 2.0 + TAU * k / float(_positions))
			canvas.draw_line(c + d * r * 0.52, c + d * r * 0.68, Color(0.16, 0.05, 0.04, 0.8), 7.0, true)
		# The mark over it that every seal has to meet.
		canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r - 8), c + Vector2(-13, -r - 32), c + Vector2(13, -r - 33)]), GOLD)
		# The hand turns about its hub, which is at the foot of the picture.
		var pa: float = float(_ang[i])
		var h: float = r * 0.86
		canvas.draw_set_transform(c + Vector2(shaken(), 0), pa)
		var sz: Vector2 = _hand.get_size() * (h / float(_hand.get_height()))
		canvas.draw_texture_rect(_hand, Rect2(Vector2(-sz.x / 2.0, -h + sz.x * 0.5), sz), false)
		canvas.draw_set_transform(Vector2(shaken(), 0))
