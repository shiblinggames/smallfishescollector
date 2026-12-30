class_name VoyageChart
extends Control
## THE CHART ON THE TABLE (Kong, 2026-12-29, of the screens that "look like
## menu but shouldn't"): the Charterhouse's board with no list. A sea chart
## lies at the left with a line inked from the harbor to each of the five
## routes' landmarks; press one and its line is drawn in red, and what it pays
## and risks stands beside the chart (VoyageBoard fills that side). Who sails
## sits in a tray along the bottom; press a seat and the tray holds everyone
## who could take it. Away, a little ship sails the line out and back. The
## rules' calls are the board's own (game/voyage_board.gd).

const TRAY: float = 292.0
## Where the sheet lies.
const SHEET: Rect2 = Rect2(30, 122, 940, 476)
## How wide the chart's side of the screen is.
const WIDE: float = 940.0
## The harbor, the landmarks, and how each line bends, in parts of the sheet.
const HARBOR: Vector2 = Vector2(0.175, 0.76)
const PLACES: Dictionary = {
	"coastal": [Vector2(0.345, 0.50), 0.06], "open": [Vector2(0.235, 0.17), -0.10], "deep": [Vector2(0.60, 0.51), -0.13],
	"triangle": [Vector2(0.57, 0.17), 0.22], "shroud": [Vector2(0.86, 0.56), -0.17],
}
const MARK: float = 92.0

var board: VoyageBoard
var _st: Dictionary = {}
var _lines: Lines
var _marks: Control
var _ship: Ship
var _tray: FitOut.Tray
var _told: Label
var _cells: Dictionary = {}
var _keep: int = 0
var _picked: String = ""
var _was: Dictionary = {}


func _init(of: VoyageBoard) -> void:
	board = of
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sheet: TextureRect = Side.picture(self, Skipper.tex("voyage_chart.png"), 0.0)
	sheet.stretch_mode = TextureRect.STRETCH_SCALE
	sheet.position = SHEET.position
	sheet.size = SHEET.size
	_lines = Lines.new()
	add_child(_lines)
	_lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks = Control.new()
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_marks)
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ship = Ship.new()
	add_child(_ship)
	_tray = FitOut.Tray.new()
	add_child(_tray)
	var tall: float = get_viewport_rect().size.y
	_tray.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_tray.offset_bottom = TRAY + 40.0
	_tray.position.y = tall
	Motion.ease_rise(_tray.create_tween(), _tray, "position:y", tall - TRAY, 0.32)


static func on_sheet(at: Vector2) -> Vector2:
	return SHEET.position + at * SHEET.size


## The line to a landmark: how far along (0 to 1) is where.
static func along(key: String, u: float) -> Vector2:
	var a: Vector2 = on_sheet(HARBOR)
	var b: Vector2 = on_sheet(PLACES[key][0])
	var mid: Vector2 = (a + b) / 2.0 + (b - a).orthogonal() * float(PLACES[key][1])
	return a.lerp(mid, u).lerp(mid.lerp(b, u), u)


# ── Drawn again ───────────────────────────────────────────────────────────────

## st: the voyage state; key: the route picked, or the one being sailed.
## sent: they have only now set out.
func refresh(st: Dictionary, key: String, sent: bool = false) -> void:
	_st = st
	var keys: Control = get_viewport().gui_get_focus_owner()
	var on_mark: bool = keys is Mark
	for c: Node in _marks.get_children():
		_marks.remove_child(c)
		c.queue_free()
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.position = Vector2(Side.LEFT, 14)
	v.custom_minimum_size.x = 800
	_marks.add_child(v)
	Side.word(v, board.heading, 52, Side.ink(true), true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if not board._tabs().is_empty():
		board._field.tabs(v, board._tabs(), board._tab, func(k: Variant) -> void:
			board._tab = String(k)
			board._seat = -1
			board._say("")
			board._paint(), 22)
	var o: Dictionary = _st["voyage"]
	var away: bool = not o.is_empty()
	for r: Dictionary in _st["routes"]:
		var k: String = r["key"]
		var m: Mark = Mark.new(k, str(r["name"]), VoyageBoard._days(float(r["durationMs"])) if r["open"] else "Navigation %d" % int(r["minLevel"]), k == key, r["open"])
		_marks.add_child(m)
		if away:
			m.disabled = true
			m.focus_mode = Control.FOCUS_NONE
			m.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if k != key:
				m.modulate.a = 0.45
			continue
		m.pressed.connect(func() -> void:
			Rumble.tap(8)
			Sound.page()
			board._choose(k))
		if on_mark and k == key:
			m.grab_focus.call_deferred()
	_lines.clear = []
	for m: Node in _marks.get_children():
		if m is Mark:
			_lines.clear.append_array((m as Mark).clear)
			_lines.clear.append(Rect2((m as Mark).position + Vector2(105.0 - MARK * 0.4, 8), Vector2(MARK * 0.8, MARK - 14.0)))
	_lines.show_routes((_st["routes"] as Array).map(func(r: Dictionary) -> String: return str(r["key"])), key, _picked != key)
	_picked = key
	_ship.visible = away
	if away:
		_ship.sail(key, 1.0 if _st["home"] else clampf((Clock.now_ms() - float(o["created_ms"])) / maxf(1.0, float(o["duration_ms"])), 0.0, 1.0), sent)
	_fill_tray()


# ── The tray ──────────────────────────────────────────────────────────────────

func _fill_tray() -> void:
	for c: Node in _tray.get_children():
		_tray.remove_child(c)
		c.queue_free()
	_cells = {}
	_told = null
	var v: VBoxContainer = VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 16
	v.offset_bottom = -40
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tray.add_child(v)
	var head: HBoxContainer = HBoxContainer.new()
	head.custom_minimum_size.y = 66
	head.add_theme_constant_override("separation", 26)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edges(v).add_child(head)
	var names: VBoxContainer = VBoxContainer.new()
	names.add_theme_constant_override("separation", -2)
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(names)
	var o: Dictionary = _st["voyage"]
	if not o.is_empty():
		Side.word(names, "Home again" if _st["home"] else "Out there now", 32, Side.ink(true))
		_said(head, "They have a tale to tell and a hold to empty." if _st["home"] else "Their seats are held until they are back.")
		var row: HBoxContainer = _row(v)
		for id: Variant in Js.list(o["crew_variant_ids"]):
			for c: Dictionary in Js.list(board.session.store.save.get("crew")):
				if float(c["id"]) == float(id):
					var h: Dictionary = Voyages.hand(c)
					var r: Side.Row = _tile(row, h, "Level %d" % int(h["level"]), false)
					r.focus_mode = Control.FOCUS_NONE
					r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	if board._seat >= 0:
		_hands(head, names, v)
	else:
		_seats(head, names, v)


func _said(head: HBoxContainer, t: String) -> void:
	_told = Side.word(head, t, 22, Side.ink(true), false, "read", true)
	_told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_told.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _seats(head: HBoxContainer, names: VBoxContainer, v: VBoxContainer) -> void:
	Side.word(names, "Who sails", 32, Side.ink(true))
	_said(head, board._note_seats())
	_totals(head)
	var row: HBoxContainer = _row(v)
	var now: Dictionary = {}
	for k: int in Crew.party_slots(board.session.profile()):
		var who: Dictionary = board._in_seat(k)
		var r: Side.Row
		if who.is_empty():
			r = Side.tile(board._field, row, 196.0, 178.0, false, Skipper.tex("voy_seat.png"), "Empty", board._seat_name(k))
			(r.get_meta("pic") as Control).modulate = Color(1, 1, 1, 0.45)
		else:
			now[k] = float(who["id"])
			r = _tile(row, who, "Captain" if k == 0 else "Level %d" % int(who["level"]), false)
			if _was.get(k) != now[k] and not _was.is_empty():
				_hop(r)
		r.pressed.connect(func() -> void:
			Rumble.tap(8)
			Sound.page()
			board._seat = k
			board._say("")
			board._paint())
	_was = now
	_was[-1] = true


## Everyone who could take the seat, the strongest first; pressed, they have it.
func _hands(head: HBoxContainer, names: VBoxContainer, v: VBoxContainer) -> void:
	var seat: int = board._seat
	Side.word(names, board._seat_name(seat), 32, Side.ink(true))
	Side.word(names, "Gives all of their stats." if seat == 0 else "Gives 80% of their stats.", 20, Side.soft(true), false, "read")
	_said(head, "")
	_totals(head)
	var here: Dictionary = board._in_seat(seat)
	if not here.is_empty():
		_tag(head, "Empty the seat", func() -> void: board._bench(float(here["id"])))
	_tag(head, "Done", func() -> void: board._step_back())
	var row: HBoxContainer = _row(v)
	var hands: Array = board._free_hands()
	if hands.is_empty():
		Side.word(row, "Nobody is free. Every hand is out on a trawl, training in the hall, or away.", 24, Side.soft(true), false, "read").size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return
	for h: Dictionary in hands:
		var id: float = float(h["id"])
		var on: bool = not here.is_empty() and float(here["id"]) == id
		var sub: String = board._seat_name(int(h["voyage"])) if h["voyage"] != null else ("Raid party" if h["raid"] else "Level %d" % int(h["level"]))
		var r: Side.Row = _tile(row, h, sub, on)
		r.set_meta("hand", id)
		r.pressed.connect(func() -> void:
			Rumble.tap(8)
			if on:
				board._step_back()
			else:
				board._sit(id))
		for sig: Signal in [r.mouse_entered, r.focus_entered]:
			sig.connect(func() -> void:
				_told.text = "%s, level %d. %d Power, %d Navigation, %d Fortune.%s" % [h["name"], int(h["level"]), int(h["power"]), int(h["dodge"]), int(h["fortune"]), " Leaves your raid party." if h["raid"] else ""]
				_compare({} if on else _trial(id, seat)))
		for sig: Signal in [r.mouse_exited, r.focus_exited]:
			sig.connect(func() -> void:
				_told.text = ""
				_compare({}))
	if get_viewport().gui_get_focus_owner() != null or board._refocus:
		(row.get_child(0) as Control).grab_focus.call_deferred()


func _tile(row: HBoxContainer, h: Dictionary, sub: String, on: bool) -> Side.Row:
	var r: Side.Row = Side.tile(board._field, row, 196.0, 178.0, on, board._thumb(h), str(h["name"]), sub)
	Side.shine(r.get_meta("pic") as Control, board._light(float(h["id"])), on)
	return r


## Just come aboard: down into the seat.
func _hop(r: Side.Row) -> void:
	var pic: Control = r.get_meta("pic")
	pic.pivot_offset = Vector2(90, 110)
	pic.scale = Vector2(0.8, 1.25)
	Motion.ease_pop(pic.create_tween(), pic, "scale", Vector2.ONE, 0.35)


func _tag(on: Control, t: String, press: Callable) -> void:
	var b: Side.Tag = Side.Tag.new(t, true, true, true)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(press)
	on.add_child(b)


## A row that scrolls, run to the screen's edges.
func _row(v: VBoxContainer) -> HBoxContainer:
	var sc: ScrollContainer = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	v.add_child(sc)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_edges(sc).add_child(row)
	return row


func _edges(on: Control) -> MarginContainer:
	var m: MarginContainer = MarginContainer.new()
	m.add_theme_constant_override("margin_left", int(Side.LEFT))
	m.add_theme_constant_override("margin_right", int(Side.LEFT))
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(m)
	return m


## The crew's three numbers, each with what it is for. One held over writes
## what it would turn into: "32 → 44".
func _totals(head: HBoxContainer) -> void:
	for o: Array in [["power", "Power", "More of it brings better hauls."], ["dodge", "Dodge", "More of it gets them home sooner."], ["fortune", "Fortune", "More of it fills the hold."]]:
		var one: VBoxContainer = VBoxContainer.new()
		one.custom_minimum_size.x = 150
		one.add_theme_constant_override("separation", -5)
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(one)
		var pair: HBoxContainer = HBoxContainer.new()
		pair.add_theme_constant_override("separation", 7)
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		one.add_child(pair)
		var big: Label = Side.word(pair, str(int(_st["totals"][o[0]])), 34, Side.ink(true))
		var next: Label = Side.word(pair, "", 34, Side.ink(true))
		Side.more(Side.word(one, str(o[1]), 21, Side.soft(true), false, "read"), str(o[2]))
		_cells[o[0]] = [big, next]


func _trial(id: float, seat: int) -> Dictionary:
	var db: CaptainStore = CaptainStore.new(board.session.store.save.duplicate(true))
	Crew.assign(db, board.session.uid, id, "voyage", float(seat))
	return Voyages.state(db, board.session.uid)["totals"]


func _compare(then: Dictionary) -> void:
	for k: String in _cells:
		var was: int = int(_st["totals"][k])
		var to: int = was if then.is_empty() else int(then[k])
		var next: Label = _cells[k][1]
		next.text = "" if to == was else "→ %d" % to
		next.add_theme_color_override("font_color", SideMenu.GOOD if to > was else SideMenu.BAD)
		(_cells[k][0] as Label).add_theme_color_override("font_color", Side.ink(true) if to == was else Side.soft(true))


# ── On the sheet ──────────────────────────────────────────────────────────────

## A landmark on the chart, with its name and how long the way is.
class Mark:
	extends Button
	var on: bool
	var pic: TextureRect
	## Where its words are: no line is drawn through them.
	var clear: Array = []

	func _init(key: String, title: String, sub: String, chosen: bool, is_open: bool) -> void:
		on = chosen
		flat = true
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		var m: float = VoyageChart.MARK
		size = Vector2(210, m + 54.0)
		position = VoyageChart.on_sheet(VoyageChart.PLACES[key][0]) - Vector2(105, m * 0.6)
		pic = Side.picture(self, VoyageBoard._mark(key), 0.0)
		pic.size = Vector2(m, m)
		pic.position = Vector2(105.0 - m / 2.0, 0)
		pic.pivot_offset = Vector2(m / 2.0, m * 0.8)
		if not is_open:
			pic.self_modulate = Color(0.45, 0.42, 0.38, 0.55)
		for o: Array in [[title, 22, Paper.RED if chosen else Side.ink(false), "title", m - 6.0], [sub, 19, Side.soft(false), "read", m + 21.0]]:
			var l: Label = Side.word(self, o[0], o[1], o[2], false, o[3])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.size.x = 210
			l.position.y = o[4]
			var tw: float = l.get_theme_font("font").get_string_size(str(o[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(o[1])).x + 20.0
			clear.append(Rect2(position + Vector2(105.0 - tw / 2.0, float(o[4])), Vector2(tw, 28)))
		for sig: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
			sig.connect(_warm)
		_warm()

	func _warm() -> void:
		var z: Vector2 = Vector2.ONE * (1.16 if on else (1.08 if is_hovered() or has_focus() else 1.0))
		queue_redraw()
		if is_inside_tree():
			Motion.ease_rise(create_tween(), pic, "scale", z, 0.12)
		else:
			pic.scale = z

	func _draw() -> void:
		if has_focus():
			Paper.ring(self, Vector2(105, VoyageChart.MARK * 0.5), Vector2(66, 58), 0.0, Color(Side.ink(false), 0.6))


## The inked lines: faint to every landmark, red to the one picked, which is
## drawn out from the harbor when it is picked.
class Lines:
	extends Control
	var clear: Array = []
	var _all: Array = []
	var _on: String = ""
	var _u: float = 1.0
	var _tw: Tween

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_routes(all: Array, on: String, fresh: bool) -> void:
		_all = all
		_on = on
		queue_redraw()
		if not fresh:
			return
		if _tw != null:
			_tw.kill()
		_tw = create_tween()
		_tw.tween_method(func(u: float) -> void:
			_u = u
			queue_redraw(), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		for k: String in _all:
			if k != _on:
				_dashes(k, 1.0, Color(Side.ink(false), 0.3), 2.5)
		if _on != "":
			_dashes(_on, _u, Paper.RED, 5.0)

	## Dashes of one length whatever the bend, stopping short of the landmark.
	func _dashes(key: String, u: float, c: Color, w: float) -> void:
		var last: Vector2 = VoyageChart.along(key, 0.0)
		var pts: PackedVector2Array = [last]
		var way: float = 0.0
		for i: int in range(1, 401):
			var at: Vector2 = VoyageChart.along(key, i / 400.0 * u)
			way += at.distance_to(last)
			last = at
			var seg: float = fmod(way, 23.0)
			if seg < 14.0 and not clear.any(func(r: Rect2) -> bool: return r.has_point(at)):
				pts.append(at)
			else:
				if pts.size() > 1:
					draw_polyline(pts, c, w, true)
				pts = []


## The little ship they sail: out along the line and home again.
class Ship:
	extends Control
	const BIG: float = 74.0
	var _key: String = "coastal"
	var _u: float = 0.0
	var _pic: TextureRect
	var _t: float = 0.0
	var _tw: Tween

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tex: Texture2D = GunwharfSheet._ship_tex(0)
		_pic = Side.picture(self, tex, 0.0)
		_pic.size = tex.get_size() * (BIG / maxf(tex.get_width(), tex.get_height()))
		_pic.position = Vector2(-_pic.size.x / 2.0, -_pic.size.y * 0.8)

	## done: how much of the whole voyage is behind them.
	func sail(key: String, done: float, sent: bool) -> void:
		_key = key
		# Halfway through they turn for home; the picture looks left.
		var out: bool = done < 0.5
		var u: float = done * 2.0 if out else (1.0 - done) * 2.0
		u = clampf(u, 0.13 if out else 0.0, 0.74)
		var right: bool = VoyageChart.PLACES[key][0].x > VoyageChart.HARBOR.x
		_pic.flip_h = out == right
		if _tw != null:
			_tw.kill()
		if not sent:
			_put(u)
			return
		_put(0.0)
		scale = Vector2.ZERO
		_tw = create_tween()
		Motion.ease_pop(_tw, self, "scale", Vector2.ONE, 0.3)
		_tw.tween_method(_put, 0.0, u, 1.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	func _put(u: float) -> void:
		_u = u
		position = VoyageChart.along(_key, u)

	func _process(delta: float) -> void:
		if not visible:
			return
		_t += delta
		rotation = sin(_t * 1.7) * 0.045
