class_name BoostRow
extends HBoxContainer
## THE BOOSTS THAT ARE ON (core/home_boosts.gd; Kong, 2026-12-28: "make sure
## buffs show with timers and are clear that they're active just like how in an
## mmo"): each one's picture with its time running round it and the time left. It
## beats gently in its last minute. Hover says what it does.

const PIC: float = 46.0

var session: Session
## "raid" or "fishing" for only that side, "" for both.
var side: String = ""
## What a fight already took aboard (the seat's boost): it counts to the end of
## the fight, though its time runs out.
var held: Array = []
## In a fight: only what the ship took aboard is shown.
var in_fight: bool = false
## Where they are taken (HomeBoosts.idle): one that does nothing there is dimmed
## and says why. Empty at sea, where nobody knows yet what comes next.
var at: Dictionary = {}

signal ended(slot: String)

var _was: Dictionary = {}
var _cells: Dictionary = {}


func _init(s: Session, which: String = "") -> void:
	session = s
	side = which
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 12)


func _ready() -> void:
	_step()


func _process(_d: float) -> void:
	_step()


func _step() -> void:
	var now: Dictionary = {}
	for b: Dictionary in HomeBoosts.active(session.store, side):
		if not in_fight or held.any(func(h: Dictionary) -> bool: return h["slot"] == b["slot"]):
			now[b["slot"]] = b
	# Taken somewhere, each at the strength it has there beside the others.
	if not at.is_empty() and not in_fight:
		for b2: Dictionary in HomeBoosts.together(now.values(), at):
			now[b2["slot"]] = b2
	for h: Dictionary in held:
		if now.has(h["slot"]):
			now[h["slot"]]["n"] = h["n"]
		else:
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
	# Pictures and times only, the words on hover (Kong, 2026-12-31: "takes up too
	# much space"). Boosts set going together say their time once, on the last.
	var each: Array = now.keys()
	for i: int in each.size():
		var row: Control = _cells[each[i]]
		move_child(row, i)
		var l: Label = row.get_meta("time")
		l.visible = i == each.size() - 1 or now[each[i + 1]]["side"] != now[each[i]]["side"] or (_cells[each[i + 1]].get_meta("time") as Label).text != l.text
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
	(row.get_meta("time") as Label).add_theme_font_size_override("font_size", 27)
	row.set_meta("pic", pic)
	return row


func _show(row: Control, b: Dictionary) -> void:
	var left: float = b["left"]
	var time: String = HomeBoosts.clock(left) if left > 0.0 else "This fight"
	var l: Label = row.get_meta("time")
	var why: String = HomeBoosts.idle(b["slot"], at) if not at.is_empty() or b["slot"] == "lantern" else ""
	if l.text != time or why != str(row.get_meta("idle", "")):
		l.text = time
		row.set_meta("idle", why)
		row.set_meta("part", clampf(left / float(b["total"]), 0.0, 1.0))
		(row.get_meta("pic") as Control).queue_redraw()
		var k: Dictionary = HomeBoosts.kinds()[b["slot"]]
		row.tooltip_text = "%s: %s\n%s" % [k["name"], HomeBoosts.words(b["slot"], b["n"]), why + "." if why != "" else k["text"]]
	var low: bool = left > 0.0 and left < 60000.0
	# (The boss hunter lights up when the boss comes.)
	var off: bool = why != "" or in_fight and b["slot"] == "harpoon" and at.get("boss") == false
	# Only its picture: the time beside it may be the whole set's.
	(row.get_meta("pic") as Control).modulate.a = 0.35 if off else 1.0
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
