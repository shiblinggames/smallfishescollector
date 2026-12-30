class_name SynergyFuse
extends Control
## TWO POWERS BECOMING ONE: played the moment a captain takes a synergy, and
## bigger and darker for a convergence (two synergies fused, the Don's alone).
## Kong, 2026-12-29: "not overdo too many things but just special moments";
## before this the rarest pick of a run made the same small click as any power.
## The halves circle in, meet in a flash, and the new one stands where they
## met with its name. All light and brush strokes; the pictures are their own.
## Click or Space hurries it along.

signal done

var title: String = ""
var pic: Texture2D
## [[name, Texture2D], [name, Texture2D]]
var halves: Array = []
var col: Color = Side.TOGETHER
var grand: bool = false

const MEET: float = 0.72
var _t: float = 0.0
var _skip: bool = false
var _fade: float = 0.0
var _parts: Array = []
var _half: Array = []
var _trail: Array = [[], []]
var _whole: TextureRect
var _words: Array = []
var _light: Node2D
var _ring: float = -1.0
var _out: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_light = Node2D.new()
	var m: CanvasItemMaterial = CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.material = m
	_light.draw.connect(_draw_light)
	add_child(_light)
	for h: Array in halves:
		_half.append(_picture(h[1], 210.0))
	_whole = _picture(pic, 380.0 if grand else 310.0)
	_whole.modulate.a = 0.0
	var y: float = _c().y + (292.0 if grand else 185.0)
	_words = [_word(title, 76 if grand else 60, Side.ink(true), y),
		_word(" + ".join(PackedStringArray(halves.map(func(h: Array) -> String: return str(h[0])))), 28, col.lightened(0.35), y + (94.0 if grand else 78.0))]
	_run()


func _c() -> Vector2:
	return size / 2.0 - Vector2(0, 70)


func _picture(t: Texture2D, s: float) -> TextureRect:
	var r: TextureRect = TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size = Vector2(s, s)
	r.pivot_offset = r.size / 2.0
	r.position = _c() - r.size / 2.0
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


func _word(t: String, px: int, c: Color, y: float) -> Label:
	var l: Label = Side.word(self, t, px, c, true, "read" if px < 40 else "")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(size.x, px * 1.3)
	l.position = Vector2(0, y)
	l.modulate.a = 0.0
	return l


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		_skip = true
		accept_event()


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and (ev as InputEventKey).keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
		_skip = true
		get_viewport().set_input_as_handled()


func _run() -> void:
	Sound.charge()
	await _wait(MEET)
	# They meet.
	for h: TextureRect in _half:
		h.visible = false
	_ring = 0.0
	Sound.seal(true)
	Rumble.buzz([0, 50, 20, 70] if grand else [0, 40])
	if grand:
		Sound.impact(true)
	for k: int in 70 if grand else 36:
		_parts.append({ "p": _c(), "v": Vector2.from_angle(randf() * TAU) * randf_range(240, 900 if grand else 620), "t": 0.0, "life": randf_range(0.5, 1.0), "w": randf_range(5.0, 12.0) })
	var tw: Tween = create_tween().set_parallel()
	_whole.scale = Vector2(1.5, 1.5)
	tw.tween_property(_whole, "modulate:a", 1.0, 0.14)
	tw.tween_property(_whole, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_words[0], "modulate:a", 1.0, 0.2).set_delay(0.12)
	tw.tween_property(_words[1], "modulate:a", 1.0, 0.3).set_delay(0.26)
	await _wait(1.75 if grand else 1.05)
	_out = true
	var out: Tween = create_tween().set_parallel()
	for n: Control in [_whole] + _words:
		out.tween_property(n, "modulate:a", 0.0, 0.3)
	out.tween_property(self, "_fade", 0.0, 0.34)
	await out.finished
	done.emit()
	queue_free()


func _wait(s: float) -> void:
	var left: float = s
	while left > 0.0 and not _skip:
		await get_tree().process_frame
		left -= get_process_delta_time()


func _process(delta: float) -> void:
	_t += delta
	if not _out:
		_fade = minf(1.0, _fade + delta / 0.22)
	if _ring >= 0.0:
		_ring += delta
	else:
		# Circling in, faster as they close.
		var u: float = clampf(_t / MEET, 0.0, 1.0)
		var far: float = 470.0 * (1.0 - u * u * u)
		for k: int in _half.size():
			var a: float = PI * k + PI + 2.6 * u * u
			var at: Vector2 = _c() + Vector2(cos(a) * far, sin(a) * far * 0.55)
			var h: TextureRect = _half[k]
			h.position = at - h.size / 2.0
			h.scale = Vector2.ONE * lerpf(1.0, 0.55, u * u)
			h.modulate.a = smoothstep(0.0, 0.22, u)
			var tr: Array = _trail[k]
			tr.push_front(at)
			if tr.size() > 16:
				tr.pop_back()
	for p: Dictionary in _parts:
		p["t"] = float(p["t"]) + delta
		p["p"] = (p["p"] as Vector2) + (p["v"] as Vector2) * delta
		p["v"] = (p["v"] as Vector2) * maxf(0.0, 1.0 - delta * 2.4)
	_parts = _parts.filter(func(p: Dictionary) -> bool: return float(p["t"]) < float(p["life"]))
	queue_redraw()
	_light.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.008, 0.012, 0.025, (0.95 if grand else 0.86) * _fade))


func _draw_light() -> void:
	var c: Vector2 = _c()
	var g: Texture2D = FxSheet.glow()
	if _ring < 0.0:
		for tr: Array in _trail:
			if tr.size() > 2:
				var w: PackedFloat32Array = PackedFloat32Array()
				for k: int in tr.size():
					w.append(70.0 * (1.0 - float(k) / (tr.size() - 1)))
				FxSheet.ribbon(_light, PackedVector2Array(tr), w, Color(col, 0.5 * _fade))
		return
	# The bloom it stands on, the flash, and a brushed ring going out.
	var calm: float = 0.35 if GameSettings.calm() else 1.0
	var r: float = 470.0 if grand else 330.0
	_light.draw_texture_rect(g, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(col, (0.5 if grand else 0.38) * _fade))
	var f: float = 1.0 - clampf(_ring / 0.34, 0.0, 1.0)
	var fr: float = (720.0 if grand else 460.0) * (1.2 - f * 0.5)
	_light.draw_texture_rect(g, Rect2(c - Vector2(fr, fr), Vector2(fr, fr) * 2.0), false, Color(col.lightened(0.7), f * calm))
	var o: float = clampf(_ring / 0.8, 0.0, 1.0)
	if o < 1.0:
		var e: float = 1.0 - pow(1.0 - o, 3.0)
		FxSheet.brush_ring(_light, c, 120.0 + (620.0 if grand else 340.0) * e, 60.0 * (1.0 - o), Color(col, 1.0 - o), 3.0, 0.4)
	if grand:
		# Two rings, one for each half, locked together and turning.
		var s: float = smoothstep(0.05, 0.4, _ring) * _fade
		FxSheet.brush_ring(_light, c, 262.0, 20.0, Color(col, 0.85 * s), 7.0, _ring * 0.5)
		FxSheet.brush_ring(_light, c, 236.0, 9.0, Color(col.lightened(0.5), 0.8 * s), 12.0, -_ring * 0.7)
	for p: Dictionary in _parts:
		var u: float = float(p["t"]) / float(p["life"])
		var v: Vector2 = p["v"]
		FxSheet.stroke(_light, p["p"], (p["p"] as Vector2) - v * 0.07, float(p["w"]) * (1.0 - u), Color(col.lightened(0.5), (1.0 - u) * _fade))
