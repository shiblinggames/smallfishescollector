class_name ChartStudy
extends Room
## THE CHART ROOM (Godot port of app/(app)/tavern/chart-room and charting;
## Kong, 2026-10-03: "do it all"). Four puzzles a sea month, each with its own
## board for the month; every one banks charting points, and the points burn
## the fog off the World Chart, landmark by landmark; each landmark pays a
## skin voucher. Rules: core/chart_room.gd.
##
## NO PANEL (Kong, 2026-12-28; game/side.gd): the fishing side's cream field at
## the left with the four puzzles and the World Chart as pictures, and your
## charting points large under them; the board you are on lies straight on the
## softened sea, its score as large numbers beside it. A closed puzzle names its
## level. Every change of state moves (each board's header says how). Points
## banked fly off the board to the points in the field and count in.

const TEAL: Color = Color("#6fc4b4")
const TABS: Array = [
	# key, name, picture
	["match", "Treasure Match", "match/clownfish.png"], ["minefield", "The Minefield", "puzzle_mines.png"],
	["rigging", "Lay the Rigging", "puzzle_rigging.png"], ["hold", "The Hold", "puzzle_hold.png"],
	["chart", "The World Chart", "puzzle_chart.png"],
]
const FIELD_W: float = 500.0
## The words' column beside a board.
const SIDE_W: float = 344.0
## The ink on what is cream (the Minefield's sounded water, the Hold, the
## World Chart's ribbons).
const SHEET_INK: Color = Paper.INK
const SHEET_INK_SOFT: Color = Paper.INK_SOFT
const GOOD: Color = Color(0.62, 0.92, 0.66)
const BAD: Color = Color(1.0, 0.64, 0.54)
## A board's empty square on the sea.
const CELL: Color = Color(0.86, 0.93, 0.92, 0.1)
## Charted water on the sheet (the Minefield's unsounded tiles, the Rigging's
## cells): a flat sea wash, the colour charts give the sea.
const WASH: Color = Color(0.52, 0.66, 0.66)
const WASH_DEEP: Color = Color(0.36, 0.5, 0.52)

var tab: String = "match"
var _field: Side.Field
var _right: Control
var _games: VBoxContainer
var _said: Label
var _said_tw: Tween
var _pts_l: Label
var _next_l: Label
var _bar: Kit.Bar
var _body: Control
var _view: Control = null
var _points: float = 0.0
var _shown_pts: float = -1.0
var _pending: int = 0


func _init() -> void:
	title = "The Chart Room"
	accent = TEAL


## The softened sea, and the field over its left.
func _backdrop() -> void:
	Side.sea(self, 0.34)
	_right = Side.open_side(self, FIELD_W)
	_field = Side.Field.new(FIELD_W, false)
	add_child(_field)
	_field.come_in()


func rebuild() -> void:
	# The Room's own column is not used: the field and the open side are.
	_scroll.visible = false
	for holder: Control in [_field.col, _right]:
		for c: Node in holder.get_children():
			holder.remove_child(c)
			c.queue_free()
	_build()


## A word to the player, on the open side's top edge; it goes on its own.
func toast(t: String, fg: Color = GOLD) -> void:
	if t == "" or _said == null or not is_instance_valid(_said):
		return
	_said.text = t
	_said.add_theme_color_override("font_color", fg)
	if _said_tw != null:
		_said_tw.kill()
	_said.modulate.a = 1.0
	_said_tw = _said.create_tween()
	_said_tw.tween_interval(Motion.NOTE_IN + Motion.NOTE_HOLD)
	_said_tw.tween_property(_said, "modulate:a", 0.0, 0.3)


func _build() -> void:
	# The name runs a little past the words' own margin, or it would push
	# everything under it as wide as itself.
	var head: VBoxContainer = _field.pad(0)
	(head.get_parent() as MarginContainer).add_theme_constant_override("margin_right", 0)
	Side.word(head, title, 56, Side.ink(false))
	_field.gap(12)
	_games = VBoxContainer.new()
	_games.add_theme_constant_override("separation", 0)
	_field.col.add_child(_games)
	var gap: Control = Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_field.col.add_child(gap)
	# Where the charting stands: the points, large, and the next landmark.
	var v: VBoxContainer = _field.pad(0)
	_pts_l = Side.word(v, "", 72, Side.ink(false))
	Side.word(v, "charting points", 23, Side.soft(false), false, "read")
	_field.gap(10, v)
	_bar = Kit.bar(v, 0.0, Paper.MONEY)
	_bar.custom_minimum_size = Vector2(0, 8)
	_field.gap(8, v)
	_next_l = Side.word(v, "", 21, Side.soft(false), false, "read", true)
	Side.word(v, "New puzzles %s." % SeaClock.next_month(Clock.now_ms()), 21, Side.soft(false), false, "read")
	_field.gap(34)
	var bar: HBoxContainer = Side.top_bar(_right, close)
	_said = Side.word(bar, "", 23, GOLD, true, "read", true)
	bar.move_child(_said, 0)
	_body = Control.new()
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.offset_left = 14
	_body.offset_top = 92
	_body.offset_right = -36
	_body.offset_bottom = -30
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right.add_child(_body)
	refresh_strip(false)
	open(tab)


## Words on the sea, never catching the mouse.
static func says(parent: Node, t: String, px: int, c: Color = Paper.NIGHT_INK, wrap: bool = false, face: String = "read") -> Label:
	return Side.word(parent, t, px, c, true, face, wrap)


## How a puzzle is played: in full the first times it is opened, then "How it
## works" with the rest on hover.
static func how(parent: Node, id: String, t: String) -> Label:
	var seen: int = int(Prefs.get_value("puzzle_how:" + id, 0))
	if seen < 3 or Pad.on:
		Prefs.set_value("puzzle_how:" + id, seen + 1)
		return says(parent, t, 21, Side.soft(true), true)
	return Side.more(says(parent, "How it works", 22, Side.soft(true)), t)


## The column of words beside a board, in its middle.
static func beside(host: Control) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.custom_minimum_size = Vector2(SIDE_W, 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 8)
	host.add_child(v)
	return v


static func space(v: Control, h: float) -> void:
	var g: Control = Control.new()
	g.custom_minimum_size = Vector2(0, h)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(g)


## Room for large numbers side by side.
static func figures(v: Control) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 34)
	v.add_child(h)
	return h


## One large number with what it is under it; returns the number.
## (its words are the next label in the same column).
static func figure(row: Control, under: String, px: int = 58, c: Color = Paper.NIGHT_INK) -> Label:
	var one: VBoxContainer = VBoxContainer.new()
	one.mouse_filter = Control.MOUSE_FILTER_IGNORE
	one.add_theme_constant_override("separation", 1)
	one.custom_minimum_size = Vector2(92, 0)
	row.add_child(one)
	var l: Label = says(one, "", px, c, false, "title")
	says(one, under, 22)
	return l


## THE BOARD'S CELL on the sheet: as large as the view's height allows (up
## to max_cell), leaving room beside it for its words (side_w, the gap, and
## any extra the board keeps at its right). The board and its words are then
## centred together, so a wide sheet has no gulf between them.
static func board_cell(view: Vector2, cols: int, rows: int, max_cell: float, side_w: float, extra_w: float = 0.0) -> float:
	var w: float = view.x - side_w - 40.0 - extra_w
	return maxf(20.0, floorf(minf(max_cell, minf(w / float(cols), view.y / float(rows)))))


## A RESULT (a strike, a tally, a claim): the board's message line takes the
## words and they rise in, beside the board they happened on.
static func say(l: Label, t: String, c: Color = BAD) -> void:
	if l == null or not is_instance_valid(l):
		return
	l.text = t
	l.add_theme_color_override("font_color", c)
	Motion.rise_word(l)


## THE ONE THING TO DO (Claim, Play again), and any other press.
static func primary(label: String) -> Side.Tag:
	return Side.Tag.new(label)


static func second(label: String) -> Side.Tag:
	return Side.Tag.new(label, true, true, true)


## The points, the next landmark and what it pays, and claims waiting.
## `animate`: the bar fills and the count rolls to the new figure.
func refresh_strip(animate: bool = true) -> void:
	var w: Dictionary = RulesApi.run(session.store, session.uid, "getWorldChartState", [])
	_points = float(w["points"])
	var claimed: Array = w["claimed"]
	_pending = 0
	var nxt: Dictionary = {}
	for l: Dictionary in ChartRoom.landmarks():
		if _points >= float(l["threshold"]) and not claimed.any(func(x: Variant) -> bool: return int(x) == int(l["id"])):
			_pending += 1
		if nxt.is_empty() and _points < float(l["threshold"]):
			nxt = l
	if not animate or _shown_pts < 0.0:
		_shown_pts = _points
		_pts_l.text = _pts_words(_points)
	elif _shown_pts != _points:
		var from: float = _shown_pts
		_shown_pts = _points
		Motion.count(_pts_l, from, _points, func(x: float) -> void:
			if is_instance_valid(_pts_l):
				_pts_l.text = _pts_words(round(x)))
		_pts_l.pivot_offset = Vector2(0, _pts_l.size.y / 2.0)
		var tw: Tween = _pts_l.create_tween()
		tw.tween_property(_pts_l, "scale", Vector2.ONE * 1.08, 0.08)
		tw.tween_property(_pts_l, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if nxt.is_empty():
		_next_l.text = "The whole sea is charted."
	else:
		var pay: String = str(Skins.kind_def(ChartRoom.voucher_for(int(nxt["id"]))).get("name", "a skin voucher"))
		_next_l.text = "%d more to uncover %s. It pays a %s." % [int(float(nxt["threshold"]) - _points), nxt["name"], pay]
	var prev_at: float = 0.0
	for l: Dictionary in ChartRoom.landmarks():
		if not nxt.is_empty() and int(l["id"]) == int(nxt["id"]):
			break
		prev_at = float(l["threshold"])
	_bar.set_value(1.0 if nxt.is_empty() else clampf((_points - prev_at) / maxf(1.0, float(nxt["threshold"]) - prev_at), 0.0, 1.0), animate)
	_paint_tabs()


static func _pts_words(p: float) -> String:
	return Js.thousands(p)


func _paint_tabs() -> void:
	for c: Node in _games.get_children():
		_games.remove_child(c)
		c.queue_free()
	for t: Array in TABS:
		var lock: String = "" if t[0] == "chart" else ChartRoom.gate(session.store, session.uid, t[0])
		var sub: String = lock
		if t[0] == "chart" and _pending > 0:
			sub = "%d landmark%s to claim" % [_pending, "" if _pending == 1 else "s"]
		var r: Side.Row = Side.line(_field, _games, 90.0, t[0] == tab, Skipper.tex(t[2]), t[1], sub)
		# A puzzle still closed says when, and does not open.
		r.disabled = lock != ""
		if lock != "":
			r.mouse_default_cursor_shape = Control.CURSOR_ARROW
			(r.get_child(0) as Control).modulate.a = 0.5
		var key: String = t[0]
		r.pressed.connect(func() -> void:
			## A board mid-move (a cascade, a sounding, a claim) keeps the
			## sea: freeing it would strand its coroutine half done.
			if _view != null and is_instance_valid(_view) and _view.get("_busy") == true:
				return
			if key != tab:
				open(key))


func open(which: String) -> void:
	tab = which
	_paint_tabs()
	if _view != null and is_instance_valid(_view):
		_body.remove_child(_view)
		_view.queue_free()
	var v: Control
	match which:
		"minefield":
			v = ChartMines.new()
		"rigging":
			v = ChartRigging.new()
		"hold":
			v = ChartHold.new()
		"chart":
			v = ChartWorld.new()
		_:
			v = ChartMatch.new()
	v.set("room", self)
	_body.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view = v
	# The new board slides a little from the right as it fades in.
	v.modulate.a = 0.0
	var tw: Tween = v.create_tween().set_parallel(true)
	Motion.ease_fade(tw, v, "modulate:a", 1.0, Motion.PANEL_IN)
	tw.tween_method(func(x: float) -> void:
		if is_instance_valid(v):
			v.offset_left = x
			v.offset_right = x, 26.0, 0.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## A puzzle banked points: "+N" lifts off the board where they were won (a
## point on screen; INF for the open side's middle), flies to the points in
## the field and they count in.
func banked(points: float, from: Vector2 = Vector2.INF) -> void:
	if points <= 0.0:
		return
	Sound.chest(false)
	if from == Vector2.INF:
		from = _body.get_global_rect().get_center()
	fly("+%d" % int(points), from, _pts_l.get_global_rect().position + Vector2(_pts_l.size.x * 0.3, _pts_l.size.y / 2.0), Paper.NIGHT_GOLD, func() -> void: refresh_strip(true))


## INK IN FLIGHT: a figure lifts off where it was won and flies in an arc to
## where it counts, shrinking as it goes; `landed` runs as it arrives.
## `art`: a picture flies instead of the words (a voucher).
func fly(t: String, from: Vector2, to: Vector2, c: Color = Paper.NIGHT_GOLD, landed: Callable = Callable(), art: Texture2D = null) -> void:
	var l: Control
	if art != null:
		var tr: TextureRect = TextureRect.new()
		tr.texture = art
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(64, 64)
		tr.size = Vector2(64, 64)
		l = tr
	else:
		l = says(null, t, 46, c, false, "title")
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.top_level = true
	l.z_index = 60
	add_child(l)
	l.modulate.a = 0.0
	await get_tree().process_frame
	if not is_instance_valid(l):
		return
	if art == null:
		l.reset_size()
	l.pivot_offset = l.size / 2.0
	var a: Vector2 = from - l.size / 2.0
	var b: Vector2 = to - l.size / 2.0
	var tw: Tween = l.create_tween()
	tw.tween_method(func(u: float) -> void:
		l.modulate.a = 1.0
		l.position = a + Vector2(0, -22.0 * sin(u * PI / 2.0))
		l.scale = Vector2.ONE * (1.0 + 0.15 * u), 0.0, 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var lifted: Vector2 = a + Vector2(0, -22.0)
	tw.tween_method(func(u: float) -> void:
		var e: float = u * u * (3.0 - 2.0 * u)
		var p: Vector2 = lifted.lerp(b, e)
		p.y -= sin(u * PI) * 60.0
		l.position = p
		l.scale = Vector2.ONE * lerpf(1.15, 0.5, e)
		l.modulate.a = 1.0 - clampf((u - 0.8) / 0.2, 0.0, 1.0), 0.0, 1.0, 0.66)
	tw.tween_callback(func() -> void:
		if landed.is_valid():
			landed.call()
		l.queue_free())


## Where a flying voucher lands (the charted count).
func charted_point() -> Vector2:
	return _next_l.get_global_rect().get_center()


# ── Bits of ink and water (drawn in code) ─────────────────────────────────────

## A SMALL BURST of bits from a point, drawn by the board that owns it: call
## burst() to add, step() each frame, draw() from the board's draw. Local
## (they fly a cell or two), gravity pulls them down, they fade.
class Bits:
	extends RefCounted
	var bits: Array = []

	## n bits of colour c from p; speed the throw; up: thrown upward more
	## (a splash) than round (a pop).
	func burst(p: Vector2, c: Color, n: int, speed: float, up: bool = false, size_px: float = 3.5) -> void:
		for i: int in n:
			var v: Vector2 = Vector2.from_angle(randf() * TAU) * speed * randf_range(0.45, 1.0)
			if up:
				v = Vector2(randf_range(-0.45, 0.45) * speed, -randf_range(0.6, 1.15) * speed)
			bits.append({ "p": p, "v": v, "t": 0.0, "life": randf_range(0.4, 0.65), "c": c, "s": size_px * randf_range(0.7, 1.2) })

	func step(delta: float, gravity: float = 900.0) -> bool:
		for b: Dictionary in bits:
			b["t"] = float(b["t"]) + delta
			b["v"] = (b["v"] as Vector2) * pow(0.12, delta) + Vector2(0, gravity * delta)
			b["p"] = (b["p"] as Vector2) + (b["v"] as Vector2) * delta
		bits = bits.filter(func(b: Dictionary) -> bool: return float(b["t"]) < float(b["life"]))
		return not bits.is_empty()

	func draw(ci: CanvasItem) -> void:
		for b: Dictionary in bits:
			var a: float = 1.0 - float(b["t"]) / float(b["life"])
			ci.draw_circle(b["p"], float(b["s"]) * (0.4 + 0.6 * a), Color(b["c"], a))
