class_name Avatar
extends Control
## A ROUND PORTRAIT (Godot port of components/CharacterAvatar.tsx): the
## character's rest sprite and hat, cropped to a circle on a tinted ground
## inside a ring, framed the way the web frames it (the sprite at 317% of the
## circle, its focal point 63% across and 65% down).
##
## face: { characterColor, hat, bg, ring, mirrored }, as the regulars carry it.

var face: Dictionary = {}
var px: float = 58.0


func _ready() -> void:
	custom_minimum_size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r: int = int(px / 2.0)
	var mask: Panel = Panel.new()
	var ground: StyleBoxFlat = StyleBoxFlat.new()
	ground.bg_color = Kit.a(Color(str(face.get("bg", "#1a1408"))), 0.92)
	ground.set_corner_radius_all(r)
	ground.anti_aliasing = true
	mask.add_theme_stylebox_override("panel", ground)
	mask.size = Vector2(px, px)
	mask.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mask)

	# Mirrored as a whole, sprite and hat together, about the circle's middle.
	var turn: Control = Control.new()
	turn.size = Vector2(px, px)
	turn.pivot_offset = Vector2(px, px) / 2.0
	if face.get("mirrored", false):
		turn.scale = Vector2(-1.0, 1.0)
	turn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.add_child(turn)

	var body: Texture2D = Skipper.body_tex(face.get("characterColor", "default"), "rest", face.get("hat"))
	if body == null:
		return
	# (A tall hat is framed a little wider and higher, so it is not cut off.)
	var tall: bool = Skipper._find("hats", face.get("hat")).get("bare") == true
	var iw: float = px * (2.85 if tall else 3.17)
	var ih: float = iw * float(body.get_height()) / float(body.get_width())
	var inner: Control = Control.new()
	inner.size = Vector2(iw, ih)
	inner.position = Vector2(px / 2.0 - (0.645 if tall else 0.63) * iw, px / 2.0 - (0.62 if tall else 0.65) * ih)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turn.add_child(inner)
	var b: TextureRect = TextureRect.new()
	b.texture = body
	b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	b.size = inner.size
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(b)
	var hat: Dictionary = Skipper._find("hats", face.get("hat"))
	if not hat.is_empty():
		var ht: Texture2D = Skipper.tex(hat["restImageUrl"])
		if ht != null:
			var hp: Dictionary = hat["positions"]["rest"]
			var hw: float = iw * float(hp["width"]) / 100.0
			var h: TextureRect = TextureRect.new()
			h.texture = ht
			h.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			h.size = Vector2(hw, hw * float(ht.get_height()) / float(ht.get_width()))
			h.position = Vector2(iw * float(hp["left"]) / 100.0, ih * float(hp["top"]) / 100.0)
			h.pivot_offset = h.size / 2.0
			h.rotation_degrees = float(hp["rotate"])
			h.mouse_filter = Control.MOUSE_FILTER_IGNORE
			inner.add_child(h)

	var ring: Panel = Panel.new()
	var rs: StyleBoxFlat = StyleBoxFlat.new()
	rs.bg_color = Color(0, 0, 0, 0)
	rs.border_color = Color(str(face.get("ring", "#c8a060")))
	rs.set_border_width_all(2)
	rs.set_corner_radius_all(r)
	rs.anti_aliasing = true
	ring.add_theme_stylebox_override("panel", rs)
	ring.size = Vector2(px, px)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ring)


## The captain, head and shoulders and hat, with no circle and no frame: for a
## menu with no panel (game/side_menu.gd). `wide_px` wide, cut level at the
## chest, so it stands on something: a tile's name, or a table.
const BUST: Rect2 = Rect2(402, 400, 336, 222)
const BUST_TALL: Rect2 = Rect2(380, 368, 384, 253.7)

static func bust(f: Dictionary, wide_px: float) -> Control:
	var from: Rect2 = BUST_TALL if Skipper._find("hats", f.get("hat")).get("bare") == true else BUST
	var k: float = wide_px / from.size.x
	var c: Control = Control.new()
	c.custom_minimum_size = from.size * k
	c.size = c.custom_minimum_size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cut: Control = Control.new()
	cut.size = c.size
	cut.clip_contents = true
	cut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if f.get("mirrored", false):
		cut.pivot_offset = cut.size / 2.0
		cut.scale.x = -1.0
	c.add_child(cut)
	var sheet: Texture2D = Skipper.body_tex(f.get("characterColor", "default"), "rest", f.get("hat"))
	var whole: Vector2 = sheet.get_size()
	var body: TextureRect = Side.picture(cut, sheet, 0.0)
	body.stretch_mode = TextureRect.STRETCH_SCALE
	body.position = -from.position * k
	body.size = whole * k
	var hat: Dictionary = Skipper._find("hats", f.get("hat"))
	var ht: Texture2D = Skipper.tex(hat.get("restImageUrl"))
	if ht != null:
		var hp: Dictionary = hat["positions"]["rest"]
		var hw: float = whole.x * float(hp["width"]) / 100.0
		var h: TextureRect = Side.picture(body, ht, 0.0)
		h.stretch_mode = TextureRect.STRETCH_SCALE
		h.size = Vector2(hw, hw * ht.get_height() / ht.get_width()) * k
		h.position = whole * Vector2(float(hp["left"]), float(hp["top"])) / 100.0 * k
		h.pivot_offset = h.size / 2.0
		h.rotation_degrees = float(hp["rotate"])
	return c


## A portrait as a texture (a fight's plates, the muster's seats): a 128 px
## SubViewport under `parent`, drawn on the fight's dark ground with no ring.
## The portrait is static and its art loads synchronously in _ready, so the
## viewport renders once and then holds the image (UPDATE_ONCE), rather than
## re-rendering every frame. Callers cache the texture by face or seat.
static func texture_of(face: Dictionary, parent: Node) -> Texture2D:
	var sv: SubViewport = SubViewport.new()
	sv.size = Vector2i(128, 128)
	sv.transparent_bg = true
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	var av: Avatar = Avatar.new()
	av.px = 128.0
	av.face = face.merged({ "bg": "#2a1f17", "ring": "#00000000" })
	sv.add_child(av)
	parent.add_child(sv)
	return sv.get_texture()
