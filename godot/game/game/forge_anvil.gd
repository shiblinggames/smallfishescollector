class_name ForgeAnvil
extends Control
## THE ANVIL (Kong, 2026-12-29, of the screens that "look like menu but
## shouldn't"): the Forge's first tab with no list. The anvil stands large at
## the left with the two items lying on it; what they would make is beside it
## on the sea (ForgeBench fills that side); everything you hold is in a tray
## along the bottom. Forged, the hammer falls three times, the two run together
## in the sparks, and the new item is left lying there. The rules' calls are
## the bench's own (game/forge_bench.gd).

const TRAY: float = 296.0
## The middle of the anvil's face, and how large it is drawn.
const FACE: Vector2 = Vector2(470, 355)
const SCALE: float = 0.68
## The middle of its face in the picture.
const FACE_IN: Vector2 = Vector2(496, 4)
const ITEM: float = 165.0
const APART: float = 98.0
const HOT: Color = Color(1.9, 1.05, 0.5)

var bench: ForgeBench
## The hammer is falling: nothing else is pressed meanwhile.
var striking: bool = false
var _anvil: TextureRect
var _on: Array = [null, null]
## What lay in each place when it was last drawn.
var _lay: Array = ["", ""]
var _things: Control
## The guide: threads from what lies here to what it can become.
var web: ForgeWeb
var _tiles: Dictionary = {}
var _scroll: ScrollContainer
var _hammer: TextureRect
var _sparks: Sparks
var _tray: FitOut.Tray
var _told: Label
var _keep: int = 0
var _last: String = ""


func _init(of: ForgeBench) -> void:
	bench = of
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_heads()
	var a: Texture2D = Skipper.tex("forge_anvil.png")
	_anvil = Side.picture(self, a, 0.0)
	_anvil.size = a.get_size() * SCALE
	_anvil.position = FACE - FACE_IN * SCALE
	web = ForgeWeb.new()
	add_child(web)
	_things = _layer()
	_hammer = Side.picture(self, Skipper.tex("forge_hammer.png"), 0.0)
	_hammer.size = _hammer.texture.get_size() * 0.42
	_hammer.pivot_offset = Vector2(_hammer.size.x * 0.485, _hammer.size.y)
	_hammer.position = FACE + Vector2(240, -158) - _hammer.pivot_offset
	_hammer.visible = false
	_sparks = Sparks.new()
	add_child(_sparks)
	_sparks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tray = FitOut.Tray.new()
	add_child(_tray)
	var tall: float = get_viewport_rect().size.y
	_tray.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_tray.offset_bottom = TRAY + 40.0
	_tray.position.y = tall
	Motion.ease_rise(_tray.create_tween(), _tray, "position:y", tall - TRAY, 0.32)
	refresh()


func _layer() -> Control:
	var c: Control = Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


func _heads() -> void:
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.position = Vector2(Side.LEFT, 46)
	add_child(v)
	Side.word(v, bench.heading, 66, Side.ink(true), true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bench._field.tabs(v, bench._tabs(), bench._tab, func(k: Variant) -> void:
		if striking:
			return
		bench._tab = String(k)
		bench._say("")
		bench._opened()
		bench._paint(), 22).custom_minimum_size.x = 640


# ── On the anvil ──────────────────────────────────────────────────────────────

func refresh() -> void:
	for c: Node in _things.get_children():
		_things.remove_child(c)
		c.queue_free()
	_on = [null, null]
	if bench._made != "":
		var m: Lying = Lying.new(bench._made, FACE, ITEM * 1.12)
		_things.add_child(m)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.focus_mode = Control.FOCUS_NONE
	else:
		for k: int in 2:
			var id: String = str(bench._slots[k])
			var l: Lying = Lying.new(id, FACE + Vector2(APART * (k * 2 - 1), 0), ITEM)
			_things.add_child(l)
			_on[k] = l
			if id != "":
				l.pressed.connect(func() -> void:
					if not striking:
						bench._take_off(k))
				if _lay[k] != id:
					l.fall(_sparks)
			else:
				l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lay = bench._slots.duplicate()
	_fill_tray()


## Where a thread leaves the item in place k (-1: what was just made).
func top_of(k: int) -> Vector2:
	return FACE + Vector2(APART * (k * 2 - 1) if k >= 0 else 0.0, -ITEM * 0.5)


## A lead pointed at: its other part lifts in the tray.
func point(id: String, on: bool) -> void:
	if not _tiles.has(id) or not is_instance_valid(_tiles[id]):
		return
	var r: Side.Row = _tiles[id]
	var p: Control = r.get_meta("pic")
	p.pivot_offset = p.size / 2.0
	Motion.ease_pop(p.create_tween(), p, "scale", Vector2.ONE * (1.22 if on else 1.0), 0.2)
	if on and _scroll != null:
		_scroll.ensure_control_visible(r)


## A recipe found: what they make comes up white-hot out of the threads and
## cools into its own colours.
func bloom(pic: TextureRect) -> void:
	pic.self_modulate = Color(HOT, 0.0)
	pic.scale = Vector2(0.3, 0.3)
	await get_tree().create_timer(0.34).timeout
	if not is_instance_valid(pic) or not pic.is_inside_tree():
		return
	pic.pivot_offset = pic.size / 2.0
	Sound.chest(true)
	Rumble.buzz([0, 60])
	_sparks.burst(pic.global_position - global_position + pic.size / 2.0, 46, 1.2)
	var tw: Tween = pic.create_tween().set_parallel()
	Motion.ease_pop(tw, pic, "scale", Vector2.ONE, 0.45)
	tw.tween_property(pic, "self_modulate", HOT, 0.08)
	tw.chain().tween_property(pic, "self_modulate", Color.WHITE, 0.6)


## The two will not take: they jump apart and settle.
func refuse() -> void:
	for k: int in 2:
		if _on[k] == null:
			continue
		var l: Lying = _on[k]
		var x: float = l.position.x
		var tw: Tween = l.create_tween()
		tw.tween_interval(0.16)
		Motion.ease_rise(tw, l, "position:x", x + 26.0 * (k * 2 - 1), 0.08)
		Motion.ease_pop(tw, l, "position:x", x, 0.3)


## They take: a breath of sparks where they touch.
func take() -> void:
	_sparks.burst(FACE + Vector2(0, -40), 16, 0.6)


## THREE FALLS OF THE HAMMER: the two are driven together, hotter each time,
## and at the third what they make is there.
func strike(res: String) -> void:
	striking = true
	_hammer.visible = true
	_hammer.modulate.a = 0.0
	_hammer.rotation = -1.15
	var hit_at: Vector2 = FACE + Vector2(0, -ITEM * 0.55)
	for i: int in 3:
		var tw: Tween = create_tween()
		Motion.ease_fade(tw, _hammer, "modulate:a", 1.0, 0.1)
		Motion.ease_rise(tw.parallel(), _hammer, "rotation", -0.95 + 0.05 * i, 0.2)
		tw.tween_property(_hammer, "rotation", -PI / 2.0 - 0.06 * i, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await tw.finished
		Sound.anvil(i == 2)
		Rumble.buzz([0, 40 + 30 * i])
		_sparks.burst(hit_at, 26 + 22 * i, 1.0 + 0.3 * i)
		var dip: Tween = _anvil.create_tween()
		dip.tween_property(_anvil, "position:y", FACE.y - FACE_IN.y * SCALE + 4.0, 0.03)
		Motion.ease_rise(dip, _anvil, "position:y", FACE.y - FACE_IN.y * SCALE, 0.16)
		if i < 2:
			for k: int in 2:
				var l: Lying = _on[k]
				if l == null:
					continue
				var near: float = FACE.x + APART * (k * 2 - 1) * (0.62 if i == 0 else 0.2) - l.size.x / 2.0
				var t2: Tween = l.create_tween().set_parallel()
				Motion.ease_rise(t2, l, "position:x", near, 0.1)
				Motion.ease_rise(t2, l, "scale", Vector2(1.06, 0.84) if i == 0 else Vector2(1.1, 0.68), 0.1)
				t2.tween_property(l.pic, "self_modulate", Color.WHITE.lerp(HOT, 0.5 * (i + 1)), 0.08)
			await create_tween().tween_interval(0.1).finished
	for l: Variant in _on:
		if l != null:
			(l as Lying).visible = false
	var out: Lying = Lying.new(res, FACE, ITEM * 1.12)
	_things.add_child(out)
	out.scale = Vector2(1.15, 0.5)
	out.pic.self_modulate = HOT
	Sound.chest(true)
	var up: Tween = out.create_tween().set_parallel()
	Motion.ease_pop(up, out, "scale", Vector2.ONE, 0.4)
	up.tween_property(out.pic, "self_modulate", Color.WHITE, 0.55)
	Motion.ease_rise(up, _hammer, "rotation", -1.0, 0.3)
	Motion.ease_fade(up, _hammer, "modulate:a", 0.0, 0.3)
	await up.finished
	_hammer.visible = false
	striking = false


# ── What you hold ─────────────────────────────────────────────────────────────

func _fill_tray() -> void:
	var keys: bool = get_viewport().gui_get_focus_owner() != null
	for c: Node in _tray.get_children():
		if c is VBoxContainer:
			for s: Node in c.get_children():
				if s is ScrollContainer:
					_keep = (s as ScrollContainer).scroll_horizontal
		_tray.remove_child(c)
		c.queue_free()
	var v: VBoxContainer = VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 18
	v.offset_bottom = -40
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tray.add_child(v)
	var edge: MarginContainer = _edges(v)
	var head: HBoxContainer = HBoxContainer.new()
	head.custom_minimum_size.y = 58
	head.add_theme_constant_override("separation", 26)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.add_child(head)
	Side.word(head, "Your raid items", 30, Side.ink(true)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_told = Side.word(head, "", 22, Side.ink(true), false, "read", true)
	_told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if bench._slots[0] != "" or bench._slots[1] != "":
		var off: Side.Tag = Side.Tag.new("Clear the anvil", true, true, true)
		off.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		off.pressed.connect(func() -> void:
			if not striking:
				bench._step_back())
		head.add_child(off)
	var sc: ScrollContainer = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	v.add_child(sc)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_edges(sc).add_child(row)
	_scroll = sc
	_tiles = {}
	var held: Array = bench._shelved()
	if held.is_empty():
		Side.word(row, "You hold no raid items yet. They come out of raid crates and gauntlet chests.", 24, Side.soft(true), false, "read").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for o: Dictionary in held:
		var id: String = o["id"]
		var on: bool = bench._slots.has(id)
		var r: Side.Row = Side.tile(bench._field, row, 184.0, 178.0, on, SideMenu.item_tex(id), SideMenu.item_name(id), o["sub"])
		Side.shine(r.get_meta("pic") as Control, SideMenu.item_shine(id), on)
		_tiles[id] = r
		if o["no"]:
			(r.get_meta("pic") as Control).modulate.a = 0.4
		if o["much"] != "":
			# How many you hold, on its corner.
			var m: Label = Side.word(r, o["much"], 20, r.ink())
			m.position = Vector2(9, 3)
		r.pressed.connect(func() -> void:
			if striking:
				return
			Rumble.tap(8)
			_last = id
			bench._press(id))
		for sig: Signal in [r.mouse_entered, r.focus_entered]:
			sig.connect(func() -> void: _told.text = _words(id))
		for sig: Signal in [r.mouse_exited, r.focus_exited]:
			sig.connect(func() -> void: _told.text = "")
		if keys and id == _last:
			r.grab_focus.call_deferred()
	sc.set_deferred("scroll_horizontal", _keep)


## The tray runs to the screen's edges, so no light is cut off at its ends.
func _edges(on: Control) -> MarginContainer:
	var m: MarginContainer = MarginContainer.new()
	m.add_theme_constant_override("margin_left", int(Side.LEFT))
	m.add_theme_constant_override("margin_right", int(Side.LEFT))
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(m)
	return m


func _words(id: String) -> String:
	var l: Array = Forge.lines(id, bench._grade(id))
	return ". ".join(PackedStringArray(l)) + "." if not l.is_empty() else str(Armory.item(id).get("description", ""))


# ── One thing on the face ─────────────────────────────────────────────────────

## An item lying on the anvil, or the faint plus where one would. Pressed, it
## comes off. Its foot is where it stands.
class Lying:
	extends Button
	var id: String
	var pic: TextureRect = null

	func _init(what: String, foot: Vector2, big: float) -> void:
		id = what
		flat = true
		size = Vector2(big, big)
		position = foot - Vector2(big / 2.0, big - 6.0)
		pivot_offset = Vector2(big / 2.0, big)
		for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		if id == "":
			focus_mode = Control.FOCUS_NONE
			return
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = "Take it off"
		# Stood on its own painted foot, whatever clear room its picture has.
		var tex: Texture2D = SideMenu.item_tex(id)
		var used: Rect2 = _painted(tex)
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = tex
		at.region = used
		var room: Vector2 = used.size * minf(big / used.size.x, big / used.size.y)
		pic = Side.picture(self, at, 0.0)
		pic.size = room
		pic.position = Vector2((big - room.x) / 2.0, big - room.y)
		Side.shine(pic, SideMenu.item_shine(id), false)
		CrewHall.art_hover(self, pic)

	static var _seen: Dictionary = {}

	static func _painted(tex: Texture2D) -> Rect2:
		if not _seen.has(tex.resource_path):
			var img: Image = tex.get_image()
			if img.is_compressed():
				img.decompress()
			_seen[tex.resource_path] = Rect2(img.get_used_rect())
		return _seen[tex.resource_path]

	func _draw() -> void:
		if id != "":
			return
		var c: Vector2 = Vector2(size.x / 2.0, size.y - 62.0)
		for d: Vector2 in [Vector2(22, 0), Vector2(0, 22)]:
			draw_line(c - d, c + d, Color(Side.ink(true), 0.5), 6.0, true)

	## Set down on the anvil.
	func fall(sparks: Sparks) -> void:
		var y: float = position.y
		position.y = y - 70.0
		modulate.a = 0.0
		var tw: Tween = create_tween()
		Motion.ease_fade(tw, self, "modulate:a", 1.0, 0.08)
		tw.parallel().tween_property(self, "position:y", y, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			Sound.clunk()
			sparks.burst(position + Vector2(size.x / 2.0, size.y - 4.0), 5, 0.4))
		tw.tween_property(self, "scale", Vector2(1.05, 0.93), 0.05)
		Motion.ease_pop(tw, self, "scale", Vector2.ONE, 0.2)


# ── The sparks ────────────────────────────────────────────────────────────────

## Hot iron thrown off a blow, in brush strokes (FxSheet), and the light of it.
class Sparks:
	extends Control
	var _all: Array = []
	var _light: float = 0.0
	var _at: Vector2

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var add: CanvasItemMaterial = CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = add
		set_process(false)

	func burst(at: Vector2, n: int, force: float) -> void:
		_at = at
		_light = maxf(_light, minf(1.0, force * 0.8))
		for i: int in n:
			var a: float = randf_range(-PI * 0.98, -PI * 0.02)
			var v: float = randf_range(180.0, 760.0) * force
			_all.append([at + Vector2(randf_range(-26, 26), 0), Vector2(cos(a) * v, sin(a) * v * 0.8), randf_range(0.28, 0.75), 0.0, randf_range(2.5, 6.0)])
		set_process(true)

	func _process(delta: float) -> void:
		_light = maxf(0.0, _light - delta * 3.2)
		for p: Array in _all:
			p[3] += delta
			p[1] += Vector2(0, 1500.0) * delta
			p[0] += p[1] * delta
		_all = _all.filter(func(p: Array) -> bool: return p[3] < p[2])
		queue_redraw()
		if _all.is_empty() and _light <= 0.0:
			set_process(false)

	func _draw() -> void:
		if _light > 0.0:
			draw_texture_rect(FxSheet.glow(), Rect2(_at - Vector2(330, 260), Vector2(660, 520)), false, Color(1.0, 0.62, 0.25, 0.6 * _light))
		for p: Array in _all:
			var u: float = p[3] / p[2]
			var c: Color = Color(1.0, 0.92, 0.7).lerp(Color(1.0, 0.42, 0.12), u)
			FxSheet.stroke(self, p[0], p[0] - p[1] * 0.045, p[4] * (1.0 - u * 0.6), Color(c, 1.0 - u * u))
