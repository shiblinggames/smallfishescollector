class_name ChapterCard
extends Control
## A CHAPTER OF THE LONG CAST, opening or closed (Kong, 2026-10-02: the
## campaign as the main story). ONE FLAT BAND OF CREAM ACROSS THE SCREEN
## (2026-12-29; it was a framed sheet with small red capitals and faint
## words): the painting of that chapter's water fills its left half, laid in
## with a broad brush (port_art/longcast/<band>; fx/wash_bloom), and beside it which
## chapter, its name inked in left to right, and what it is about. Closing, the
## jobs done and the XP they paid as numbers. Any press goes on.

signal finished

const TALL: float = 560.0
## How much of the band the painting takes.
const PIC: float = 0.54

var chapter: Dictionary = {}
var closing: bool = false
var _sheet: Control
var _ready_at: float = 0.0
var _t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.make()
	var shade: ColorRect = Kit.scrim(self)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet = Control.new()
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	_sheet.offset_top = -TALL / 2.0
	_sheet.offset_bottom = TALL / 2.0
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(func() -> void:
		var w: float = _sheet.size.x
		Side.slip(_sheet, PackedVector2Array([Vector2(-4, 12), Vector2(w + 4, 0), Vector2(w + 4, TALL - 10), Vector2(-4, TALL)]), Side.paper(false)))
	add_child(_sheet)
	var wash: ShaderMaterial = null
	var pic_tex: Texture2D = Skipper.tex("longcast/%s.jpg" % str(chapter.get("band", "")))
	if pic_tex != null:
		var pic: TextureRect = TextureRect.new()
		pic.texture = pic_tex
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pic.anchor_right = PIC
		pic.offset_top = 14.0
		pic.offset_bottom = -4.0
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wash = ShaderMaterial.new()
		wash.shader = preload("res://game/fx/wash_bloom.gdshader")
		wash.set_shader_parameter("progress", 0.0)
		pic.resized.connect(func() -> void: wash.set_shader_parameter("box", pic.size))
		pic.material = wash
		_sheet.add_child(pic)
		wash.set_shader_parameter("box", pic.size)
	var col: VBoxContainer = VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.anchor_left = PIC if wash != null else 0.3
	col.offset_left = 44.0
	col.offset_right = -60.0
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(col)
	var numeral: String = str(chapter.get("romanNumeral", ""))
	var which: String = "Chapter %s" % numeral if numeral != "" else "The last of it"
	var num: Label = Side.word(col, which + (", done" if closing else ""), 34, Side.soft(false))
	var title: Label = Side.fit(Side.word(col, str(chapter.get("title", "")), 68, Side.ink(false)), 590.0, 68, 40)
	var ink: ShaderMaterial = ShaderMaterial.new()
	ink.shader = preload("res://game/fx/ink_wipe.gdshader")
	ink.set_shader_parameter("progress", 0.0)
	title.material = ink
	var sub: Control
	if closing:
		var qs: Array = Finn.chapter_quests(str(chapter.get("id", "")))
		var xp: float = 0.0
		for q: Dictionary in qs:
			xp += float(q["xp"])
		var each: HBoxContainer = HBoxContainer.new()
		each.add_theme_constant_override("separation", 50)
		each.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(each)
		for o: Array in [[str(qs.size()), "job for Finn" if qs.size() == 1 else "jobs for Finn"], [Js.thousands(xp), "Fishing XP"]]:
			var one: VBoxContainer = VBoxContainer.new()
			one.add_theme_constant_override("separation", -4)
			one.mouse_filter = Control.MOUSE_FILTER_IGNORE
			each.add_child(one)
			for l: Label in [Side.word(one, o[0], 54, Side.ink(false)), Side.word(one, o[1], 26, Side.soft(false), false, "read")]:
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		sub = each
	else:
		sub = Side.word(col, str(chapter.get("subtitle", "")), 30, Side.ink(false), false, "read", true)
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, 12)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(gap)
	var go: Side.Tag = Side.Tag.new("Go on", false)
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	go.focus_mode = Control.FOCUS_NONE
	go.pressed.connect(_go)
	go.modulate.a = 0.0
	col.add_child(go)
	for l: Control in [num, title, sub]:
		if l is Label:
			(l as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	# In: the band laid down, the painting brushed in, the
	# name inked across, then what it is about.
	_sheet.modulate.a = 0.0
	sub.modulate.a = 0.0
	Sound.page()
	var tw: Tween = create_tween()
	tw.set_parallel()
	tw.tween_property(_sheet, "modulate:a", 1.0, 0.3)
	if wash != null:
		tw.tween_method(func(v: float) -> void: wash.set_shader_parameter("progress", v), 0.0, 1.0, 1.6).set_delay(0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		var w: float = title.get_theme_font("font").get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title.get_theme_font_size("font_size")).x
		ink.set_shader_parameter("box", Vector2(w, title.size.y))
		ink.set_shader_parameter("left", 0.0)).set_delay(0.05)
	tw.tween_method(func(v: float) -> void: ink.set_shader_parameter("progress", v), 0.0, 1.0, 0.75).set_delay(0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		Rumble.buzz([0, 30])
		if closing:
			Sound.chest(true)
		else:
			Sound.bell()).set_delay(1.15)
	tw.tween_property(sub, "modulate:a", 1.0, 0.5).set_delay(1.2)
	tw.tween_property(go, "modulate:a", 1.0, 0.4).set_delay(1.6)
	_ready_at = 1.6


func _process(delta: float) -> void:
	_t += delta


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		accept_event()
		_go()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("fish_back") or event.is_action_pressed("fish_act"):
		get_viewport().set_input_as_handled()
		_go()


func _go() -> void:
	if _t < _ready_at or is_queued_for_deletion():
		return
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.tween_callback(func() -> void:
		finished.emit()
		queue_free())
