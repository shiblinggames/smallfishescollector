class_name ForgeWeb
extends Control
## THE FORGE'S GUIDE, ON THE ANVIL ITSELF (Kong, 2026-12-29: the web had "a
## sort of guide" when combining; make it "better and clearer and more
## satisfying/intuitive since we have an engine now"). Set one item down and
## threads of fire run out from it to everything it can become (ForgeBench
## stands those beside the anvil as Leads). A thread burns when you hold the
## other part and lies cold when you do not, so you know when a guess is worth
## it. When two take, a thread from each runs into what they make.

const EMBER: Color = Color(1.0, 0.56, 0.2)
const ABYSS: Color = Color(0.62, 0.42, 1.0)
const COLD: Color = Color(0.45, 0.58, 0.66)

## Each: { from: Vector2, to: Control, col, heat, wait }
var _links: Array = []
var _key: String = ""
var _t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add: CanvasItemMaterial = CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add


## The threads to show. The same key again keeps them grown.
func show_links(key: String, links: Array) -> void:
	_links = links
	if key != _key:
		_t = 0.0
	_key = key


func _process(delta: float) -> void:
	_t += delta
	if not _links.is_empty() or _t < 0.2:
		queue_redraw()


static func _bez(a: Vector2, b: Vector2, c: Vector2, d: Vector2, t: float) -> Vector2:
	return a.bezier_interpolate(b, c, d, t)


func _draw() -> void:
	var calm: bool = GameSettings.calm()
	for i: int in _links.size():
		var l: Dictionary = _links[i]
		if not is_instance_valid(l["to"]) or not (l["to"] as Control).is_inside_tree():
			continue
		var to: Control = l["to"]
		var heat: float = float(l["heat"]) + (0.5 if to.get_meta("lit", false) else 0.0)
		var a: Vector2 = l["from"]
		var d: Vector2 = to.global_position + Vector2(8.0 if not l.get("mid", false) else to.size.x * 0.5, to.size.y * 0.5) - global_position
		if to.size.y < 2.0:
			continue
		var b: Vector2 = a + Vector2(130, -170 + 26.0 * i)
		var c: Vector2 = d - Vector2(230, 10)
		var grown: float = 1.0 - pow(1.0 - clampf((_t - float(l.get("wait", 0.0))) / 0.38, 0.0, 1.0), 3.0)
		if grown <= 0.01:
			continue
		var pts: PackedVector2Array = PackedVector2Array()
		var fat: PackedFloat32Array = PackedFloat32Array()
		var thin: PackedFloat32Array = PackedFloat32Array()
		for k: int in 29:
			var u: float = k / 28.0 * grown
			var wob: float = 0.0 if calm else sin(_t * 2.1 + u * 9.0 + i * 1.7) * 4.0 * sin(u * PI) * heat
			pts.append(_bez(a, b, c, d, u) + Vector2(0, wob))
			var w: float = 0.35 + 0.65 * sin(clampf(u * 0.86 + 0.1, 0.0, 1.0) * PI)
			fat.append((10.0 + 16.0 * heat) * w)
			thin.append((2.0 + 3.5 * heat) * w)
		var col: Color = l["col"]
		FxSheet.ribbon(self, pts, fat, Color(col, 0.10 + 0.20 * heat))
		FxSheet.ribbon(self, pts, thin, Color(col.lightened(0.35 * heat), 0.22 + 0.68 * heat))
		# The lit end, while it runs; then embers along a thread that burns.
		if grown < 0.99:
			_ember(pts[28], 46.0, col, 1.0)
		elif heat > 0.4 and not calm:
			for k: int in 2:
				var u: float = fposmod(_t * 0.42 + k * 0.5 + i * 0.23, 1.0)
				_ember(_bez(a, b, c, d, u), 20.0, col, sin(u * PI))


func _ember(at: Vector2, r: float, col: Color, a: float) -> void:
	draw_texture_rect(FxSheet.glow(), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(col.lightened(0.4), a))


# ── One thing it can become ──────────────────────────────────────────────────

## A thing an item can become, beside the anvil: its picture and the other part;
## or, not found yet, a burning mark (you hold what it needs) or a cold one.
class Lead:
	extends Button
	signal pointed(on: bool)

	const HIGH: float = 104.0
	var dot: Control
	var known: bool = false
	var hot: bool = false
	var col: Color = EMBER
	var _t: float = randf() * 9.0

	func _init(tex: Texture2D, shine: String, name: String, sub: String, is_hot: bool, c: Color, press: Callable, wide: float) -> void:
		known = tex != null
		hot = is_hot
		col = c if hot else COLD
		flat = true
		custom_minimum_size = Vector2(0, HIGH)
		for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		var h: HBoxContainer = HBoxContainer.new()
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.add_theme_constant_override("separation", 20)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(h)
		dot = Control.new()
		dot.custom_minimum_size = Vector2(HIGH, HIGH)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(dot)
		if known:
			var p: TextureRect = Side.picture(dot, tex, 0.0)
			p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			Side.shine(p, shine)
			if not hot:
				p.self_modulate = Color(0.62, 0.68, 0.74, 0.8)
		else:
			var g: Control = Control.new()
			g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			g.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var add: CanvasItemMaterial = CanvasItemMaterial.new()
			add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			g.material = add
			g.draw.connect(_mark.bind(g))
			dot.add_child(g)
			var q: Label = Side.word(dot, "?", 54, col.lightened(0.55), true)
			q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			q.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var v: VBoxContainer = VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 0)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		var n: Label = Side.fit(Side.word(v, name, 31, Side.ink(true), true), wide - HIGH - 30.0, 31, 22)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var s: Label = null if sub == "" else Side.word(v, sub, 22, Side.ink(true) if hot else Side.soft(true), true, "read", true)
		if s != null:
			s.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		if press.is_valid():
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			pressed.connect(press)
		else:
			focus_mode = Control.FOCUS_NONE
		for sg: Signal in [mouse_entered, focus_entered]:
			sg.connect(_point.bind(true))
		for sg: Signal in [mouse_exited, focus_exited]:
			sg.connect(_point.bind(false))

	func _point(on: bool) -> void:
		dot.set_meta("lit", on)
		dot.pivot_offset = dot.size / 2.0
		Motion.ease_pop(dot.create_tween(), dot, "scale", Vector2.ONE * (1.12 if on else 1.0), 0.18)
		pointed.emit(on)

	func _process(delta: float) -> void:
		if not known:
			_t += delta
			(dot.get_child(0) as Control).queue_redraw()

	## The mark of a recipe not found: a ring that turns and breathes if it can
	## be found with what you hold.
	func _mark(g: Control) -> void:
		var c: Vector2 = g.size / 2.0
		var b: float = 0.5 + 0.5 * sin(_t * 2.6) if hot else 0.0
		var r: float = 74.0 + 10.0 * b
		g.draw_texture_rect(FxSheet.glow(), Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(col, 0.5 + 0.2 * b if hot else 0.12))
		FxSheet.brush_ring(g, c, 41.0, 8.0 if hot else 4.0, Color(col.lightened(0.2), 0.9 if hot else 0.45), 5.0, _t * 0.5 if hot else 0.0)
