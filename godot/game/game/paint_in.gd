class_name PaintIn
extends Node
## A NEW FISH PAINTED INTO THE LOG (Kong, 2026-12-26): the first time its page
## is seen after the catch, colour bleeds into the dark shape it was
## (fx/fish_paint.gdshader). It waits until the card is in view, and the next
## starts a breath after the last. Once each: redrawing the book does not play
## it again. A child of the picture it paints.

const PAINT_S: float = 1.7
const GAP_S: float = 0.22

static var _done: Dictionary = {}
static var _next_at: float = 0.0

var key: String = ""
var _mat: ShaderMaterial
var _started: bool = false


## Paint this fish in, unless it has been. who: whose book; first: when it was
## first caught (a wiped log's fish is new again).
static func on(pic: CanvasItem, who: String, fish: float, first: Variant) -> PaintIn:
	var k: String = "%s|%d|%s" % [who, int(fish), str(first)]
	if _done.has(k):
		return null
	var p: PaintIn = PaintIn.new()
	p.key = k
	p._mat = ShaderMaterial.new()
	p._mat.shader = preload("res://game/fx/fish_paint.gdshader")
	p._mat.set_shader_parameter("seed", fmod(fish * 7.31, 40.0))
	pic.material = p._mat
	pic.add_child(p)
	return p


func _process(_delta: float) -> void:
	if _started or not _in_view():
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if now < _next_at:
		return
	if now - _next_at > 1.0:
		Sound.paint_wash()
	_next_at = now + GAP_S
	_started = true
	_done[key] = true
	set_process(false)
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void: _mat.set_shader_parameter("progress", v), 0.0, 1.0, PAINT_S) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_delay(0.25)
	tw.tween_callback(func() -> void:
		(get_parent() as CanvasItem).material = null
		queue_free())


## Most of it on the screen, and inside whatever scrolls it.
func _in_view() -> bool:
	var pic: Control = get_parent()
	if not pic.is_visible_in_tree() or pic.size.y <= 0.0:
		return false
	var r: Rect2 = pic.get_global_rect()
	var seen: Rect2 = r.intersection(pic.get_viewport_rect())
	var n: Node = pic.get_parent()
	while n != null:
		if n is ScrollContainer:
			seen = seen.intersection((n as ScrollContainer).get_global_rect())
		n = n.get_parent()
	return seen.get_area() >= r.get_area() * 0.6
