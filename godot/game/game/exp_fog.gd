class_name ExpFog
extends Node2D
## THE FOG OVER THE CAMPAIGN'S WATER (Godot over the web's xfog canvas; rules
## in core/explore.gd, lib/seaExploreExp). Unsailed water past the Sea Gate
## lies under a bank of cloud. Each 700 cell wears fog by its distance from
## her (clear inside a cell and a half, soft out to 3.2), so the edge moves
## with the hull rather than a square at a time; fog that has lifted never
## comes back, and a cell wholly clear is remembered (sea_explored_exp).
##
## Drawn as one quad over the grid: a small texture holds each cell's cover,
## sampled smooth, and fx/fog_bank.gdshader heaps painted puffs over it, row
## before row, each as big as the cover under it, lit by the hour.

var sea: Sea
var bits: PackedByteArray = PackedByteArray()
## Cells newly cleared since the last save.
var fresh: Array = []
## Patches lifting for the first time this frame (the charting moment).
signal lifted(cells: Array)
var _alpha: PackedFloat32Array = PackedFloat32Array()
## The cover texture's bytes (one per cell), written cell by cell as the fog
## lifts and handed to the image whole, so a frame of lifting is one upload,
## not a set_pixel per cell.
var _cover: PackedByteArray = PackedByteArray()
var _img: Image
var _tex: ImageTexture
var _quad: ColorRect
var _mat: ShaderMaterial
var _shut: float = 0.0


func _ready() -> void:
	z_index = 30
	var w: int = Explore.xfog_w()
	var h: int = Explore.xfog_h()
	_alpha.resize(w * h)
	_cover.resize(w * h)
	for i: int in w * h:
		_alpha[i] = 0.0 if Explore.xfog_open(bits, i) else 1.0
		_cover[i] = _byte(_alpha[i])
	_img = Image.create_from_data(w, h, false, Image.FORMAT_R8, _cover)
	_tex = ImageTexture.create_from_image(_img)
	var box: Rect2 = Explore.xfog_box()
	_quad = ColorRect.new()
	_quad.position = box.position
	var span: Vector2 = Vector2(w * Explore.XFOG_CELL, h * Explore.XFOG_CELL)
	# (On past the grid's foot: the seam dips south of it.)
	_quad.size = span + Vector2(0.0, 1600.0)
	_quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://game/fx/fog_bank.gdshader")
	_mat.set_shader_parameter("u_cover", _tex)
	_mat.set_shader_parameter("u_span", span)
	_mat.set_shader_parameter("u_from", box.position)
	_shut = 0.0 if North.gate_open else 1.0
	_quad.material = _mat
	add_child(_quad)


static func _byte(a: float) -> int:
	return clampi(int(round(a * 255.0)), 0, 255)


func _upload() -> void:
	_img.set_data(_img.get_width(), _img.get_height(), false, Image.FORMAT_R8, _cover)
	_tex.update(_img)


func _process(delta: float) -> void:
	if sea == null:
		return
	_mat.set_shader_parameter("u_time", Time.get_ticks_msec() / 1000.0)
	_mat.set_shader_parameter("u_dark", float(SeaClock.at(Clock.now_ms())["darkness"]))
	var at: Vector2 = sea._boat.position
	# THE BANK ROUND THE ANCHORAGE: down while she has no crew to sail with,
	# parting when she has. (Caught out there without one, she is let see.)
	var out_there: bool = North.is_north(at) and not North.in_anchorage(at)
	_shut = move_toward(_shut, 0.0 if North.gate_open or out_there else 1.0, delta / 3.0)
	_mat.set_shader_parameter("u_shut", _shut)
	var changed: bool = false
	var now_lifted: Array = []
	if North.is_north(at):
		for ci: Variant in Explore.xfog_near(at):
			var i: int = int(ci)
			var want: float = Explore.xfog_cover(i, at)
			if want < _alpha[i]:
				_alpha[i] = want
				var b: int = _byte(want)
				if b != _cover[i]:
					_cover[i] = b
					changed = true
			if want <= 0.0 and not Explore.xfog_has(bits, i):
				Explore.xfog_set(bits, i)
				fresh.append(i)
				now_lifted.append(i)
	if not now_lifted.is_empty():
		lifted.emit(now_lifted)
	# A FIGHT CLEARS ROUND THE ENEMY TOO (Kong's playthrough, 2026-12-29: a
	# first fight in new water had it half lost in the bank). Only to look at:
	# nothing is charted by it.
	if sea.stage is Dictionary and (sea.stage as Dictionary).has("foe"):
		var foe: Vector2 = sea.stage["foe"]
		if foe.is_finite() and North.is_north(foe):
			for ci: Variant in Explore.xfog_near(foe):
				var j: int = int(ci)
				var thin: float = Explore.xfog_cover(j, foe)
				if thin < _alpha[j]:
					_alpha[j] = thin
					_cover[j] = _byte(thin)
					changed = true
	# Only ever down: lifting is the only way anything here may go. The cover
	# starts at each cell's target (read from the bits in _ready, which Sea sets
	# before adding the fog) and only the loop above lowers it, so there is no
	# fade left for a whole-grid pass to find.
	if changed:
		_upload()


## Is this point hidden under the fog (for marks and prompts)?
func hides(p: Vector2) -> bool:
	if _shut > 0.5 and North.is_north(p) and p.distance_to(North.EXP_ORIGIN) > North.edge_r(p) + 500.0:
		return true
	var i: int = Explore.xfog_index(p.x, p.y)
	return i >= 0 and _alpha[i] > 0.6
