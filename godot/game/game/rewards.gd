extends RefCounted
## WHAT A FIGHT GIVES YOU, shown one way everywhere (Kong, 2026-12-28: the
## raid and gauntlet reward cards in the look of the menus): the fight itself
## softened under it (Side.sea, live), no panel and no boxes, each thing as its
## own picture with its number large. Used by the dive's stops and endings
## (game/gauntlet_overlay.gd), the raid's crate (Crate, below), a tide
## (game/tide_card.gd) and a crew's shared ending (game/crew_spoils.gd).

const CrewTable = preload("res://game/crew_table.gd")

## A dive's own kinds, in the shared colours (Side.HELPS and the rest).
const POWER: Color = Side.HELPS
const CURSE: Color = Side.HURTS
const SYNERGY: Color = Side.TOGETHER
const POWER_LIT: Color = Side.HELPS_LIT
const CURSE_LIT: Color = Side.HURTS_LIT
const FATHOMS: Color = Side.FATHOMS
const HULL: Color = Side.HULL


## A power's words as [its number, the rest] when they open with one
## ("+17% boss damage"), else ["", all of them].
static func split(t: String) -> Array:
	var m: RegExMatch = RegEx.create_from_string("^([+-]?\\d[\\d,]*%?(?: ⟡)?) (.+)$").search(t)
	if m == null:
		return ["", t]
	return [m.get_string(1), m.get_string(2)]


## The rules' long dashes as full stops, each part starting its own sentence.
static func sentences(t: String) -> String:
	var out: Array = []
	for part: String in t.split(" — "):
		out.append(part.substr(0, 1).to_upper() + part.substr(1))
	return ". ".join(PackedStringArray(out))


static func tex(path: Variant) -> Texture2D:
	return Skipper.tex(str(path if path != null else "").trim_prefix("/"))


## A row in the middle, for things side by side.
static func row(parent: Node, gap: int = 26) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", gap)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(h)
	return h


## Words of some length on the sea, in a column of their own width.
static func say(parent: Node, t: String, px: int, wide: float, col: Color = Paper.NIGHT_INK) -> Label:
	var l: Label = Side.word(parent, t, px, col, true, "read", true)
	l.custom_minimum_size = Vector2(wide, 0)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l


## THE CAPTAINS, by their own faces: one who has answered stands full, one
## still deciding is dim. each: [face, name, answered, words under (or "")].
static func faces(parent: Node, each: Array, tall: float = 74.0) -> HBoxContainer:
	var h: HBoxContainer = row(parent, 30)
	for e: Array in each:
		var one: VBoxContainer = VBoxContainer.new()
		one.add_theme_constant_override("separation", 0)
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(one)
		var p: TextureRect = Side.picture(one, e[0], tall, tall)
		p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		Side.word(one, str(e[1]), 24, Paper.NIGHT_INK if e[2] else Side.soft(true), true, "read")
		if e.size() > 3 and str(e[3]) != "":
			Side.word(one, str(e[3]), 24, Paper.NIGHT_GOLD, true, "read")
		if not e[2]:
			p.modulate = Color(0.55, 0.62, 0.66, 0.6)
	return h


## A picture given its kind's colour behind it.
static func backed(pic: Control, kind: Color) -> void:
	var b: Control = Control.new()
	b.show_behind_parent = true
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.draw.connect(func() -> void:
		Side.slip(b, PackedVector2Array([Vector2(0, 3), Vector2(b.size.x - 3, 0), Vector2(b.size.x, b.size.y - 3), Vector2(3, b.size.y)]), kind))
	pic.add_child(b)


## WORDS ON A FLAT SLIP in their kind's colour: what a choice gives in blue,
## what it costs in red. Their number, when they open with one, stands large.
class Strip:
	extends MarginContainer
	var tint: Color

	func _init(t: String, kind: Color, px: int = 24) -> void:
		tint = kind
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for side: String in ["left", "right"]:
			add_theme_constant_override("margin_" + side, 18)
		add_theme_constant_override("margin_top", 7)
		add_theme_constant_override("margin_bottom", 9)
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(h)
		var two: Array = Pick.split_of(t)
		if two[0] != "":
			Side.word(h, two[0], 36, Paper.NIGHT_INK).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var l: Label = Side.word(h, two[1], px, Paper.NIGHT_INK, false, "read", true)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if two[0] == "":
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	func _draw() -> void:
		Side.slip(self, PackedVector2Array([Vector2(0, 3), Vector2(size.x - 5, 0), Vector2(size.x, size.y - 3), Vector2(4, size.y)]), tint)


## ONE CARRIED THROUGH A DIVE, on a flat slip in its kind's colour: its picture
## and its name (what it does on hover).
class Carried:
	extends Control
	var tint: Color

	func _init(t: Texture2D, name: String, does: String, kind: Color) -> void:
		tint = kind
		custom_minimum_size = Vector2(0, 66)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_PASS
		tooltip_text = does
		var h: HBoxContainer = HBoxContainer.new()
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 7
		h.offset_right = -6
		h.add_theme_constant_override("separation", 8)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(h)
		Side.picture(h, t, 0.0, 56.0)
		var n: Label = Side.word(h, name, 20, Paper.NIGHT_INK, false, "read", true)
		n.custom_minimum_size = Vector2(60, 0)
		n.add_theme_constant_override("line_spacing", -3)
		n.max_lines_visible = 2
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		Side.slip(self, PackedVector2Array([Vector2(0, 3), Vector2(size.x - 4, 0), Vector2(size.x, size.y - 3), Vector2(3, size.y)]), tint)


## THE THINGS WON, each its picture in the light of its rarity with its name
## under it. items: rows of { name, rarity, image, id } (CrewTable.spoils_row).
static func loot(parent: Node, items: Array, tall: float = 128.0) -> HBoxContainer:
	var h: HBoxContainer = row(parent, 44)
	for v: Variant in items:
		var it: Dictionary = Js.obj(v)
		var one: VBoxContainer = VBoxContainer.new()
		one.add_theme_constant_override("separation", 4)
		one.custom_minimum_size = Vector2(tall * 1.5, 0)
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(one)
		var p: TextureRect = Side.picture(one, picture_of(it), tall, tall * 1.2)
		p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		Side.shine(p, rarity_of(it))
		Side.word(one, str(it.get("name", "")), 24, Paper.NIGHT_INK, true, "read", true)
	return h


static func rarity_of(it: Dictionary) -> String:
	return Kit.rarity_key(it.get("rarity"))


## A thing's picture (a voucher's is its own painting).
static func picture_of(it: Dictionary) -> Texture2D:
	if str(it.get("image", "")) != "":
		return tex(it["image"])
	var id: String = str(it.get("id", ""))
	if id.begins_with("voucher_"):
		return tex(Skins.kind_def(id.trim_prefix("voucher_")).get("art"))
	return null


## A number that counts up as it arrives, `at` seconds from now.
static func count_in(l: Label, at: float) -> void:
	arrive(l, at)
	var full: String = l.text
	var m: RegExMatch = RegEx.create_from_string("[0-9][0-9,]*").search(full)
	if m == null:
		return
	var n: float = float(m.get_string().replace(",", ""))
	var pre: String = full.substr(0, m.get_start())
	var post: String = full.substr(m.get_end())
	# Its room is held at the full width, so nothing beside it shifts.
	l.custom_minimum_size.x = l.get_combined_minimum_size().x
	l.text = pre + "0" + post
	l.create_tween().tween_method(func(f: float) -> void: l.text = pre + Js.thousands(round(f)) + post, 0.0, n, 0.8).set_delay(at).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func arrive(c: CanvasItem, at: float) -> void:
	c.modulate.a = 0.0
	var tw: Tween = c.create_tween()
	tw.tween_interval(maxf(0.01, at))
	tw.tween_callback(func() -> void: Sound.xp_tick())
	Motion.ease_fade(tw, c, "modulate:a", 1.0, 0.24)


## THE CHEST AND WHAT CAME OUT OF IT, down the middle of the sea: it comes up
## shut and shaking, bursts open, the doubloons count up, then the rest and
## the things won. `fresh` false: as it ended. Returns when it is all in
## (seconds from now).
static func opened(v: VBoxContainer, shut: Texture2D, open: Texture2D, coin: float, rest: Array, items: Array, fresh: bool) -> float:
	var chest: Chest = Chest.new()
	chest.tex = open
	chest.custom_minimum_size = Vector2(420, 280 if items.is_empty() else 236)
	chest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(chest)
	if fresh:
		chest.shut = shut
		chest.open_at = 1.1
		v.get_tree().create_timer(1.1).timeout.connect(func() -> void:
			Sound.chest(true)
			Rumble.buzz([0, 40, 30, 80]))
	var big: Label = Side.word(v, "%s ⟡" % Js.thousands(coin), 88, Paper.NIGHT_GOLD, true)
	var at: float = 1.4
	if fresh:
		count_in(big, at)
	if not rest.is_empty():
		Side.numbers(v, rest, 44)
		if fresh:
			for one: Node in v.get_child(v.get_child_count() - 1).get_children():
				at += 0.32
				arrive(one as Control, at)
	if not items.is_empty():
		var h: HBoxContainer = loot(v, items)
		if fresh:
			for one2: Node in h.get_children():
				at += 0.45
				arrive(one2 as Control, at)
	return at + 0.3 if fresh else 0.0


## A chest or a crate: shut and shaking until open_at, then open with a burst
## of light and coin; or sunk, dim and settling in the dark.
class Chest:
	extends Control
	var tex: Texture2D
	var shut: Texture2D = null
	var open_at: float = -1.0
	var sunk: bool = false
	var _t: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		_t += d
		if sunk or _t < 0.4 or (open_at > 0.0 and _t < open_at + 2.0):
			queue_redraw()

	## The picture whole, standing on the foot of its room.
	func _put(t: Texture2D, off: Vector2, turn: float, c: Color) -> void:
		var sc: float = minf(size.x / float(t.get_width()), size.y / float(t.get_height()))
		var ts: Vector2 = t.get_size() * sc
		draw_set_transform(Vector2(size.x / 2.0, size.y) + off, turn, Vector2.ONE)
		draw_texture_rect(t, Rect2(Vector2(-ts.x / 2.0, -ts.y), ts), false, c)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw() -> void:
		if shut != null and _t < open_at:
			var k: float = clampf(_t / open_at, 0.0, 1.0)
			_put(shut, Vector2(sin(_t * 47.0), cos(_t * 39.0)) * 3.0 * k * k, sin(_t * 31.0) * 0.05 * k * k, Color.WHITE)
			return
		var since: float = _t - open_at
		if open_at > 0.0 and since < 1.6:
			var c0: Vector2 = Vector2(size.x / 2.0, size.y * 0.5)
			draw_texture_rect(FxSheet.glow(), Rect2(c0 - Vector2(230, 230), Vector2(460, 460)), false, Color(BattleLook.GOLD, 0.6 * (1.0 - smoothstep(0.0, 1.0, since))))
			for i: int in 26:
				var ang: float = -PI / 2.0 + (fposmod(i * 0.618, 1.0) - 0.5) * 2.2
				var sp: float = 300.0 + 180.0 * fposmod(i * 0.37, 1.0)
				draw_circle(c0 + Vector2.from_angle(ang) * sp * since + Vector2(0, 420.0 * since * since), 5.0, Color(1.0, 0.82, 0.32, 1.0 - smoothstep(0.9, 1.6, since)))
		if tex == null:
			return
		_put(tex, Vector2(0, 6.0 * sin(_t * 0.8)) if sunk else Vector2.ZERO, 0.05 if sunk else 0.0, Color(0.45, 0.6, 0.65, 0.85) if sunk else Color.WHITE)
		if sunk:
			for i2: int in 7:
				var f: float = fposmod(_t * 0.25 + i2 * 0.143, 1.0)
				draw_arc(Vector2(size.x * (0.35 + 0.3 * fposmod(i2 * 0.37, 1.0)) + sin(_t * 2.0 + i2) * 6.0, size.y * (0.8 - f * 0.9)), 3.0 + i2 % 3, 0.0, TAU, 12, Color(0.8, 0.95, 1.0, 0.5 * (1.0 - f)), 1.2, true)


## ONE TO CHOOSE, standing straight on the sea: its picture, its name, its
## number large and what it does. The whole of it is the button; under the
## pointer a thin slip shows behind it and the picture comes up a little.
class Pick:
	extends Button
	var live: bool = false:
		set(v):
			live = v
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if live or banish else Control.CURSOR_ARROW
	## The slip under it is red and pressing it sends it away for good.
	var banish: bool = false:
		set(v):
			banish = v
			live = live
			if _away != null:
				_away.visible = v
			queue_redraw()
	## Yours alone, not one of the spread.
	var own: bool = false
	var taken: bool = false
	var col: VBoxContainer
	var pic: TextureRect
	var _away: Label
	var _hot: float = 0.0

	func _init(wide: float, tall: float) -> void:
		custom_minimum_size = Vector2(wide, tall)
		flat = true
		focus_mode = Control.FOCUS_ALL
		for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		col = VBoxContainer.new()
		col.add_theme_constant_override("separation", 5)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.position = Vector2(8, 10)
		col.size = Vector2(wide - 16.0, 0)
		add_child(col)

	func wide() -> float:
		return custom_minimum_size.x - 16.0

	func art(t: Texture2D, tall: float, rarity: String = "common") -> TextureRect:
		pic = Side.picture(col, t, tall, wide())
		pic.pivot_offset = Vector2(wide() / 2.0, tall / 2.0)
		Side.shine(pic, rarity)
		return pic

	func title(t: String, px: int = 31) -> void:
		Side.fit(Side.word(col, t, px, Paper.NIGHT_INK, true), wide(), px, 21)

	func says(t: String, c: Color = Paper.NIGHT_INK, px: int = 24) -> Label:
		return Side.word(col, t, px, c, true, "read", true)

	## Its number large, then what the number is of.
	func does(t: String, kind: Color = Paper.NIGHT_GOLD) -> void:
		var two: Array = split_of(t)
		if two[0] != "":
			Side.word(col, two[0], 46, kind, true)
		says(two[1])

	static func split_of(t: String) -> Array:
		return load("res://game/rewards.gd").split(t)

	## Taken: it fades, and whoever has it stands over it.
	func stamp(face: Texture2D, who: String) -> void:
		taken = true
		live = false
		col.modulate.a = 0.28
		var over: VBoxContainer = VBoxContainer.new()
		over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		over.position = Vector2(8, 34)
		over.size = Vector2(wide(), 0)
		add_child(over)
		Side.picture(over, face, 104.0, wide())
		Side.word(over, who, 27, Paper.NIGHT_INK, true)

	## Dealt: it comes up in its turn.
	func deal(at: float, special: bool = false) -> void:
		var goal: float = col.modulate.a
		col.modulate.a = 0.0
		col.position.y += 16.0
		var tw: Tween = create_tween().set_parallel()
		Motion.ease_fade(tw, col, "modulate:a", goal, 0.24).set_delay(at)
		Motion.ease_pop(tw, col, "position:y", 10.0, 0.3).set_delay(at)
		if special:
			tw.tween_callback(func() -> void: Sound.seal(true)).set_delay(at + 0.2)

	func _ready() -> void:
		_away = Side.word(col, "Banish", 26, Paper.NIGHT_INK, true)
		_away.visible = banish

	func _process(d: float) -> void:
		var want: float = 1.0 if (is_hovered() or has_focus()) and (live or banish) else 0.0
		if absf(_hot - want) < 0.005:
			return
		_hot = lerpf(_hot, want, Motion.hover_k(d))
		if absf(_hot - want) < 0.01:
			_hot = want
		if pic != null:
			pic.scale = Vector2.ONE * (1.0 + 0.06 * _hot)
		queue_redraw()

	func _draw() -> void:
		var a: float = 0.12 * _hot
		var c: Color = Side.ink(true)
		if banish:
			c = Dossier.HARM
			a = 0.16 + 0.14 * _hot
		if a > 0.0:
			Side.slip(self, PackedVector2Array([Vector2(0, 5), Vector2(size.x - 7, 0), Vector2(size.x, size.y - 5), Vector2(6, size.y)]), Color(c, a))


## A RAID'S CRATE, at the end of a raid won alone: it opens on the water with
## what it held. Up until it is taken aboard. (A crew's is crew_spoils.gd.)
class Crate:
	extends Control
	signal done
	var raid: String = ""
	var coin: float = 0.0
	var items: Array = []
	var iron: float = 0.0
	## Playing itself (a film, the soak): a moment, then on.
	var auto: bool = false
	var _over: bool = false
	var _btn: Side.Tag

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		theme = UiTheme.make()
		Motion.scrim_in(Side.sea(self, 0.34, Vector2(0.5, 0.45), true))
		var v: VBoxContainer = Side.show_col(self)
		v.offset_top = 40
		Side.fit(Side.word(v, raid, 56, Paper.NIGHT_INK, true), 1300.0, 56)
		var rest: Array = []
		if iron > 0.0:
			rest.append([str(int(iron)), "iron for the Homestead"])
		var all_in: float = load("res://game/rewards.gd").opened(v, Skipper.tex("goldcrateclosed.png"), Skipper.tex("goldcrateopen.png"), coin, rest, items, true)
		_btn = Side.Tag.new("Take it aboard")
		_btn.pressed.connect(close)
		v.add_child(_btn)
		_btn.modulate.a = 0.0
		var tw: Tween = _btn.create_tween()
		tw.tween_interval(minf(all_in, 2.6))
		Motion.ease_fade(tw, _btn, "modulate:a", 1.0, 0.2)
		if auto:
			get_tree().create_timer(all_in + 1.2).timeout.connect(close)

	func _unhandled_input(e: InputEvent) -> void:
		if e.is_action_pressed("fish_back") or e.is_action_pressed("ui_accept"):
			get_viewport().set_input_as_handled()
			close()

	func close() -> void:
		if _over:
			return
		_over = true
		Sound.plip()
		var tw: Tween = create_tween()
		Motion.ease_fade(tw, self, "modulate:a", 0.0, 0.2)
		tw.tween_callback(func() -> void:
			done.emit()
			queue_free())
