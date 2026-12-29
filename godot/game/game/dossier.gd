class_name Dossier
extends SideMenu
## A FIGHTER'S STAT CARD: the one layout the enemy's card and the captain's
## share, with no panel (game/side_menu.gd, 2026-12-28; before that a boxed
## page). RIGHT, on the
## sea, the fighter large with the hull under them and the numbers large.
## LEFT, on the dark field, the name and then each thing it does, wears or
## carries as a PICTURE with its words beside it. Colour is kept for meaning
## (the hull's bar, gold for a warning to answer).
##
## Its colours are also what the fight's log and the gauntlet's cards write in.

const FILL: Color = Paper.NIGHT_PAPER_DEEP
const ART_FILL: Color = Paper.NIGHT_PAPER
const INK: Color = Paper.NIGHT_INK
const SOFT: Color = Paper.NIGHT_INK_SOFT
const FAINT: Color = Paper.NIGHT_INK_FAINT
const HAIR: Color = Paper.NIGHT_HAIR
const HARM: Color = Kit.HARM
const HELP: Color = Kit.HELP
const WARN: Color = Kit.CAUTION

## What a status, or anything a fighter does, looks like.
const PIC: Dictionary = {
	# Statuses.
	"weaken": "gauntlet/boons/chainshot", "feeble": "gauntlet/synergies/hull_render", "marked": "gauntlet/curses/the_mark",
	"slowed": "perk_anchor", "silence": "stop_lock", "corrode": "gauntlet/synergies/sapping_fire", "fortify": "gauntlet/boons/reinforced_hull",
	"enrage": "gauntlet/boons/wounded_fury", "regen": "perk_bandage", "blinded": "gauntlet/curses/inkfall", "narrowed": "gauntlet/curses/narrowed_sights",
	"burn": "gauntlet/boons/wildfire", "frozen": "gauntlet/boons/permafrost", "snare": "perk_net", "ward": "gauntlet/boons/ghostward",
	"brace": "gauntlet/bonds/bond_shield_wall", "aegis": "forge_thelastwall", "repossessed": "gauntlet/extras/contract",
	# What meddles with the aim bar.
	"decoys": "gauntlet/curses/false_colours", "hardened": "gauntlet/synergies/iron_bulwark", "squall": "gauntlet/boons/stormward",
	# What an enemy does.
	"dr": "gauntlet/boons/ironhide", "fog": "gauntlet/curses/sounding_fog", "drift": "gauntlet/curses/all_or_nothing", "parry": "gauntlet/synergies/riposte_wall",
	"bite": "gauntlet/curses/bloodscent", "ultimate": "gauntlet/boons/broadside_mastery", "flares": "gauntlet/curses/flare_storm", "special": "gauntlet/boons/hexshot",
	# Its part in a pack.
	"shieldwright": "gauntlet/curses/the_warding", "sawbones": "gauntlet/synergies/field_hospital", "hexer": "gauntlet/boons/hexshot",
	"rallier": "gauntlet/synergies/rally_the_line", "breakwater": "gauntlet/bonds/bond_shield_wall", "spotter": "gauntlet/bonds/bond_spotters_mark",
	"hammer_anvil": "perk_anvil", "shield_sword": "gauntlet/boons/cutlass_guard", "called_shot": "gauntlet/synergies/bullseye",
	"war_drums": "wardrum", "field_surgeon": "gauntlet/bonds/bond_surgeons_hand",
	# An elite's affix.
	"ledger": "perk_log", "ironclad": "gauntlet/synergies/iron_bulwark", "vampiric": "gauntlet/curses/bloodthirst", "volatile": "gauntlet/synergies/powder_keg",
	"fleet": "gauntlet/boons/following_sea", "frenzied": "gauntlet/synergies/feeding_frenzy", "reflective": "gauntlet/synergies/return_to_sender",
	"resilient": "gauntlet/extras/patch_hull", "marksman": "gauntlet/curses/sharpshooters", "scorching": "gauntlet/synergies/feed_the_fire",
	"glacial": "gauntlet/boons/cold_fury", "riposte": "gauntlet/synergies/riposte_wall", "yawing": "gauntlet/curses/roiling_sea", "warded": "gauntlet/boons/ghostward",
	# A captain's.
	"tide": "gauntlet/boons/rising_tide",
}

## The fighter, large; a captain's avatar over their ship ({} for an enemy).
var art: Texture2D
var who: Dictionary = {}
var called: String = ""
var lead: String = ""
var title: String = ""
var hull: float = 0.0
var hull_max: float = 1.0
var shield: float = 0.0
var hull_col: Color = HARM
## [[figure, word], ...]
var figures: Array = []
## A plain line under the numbers.
var foot: String = ""


func _init() -> void:
	night = true
	wide = 780.0


func _ready() -> void:
	heading = title
	super._ready()
	if _plain():
		_field.hide()
		_right.offset_left = 0.0


## A plain fighter, with nothing to say on the field: no field, and they stand
## in the middle with their name under them.
func _plain() -> bool:
	return false


static func pic(key: String) -> Texture2D:
	return Skipper.tex("%s.png" % PIC[key]) if PIC.has(key) else null


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	if lead != "":
		_words_in(box, lead, 23, Side.soft(true))
	_content(box)
	_stand(v)


## What the field says of them.
func _content(_box: VBoxContainer) -> void:
	pass


# ── On the water ──────────────────────────────────────────────────────────────

func _stand(v: VBoxContainer) -> void:
	if not who.is_empty():
		var b: Control = Avatar.bust(who, 170.0)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(b)
		Side.word(v, called, 34, Side.ink(true), true)
	if art != null:
		_picture(v, art, 0.29 if not who.is_empty() else (0.42 if _plain() else 0.47))
	if _plain():
		Side.word(v, title, 60, Side.ink(true), true)
		_words(v, lead, 22)
	_field.gap(4, v)
	var row: HBoxContainer = _row(v, 12)
	Side.word(row, "%s / %s" % [Js.thousands(hull), Js.thousands(hull_max)], 46, Side.ink(true), true)
	Side.word(row, "hull", 26, Side.ink(true), true, "read").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if shield > 0.0:
		Side.word(row, "+%d shield" % int(shield), 28, BattleLook.SHIELD.lightened(0.25), true).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bar: HullBar = HullBar.new()
	bar.d = self
	bar.custom_minimum_size = Vector2(440, 20)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bar)
	_field.gap(8, v)
	var each: int = 3 if figures.size() > 4 else 4
	for i: int in range(0, figures.size(), each):
		Side.numbers(v, figures.slice(i, i + each), 40)
	if foot != "":
		_field.gap(8, v)
		_words(v, foot, 22)


# ── In the field ──────────────────────────────────────────────────────────────

func _words_in(box: Control, t: String, px: int, col: Color) -> Label:
	return Side.word(_field.pad(0, box), t, px, col, false, "read", true)


## One thing: its picture (or a large figure where there is none), its name
## with what kind of thing it is, and what it does. more: [words, colour] lines
## after that. back: it stands back (an order already given). kind_col: what
## its picture stands on (_kind).
func _one(box: VBoxContainer, tex: Texture2D, name: String, kind: String, desc: String, figure: String = "", more: Array = [], back: bool = false, kind_col: Variant = null) -> void:
	_field.gap(8, box)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_field.pad(0, box).add_child(h)
	if figure != "":
		var f: Label = Side.word(h, figure, 38, Side.ink(true))
		f.custom_minimum_size = Vector2(92, 0)
		f.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		f.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	else:
		var p: TextureRect = Side.picture(h, tex, 84.0, 92.0)
		p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		if kind_col is Color:
			Side.backed(p, kind_col)
	var t: VBoxContainer = VBoxContainer.new()
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.alignment = BoxContainer.ALIGNMENT_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_theme_constant_override("separation", 1)
	h.add_child(t)
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	t.add_child(top)
	Side.word(top, name, 27, Side.ink(true))
	if kind != "":
		Side.give(Side.word(top, kind, 20, Side.soft(true), false, "read")).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if desc != "":
		Side.word(t, desc, 21, Side.soft(true), false, "read", true)
	for o: Array in more:
		Side.word(t, str(o[0]), 21, o[1], false, "read", true)
	if back:
		h.modulate.a = 0.5
	_field.gap(8, box)


## What is on a ship: blue if it helps that ship, red if it hurts it.
static func _kind(id: String) -> Color:
	return Side.HELPS if EnemyCard.helps(id) else Side.HURTS


## A shelf of pictures; the one picked says what it does under them. things:
## [{ key, tex, name, sub, shine, does, back }, ...]
func _shelf_of(box: VBoxContainer, things: Array, cols: int = 3) -> void:
	var g: GridContainer = _shelf(box, cols)
	for o: Dictionary in things:
		var key: String = str(o["key"])
		var r: Side.Row = _thing(g, 142.0, key == _picks.get(_tab), o["tex"], str(o["name"]), str(o.get("sub", "")), str(o.get("shine", "")), func() -> void: _choose(key))
		if o.get("back", false):
			(r.get_meta("pic") as Control).modulate.a = 0.4
	for o: Dictionary in things:
		if str(o["key"]) == str(_picks.get(_tab)):
			_field.gap(6, box)
			_words_in(box, str(o["does"]), 22, Side.ink(true))


class HullBar:
	extends Control
	var d: Dossier

	func _draw() -> void:
		var y: float = 7.0
		var h: float = size.y - y
		Side.slip(self, PackedVector2Array([Vector2(0, y + 2), Vector2(size.x, y), Vector2(size.x - 2, y + h - 2), Vector2(2, y + h)]), Color(0.02, 0.07, 0.1, 0.72))
		var fr: float = clampf(d.hull / maxf(1.0, d.hull_max), 0.0, 1.0)
		if fr > 0.0:
			var w: float = maxf(6.0, size.x * fr)
			Side.slip(self, PackedVector2Array([Vector2(0, y + 2), Vector2(w, y + 2.0 - 2.0 * fr), Vector2(w - 2, y + h - 2), Vector2(2, y + h)]), d.hull_col)
		if d.shield > 0.0:
			draw_rect(Rect2(0, 0, size.x * clampf(d.shield / maxf(1.0, d.hull_max), 0.0, 1.0), 4), BattleLook.SHIELD)
