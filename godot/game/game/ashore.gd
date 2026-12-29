class_name Ashore
extends Control
## GOING ASHORE AT THE MAINLAND (docking): not a town screen but a picker over
## the sea. Six buildings, large, straight on the softened water with no panel
## and no boxes (Kong, 2026-12-28); a press goes in.

signal closed
signal chose(door: String)

const Page = preload("res://game/charter_cards.gd")
## [key, name, a few words, art]
const ROWS: Array = [
	[
		["tavern", "The Tavern", "Your crew and the room's talk", "sea/tavern.png"],
		["market", "The Market", "Sell the hold at full price", "sea/market.png"],
		["tackle", "Tackle Shop", "Rods, hooks, reels and bait", "sea/tackle.png"],
	], [
		["parlor", "The Parlor", "Trivia for doubloons", "sea/parlor.png"],
		["den", "The Den", "Blackjack, slots and the wheel", "sea/den.png"],
		["chart_room", "The Chart Room", "Four puzzles to crack", "sea/charting.png"],
	],
]


func _ready() -> void:
	var v: VBoxContainer = Page.page(self, true)
	Page.way_out(self, "Stay aboard", close)
	Page.title(v, "Where to?")
	Page.gap(v, 6)
	var i: int = 0
	for r: Array in ROWS:
		var row: HBoxContainer = Page.row(v, 34)
		for d: Array in r:
			var b: Door = Door.new(d)
			b.pressed.connect(_enter.bind(str(d[0])))
			row.add_child(b)
			if i == 0:
				b.grab_focus.call_deferred()
			Motion.stagger(b, i)
			i += 1


func _enter(door: String) -> void:
	if Motion.closing(self):
		return
	Rumble.buzz([0, 16])
	chose.emit(door)
	close()


func close() -> void:
	if Motion.closing(self):
		return
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fish_back"):
		get_viewport().set_input_as_handled()
		close()


## A building to go into: it leans in, and its name stands on a cream slip,
## when it is the one looked at.
class Door:
	extends Button
	var _pic: TextureRect
	var _name: Label
	var _hot: float = 0.0

	func _init(d: Array) -> void:
		set_meta("key", d[0])
		flat = true
		custom_minimum_size = Vector2(390, 340)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		var v: VBoxContainer = VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_theme_constant_override("separation", 0)
		add_child(v)
		_pic = Side.picture(v, Skipper.tex(d[3]), 0.0)
		_pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_name = Side.word(v, d[1], 36, Side.ink(true), true)
		Side.word(v, d[2], 23, Side.ink(true), true, "read")
		Kit.tap(self)

	func _process(delta: float) -> void:
		var k: float = Motion.near(_hot, is_hovered() or has_focus(), delta)
		if is_equal_approx(k, _hot):
			return
		_hot = k
		_pic.pivot_offset = Vector2(_pic.size.x / 2.0, _pic.size.y)
		_pic.scale = Vector2.ONE * (1.0 + 0.07 * _hot)
		_name.add_theme_color_override("font_color", Side.ink(true).lerp(Side.ink(false), _hot))
		_name.add_theme_color_override("font_outline_color", Color(Side.OUTLINE, 1.0 - _hot))
		queue_redraw()

	func _draw() -> void:
		if _hot <= 0.01:
			return
		var w: float = _name.get_theme_font("font").get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x / 2.0 + 24.0
		var c: float = size.x / 2.0
		var y: float = _name.position.y
		var b: float = y + _name.size.y
		Side.slip(self, PackedVector2Array([Vector2(c - w, y + 2), Vector2(c + w - 4, y - 1), Vector2(c + w, b - 3), Vector2(c - w + 5, b)]), Color(Side.paper(false), _hot))
