extends Control
## THE SHARED SPOILS SHEET (ENDING TOGETHER, Kong, 2026-10-11): the end of a
## co-op raid (won or lost) and of a co-op dive (banked or lost) is one sheet,
## the captains side by side on the softened sea (no panel, no lines between
## them): each one's face, their doubloons large, their XP and Fathoms, and
## what they won as pictures in the light of its rarity; a captain who fled,
## sank, lost touch or was towed says so under their name. The loss is headed
## with what happened ("The line was broken at fight 3").
##
## Every number comes from the table's state (`spoils`, kept on the founder's
## game by game/raid_table.gd and game/gauntlet_pay.gd), so every captain sees
## the same sheet. It stays up until Continue; after that it says who it is
## still waiting on ("Waiting on Ben") until all have pressed it, or WAIT_MAX
## passes.
##
## Two homes: on the sea (this Control, opened by game/crew_ending.gd, for a
## raid's end and for a captain who followed a dive from outside it), and in
## the dive's own screen (game/gauntlet_overlay.gd), both built by fill().

signal closed

const Rewards = preload("res://game/rewards.gd")
## How long "Waiting on Ben" holds after Continue before the sheet goes anyway.
const WAIT_MAX: float = 10.0

var sea: Sea
## The founder's table this sheet follows (RaidTable or GauntletTable), and
## the op that reaches it.
var table: Node = null
var op: String = "raidTable"
var my_key: String = ""
## The state the sheet was opened from (its spoils are drawn once; later
## states only update who is still to press Continue).
var st: Dictionary = {}

var _page: Control
var _scrim: Control
var _btn: Button
var _wait_l: Label
var _pressed_ms: int = -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.make()
	_scrim = Side.sea(self, 0.4, Vector2(0.5, 0.5))
	Motion.scrim_in(_scrim)
	_page = Control.new()
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page)
	var foot: Array = fill(_page, Js.obj(st.get("spoils")), my_key, _press)
	_btn = foot[0]
	_wait_l = foot[1]
	if table != null:
		table.connect("changed", _on_table)
	_page.modulate.a = 0.0
	Motion.ease_fade(create_tween(), _page, "modulate:a", 1.0, 0.24)
	Sound.chest(true)


func _on_table(s: Dictionary) -> void:
	# Only the presses of this same run (a new raid called meanwhile replaces
	# the table's state; the sheet keeps its own copy and goes on its timer).
	if str(s.get("rid", "")) == str(st.get("rid", "")):
		st = s
		_paint_wait()


func _press() -> void:
	if _pressed_ms >= 0:
		return
	_pressed_ms = Time.get_ticks_msec()
	Sound.plip()
	if sea != null:
		sea.session.act(op, ["seen" if op == "raidTable" else "home"])
	# Marked here at once (the founder's answer comes back as a state).
	var given: Dictionary = _given().duplicate()
	given[my_key] = true
	_paint_wait(given)


## Who has pressed Continue: a raid's `seen`, a dive's end acks.
func _given() -> Dictionary:
	return Js.obj(st.get("seen" if op == "raidTable" else "acks"))


func _paint_wait(given: Dictionary = {}) -> void:
	if _pressed_ms < 0:
		return
	var g: Dictionary = given if not given.is_empty() else _given().merged({ my_key: true })
	var names: Array = waiting_names(Js.obj(st.get("spoils")), g, my_key)
	_btn.disabled = true
	if names.is_empty():
		_close()
		return
	_btn.visible = false
	_wait_l.text = "Waiting on %s" % BattleLook.join_names(names)
	_wait_l.visible = true


func _process(_delta: float) -> void:
	if _pressed_ms >= 0 and Time.get_ticks_msec() - _pressed_ms > int(WAIT_MAX * 1000.0):
		_close()


func _close() -> void:
	if Motion.closing(self):
		return
	if table != null and table.is_connected("changed", _on_table):
		table.disconnect("changed", _on_table)
	closed.emit()
	Motion.dismiss(self, _page, _scrim)


# ══ The pieces, shared with the dive's own sheet ═════════════════════════════

## The captains still to press Continue (named, in the line's order): not you,
## and not one whose game lost touch (nothing can come from them).
static func waiting_names(sp: Dictionary, given: Dictionary, me: String) -> Array:
	var out: Array = []
	var seats: Dictionary = Js.obj(sp.get("seats"))
	for k: Variant in Js.list(sp.get("order")):
		var c: Dictionary = Js.obj(seats.get(k))
		if str(k) == me or given.has(k) or str(c.get("out", "")) == "away":
			continue
		out.append(str(c.get("name", "A captain")))
	return out


## The words over the captains: [title, the line under]. A loss is headed with
## what happened, and says what was banked before it.
static func words(sp: Dictionary) -> Array:
	var res: String = str(sp.get("result", ""))
	var at: int = int(Js.num(sp.get("at")))
	if str(sp.get("kind", "")) == "dive":
		if res == "lost":
			return ["%s took the crew at depth %d" % ["The green" if str(sp.get("variant", "")) == "don" else "The Locker", at],
				"%s ⟡ went down with the ships. Fathoms are always paid." % Js.thousands(Js.num(sp.get("pot")))]
		return ["Banked at depth %d" % at, "Every captain banks the whole pot."]
	var raid: String = str(sp.get("raid", "The raid"))
	match res:
		"lost":
			return ["The line was broken at fight %d" % at, "%s. No crate, but each kill was paid as it went down." % raid]
		"fled":
			return ["The line fell back at fight %d" % at, "%s. No crate, but each kill was paid as it went down." % raid]
	var tier: String = { "coop": "Co-op", "coopc": "Co-op Challenge" }.get(str(sp.get("tier", "")), "")
	return ["%s is won" % raid, ("%s. " % tier if tier != "" else "") + "Doubloons go to the crew's purse."]


## THE WHOLE SHEET into `host`: the words, the captains, and Continue, with
## the line that takes its place once pressed. Returns [button, label].
static func fill(host: Control, sp: Dictionary, me: String, on_press: Callable) -> Array:
	var v: VBoxContainer = Side.show_col(host)
	v.offset_top = 40
	v.add_theme_constant_override("separation", 12)
	var wd: Array = words(sp)
	Side.fit(Side.word(v, str(wd[0]), 60, Paper.NIGHT_INK, true), 1400.0, 60)
	Side.word(v, str(wd[1]), 25, Side.soft(true), true, "read")
	var seats: Dictionary = Js.obj(sp.get("seats"))
	var order: Array = Js.list(sp.get("order")).filter(func(k: Variant) -> bool: return seats.has(k))
	var wide: float = minf(400.0, 1440.0 / maxf(1.0, order.size()))
	var most: int = 0
	for k: Variant in order:
		most = maxi(most, Js.list(Js.obj(seats[k]).get("items")).size())
	var row: HBoxContainer = Rewards.row(v, 0)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL if most > 0 else Control.SIZE_FILL
	for i: int in order.size():
		var one: VBoxContainer = VBoxContainer.new()
		one.custom_minimum_size = Vector2(wide, 0)
		one.add_theme_constant_override("separation", 3)
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(one)
		_captain(one, wide, Js.obj(seats[order[i]]), str(order[i]) == me, sp)
		Motion.stagger(one, i * 4)
	var b: Side.Tag = Side.Tag.new("Continue")
	b.pressed.connect(on_press)
	v.add_child(b)
	var l: Label = Side.word(v, "", 28, Paper.NIGHT_INK, true, "read")
	l.visible = false
	return [b, l]


static func _captain(col: VBoxContainer, wide: float, c: Dictionary, mine: bool, sp: Dictionary) -> void:
	var dive: bool = str(sp.get("kind", "")) == "dive"
	var out: String = str(c.get("out", ""))
	var face: TextureRect = Side.picture(col, Avatar.texture_of(Js.obj(c.get("face")), col), 124.0)
	if out in ["sank", "away"]:
		face.modulate = Color(0.55, 0.62, 0.66, 0.7)
	Side.fit(Side.word(col, "You" if mine else str(c.get("name", "A captain")), 38, Paper.NIGHT_INK, true), wide - 20.0, 38)
	# (A blank keeps the numbers level across the captains.)
	var how: String = _status(c, sp, dive)
	Side.word(col, how if how != "" else " ", 24, Side.soft(true), true, "read")
	# What they took: a lost dive banks only its Fathoms.
	if dive and str(sp.get("result", "")) == "lost":
		Side.numbers(col, [["+%s" % Js.thousands(Js.num(c.get("fathoms"))), "Fathoms", "", null, Rewards.FATHOMS]], 48)
	else:
		Side.word(col, "%s ⟡" % Js.thousands(Js.num(c.get("coin"))), 48, Paper.NIGHT_GOLD, true)
		var each: Array = [["+%s" % Js.thousands(Js.num(c.get("xp"))), "Navigation XP"]]
		if dive:
			each.append(["+%s" % Js.thousands(Js.num(c.get("fathoms"))), "Fathoms", "", null, Rewards.FATHOMS])
		Side.numbers(col, each, 32)
	# What they won, each a picture in its light with its name beside it.
	var items: Array = Js.list(c.get("items"))
	if items.is_empty():
		return
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	col.add_child(gap)
	var shown: int = items.size() if items.size() <= 3 else 2
	var tall: float = 112.0 if items.size() == 1 else 78.0
	for i: int in shown:
		var it: Dictionary = Js.obj(items[i])
		var r: HBoxContainer = Rewards.row(col, 16)
		var p: TextureRect = Side.picture(r, Rewards.picture_of(it), tall, tall * 1.1)
		Side.shine(p, Rewards.rarity_of(it))
		var n: Label = Side.word(r, str(it.get("name", "")), 24, Paper.NIGHT_INK, true, "read", true)
		n.custom_minimum_size = Vector2(minf(190.0, wide - tall * 1.1 - 40.0), 0)
		n.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if items.size() > shown:
		Side.word(col, "and %d more" % (items.size() - shown), 24, Side.soft(true), true, "read")


## The line under a captain's name: how their part ended, when it was not
## simply seen through.
static func _status(c: Dictionary, sp: Dictionary, dive: bool) -> String:
	var at: int = int(Js.num(c.get("outAt")))
	match str(c.get("out", "")):
		"fled":
			return "Fled at fight %d" % at
		"sank":
			return "Sank at depth %d" % int(Js.num(c.get("depth"))) if dive else "Sank at fight %d" % at
		"away":
			return "Lost touch at fight %d" % at if at > 0 else "Lost touch"
		"towed":
			var n: int = int(Js.num(c.get("towed")))
			return "Towed along" + ("" if n <= 1 else ", %d times" % n)
	if dive and c.get("record", false) == true:
		return "Deepest dive yet"
	if Js.obj(c.get("seal")).get("first", false) == true:
		return "First clear"
	return ""
