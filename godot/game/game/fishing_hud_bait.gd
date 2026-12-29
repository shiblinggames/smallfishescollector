extends RefCounted
## Part of FishingHud: THE BAIT PICKER over the Bait button. Split out of
## game/fishing_hud.gd on 2026-10-10 for size; the HUD forwards
## _toggle_bait_picker().

## The HUD the picker rises on.
var h: FishingHud


func _init(hud: FishingHud) -> void:
	h = hud


var _picker: Control
## The words over the baits.
var _about: VBoxContainer


## THE BAIT PICKER (redrawn 2026-12-28, no box): every bait aboard stands on the
## sea over the bar as a large picture with its count, the one on the line on a
## cream slip; over them, the name of the one pointed at (or on) and what it
## does as large numbers. Press one to put it on; press anywhere else to close.
func _toggle_bait_picker() -> void:
	if _picker != null and is_instance_valid(_picker):
		_close_picker()
		return
	if h.phase != "idle" and h.phase != "result":
		h.toast("Bait goes on before the cast")
		return
	var held: Array = h.session.baits()
	if held.is_empty():
		h.toast(NextStep.no_bait(h.session.profile()))
		return
	_picker = Control.new()
	_picker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picker.mouse_filter = Control.MOUSE_FILTER_STOP
	_picker.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and _picker != null:
			_close_picker())
	h.add_child(_picker)
	# The water darkens toward the foot, so all of it reads on any sea.
	var shade: TextureRect = TextureRect.new()
	var gt: GradientTexture2D = GradientTexture2D.new()
	var g: Gradient = Gradient.new()
	g.set_color(0, Color(Side.OUTLINE, 0.0))
	g.set_color(1, Color(Side.OUTLINE, 0.86))
	g.add_point(0.45, Color(Side.OUTLINE, 0.62))
	gt.gradient = g
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 128
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	shade.offset_top = -470.0
	_picker.add_child(shade)
	shade.modulate.a = 0.0
	Motion.ease_fade(shade.create_tween(), shade, "modulate:a", 1.0, 0.15)
	var card: VBoxContainer = VBoxContainer.new()
	card.name = "Card"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_constant_override("separation", 6)
	card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.offset_bottom = h._m_bait.global_position.y - h.global_position.y - h.size.y - 14.0
	_picker.add_child(card)
	_about = VBoxContainer.new()
	_about.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_about.alignment = BoxContainer.ALIGNMENT_END
	_about.custom_minimum_size = Vector2(0, 150)
	_about.add_theme_constant_override("separation", 0)
	card.add_child(_about)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	var on: Array = held[0]
	for b: Array in held:
		if b[0] == h._bait:
			on = b
	var wide: float = minf(138.0, (h.size.x - 80.0) / held.size() - 10.0)
	for b: Array in held:
		var t: Bait = Bait.new(Skipper.tex(Rules.bait(b[0]).get("imageUrl")), "×%s" % Js.thousands(float(b[2])), b[0] == h._bait, wide)
		t.set_meta("bait", b[0])
		for sg: Signal in [t.mouse_entered, t.focus_entered]:
			sg.connect(_tell.bind(b))
		for sg2: Signal in [t.mouse_exited, t.focus_exited]:
			sg2.connect(_tell.bind(on))
		t.pressed.connect(func() -> void:
			h.set_bait(b[0])
			Rumble.tap(8)
			# Said where it happened: the bait pops on the Bait button.
			_pop_bait()
			if _picker != null:
				_close_picker())
		row.add_child(t)
	_tell(on)
	# Unseen until it is measured and placed.
	card.modulate.a = 0.0
	await h.get_tree().process_frame
	if _picker == null or not is_instance_valid(_picker) or not is_instance_valid(card):
		return
	card.position.y += 10.0
	var tw: Tween = card.create_tween().set_parallel()
	Motion.ease_fade(tw, card, "modulate:a", 1.0, 0.15)
	Motion.ease_rise(tw, card, "position:y", card.position.y - 10.0, 0.18)


## The words over the baits: this one's name and what it does.
func _tell(b: Array) -> void:
	if _picker == null or _about == null or not is_instance_valid(_about):
		return
	for c: Node in _about.get_children():
		_about.remove_child(c)
		c.queue_free()
	var def: Dictionary = Rules.bait(b[0])
	Side.word(_about, str(b[1]), 38, Side.ink(true), true)
	var does: Array = []
	var faster: float = 1.0 - float(def.get("waitMult", 1.0))
	if faster > 0.001:
		does.append(["%d%%" % int(round(faster * 100.0)), "faster bites"])
	var bonus: float = Js.num(def.get("catchZoneBonus"))
	if bonus > 0.0:
		does.append(["+%d°" % int(bonus), "wider catch zone"])
	if does.is_empty():
		Side.word(_about, "Plain, honest bait", 26, Side.soft(true), true, "read")
	else:
		Side.numbers(_about, does, 42)


## The picker goes: input stops at once, it fades and drops 6px, then is freed.
func _close_picker() -> void:
	var pk: Control = _picker
	_picker = null
	if pk == null or not is_instance_valid(pk):
		return
	pk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card: Control = pk.get_node_or_null("Card")
	if card == null or not pk.is_inside_tree():
		pk.queue_free()
		return
	var tw: Tween = pk.create_tween().set_parallel()
	Motion.ease_exit(tw, pk, "modulate:a", 0.0, 0.12)
	Motion.ease_exit(tw, card, "position:y", card.position.y + 6.0, 0.12)
	tw.chain().tween_callback(pk.queue_free)


## The bait just put on pops on the Bait button.
func _pop_bait() -> void:
	if h._bait_icon == null or not h._bait_icon.is_inside_tree():
		return
	h._bait_icon.pivot_offset = h._bait_icon.size / 2.0
	h._bait_icon.scale = Vector2.ONE * 1.16
	Motion.ease_pop(h._bait_icon.create_tween(), h._bait_icon, "scale", Vector2.ONE, 0.22)


## One bait: its picture and how many, straight on the sea; the one on the line
## stands on a cream slip.
class Bait:
	extends Button
	var on: bool
	var _pic: TextureRect
	var _hot: float = 0.0

	func _init(tex: Texture2D, count: String, chosen: bool, wide: float) -> void:
		on = chosen
		flat = true
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(wide, wide + 26.0)
		for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		_pic = TextureRect.new()
		_pic.texture = tex
		_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pic.position = Vector2(14, 10)
		_pic.size = Vector2(wide - 28.0, wide - 22.0)
		_pic.pivot_offset = _pic.size / 2.0
		add_child(_pic)
		var n: Label = Side.word(self, count, 26, Side.ink(not chosen), not chosen, "title")
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		n.offset_top = -40.0
		n.offset_bottom = -4.0

	func _process(delta: float) -> void:
		var want: float = 1.0 if is_hovered() or has_focus() else 0.0
		if _hot == want:
			return
		_hot = move_toward(_hot, want, delta * 9.0)
		_pic.scale = Vector2.ONE * (1.0 + 0.09 * _hot)
		queue_redraw()

	func _draw() -> void:
		var c: Color = Side.bar(true) if on else Color(Side.ink(true), 0.14 * _hot)
		if c.a > 0.0:
			Side.slip(self, PackedVector2Array([Vector2(3, 2), Vector2(size.x, 0), Vector2(size.x - 3, size.y - 1), Vector2(0, size.y)]), c)
