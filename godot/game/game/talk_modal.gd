extends Control
## THE TALK: the shell shared by FinnScene (game/finn_scene.gd) and FolkScene
## (game/folk_scene.gd). A menu with no panel, as every other (game/side.gd;
## Kong, 2026-12-28): the cream field at the left with who it is, their words
## typed out large and what you can say as lines of a list; at the right,
## large on the softened sea, them in their boat, with whatever goes under
## (where you stand, a job's slip).
##
## No class_name (the class cache is rebuilt only by an import): the scenes
## extend it by path. Each keeps its own flow, and its own way of being left,
## through _back.

signal closed

const Page = preload("res://game/charter_cards.gd")
const WIDE: float = 760.0

var session: Session
var _field: Side.Field
var _right: Control
## What stands on the sea, top to bottom.
var _stage: VBoxContainer
var _role: Label
## What you said last, over their answer.
var _said: Label
var _line: TypedLine
var _choices: VBoxContainer
## Anything plain to know, under their words.
var _more: VBoxContainer
var _err: Label
var _busy: bool = false
var _asked: Dictionary = {}


## who, what they are to you; room: how much is kept for their words; dim: how far the sea behind is darkened.
func _build(title: String, role: String, dim: float = 0.2, room: float = 196.0) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.make()
	Side.sea(self, dim, Vector2(0.74, 0.5), true)
	_right = Side.open_side(self, WIDE)
	Side.top_bar(_right, close)
	_stage = Side.show_col(_right)
	_field = Side.Field.new(WIDE, false)
	add_child(_field)
	_field.gui_input.connect(_tapped)
	var top: VBoxContainer = _field.pad(0)
	Side.fit(Side.word(top, title, 66, Side.ink(false)), WIDE - Side.LEFT - Side.RIGHT, 66, 36)
	_role = Side.word(top, role, 24, Side.soft(false), false, "read", true)
	_field.gap(22)
	# A reserved block: their lines run from four words to thirty, and what you
	# can say must not jump.
	var says: VBoxContainer = _field.pad(2)
	says.custom_minimum_size = Vector2(0, room)
	_said = Side.word(says, "", 22, Side.soft(false), false, "read", true)
	_said.visible = false
	_line = TypedLine.new()
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.add_theme_font_override("font", Kit.font("read", 700))
	_line.add_theme_font_size_override("font_size", 31)
	_line.add_theme_color_override("font_color", Side.ink(false))
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.custom_minimum_size = Vector2(120, 0)
	says.add_child(_line)
	_more = _field.pad(4)
	_err = Side.word(_field.pad(0), "", 23, Paper.RED, false, "read", true)
	_err.visible = false
	_field.gap(14)
	var l: Dictionary = _field.list()
	(l["scroll"] as Control).gui_input.connect(_tapped)
	_choices = l["box"]
	_choices.add_theme_constant_override("separation", 6)
	_field.come_in()


func _clear_choices() -> void:
	for c: Node in _choices.get_children():
		_choices.remove_child(c)
		c.queue_free()


## One thing you can say. warm: it stands on the solid bar, the one that moves
## things on; spent: greyed, and saying why; tag: a word at the right.
func _choice_line(label: String, hint: String, tag: String, warm: bool, spent: bool, run: Callable) -> Side.Row:
	var b: Side.Row = Side.line(_field, _choices, 78.0 if hint != "" else 58.0, warm, null, label, hint, tag)
	if spent:
		b.disabled = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_ARROW
		(b.get_child(0) as Control).modulate.a = 0.55
	if run.is_valid():
		b.pressed.connect(func() -> void:
			if _busy:
				return
			Rumble.tap(8)
			run.call())
	return b


## The first live choice takes the keys, if it is still there once laid out.
func _grab_first() -> void:
	for c: Node in _choices.get_children():
		if c is Button and not (c as Button).disabled and (c as Button).is_visible_in_tree():
			(c as Button).grab_focus()
			return


## A press where there is nothing to press: the words land at once.
func _tapped(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and _line.typing:
		_line.finish()


## Back pressed (already marked handled). Each scene says what it does.
func _back() -> void:
	close()


func close() -> void:
	if Motion.closing(self):
		return
	closed.emit()
	Motion.dismiss(self)


func _gui_input(event: InputEvent) -> void:
	_tapped(event)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fish_back"):
		get_viewport().set_input_as_handled()
		_back()
	elif event.is_action_pressed("ui_accept") and _line.typing:
		get_viewport().set_input_as_handled()
		_line.finish()
