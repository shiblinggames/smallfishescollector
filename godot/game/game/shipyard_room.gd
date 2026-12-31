class_name ShipyardRoom
extends SideMenu
## THE SHIPYARD. Tie up at the Shipyard and this opens over the chart, with no
## panel (game/side.gd): the fishing side's cream field at the left, your own
## boat large on the softened sea.
##
## Two tabs. REFITS: her stat sheet (Kong, 2026-12-29, after Renown's), all five
## at once: what each gives now in units people use (top speed in m/s, turning
## in degrees a second, pick-up in seconds to top speed, the hold in fish, the
## lantern in metres of light), a mark for each step, and beside it the plus
## with its price and what it would come to. A refit cannot be undone, so the
## plus asks once, where it stands. YOUR RIG: what you own, slot by slot, tried
## on the boat as you point at it and worn with a press; the Tackle Shop ashore
## sells it.

const LockerLoadout = preload("res://game/locker_loadout.gd")
const LADDERS: Array = [
	# key, picture, name, colour (the Locker's dots), what the number is, column
	["hull", "refit_speed.png", "Speed", "#9fc9e8", "top speed", "hull_speed_tier"],
	["handling", "refit_turning.png", "Turning", "#7dd3fc", "at full turn", "hull_handling_tier"],
	["accel", "refit_pickup.png", "Pick-up", "#a7f3d0", "to top speed", "hull_accel_tier"],
	["hold", "refit_hold.png", "Fish hold", "#f0c040", "aboard", "fish_hold_tier"],
	["lantern", "refit_lantern.png", "Lantern", "#ffc07a", "of light after dark", "lantern_tier"],
]
const EXPLAIN: Dictionary = {
	"hull": "Go faster!",
	"handling": "Turn sharper!",
	"accel": "Get up to speed quicker!",
	"hold": "Carry more fish before you have to sell!",
	"lantern": "See farther at night!",
}
const SLOTS: Array = [["rod", "Rod"], ["skin", "Look"], ["hat", "Hat"], ["boat", "Boat"], ["pet", "Pet"]]

var _busy: bool = false
## The refit being asked about, and the one that takes the focus ("" for none).
var _asking: String = ""
var _at: String = ""
var _error: String = ""
var _slot: String = "rod"
var _boat: Skipper
var _stage: Control
## Each refit's figure, to count it up.
var _nums: Dictionary = {}
var _worn_l: Label


func _init() -> void:
	heading = "The Shipyard"
	night = false
	wide = 920.0
	_tab = "refit"


func _tabs() -> Array:
	return [["refit", "Refits"], ["rig", "Your rig"]]


func _purses() -> Array:
	return [["purse", Js.num(session.profile().get("doubloons")), "%s ⟡"]]


func _opened() -> void:
	_asking = ""


func _place() -> String:
	return _tab + (_slot if _tab == "rig" else "")


func _step_back() -> bool:
	if _asking != "":
		_asking = ""
		_paint()
		return true
	return false


# ── The numbers, in units people read (lib/shipyard.ts) ───────────────────────

func _tier(key: String) -> float:
	return Js.num(session.profile().get(_col(key)))


static func _col(key: String) -> String:
	for l: Array in LADDERS:
		if l[0] == key:
			return l[5]
	return ""


func _max(key: String) -> int:
	if key == "hold":
		return (Rules.data()["fishHoldTiers"] as Array).size() - 1
	return Shipyard.max_tier(_col(key))


## The value at a tier, as text with its unit.
static func _value(key: String, t: float) -> String:
	var base: Dictionary = Rules.data()["shipyard"]["base"]
	match key:
		"hull":
			return "%.1f m/s" % (float(base["speedPx"]) * Shipyard.effect("hull_speed_tier", t) / 30.0)
		"handling":
			return "%d°/s" % int(Js.round(float(base["turnRad"]) * Shipyard.effect("hull_handling_tier", t) * 180.0 / PI))
		"accel":
			return "%.1fs" % (3.0 / (float(base["accel"]) * Shipyard.effect("hull_accel_tier", t)))
		"lantern":
			return "%.1f m" % ((132.0 + 46.0) * Shipyard.effect("lantern_tier", t) * 2.0 / 30.0)
		"hold":
			return "%d fish" % int(Rules.fish_hold(t)["capacity"])
	return ""


static func _gain(key: String, t: float) -> String:
	var base: Dictionary = Rules.data()["shipyard"]["base"]
	match key:
		"hull":
			return "+%.1f m/s faster" % (float(base["speedPx"]) * (Shipyard.effect("hull_speed_tier", t + 1.0) - Shipyard.effect("hull_speed_tier", t)) / 30.0)
		"handling":
			return "+%d°/s sharper" % int(Js.round(float(base["turnRad"]) * (Shipyard.effect("hull_handling_tier", t + 1.0) - Shipyard.effect("hull_handling_tier", t)) * 180.0 / PI))
		"accel":
			return "%.1fs quicker" % (3.0 / (float(base["accel"]) * Shipyard.effect("hull_accel_tier", t)) - 3.0 / (float(base["accel"]) * Shipyard.effect("hull_accel_tier", t + 1.0)))
		"lantern":
			return "+%.1f m of light" % ((178.0) * (Shipyard.effect("lantern_tier", t + 1.0) - Shipyard.effect("lantern_tier", t)) * 2.0 / 30.0)
		"hold":
			return "+%d more fish" % int(float(Rules.fish_hold(t + 1.0)["capacity"]) - float(Rules.fish_hold(t)["capacity"]))
	return ""


static func _cost(key: String, t: int) -> float:
	if key == "hold":
		return float(Rules.fish_hold(float(t))["cost"])
	return float((Shipyard.ladder(_col(key))["costs"] as Array)[t])


## The Fishing level that gives a tier for free (the port's rules), or 0:
## the fish hold by its levelRewards holdFloor, the ship's sailing upgrades
## by Shipyard.free_at. Static: the Locker's Boat tab reads it too, so the
## two screens never disagree.
static func _free_at(l: Array, i: int) -> int:
	if l[0] == "hold":
		var lr: Dictionary = Rules.data()["levelRewards"]
		for k: Variant in lr:
			if (lr[k] as Dictionary).get("holdFloor") != null and int(lr[k]["holdFloor"]) == i:
				return int(str(k))
		return 0
	return Shipyard.free_at(str(l[5]), float(i))


## The Fishing level a bought tier needs, or 0. Static, as _free_at.
static func _gate_at(l: Array, i: int) -> int:
	if l[0] == "hold":
		return Rules.gate("hold", str(i))
	return int(Js.num(Js.obj(Js.obj(Js.obj(Rules.data().get("levelGates")).get("ship")).get(str(l[5]))).get(str(i))))


static func _ladder(key: String) -> Array:
	for l: Array in LADDERS:
		if l[0] == key:
			return l
	return LADDERS[0]


## The bare number in a tier's value, for counting it up.
static func _figure(key: String, t: float) -> float:
	return _value(key, t).to_float()


# ── The page ───────────────────────────────────────────────────────────────────

func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	if _tab == "refit":
		_refits(box, v)
	else:
		_rig(box, v)


## Your boat as she sails, large on the sea, `tall` of the screen's height.
func _your_boat(v: Control, tall: float, light: Color = LAMP) -> void:
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.custom_minimum_size = Vector2(0, get_viewport_rect().size.y * tall)
	v.add_child(_stage)
	var lamp: Control = Control.new()
	lamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lamp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.add_child(lamp)
	Side.shine(lamp, "rare", false, false, light)
	_boat = Skipper.new()
	_boat.box_scale = _stage.custom_minimum_size.y / 135.0
	_stage.add_child(_boat)
	_boat.set_look(Skipper.look_of(session.profile()))
	var stand: Callable = func() -> void: _boat.position = Vector2(_stage.size.x * 0.52, _stage.size.y * 0.7)
	_stage.resized.connect(stand)
	stand.call()


# ── Refits ─────────────────────────────────────────────────────────────────────

func _refits(box: VBoxContainer, v: VBoxContainer) -> void:
	_nums.clear()
	for l: Array in LADDERS:
		_refit(box, l)
	_your_boat(v, 0.5)
	# Said where it matters: once the plus is asking.
	if _asking != "":
		var wait: int = 0
		for l: Array in LADDERS:
			if l[0] == _asking:
				wait = _free_at(l, int(_tier(_asking)) + 1)
		_words(v, "A refit can't be undone or refunded." + (" It's free at Fishing %d if you'd rather wait." % wait if wait > 0 else ""), 25)


## One stat: its part of the boat, its steps, what it gives, and the next step.
func _refit(box: VBoxContainer, l: Array) -> void:
	var key: String = l[0]
	var t: int = int(_tier(key))
	var mx: int = _max(key)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	h.custom_minimum_size = Vector2(0, 128)
	h.mouse_filter = Control.MOUSE_FILTER_STOP
	# What the number is, and when the next one comes free, are on the hover.
	var later: int = _free_at(l, t + 1) if t < mx else 0
	h.tooltip_text = "%s\n%s %s%s" % [EXPLAIN[key], _value(key, t), l[4], "\nThe next one is free at Fishing %d." % later if later > 0 else ""]
	_field.pad(0, box).add_child(h)
	Side.picture(h, Skipper.tex(l[1]), 84.0, 80.0).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var a: VBoxContainer = _col_in(h, 0.0)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.add_theme_constant_override("separation", 6)
	Side.word(a, l[2], 31, Side.ink(night))
	var marks: Marks = Marks.new()
	marks.at = t
	marks.of = mx
	marks.night = night
	marks.custom_minimum_size = Vector2(mx * 23.0, 20)
	a.add_child(marks)
	var b: VBoxContainer = _col_in(h, 170.0)
	b.add_theme_constant_override("separation", -5)
	_nums[key] = Side.word(b, _value(key, t), 40, Side.ink(night))
	if Pad.on:
		Side.word(b, l[4], 22, Side.soft(night), false, "read")
	for w: Node in b.get_children():
		(w as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var c: VBoxContainer = _col_in(h, 250.0)
	c.add_theme_constant_override("separation", 5)
	if t >= mx:
		_beside(c, "Fully upgraded", 23, Side.soft(night))
		return
	if _asking == key:
		var pay: Side.Tag = _plus(c, key, "Pay %s ⟡" % Js.thousands(_cost(key, t + 1)), false, func() -> void: _fit_out(l))
		pay.grab_focus.call_deferred()
		_plus(c, "", "Not yet", false, func() -> void:
			_asking = ""
			_at = key
			_paint(), true)
		return
	var cost: float = _cost(key, t + 1)
	var need: int = _gate_at(l, t + 1)
	var shut: bool = need > 0 and session.level() < need
	var short: bool = Js.num(session.profile().get("doubloons")) < cost
	if shut:
		_beside(c, "Opens at Fishing %d" % need, 24, Side.ink(night))
		_beside(c, "%s ⟡ for %s" % [Js.thousands(cost), _value(key, t + 1)], 21, Side.soft(night))
		if later > 0 and Pad.on:
			_beside(c, "Free at Fishing %d" % _free_at(l, t + 1), 21, Side.soft(night))
		return
	var tag: Side.Tag = _plus(c, key, "+  %s ⟡" % Js.thousands(cost), short or _busy, func() -> void:
		_asking = key
		Sound.plip()
		_paint())
	if _at == key and not tag.disabled:
		_at = ""
		tag.grab_focus.call_deferred()
	_beside(c, "for %s" % _value(key, t + 1), 24, Side.ink(night))
	if later > 0 and Pad.on:
		_beside(c, "Free at Fishing %d" % later, 21, Side.soft(night))


func _col_in(h: Control, w: float) -> VBoxContainer:
	var c: VBoxContainer = VBoxContainer.new()
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.custom_minimum_size = Vector2(w, 0)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(c)
	return c


func _beside(c: Control, t: String, px: int, col: Color) -> void:
	Side.word(c, t, px, col, false, "read").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## The button in a stat's own row.
func _plus(c: Control, key: String, t: String, off: bool, press: Callable, quiet: bool = false) -> Side.Tag:
	var b: Side.Tag = Side.Tag.new(t, night, true, quiet)
	b.add_theme_font_size_override("font_size", 24)
	b.disabled = off
	b.set_meta("key", "fit/" + key)
	b.pressed.connect(press)
	c.add_child(b)
	return b


## Pay for the next rung.
func _fit_out(l: Array) -> void:
	if _busy:
		return
	_busy = true
	_error = ""
	_asking = ""
	_at = l[0]
	var was: float = _figure(l[0], _tier(l[0]))
	_paint()
	var r: Variant
	if l[0] == "hold":
		r = await session.act("upgradeFishHold")
	else:
		r = await session.act("buyShipyardTier", [l[5]])
	_busy = false
	if not is_inside_tree():
		return
	if r is Dictionary and (r as Dictionary).has("error"):
		_error = str(r["error"])
	elif r == null:
		_error = "That didn't go through. Try again."
	else:
		session.persist()
		Sound.clunk()
		Rumble.buzz([0, 30, 40, 60])
	_say(_error)
	_paint()
	if _error == "":
		_fitted(l[0], was)


## She is fitted: the boat settles on her new weight and the number counts up.
func _fitted(key: String, was: float) -> void:
	var big: Label = _nums.get(key)
	if _boat == null or big == null or not is_instance_valid(big):
		return
	var full: String = _value(key, _tier(key))
	var unit: String = full.lstrip("0123456789.")
	var places: String = "%.1f" if full.contains(".") else "%.0f"
	Motion.count(big, was, full.to_float(), func(x: float) -> void:
		if is_instance_valid(big):
			big.text = (places % x) + unit)
	var y: float = _boat.position.y
	var tw: Tween = _boat.create_tween()
	tw.tween_property(_boat, "position:y", y + 12.0, 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_property(_boat, "position:y", y, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ── Your rig ───────────────────────────────────────────────────────────────────

func _rig(box: VBoxContainer, v: VBoxContainer) -> void:
	_field.tabs(_field.pad(0, box), SLOTS, _slot, func(k: Variant) -> void:
		_slot = String(k)
		_paint(), 25)
	_field.gap(12, box)
	var worn: Variant = LockerLoadout.worn(session, _slot, "")
	var g: GridContainer = _shelf(box, 4)
	for o: Array in LockerLoadout.options(session, _slot):
		var on: bool = (o[0] == null and worn == null) or (o[0] != null and worn != null and str(o[0]) == str(worn))
		var r: Side.Row = _thing(g, 138.0, on, LockerLoadout.art_of(session, o), str(o[1]), "", "", func() -> void: _wear(o[0]))
		r.mouse_entered.connect(_try_on.bind(o))
		r.focus_entered.connect(_try_on.bind(o))
		r.mouse_exited.connect(_try_on.bind([]))
	_field.gap(12, box)
	_says(box, LockerLoadout.HOW_TO_GET[_slot])
	_your_boat(v, 0.52)
	_worn_l = Side.word(v, "", 64, Side.ink(true), true)
	_try_on([])


## The boat wears what is pointed at; pointed at nothing, what is worn.
func _try_on(o: Array) -> void:
	if _boat == null or not is_instance_valid(_boat) or _worn_l == null or not is_instance_valid(_worn_l):
		return
	_boat.set_look(LockerLoadout.look_with(session, _slot, o))
	var shown: Array = o
	var worn: Variant = LockerLoadout.worn(session, _slot, "")
	if shown.is_empty() and worn == null:
		for x: Array in LockerLoadout.options(session, _slot):
			if x[0] == null:
				shown = x
	_worn_l.text = str(shown[1]) if not shown.is_empty() else LockerLoadout.name_for(session, _slot, "")


func _wear(id: Variant) -> void:
	var r: Dictionary = await LockerLoadout.equip(session, _slot, id)
	session.persist()
	if not is_inside_tree():
		return
	_refused(r)
	Sound.plip()
	_paint()


## A MARK FOR EACH STEP: what is fitted full, the rest faint.
class Marks:
	extends Control
	var at: int = 0
	var of: int = 1
	var night: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i: int in of:
			var x: float = i * 23.0
			var c: Color = Side.ink(night) if i < at else Color(Side.ink(night), 0.2)
			Side.slip(self, PackedVector2Array([Vector2(x + 2, 2), Vector2(x + 18, 0), Vector2(x + 17, 18), Vector2(x, 20)]), c)
