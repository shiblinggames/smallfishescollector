extends VBoxContainer
## A NAME ON THE WATER (2026-12-28, no plate): whoever sails has their name under
## the hull, straight on the sea. It keeps one size on the screen however far
## the view is drawn back, so it can always be read. What they are stands under
## it once you are near; a stranger far off keeps even the name to themself, so
## a wide view is sea and not a page of names. A crewmate's name is teal and is
## always up, with what they are doing.

const NAME_PX: int = 27
## World units from the middle of the view: the line under is up inside NEAR,
## a stranger's name fades out between FAR and GONE.
const NEAR: float = 420.0
const FAR: float = 1000.0
const GONE: float = 1350.0

var crew: bool = false
## Dealt with today: fainter.
var faint: bool = false
var _name: Label
var _sub: Label
var _sub_k: float = 0.0


func _init(title: String, sub: String, mate: bool = false) -> void:
	crew = mate
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", -4)
	_name = Side.word(self, title, NAME_PX, Kit.TEAL.lightened(0.35) if mate else Side.ink(true), true)
	_sub = Side.word(self, sub, Side.SEA_LEAST, Side.ink(true), true, "read")
	for l: Label in [_name, _sub]:
		# Not lit by the sun or the lanterns.
		l.light_mask = 0
	_sub_k = 1.0 if mate else 0.0


func say(title: String, sub: String) -> void:
	if _name.text != title or _sub.text != sub:
		_name.text = title
		_sub.text = sub
		reset_size()


## Each frame, from whoever wears it. drop: how far it steps down (world).
func hold(delta: float, lift: Color, drop: float = 0.0) -> void:
	var z: float = 1.0
	var off: float = 0.0
	var cam: Camera2D = get_viewport().get_camera_2d() if is_inside_tree() else null
	if cam != null:
		z = maxf(0.05, cam.zoom.x)
		off = cam.get_screen_center_position().distance_to((get_parent() as Node2D).global_position)
	scale = Vector2.ONE / z
	position = Vector2(-size.x / 2.0 / z, drop)
	var near: bool = crew or off < NEAR
	_sub_k = move_toward(_sub_k, 1.0 if near else 0.0, delta * 5.0)
	_sub.modulate.a = _sub_k * 0.9
	var a: float = 1.0 if crew else 1.0 - smoothstep(FAR, GONE, off)
	modulate = Color(lift, lift.a * a * (0.6 if faint else 1.0))


## How much of the sea it covers (upright world units).
func covers() -> Vector2:
	return size * scale
