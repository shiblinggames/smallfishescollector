class_name HomeBar
extends Control
## THE HOUSE'S ONE BAR (Kong, 2026-12-29: "like a progress bar on how far along
## you are"; game/home_raise.gd). Everything brought fills it, and a load brought
## is seen to go in: it climbs from where it was. What is won at the end of it is
## written out under it (HomeRaise._gives). label: whose it is and how far, over
## it, for under a single good.

var share: float = 0.0
var shown: float = 0.0
var label: String = ""


func _init(now: float, was: float, words: String = "") -> void:
	share = now
	shown = was
	label = words
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	custom_minimum_size = Vector2(560, 62 if words != "" else 26)


func _ready() -> void:
	if not is_equal_approx(shown, share):
		var tw: Tween = create_tween()
		tw.tween_interval(0.15)
		tw.tween_method(_to, shown, share, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _to(x: float) -> void:
	shown = x
	queue_redraw()


func _draw() -> void:
	var y: float = 36.0 if label != "" else 3.0
	var h: float = 18.0
	var w: float = size.x
	if label != "":
		var big: Font = Kit.font("title", 800)
		Side.breath(self, big, Vector2(0, 24), label, 25)
		draw_string(big, Vector2(0, 24), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Side.ink(true))
		var pc: String = "%d%%" % int(floor(shown * 100.0 + 0.001))
		var pw: float = big.get_string_size(pc, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x
		Side.breath(self, big, Vector2(size.x - pw, 24), pc, 27)
		draw_string(big, Vector2(size.x - pw, 24), pc, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Paper.NIGHT_GOLD)
	Side.slip(self, PackedVector2Array([Vector2(0, y + 1), Vector2(w, y), Vector2(w - 2, y + h), Vector2(1, y + h + 1)]), Color(Side.ink(true), 0.2))
	if shown > 0.0:
		var x: float = maxf(6.0, w * shown)
		Side.slip(self, PackedVector2Array([Vector2(0, y + 1), Vector2(x, y), Vector2(x - 2, y + h), Vector2(1, y + h + 1)]), Paper.NIGHT_GOLD)
