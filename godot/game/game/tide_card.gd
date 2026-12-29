class_name TideCard
extends Control
## A TIDE TURNS between fights (the web's TideModal): what the sea threw up,
## straight on the water the fight was on (softened; no panel), and two or
## three ways to take it, side by side: what it gives on a blue slip, what it costs
## on a red one, over the button that takes it (or 1 to 3). The Throne's reprieve
## before its boss comes the same way. chosen(id).

signal chosen(choice_id: String)

const Rewards = preload("res://game/rewards.gd")

var tide: Dictionary = {}
var eyebrow: String = "A TIDE TURNS"
var _picked: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.make()
	Motion.scrim_in(Side.sea(self, 0.36, Vector2(0.5, 0.45), true))
	var v: VBoxContainer = Side.show_col(self)
	v.add_theme_constant_override("separation", 14)
	Side.fit(Side.word(v, str(tide.get("title", "")), 72, Paper.NIGHT_INK, true), 1300.0, 72)
	Rewards.say(v, Rewards.sentences(str(tide.get("flavor", ""))), 27, 900.0, Side.soft(true))
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, 26)
	v.add_child(gap)
	var choices: Array = Js.list(tide.get("choices"))
	var row: HBoxContainer = Rewards.row(v, 56)
	for k: int in choices.size():
		_choice(row, choices[k], k)
	v.modulate.a = 0.0
	Motion.ease_fade(create_tween(), v, "modulate:a", 1.0, 0.3)
	Sound.bell()


func _choice(row: Control, c: Dictionary, k: int) -> void:
	var one: VBoxContainer = VBoxContainer.new()
	one.custom_minimum_size = Vector2(390, 0)
	one.add_theme_constant_override("separation", 12)
	row.add_child(one)
	var lines: VBoxContainer = VBoxContainer.new()
	lines.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", 8)
	one.add_child(lines)
	var fx: Array = Js.list(c.get("effects"))
	var said: Array = lines_of(str(c.get("description", "")), fx.size())
	for i: int in said.size():
		var tone: String = tone_of(fx[i]) if i < fx.size() else ""
		if tone in ["good", "bad"]:
			lines.add_child(Rewards.Strip.new(said[i], Rewards.POWER if tone == "good" else Rewards.CURSE))
		else:
			Side.word(lines, said[i], 25, Side.soft(true), true, "read", true)
	var b: Side.Tag = Side.Tag.new(str(c.get("label", "")))
	# A long one is written smaller, so the three stay in a row.
	b.add_theme_font_size_override("font_size", 25)
	b.tooltip_text = "Or press %d" % (k + 1)
	b.pressed.connect(func() -> void: _pick(str(c["id"])))
	one.add_child(b)


## What it does, a line for each thing: the rules write them as sentences,
## what helps first; the reasons between are kept with what they explain.
static func lines_of(t: String, n: int) -> Array:
	var parts: Array = []
	for p: String in Rewards.sentences(t).split(". "):
		if p.strip_edges() != "":
			parts.append(p.strip_edges().trim_suffix("."))
	if n <= 1 or parts.size() <= 1:
		return [". ".join(PackedStringArray(parts))]
	# Two things: the first line is what helps, the last what it costs.
	var rest: Array = parts.slice(1)
	return [parts[0], rest[rest.size() - 1]] if rest.size() > 0 else parts


func _pick(id: String) -> void:
	if _picked:
		return
	_picked = true
	Sound.seal(true)
	Rumble.tap(12)
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	await tw.finished
	chosen.emit(id)
	queue_free()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo:
		var k: int = (e as InputEventKey).keycode - KEY_1
		var ch: Array = Js.list(tide.get("choices"))
		if k >= 0 and k < ch.size():
			get_viewport().set_input_as_handled()
			_pick(str(ch[k]["id"]))


## effectTone: is this effect a boon, a cost, or neither?
static func tone_of(e: Dictionary) -> String:
	var k: String = str(e.get("kind", ""))
	match k:
		"damageMult", "fireDmgMult", "volleyDmgMult", "bossDamageMult", "bossVolleyDmgMult", "critZoneScale":
			return "good" if float(e["mult"]) > 1.0 else ("bad" if float(e["mult"]) < 1.0 else "neutral")
		"incomingDmgMult", "enemyHpScale":
			return "good" if float(e["mult"]) < 1.0 else ("bad" if float(e["mult"]) > 1.0 else "neutral")
		"critChanceBonus", "dodgeBonus":
			return "good" if float(e["chance"]) > 0.0 else ("bad" if float(e["chance"]) < 0.0 else "neutral")
		"instantHealPct":
			return "good" if float(e["pct"]) > 0.0 else "neutral"
		"startHpPctDelta":
			return "good" if float(e["pct"]) > 0.0 else ("bad" if float(e["pct"]) < 0.0 else "neutral")
		"startOfFightHealPct":
			return "good" if float(e["pctMax"]) > 0.0 else "neutral"
		"instantHeal", "speedDelta", "doubloonsAtRaidEnd":
			return "good" if float(e["n"]) > 0.0 else ("bad" if float(e["n"]) < 0.0 else "neutral")
		"fullHeal", "guaranteedDodge", "reloadProc", "refreshAbility":
			return "good"
		"startCharges":
			return "good" if float(e["n"]) > 0.0 else "bad"
	return "neutral"
