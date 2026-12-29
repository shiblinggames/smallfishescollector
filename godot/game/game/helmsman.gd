class_name Helmsman
extends Node2D
## THE CAPTAIN ABOARD THEIR SHIP (Kong, 2026-12-29: "so it doesn't look like
## you're just sailing an empty ship"): head and shoulders at the stern, in
## their own color and hat, behind the near rail. A child of the ship's own
## picture (HullRig._hull), so it rolls, turns and rides with her; its space is
## that picture's pixels. One place for each of a ship's three pictures: every
## ship skin is painted on the same Man-o-War.

## How wide the captain is, in the sea's units: as big as on the fishing boat,
## so they never shrink by changing ships, and a little bigger on a big one,
## whose fights are seen from further off.
const WIDE: Dictionary = { "sloop": 76.0, "schooner": 80.0, "brigantine": 84.0, "galleon": 90.0, "man-o-war": 98.0 }
## Where they stand (the middle), then the near rail's top edge in three points,
## all as shares of the picture.
const PLACE: Dictionary = {
	"sloop": { "side": [0.24, 0.05, 0.76, 0.16, 0.785, 0.4, 0.815], "near": [0.22, 0.02, 0.55, 0.2, 0.68, 0.5, 0.7], "far": [0.29, 0.02, 0.755, 0.34, 0.83, 0.6, 0.79] },
	"schooner": { "side": [0.17, 0.02, 0.66, 0.19, 0.725, 0.33, 0.655], "near": [0.18, 0.045, 0.505, 0.19, 0.585, 0.33, 0.55], "far": [0.23, 0.03, 0.72, 0.2, 0.78, 0.45, 0.725] },
	"brigantine": { "side": [0.16, 0.02, 0.425, 0.155, 0.468, 0.275, 0.447], "near": [0.17, 0.04, 0.36, 0.125, 0.41, 0.27, 0.41], "far": [0.19, 0.025, 0.595, 0.2, 0.645, 0.33, 0.62] },
	"galleon": { "side": [0.145, 0.03, 0.41, 0.15, 0.455, 0.24, 0.475], "near": [0.14, 0.035, 0.4, 0.14, 0.43, 0.25, 0.425], "far": [0.2, 0.05, 0.515, 0.2, 0.555, 0.35, 0.545] },
	"man-o-war": { "side": [0.125, 0.02, 0.565, 0.135, 0.625, 0.19, 0.62], "near": [0.13, 0.04, 0.555, 0.12, 0.59, 0.17, 0.59], "far": [0.18, 0.03, 0.635, 0.25, 0.645, 0.37, 0.67] },
}
## How much of them stands above the rail.
const SHOWN: float = 0.86


## Put the captain of `look` (Skipper.look_of) at the stern of `ship`, in the
## picture `pic` pixels big; `units` is the sea's units to one of its pixels.
func stand(look: Dictionary, ship: String, view: String, pic: Vector2, units: float) -> void:
	for n: Node in get_children():
		n.queue_free()
	if look.is_empty() or look.get("empty") == true:
		return
	var p: Array = PLACE[ship][view]
	var sheet: Texture2D = Skipper.tex(Skipper._sheet_stem(str(Js.nz(look.get("color"), "default"))) % "rest")
	if sheet == null:
		return
	var bust: Rect2 = Avatar.BUST
	var k: float = float(WIDE[ship]) / units / bust.size.x
	var u: float = float(p[0])
	var rail: float = lerpf(float(p[2]), float(p[4]), (u - float(p[1])) / (float(p[3]) - float(p[1]))) if u < float(p[3]) else lerpf(float(p[4]), float(p[6]), (u - float(p[3])) / (float(p[5]) - float(p[3])))
	# The sheet looks left and her bow is to the right: turned about.
	var foot: Vector2 = Vector2(u * pic.x, rail * pic.y + bust.size.y * k * (1.0 - SHOWN))
	var on_ship: Transform2D = Transform2D(Vector2(-k, 0), Vector2(0, k), foot) * Transform2D(0.0, -Vector2(bust.get_center().x, bust.end.y))
	var body: Sprite2D = Sprite2D.new()
	body.texture = sheet
	body.region_enabled = true
	body.region_rect = bust
	body.centered = false
	_place(body, on_ship * Transform2D(0.0, bust.position), pic, p)
	var hat: Dictionary = Skipper._find("hats", look.get("hat"))
	var ht: Texture2D = Skipper.tex(hat.get("restImageUrl"))
	if ht == null:
		return
	var at: Dictionary = hat["positions"]["rest"]
	var whole: Vector2 = sheet.get_size()
	var hk: float = whole.x * float(at["width"]) / 100.0 / ht.get_width()
	var h: Sprite2D = Sprite2D.new()
	h.texture = ht
	var mid: Vector2 = whole * Vector2(float(at["left"]), float(at["top"])) / 100.0 + ht.get_size() * hk / 2.0
	_place(h, on_ship * Transform2D(deg_to_rad(float(at["rotate"])), Vector2(hk, hk), 0.0, mid), pic, p)


func _place(s: Sprite2D, t: Transform2D, pic: Vector2, p: Array) -> void:
	s.transform = t
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://game/fx/railed.gdshader")
	var g: Transform2D = Transform2D(0.0, Vector2.ONE / pic, 0.0, Vector2.ZERO) * t
	m.set_shader_parameter("to_ship", Basis(Vector3(g.x.x, g.x.y, 0), Vector3(g.y.x, g.y.y, 0), Vector3(g.origin.x, g.origin.y, 1)))
	for k: int in 3:
		m.set_shader_parameter(["a", "b", "c"][k], Vector2(p[1 + k * 2], p[2 + k * 2]))
	s.material = m
	add_child(s)
