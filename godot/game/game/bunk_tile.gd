class_name BunkTile
extends Button
## ONE BUNK IN THE CREW HALL (game/hall_bunks.gd): the bed, whoever is
## training laid over it as their portrait, a name and ONE line saying what
## there is to do (Kong, 2026-12-28: the old one, with its candle, its z's and
## its greyed beds, was "atrocious and convoluted").
##   EMPTY     "Add crew": press to choose who trains.
##   TRAINING  the time left and a thin bar filling. Nothing to press for.
##   DONE      a gold glow and "Collect".
## The Leviathan bunk keeps a quiet teal glow of its own.

const W: float = 172.0
const H: float = 204.0
const BED: Rect2 = Rect2(6.0, 8.0, 160.0, 138.0)
## Whoever is training: their portrait, centred on the bed, the bed faded behind.
const FACE: Vector2 = Vector2(136.0, 110.0)
const BED_FADED: float = 0.35

var owner_room: HallBunks
var slot: int = 0
var art: Texture2D
var terms: Dictionary = {}
var member: Dictionary = {}

var _t: float = 0.0
var _lift: float = 0.0
var _hover: float = 0.0
var _pics: Control
var _glow: TextureRect
var _bar: Control
var _name: Label
var _sub: Label
var _was_ready: bool = false


func _ready() -> void:
	flat = true
	# A pad can reach a bunk; its ring is CHOSEN on the night paper.
	focus_mode = Control.FOCUS_ALL
	add_theme_stylebox_override("focus", UiTheme.focus_ring(Kit.R_SMALL, Paper.CHOSEN))
	custom_minimum_size = Vector2(W, H)
	_glow = _picture(self, Glow.radial(256, Color.WHITE), Rect2(W / 2.0 - 115.0, -24.0, 230.0, 200.0))
	_glow.stretch_mode = TextureRect.STRETCH_SCALE
	_glow.modulate.a = 0.0
	# The bed and the portrait over it, moved as one.
	_pics = Control.new()
	_pics.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pics.size = Vector2(W, BED.end.y)
	_pics.pivot_offset = Vector2(W / 2.0, BED.end.y)
	add_child(_pics)
	var bed: TextureRect = _picture(_pics, art, BED)
	if not member.is_empty():
		bed.modulate.a = BED_FADED
		_picture(_pics, owner_room.hall._thumb(str(member.get("filename", ""))), Rect2(BED.get_center() - FACE / 2.0, FACE))
	_name = _line(150.0, "body_strong", Paper.ink())
	_sub = _line(172.0, "small", Paper.ink_soft())
	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.position = Vector2(W / 2.0 - 50.0, 196.0)
	_bar.size = Vector2(100, 4)
	_bar.draw.connect(_draw_bar)
	add_child(_bar)
	_was_ready = ready_now()
	_words()
	mouse_entered.connect(func() -> void: _hover = 1.0)
	mouse_exited.connect(func() -> void: _hover = 0.0)
	focus_entered.connect(func() -> void: _hover = 1.0)
	focus_exited.connect(func() -> void: _hover = 0.0)
	pressed.connect(_press)
	Kit.tap(self)


func _picture(on: Control, tex: Texture2D, at: Rect2) -> TextureRect:
	var r: TextureRect = TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.position = at.position
	r.size = at.size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(r)
	return r


func _line(y: float, role: String, col: Color) -> Label:
	var l: Label = Paper.text(self, "", role, col)
	l.position = Vector2(0, y)
	l.size = Vector2(W, 20)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	return l


func leviathan() -> bool:
	return slot == int(Bunks.b()["leviathanSlot"])


func progress() -> float:
	if terms.is_empty():
		return 0.0
	return Bunks.stint_progress(terms["since"], Clock.now_ms(), float(terms["cap"]))


func ready_now() -> bool:
	return not terms.is_empty() and Bunks.stint_done(terms["since"], Clock.now_ms(), float(terms["cap"]))


func _words() -> void:
	if member.is_empty():
		_name.text = "Leviathan bunk" if leviathan() else "Empty"
		_sub.text = "Add crew"
	else:
		_name.text = str(member.get("name", ""))
		if ready_now():
			_sub.text = "Collect"
		else:
			var mins: int = int(ceil(Bunks.ms_until_done(terms["since"], Clock.now_ms(), float(terms["cap"])) / 60000.0))
			_sub.text = "%s left" % (("%dh %dm" % [mins / 60, mins % 60]) if mins >= 60 else "%dm" % mins)
	# What can be pressed is gold; what is only waiting is plain ink.
	_sub.add_theme_color_override("font_color", HallBunks.GOLD if member.is_empty() or ready_now() else Paper.ink_soft(self))
	_bar.visible = not member.is_empty() and not ready_now()
	_bar.queue_redraw()


func _draw_bar() -> void:
	_bar.draw_rect(Rect2(Vector2.ZERO, _bar.size), Color(Paper.NIGHT_INK, 0.16))
	_bar.draw_rect(Rect2(Vector2.ZERO, Vector2(_bar.size.x * clampf(progress(), 0.0, 1.0), _bar.size.y)), Color(Paper.NIGHT_INK, 0.75))


func _press() -> void:
	Rumble.tap(8)
	if member.is_empty():
		owner_room.pick_for(self)
	elif ready_now():
		owner_room.collect(self)


## Just put in: the bed takes the weight and settles.
func tuck_in() -> void:
	_pics.scale = Vector2(1.05, 0.9)
	create_tween().tween_property(_pics, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_t += delta
	var rdy: bool = ready_now()
	# It lifts under the pointer only when a press does something.
	_lift = lerpf(_lift, -4.0 * _hover if member.is_empty() or rdy else 0.0, Motion.hover_k(delta))
	_pics.position.y = _lift
	if rdy:
		_glow.modulate = Color(HallBunks.GOLD, 0.34 + 0.16 * Motion.pulse(_t))
	elif leviathan():
		_glow.modulate = Color(HallBunks.LEVIATHAN, 0.24)
	if rdy != _was_ready:
		_was_ready = rdy
		if rdy:
			Sound.bell()
	if int(_t * 2.0) != int((_t - delta) * 2.0):
		_words()
