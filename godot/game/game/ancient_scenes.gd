class_name AncientScenes
extends Control
## THE ANCIENT DEEP'S CEREMONY (Godot port of AncientSlainCinematic, FinnScene,
## AncientRankUp and VigilCapstone, fishing pass 3). One scene at a time, each a
## full-screen moment that ends with `done`:
##   slain     a giant's first landing: it bursts up out of its own dark sea
##             (game/breach.gd), its name in the water under it and the six in a
##             row, this one just joined to them, the rest question marks;
##             closes itself after 4.6s (5.6s for the greatest)
##   finn      Finn's words for that giant, a line at a time, he and the giant
##             side by side on a warm evening sea, his words on a strip of paper
##   rank_up   a released giant brought back on a perfect: up it comes, and its new
##             rank is brushed in beside the old ones, in what it is mounted in
##   capstone  all six mastered: they turn to gold one by one, then the pet it pays

signal done

const FRAME: Dictionary = {
	1: ["Rope and driftwood", "#c08a5a"], 2: ["Iron banding", "#b8c4d0"], 3: ["Verdigris brass", "#2dd4bf"],
	4: ["Blood-dark", "#e0455a"], 5: ["Struck in gold", "#fbcc4a"],
}
const ROMAN: Array[String] = ["", "I", "II", "III", "IV", "V", "VI"]

var kind: String = "slain"
var data: Dictionary = {}
var _t: float = 0.0
var _lines: Array = []
var _line_i: int = 0
var _typed: int = 0
## Time on the current line (s): its pause and its typing count from here, not
## from the scene's start.
var _line_t: float = 0.0
var _at: PackedFloat32Array = PackedFloat32Array()
var _text: Label
var _hint: Label
var _col: VBoxContainer
var _closable: bool = false
## What rides the swell in the Finn scene (a slow bob, each its own phase).
var _bob: Array[TextureRect] = []
var _voice_v: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Over any news still on the screen.
	z_index = 5
	theme = UiTheme.make()
	_col = VBoxContainer.new()
	_col.alignment = BoxContainer.ALIGNMENT_CENTER
	_col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.add_theme_constant_override("separation", 10)
	add_child(_col)
	match kind:
		"slain":
			_slain()
		"great":
			_great()
		"finn":
			_finn()
		"rank_up":
			_rank_up()
		"capstone":
			_capstone()


## A giant's picture.
static func _fish(named: String) -> Texture2D:
	return Skipper.tex("fish/%s" % ResultCard.fish_art_path(named).get_file())


## The water it comes up from.
func _stage() -> Breach:
	var b: Breach = Breach.new()
	add_child(b)
	move_child(b, 0)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
	return b


# ── The giant slain ────────────────────────────────────────────────────────────

func _slain() -> void:
	var count: int = int(data["count"])
	var total: int = int(data.get("total", 6))
	var apex: bool = float(data["id"]) == 143.0 or count >= total
	var b: Breach = _stage()
	b.rise(_fish(data["name"]), 0.4, 1.12 if apex else 1.0)
	b.up.connect(func() -> void: Rumble.buzz([60, 40, 60, 40, 120] if apex else [40, 30, 90]))
	b.say(Side.fit(Side.word(b.words, data["name"], 96, Side.ink(true), true), 1300.0, 96, 60), 0.75)
	b.say(Side.word(b.words, "All six giants landed" if count >= total else "%d of %d giants landed" % [count, total], 34, Side.ink(true), true, "read"), 1.15)
	# The six, as many as are landed; this one the last to take its place.
	# (One not landed is never shown, not even its shape.)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 26)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.words.add_child(row)
	b.say(row, 1.15)
	for named: String in data.get("wall", []):
		var box: CenterContainer = CenterContainer.new()
		box.custom_minimum_size = Vector2(104, 92)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(box)
		if named == "":
			Side.word(box, "?", 56, Color(Side.ink(true), 0.4))
			continue
		var pic: TextureRect = Side.picture(box, _fish(named), 96.0, 110.0)
		if named == data["name"]:
			pic.pivot_offset = Vector2(55, 48)
			# (Unseen, not shrunk: the row sets its size back when it settles.)
			pic.modulate.a = 0.0
			var tw: Tween = create_tween()
			tw.tween_callback(func() -> void: pic.modulate.a = 1.0).set_delay(1.7)
			tw.tween_property(pic, "scale", Vector2.ONE, 0.45).from(Vector2(0.2, 0.2)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_callback(func() -> void:
				Rumble.tap(8)
				if count >= total:
					Sound.fanfare()
				else:
					Sound.bell())
	_closable = true
	get_tree().create_timer(5.6 if apex else 4.6).timeout.connect(_finish)


# ── A great fish ──────────────────────────────────────────────────────────────

## The fish that ends a chapter (core/great_fish.gd), up the same way: its name
## and what became of it.
func _great() -> void:
	var b: Breach = _stage()
	var sp: Dictionary = Finn._species(float(data.get("speciesId", 0)))
	# Its own painting (port_art/fish), or its kind's until it has one. Cut to the
	# fish itself, so it is as large as it can be and sits in the water.
	var pic: Texture2D = Skipper.tex("fish/great-%s.png" % data.get("id", ""))
	if pic == null:
		pic = _fish(str(sp.get("name", "")))
	var cut: AtlasTexture = AtlasTexture.new()
	cut.atlas = pic
	cut.region = Rect2(pic.get_image().get_used_rect())
	b.rise(cut, 0.4, 0.94)
	b.up.connect(func() -> void: Rumble.buzz([40, 30, 90]))
	b.say(Side.fit(Side.word(b.words, data["name"], 96, Side.ink(true), true), 1300.0, 96, 60), 0.75)
	b.say(Side.word(b.words, data["said"], 34, Side.ink(true), true, "read"), 1.15)
	if data.has("line"):
		b.say(Side.word(b.words, data["line"], 34, Paper.NIGHT_GOLD, true, "read"), 1.5)
	if data.get("perfect", false):
		b.say(Side.word(b.words, "A perfect every time", 34, Paper.NIGHT_GOLD, true, "read"), 1.5)
	b.say(Side.word(b.words, data.get("foot", "Take the news back to Finn"), 30, Side.soft(true), true, "read"), 2.0)
	_closable = true
	get_tree().create_timer(5.6).timeout.connect(_finish)


# ── Finn ───────────────────────────────────────────────────────────────────────

func _finn() -> void:
	# A warm golden sea (port_art/longcast), Finn on the left facing the giant
	# you landed on the right, and his words
	# typed on a slip of paper across the foot: the fishing story's own
	# register, sunlit, never the expedition's dark stage (2026-10-16).
	var bg: TextureRect = TextureRect.new()
	bg.texture = Skipper.tex("longcast/w-ancient-triumph.jpg")
	if bg.texture == null:
		bg.texture = Skipper.tex("scenes/last-fathom.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	move_child(bg, 0)
	bg.modulate.a = 0.0
	create_tween().tween_property(bg, "modulate:a", 1.0, 0.5)
	Sound.page()
	var finn: TextureRect = _figure(Skipper.tex("finn_portrait.png"), Rect2(size.x * 0.06, size.y * 0.24, size.x * 0.34, size.y * 0.43), -50.0, 0.25)
	finn.flip_h = (Rules.data()["finnAvatar"] as Dictionary).get("mirrored", true)
	_bob.append(finn)
	var giant: Texture2D = Skipper.tex("fish/%s" % ResultCard.fish_art_path(str(data.get("name", ""))).get_file()) if data.has("name") else null
	if giant != null:
		_bob.append(_figure(giant, Rect2(size.x * 0.46, size.y * 0.08, size.x * 0.48, size.y * 0.54), 50.0, 0.45))
	# His words, on one flat strip of the day's paper across the whole foot
	# (Kong, 2026-12-28: no boxes): his name, then the line, large.
	var foot: Foot = Foot.new()
	foot.size = Vector2(size.x, 236.0)
	foot.position = Vector2(0.0, size.y - foot.size.y)
	add_child(foot)
	var m: MarginContainer = MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var side_w: int = int(maxf(60.0, (size.x - 1160.0) / 2.0))
	for side: String in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, side_w)
	m.add_theme_constant_override("margin_top", 34)
	m.add_theme_constant_override("margin_bottom", 22)
	foot.add_child(m)
	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 2)
	m.add_child(col)
	var beat: Dictionary = data["beat"]
	_lines = beat["lines"]
	Side.word(col, "Finn", 36, Side.ink(false))
	_text = Side.word(col, "", 31, Side.ink(false), false, "read", true)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Shown once the line is all there.
	_hint = Side.word(col, "Press to go on", 21, Side.soft(false), false, "read")
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.modulate.a = 0.0
	var y0: float = foot.position.y
	foot.position.y = size.y
	var tw: Tween = create_tween()
	tw.tween_property(foot, "position:y", y0, 0.5).set_delay(0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_start_line(0)
	# His first words wait for the paper.
	_line_t = -1.0


## Art set on the evening sea in `r`, arriving from `dx` to the side after
## `delay`.
func _figure(t: Texture2D, r: Rect2, dx: float, delay: float) -> TextureRect:
	var f: TextureRect = TextureRect.new()
	f.texture = t
	f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	f.size = r.size
	f.position = r.position + Vector2(dx, 0.0)
	f.modulate.a = 0.0
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.set_meta("y", r.position.y)
	add_child(f)
	var tw: Tween = create_tween().set_parallel()
	tw.tween_property(f, "modulate:a", 1.0, 0.5).set_delay(delay)
	tw.tween_property(f, "position:x", r.position.x, 0.7).set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return f


## Emphasis in the lines is *starred*; drawn plain, the stars dropped.
static func _plain(t: String) -> String:
	return t.replace("*", "")


func _start_line(i: int) -> void:
	_line_i = i
	_typed = 0
	_line_t = 0.0
	if i < _lines.size():
		_at = TypedLine.schedule(_plain(String((_lines[i] as Dictionary)["text"])))


func _advance() -> void:
	if _typed < _at.size():
		_typed = _at.size()
		return
	_start_line(_line_i + 1)
	if _line_i >= _lines.size():
		_finish()


# ── The rank-up ────────────────────────────────────────────────────────────────

func _rank_up() -> void:
	var to: int = clampi(int(data["to"]), 1, 5)
	var b: Breach = _stage()
	b.rise(_fish(data["name"]), 0.4, 1.0)
	b.up.connect(func() -> void: Rumble.buzz([30, 40, 60] if to >= 4 else [20, 40]))
	b.say(Side.fit(Side.word(b.words, data["name"], 84, Side.ink(true), true), 1300.0, 84, 56), 0.75)
	# Its ranks, a bar each in what the wall mounts it in; the new
	# one is laid on last.
	var marks: Marks = Marks.new()
	marks.rank = to
	marks.custom_minimum_size = Vector2(0, 52)
	b.words.add_child(marks)
	b.say(marks, 0.95)
	b.say(Side.word(b.words, "Rank %s, framed in %s" % [ROMAN[to], ["", "driftwood", "iron", "verdigris brass", "blood-dark wood", "gold"][to]], 40, Side.ink(true), true), 1.9)
	b.say(Side.word(b.words, "It has nothing left to teach you." if to >= 5 else "Back on your wall. Give it back again when you want Rank %s." % ROMAN[to + 1], 28, Side.ink(true), true, "read"), 2.2)
	b.say(Side.word(b.words, "Press to go on", 24, Side.soft(true), true, "read"), 2.7)
	var tw: Tween = create_tween()
	tw.tween_interval(1.4)
	tw.tween_callback(func() -> void:
		Rumble.tap(10)
		Sound.paint_wash())
	tw.tween_property(marks, "laid", 1.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		if to >= 5:
			_gild(b.art)
			Sound.fanfare()
		else:
			Sound.bell())
	_closable = true


static func _gild(pic: TextureRect) -> void:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = preload("res://game/golden.gdshader")
	pic.material = m


# ── The capstone ───────────────────────────────────────────────────────────────

func _capstone() -> void:
	var b: Breach = _stage()
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.anchor_bottom = Breach.LINE
	b.add_child(row)
	var tiles: Array[TextureRect] = []
	for id: float in Vigil.ANCIENT_IDS:
		var f: Variant = (data["species"] as Callable).call(id)
		tiles.append(Side.picture(row, _fish((f as Dictionary)["name"] if f != null else ""), 230.0, 220.0))
	var first: Array[Label] = [
		Side.word(b.words, "The Long Vigil", 84, Side.ink(true), true),
		Side.word(b.words, "0 of 6 mastered", 36, Side.ink(true), true, "read"),
	]
	var tw: Tween = create_tween()
	for i: int in tiles.size():
		tw.tween_interval(0.7 if i == 0 else 0.34)
		tw.tween_callback(func() -> void:
			_gild(tiles[i])
			Sound.streak(i + 1)
			first[1].text = "%d of 6 mastered" % (i + 1) if i < 5 else "All six, mastered")
	tw.tween_interval(0.5)
	tw.tween_callback(func() -> void: Rumble.buzz([0, 18, 40, 22]))
	tw.tween_interval(1.1)
	for n: CanvasItem in [row, first[0], first[1]]:
		tw.parallel().tween_property(n, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func() -> void:
		row.queue_free()
		for l: Label in first:
			l.queue_free()
		b.rise(Skipper.tex("plesiosaur_baby.png"), 0.15, 0.85)
		b.say(Side.word(b.words, "Baby Plesiosaurus", 84, Side.ink(true), true), 0.5)
		b.say(Side.word(b.words, "Yours for keeping the Long Vigil. No crate holds another.", 32, Side.ink(true), true, "read"), 0.9)
		b.say(Side.word(b.words, "It rides at the bow, beside whatever pet you already have.", 32, Side.ink(true), true, "read"), 1.2)
		b.say(Side.word(b.words, "Press to go on", 24, Side.soft(true), true, "read"), 1.8)
		Sound.fanfare()
		_closable = true)


# ── Shared ─────────────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	_t += delta
	if kind == "finn" and _text != null and _line_i < _lines.size():
		_line_t += delta
		var line: String = _plain(String((_lines[_line_i] as Dictionary)["text"]))
		var ms: float = (_line_t - Js.num((_lines[_line_i] as Dictionary).get("pause")) / 1000.0) * 1000.0
		var from: int = _typed
		while _typed < _at.size() and _at[_typed] <= ms:
			_typed += 1
		for k: int in range(from, _typed):
			if k % 3 == 0 and line[k] != " " and not ".,!?".contains(line[k]) and bool(GameSettings.value("story_voices")):
				_voice_v = (_voice_v + 1 + randi() % 2) % 3
				Sound.voice("Finn", _voice_v)
				break
		_text.text = line.substr(0, _typed)
		_hint.modulate.a = move_toward(_hint.modulate.a, 1.0 if _typed >= _at.size() and _line_t > 0.0 else 0.0, delta * 4.0)
	for i: int in _bob.size():
		_bob[i].position.y = float(_bob[i].get_meta("y")) + sin(_t * (0.9 + 0.25 * i) + i * 1.7) * 5.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_press()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fish_act") or event.is_action_pressed("fish_back"):
		get_viewport().set_input_as_handled()
		_press()


func _press() -> void:
	if kind == "finn":
		_advance()
	elif _closable and _t > 0.5:
		_finish()


func _finish() -> void:
	if is_queued_for_deletion():
		return
	done.emit()
	queue_free()


## The strip his words stand on: one flat colour, its top cut a little uneven,
## as a menu's field is (Side.Field).
class Foot:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var pts: PackedVector2Array = PackedVector2Array()
		var n: int = 24
		for i: int in n + 1:
			var u: float = float(i) / n
			pts.append(Vector2(size.x * u, 9.0 + 5.0 * sin(u * 5.2 + 0.6) + 3.0 * sin(u * 12.0)))
		pts.append(Vector2(size.x, size.y + 60.0))
		pts.append(Vector2(0, size.y + 60.0))
		Side.slip(self, pts, Side.paper(false))


## A giant's five ranks: one flat bar each, the ones it has in what it was
## mounted in, the newest only as far across as it is `laid`.
class Marks:
	extends Control

	var rank: int = 1
	var laid: float = 0.0:
		set(v):
			laid = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = 108.0
		for i: int in 5:
			var a: Vector2 = Vector2(size.x * 0.5 + (i - 2.5) * (w + 14.0) + 7.0, size.y * 0.5 + 2.0 * sin(i * 2.1))
			_slab(a, w, Color(Side.ink(true), 0.16))
			var far: float = 1.0 if i + 1 < rank else (laid if i + 1 == rank else 0.0)
			if far > 0.01:
				_slab(a, w * far, Color(str(AncientScenes.FRAME[i + 1][1])))

	func _slab(a: Vector2, w: float, c: Color) -> void:
		Side.slip(self, PackedVector2Array([a + Vector2(4, -10), a + Vector2(w, -12), a + Vector2(w - 4, 10), a + Vector2(0, 11)]), c)
