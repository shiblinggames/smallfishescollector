class_name PromotionCard
extends Control
## A PROMOTION (lib/core/crew.ts checkPromotions; the web's promotion card): a
## crew's Special stepped up at Lv 10, 25, 40, 75 or 100, the one levelling
## moment that takes the screen. They stand large on the softened room they
## were in, their tier's marks filling to the new one, the Special's old words
## struck through over its new. No card, no seal. Press anywhere.

signal done

const Rewards = preload("res://game/rewards.gd")
const TIERS: Array = ["I", "II", "III", "IV", "V", "VI"]

var promo: Dictionary = {}
var _ready_to_go: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.make()
	Motion.scrim_in(Side.sea(self, 0.56, Vector2(0.5, 0.42), true))
	var v: VBoxContainer = Side.show_col(self)
	v.offset_top = 30
	var art: TextureRect = Side.picture(v, Skipper.tex(str(promo.get("art", "")).trim_prefix("/")), 380.0)
	Side.shine(art, "legendary", false, false, Paper.NIGHT_GOLD)
	Side.fit(Side.word(v, "%s is promoted" % promo.get("name", ""), 68, Paper.NIGHT_INK, true), 1300.0, 68)
	Side.word(v, "Level %d %s" % [int(Js.num(promo.get("level"))), promo.get("className", "")], 28, Side.soft(true), true, "read")
	var tier: int = TIERS.find(str(promo.get("tier", ""))) + 1
	if tier > 0:
		Side.pips(v, tier, maxi(tier, 5))
	if promo.get("from") != null:
		var old: Label = Rewards.say(v, Rewards.sentences(str(promo["from"])), 24, 1000.0, Side.soft(true))
		var strike: Control = Control.new()
		strike.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strike.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		strike.set_meta("k", 0.0)
		strike.draw.connect(func() -> void:
			var f: Font = old.get_theme_font("font")
			var fs: int = old.get_theme_font_size("font_size")
			var w: float = minf(old.size.x, f.get_string_size(old.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
			var n: int = maxi(1, old.get_line_count())
			for i: int in n:
				var y: float = old.size.y * (i + 0.56) / n
				var x: float = (old.size.x - w) / 2.0
				strike.draw_line(Vector2(x, y), Vector2(x + w * float(strike.get_meta("k")), y), Side.soft(true), 2.5, true))
		old.add_child(strike)
		var stw: Tween = strike.create_tween()
		stw.tween_interval(0.75)
		stw.tween_method(func(k: float) -> void:
			strike.set_meta("k", k)
			strike.queue_redraw(), 0.0, 1.0, 0.35).set_ease(Tween.EASE_OUT)
	var now: Label = Rewards.say(v, Rewards.sentences(str(promo.get("to", ""))), 32, 1000.0, Paper.NIGHT_GOLD)
	now.modulate.a = 0.0
	var ntw: Tween = now.create_tween()
	ntw.tween_interval(1.1)
	Motion.ease_fade(ntw, now, "modulate:a", 1.0, 0.3)
	# They step up out of the dark.
	art.pivot_offset = Vector2(700, 380)
	art.scale = Vector2(0.8, 0.8)
	v.modulate.a = 0.0
	var tw: Tween = create_tween().set_parallel()
	Motion.ease_pop(tw, art, "scale", Vector2.ONE, 0.5)
	Motion.ease_fade(tw, v, "modulate:a", 1.0, 0.2)
	tw.chain().tween_callback(func() -> void:
		Sound.seal(true)
		Rumble.buzz([0, 40, 30, 70])
		_ready_to_go = true)
	Sound.horn()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		accept_event()
		if _ready_to_go:
			_close()


func _unhandled_input(event: InputEvent) -> void:
	if _ready_to_go and (event.is_action_pressed("fish_back") or event.is_action_pressed("ui_accept")):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	if is_queued_for_deletion():
		return
	_ready_to_go = false
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func() -> void:
		done.emit()
		queue_free())
