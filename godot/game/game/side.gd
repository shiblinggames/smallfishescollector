class_name Side
## A MENU WITH NO PANEL (Kong, 2026-12-28: the boxed panels, then a cloud and a
## sail in their place, all "look AI"). The menu is two things: THE FIELD, one
## flat colour filling the left of the screen from top to bottom, its right
## edge cut a little uneven, with a plain list on it; and THE SEA on the right,
## softened and dimmed, with whatever is picked shown large straight on it.
## No outline, no rounded corner, no box round an item, no small line over a
## title. What is picked is one solid bar across the field.
## Day (the fishing side) is cream; night (the expedition side) is dark, both
## in the water's own tone (Paper.tone).
##
##   Side.sea(host)            the softened water, first
##   Side.Field.new(w, night)  the field; put children in field.col
##   Side.line                 a line of the list (Side.Row: a bare one)
##   Side.open_side, show_col  the sea's holder, and the column on it
##   Side.Row                  a line of the list, or a tile
##   Side.Tag                  the one button: a flat cut slip
##   Side.word                 lettering, outlined when it stands on the sea

## A KIND OF THING, KNOWN BY ITS COLOUR (Kong, 2026-12-28: "red vs blue or
## something to visually immediately able to tell", then "across all ui
## elements, subtle things like this helps"). One colour means one kind
## wherever it is met: what helps is blue, what hurts or costs is red, what
## two things make together is gold; doubloons gold, Fathoms teal, a hull
## green. The flat ones go under things (a slip), the lit ones are for large
## numbers and light on the dark. Never for a class or for decoration.
const HELPS: Color = Color(0.19, 0.40, 0.58)
const HURTS: Color = Color(0.57, 0.20, 0.18)
const TOGETHER: Color = Color(0.58, 0.42, 0.13)
const HELPS_LIT: Color = Color(0.55, 0.80, 0.98)
const HURTS_LIT: Color = Color(0.98, 0.48, 0.41)
const FATHOMS: Color = Kit.TEAL
const HULL: Color = Kit.HELP

const LEFT: float = 84.0
const RIGHT: float = 92.0
const OUTLINE: Color = Color(0.03, 0.10, 0.14)


static func paper(night: bool) -> Color:
	return Paper.tone(Paper.NIGHT_PAPER_DEEP.darkened(0.08)) if night else Paper.tone(Paper.PAPER).lerp(Paper.PAPER, 0.5)


## A flat cut shape with clean edges.
static func slip(on: CanvasItem, pts: PackedVector2Array, c: Color) -> void:
	on.draw_colored_polygon(pts, c)
	if c.a >= 1.0:
		var ring: PackedVector2Array = pts.duplicate()
		ring.append(ring[0])
		on.draw_polyline(ring, c, 1.2, true)


static func ink(night: bool) -> Color:
	return Paper.NIGHT_INK if night else Paper.INK


static func soft(night: bool) -> Color:
	return Color(0.74, 0.79, 0.78) if night else Paper.INK_SOFT


## The bar behind what is picked, and the ink on it: the other side's paper.
static func bar(night: bool) -> Color:
	return paper(false) if night else Paper.tone(Paper.NIGHT_PAPER)


## The smallest words on the sea.
const SEA_LEAST: int = 24


## Lettering: face "title" (Sansita) or "read" (Alegreya Sans).
static func word(parent: Node, t: String, px: int, col: Color, on_sea: bool = false, face: String = "title", wrap: bool = false) -> Label:
	# Nothing to read on the sea is smaller than this.
	if on_sea and face == "read":
		px = maxi(px, SEA_LEAST)
	var l: Label = Label.new()
	l.text = t
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", Kit.font(face, 800 if face == "title" else 700))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	if px >= 40:
		l.add_theme_constant_override("line_spacing", -6)
	if on_sea:
		# A soft dark breath behind the letters, never a hard line round small
		# ones (Kong, 2026-12-28: "hard to read and not very pleasing").
		if face == "title":
			l.add_theme_constant_override("outline_size", clampi(int(px * 0.12), 4, 9))
			l.add_theme_color_override("font_outline_color", OUTLINE)
		else:
			l.add_theme_constant_override("line_spacing", 4)
		l.add_theme_color_override("font_shadow_color", Color(OUTLINE, 0.4))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", 2)
		l.add_theme_constant_override("shadow_outline_size", 7)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(120, 0)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if parent != null:
		parent.add_child(l)
	return l


## Lettering over the open sea itself, neither softened nor dimmed (the catch):
## there it does need its edge.
static func bare(l: Label) -> Label:
	l.add_theme_constant_override("outline_size", 7)
	l.add_theme_color_override("font_outline_color", OUTLINE)
	return l


## The same soft breath for words drawn by hand.
static func breath(on: CanvasItem, f: Font, at: Vector2, t: String, px: int) -> void:
	on.draw_string_outline(f, at + Vector2(0, 1), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 7, Color(OUTLINE, 0.4))


## A one-line label made small enough for `w`.
static func fit(l: Label, w: float, px: int, least: int = 22) -> Label:
	var f: Font = l.get_theme_font("font")
	while px > least and f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w:
		px -= 2
	l.add_theme_font_size_override("font_size", px)
	return l


## MORE ON HOVER (Kong, 2026-12-29: "utilize the hover description text"): the
## words `l` with a small "?" after them; pointing at either says `t`. A pad
## has no pointer, so with one in hand it is written out under the words.
static func more(l: Label, t: String) -> Label:
	if Pad.on:
		var w: Label = word(null, t, 21, l.get_theme_color("font_color"), l.has_theme_constant_override("shadow_outline_size"), "read", true)
		w.horizontal_alignment = l.horizontal_alignment
		w.modulate.a = 0.8
		l.add_sibling(w)
		return l
	var tip: String = folded(t)
	l.tooltip_text = tip
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	var q: Ask = Ask.new()
	q.tooltip_text = tip
	l.add_child(q)
	return l


## Words that wait for the pointer: `c` says `t` on hover, and what is returned
## is what to write out, "" unless a pad is in hand (it has no pointer). Added to
## what the hover said already.
static func hush(c: Control, t: String) -> String:
	if t == "":
		return ""
	if Pad.on:
		return t
	c.tooltip_text = folded(t) if c.tooltip_text == "" else folded(t) + "\n" + c.tooltip_text
	if c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		c.mouse_filter = Control.MOUSE_FILTER_PASS
	return ""


## A hover's words, broken into lines short enough to read.
static func folded(t: String, most: int = 46) -> String:
	var out: PackedStringArray = []
	for para: String in t.split("\n"):
		var line: String = ""
		for w: String in para.split(" "):
			if line != "" and line.length() + 1 + w.length() > most:
				out.append(line)
				line = w
			else:
				line = w if line == "" else line + " " + w
		out.append(line)
	return "\n".join(out)


## The "?" itself, just past the end of its label's words.
class Ask:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_HELP

	func _ready() -> void:
		(get_parent() as Label).resized.connect(_stand)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		_stand.call_deferred()

	func _stand() -> void:
		var l: Label = get_parent()
		var px: int = l.get_theme_font_size("font_size")
		var d: float = clampf(px * 0.62, 20.0, 28.0)
		var w: float = l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		size = Vector2(d, d)
		position = Vector2((l.size.x + w) / 2.0 if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER else w, (l.size.y - d) / 2.0) + Vector2(9, 1)
		queue_redraw()

	func _draw() -> void:
		var hot: bool = Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position())
		var c: Color = Color((get_parent() as Label).get_theme_color("font_color"), 0.95 if hot else 0.55)
		var r: float = size.x / 2.0
		draw_arc(size / 2.0, r - 1.0, 0.0, TAU, 28, c, 1.5, true)
		var f: Font = Kit.font("read", 800)
		var px: int = int(size.x * 0.72)
		draw_string(f, Vector2(0, (size.y - f.get_height(px)) / 2.0 + f.get_ascent(px)), "?", HORIZONTAL_ALIGNMENT_CENTER, size.x, px, c)


## A label that gives way (with an ellipsis) instead of pushing its row wide.
static func give(l: Label) -> Label:
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l


## The water behind a menu: the sea's own, clear of islands and the HUD, then
## softened and dimmed. pool: where what is shown stands (0 to 1). live: no
## water of its own; what is on the screen is softened as it is.
static func sea(host: Control, dim: float = 0.2, pool: Vector2 = Vector2(0.76, 0.5), live: bool = false) -> Control:
	var layer: Control = Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(layer)
	var vp: Vector2 = host.get_viewport_rect().size
	var water: ColorRect = ColorRect.new()
	water.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = preload("res://game/water.gdshader")
	m.set_shader_parameter("u_res", vp)
	m.set_shader_parameter("u_zoom", 1.25)
	m.set_shader_parameter("u_cam", Vector2(40000, 40000))
	m.set_shader_parameter("u_shore_on", 0.0)
	m.set_shader_parameter("u_deep", Paper.sea_stops[0])
	m.set_shader_parameter("u_mid", Paper.sea_stops[1])
	m.set_shader_parameter("u_shallow", Paper.sea_stops[2])
	water.material = m
	water.visible = not live
	layer.add_child(water)
	# A menu over a menu would otherwise read the first one's water.
	var copy: BackBufferCopy = BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	layer.add_child(copy)
	var over: ColorRect = ColorRect.new()
	over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s: ShaderMaterial = ShaderMaterial.new()
	s.shader = preload("res://game/fx/side_sea.gdshader")
	s.set_shader_parameter("dim", dim)
	s.set_shader_parameter("pool", pool)
	over.material = s
	layer.add_child(over)
	return layer


## A picture, whole, in a box of this height.
static func picture(parent: Node, tex: Texture2D, h: float, w: float = 0.0) -> TextureRect:
	var p: TextureRect = TextureRect.new()
	p.texture = tex
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p.custom_minimum_size = Vector2(w, h)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parent != null:
		parent.add_child(p)
	return p


# ── The open side ─────────────────────────────────────────────────────────────

## The holder of everything on the sea, right of a field `w` wide.
static func open_side(host: Control, w: float) -> Control:
	var r: Control = Control.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.offset_left = w + Field.WANDER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(r)
	return r


## Along its top, from the right: the way out, then whatever is added (put
## first with move_child).
static func top_bar(right: Control, on_close: Callable, out_word: String = "Leave") -> HBoxContainer:
	var bar: HBoxContainer = HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 20
	bar.offset_right = -36
	bar.offset_top = 34
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_constant_override("separation", 26)
	right.add_child(bar)
	var out: Tag = Tag.new(out_word, true, true, true)
	out.tooltip_text = "Back to the sea (Esc)"
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	out.pressed.connect(on_close)
	bar.add_child(out)
	return bar


## A message along the top bar, left of everything on it. It hangs in a space of
## its own as tall as the bar: two lines stand evenly over and under it, and
## nothing beside or below it moves (Kong, 2026-12-30).
static func bar_word(bar: HBoxContainer, t: String, px: int, col: Color) -> Label:
	var hold: Control = Control.new()
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(hold)
	bar.move_child(hold, 0)
	var e: Label = word(hold, t, px, col, true, "read", true)
	e.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var lay: Callable = func() -> void:
		if not is_instance_valid(e) or not is_instance_valid(hold):
			return
		e.size = Vector2(hold.size.x, 0.0)
		e.size.y = maxf(e.get_minimum_size().y, hold.size.y)
		e.position = Vector2(0.0, (hold.size.y - e.size.y) / 2.0)
	hold.resized.connect(lay)
	e.minimum_size_changed.connect(func() -> void: lay.call_deferred())
	lay.call_deferred()
	return e


## The column what is picked stands in, in the middle of the open side.
static func show_col(right: Control) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 84
	v.offset_bottom = -36
	v.offset_left = 26
	v.offset_right = -44
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 9)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(v)
	v.minimum_size_changed.connect(func() -> void: _give_way.call_deferred(v))
	return v


## NOTHING SHIFTS (Kong, 2026-12-30: "I don't like the UI shifting for no
## reason"). show_col stands its column in the middle, so every word more or
## less moved the picture. This holds it: the name keeps one line, the picture
## stands on that line at one size, and the rest runs down from there.
## rest: [how far down the name stands, how tall the picture is], in the 900 the
## game is drawn at. A page with no picture starts its first line there.
## tests/still_check.gd presses through every menu to hold them to it.
static func settle(v: VBoxContainer, rest: Array) -> void:
	if rest.is_empty() or v.get_child_count() == 0 or v.alignment != BoxContainer.ALIGNMENT_CENTER:
		return
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	var k: float = v.get_viewport_rect().size.y / 900.0
	var gap: float = float(v.get_theme_constant("separation"))
	var top: float = float(rest[0]) * k
	var pic: Control = v.get_child(0) as TextureRect
	# (A great "?" is a picture too.)
	if v.get_child(0) is Label and (v.get_child(0) as Label).get_theme_font_size("font_size") > 100:
		pic = v.get_child(0)
		(pic as Label).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for c: Node in v.get_children():
		if c != pic and c is Label and (c as Label).get_theme_font_size("font_size") >= 36:
			(c as Label).custom_minimum_size.y = 84.0
			(c as Label).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			break
		if pic != null and c != pic:
			top -= (c as Control).get_combined_minimum_size().y + gap
	if pic != null:
		var tall: float = float(rest[1]) * k
		var was: Vector2 = pic.custom_minimum_size
		pic.custom_minimum_size = Vector2(was.x if was.x > was.y * 1.35 else tall * 1.25, tall)
		top -= tall + gap
	if top - gap > 0.5:
		var over: Control = Control.new()
		over.custom_minimum_size.y = top - gap
		over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(over)
		v.move_child(over, 0)


## More to say than there is height for: the picture gives way, never the
## words or the button under them.
static func _give_way(v: VBoxContainer) -> void:
	if not is_instance_valid(v) or not v.is_inside_tree():
		return
	var room: float = v.get_parent_control().size.y + v.offset_top * -1.0 + v.offset_bottom
	var over: float = v.get_combined_minimum_size().y - room
	if over <= 0.5 or room < 200.0:
		return
	var big: Control = null
	for c: Node in v.get_children():
		if c is Control and (c as Control).visible and not c is Label and not c is HomeBar and (big == null or (c as Control).custom_minimum_size.y > big.custom_minimum_size.y):
			big = c
	if big == null or big.custom_minimum_size.y <= 150.0:
		return
	big.custom_minimum_size.y = maxf(150.0, big.custom_minimum_size.y - over)


## A line of a list: a picture, a name with a few words under it, and a word
## at the right. Its picture is meta "pic".
static func line(f: Field, box: Control, h: float, on: bool, tex: Texture2D, name: String, sub: String = "", right: String = "") -> Row:
	var r: Row = Row.new(f, h, on)
	box.add_child(r)
	var hb: HBoxContainer = r.inside()
	if tex != null:
		r.set_meta("pic", picture(hb, tex, 0.0, h * 1.02))
	var px: int = 31 if h >= 90.0 else 26
	var t: VBoxContainer = VBoxContainer.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.alignment = BoxContainer.ALIGNMENT_CENTER
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_constant_override("separation", 1)
	hb.add_child(t)
	give(word(t, name, px, r.ink()))
	if sub != "":
		give(word(t, sub, 21 if h >= 90.0 else 19, r.soft(), false, "read"))
	if right != "":
		word(hb, right, 23, r.ink(), false, "read").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return r


## A tile: a picture with a name and a few words under it, for a handful of
## things worth seeing side by side. Its picture is meta "pic".
static func tile(f: Field, box: Control, w: float, h: float, on: bool, tex: Texture2D, name: String, sub: String = "") -> Row:
	var r: Row = Row.new(f, h, on, false, w)
	box.add_child(r)
	var v: VBoxContainer = VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 1)
	r.add_child(v)
	var p: TextureRect = picture(v, tex, 0.0)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.set_meta("pic", p)
	for o: Array in [[name, 23, r.ink(), "title"], [sub, 19, r.soft(), "read"]]:
		if o[0] != "":
			# A long name is written smaller before it is cut short.
			fit(give(word(v, o[0], o[1], o[2], false, o[3])), w - 18.0, o[1], 16).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return r


## LARGE NUMBERS IN A ROW, each with what it is under it: whatever would
## otherwise be a sentence. each: [number, words, a third line, its colour,
## the number's own colour].
static func numbers(v: Control, each: Array, px: int = 54) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 46)
	v.add_child(row)
	for o: Array in each:
		var one: VBoxContainer = VBoxContainer.new()
		one.add_theme_constant_override("separation", 2)
		one.custom_minimum_size = Vector2(96, 0)
		# (The doubloon stands taller than a figure: the feet are level.)
		if o.size() <= 2 or str(o[2]) == "":
			one.alignment = BoxContainer.ALIGNMENT_END
		row.add_child(one)
		word(one, str(o[0]), px, o[4] if o.size() > 4 else ink(true), true)
		word(one, str(o[1]), 23, ink(true), true, "read")
		if o.size() > 2 and str(o[2]) != "":
			word(one, str(o[2]), 21, o[3], true, "read")


## A picture given its kind's colour behind it.
static func backed(pic: Control, kind: Color) -> void:
	var b: Control = Control.new()
	b.show_behind_parent = true
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.draw.connect(func() -> void:
		slip(b, PackedVector2Array([Vector2(0, 3), Vector2(b.size.x - 3, 0), Vector2(b.size.x, b.size.y - 3), Vector2(3, b.size.y)]), kind))
	pic.add_child(b)


## CHANCES AS ONE BAR in parts, each with its share and what it is under it
## (Kong, 2026-12-28: loose percentages were hard to follow). parts: [share
## of 1, words, its own colour (or none)], the best first.
static func shares(v: Control, parts: Array) -> void:
	var b: Shares = Shares.new()
	b.parts = parts
	v.add_child(b)


## HOW FAR ALONG, to be seen and not read (Kong, 2026-12-28: "you are
## Fishing 19" is a bar a third full, not a sentence): what it is over the
## left end, what is wanted over the right, and where you are under the gold.
static func climb(v: Control, what: String, have: float, want: float, unit: String = "", on_dark: bool = true, wide: float = 480.0) -> Climb:
	var c: Climb = Climb.new()
	c.what = what
	c.have = have
	c.want = want
	c.unit = unit
	c.night = on_dark
	# (Done, there is no number to stand under it.)
	c.custom_minimum_size = Vector2(wide, 56 if have >= want else 88)
	v.add_child(c)
	return c


## The same down a list, from its left edge.
static func along(v: Control, what: String, have: float, all: float, on_dark: bool = true) -> void:
	climb(v, what, have, all, "", on_dark, 400.0).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


## A PICTURE OF WHAT IS WANTED, or what would come: dim until it is had, with
## a word or two under it. In a row of its kind.
static func want(row: Control, tex: Texture2D, big: String, words: String, had: bool = true, tall: float = 92.0, wide: float = 170.0) -> void:
	var one: VBoxContainer = VBoxContainer.new()
	one.mouse_filter = Control.MOUSE_FILTER_IGNORE
	one.add_theme_constant_override("separation", 3)
	row.add_child(one)
	if tex != null:
		var p: TextureRect = picture(one, tex, tall, wide)
		p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if not had:
			p.modulate = Color(0.5, 0.58, 0.62, 0.75)
	if big != "":
		word(one, big, 34, ink(true), true)
	if words != "":
		word(one, words, 24, soft(true), true, "read")


## ONE SMALL MARK FOR EACH, so many of them filled; the last in gold when it
## is the one being counted to.
static func pips(v: Control, filled: int, of: int, prize: bool = false, on_dark: bool = true) -> Control:
	var c: Control = Control.new()
	c.custom_minimum_size = Vector2(of * 34.0, 30)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		for i: int in of:
			var last: bool = prize and i == of - 1
			var x: float = i * 34.0
			var t: float = 0.0 if last else 5.0
			var full: bool = i < filled
			var col: Color = Paper.NIGHT_GOLD if last else ink(on_dark)
			slip(c, PackedVector2Array([Vector2(x + 3, t + 1), Vector2(x + 28, t), Vector2(x + 27, 30 - t), Vector2(x + 2, 29 - t)]), col if full or last else Color(col, 0.24)))
	v.add_child(c)
	return c


## A place to write a word or two, flat.
static func write(max_len: int, hint: String) -> LineEdit:
	var e: LineEdit = LineEdit.new()
	e.max_length = max_len
	e.placeholder_text = hint
	e.custom_minimum_size = Vector2(250, 0)
	for st: String in ["normal", "focus"]:
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color(OUTLINE, 0.75 if st == "focus" else 0.55)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 7
		sb.content_margin_bottom = 7
		e.add_theme_stylebox_override(st, sb)
	e.add_theme_font_override("font", Kit.font("read", 700))
	e.add_theme_font_size_override("font_size", 20)
	e.add_theme_color_override("font_color", ink(true))
	e.add_theme_color_override("font_placeholder_color", Color(ink(true), 0.6))
	return e


## HOW RARE, AS LIGHT (Kong, 2026-12-28: "the different rarity types and skins
## don't seem to have a glow like before"): a soft light in the rarity's colour
## behind a picture, brighter the rarer, breathing slowly from Epic up. Never
## an edge, a badge or coloured words. Keys are Kit.RARITY's.
## big: standing on the sea, where a Legendary or a chase skin also gets
## Splendor; own: a chase skin's own colour, used for its light.
const SHINE: Dictionary = { "common": 0.26, "uncommon": 0.4, "rare": 0.55, "epic": 0.75, "legendary": 0.95, "chase": 1.0 }

static func shine(pic: Control, key: String, on_cream: bool = false, big: bool = false, own: Variant = null) -> void:
	key = key.to_lower()
	if not SHINE.has(key):
		return
	var g: Control = Control.new()
	g.show_behind_parent = true
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col: Color = own if own is Color else Kit.rarity(key)
	var a: float = float(SHINE[key])
	if not on_cream:
		var add: CanvasItemMaterial = CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		g.material = add
		a *= 0.8
	g.draw.connect(func() -> void:
		var c: Vector2 = g.size / 2.0
		var r: float = minf(g.size.x, g.size.y)
		var wide: Vector2 = Vector2(r * 1.02, r * 0.86)
		g.draw_texture_rect(FxSheet.glow(), Rect2(c - wide, wide * 2.0), false, Color(col, a * 0.75))
		g.draw_texture_rect(FxSheet.glow(), Rect2(c - wide * 0.6, wide * 1.2), false, Color(col.lightened(0.2), a * 0.55)))
	pic.add_child(g)
	if big and key in ["legendary", "chase"]:
		pic.add_child(Splendor.new(col, true))
		pic.add_child(Splendor.new(col, false))
	if a >= 0.55 and key in ["epic", "legendary", "chase"]:
		var tw: Tween = g.create_tween().set_loops()
		var half: float = PI / Motion.PULSE_BREATH
		tw.tween_property(g, "modulate:a", 0.66, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(g, "modulate:a", 1.0, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## A LEGENDARY'S LIGHT (Kong, 2026-12-28: "ultra cool lighting and effects"):
## soft shafts of light leaning down through the water behind them, swaying,
## and embers of their colour rising past. No disc, ring or wheel of rays (he
## turned those down on the voucher, 2026-10-05). back: the shafts and the
## embers behind; else the few that pass in front.
class Shares:
	extends Control
	var parts: Array = []

	func _init() -> void:
		custom_minimum_size = Vector2(620, 62)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var f: Font = Kit.font("read", 700)
		var n: int = parts.size()
		var cols: Array = [Paper.NIGHT_GOLD, Side.ink(true), Color(0.5, 0.58, 0.6), Color(0.34, 0.42, 0.45)]
		var x: float = 0.0
		for i: int in n:
			var w: float = size.x * float(parts[i][0])
			if w > 4.0:
				Side.slip(self, PackedVector2Array([Vector2(x, 1), Vector2(x + w - 4.0, 0), Vector2(x + w - 4.0, 18), Vector2(x, 19)]), parts[i][2] if parts[i].size() > 2 else cols[i])
			x += w
			# (The words are spread evenly from the left end to the right: a
			# small part is narrower than its own words.)
			var pc: float = float(parts[i][0]) * 100.0
			var t: String = "%s%% %s" % [str(int(round(pc))) if pc >= 1.0 or pc == 0.0 else str(snappedf(pc, 0.1)), parts[i][1]]
			var tw: float = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
			var at: Vector2 = Vector2((size.x - tw) * (float(i) / maxf(1.0, n - 1.0)), 50)
			Side.breath(self, f, at, t, 25)
			draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, cols[i] if i < 2 else (Side.HURTS_LIT if parts[i].size() > 2 and parts[i][2] == Side.HURTS else Side.soft(true)))


class Climb:
	extends Control
	var what: String = ""
	var have: float = 0.0
	var want: float = 1.0
	var unit: String = ""
	var night: bool = true

	func _init() -> void:
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _say(f: Font, t: String, at: Vector2, px: int, c: Color) -> void:
		if night:
			Side.breath(self, f, at, t, px)
		draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)

	func _draw() -> void:
		var f: Font = Kit.font("read", 700)
		var big: Font = Kit.font("title", 800)
		var gold: Color = Paper.NIGHT_GOLD if night else Paper.MONEY
		var share: float = clampf(have / maxf(1.0, want), 0.0, 1.0)
		var done: bool = have >= want
		_say(f, what, Vector2(0, 24), 25, Side.ink(night))
		var goal: String = Js.thousands(want) + unit
		var gw: float = big.get_string_size(goal, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x
		_say(big, goal, Vector2(size.x - gw, 24), 27, gold if done else Side.ink(night))
		var y: float = 35.0
		Side.slip(self, PackedVector2Array([Vector2(0, y + 1), Vector2(size.x, y), Vector2(size.x - 2, y + 17), Vector2(1, y + 18)]), Color(Side.ink(night), 0.2))
		var w: float = maxf(5.0, size.x * share)
		Side.slip(self, PackedVector2Array([Vector2(0, y + 1), Vector2(w, y), Vector2(w - 2, y + 17), Vector2(1, y + 18)]), gold)
		if done:
			return
		# Where you are, under the end of the gold.
		var t: String = Js.thousands(have) + unit
		var tw: float = big.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x
		_say(big, t, Vector2(clampf(w - tw / 2.0, 0.0, size.x - tw), y + 46), 27, gold)


## ONE HAND BESIDE ANOTHER: a bar for each of the three, and a mark where the
## other stands, their face at the head of the marks.
class Beside:
	extends Control
	var each: Array = []   # [name, theirs, the other's]
	var face: Texture2D = null
	var who: String = ""

	func _init() -> void:
		custom_minimum_size = Vector2(560, 176)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _say(f: Font, t: String, at: Vector2, px: int, c: Color) -> void:
		Side.breath(self, f, at, t, px)
		draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)

	func _draw() -> void:
		var f: Font = Kit.font("read", 700)
		var big: Font = Kit.font("title", 800)
		var x0: float = 110.0
		var wide: float = size.x - x0 - 66.0
		var top: float = 1.0
		for o: Array in each:
			top = maxf(top, maxf(float(o[1]), float(o[2])))
		for i: int in each.size():
			var o: Array = each[i]
			var y: float = 12.0 + i * 38.0
			_say(f, str(o[0]), Vector2(0, y + 18), 25, Side.ink(true))
			Side.slip(self, PackedVector2Array([Vector2(x0, y + 1), Vector2(x0 + wide, y), Vector2(x0 + wide - 2, y + 17), Vector2(x0 + 1, y + 18)]), Color(Side.ink(true), 0.16))
			var w: float = maxf(4.0, wide * float(o[1]) / top)
			Side.slip(self, PackedVector2Array([Vector2(x0, y + 1), Vector2(x0 + w, y), Vector2(x0 + w - 2, y + 17), Vector2(x0 + 1, y + 18)]), Paper.NIGHT_GOLD if float(o[1]) >= float(o[2]) else Color(0.62, 0.7, 0.71))
			var m: float = x0 + wide * float(o[2]) / top
			draw_line(Vector2(m, y - 5), Vector2(m, y + 23), Side.OUTLINE, 8.0, true)
			draw_line(Vector2(m, y - 4), Vector2(m, y + 22), Side.ink(true), 4.0, true)
			_say(big, str(int(o[1])), Vector2(x0 + wide + 18, y + 20), 29, Side.ink(true))
		# Whose marks they are.
		var ly: float = 128.0
		var t: String = who
		var tw: float = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var x: float = (size.x - tw - 72.0) / 2.0
		draw_line(Vector2(x, ly + 6), Vector2(x, ly + 32), Side.ink(true), 4.0, true)
		if face != null:
			var h: float = 46.0
			var fw: float = h * face.get_width() / maxf(1.0, face.get_height())
			draw_texture_rect(face, Rect2(x + 38.0 - fw / 2.0, ly - 4.0, fw, h), false)
		_say(f, t, Vector2(x + 72.0, ly + 28), 24, Side.soft(true))


class Splendor:
	extends Control
	var col: Color
	var back: bool
	var _t: float = 20.0

	func _init(c: Color, behind: bool) -> void:
		col = c
		back = behind
		show_behind_parent = behind
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var add: CanvasItemMaterial = CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = add

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var h: float = size.y
		var c: Vector2 = size / 2.0
		if back:
			var from: Vector2 = c + Vector2(h * 0.16, -h * 0.95)
			for i: int in 6:
				var lean: float = (float(i) - 2.5) * 0.17 + 0.09 + sin(_t * (0.21 + 0.05 * i) + i * 1.9) * 0.05
				var a: float = 0.2 + 0.16 * sin(_t * (0.55 + 0.13 * i) + i * 2.4)
				var w: float = h * (0.11 + 0.05 * float(i % 3))
				draw_set_transform(from, lean, Vector2.ONE)
				draw_texture_rect(FxSheet.glow(), Rect2(-w, h * 0.05, w * 2.0, h * 1.75), false, Color(col.lightened(0.35), a))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for i: int in (26 if back else 9):
			var s: float = fposmod(sin(float(i + (0 if back else 40)) * 12.9898) * 43758.5453, 1.0)
			var s2: float = fposmod(s * 7.31, 1.0)
			var u: float = fposmod(_t * (0.13 + 0.12 * s2) + s, 1.0)
			var p: Vector2 = Vector2(c.x + (s2 - 0.5) * h * 1.35 + sin(_t * 1.3 + i) * 9.0, h * (1.08 - 1.25 * u))
			var on: float = smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.6, 1.0, u)) * (0.7 + 0.3 * sin(_t * 7.0 + i * 3.0))
			var px: float = h * (0.012 + 0.02 * s)
			draw_texture_rect(FxSheet.glow(), Rect2(p - Vector2(px, px) * 2.0, Vector2(px, px) * 4.0), false, Color(col, 0.6 * on))
			draw_texture_rect(FxSheet.glow(), Rect2(p - Vector2(px, px) * 0.8, Vector2(px, px) * 1.6), false, Color(col.lightened(0.6), on))


# ── The field ─────────────────────────────────────────────────────────────────

class Field:
	extends Control
	## How wide, and how far the uneven cut wanders past it.
	var w: float
	var night: bool
	## Children go here, top to bottom, the full width of the field; words go
	## in pad(), clear of its edges.
	var col: VBoxContainer
	const WANDER: float = 40.0

	func _init(wide: float, night_side: bool) -> void:
		w = wide
		night = night_side
		mouse_filter = Control.MOUSE_FILTER_STOP
		col = VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		add_child(col)

	func _ready() -> void:
		widen(w)

	func widen(wide: float) -> void:
		w = wide
		set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		offset_right = w + WANDER
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		col.offset_top = 46.0
		# A list runs off the foot of the screen; what stands under one brings
		# its own room (foot).
		col.offset_bottom = 0.0
		queue_redraw()

	## Where the cut runs at this height of the screen.
	func edge(y: float) -> float:
		var u: float = clampf(y / maxf(1.0, size.y), 0.0, 1.0)
		return w + 34.0 - 52.0 * u + sin(u * 9.0 + 0.6) * 2.4 + sin(u * 23.0) * 1.3

	func _draw() -> void:
		var pts: PackedVector2Array = PackedVector2Array([Vector2(-60, 0)])
		for i: int in 25:
			var y: float = size.y * i / 24.0
			pts.append(Vector2(edge(y), y))
		pts.append(Vector2(-60, size.y))
		draw_colored_polygon(pts, Side.paper(night))
		draw_polyline(pts.slice(1, 26), Side.paper(night), 1.5, true)

	## It slides in from the left edge of the screen.
	func come_in() -> void:
		position.x = -w * 0.35
		modulate.a = 0.0
		var tw: Tween = create_tween().set_parallel()
		Motion.ease_rise(tw, self, "position:x", 0.0, 0.3)
		Motion.ease_fade(tw, self, "modulate:a", 1.0, 0.16)

	func pad(gap: int = 4, parent: Node = null) -> VBoxContainer:
		var m: MarginContainer = MarginContainer.new()
		m.add_theme_constant_override("margin_left", int(Side.LEFT))
		m.add_theme_constant_override("margin_right", int(Side.RIGHT))
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		(parent if parent != null else col).add_child(m)
		var v: VBoxContainer = VBoxContainer.new()
		v.add_theme_constant_override("separation", gap)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_child(v)
		return v

	func gap(h: float, parent: Node = null) -> void:
		var g: Control = Control.new()
		g.custom_minimum_size = Vector2(0, h)
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		(parent if parent != null else col).add_child(g)

	## A row at the foot of the field, under the list.
	func foot(sep: int = 14) -> HBoxContainer:
		gap(16)
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", sep)
		pad().add_child(h)
		gap(40)
		return h

	## A list that scrolls, the full width of the field, with a thin bar kept
	## inside the cut. Returns { "scroll", "box" }.
	func list(parent: Node = null) -> Dictionary:
		var sc: ScrollContainer = ScrollContainer.new()
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		sc.follow_focus = true
		(parent if parent != null else col).add_child(sc)
		var box: VBoxContainer = VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 0)
		var under: MarginContainer = MarginContainer.new()
		under.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		under.add_theme_constant_override("margin_bottom", 36)
		sc.add_child(under)
		under.add_child(box)
		var own: Slim = Slim.new(self, sc)
		add_child(own)
		sc.tree_exiting.connect(own.queue_free)
		return { "scroll": sc, "box": box }

	## THE TABS: plain words in a line; the open one full, the rest soft.
	## options: [[key, words, waiting (a dot)], ...].
	func tabs(parent: Node, options: Array, current: Variant, on_pick: Callable, px: int = 21) -> HFlowContainer:
		var h: HFlowContainer = HFlowContainer.new()
		h.add_theme_constant_override("h_separation", 24)
		h.add_theme_constant_override("v_separation", 2)
		parent.add_child(h)
		for o: Array in options:
			var on: bool = o[0] == current
			var b: Say = Say.new(str(o[1]), px, Side.ink(night) if on else Color(Side.soft(night), 0.85), Side.ink(night))
			b.under = on
			b.dot = o.size() > 2 and o[2] == true
			b.set_meta("key", o[0])
			b.pressed.connect(func() -> void: on_pick.call(o[0]))
			h.add_child(b)
		return h


## The thin bar beside a list, kept inside the cut: it follows the list's own
## (hidden) bar. Its connections are its own methods, so they go with it.
class Slim:
	extends VScrollBar
	var field: Field
	var sc: ScrollContainer

	func _init(f: Field, list: ScrollContainer) -> void:
		field = f
		sc = list
		for o: Array in [["scroll", 0.08], ["grabber", 0.4], ["grabber_highlight", 0.6], ["grabber_pressed", 0.7]]:
			var s: StyleBoxFlat = StyleBoxFlat.new()
			s.bg_color = Color(Side.ink(f.night), float(o[1]))
			s.content_margin_left = 3
			s.content_margin_right = 3
			add_theme_stylebox_override(str(o[0]), s)
		sc.get_v_scroll_bar().changed.connect(follow)
		sc.get_v_scroll_bar().value_changed.connect(_moved)
		sc.resized.connect(follow, CONNECT_DEFERRED)
		value_changed.connect(_pulled)

	func _moved(_v: float) -> void:
		follow()

	func _pulled(v: float) -> void:
		if is_instance_valid(sc):
			sc.scroll_vertical = int(v)

	func follow() -> void:
		if not is_inside_tree() or not is_instance_valid(sc) or not sc.is_inside_tree():
			return
		var bar: VScrollBar = sc.get_v_scroll_bar()
		max_value = bar.max_value
		page = bar.page
		set_value_no_signal(bar.value)
		visible = bar.max_value > bar.page + 1.0
		var top: float = sc.global_position.y - field.global_position.y
		position = Vector2(field.w - 34.0, top + 4.0)
		size = Vector2(6, maxf(20.0, minf(sc.size.y, field.size.y - top - 24.0) - 8.0))


# ── What can be pressed ───────────────────────────────────────────────────────

## A plain word that can be pressed.
class Say:
	extends Button
	var under: bool = false
	var dot: bool = false
	var line: Color

	func _init(t: String, px: int, col: Color, hot: Color) -> void:
		text = t
		line = hot
		for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			var e: StyleBoxEmpty = StyleBoxEmpty.new()
			e.content_margin_bottom = 7
			add_theme_stylebox_override(st, e)
		add_theme_font_override("font", Kit.font("title", 700))
		add_theme_font_size_override("font_size", px)
		add_theme_color_override("font_color", col)
		for st: String in ["font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			add_theme_color_override(st, hot)
		add_theme_color_override("font_disabled_color", Color(col, 0.45))
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_ALL
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _draw() -> void:
		if under or has_focus():
			var y: float = size.y - 3.0
			draw_colored_polygon(PackedVector2Array([Vector2(0, y - 1), Vector2(size.x, y - 2.5), Vector2(size.x - 2, y + 1.5), Vector2(1, y + 2)]), line if under else Color(line, 0.5))
		if dot:
			draw_circle(Vector2(size.x + 7, 8), 4.0, Paper.CHOSEN)


## A LINE OF THE LIST. The bar behind it runs from the screen's edge to the
## cut (across) or stands behind a tile. Its children are laid by whoever
## makes it; ink() is what to write on it with.
class Row:
	extends Button
	var on: bool
	var field: Field
	var across: bool
	var _hot: float = 0.0
	var _tw: Tween

	func _init(f: Field, h: float, chosen: bool, full: bool = true, wide: float = 0.0) -> void:
		field = f
		on = chosen
		across = full
		flat = true
		custom_minimum_size = Vector2(wide, h)
		if full:
			size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		mouse_entered.connect(_warm)
		mouse_exited.connect(_warm)
		focus_entered.connect(_warm)
		focus_exited.connect(_warm)

	func _warm() -> void:
		if not is_inside_tree():
			return
		if _tw != null:
			_tw.kill()
		_tw = create_tween()
		_tw.tween_method(func(k: float) -> void:
			_hot = k
			queue_redraw(), _hot, 1.0 if (is_hovered() or has_focus()) and not disabled else 0.0, 0.1)

	func ink() -> Color:
		return Side.ink(field.night != on)

	func soft() -> Color:
		return Side.soft(field.night != on)

	func money() -> Color:
		return Paper.NIGHT_GOLD if field.night != on else Paper.MONEY

	func _draw() -> void:
		var c: Color = Side.bar(field.night)
		if not on:
			if _hot <= 0.0:
				return
			c = Color(Side.ink(field.night), 0.09 * _hot)
		elif _hot > 0.0:
			c = c.lerp(Side.ink(not field.night), 0.05 * _hot) if not field.night else c.lightened(0.05 * _hot)
		var r: float = size.x
		if across:
			r = field.edge(global_position.y) + 3.0
		Side.slip(self, PackedVector2Array([Vector2(-4 if across else 0, 0), Vector2(r, 2), Vector2(r - 4, size.y - 1), Vector2(-4 if across else 3, size.y - 3)]), c)

	## A row of things inside, clear of the field's edges.
	func inside(gap: int = 18) -> HBoxContainer:
		var h: HBoxContainer = HBoxContainer.new()
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left = Side.LEFT
		h.offset_right = -(Field.WANDER + Side.RIGHT - 40.0)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_theme_constant_override("separation", gap)
		add_child(h)
		return h


## THE BUTTON: a flat slip cut a little askew. On the sea it is cream with
## dark words; quiet, only its words on a thin dark slip.
class Tag:
	extends Button
	var night: bool
	var quiet: bool
	var _words: Color

	## night: it stands on something dark (the sea, the night field).
	func _init(t: String, on_dark: bool = true, small: bool = false, hush: bool = false) -> void:
		text = t
		night = on_dark
		quiet = hush
		flat = true
		for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			var e: StyleBoxEmpty = StyleBoxEmpty.new()
			e.content_margin_left = 20 if small else 34
			e.content_margin_right = 20 if small else 34
			e.content_margin_top = 7 if small else 13
			e.content_margin_bottom = 8 if small else 15
			add_theme_stylebox_override(st, e)
		add_theme_font_override("font", Kit.font("title", 800))
		add_theme_font_size_override("font_size", 19 if small else 29)
		var words: Color = Side.ink(night) if hush else Side.ink(not night)
		_words = words
		# The slip is drawn over the button's own words, so it writes them.
		for st: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
			add_theme_color_override(st, Color(words, 0.0))
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		Kit.tap(self)

	func _shape(g: float) -> PackedVector2Array:
		return PackedVector2Array([Vector2(-g, 3 - g), Vector2(size.x - 6 + g, -g), Vector2(size.x + g, size.y - 4 + g), Vector2(7 - g, size.y + g)])

	func _draw() -> void:
		var hot: bool = is_hovered() and not disabled
		var c: Color = Side.paper(false) if night else Paper.tone(Paper.NIGHT_PAPER_DEEP)
		if quiet:
			c = Color(Side.ink(night), 0.24 if hot else 0.14)
		elif disabled:
			c = Color(Side.ink(night), 0.12)
		elif hot:
			c = c.lightened(0.45 if night else 0.1)
		if has_focus():
			var ring: PackedVector2Array = _shape(5.0)
			ring.append(ring[0])
			draw_polyline(ring, Color(Side.ink(night), 0.75), 2.0, true)
		Side.slip(self, _shape(0.0), c)
		var f: Font = get_theme_font("font")
		var px: int = get_theme_font_size("font_size")
		var y: float = (size.y - f.get_height(px)) / 2.0 + f.get_ascent(px) - 1.0
		draw_string(f, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, Color(Side.ink(night), 0.5) if disabled else _words)


## Something not met yet: only its shape, in one tone. on_dark: it stands on the
## sea, or on the bar of what is picked.
static func shape(pic: CanvasItem, on_dark: bool) -> void:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = preload("res://game/fx/shape.gdshader")
	m.set_shader_parameter("tint", Color(0.62, 0.76, 0.79, 0.34) if on_dark else Color(0.05, 0.13, 0.17, 0.3))
	pic.material = m


## HOW FAR ALONG: a flat slip that fills with gold (money's brown on cream).
class Level:
	extends Control
	var at: float = 0.0
	var night: bool = true
	## Its own colour, when it is not gold (a hull is green).
	var tint: Variant = null

	static func on(parent: Node, frac: float, wide: float = 420.0, on_dark: bool = true) -> Level:
		var l: Level = Level.new()
		l.at = clampf(frac, 0.0, 1.0)
		l.night = on_dark
		l.custom_minimum_size = Vector2(wide, 12)
		l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(l)
		return l

	func set_to(frac: float) -> void:
		at = clampf(frac, 0.0, 1.0)
		queue_redraw()

	func _draw() -> void:
		Side.slip(self, PackedVector2Array([Vector2(0, 2), Vector2(size.x, 0), Vector2(size.x - 2, size.y - 2), Vector2(2, size.y)]), Color(Side.ink(night), 0.22))
		if at > 0.0:
			var w: float = maxf(6.0, size.x * at)
			Side.slip(self, PackedVector2Array([Vector2(0, 2), Vector2(w, 2.0 - 2.0 * at), Vector2(w - 2, size.y - 2), Vector2(2, size.y)]), tint if tint is Color else (Paper.NIGHT_GOLD if night else Paper.MONEY))
