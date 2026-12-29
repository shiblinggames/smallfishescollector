class_name Breach
extends Control
## A GIANT COMING UP (Kong, 2026-12-29: the moment it is landed was small words
## on black). Waves painted flat across the foot of the screen; what is shown
## bursts up from behind them, the water it throws falling back, and hangs over
## them on the swell. What is said about it stands in the dark water below
## (`words`). Drawn with the game's own brush: no glow, no rings, no shake.
## The sky is a dark dusk, which Finn's evening follows. The ceremonies of the Ancient Deep use it (game/ancient_scenes.gd).

signal up

const LINE: float = 0.565

var words: VBoxContainer
var art: TextureRect
var _t: float = 0.0
## When it breaks the water (s), and how large it is.
var _at: float = 0.35
var _big: float = 1.0
var _broken: bool = false
var _drops: Array = []
var _back: Control
var _front: Control
var _tones: Array[Color] = []


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_layer(func() -> void: _sky(get_child(0)))
	var deep: Color = Paper.sea_stops[0]
	var mid: Color = Paper.sea_stops[1]
	# Kept dark enough to read on, whatever water she is in.
	for u: float in [0.75, 0.4, 0.12, 0.0]:
		var c: Color = deep.lerp(mid, u)
		c.v = minf(c.v, 0.2 + 0.2 * u)
		_tones.append(c)
	_tones[3] = _tones[3].darkened(0.3)
	_back = _layer(func() -> void:
		_crown(_back, 1.0, 0.86, 1.0)
		_wave(_back, 0, 0.0))
	art = TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.visible = false
	add_child(art)
	_front = _layer(_draw_front)
	words = VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	words.anchor_top = LINE
	words.offset_top = 62.0
	words.offset_bottom = -26.0
	words.add_theme_constant_override("separation", 6)
	add_child(words)


## Broad flat bands, darkest above, a little light left at the water.
func _sky(on: Control) -> void:
	var bands: Array[Color] = [Color("#141c2c"), Color("#1d2739"), Color("#2c3247"), Color("#454053"), Color("#6b5159"), Color("#8f665d")]
	on.draw_rect(Rect2(Vector2.ZERO, size), bands[0])
	for i: int in range(1, 6):
		var y: float = size.y * LINE * [0.0, 0.2, 0.42, 0.62, 0.79, 0.92][i]
		var pts: PackedVector2Array = PackedVector2Array()
		for k: int in 81:
			var x: float = size.x * k / 80.0
			pts.append(Vector2(x, y + 15.0 * sin(x / 310.0 + i * 2.3) + 7.0 * sin(x / 97.0 + i * 4.1)))
		pts.append(Vector2(size.x, size.y))
		pts.append(Vector2(0, size.y))
		on.draw_colored_polygon(pts, bands[i])
		# The brush's own ends, above and below the edge.
		for k: int in 9:
			var h: float = FxSheet._h(k * 4.7 + i * 11.0)
			var at: Vector2 = Vector2(size.x * (k + h) / 9.0 - 60.0, y + lerpf(-30.0, 34.0, FxSheet._h(k * 2.9 + i)))
			FxSheet.stroke(on, at, at + Vector2(110.0 + 190.0 * h, 0), 7.0 + 8.0 * h, bands[i] if at.y < y else bands[i - 1], true)


func _layer(draw_it: Callable) -> Control:
	var c: Control = Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(draw_it)
	add_child(c)
	return c


## `tex` comes up `after` seconds from now. big: 1, more for the greatest.
func rise(tex: Texture2D, after: float = 0.35, big: float = 1.0) -> void:
	art.texture = tex
	_big = big
	_at = _t + after
	_broken = false


func _process(delta: float) -> void:
	_t += delta
	var u: float = _t - _at
	if u >= 0.0 and art.texture != null:
		if not _broken:
			_broken = true
			art.visible = true
			Sound.breach()
			_throw(int(64 * _big), 1.0)
			up.emit()
		var tall: float = size.y * 0.56 * _big
		art.size = Vector2(size.x * 0.6, tall)
		# Up fast and past its height, back down, then on the swell.
		var k: float = 1.0 - exp(-5.2 * u) * cos(4.4 * u)
		var rest: float = size.y * (LINE + 0.055) - tall
		if art.texture is AtlasTexture:
			# Cut to the fish: a long one is held by its width, so it is let down to the water.
			rest += maxf(tall - art.size.x * art.texture.get_height() / art.texture.get_width(), 0.0) / 2.0
		art.position = Vector2(size.x * 0.2, lerpf(size.y * (LINE + 0.12), rest, k) + 6.0 * sin(u * 1.1))
		art.pivot_offset = art.size * Vector2(0.5, 0.8)
		art.rotation = 0.16 * exp(-3.0 * u) * sin(5.0 * u + 0.8) + 0.012 * sin(u * 0.8)
		if u < 0.5:
			_throw(2, 0.6)
	for i: int in range(_drops.size() - 1, -1, -1):
		var d: Array = _drops[i]
		d[1] += Vector2(0, 1500.0 * delta)
		d[0] += d[1] * delta
		if d[0].y > size.y * (LINE + 0.05) + d[3] and d[1].y > 0.0:
			_drops.remove_at(i)
	_back.queue_redraw()
	_front.queue_redraw()


func _throw(n: int, hard: float) -> void:
	for i: int in n:
		var way: float = randf_range(-1.0, 1.0)
		_drops.append([Vector2(size.x * 0.5 + way * size.x * 0.13 * _big, size.y * (LINE + 0.03)),
			Vector2(way * randf_range(120.0, 520.0), -randf_range(380.0, 1080.0) * hard * (1.0 - 0.45 * absf(way))),
			randf_range(4.0, 11.0) * (0.7 + 0.3 * hard), randf_range(0.0, 50.0)])


func _y(i: int, x: float) -> float:
	var top: float = [LINE, LINE + 0.045, LINE + 0.17, LINE + 0.31][i] * size.y
	# The water heaps up where it came through, then lies down.
	var u: float = _t - _at
	var heap: float = 0.0 if u < -0.25 else 58.0 * _big * exp(-pow((x - size.x * 0.5) / (size.x * 0.17), 2.0)) * (clampf((u + 0.25) / 0.25, 0.0, 1.0) * exp(-2.6 * maxf(u, 0.0)) * cos(5.0 * maxf(u, 0.0)))
	return top + (11.0 - i * 2.0) * sin(x / (190.0 + 40.0 * i) + _t * (0.7 - 0.12 * i) + i * 1.9) + 5.0 * sin(x / 67.0 - _t * 0.9 + i) - heap * (1.0 if i < 2 else 0.25)


func _wave(on: Control, i: int, _s: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for k: int in 65:
		var x: float = size.x * k / 64.0
		pts.append(Vector2(x, _y(i, x)))
	pts.append(Vector2(size.x, size.y + 4.0))
	pts.append(Vector2(0, size.y + 4.0))
	on.draw_colored_polygon(pts, _tones[i])
	# Its crest, broken; and a few level strokes in its face.
	var foam: Color = Color(0.86, 0.93, 0.92, [0.35, 0.8, 0.22, 0.12][i])
	for k: int in 13:
		var h: float = FxSheet._h(k * 3.1 + i * 17.0)
		var x0: float = fposmod(size.x * (k + h) / 13.0 + _t * (9.0 - 3.0 * i), size.x + 200.0) - 100.0
		var long: float = 40.0 + 90.0 * FxSheet._h(k * 7.7 + i)
		var line: PackedVector2Array = PackedVector2Array()
		var w: PackedFloat32Array = PackedFloat32Array()
		for j: int in 7:
			var x: float = x0 + long * j / 6.0
			line.append(Vector2(x, _y(i, x) + 3.0))
			w.append((5.0 if i == 1 else 3.4) * sin(PI * (j + 0.15) / 6.3))
		FxSheet.ribbon(on, line, w, foam)
		var at: Vector2 = Vector2(x0 * 1.03 - 20.0, _y(i, x0) + 24.0 + 70.0 * h)
		FxSheet.stroke(on, at, at + Vector2(long * 1.3, 0), 4.0, Color(_tones[maxi(i - 1, 0)].lightened(0.08), 0.55), true)


func _draw_front() -> void:
	for i: int in [1, 2, 3]:
		_wave(_front, i, 0.0)
	# White water round it, spreading and thinning.
	var u: float = _t - _at
	if u > 0.0 and art.texture != null:
		for k: int in 16:
			var h: float = FxSheet._h(k * 5.3)
			var way: float = (k / 15.0 - 0.5) * 2.0
			var x: float = size.x * 0.5 + way * size.x * lerpf(0.09, 0.19, 1.0 - exp(-1.6 * u)) * _big + 6.0 * sin(_t + k)
			var thick: float = lerpf(7.0, 24.0, exp(-1.8 * u)) * (1.0 - 0.6 * absf(way)) * (0.6 + 0.6 * h)
			var y: float = _y(1, x) + 4.0 + 12.0 * h
			var half: float = 34.0 + 40.0 * h
			FxSheet.stroke(_front, Vector2(x - half, y), Vector2(x + half, y + 2.0 * sin(k)), thick, Color(0.88, 0.95, 0.94, 0.85), true)
	_crown(_front, 0.5, 1.0, 5.0)
	for d: Array in _drops:
		var v: Vector2 = d[1]
		FxSheet.stroke(_front, d[0], d[0] - v * 0.05, d[2] * 1.7, Color(0.88, 0.95, 0.94))
		_front.draw_circle(d[0], d[2] * 0.85, Color(0.88, 0.95, 0.94), true, -1.0, true)


## THE WATER IT BROUGHT UP: one flat crown of tongues leaning outward, up in a
## moment and falling back, a second tone inside the first. high: how tall,
## wide: how broad (both of the whole), seed: which tongues.
func _crown(on: Control, high: float, wide: float, seed: float) -> void:
	var u: float = _t - _at
	if u <= 0.0 or u > 1.05 or art.texture == null:
		return
	var lift: float = (1.0 - exp(-13.0 * u)) - pow(u / 1.05, 2.2)
	if lift <= 0.01:
		return
	var half: float = size.x * 0.15 * _big * wide * (0.75 + 0.4 * minf(u, 1.0))
	var foot: float = size.y * (LINE + 0.055)
	for tone: int in 2:
		var c: Color = Color(0.62, 0.79, 0.81) if tone == 0 else Color(0.9, 0.96, 0.95)
		# The heap it stands in.
		var heap: PackedVector2Array = PackedVector2Array()
		for k: int in 40:
			var a: float = TAU * k / 40.0
			heap.append(Vector2(size.x * 0.5 + cos(a) * half * (1.12 - 0.1 * tone), foot + sin(a) * (26.0 if a < PI else 66.0 * high) * lift * (1.0 - 0.25 * tone) + 3.0 * lift * absf(sin(a)) * sin(k * 2.3 + _t * 5.0)))
		on.draw_colored_polygon(heap, c)
		for k: int in 9:
			var way: float = (k + 0.5) / 9.0 * 2.0 - 1.0
			var h: float = FxSheet._h(k * 3.7 + seed * 13.0)
			var tall: float = size.y * 0.4 * _big * high * lift * (0.4 + 0.6 * h) * (0.6 + 0.4 * absf(way)) * (1.0 if tone == 0 else 0.66)
			var lean: float = way * (50.0 + 90.0 * h) * (0.5 + u)
			var fat: float = half * (0.2 + 0.1 * h) * (1.0 - 0.45 * minf(u, 1.0)) * (1.0 if tone == 0 else 0.62)
			var root: Vector2 = Vector2(size.x * 0.5 + way * half * 0.92, foot)
			var line: PackedVector2Array = PackedVector2Array()
			var w: PackedFloat32Array = PackedFloat32Array()
			for m: int in 14:
				var v: float = m / 13.0
				# Out along the way it leans, the tip curling over.
				line.append(root + Vector2(lean * v * v, -tall * sin(PI * 0.6 * v)))
				w.append(lerpf(fat, fat * 0.3, pow(v, 0.7)))
			FxSheet.ribbon(on, line, w, c)
			on.draw_circle(line[13], fat * 0.19, c, true, -1.0, true)


## Something said, arriving `after` seconds from now.
func say(n: CanvasItem, after: float) -> void:
	n.modulate.a = 0.0
	create_tween().tween_property(n, "modulate:a", 1.0, 0.35).set_delay(after)
