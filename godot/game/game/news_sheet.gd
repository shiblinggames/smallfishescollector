extends SideMenu
## THE NEWS (Kong, 2026-12-29): all that has happened this sitting, by kind.
## The field: one line a kind, folded, with how much there is and how much of
## it is new. On the sea: the one picked, newest first, each with its picture
## and how long ago. Opening it is having looked.

const HudNotes = preload("res://game/fishing_hud_notes.gd")
const MOST: int = 6

var notes: HudNotes
## How many were new of each kind when it was opened.
var _fresh: Dictionary = {}


func _init() -> void:
	heading = "News"
	night = false
	wide = 700.0
	out_word = "Close"


func _ready() -> void:
	for n: Dictionary in notes.told:
		if n["new"]:
			_fresh[n["kind"]] = int(_fresh.get(n["kind"], 0)) + 1
			n["new"] = false
	_picks[""] = notes.told[0]["kind"] if not notes.told.is_empty() else "sea"
	super()


func _of(kind: String) -> Array:
	return notes.told.filter(func(n: Dictionary) -> bool: return n["kind"] == kind)


static func ago(at_ms: int) -> String:
	var m: int = (Time.get_ticks_msec() - at_ms) / 60000
	if m < 1:
		return ""
	return "%d min ago" % m if m < 60 else "%d h ago" % (m / 60)


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	var on: String = str(_picks[""])
	for k: String in HudNotes.KINDS:
		var each: Array = _of(k)
		if each.is_empty():
			continue
		var fresh: int = int(_fresh.get(k, 0))
		_line(box, 90.0, k == on, null, str(HudNotes.KINDS[k]["name"]), str(each[0]["title"]), "%d new" % fresh if fresh > 0 else str(each.size()), func() -> void:
			_picks[""] = k
			_paint())
	Side.word(v, str(HudNotes.KINDS[on]["name"]), 46, Side.ink(true), true)
	var each: Array = _of(on)
	# Room for a picture only where one of them has its own.
	var pics: bool = each.slice(0, MOST).any(func(n: Dictionary) -> bool: return n["art"] != null)
	for n: Dictionary in each.slice(0, MOST):
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 20)
		h.custom_minimum_size = Vector2(620, 92)
		h.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(h)
		if pics:
			Side.picture(h, n["art"], 76.0, 76.0).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var c: VBoxContainer = VBoxContainer.new()
		c.add_theme_constant_override("separation", -2)
		c.alignment = BoxContainer.ALIGNMENT_CENTER
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(c)
		var said: Array[Label] = [Side.word(c, str(n["title"]), 27, Side.ink(true), true, "title", true)]
		if str(n["line"]) != "":
			said.append(Side.word(c, str(n["line"]), 24, Side.ink(true), true, "read", true))
		var when: String = ago(n["at"])
		if when != "":
			said.append(Side.word(c, when, 24, Side.soft(true), true, "read"))
		for l: Label in said:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if each.size() > MOST:
		Side.word(v, "and %d before that" % (each.size() - MOST), 24, Side.soft(true), true, "read")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("news"):
		get_viewport().set_input_as_handled()
		close()
		return
	super(event)
