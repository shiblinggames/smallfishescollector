class_name ResultCard
extends VBoxContainer
## THE CATCH, LARGE (the everyday catch is the note, FishingLoop._catch_note;
## this stands for one with something to decide, the Wormhole's). No panel
## (Kong, 2026-12-28): the fish straight on the water with the light of how
## rare it is, its name, what it measures, large numbers, and the buttons. The
## golden shader is the only gold on a golden.
##
## A rarer catch lands harder (the "punch": golden and Ancient 1, legendary
## 0.85, epic 0.6, rare 0.32, a personal best 0.5, a jackpot 0.6).

signal cast_again
signal closed
signal wormhole

const RARITY_NAMES: Array[String] = ["Common", "Uncommon", "Rare", "Epic", "Legendary"]
const WIDE: float = 560.0

var _punch: float = 0.0
var _beats: Array[Control] = []
var _note: Label
var _worm: Side.Tag


func _init() -> void:
	custom_minimum_size = Vector2(WIDE, 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 0)


static func fish_art_path(fish_name: String) -> String:
	var slug: String = fish_name.to_lower().replace(" ", "-")
	var clean: String = ""
	for ch: String in slug:
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "-":
			clean += ch
	return "res://art/fish/%s.png" % clean


## How rare, as light behind a fish on the water. Keys as Side.SHINE.
static func shine(pic: Control, rarity: int, golden: bool = false, ancient: bool = false, big: bool = false) -> void:
	if golden:
		Side.shine(pic, "legendary", false, big, Kit.GOLD)
	elif ancient:
		Side.shine(pic, "legendary", false, big, Kit.rarity("ancient"))
	else:
		Side.shine(pic, ["common", "uncommon", "rare", "epic", "legendary"][rarity - 1], false, big)


## A fish landed. `r` is reelIn's result, `shot` what the cast rolled (the
## jackpot, the double, the Locked-In haul).
func show_fish(r: Dictionary, perfect: bool, shot: Dictionary) -> void:
	var fish: Dictionary = r["fish"]
	var ancient: bool = fish["habitat"] == "ancient_deep" and Js.num(fish.get("sell_value")) == 0.0
	var golden: bool = r.get("isShiny") == true
	var rarity: int = clampi(int(Js.num(fish.get("bite_rarity"))), 1, 5)
	_punch = 1.0 if golden or ancient else [0.0, 0.0, 0.32, 0.6, 0.85][rarity - 1]
	if r.get("isPB") == true and r.get("previousBest") != null:
		_punch = maxf(_punch, 0.5)
	var jackpot: float = float(shot.get("jackpotMult", 1.0))
	if jackpot > 1.0:
		_punch = maxf(_punch, 0.6)

	var art_path: String = fish_art_path(fish["name"])
	if ResourceLoader.exists(art_path):
		var pic: TextureRect = Side.picture(self, Skipper.tex(art_path.trim_prefix("res://art/")), 210.0)
		shine(pic, rarity, golden, ancient, true)
		if golden:
			var m: ShaderMaterial = ShaderMaterial.new()
			m.shader = preload("res://game/golden.gdshader")
			pic.material = m
		Motion.arrive(pic, "m")
	_beats.append(Side.fit(Side.bare(Side.word(self, fish["name"], 54, Side.ink(true), true)), WIDE, 54, 30))

	# What it is and what it measures, the length counting up.
	var bits: Array[String] = ["Golden" if golden else ("Ancient" if ancient else RARITY_NAMES[rarity - 1])]
	if String(Js.nz(r.get("sizeTier"), "")) in ["trophy", "large"]:
		bits.append(String(r["sizeTier"]).capitalize())
	var size_in: float = float(r.get("sizeIn", 0.0))
	var line: Label = Side.bare(Side.word(self, Kit.SEP.join(PackedStringArray(bits)), 27, Side.ink(true), true, "read"))
	_beats.append(line)
	if size_in > 0.0 and not golden:
		var stem: String = line.text + Kit.SEP
		var best: String = ""
		if r.get("isPB") == true and not ancient:
			best = Kit.SEP + "your best" + (" by %.1f in" % (size_in - float(r["previousBest"])) if r.get("previousBest") != null else "")
		Motion.count(line, 0.0, size_in, func(v: float) -> void:
			line.text = stem + FishingHud.length_text(v) + best)

	# The numbers.
	_space(6)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 44)
	add_child(row)
	_beats.append(row)
	if not ancient:
		_number(row, Js.num(fish.get("sell_value")), "%s ⟡", "what it sells for", Paper.NIGHT_GOLD)
	var xp: Control = _number(row, float(r.get("xpGained", 0.0)), "+%s", "XP", Side.ink(true))
	if jackpot > 1.0:
		_number(row, jackpot, "×%s", "Jackpot", Side.ink(true))
	elif shot.get("doubleCatch") == true:
		_number(row, 2.0, "×%s", "Double", Side.ink(true))
	elif float(shot.get("catchQty", 1.0)) > 1.0:
		_number(row, float(r.get("catchQty", 1.0)), "×%s", "Haul", Side.ink(true))

	# The news, plainly.
	var more: Array[String] = []
	if Js.num(r.get("perfectBonusXP")) > 0.0:
		more.append("+%s of that for the perfect" % Js.thousands(Js.round(float(r["perfectBonusXP"]))))
	if Js.num(r.get("xpStreak")) > 0.0:
		more.append("+%s for a streak of %d" % [Js.thousands(Js.round(float(r["xpStreak"]))), int(r.get("perfectStreak", 1.0))])
	var notes: Array[String] = []
	# How the XP adds up, and the bait kept, are on the XP's hover.
	var small: String = ", ".join(PackedStringArray(more)) + "." if not more.is_empty() else ""
	if r.get("baitSaved") == true:
		small += ("\n" if small != "" else "") + "The bait survived."
	small = Side.hush(xp, small)
	if small != "":
		notes.append(small)
	if golden:
		var msgs: Array = Rules.data()["shinyMessages"]
		notes.append(String(msgs[randi() % msgs.size()]).replace("{fish}", fish["name"]))
	elif r.get("isNewSpecies") == true:
		notes.append("New species. Logged.")
	if ancient and r.get("isNewSpecies") == true:
		notes.append("Ancient %d of 6 revealed." % int(r.get("ancientCount", 0)))
	if r.get("vigilRankUp") != null:
		var up: Dictionary = r["vigilRankUp"]
		notes.append("Vigil %s. Rank %d to %d." % [["", "I", "II", "III", "IV", "V"][int(up["to"])], int(up["from"]), int(up["to"])])
	if r.has("waitingOn"):
		var names: Array[String] = []
		for w: Dictionary in r["waitingOn"]:
			names.append(w["short"])
		notes.append("%s %s waiting on this one. Sail it over." % [" and ".join(names), "is" if names.size() == 1 else "are"])
	if not notes.is_empty():
		_space(4)
		_beats.append(Side.bare(Side.word(self, "\n".join(PackedStringArray(notes)), 25, Side.ink(true), true, "read", true)))
	_buttons(r.get("wormhole") == true and not golden)
	_arrive()


func _space(h: float) -> void:
	var g: Control = Control.new()
	g.custom_minimum_size = Vector2(0, h)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(g)


func _number(row: Control, n: float, how: String, what: String, col: Color) -> Control:
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.alignment = BoxContainer.ALIGNMENT_END
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(v)
	var l: Label = Side.bare(Side.word(v, how % Js.thousands(Js.round(n)), 46, col, true))
	Side.bare(Side.word(v, what, 24, Side.ink(true), true, "read"))
	Motion.count(l, 0.0, n, func(x: float) -> void: l.text = how % Js.thousands(Js.round(x)))
	return v


## The wormhole's answer, under the catch (which itself stays as it was).
func set_note(text: String) -> void:
	_note.text = text
	_note.visible = true
	if _worm != null:
		_worm.visible = false


func _buttons(show_worm: bool) -> void:
	_note = Side.bare(Side.word(self, "", 25, SideMenu.GOOD, true, "read", true))
	_note.visible = false
	_space(14)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 18)
	add_child(row)
	var shut: Side.Tag = _tag(row, "Close", true, func() -> void: closed.emit())
	shut.tooltip_text = "Back to the sea"
	if show_worm:
		_worm = _tag(row, "Wormhole", true, func() -> void: wormhole.emit())
		_worm.tooltip_text = "Reroll this catch into another fish"
	_tag(row, "Cast again", false, func() -> void: cast_again.emit()).grab_focus.call_deferred()


func _tag(row: Control, t: String, quiet: bool, press: Callable) -> Side.Tag:
	var b: Side.Tag = Side.Tag.new(t, true, true, quiet)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(press)
	row.add_child(b)
	return b


## In order from the top, a rarer catch landing harder.
func _arrive() -> void:
	modulate.a = 0.0
	for b: Control in _beats:
		b.modulate.a = 0.0
	if not is_inside_tree():
		await tree_entered
	await get_tree().process_frame
	if not is_instance_valid(self) or is_queued_for_deletion():
		return
	pivot_offset = size / 2.0
	scale = Vector2.ONE * (1.0 - 0.09 * _punch)
	var tw: Tween = create_tween().set_parallel(true)
	Motion.ease_fade(tw, self, "modulate:a", 1.0, 0.18)
	tw.tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK if _punch > 0.0 else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i: int in _beats.size():
		var bt: Tween = create_tween()
		bt.tween_interval(0.08 + 0.07 * i)
		Motion.ease_fade(bt, _beats[i], "modulate:a", 1.0, 0.22)
