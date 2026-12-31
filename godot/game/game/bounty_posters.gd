class_name BountyPosters
extends Control
## THE POSTING HOUSE'S WALL (Kong, 2026-12-29, of the screens that "look like
## menu but shouldn't"): the board itself, with every order a poster nailed to
## it. All there is to know of an order is on its own poster: who or what, what
## it pays, how far along, and the one thing to press (Claim, or the board's
## one swap). Claimed, it is stamped and torn down, and a scrap is left under
## the nail. A new board is nailed up one poster after another. The rules'
## calls are the menu's own (game/bounty_board.gd).

const TOP: float = 238.0
const TALL: float = 580.0
## How much of a sheet stays under the nail.
const SCRAP: float = 0.1

var menu: BountyBoard
## A poster is being stamped or torn down: nothing else is pressed meanwhile.
var busy: bool = false
var _wall: Control
var _said: Label
var _by_id: Dictionary = {}


func _init(of: BountyBoard) -> void:
	menu = of
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tex: Texture2D = Skipper.tex("bounty_wall.png")
	var wood: TextureRect = Side.picture(self, tex, 0.0)
	wood.stretch_mode = TextureRect.STRETCH_SCALE
	var wide: float = get_viewport_rect().size.x - 60.0
	wood.size = Vector2(wide, get_viewport_rect().size.y - TOP + 70.0)
	wood.position = Vector2(30, TOP - 48.0)
	_wall = Control.new()
	_wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wall)
	_wall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	refresh()


## Every poster as the board stands. new: the orders nailed up just now.
func refresh(new: Array = []) -> void:
	var keys: bool = get_viewport().gui_get_focus_owner() != null
	for c: Node in _wall.get_children():
		_wall.remove_child(c)
		c.queue_free()
	_by_id = {}
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.position = Vector2(Side.LEFT, 24)
	v.custom_minimum_size.x = 1000
	_wall.add_child(v)
	Side.word(v, menu.heading, 58, Side.ink(true), true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if not menu._tabs().is_empty():
		menu._field.tabs(v, menu._tabs(), menu._tab, func(k: Variant) -> void:
			if busy:
				return
			menu._tab = String(k)
			menu._say("")
			menu._paint(), 22)
	_said = Side.word(v, menu._news(), 23, Paper.NIGHT_GOLD if menu._is_news() else Side.ink(true), true, "read")
	_said.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var orders: Array = Js.list(menu._st.get("bounties"))
	if orders.is_empty():
		return
	var room: float = get_viewport_rect().size.x - (236.0 if orders.size() < 5 else 196.0)
	var pitch: float = minf(room / orders.size(), 366.0)
	var w: float = minf(pitch - (22.0 if orders.size() < 5 else 12.0), 332.0)
	var x: float = get_viewport_rect().size.x / 2.0 - pitch * orders.size() / 2.0
	var after: int = 0
	var first: Control = null
	for i: int in orders.size():
		var o: Dictionary = orders[i]
		var at: Vector2 = Vector2(x + pitch * i + (pitch - w) / 2.0, TOP + [6.0, -4.0, 10.0, 0.0, 7.0][i % 5])
		var lean: float = [-0.013, 0.009, -0.005, 0.014, -0.01][i % 5]
		if o["claimed"]:
			_wall.add_child(Poster.new(i, w, at, lean, true))
			continue
		var p: Poster = Poster.new(i, w, at, lean, false)
		_wall.add_child(p)
		_by_id[str(o["id"])] = p
		_write(p, o)
		if first == null or BountyBoard._done(o):
			for b: Node in p.find_children("", "Button", true, false):
				first = b
		if new.has(str(o["id"])):
			p.nail_up(0.13 * after)
			after += 1
	if keys and first != null:
		first.grab_focus.call_deferred()


func _write(p: Poster, o: Dictionary) -> void:
	var id: String = str(o["id"])
	var ink: Color = Side.ink(false)
	var v: VBoxContainer = VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 30
	v.offset_right = -30
	v.offset_top = 56
	v.offset_bottom = -30
	var w: float = p.size.x - 60.0
	# Five to a wall (a crew's own order) are narrow, and written smaller.
	var slim: bool = p.size.x < 290.0
	_mid(Side.word(v, BountyBoard.TIER_NAME[o["tier"]], 20, Side.soft(false), false, "read"))
	Side.picture(v, BountyBoard.art_of(id), (128.0 if slim else 150.0) + (0.0 if Pad.on else 46.0), w - 10.0).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var nm: Label = _mid(Side.word(v, str(o["name"]), 25 if slim else 30, ink, false, "title", true))
	nm.add_theme_constant_override("line_spacing", -6)
	nm.custom_minimum_size = Vector2(w, 72)
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Exactly what counts is on the poster's hover.
	var full: String = Side.hush(p, str(o["desc"]))
	if full != "":
		_mid(Side.word(v, full, 19 if slim else 20, ink, false, "read", true)).custom_minimum_size = Vector2(w, 76)
	else:
		menu._field.gap(12, v)
	_mid(Side.word(v, Js.thousands(float(o["pay"])) + " ⟡", 42, Paper.MONEY))
	_mid(Side.word(v, "and %d bounty point%s" % [int(o["points"]), "" if int(o["points"]) == 1 else "s"], 19, Side.soft(false), false, "read"))
	var gap: Control = Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap)
	if BountyBoard._done(o):
		var b: Side.Tag = Side.Tag.new("Claim", false)
		b.pressed.connect(func() -> void:
			if not busy:
				menu._claim(id))
		v.add_child(b)
		return
	if float(o["target"]) > 1.0:
		_mid(Side.word(v, "%d of %d" % [int(o["progress"]), int(o["target"])], 22, ink, false, "read"))
		Side.Level.on(v, float(o["progress"]) / float(o["target"]), w - 40.0, false)
	if o.get("crew", false):
		_mid(Side.word(v, "The whole crew counts.", 18, Side.soft(false), false, "read"))
	elif not menu._st["rerollUsed"]:
		var s: Side.Tag = Side.Tag.new("Swap it", false, true, true)
		s.tooltip_text = "Trade this order for another as hard. One swap a board."
		s.pressed.connect(func() -> void:
			if not busy:
				menu._swap(id))
		v.add_child(s)


func _mid(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## PAID: the stamp comes down on it, and it is torn off the wall.
func pay_off(id: String) -> void:
	var p: Poster = _by_id.get(id)
	if p == null:
		return
	for b: Node in p.find_children("", "Button", true, false):
		(b as Control).modulate.a = 0.0
	var s: Stamp = Stamp.new()
	p.add_child(s)
	s.position = Vector2(p.size.x / 2.0, p.size.y * 0.57)
	s.scale = Vector2.ONE * 1.9
	s.modulate.a = 0.0
	var tw: Tween = create_tween()
	Motion.ease_fade(tw, s, "modulate:a", 1.0, 0.07)
	tw.parallel().tween_property(s, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	Sound.knock()
	Rumble.buzz([0, 50])
	var give: Tween = p.create_tween()
	give.tween_property(p, "scale", Vector2.ONE * 0.985, 0.03)
	Motion.ease_rise(give, p, "scale", Vector2.ONE, 0.14)
	await create_tween().tween_interval(0.42).finished
	Sound.chest(true)
	await pull_down(id)


func pull_down(id: String) -> void:
	var p: Poster = _by_id.get(id)
	if p == null:
		return
	Sound.rip()
	Rumble.tap(20)
	var left: Poster = Poster.new(p.which, p.size.x, p.position, p.lean, true)
	_wall.add_child(left)
	p.move_to_front()
	await p.fall()


# ── A sheet of paper ──────────────────────────────────────────────────────────

## One poster, hung by its nail; or, torn, what is left of one.
class Poster:
	extends Control
	var which: int
	var lean: float
	var torn: bool
	## Pulled off: it has lost the strip under the nail.
	var off: bool = false
	var _tex: Texture2D

	func _init(i: int, w: float, at: Vector2, tilt: float, scrap: bool) -> void:
		which = i
		lean = tilt
		torn = scrap
		_tex = Skipper.tex("bounty_sheet_%d.png" % [0, 1, 2, 0, 2][i % 5])
		size = Vector2(w, BountyPosters.TALL)
		position = at
		rotation = tilt
		pivot_offset = Vector2(w / 2.0, 18.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _cut() -> PackedVector2Array:
		var out: PackedVector2Array = []
		for i: int in 15:
			var u: float = i / 14.0
			out.append(Vector2(u, BountyPosters.SCRAP + sin(u * 7.0 + which) * 0.014 + (0.009 if i % 2 == 0 else -0.007)))
		return out

	func _draw() -> void:
		var uv: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		if torn or off:
			uv = _cut()
			uv.append(Vector2(1, 0 if torn else 1))
			uv.append(Vector2(0, 0 if torn else 1))
		for pass_: Array in [[Vector2(5, 7), Color(0.05, 0.04, 0.03, 0.34)], [Vector2.ZERO, Color.WHITE]]:
			var pts: PackedVector2Array = []
			for q: Vector2 in uv:
				pts.append(q * size + (pass_[0] as Vector2))
			draw_colored_polygon(pts, pass_[1], uv, _tex)

	## Nailed up: it comes down from above and swings to rest.
	func nail_up(after: float) -> void:
		var y: float = position.y
		modulate.a = 0.0
		position.y = y - 60.0
		var tw: Tween = create_tween()
		tw.tween_interval(maxf(0.01, after))
		tw.tween_callback(func() -> void: Sound.knock())
		Motion.ease_fade(tw, self, "modulate:a", 1.0, 0.1)
		Motion.ease_rise(tw.parallel(), self, "position:y", y, 0.14)
		tw.parallel().tween_property(self, "rotation", lean + (0.05 if which % 2 == 0 else -0.05), 0.12)
		tw.tween_property(self, "rotation", lean, 0.55).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	## Torn off the wall and gone below the screen.
	func fall() -> void:
		off = true
		queue_redraw()
		var side: float = -1.0 if which % 2 == 0 else 1.0
		var from: Vector2 = position
		var tw: Tween = create_tween()
		Motion.ease_rise(tw, self, "scale", Vector2.ONE * 1.05, 0.08)
		tw.tween_method(func(u: float) -> void:
			position = from + Vector2(side * 90.0 * u, 1000.0 * u * u - 40.0 * sin(u * PI))
			rotation = lean + side * 0.42 * u, 0.0, 1.0, 0.6)
		await tw.finished
		visible = false


## The clerk's stamp, in red ink.
class Stamp:
	extends Control

	func _init() -> void:
		rotation = -0.2
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var f: Font = Kit.font("title", 800)
		var red: Color = Color(Paper.RED, 0.9)
		var w: float = f.get_string_size("PAID", HORIZONTAL_ALIGNMENT_LEFT, -1, 76).x
		draw_string(f, Vector2(-w / 2.0, 27), "PAID", HORIZONTAL_ALIGNMENT_LEFT, -1, 76, red)
		var r: PackedVector2Array = PackedVector2Array([Vector2(-w / 2 - 22, -50), Vector2(w / 2 + 24, -53), Vector2(w / 2 + 21, 48), Vector2(-w / 2 - 24, 51), Vector2(-w / 2 - 22, -53)])
		draw_polyline(r, red, 8.0, true)
