extends VBoxContainer
## ONE SKILL'S RENOWN AS A STAT SHEET (Kong, 2026-12-29: "looks like a menu
## page instead of a page where you're adding stats"). What is left to spend
## stands at the top; every stat has its gain in large figures and its own
## minus and plus. Points put in are only pencilled (the gain in colour, the
## count of what is left going down) until they are kept, all together, so a
## wrong press costs nothing. Points already kept come back only with a token.
## Two of these make the guide's Renown page: Fishing on the paper, Navigation
## on the sea.

## What a gain is of, where the rules' own word leaves a doubt.
const OF: Dictionary = { "bounty": "from fish sales", "plunder": "battle doubloons" }

signal keep(adds: Dictionary)
signal take_back
signal buy_token

var skill: String = "fishing"
var night: bool = false
## Renown.state, and what a purse holds (for a token).
var st: Dictionary = {}
var purse: float = 0.0
## The skill's own level, for a board not open yet.
var level_now: int = 0
var busy: bool = false

## What is pencilled in: stat id -> points.
var adds: Dictionary = {}
var _left: Label
var _left_says: Label
var _foot: HBoxContainer
## stat id -> { gain, pts, less, more }
var _rows: Dictionary = {}


func _title() -> String:
	return "Fishing" if skill == "fishing" else "Navigation"


func _ready() -> void:
	add_theme_constant_override("separation", 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head: HBoxContainer = _line(self, 12)
	var nm: Label = _word(head, _title(), 38, Side.ink(night))
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if st["reached"]:
		_left = _word(head, "", 58, Side.ink(night))
		_left_says = _word(head, "", 24, Side.ink(night), "read")
		_left_says.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_gap(6)
	for s: Dictionary in Renown.STATS[skill]:
		_stat(s)
	_gap(14)
	if st["reached"]:
		var pg: Array = st["progress"]
		var c: Control = Side.climb(self, "XP to the next point", float(pg[0]), float(pg[1]), "", night, 400.0)
		c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	else:
		var c: Control = Side.climb(self, "Opens at %s" % _title(), level_now, 100, "", night, 400.0)
		c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_gap(10)
	_foot = _line(self, 18)
	_foot.custom_minimum_size = Vector2(0, 74)
	_paint()


# ── A stat ────────────────────────────────────────────────────────────────────

func _stat(s: Dictionary) -> void:
	var id: String = s["id"]
	var h: HBoxContainer = _line(self, 10)
	h.custom_minimum_size = Vector2(0, 98)
	var t: VBoxContainer = VBoxContainer.new()
	t.add_theme_constant_override("separation", -3)
	t.alignment = BoxContainer.ALIGNMENT_CENTER
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(t)
	_word(t, str(s["name"]), 30, Side.ink(night))
	_word(t, "%s a point%s" % [figure(s, 1), ", up to 30%" if id == "patience" else ""], 23, Side.soft(night), "read")
	# (The whole of it, for whoever points at it.)
	h.mouse_filter = Control.MOUSE_FILTER_STOP
	h.tooltip_text = str(s["blurb"])
	# The gain, the part that matters: a figure and what it is of.
	var g: VBoxContainer = VBoxContainer.new()
	g.add_theme_constant_override("separation", -6)
	g.alignment = BoxContainer.ALIGNMENT_CENTER
	g.custom_minimum_size = Vector2(176, 0)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(g)
	var gain: Label = _word(g, "", 42, Side.ink(night))
	gain.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var of: Label = _word(g, str(OF.get(id, s["unit"])), 23, Side.soft(night), "read")
	of.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_side_gap(h, 8)
	var less: Step = Step.new(false, night)
	h.add_child(less)
	var pts: Label = _word(h, "", 34, Side.ink(night))
	pts.custom_minimum_size = Vector2(46, 0)
	pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var more: Step = Step.new(true, night)
	h.add_child(more)
	less.set_meta("key", "less/" + id)
	more.set_meta("key", "more/" + id)
	less.pressed.connect(func() -> void: _pencil(id, -1))
	more.pressed.connect(func() -> void: _pencil(id, 1))
	_rows[id] = { "stat": s, "gain": gain, "pts": pts, "less": less, "more": more }


func free_points() -> int:
	var n: int = int(st["available"])
	for id: String in adds:
		n -= int(adds[id])
	return n


## A point in, or a pencilled one back out.
func _pencil(id: String, by: int) -> void:
	var now: int = int(adds.get(id, 0)) + by
	if busy or now < 0 or (by > 0 and free_points() <= 0):
		return
	if now == 0:
		adds.erase(id)
	else:
		adds[id] = now
	Sound.plip()
	Rumble.tap(8)
	_paint()
	for l: Label in [_rows[id]["gain"], _rows[id]["pts"], _left]:
		_bump(l)


func _bump(l: Label) -> void:
	l.pivot_offset = l.size / 2.0
	var tw: Tween = l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.22).from(Vector2(1.16, 1.16)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ── How it stands ─────────────────────────────────────────────────────────────

func _paint() -> void:
	var spare: int = free_points() if st["reached"] else 0
	var gold: Color = Paper.NIGHT_GOLD if night else Paper.MONEY
	if _left != null:
		_left.text = str(spare)
		_left.add_theme_color_override("font_color", gold if spare > 0 else Side.soft(night))
		_left_says.text = "point to spend" if spare == 1 else "points to spend"
	for id: String in _rows:
		var r: Dictionary = _rows[id]
		var had: int = int(Js.num((st["alloc"] as Dictionary).get(id)))
		var add: int = int(adds.get(id, 0))
		var lit: Color = gold if add > 0 else (Side.ink(night) if had > 0 else Color(Side.soft(night), 0.8))
		(r["gain"] as Label).text = figure(r["stat"], had + add)
		(r["gain"] as Label).add_theme_color_override("font_color", lit)
		(r["pts"] as Label).text = str(had + add)
		(r["pts"] as Label).add_theme_color_override("font_color", lit)
		(r["less"] as Step).able(add > 0 and not busy)
		(r["more"] as Step).able(spare > 0 and not busy)
	_paint_foot()


## The gain alone, without its unit ("+4%", "+9").
static func figure(s: Dictionary, points: int) -> String:
	return Renown.total_text(s, float(points)).trim_suffix(" " + str(s["unit"]))


func _paint_foot() -> void:
	for c: Node in _foot.get_children():
		_foot.remove_child(c)
		c.queue_free()
	if not adds.is_empty():
		var n: int = int(st["available"]) - free_points()
		_tag("Keep %s" % ("this point" if n == 1 else "these %d points" % n), func() -> void: keep.emit(adds.duplicate()), false, busy)
		_tag("Undo", func() -> void:
			adds.clear()
			Sound.plip()
			_paint(), true, busy)
		return
	if int(st["spent"]) <= 0:
		return
	# What is kept comes back only for a token, the whole board at once.
	var tokens: int = int(st["respecs"])
	if tokens > 0:
		_tag("Take every point back", func() -> void: take_back.emit(), true, busy)
		_note("Uses a token. You have %d." % tokens)
	else:
		_tag("Buy a token, %s ⟡" % Js.thousands(Renown.RESPEC_COST), func() -> void: buy_token.emit(), true, busy or purse < Renown.RESPEC_COST)
		_note("Takes every point back.")


func _tag(t: String, press: Callable, quiet: bool, off: bool) -> void:
	var b: Side.Tag = Side.Tag.new(t, night, true, quiet)
	b.add_theme_font_size_override("font_size", 23)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = off
	b.pressed.connect(press)
	_foot.add_child(b)


func _note(t: String) -> void:
	_word(_foot, t, 21, Side.soft(night), "read").size_flags_vertical = Control.SIZE_SHRINK_CENTER


# ── Pieces ────────────────────────────────────────────────────────────────────

func _word(on: Node, t: String, px: int, col: Color, face: String = "title") -> Label:
	var l: Label = Side.word(on, t, px, col, night, face)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l


func _line(on: Node, sep: int) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(h)
	return h


func _gap(h: float) -> void:
	var g: Control = Control.new()
	g.custom_minimum_size = Vector2(0, h)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(g)


func _side_gap(on: Node, w: float) -> void:
	var g: Control = Control.new()
	g.custom_minimum_size = Vector2(w, 0)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(g)


## PLUS OR MINUS: a small cut slip with its mark. The plus stands full while
## there is a point to spend.
class Step:
	extends Button
	var plus: bool
	var night: bool

	func _init(is_plus: bool, on_dark: bool) -> void:
		plus = is_plus
		night = on_dark
		flat = true
		custom_minimum_size = Vector2(56, 56)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tooltip_text = "Add a point" if plus else "Take it back out"
		for s: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		for sg: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
			sg.connect(queue_redraw)
		Kit.tap(self)

	func able(on: bool) -> void:
		disabled = not on
		# (Kept in reach of a pad even when shut, so the focus never drops.)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if on else Control.CURSOR_ARROW
		queue_redraw()

	func _cut(g: float) -> PackedVector2Array:
		return PackedVector2Array([Vector2(1 - g, 2 - g), Vector2(size.x - 3 + g, -g), Vector2(size.x + g, size.y - 2 + g), Vector2(3 - g, size.y + g)])

	func _draw() -> void:
		var hot: bool = is_hovered() and not disabled
		if has_focus():
			var ring: PackedVector2Array = _cut(4.0)
			ring.append(ring[0])
			draw_polyline(ring, Color(Side.ink(night), 0.75), 2.0, true)
		var mark: Color = Side.ink(night)
		if disabled:
			mark = Color(Side.ink(night), 0.22)
		elif plus:
			var c: Color = Side.paper(false) if night else Paper.tone(Paper.NIGHT_PAPER_DEEP)
			Side.slip(self, _cut(0.0), c.lightened(0.45 if night else 0.1) if hot else c)
			mark = Side.ink(not night)
		else:
			Side.slip(self, _cut(0.0), Color(Side.ink(night), 0.26 if hot else 0.15))
		var m: Vector2 = size / 2.0
		draw_rect(Rect2(m.x - 12, m.y - 2.5, 24, 5), mark)
		if plus:
			draw_rect(Rect2(m.x - 2.5, m.y - 12, 5, 24), mark)
