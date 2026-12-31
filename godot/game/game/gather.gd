class_name Gather
extends Control
## HOLD TO GATHER (Kong, 2026-12-31: "a hold to collect similar to the fishing
## dial but you just hold for a while to collect the materials", "until it's
## depleted"). Off an isle with timber on it the button is held: a ring over the
## boat runs down as the logs come aboard one by one. Let go and what is left
## stays there. The rules are told once, at the end (Explore.gather). Nothing to
## time and nothing to miss.

const R: float = 62.0

var sea: Sea
var isle: Dictionary = {}
## What the isle had as this hold began, and what has come aboard since.
var stock: int = 0
var got: int = 0
var ended: bool = false

var _t: float = 0.0
var _pop: float = 0.0
var _n: Label
var _pic: Texture2D


## Begin, if the button is still down (a tap says what to do instead).
static func start(o: Sea, isle_: Dictionary) -> Gather:
	var left: int = int(HomeWorks.isle_left(o.session.store, o.session.uid, isle_))
	if left <= 0 or running(o) != null:
		return null
	if not o._hud.reach_held():
		o._hud.toast("Hold it down to gather the timber.")
		return null
	var g: Gather = Gather.new()
	g.name = "Gather"
	g.sea = o
	g.isle = isle_
	g.stock = left
	o._hud.add_child(g)
	return g


static func running(o: Sea) -> Gather:
	return o._hud.get_node_or_null("Gather") as Gather


## Seconds for each log: a big pile comes in quicker, so none takes long.
static func pace(n: int) -> float:
	return (2.5 + 0.3 * n) / maxf(1.0, n)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic = Skipper.tex("goods_timber.png")
	_n = Side.word(self, str(stock), 30, Side.ink(true), true)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)


func _at() -> Vector2:
	return sea._boat.get_global_transform_with_canvas().origin + Vector2(0, -150)


func _process(delta: float) -> void:
	_pop = maxf(0.0, _pop - delta * 4.0)
	queue_redraw()
	_n.reset_size()
	_n.position = _at() + Vector2(-_n.size.x / 2.0, 12)
	if ended:
		return
	var near: bool = Explore.isle_near(sea._boat.position.x, sea._boat.position.y).get("id") == isle["id"]
	if not sea._hud.reach_held() or not near or sea._hud.busy() or sea.stage != null:
		end()
		return
	_t += delta
	while _t >= pace(stock) and got < stock:
		_t -= pace(stock)
		got += 1
		_pop = 1.0
		_n.text = str(stock - got)
		Sound.clunk()
		Rumble.tap(10)
		_log()
	if got >= stock:
		end()


## One log over the water, from the isle into the boat.
func _log() -> void:
	var p: TextureRect = Side.picture(self, _pic, 38.0, 46.0)
	var from: Vector2 = sea._world.get_global_transform_with_canvas() * Vector2(float(isle["x"]), float(isle["y"]))
	p.size = Vector2(46, 38)
	p.position = from
	var tw: Tween = p.create_tween()
	tw.tween_method(func(k: float) -> void:
		var to: Vector2 = sea._boat.get_global_transform_with_canvas().origin
		p.position = from.lerp(to, k) + Vector2(-23, -19 - sin(k * PI) * 70.0)
		p.modulate.a = minf(1.0, (1.0 - k) * 5.0), 0.0, 1.0, 0.45)
	tw.tween_callback(p.queue_free)


func end() -> void:
	if ended:
		return
	ended = true
	if got > 0:
		await sea._flush_position()
		var r: Variant = await sea.session.act("gatherTimber", [isle["id"], float(got)])
		sea.session.persist()
		if r is Dictionary and (r as Dictionary).get("ok", false):
			Fx.rise(sea._hud, "+%d timber" % int(r["timber"]), _at() + Vector2(0, -40), Paper.NIGHT_GOLD, 30)
			if Js.num(r["left"]) <= 0.0:
				Sound.chest(false)
				sea._hud.toast("That's all of it. More washes up %s." % SeaClock.next_month(Clock.now_ms()), "good")
		else:
			sea._hud.toast(str(Js.obj(r).get("error", "The sea took that one. Try again.")))
		sea._hud.refresh()
	if not is_inside_tree():
		return
	name = "GatherDone"
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	tw.tween_callback(queue_free)


func _draw() -> void:
	var c: Vector2 = _at()
	draw_circle(c, R + 7.0, Color(0.02, 0.07, 0.09, 0.62), true, -1.0, true)
	draw_arc(c, R, 0.0, TAU, 64, Color(Side.ink(true), 0.18), 7.0, true)
	var part: float = clampf(1.0 - (got + (_t / pace(stock) if not ended else 0.0)) / float(maxi(1, stock)), 0.0, 1.0)
	if part > 0.0:
		draw_arc(c, R, -PI / 2.0, -PI / 2.0 + TAU * part, 64, Side.ink(true), 7.0, true)
	if _pic != null:
		var s: Vector2 = _pic.get_size() * ((58.0 + 8.0 * _pop) / maxf(_pic.get_width(), _pic.get_height()))
		draw_texture_rect(_pic, Rect2(c + Vector2(0, -16) - s / 2.0, s), false)
