class_name GauntletOverlay
extends Control
## THE DIVE BETWEEN FIGHTS (Kong, 2026-10-03: "the experience of selecting
## boons should be a fun experience for the parties. Visually overhaul the
## menus for gauntlets to match our current style"). The fight screen
## (BattleStage) stays up for the whole descent; between fights this sheet
## comes up over the water for whatever the table is doing. Since 2026-12-28 it
## has no panel: the fight is softened under it, and each thing to choose or
## to keep stands on the water as its own picture, its number large
## (game/rewards.gd). A stop with a list to read (the breather, the shrine)
## keeps it on the dark field down the left (game/side.gd):
##
##   THE CURSE       the Locker's curse on the party: its mark, its tier, what
##                   it does; each captain bears it (a Salt Ward may reroll).
##   THE DRAFT TABLE the spread face up; the order along the top, the one at the
##                   table lit; each card the tier YOU would take, what it
##                   unlocks or deepens for you; a card taken is stamped with
##                   its captain's face. Your private synergy sits apart.
##   THE SHRINE      Davy's Coin, the Blood Price, Walk On, each their own.
##   THE FENCE       a stall of three, paid from this dive's Fathoms.
##   THE DON'S JOB   three stakes and a vote; a tie walks away.
##   HIS FALL        his words, then each captain's Mark of the Shark or Whale.
##   THE BREATHER    the depth, the pot, what banking pays YOU, the chase odds,
##                   the crew's hulls, the vote: bank or dive.
##   THE HAUL / THE DEEP   what came home, or what the Locker took.
##   HELD            the dive written down to come back to (Hold at a breather:
##                   alone at once, together when everyone votes it).
## Rules: core/gauntlet.gd; the table: game/gauntlet_table.gd.

signal acted(args: Array)
## The shared spoils sheet's wait ran out (CrewSpoils.WAIT_MAX after this
## captain pressed Continue): the fight screen goes now, the rest still deciding.
signal leave_now

## The pieces every reward is shown with.
const Rewards = preload("res://game/rewards.gd")
const Pick = Rewards.Pick
## The shared spoils sheet's columns (ENDING TOGETHER, Kong, 2026-10-11).
const CrewSpoils = preload("res://game/crew_spoils.gd")

var my_key: String = ""
## This captain's profile (the Codex reads what they have discovered).
var profile: Dictionary = {}
## (key) -> Texture2D: a captain's avatar.
var face_of: Callable
var _st: Dictionary = {}
var _sheet: Control
var _body: Control
var _stake: int = 1
var _seen_tag: String = ""
var _tex: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.make()


## The synergies this captain held at the last state (null: none seen yet, so
## a dive picked up again replays nothing).
var _held_syn: Variant = null
var _fuse: SynergyFuse = null
## A state that came while two powers were fusing: shown after.
var _after_fuse: Variant = null


## Every state the table sends, whatever its phase: a synergy newly taken is
## fused on the screen (game/synergy_fuse.gd). A crew synergy plays for both.
func notice(st: Dictionary) -> void:
	var cap: Dictionary = Js.obj(Js.obj(st.get("caps")).get(my_key))
	if cap.is_empty():
		return
	var ids: Array = Js.list(cap.get("taken")) + Js.list(cap.get("takenCv"))
	for x: Dictionary in Js.list(Js.obj(st.get("run")).get("crewSyn")):
		if Js.list(x["keys"]).has(my_key):
			ids.append(x["id"])
	var fresh: Array = ids.filter(func(i: Variant) -> bool: return not (_held_syn as Array).has(i)) if _held_syn != null else []
	_held_syn = ids
	if not fresh.is_empty() and _fuse == null:
		_fuse_play(str(fresh[-1]))


func _fuse_play(id: String) -> void:
	var cv: Dictionary = Gauntlet.convergence_def(id)
	var def: Dictionary = cv if not cv.is_empty() else Gauntlet.confluence_def(id)
	if def.is_empty():
		return
	_fuse = SynergyFuse.new()
	_fuse.title = str(def["name"])
	_fuse.pic = _tx(def.get("image"))
	_fuse.halves = GauntletCodex._halves(def)
	_fuse.grand = not cv.is_empty()
	if _fuse.grand:
		_fuse.col = ConvergenceFx.color_of(id)
	get_parent().add_child(_fuse)
	_fuse.done.connect(func() -> void:
		_fuse = null
		if _after_fuse != null:
			var st: Dictionary = _after_fuse
			_after_fuse = null
			show_state(st))


## Waits out a fusing (the dive does not go down under it).
func fused() -> void:
	while _fuse != null and is_inside_tree():
		await get_tree().process_frame


## A phase to show (or the same one, changed). Empty hides it.
func show_state(st: Dictionary) -> void:
	if _fuse != null:
		_after_fuse = st
		return
	_st = st
	var ph: String = str(st.get("phase", ""))
	if not PHASES.has(ph):
		_hide()
		return
	var tag: String = "%s:%d" % [ph, int(Js.num(st.get("seq")))]
	var fresh: bool = tag != _seen_tag
	# The same state handed over again: nothing to redraw (a repaint would cut
	# short what the sheet is playing, such as the haul's roll).
	if not fresh and st == _last_st:
		return
	_seen_tag = tag
	_last_st = st.duplicate(true)
	_paint(fresh)


var _last_st: Dictionary = {}


const PHASES: Array = ["curse", "draft", "shrine", "fence", "contract", "jobResult", "marks", "breather", "haul", "dead", "held"]


## The fight softened behind a sheet (Side.sea, live).
var _scrim: Control


func _hide() -> void:
	if _scrim != null:
		var sc: Control = _scrim
		_scrim = null
		Motion.scrim_out(sc)
	if _sheet != null:
		var s: Control = _sheet
		_sheet = null
		_phase_shown = ""
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tw: Tween = s.create_tween()
		Motion.ease_fade(tw, s, "modulate:a", 0.0, Motion.SCRIM_OUT)
		tw.tween_callback(s.queue_free)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The phase the sheet shows.
var _phase_shown: String = ""


func _paint(fresh: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Over everything on the screen (a depth's call, a banner).
	get_parent().move_child(self, -1)
	if _scrim == null:
		_scrim = Side.sea(self, 0.4, Vector2(0.5, 0.5), true)
		move_child(_scrim, 0)
		Motion.scrim_in(_scrim)
	var ph: String = str(_st["phase"])
	# A phase change on an open sheet crossfades; a repaint is instant.
	var swap: bool = _phase_shown != ph
	_phase_shown = ph
	if _sheet == null:
		_sheet = Control.new()
		_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_sheet)
	if _body != null and is_instance_valid(_body):
		if swap:
			var old: Control = _body
			_deaf(old)
			var ot: Tween = old.create_tween()
			Motion.ease_fade(ot, old, "modulate:a", 0.0, Motion.SWAP_OUT)
			ot.tween_callback(old.queue_free)
		else:
			_body.queue_free()
	_body = Control.new()
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(_body)
	if swap:
		_body.modulate.a = 0.0
		var nt: Tween = _body.create_tween()
		Motion.ease_fade(nt, _body, "modulate:a", 1.0, Motion.SWAP_IN).set_delay(Motion.SWAP_OUT)
	match ph:
		"curse": _curse()
		"draft": _draft(fresh)
		"shrine": _shrine()
		"fence": _fence(fresh)
		"contract": _contract(fresh)
		"jobResult": _job_result()
		"marks": _marks(fresh)
		"breather": _breather(swap)
		"haul": _haul(fresh)
		"dead": _dead()
		"held": _held()


## What is fading out takes no more presses.
func _deaf(n: Node) -> void:
	if n is Control:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		(n as Control).focus_mode = Control.FOCUS_NONE
	for c: Node in n.get_children():
		_deaf(c)


# ── Who is in the dive, and what is theirs ───────────────────────────────────

func _run() -> Dictionary:
	return Js.obj(_st.get("run"))


func _cap(key: String = "") -> Dictionary:
	return Js.obj(Js.obj(_st.get("caps")).get(key if key != "" else my_key))


func _keys() -> Array:
	var out: Array = []
	for k: String in Js.obj(_st.get("caps")):
		if str(Js.obj(_st["caps"][k]).get("out", "")) == "" and not Js.obj(_st.get("gone")).has(k):
			out.append(k)
	return out


func _seat(key: String) -> Dictionary:
	for s: Dictionary in Js.list(Js.obj(_st.get("b")).get("seats")):
		if s.get("key") == key:
			return s
	return {}


func _name(key: String) -> String:
	if key == my_key:
		return "You"
	return str(_seat(key).get("name", "A captain"))


func _variant() -> String:
	return str(_run().get("variant", "davy"))


func _don() -> bool:
	return _variant() == "don"


func _send(args: Array) -> void:
	Sound.plip()
	acted.emit(args)


func _tx(path: Variant) -> Texture2D:
	var p: String = str(path if path != null else "").trim_prefix("/")
	if p == "":
		return null
	if not _tex.has(p):
		_tex[p] = Skipper.tex(p)
	return _tex[p]


func _face(key: String) -> Texture2D:
	return face_of.call(key) if face_of.is_valid() else null


# ── Building blocks ──────────────────────────────────────────────────────────

## The column everything stands in, down the middle of the whole screen.
func _mid(gap: int = 12) -> VBoxContainer:
	var v: VBoxContainer = Side.show_col(_body)
	v.offset_top = 40
	v.add_theme_constant_override("separation", gap)
	return v


func _title(v: Control, t: String, px: int = 64) -> void:
	Side.fit(Side.word(v, t, px, Paper.NIGHT_INK, true), 1400.0, px)


func _under(v: Control, t: String, col: Color = Side.soft(true), wide: float = 1000.0) -> Label:
	return Rewards.say(v, t, 25, wide, col)


func _space(v: Control, h: float) -> void:
	var g: Control = Control.new()
	g.custom_minimum_size = Vector2(0, h)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(g)


## The button (quiet: beside it, for what is not the way on).
func _tag(parent: Control, t: String, f: Callable, quiet: bool = false) -> Side.Tag:
	var b: Side.Tag = Side.Tag.new(t, true, quiet, quiet)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if quiet:
		b.add_theme_font_size_override("font_size", 23)
	b.pressed.connect(f)
	parent.add_child(b)
	return b


## THE CREW'S ANSWERS, by their faces (a dive alone has none to wait on):
## full once answered, dim while they are still deciding.
func _answers(v: Control, given: Dictionary, words: Callable = Callable()) -> void:
	var keys: Array = _keys()
	if keys.size() < 2:
		return
	Rewards.faces(v, keys.map(func(k: String) -> Array:
		return [_face(k), _name(k), given.has(k), str(words.call(k)) if words.is_valid() and given.has(k) else ""]))


# ══ The curse ═════════════════════════════════════════════════════════════════

func _curse() -> void:
	var cu: Dictionary = Js.obj(_st.get("curse"))
	var o: Dictionary = Js.obj(cu.get("offer"))
	var v: VBoxContainer = _mid()
	var tier: int = int(o.get("tier", 1))
	# In red light, so it is a curse before a word is read.
	Side.shine(Side.picture(v, _tx(o.get("image")), 290.0), "legendary", false, false, Rewards.CURSE_LIT)
	_title(v, "%s%s" % [o.get("name", ""), ("  " + Gauntlet.tier_label(tier)) if tier > 1 else ""], 68)
	var two: Array = Rewards.split(str(o.get("desc", "")))
	if two[0] != "":
		Side.word(v, two[0], 64, Rewards.CURSE_LIT, true)
	Rewards.say(v, two[1], 31, 1000.0, Rewards.CURSE_LIT if two[0] == "" else Paper.NIGHT_INK)
	_under(v, Rewards.sentences(str(o.get("detail", ""))), Side.soft(true), 880.0)
	var acks: Dictionary = Js.obj(cu.get("acks"))
	_answers(v, acks)
	_space(v, 6)
	var row: HBoxContainer = Rewards.row(v, 24)
	var b: Side.Tag = _tag(row, "Bear it" if not acks.has(my_key) else "Borne", func() -> void: _send(["bear"]))
	b.disabled = acks.has(my_key)
	var left: int = Gauntlet.curse_rerolls(Js.list(_cap().get("ups"))) - int(Js.num(Js.obj(cu.get("rerolls")).get(my_key)))
	if left > 0:
		_tag(row, "Draw another  (%d left)" % left, func() -> void: _send(["recurse"]), true)


# ══ The draft table ═══════════════════════════════════════════════════════════

func _draft(fresh: bool) -> void:
	# A repaint builds fresh cards (none set to banish), so banish mode ends.
	_banishing = false
	_banish_btn = null
	_picks = []
	var d: Dictionary = Js.obj(_st.get("draft"))
	var order: Array = Js.list(d.get("order"))
	var turn: int = int(Js.num(d.get("turn")))
	var who: String = str(order[turn]) if turn < order.size() else ""
	var mine: bool = who == my_key
	var crew: bool = order.size() > 1
	var v: VBoxContainer = _mid()
	if crew:
		# The order of the table: the one at it stands largest.
		var strip: HBoxContainer = Rewards.row(v, 34)
		for i0: int in order.size():
			var one: VBoxContainer = VBoxContainer.new()
			one.add_theme_constant_override("separation", 0)
			one.alignment = BoxContainer.ALIGNMENT_END
			strip.add_child(one)
			var at_it: bool = i0 == turn
			var p: TextureRect = Side.picture(one, _face(order[i0]), 104.0 if at_it else 66.0, 104.0 if at_it else 66.0)
			p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			if not at_it:
				p.modulate = Color(0.62, 0.69, 0.72, 0.7)
			Side.word(one, _name(order[i0]), 24, Paper.NIGHT_INK if at_it else Side.soft(true), true, "read")
		_title(v, "Your pick" if mine else ("%s is choosing" % _name(who) if who != "" else "The table is cleared"), 52)
	else:
		_title(v, str(d.get("title", "Choose a Power")))
	# The spread, and your own synergy apart from it.
	var cards: Array = Js.list(d.get("cards"))
	var syn: Dictionary = Js.obj(Js.obj(d.get("syn")).get(my_key))
	var n: int = cards.size() + (0 if syn.is_empty() else 1)
	var wide: float = minf(290.0, (1490.0 - 10.0 * n - (30.0 if not syn.is_empty() else 0.0)) / maxf(1.0, n))
	var tall: float = 490.0 if crew else 560.0
	var pic: float = minf(190.0 if crew else 220.0, wide * 0.8)
	var row: HBoxContainer = Rewards.row(v, 10)
	var stamps: Dictionary = Js.obj(d.get("stamps"))
	var own: Dictionary = Js.obj(_cap().get("boons"))
	var had: Array = Js.list(_cap().get("taken"))
	for i: int in cards.size():
		var cd: Dictionary = cards[i]
		var c: Pick = Pick.new(wide, tall)
		row.add_child(c)
		_picks.append(c)
		var can: bool = true
		if cd["card"] == "crew":
			var cf: Dictionary = Gauntlet.confluence_def(str(cd["id"]))
			c.art(_tx(cf.get("image")), pic, "epic")
			c.title(str(cd["name"]))
			c.does(str(cd.get("desc", "")))
			c.says("Shared by %s" % " and ".join(PackedStringArray(Js.list(cd.get("names")).map(func(x: Variant) -> String: return str(x)))), Side.soft(true))
			can = Js.list(cd.get("keys")).has(my_key)
		elif cd["card"] == "reprieve":
			c.art(_tx("gauntlet/extras/%s.png" % str(cd["id"])), pic)
			c.title(str(cd["name"]))
			c.does(str(cd.get("desc", "")))
			c.says("Now, instead of a power", Side.soft(true))
		else:
			can = _power(c, cd, own, had, pic)
		if stamps.has(str(i)):
			c.stamp(_face(str(stamps[str(i)])), "Yours" if str(stamps[str(i)]) == my_key else _name(str(stamps[str(i)])))
		elif not can:
			c.col.modulate.a = 0.5
		c.live = mine and can and not c.taken
		if fresh:
			c.deal(0.08 * i, str(cd.get("rarity", "")) == "legendary")
		# One handler for both presses: in banish mode the card is banished,
		# otherwise taken. Cancelling banish mode then gives the pick back.
		c.pressed.connect(func() -> void:
			if c.banish:
				_send(["banish", float(i)])
			elif c.live:
				_send(["pick", { "card": float(i) }]))
	if not syn.is_empty():
		var gap: Control = Control.new()
		gap.custom_minimum_size = Vector2(20, 0)
		row.add_child(gap)
		var sc: Pick = Pick.new(wide, tall)
		row.add_child(sc)
		sc.own = true
		sc.art(_tx(syn.get("image")), pic, "legendary" if syn.get("isConvergence", false) else "epic")
		sc.title(str(syn["name"]))
		sc.does(str(syn.get("desc", "")))
		sc.says("Yours alone: %s and %s together" % [syn["halves"][0], syn["halves"][1]], Side.soft(true))
		sc.live = mine
		if Js.obj(Js.obj(d.get("took")).get(my_key)).get("kind", "") == "syn":
			sc.stamp(_face(my_key), "Yours")
		if fresh:
			sc.deal(0.08 * cards.size())
		sc.pressed.connect(func() -> void:
			if sc.live:
				_send(["pick", { "syn": true }]))
	# The one at the table may reroll what is left, or banish a card.
	if mine and not d.get("personal", false):
		var rr: int = Gauntlet.boon_rerolls(Js.list(_cap().get("ups"))) - int(Js.num(Js.obj(d.get("rerolls")).get(my_key)))
		var fl: int = int(Js.num(_cap().get("filters")))
		if rr > 0 or fl > 0:
			var foot: HBoxContainer = Rewards.row(v, 20)
			if rr > 0:
				_tag(foot, "Deal again  (%d left)" % rr, func() -> void: _send(["reroll"]), true)
			if fl > 0:
				_banish_label = "Banish a card  (%d left)" % fl
				_banish_btn = _tag(foot, _banish_label, func() -> void: _banish_mode(), true)


## A power as it would be YOURS: a mark for each tier, the one this would be
## lit, what that tier does, and the synergy it brings closer by its own
## picture. False when you hold all of it already.
func _power(c: Pick, cd: Dictionary, own: Dictionary, had: Array, pic: float) -> bool:
	var fam: Dictionary = Gauntlet.boon_def(str(cd["id"]))
	var tiers: Array = Js.list(fam.get("tiers"))
	var nx: int = int(Js.num(own.get(cd["id"]))) + 1
	c.art(_tx(fam.get("image")), pic, str(cd.get("rarity", "common")))
	c.title(str(cd["name"]))
	if tiers.size() > 1:
		c.col.add_child(Tiers.new(nx, tiers.size()))
	var tier: Dictionary = Js.obj(tiers[mini(nx, tiers.size()) - 1])
	c.does(str(tier.get("desc", "")), Rewards.POWER_LIT)
	c.tooltip_text = Rewards.sentences(str(tier.get("detail", "")))
	if nx > tiers.size():
		c.says("You hold all of it", Side.soft(true))
		return false
	if str(fam.get("role", "")) != "":
		c.says("Helps the whole crew", Side.soft(true))
	for hn: Dictionary in Gauntlet.confluence_hints(str(cd["id"]), nx, own, had):
		c.says("%s %s" % ["Unlocks" if hn["kind"] == "unlocks" else "Deepens", hn["name"]], Paper.NIGHT_GOLD)
	return true


## A mark for each tier of a power: held, the one on offer in blue, and those
## still to come.
class Tiers:
	extends Control
	var at: int
	var of: int

	func _init(next: int, all: int) -> void:
		at = next
		of = all
		custom_minimum_size = Vector2(all * 30.0, 18)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i: int in of:
			var x: float = i * 30.0
			var c: Color = Rewards.POWER_LIT if i + 1 == at else Color(Side.ink(true), 1.0 if i + 1 < at else 0.26)
			Side.slip(self, PackedVector2Array([Vector2(x + 3, 3), Vector2(x + 27, 2), Vector2(x + 26, 15), Vector2(x + 2, 16)]), c)


var _banishing: bool = false
## The spread's cards, in their order on the table.
var _picks: Array = []
## The Banish button and its resting words (it reads "Stop banishing" while on).
var _banish_btn: Button = null
var _banish_label: String = ""


## Banish mode on or off: the cards it may touch show it, and their press
## banishes while it is on (see _draft's handler).
func _banish_mode() -> void:
	_banishing = not _banishing
	if _banish_btn != null and is_instance_valid(_banish_btn):
		_banish_btn.text = "Stop banishing" if _banishing else _banish_label
		_banish_btn.queue_redraw()
	var cards: Array = Js.list(Js.obj(_st.get("draft")).get("cards"))
	for i: int in _picks.size():
		var c: Pick = _picks[i]
		if not c.taken and cards[i]["card"] == "boon":
			c.banish = _banishing


# ══ The Drowned Shrine ════════════════════════════════════════════════════════

## The offering picked on the shrine's list (not yet made).
var _offering: String = "coin"


func _shrine() -> void:
	var picks: Dictionary = Js.obj(Js.obj(_st.get("shrine")).get("picks"))
	var s: Dictionary = _seat(my_key)
	var hp: float = Js.num(s.get("hp"))
	# As the table reckons it (gauntlet_between.gd shrine).
	var cost: int = int(hp - 1.0 if Js.obj(_run().get("tm")).get("bloodPriceToOne", false) else maxf(1.0, round(hp * 0.5)))
	var calm: int = int(round(Js.num(s.get("max")) * 0.05))
	var mine: Dictionary = Js.obj(picks.get(my_key))
	var on: String = str(mine["choice"]) if not mine.is_empty() else _offering
	var f: Side.Field = Side.Field.new(470.0, true)
	_body.add_child(f)
	var head: VBoxContainer = f.pad(4)
	Side.word(head, "The Drowned Shrine", 40, Side.ink(true), false, "title", true)
	Side.word(head, "Each captain makes their own offering.", 23, Side.soft(true), false, "read", true)
	f.gap(26)
	for o: Array in [["coin", "Davy's Coin", "Double or nothing"], ["blood", "The Blood Price", "Hull for a power"], ["walk", "Walk on", "Leave it be"]]:
		var r: Side.Row = Side.line(f, f.col, 96.0, on == o[0], null, o[1], o[2])
		r.disabled = not mine.is_empty()
		r.pressed.connect(func() -> void:
			Sound.plip()
			_offering = o[0]
			_paint(false))
	var v: VBoxContainer = Side.show_col(Side.open_side(_body, f.w))
	Side.picture(v, _tx("gauntlet-shrine.webp"), 400.0)
	if not mine.is_empty():
		match on:
			"coin":
				var won: bool = mine.get("won", false) == true
				_title(v, "It lands your way" if won else "It lands his way", 54)
				Side.numbers(v, [["%s%d" % ["+" if won else "-", int(Js.num(mine.get("stake")))], "Fathoms", "", null, Rewards.FATHOMS if won else Rewards.CURSE_LIT]], 72)
			"blood":
				_title(v, "Paid in blood", 54)
				Side.numbers(v, [["-%d" % int(Js.num(mine.get("lost"))), "hull", "", null, Rewards.CURSE_LIT]], 72)
				_under(v, "Your power comes once the crew have chosen." if _keys().size() > 1 else "Now for your power.")
			_:
				_title(v, "You walk on", 54)
				Side.numbers(v, [["+%d" % int(Js.num(mine.get("heal"))), "hull", "", null, Rewards.HULL]], 72)
	else:
		match on:
			"coin":
				# The stake, changed right where it stands.
				var row: HBoxContainer = Rewards.row(v, 26)
				_tag(row, "Less", func() -> void:
					_stake = maxi(1, _stake - 1)
					_paint(false), true).disabled = _stake <= 1
				var mid: VBoxContainer = VBoxContainer.new()
				mid.custom_minimum_size = Vector2(170, 0)
				mid.add_theme_constant_override("separation", 0)
				row.add_child(mid)
				Side.word(mid, str(_stake), 78, Rewards.FATHOMS, true)
				Side.word(mid, "Fathom" if _stake == 1 else "Fathoms", 24, Paper.NIGHT_INK, true, "read")
				_tag(row, "More", func() -> void:
					_stake = mini(Gauntlet.SHRINE_WAGER_CAP, _stake + 1)
					_paint(false), true).disabled = _stake >= Gauntlet.SHRINE_WAGER_CAP
				_under(v, "Win and they are doubled. Lose and they are his. Even chances.")
			"blood":
				Side.numbers(v, [["-%d" % cost, "hull", "", null, Rewards.CURSE_LIT], ["+1", "power, now", "", null, Rewards.POWER_LIT]], 72)
			_:
				Side.numbers(v, [["+%d" % calm, "hull, mended by the calm", "", null, Rewards.HULL]], 72)
		var give: Side.Tag = _tag(v, { "coin": "Flip the coin", "blood": "Pay it" }.get(on, "Walk on"), func() -> void: _send(["shrine", { "choice": on, "stake": float(_stake) }]))
		give.focus_mode = Control.FOCUS_ALL
	_answers(v, picks)


# ══ The Fence ═════════════════════════════════════════════════════════════════

func _fence(fresh: bool) -> void:
	var fe: Dictionary = Js.obj(_st.get("fence"))
	var stall: Dictionary = Js.obj(Js.obj(fe.get("stalls")).get(my_key))
	var cleared: int = int(Js.num(Js.obj(_run().get("roll")).get("cleared")))
	var spend: float = Gauntlet.fathoms_for_depth(cleared, "don") - Js.num(_cap().get("fenceSpent"))
	var done: bool = Js.obj(fe.get("done")).has(my_key)
	var v: VBoxContainer = _mid(8)
	_title(v, "The Fence", 60)
	Side.numbers(v, [[str(int(spend)), "Fathoms earned this dive to spend", "", null, Rewards.FATHOMS]], 56)
	var row: HBoxContainer = Rewards.row(v, 18)
	var boat: TextureRect = Side.picture(row, _tx("gauntlet-merchant.webp"), 380.0, 430.0)
	boat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var items: Array = Js.list(stall.get("items"))
	var sold: Array = Js.list(stall.get("sold"))
	var shop: Dictionary = Js.obj(Gauntlet.t().get("merchant"))
	for i: int in items.size():
		var it: Dictionary = Js.obj(shop.get(items[i]))
		var price: float = Js.num(it.get("price"))
		var gone: bool = sold.has(items[i])
		var c: Pick = Pick.new(300.0, 470.0)
		row.add_child(c)
		c.art(_tx("gauntlet/extras/fence_%s.png" % str(items[i])), 170.0)
		c.title(str(it.get("name", "")))
		Side.word(c.col, "Sold" if gone else "%d Fathoms" % int(price), 34, Side.soft(true) if gone or spend < price else Rewards.FATHOMS, true)
		c.says(Rewards.sentences(str(it.get("blurb", ""))))
		if not gone and spend < price:
			c.says("%d more to earn" % int(price - spend), Side.soft(true))
		if gone or spend < price:
			c.col.modulate.a = 0.65
		c.live = not gone and spend >= price and not done
		if fresh:
			c.deal(0.08 * i)
		var id: String = str(items[i])
		c.pressed.connect(func() -> void:
			if c.live:
				_send(["fence", id]))
	_answers(v, Js.obj(fe.get("done")))
	if not done:
		_tag(v, "Leave the Fence", func() -> void: _send(["done"]))


# ══ The Don's job ════════════════════════════════════════════════════════════

func _contract(fresh: bool) -> void:
	var job: Dictionary = Js.obj(_st.get("job"))
	var def: Dictionary = Js.obj(Js.obj(Gauntlet.t().get("contracts")).get(job.get("kind", "")))
	var offers: Array = Js.list(job.get("offers"))
	var votes: Dictionary = Js.obj(job.get("votes"))
	var stakes: Dictionary = Js.obj(Gauntlet.t().get("stakes"))
	var v: VBoxContainer = _mid(10)
	_title(v, "The Don has a job")
	_under(v, "\"%s\"" % Rewards.sentences(str(def.get("job", ""))))
	var row: HBoxContainer = Rewards.row(v, 26)
	for i: int in offers.size():
		var o: Dictionary = offers[i]
		var c: Pick = Pick.new(400.0, 470.0)
		row.add_child(c)
		c.art(_tx("gauntlet/extras/stake_%d.png" % (i + 1)), 170.0)
		c.title(str(stakes.get(str(i + 1), "")), 36)
		c.says(Gauntlet.contract_goal(o), Paper.NIGHT_INK, 27)
		# What it pays in blue, what breaking it costs in red.
		c.col.add_child(Rewards.Strip.new(Gauntlet.describe_reward(o["reward"]), Rewards.POWER))
		c.col.add_child(Rewards.Strip.new("If you fail: " + _low(Gauntlet.describe_penalty(o["penalty"])), Rewards.CURSE))
		c.live = not votes.has(my_key)
		_voters(c.col, votes, i + 1)
		if votes.has(my_key) and int(votes[my_key]) != i + 1:
			c.col.modulate.a = 0.5
		if fresh:
			c.deal(0.08 * i)
		var stake: int = i + 1
		c.pressed.connect(func() -> void:
			if c.live:
				_send(["contract", float(stake)]))
	if votes.has(my_key):
		_answers(v, votes)
	else:
		_tag(v, "Walk away", func() -> void: _send(["contract", 0.0]))
	if _keys().size() > 1:
		_under(v, "The most votes carry. A tie walks away.")


## The faces of whoever voted for this one, under it.
func _low(t: String) -> String:
	return t.substr(0, 1).to_lower() + t.substr(1)


func _voters(col: Control, votes: Dictionary, n: int) -> void:
	if _keys().size() < 2:
		return
	var h: HBoxContainer = Rewards.row(col, 8)
	h.custom_minimum_size = Vector2(0, 58)
	for k: String in votes:
		if int(votes[k]) == n:
			Side.picture(h, _face(k), 58.0, 58.0)


func _job_result() -> void:
	var jr: Dictionary = Js.obj(_st.get("jobResult"))
	var job: Dictionary = Js.obj(jr.get("job"))
	var met: bool = jr.get("met", false) == true
	var v: VBoxContainer = _mid()
	Side.picture(v, _tx("gauntlet/extras/contract.png"), 260.0)
	_title(v, "The job is done" if met else "The job is broken")
	var two: Array = Rewards.split(Gauntlet.describe_reward(job["reward"]) if met else Gauntlet.describe_penalty(job["penalty"]))
	if two[0] != "":
		Side.word(v, two[0], 72, Rewards.POWER_LIT if met else Rewards.CURSE_LIT, true)
	Rewards.say(v, two[1], 31, 900.0, Paper.NIGHT_INK if two[0] != "" else (Rewards.POWER_LIT if met else Rewards.CURSE_LIT))
	var acks: Dictionary = Js.obj(_st.get("acks"))
	_answers(v, acks)
	_space(v, 6)
	_tag(v, "Onward", func() -> void: _send(["home"])).disabled = acks.has(my_key)


# ══ The Don falls; his Marks ══════════════════════════════════════════════════

func _marks(fresh: bool) -> void:
	var fall: Dictionary = Js.obj(_st.get("donFall"))
	var mk: Dictionary = Js.obj(_st.get("marks"))
	var offer: Dictionary = Js.obj(Js.obj(mk.get("offers")).get(my_key))
	var picks: Dictionary = Js.obj(mk.get("picks"))
	var meta: Dictionary = Js.obj(Js.obj(Gauntlet.t().get("marks")).get("meta"))
	var cats: Dictionary = Js.obj(Js.obj(Gauntlet.t().get("marks")).get("cats"))
	var v: VBoxContainer = _mid(10)
	_title(v, str(fall.get("title", "Don Finleone Falls")))
	if str(fall.get("line", "")) != "":
		_under(v, "\"%s\"" % Rewards.sentences(str(fall["line"])))
	var row: HBoxContainer = Rewards.row(v, 70)
	for i: int in 2:
		var kind: String = ["shark", "whale"][i]
		var c: Pick = Pick.new(480.0, 500.0)
		row.add_child(c)
		c.art(_tx("gauntlet/extras/mark_%s.png" % kind), 230.0)
		c.title(str(Js.obj(meta.get(kind)).get("name", kind.capitalize())), 38)
		Side.numbers(c.col, Js.list(offer.get(kind)).map(func(bf: Dictionary) -> Array:
			return ["+%d%%" % int(bf["pct"]), str(Js.obj(cats.get(bf["cat"])).get("label", bf["cat"])).capitalize()]), 46)
		c.says(str(Js.obj(meta.get(kind)).get("tagline", "")), Side.soft(true))
		c.live = not picks.has(my_key)
		if picks.get(my_key) == kind:
			c.stamp(_face(my_key), "Yours")
		elif picks.has(my_key):
			c.col.modulate.a = 0.4
		if fresh:
			c.deal(0.12 * i, true)
		c.pressed.connect(func() -> void:
			if c.live:
				_send(["mark", kind]))
	_answers(v, picks)


# ══ The breather: the vote ════════════════════════════════════════════════════

func _breather(fresh: bool) -> void:
	var run: Dictionary = _run()
	var depth: int = int(Js.num(Js.obj(run.get("roll")).get("cleared"))) + int(Js.num(run.get("skip")))
	var votes: Dictionary = Js.obj(_st.get("votes"))
	var keys: Array = _keys()
	# The field: where you are, the crew's hulls, what the run carries.
	var f: Side.Field = Side.Field.new(500.0, true)
	_body.add_child(f)
	var head: VBoxContainer = f.pad(0)
	Side.word(head, "Depth %d" % depth, 60, Side.ink(true))
	Side.word(head, str(Gauntlet.band(maxi(1, depth), _variant()).get("name", "")), 24, Side.soft(true), false, "read")
	f.gap(14)
	var box: VBoxContainer = f.list()["box"]
	for k: String in keys:
		_hull(f.pad(0, box), k, str(votes.get(k, "")), keys.size() > 1)
		f.gap(14, box)
	_carried(f, box, "Your synergies", _synergies(), Rewards.SYNERGY)
	_carried(f, box, "Your powers", _held_of(Js.obj(_cap().get("boons")), true), Rewards.POWER)
	_carried(f, box, "Curses on the crew" if keys.size() > 1 else "Curses on you", _held_of(Js.obj(run.get("curses")), false), Rewards.CURSE)
	# The sea: what banking pays you, what the chest may hold, and the choice.
	var right: Control = Side.open_side(_body, f.w)
	var bar: HBoxContainer = Side.top_bar(right, _codex, "Codex")
	(bar.get_child(0) as Control).tooltip_text = "Every power and curse you've found so far"
	var v: VBoxContainer = Side.show_col(right)
	v.offset_top = 60
	v.offset_bottom = -30
	v.add_theme_constant_override("separation", 7)
	var bv: Dictionary = Js.obj(Js.obj(_st.get("bank")).get(my_key))
	var offer: Dictionary = Js.obj(Js.obj(run.get("offer")).get("live"))
	Side.picture(v, _tx("donschestclosed.png" if _don() else "davychestclosed.png"), 200.0)
	Side.word(v, "%s ⟡" % Js.thousands(Js.num(bv.get("doubloons"))), 84, Paper.NIGHT_GOLD, true)
	_under(v, "if you bank now, in a %s" % str(bv.get("chestLabel", "chest")), Paper.NIGHT_INK)
	Side.numbers(v, [["+%s" % Js.thousands(Js.num(bv.get("navXp"))), "Navigation XP"], ["+%s" % Js.thousands(Js.num(bv.get("fathoms"))), "Fathoms", "", null, Rewards.FATHOMS], ["+%s" % Js.thousands(Js.num(bv.get("crewXp"))), "XP to each crew"]], 38)
	if offer.is_empty():
		_odds(v, Js.list(bv.get("odds")))
	else:
		# Davy leans over the rail.
		var oc: Dictionary = Gauntlet.offer_copy(offer)
		_space(v, 4)
		Side.word(v, str(oc["title"]), 36, Paper.NIGHT_GOLD, true)
		_under(v, "%s. %s" % [oc["badge"], oc["line"]], Paper.NIGHT_INK, 860.0)
	var below: String = _below(Js.obj(run.get("peekNote")))
	if below != "":
		_under(v, below, Side.soft(true), 900.0)
	# The vote.
	var mine: String = str(votes.get(my_key, ""))
	var shut: String = str(_st.get("bankShut", ""))
	_space(v, 2)
	if mine != "":
		_title(v, "You voted to %s" % { "bank": "bank", "dive": "dive", "hold": "hold the dive" }.get(mine, "bank"), 40)
		return
	var row: HBoxContainer = Rewards.row(v, 26)
	var bank: Side.Tag = _tag(row, "Take the deal" if not offer.is_empty() else "Bank it", func() -> void: _send(["vote", "bank"]))
	bank.disabled = shut != ""
	_tag(row, "Dive to %d" % (depth + 1), func() -> void: _send(["vote", "dive"]))
	var hold: Side.Tag = _tag(row, "Hold the dive", func() -> void: _send(["vote", "hold"]), true)
	hold.tooltip_text = "Leave the dive where it is and come back to the maelstrom to resume it, depth, pot and powers all kept."
	if shut != "":
		_under(v, shut)
	elif keys.size() > 1:
		_under(v, "The most votes carry. A tie banks.")
	if fresh:
		f.come_in()


## A captain on the field: their face, their hull as a bar, and their vote.
func _hull(col: Control, k: String, vote: String, voting: bool) -> void:
	var s: Dictionary = _seat(k)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	col.add_child(h)
	Side.picture(h, _face(k), 76.0, 76.0)
	var t: VBoxContainer = VBoxContainer.new()
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.alignment = BoxContainer.ALIGNMENT_CENTER
	t.add_theme_constant_override("separation", 4)
	h.add_child(t)
	var top: HBoxContainer = HBoxContainer.new()
	t.add_child(top)
	Side.give(Side.word(top, _name(k), 27, Side.ink(true)))
	if voting:
		Side.word(top, str({ "bank": "Bank", "hold": "Hold", "dive": "Dive" }.get(vote, "Deciding")), 22, Paper.NIGHT_GOLD if vote != "" else Side.soft(true), false, "read")
	var share: float = Js.num(s.get("hp")) / maxf(1.0, Js.num(s.get("max")))
	var bar: Side.Level = Side.Level.on(t, share, 260.0)
	bar.size_flags_horizontal = Control.SIZE_FILL
	bar.tint = Dossier.HARM if share < 0.3 else Rewards.HULL
	Side.word(t, "%d of %d hull" % [int(Js.num(s.get("hp"))), int(Js.num(s.get("max")))], 21, Dossier.HARM if share < 0.3 else Side.soft(true), false, "read")


## What the run carries, two to a row, each on its kind's colour. each:
## [picture, name, what it does].
func _carried(f: Side.Field, box: Control, head: String, each: Array, kind: Color) -> void:
	if each.is_empty():
		return
	var v: VBoxContainer = f.pad(8, box)
	Side.word(v, head, 29, Side.ink(true))
	var g: GridContainer = GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	for e: Array in each:
		g.add_child(Rewards.Carried.new(e[0], e[1], e[2], kind))
	if each.size() % 2 == 1:
		var c: Control = Control.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(c)
	f.gap(18, box)


func _held_of(d: Dictionary, power: bool) -> Array:
	return d.keys().map(func(id: String) -> Array:
		var def: Dictionary = Gauntlet.boon_def(id) if power else Gauntlet.curse_def(id)
		var tiers: Array = Js.list(def.get("tiers"))
		var at: int = int(d[id])
		return [_tx(def.get("image")), str(def.get("name", id.capitalize())) + ("  " + Gauntlet.tier_label(at) if at > 1 else ""),
			str(Js.obj(tiers[clampi(at, 1, tiers.size()) - 1]).get("desc", "")) if not tiers.is_empty() else ""])


## The synergies taken, the Don's convergences among them.
func _synergies() -> Array:
	var all: Array = Gauntlet.confluences() + Js.list(Gauntlet.t().get("convergences"))
	var ids: Array = Js.list(_cap().get("taken")) + Js.list(_cap().get("takenCv"))
	return all.filter(func(c: Dictionary) -> bool: return ids.has(c["id"])).map(func(c: Dictionary) -> Array:
		return [_tx(c.get("image")), str(c["name"]), " + ".join(PackedStringArray(GauntletCodex._halves(c).map(func(h: Array) -> String: return h[0])))])


## WHAT THE CHEST MAY HOLD: each prize's own picture and its chance; one that
## waits deeper is dim with the depth it opens at.
func _odds(v: Control, odds: Array) -> void:
	if odds.is_empty():
		return
	var row: HBoxContainer = Rewards.row(v, 8)
	for o: Dictionary in odds:
		var it: Dictionary = Rewards.CrewTable.spoils_row(str(o["id"]), str(o["name"]), "", null, str(o["id"]) if o.get("kind") == "skin" else "")
		var locked: bool = o.get("lockedUntilDepth") != null
		Side.want(row, Rewards.picture_of(it), "" if locked else "%.1f%%" % (float(o["chance"]) * 100.0), "at depth %d" % int(o["lockedUntilDepth"]) if locked else "", not locked, 84.0, 150.0)
		var last: Control = row.get_child(row.get_child_count() - 1) as Control
		last.mouse_filter = Control.MOUSE_FILTER_STOP
		last.tooltip_text = SideMenu.prize_tip(str(o["id"]))


## The Sounding Line: what waits below, in a line.
func _below(pk: Dictionary) -> String:
	if pk.is_empty():
		return ""
	var t: String = "Open water below."
	if pk.get("apex", false):
		t = "The green goes still. The Don rises below."
	elif pk.get("boss", false):
		t = "A boss lies below."
	elif pk.get("elite", false):
		t = "An elite waits below%s." % ((": %s" % pk["affix"]) if pk.get("affix") != null else "")
	if int(Js.num(pk.get("ships"))) > 1:
		t += " %d ships." % int(pk["ships"])
	return t


# ══ The haul, and the deep ════════════════════════════════════════════════════

## THE HAUL, ROLLED (Kong, 2026-10-05: "a loot roll ... to show off earning
## loot"): the chest comes up shut and shakes, bursts open, the doubloons count
## up, then the rest and the prizes come one at a time. Seen once (fresh); a
## repaint shows it as it ended.
func _haul(fresh: bool = false) -> void:
	if _coop_end():
		return
	var p: Dictionary = Js.obj(Js.obj(_st.get("pays")).get(my_key))
	var v: VBoxContainer = _mid(8)
	_title(v, "Banked at depth %d" % int(Js.num(p.get("depth"))), 52)
	if p.get("record", false) == true:
		_under(v, "Your deepest dive yet", Paper.NIGHT_GOLD)
	var rest: Array = [["+%s" % Js.thousands(Js.num(p.get("navXp"))), "Navigation XP"], ["+%s" % Js.thousands(Js.num(p.get("fathoms"))), "Fathoms", "", null, Rewards.FATHOMS]]
	if Js.num(p.get("crewXp")) > 0.0:
		rest.append(["+%s" % Js.thousands(Js.num(p.get("crewXp"))), "XP to each crew"])
	if Js.num(p.get("iron")) > 0.0:
		rest.append([str(int(Js.num(p["iron"]))), "iron"])
	if Js.num(p.get("fleet")) > 1.0:
		rest.append(["+%d%%" % int(round((float(p["fleet"]) - 1.0) * 100.0)), "from the Fleet Chest"])
	Rewards.opened(v, _tx("donschestclosed.png" if _don() else "davychestclosed.png"), _tx("donschestopen.png" if _don() else "davychestopen.png"), Js.num(p.get("doubloons")), rest, _prizes(p), fresh)
	var ups: Array = Js.list(p.get("crewUp")).filter(func(c: Dictionary) -> bool: return float(c["to"]) > float(c["from"]))
	if not ups.is_empty():
		_under(v, ", ".join(PackedStringArray(ups.map(func(c: Dictionary) -> String: return "%s is level %d" % [c["name"], int(c["to"])]))), Paper.NIGHT_GOLD, 1100.0)
	_home(v)


## The chest's prizes as rows of { name, rarity, image, id }.
func _prizes(p: Dictionary) -> Array:
	var out: Array = []
	for it: Variant in Js.list(p.get("items")):
		out.append(Rewards.CrewTable.spoils_row(str(it), str(Gauntlet.DROP_NAMES.get(str(it), Armory.item(str(it)).get("name", it))), "", null))
	for sk: Variant in Js.list(p.get("skins")):
		out.append(Rewards.CrewTable.spoils_row(str(sk), str(Gauntlet.DROP_NAMES.get(str(sk), "")), "", null, str(sk)))
	out.append_array(Js.list(p.get("finds")))
	for vk: Variant in Js.list(p.get("vouchers")):
		out.append({ "id": "voucher_" + str(vk), "name": "%s skin voucher" % ("Captain's" if str(vk) == "captain" else "Bosun's"), "rarity": "legendary" if str(vk) == "captain" else "epic", "image": "" })
	return out


func _dead() -> void:
	if _coop_end():
		return
	var p: Dictionary = Js.obj(Js.obj(_st.get("pays")).get(my_key))
	if p.is_empty():
		p = Js.obj(_cap().get("paid"))
	var v: VBoxContainer = _mid()
	# The chest, shut and sinking into the dark.
	var chest: Rewards.Chest = Rewards.Chest.new()
	chest.tex = _tx("donschestclosed.png" if _don() else "davychestclosed.png")
	chest.sunk = true
	chest.custom_minimum_size = Vector2(420, 290)
	chest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(chest)
	_title(v, "The Green Takes It" if _don() else "The Locker Takes It", 68)
	_under(v, "%s ⟡ went down with you at depth %d." % [Js.thousands(Js.num(_st.get("lostPot", _run().get("pot", 0.0)))), int(Js.num(p.get("depth")))], Paper.NIGHT_INK)
	_space(v, 8)
	Side.word(v, "+%s Fathoms" % Js.thousands(Js.num(p.get("fathoms"))), 60, Rewards.FATHOMS, true)
	_under(v, "Always yours to keep. Spend them in the Locker.")
	_home(v)


## ENDING TOGETHER (Kong, 2026-10-11): a crew's dive ends on the shared spoils
## sheet, a column per captain (game/crew_spoils.gd; its numbers are the
## table's, game/gauntlet_pay.gd), banked or lost alike. Continue is this
## sheet's "Back to the sea" (the table's end acks); pressed, it says who it
## still waits on, and after CrewSpoils.WAIT_MAX the screen goes regardless.
## A dive alone keeps the chest and its roll (false: not a crew's).
func _coop_end() -> bool:
	var sp: Dictionary = Js.obj(_st.get("spoils"))
	if Js.obj(sp.get("seats")).size() < 2:
		return false
	var acks: Dictionary = Js.obj(_st.get("acks"))
	var foot: Array = CrewSpoils.fill(_body, sp, my_key, func() -> void:
		if _left_ms < 0:
			_left_ms = Time.get_ticks_msec()
		_send(["home"]))
	if acks.has(my_key) or _left_ms >= 0:
		var g: Dictionary = acks.merged({ my_key: true })
		var names: Array = CrewSpoils.waiting_names(sp, g, my_key)
		(foot[0] as Button).visible = false
		(foot[1] as Label).visible = true
		(foot[1] as Label).text = ("Waiting on %s" % BattleLook.join_names(names)) if not names.is_empty() else "Back to the sea"
	return true


## When Continue was pressed on the crew's spoils sheet (-1: not yet).
var _left_ms: int = -1


func _process(_delta: float) -> void:
	if _left_ms >= 0 and Time.get_ticks_msec() - _left_ms > int(CrewSpoils.WAIT_MAX * 1000.0):
		_left_ms = -1
		leave_now.emit()


## The dive held: where it waits, and how to come back to it.
func _held() -> void:
	var v: VBoxContainer = _mid()
	Side.picture(v, _tx("donschestclosed.png" if _don() else "davychestclosed.png"), 260.0)
	_title(v, "Held at depth %d" % int(Js.num(_st.get("heldAt"))))
	Side.word(v, "%s ⟡" % Js.thousands(Js.num(_run().get("pot"))), 72, Paper.NIGHT_GOLD, true)
	_under(v, "riding on it", Paper.NIGHT_INK)
	_under(v, "Sail back to %s maelstrom to go on, with everything as you left it.%s" % ["the Don's" if _don() else "Davy's", " The whole crew of this dive must be there." if Js.obj(_st.get("caps")).size() > 1 else ""], Side.soft(true), 860.0)
	_home(v)


func _codex() -> void:
	var cx: GauntletCodex = GauntletCodex.new()
	cx.variant = _variant()
	cx.profile = profile
	cx.run_cap = _cap()
	add_child(cx)


func _home(v: Control) -> void:
	_space(v, 6)
	_tag(v, "Back to the sea", func() -> void: _send(["home"])).disabled = Js.obj(_st.get("acks")).has(my_key)
