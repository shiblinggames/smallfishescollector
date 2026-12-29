class_name WellPaint
extends MeshInstance2D
## THE WATER OF A PORTAL (Kong, 2026-12-28: redone in the style of the new
## whirlpools; fx/well.gdshader): a calm turning well the colour of where it
## leads. On the chart (the Home Portal, the Ways Home) it is this node, which
## turns faster and brighter as the boat sits in it; on the Where to? menu it
## is a picture (on_picture).

## The painting's half-width, in radii.
const SPAN: float = 1.25
const SHADER: Shader = preload("res://game/fx/well.gdshader")

var radius: float = 230.0
## A passage has hold of it (PortalRide): how hard it spins, 0 to 1.
var rush: float = 0.0
## Nobody else turns it each frame, so it turns itself.
var alone: bool = false
var _mat: ShaderMaterial
var _turn: float = randf()
var _g: float = 0.0

static var _flat: ImageTexture


func _init(r: float, sea: Color, glow: Color, live: bool = true) -> void:
	radius = r
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * r * SPAN * 2.0
	mesh = quad
	texture = flat()
	_mat = _made(sea, glow, live)
	material = _mat


func tint(glow: Color, live: bool) -> void:
	_mat.set_shader_parameter("u_glow", glow)
	_mat.set_shader_parameter("u_live", 1.0 if live else 0.0)


func _process(delta: float) -> void:
	if alone:
		turn(delta, true)


## Each frame, while it can take you anywhere.
func turn(delta: float, gather: bool) -> void:
	_g = move_toward(_g, 1.0 if gather else 0.0, delta * 1.6)
	_turn = fposmod(_turn + delta * (0.035 + 0.09 * _g + 1.1 * rush), 1.0)
	_mat.set_shader_parameter("u_turn", _turn)
	_mat.set_shader_parameter("u_rouse", maxf(_g, rush))


## A blank as wide and tall as a well looks from the boat, to paint one on.
static func flat() -> ImageTexture:
	if _flat == null:
		var im: Image = Image.create(100, int(100.0 * Chart.GROUND), false, Image.FORMAT_RGBA8)
		im.fill(Color.WHITE)
		_flat = ImageTexture.create_from_image(im)
	return _flat


static func on_picture(p: CanvasItem, glow: Color, live: bool) -> void:
	var m: ShaderMaterial = _made(Color("#16414b"), glow, live)
	m.set_shader_parameter("u_drift", 0.03 if live else 0.0)
	p.material = m


static func _made(sea: Color, glow: Color, live: bool) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("u_sea", sea)
	m.set_shader_parameter("u_glow", glow)
	m.set_shader_parameter("u_live", 1.0 if live else 0.0)
	return m
