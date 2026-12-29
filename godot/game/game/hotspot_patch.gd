class_name HotspotPatch
extends Node2D
## A HOTSPOT ON THE WATER, painted as the sea is (Kong, 2026-12-29: the glowing
## pool inside a drawn oval was the last of the old look; fx/hotspot.gdshader).
## Each kind shows what it is: a SHOAL is pale water with fish breaking the top,
## a TRENCH is the bottom stepping down into the dark, FLOTSAM is planks adrift
## on a slick. The higher its tier, the more of it. Lives in the World node, so
## it lies flat on the squashed plane. Fades in when it appears and out when its
## ten minutes are up. The chart's mark (mark) and its picture (View) are here
## too, so a kind looks the same everywhere.

const WOOD: Color = Color(0.56, 0.38, 0.24)
static var _white: ImageTexture

var spot: Dictionary = {}
## A sea of its own under it (the chart's picture; clear on the water).
var sea: Color = Color(0, 0, 0, 0)
var _t: float = 0.0
var _fade: float = 0.0
var _leaving: bool = false
var _adrift: Node2D


func _ready() -> void:
	# (The chart's picture stands where the View puts it.)
	if sea.a <= 0.0:
		position = Vector2(float(spot["x"]), float(spot["y"]))
	if _white == null:
		var im: Image = Image.create(2, 2, false, Image.FORMAT_RGBA8)
		im.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(im)
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = preload("res://game/fx/hotspot.gdshader")
	m.set_shader_parameter("half_px", _half())
	m.set_shader_parameter("radius", float(spot["r"]))
	m.set_shader_parameter("kind", Hotspots.KINDS.find(str(spot["kind"])))
	m.set_shader_parameter("tier", float(spot["tier"]))
	m.set_shader_parameter("col", Color(Hotspots.DEFS[spot["kind"]]["color"]))
	m.set_shader_parameter("sea", sea)
	material = m
	_t = randf() * 10.0
	if spot["kind"] == "flotsam":
		_adrift = Node2D.new()
		_adrift.draw.connect(_draw_adrift)
		add_child(_adrift)


func _half() -> float:
	return float(spot["r"]) * 1.3


func leave() -> void:
	_leaving = true


func _process(delta: float) -> void:
	_t += delta
	_fade = move_toward(_fade, 0.0 if _leaving else 1.0, delta / 1.2)
	if _leaving and _fade <= 0.0:
		queue_free()
		return
	# (Still while nobody can see it.)
	if not Motion.in_view(self, Vector2.ZERO, _half()):
		return
	var m: ShaderMaterial = material
	m.set_shader_parameter("t", _t)
	m.set_shader_parameter("fade", _fade)
	if _adrift != null:
		_adrift.queue_redraw()


func _draw() -> void:
	draw_texture_rect(_white, Rect2(-Vector2.ONE * _half(), Vector2.ONE * _half() * 2.0), false)


## Broken planks, each turning and lifting a little on its own.
func _draw_adrift() -> void:
	var r: float = float(spot["r"])
	# A board is a board on any water; only the chart's picture has larger ones.
	var board: float = r * 0.17 if sea.a > 0.0 else 74.0
	for i: int in 4 + int(spot["tier"]) * 4:
		var h: float = FxSheet._h(i * 3.7 + r)
		var h2: float = FxSheet._h(i * 9.1 + 5.0)
		var at: Vector2 = Vector2.from_angle(i * 2.4 + h) * r * (0.2 + 0.58 * sqrt(h2))
		at += Vector2(sin(_t * 0.31 + i), cos(_t * 0.27 + i * 2.0)) * r * 0.018
		plank(_adrift, at, (h - 0.5) * 2.4 + 0.12 * sin(_t * 0.4 + i), board * lerpf(0.7, 1.4, h2), board * 0.26, _fade)


## One plank: a flat board in two tones with a chipped end, foam along it.
static func plank(on: CanvasItem, at: Vector2, a: float, long: float, wide: float, fade: float = 1.0, foam: bool = true) -> void:
	var x: Vector2 = Vector2.from_angle(a) * long * 0.5
	var y: Vector2 = Vector2.from_angle(a).orthogonal() * wide * 0.5
	if foam:
		FxSheet.stroke(on, at - x * 1.2 + y * 1.25, at + x * 1.2 + y * 1.25, wide * 0.5, Color(0.88, 0.95, 0.94, 0.5 * fade), true)
	on.draw_colored_polygon(PackedVector2Array([at - x - y, at + x - y, at + x * 0.86 + y * 0.1, at + x * 1.04 + y, at - x * 0.95 + y]), Color(WOOD, fade))
	on.draw_colored_polygon(PackedVector2Array([at - x * 0.97 + y * 0.3, at + x * 0.9 + y * 0.3, at + x * 1.04 + y, at - x * 0.95 + y]), Color(WOOD.darkened(0.32), fade))


## ITS MARK ON THE CHART: the same thing in ink, no smaller than can be read.
## `r` is how wide the real one is at this zoom.
static func mark(on: CanvasItem, at: Vector2, r: float, kind: String, tier: int, c: Color, t: float) -> float:
	var s: float = maxf(15.0, r)
	var ink: Color = c.darkened(0.45)
	on.draw_circle(at, s, Color(c.lightened(0.25), 0.55), true, -1.0, true)
	if kind == "trench":
		on.draw_circle(at, s * 0.74, Color(c.darkened(0.15), 0.75), true, -1.0, true)
		on.draw_circle(at + Vector2(0, s * 0.05), s * 0.44, Color(c.darkened(0.6), 0.95), true, -1.0, true)
	FxSheet.brush_ring(on, at, s, maxf(2.6, s * 0.12), ink, 3.0)
	var k: float = clampf(s, 15.0, 30.0)
	if kind == "shoal":
		for i: int in 3:
			_fish(on, at + Vector2([-0.12, 0.26, -0.22][i] + 0.05 * sin(t * 1.4 + i), [-0.42, 0.02, 0.44][i]) * k, k * 0.4, ink)
	elif kind == "flotsam":
		for i: int in 3:
			plank(on, at + Vector2([-0.08, 0.14, -0.1][i], [-0.4, 0.04, 0.44][i]) * k, [0.3, -0.35, 0.12][i], k * 1.0, k * 0.24, 1.0, false)
	return s


static func _fish(on: CanvasItem, at: Vector2, half: float, c: Color) -> void:
	on.draw_colored_polygon(PackedVector2Array([at + Vector2(-half, 0), at + Vector2(-half * 0.3, -half * 0.42), at + Vector2(half * 0.45, -half * 0.12), at + Vector2(half, -half * 0.45), at + Vector2(half, half * 0.45), at + Vector2(half * 0.45, half * 0.12), at + Vector2(-half * 0.3, half * 0.42)]), c)


## ITS PICTURE beside the chart: the very patch, on a brushed piece of sea.
class View:
	extends Control

	func _init(h: Dictionary, wide: float) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(wide, wide * 0.62)
		var p: HotspotPatch = HotspotPatch.new()
		p.spot = h
		p.sea = Color(0.15, 0.4, 0.45)
		p._fade = 1.0
		add_child(p)
		p.position = Vector2(wide * 0.42, wide * 0.31)
		p.scale = Vector2(1.0, Chart.GROUND) * (wide * 0.36 / float(h["r"]))
