class_name BoostRow
extends HBoxContainer
## THE BOOSTS THAT ARE ON (core/home_boosts.gd; Kong, 2026-12-28: "make sure
## buffs show with timers and are clear that they're active just like how in an
## mmo"): each one's picture with its time running round it, what it does and
## the time left. It beats gently in its last minute. Hover says the rest.

const PIC: float = 46.0

var session: Session
## "raid" or "fishing" for only that side, "" for both.
var side: String = ""
## What a fight already took aboard (the seat's boost): it counts to the end of
## the fight, though its time runs out.
var held: Array = []
## In a fight: only what the ship took aboard is shown.
var in_fight: bool = false

signal ended(slot: String)

var _was: Dictionary = {}
var _cells: Dictionary = {}


func _init(s: Session, which: String = "") -> void:
	session = s
	side = which
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 18)


func _ready() -> void:
	_step()


func _process(_d: float) -> void:
	_step()


func _step() -> void:
	var now: Dictionary = {}
	for b: Dictionary in HomeBoosts.active(session.store, side):
		if not in_fight or held.any(func(h: Dictionary) -> bool: return h["slot"] == b["slot"]):
			now[b["slot"]] = b
	for h: Dictionary in held:
		if not now.has(h["slot"]):
			now[h["slot"]] = { "slot": h["slot"], "n": h["n"], "left": 0.0, "total": 1.0, "side": "raid" }
	for slot: String in _was.keys():
		if not now.has(slot):
			ended.emit(slot)
	_was = now
	for slot: String in _cells.keys():
		if not now.has(slot):
			(_cells[slot] as Node).queue_free()
			_cells.erase(slot)
	for slot: String in now:
		if not _cells.has(slot):
			_cells[slot] = _cell(slot)
		_show(_cells[slot], now[slot])
	# A row of three or more: what each does is left to the hover, and at sea a
	# side's boosts, set going together, say their time once, on the last.
	var full: bool = now.size() > 2 and not in_fight
	add_theme_constant_override("separation", 10 if full and side == "" else 18)
	var each: Array = now.keys()
	for i: int in each.size():
		var row: Control = _cells[each[i]]
		move_child(row, i)
		(row.get_meta("does") as Label).visible = not full and (in_fight or side != "")
		(row.get_meta("time") as Label).visible = not full or side != "" or i == each.size() - 1 or now[each[i + 1]]["side"] != now[each[i]]["side"]
	visible = not now.is_empty()


func _cell(slot: String) -> Control:
	var k: Dictionary = HomeBoosts.kinds()[slot]
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(row)
	var pic: Control = Control.new()
	pic.custom_minimum_size = Vector2(PIC, PIC)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex: Texture2D = Skipper.tex(str(k["image"]))
	pic.draw.connect(func() -> void: _paint(pic, tex, float(row.get_meta("part", 1.0))))
	row.add_child(pic)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(v)
	row.set_meta("time", Kit.lift(Kit.text(v, "", "number", Kit.INK)))
	row.set_meta("does", Kit.lift(Kit.text(v, "", "small", Kit.INK_2)))
	(row.get_meta("time") as Label).add_theme_font_size_override("font_size", 27)
	(row.get_meta("does") as Label).add_theme_font_size_override("font_size", 22)
	row.set_meta("pic", pic)
	return row


func _show(row: Control, b: Dictionary) -> void:
	var left: float = b["left"]
	var time: String = HomeBoosts.clock(left) if left > 0.0 else "This fight"
	var l: Label = row.get_meta("time")
	if l.text != time:
		l.text = time
		# At sea its picture and time are enough, what it does on hover; a fight
		# says it, where it counts.
		(row.get_meta("does") as Label).text = HomeBoosts.words(b["slot"], b["n"])
		row.set_meta("part", clampf(left / float(b["total"]), 0.0, 1.0))
		(row.get_meta("pic") as Control).queue_redraw()
		var k: Dictionary = HomeBoosts.kinds()[b["slot"]]
		row.tooltip_text = "%s: %s\n%s" % [k["name"], HomeBoosts.words(b["slot"], b["n"]), k["text"]]
	var low: bool = left > 0.0 and left < 60000.0
	row.modulate.a = 0.62 + 0.38 * absf(cos(left / 1000.0 * PI)) if low else 1.0
	l.add_theme_color_override("font_color", Kit.SEA_GOLD if low else Kit.INK)


## The picture on a soft dark round, the time left as a line around it.
static func _paint(c: Control, tex: Texture2D, part: float) -> void:
	var m: Vector2 = c.size / 2.0
	var r: float = PIC * 0.5
	c.draw_circle(m, r, Color(0.02, 0.07, 0.09, 0.55), true, -1.0, true)
	if part > 0.0:
		c.draw_arc(m, r, -PI / 2.0, -PI / 2.0 + TAU * part, 40, Color(0.55, 0.86, 0.6), 3.0, true)
	if tex != null:
		var s: Vector2 = tex.get_size() * (PIC * 0.72 / maxf(tex.get_width(), tex.get_height()))
		c.draw_texture_rect(tex, Rect2(m - s / 2.0, s), false)
