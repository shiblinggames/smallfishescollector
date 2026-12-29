class_name HomeBar
extends Control
## THE HOUSE'S ONE BAR (Kong, 2026-12-29: "like a progress bar on how far along
## you are ... and what benefits are next"; game/home_raise.gd). Everything
## brought fills it, and each benefit stands on it where it opens: its picture
## over the bar, its name under. What is open is bright, what comes next is
## gold, the rest wait dim. A load brought is seen to go in: the bar climbs from
## where it was. Press a benefit to read it. `plain` is the bar alone, for
## under a single good.

signal picked(id: String)

const INSET: float = 96.0
const PIC: float = 66.0

var share: float = 0.0
var shown: float = 0.0
var each: Array = []   # [perk id, name, at, picture]
var plain: bool = false
var label: String = ""
var _marks: Array = []


func _init(now: float, was: float, marks: Array, only_bar: bool = false, words: String = "", room_for: float = 980.0) -> void:
	share = now
	shown = was
	each = marks
	plain = only_bar
	label = words
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	custom_minimum_size = Vector2(560, 62) if plain else Vector2(minf(980.0, room_for), 172)


func _ready() -> void:
	if not plain:
		for o: Array in each:
			var m: Mark = Mark.new(self, o)
			add_child(m)
			_marks.append(m)
	if not is_equal_approx(shown, share):
		var tw: Tween = create_tween()
		tw.tween_interval(0.15)
		tw.tween_method(_to, shown, share, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _to(x: float) -> void:
	var was: float = shown
	shown = x
	queue_redraw()
	for m: Mark in _marks:
		if was < m.at and x >= m.at - 0.0001:
			m.pivot_offset = m.size / 2.0
			var tw: Tween = m.create_tween()
			tw.tween_property(m, "scale", Vector2.ONE * 1.18, 0.12)
			tw.tween_property(m, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		m.queue_redraw()


func track() -> Vector2:
	return Vector2(0.0, size.x) if plain else Vector2(20.0, size.x - INSET)


func bar_y() -> float:
	return 36.0 if plain else 82.0


## The benefit the bar is on its way to.
func next_at() -> float:
	for o: Array in each:
		if shown < float(o[2]) - 0.0001:
			return float(o[2])
	return 2.0


func _draw() -> void:
	var t: Vector2 = track()
	var y: float = bar_y()
	var h: float = 18.0 if plain else 24.0
	var w: float = t.y - t.x
	if plain:
		var big: Font = Kit.font("title", 800)
		Side.breath(self, big, Vector2(0, 24), label, 25)
		draw_string(big, Vector2(0, 24), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Side.ink(true))
		var pc: String = "%d%%" % int(floor(shown * 100.0 + 0.001))
		var pw: float = big.get_string_size(pc, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x
		Side.breath(self, big, Vector2(size.x - pw, 24), pc, 27)
		draw_string(big, Vector2(size.x - pw, 24), pc, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Paper.NIGHT_GOLD)
	Side.slip(self, PackedVector2Array([Vector2(t.x, y + 1), Vector2(t.y, y), Vector2(t.y - 2, y + h), Vector2(t.x + 1, y + h + 1)]), Color(Side.ink(true), 0.2))
	if shown > 0.0:
		var x: float = t.x + maxf(6.0, w * shown)
		Side.slip(self, PackedVector2Array([Vector2(t.x, y + 1), Vector2(x, y), Vector2(x - 2, y + h), Vector2(t.x + 1, y + h + 1)]), Paper.NIGHT_GOLD)
	if not plain:
		for o: Array in each:
			var x2: float = t.x + w * float(o[2])
			draw_line(Vector2(x2, y - 5.0), Vector2(x2, y + h + 6.0), Color(Side.ink(true), 0.9 if shown >= float(o[2]) - 0.0001 else 0.55), 3.0)


## One benefit on the bar.
class Mark:
	extends Button
	var bar: HomeBar
	var at: float
	var pic: Texture2D
	var title: String

	func _init(b: HomeBar, o: Array) -> void:
		bar = b
		at = float(o[2])
		pic = o[3]
		title = str(o[1])
		flat = true
		for k: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(k, StyleBoxEmpty.new())
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		size = Vector2(minf(196.0, (bar.custom_minimum_size.x - HomeBar.INSET - 20.0) / 4.0 + 6.0), 172)
		pressed.connect(func() -> void: bar.picked.emit(str(o[0])))
		for s: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
			s.connect(queue_redraw)

	func _ready() -> void:
		bar.resized.connect(_stand)
		_stand()

	func _stand() -> void:
		var t: Vector2 = bar.track()
		position = Vector2(t.x + (t.y - t.x) * at - size.x / 2.0, 0)

	func _draw() -> void:
		var open: bool = bar.shown >= at - 0.0001
		var next: bool = is_equal_approx(bar.next_at(), at)
		var near: bool = is_hovered() or has_focus()
		var a: float = 1.0 if open or near else (0.85 if next else 0.45)
		if pic != null:
			var s: Vector2 = pic.get_size()
			var k: float = minf(HomeBar.PIC / s.y, 104.0 / s.x) * (1.08 if near else 1.0)
			draw_texture_rect(pic, Rect2(Vector2(size.x / 2.0 - s.x * k / 2.0, 72.0 - s.y * k), s * k), false, Color(1, 1, 1, a))
		var f: Font = Kit.font("title", 800)
		var px: int = 23
		var lines: Array = [title]
		if f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x - 8.0:
			# In two, as evenly as it goes.
			var words: PackedStringArray = title.split(" ")
			var best: float = 1.0e9
			for i: int in range(1, words.size()):
				var one: String = " ".join(words.slice(0, i))
				var two: String = " ".join(words.slice(i))
				var wide: float = maxf(f.get_string_size(one, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, f.get_string_size(two, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
				if wide < best:
					best = wide
					lines = [one, two]
		var col: Color = SideMenu.GOOD if open else (Paper.NIGHT_GOLD if next else Color(Side.ink(true), 0.8))
		var y: float = 138.0
		for l: String in lines:
			var w: float = f.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			Side.breath(self, f, Vector2((size.x - w) / 2.0, y), l, px)
			draw_string(f, Vector2((size.x - w) / 2.0, y), l, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
			y += 25.0
