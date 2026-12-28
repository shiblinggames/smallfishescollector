class_name PuzzleBoard
extends SideMenu
## A CAMPAIGN PUZZLE'S BOARD (the five boards of app/(app)/expeditions:
## the beacon chain, the cipher dials, the mirror run, the cargo shuffle and
## the tumbler lock). Each is its own script; make() picks it by the node's
## puzzle kind (no kind is the beacon chain, as on the web). finished(solved)
## when it is cracked or put down.
##
## This holds what the five share, with no panel (game/side_menu.gd,
## 2026-12-28): the name, the how-to, the counters as large numbers and the
## buttons on the dark field; the board straight on the softened sea, its
## pieces painted (port_art/pz_*.png); the shake of a busted budget, the words
## between stages, and the solve (a moment, then the reveal on the field and
## "Log it", with the solved board still lit beside it). Each board keeps its
## rules as static funcs, so the rules can be checked headless
## (tests/puzzle_check.gd).

signal finished(solved: bool)

const GOLD: Color = Color(0.98, 0.76, 0.33)
const HOT: Color = Color(1.0, 0.92, 0.7)
## What is running out, and what went wrong.
const RED: Color = SideMenu.BAD
## The sea's room for a board.
const ROOM: Vector2 = Vector2(840, 760)

var puzzle: Dictionary = {}
## The board, drawn by draw_board() and pressed through board_input().
var canvas: Control
var t: float = 0.0
var won: bool = false
var won_at: float = -10.0
var _revealed_now: bool = false
var _count: HBoxContainer
var _note_l: Label
var _reset_b: Side.Tag
var _shake_at: float = -10.0
var _flash_text: String = ""
var _flash_at: float = -10.0
var _flash_len: float = 0.9
var _done: bool = false


static func make(pz: Dictionary) -> PuzzleBoard:
	var kind: String = str(pz["kind"]) if pz.get("kind") != null else "beacon"
	var path: String = "res://game/puzzles/%s.gd" % kind
	if not ResourceLoader.exists(path):
		return null
	var b: PuzzleBoard = (load(path) as GDScript).new()
	b.puzzle = pz
	return b


func _init() -> void:
	night = true
	wide = 640.0


# ── What each board gives ─────────────────────────────────────────────────────

func board_name() -> String:
	return "A Puzzle"


func how_to() -> String:
	return ""


func board_size() -> Vector2:
	return Vector2(400, 400)


## Read the puzzle and set up the board (before anything is drawn).
func build() -> void:
	pass


## Extra buttons under the counters.
func extra(_box: VBoxContainer) -> void:
	pass


## The counters (tally) and the line under them (note).
func words() -> void:
	pass


func draw_board() -> void:
	pass


func board_input(_e: InputEvent) -> void:
	pass


## A key on the board: true when the board used it.
func on_key(_e: InputEvent) -> bool:
	return false


func on_reset() -> void:
	pass


func tick(_delta: float) -> void:
	pass


# ── The field and the sea ─────────────────────────────────────────────────────

func _ready() -> void:
	heading = board_name()
	build()
	canvas = Control.new()
	canvas.size = board_size()
	canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	canvas.draw.connect(_paint_board)
	canvas.gui_input.connect(board_input)
	super._ready()
	add_child(canvas)
	_place_board()
	resized.connect(_place_board)
	words()
	canvas.modulate.a = 0.0
	Motion.ease_fade(create_tween(), canvas, "modulate:a", 1.0, 0.25)


## In the middle of the open sea, right of the field.
func _place_board() -> void:
	var from: float = wide + Side.Field.WANDER
	canvas.position = (Vector2(from + (size.x - from) / 2.0, size.y / 2.0 + 18.0) - canvas.size / 2.0).floor()


func _fill(box: VBoxContainer, _v: VBoxContainer) -> void:
	_field.gap(4, box)
	if _revealed_now:
		_reveal_in(box)
		return
	_says(box, how_to())
	_field.gap(10, box)
	_count = HBoxContainer.new()
	_count.add_theme_constant_override("separation", 34)
	_field.pad(0, box).add_child(_count)
	_field.gap(16, box)
	_note_l = Side.word(_field.pad(0, box), "", 23, Side.ink(true), false, "read", true)
	_note_l.custom_minimum_size.y = 58.0
	_field.gap(14, box)
	var v: VBoxContainer = _field.pad(12, box)
	extra(v)
	_reset_b = quiet(v, "Reset", func() -> void:
		if won:
			return
		Rumble.tap(10)
		on_reset()
		words())


## A quiet button on the field.
func quiet(v: Control, says: String, press: Callable) -> Side.Tag:
	var b: Side.Tag = Side.Tag.new(says, true, true, true)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(press)
	v.add_child(b)
	return b


## The counters: [[number, what it counts, running out], ...], large.
func tally(each: Array) -> void:
	if _count == null or not is_instance_valid(_count):
		return
	for c: Node in _count.get_children():
		_count.remove_child(c)
		c.queue_free()
	for o: Array in each:
		var one: VBoxContainer = VBoxContainer.new()
		one.add_theme_constant_override("separation", -6)
		_count.add_child(one)
		Side.word(one, str(o[0]), 50, RED if o.size() > 2 and o[2] else Side.ink(true))
		Side.word(one, str(o[1]), 21, Side.soft(true), false, "read")


func note(says: String, col: Color = Side.ink(true)) -> void:
	if _note_l != null and is_instance_valid(_note_l):
		_note_l.text = says
		_note_l.add_theme_color_override("font_color", col)


## Leave, Escape and the pad's B all put it down.
func close() -> void:
	put_down()


func put_down() -> void:
	if _done:
		return
	if won:
		log_it()
		return
	_done = true
	finished.emit(false)
	queue_free()


func log_it() -> void:
	if _done:
		return
	_done = true
	finished.emit(true)
	queue_free()


func _unhandled_input(e: InputEvent) -> void:
	if _done:
		return
	if e.is_action_pressed("fish_back"):
		get_viewport().set_input_as_handled()
		put_down()
		return
	if won:
		if e.is_action_pressed("fish_act") and _revealed_now:
			get_viewport().set_input_as_handled()
			log_it()
	elif on_key(e):
		get_viewport().set_input_as_handled()
		return
	# A board over the sea keeps the sea's own keys from reaching it.
	if e is InputEventKey:
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	t += delta
	tick(delta)
	canvas.queue_redraw()


## How far the board is shaken aside just now.
func shaken() -> float:
	var k: float = t - _shake_at
	return sin(k * 52.0) * 8.0 * (1.0 - k / 0.4) if k < 0.4 else 0.0


func _paint_board() -> void:
	canvas.draw_set_transform(Vector2(shaken(), 0))
	draw_board()
	canvas.draw_set_transform(Vector2.ZERO)
	var f: float = t - _flash_at
	if f < _flash_len:
		var a: float = clampf(minf(f / 0.15, (_flash_len - f) / 0.2), 0.0, 1.0)
		var c: Vector2 = canvas.size / 2.0
		glow(c, canvas.size.x * 0.7, Side.OUTLINE, 0.9 * a)
		ink(_flash_text, c, 58, Color(GOLD, a))


# ── What the boards call ──────────────────────────────────────────────────────

## A busted budget: the board shakes (and the board resets itself).
func shake() -> void:
	_shake_at = t
	Rumble.buzz([0, 40, 30, 60])
	Sound.slack()


## A stage done: its line across the board for a moment.
func flash(text: String, length: float = 0.9) -> void:
	_flash_text = text
	_flash_at = t
	_flash_len = length


## Solved. The moment, then the reveal on the field.
func win() -> void:
	if won:
		return
	won = true
	won_at = t
	if _reset_b != null:
		_reset_b.disabled = true
	Sound.perfect()
	Rumble.buzz([0, 20, 30, 40])
	words()
	get_tree().create_timer(1.1).timeout.connect(_reveal)


func _reveal() -> void:
	if _done:
		return
	_revealed_now = true
	_paint()
	Sound.seal(true)


func _reveal_in(box: VBoxContainer) -> void:
	Side.word(_field.pad(0, box), "Cracked", 34, GOLD)
	_field.gap(10, box)
	var rv: Variant = puzzle.get("reveal")
	var l: Label = Side.word(_field.pad(0, box), str(rv) if rv != null and str(rv) != "" else "Cracked. Log it in your book and sail on.", 24, Side.ink(true), false, "read", true)
	l.modulate.a = 0.0
	l.create_tween().tween_property(l, "modulate:a", 1.0, 0.5)
	_field.gap(26, box)
	_button(_field.pad(0, box), "Log it", log_it).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


## A painted piece, its middle on `at`, `w` along its longer side, turned `rot`.
func piece(tex: Texture2D, at: Vector2, w: float, rot: float = 0.0, tint: Color = Color.WHITE) -> void:
	if tex == null or tint.a <= 0.0:
		return
	var sz: Vector2 = tex.get_size() * (w / maxf(tex.get_width(), tex.get_height()))
	canvas.draw_set_transform(at + Vector2(shaken(), 0), rot)
	canvas.draw_texture_rect(tex, Rect2(-sz / 2.0, sz), false, tint)
	canvas.draw_set_transform(Vector2(shaken(), 0))


static func art(name: String) -> Texture2D:
	return Skipper.tex("pz_%s.png" % name)


## A square of the board on the sea: a faint pale wash, brighter under the
## pointer.
func square(r: Rect2, hot: float = 0.0) -> void:
	Side.slip(canvas, PackedVector2Array([r.position + Vector2(1, 2), Vector2(r.end.x, r.position.y), r.end - Vector2(1, 1), Vector2(r.position.x, r.end.y)]), Color(0.86, 0.93, 0.92, 0.1 + 0.16 * hot))


## Text centered on a point of the board, edged for the sea.
func ink(s: String, at: Vector2, px: int, col: Color) -> void:
	var f: Font = Kit.font("title", 800)
	var sz: Vector2 = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	var p: Vector2 = Vector2(at.x - sz.x / 2.0, at.y + f.get_ascent(px) - sz.y / 2.0)
	canvas.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 14, Color(Side.OUTLINE, col.a))
	canvas.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


## A soft round light.
func glow(c: Vector2, r: float, col: Color, strength: float) -> void:
	if strength > 0.0:
		canvas.draw_texture_rect(FxSheet.glow(), Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(col, clampf(strength, 0.0, 1.0)))
