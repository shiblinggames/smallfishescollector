class_name ShipyardRoom
extends SideMenu
## THE SHIPYARD. Tie up at the Shipyard and this opens over the chart, with no
## panel (game/side.gd): the fishing side's cream field at the left, your own
## boat large on the softened sea.
##
## Two tabs. REFITS: five ladders, each a picture with what it gives you now,
## read in units people use (top speed in m/s, turning in degrees a second,
## pick-up in seconds to top speed, the hold in fish, the lantern in metres of
## light). The one picked stands on the sea as now and next, and its whole
## ladder as rising steps, each with its price; a refit cannot be undone, so
## the button asks once. YOUR RIG: what you own, slot by slot, tried on the boat
## as you point at it and worn with a press; the Tackle Shop ashore sells it.

const LockerLoadout = preload("res://game/locker_loadout.gd")
const LADDERS: Array = [
	# key, picture, name, colour (the Locker's dots), what the number is, column
	["hull", "refit_speed.png", "Speed", "#9fc9e8", "top speed", "hull_speed_tier"],
	["handling", "refit_turning.png", "Turning", "#7dd3fc", "how fast she turns", "hull_handling_tier"],
	["accel", "refit_pickup.png", "Pick-up", "#a7f3d0", "to reach top speed", "hull_accel_tier"],
	["hold", "refit_hold.png", "Fish hold", "#f0c040", "before you have to sell", "fish_hold_tier"],
	["lantern", "refit_lantern.png", "Lantern", "#ffc07a", "of light after dark", "lantern_tier"],
]
const EXPLAIN: Dictionary = {
	"hull": "A faster boat crosses the sea in less time.",
	"handling": "She comes round quicker, with less drift.",
	"accel": "She is back at top speed sooner after every stop.",
	"hold": "More fish aboard before you have to sell. A full hold stops you casting.",
	"lantern": "A wider pool of light at night. It does nothing by day.",
}
const SLOTS: Array = [["rod", "Rod"], ["skin", "Look"], ["hat", "Hat"], ["boat", "Boat"], ["pet", "Pet"]]

var _busy: bool = false
var _asking: bool = false
var _error: String = ""
var _slot: String = "rod"
var _boat: Skipper
var _stage: Control
var _big: Label
var _worn_l: Label


func _init() -> void:
	heading = "The Shipyard"
	night = false
	wide = 640.0
	_tab = "refit"


func _tabs() -> Array:
	return [["refit", "Refits"], ["rig", "Your rig"]]


func _purses() -> Array:
	return [["purse", Js.num(session.profile().get("doubloons")), "%s ⟡"]]


func _opened() -> void:
	_asking = false


func _place() -> String:
	return _tab + (_slot if _tab == "rig" else "")


func _step_back() -> bool:
	if _asking:
		_asking = false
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
	var keys: Array = LADDERS.map(func(l: Array) -> String: return l[0])
	var now: String = _picked(keys, "hull")
	for l: Array in LADDERS:
		var key: String = l[0]
		var t: int = int(_tier(key))
		var mx: int = _max(key)
		_line(box, 112.0, key == now, Skipper.tex(l[1]), l[2], "%s %s" % [_value(key, t), l[4]], "Full" if t >= mx else "%d of %d" % [t, mx], func() -> void:
			_asking = false
			_choose(key))
	_refit(v, _ladder(now))


func _refit(v: VBoxContainer, l: Array) -> void:
	var key: String = l[0]
	var t: int = int(_tier(key))
	var mx: int = _max(key)
	_your_boat(v, 0.34, Color("#ffc07a") if key == "lantern" else LAMP)
	_title(v, l[2])
	_words(v, "A refit cannot be undone or refunded." if _asking else str(EXPLAIN[key]))
	_field.gap(6, v)
	var row: HBoxContainer = _row(v, 40)
	_big = _number(row, _value(key, t), l[4] if t >= mx else "now", Side.ink(true))
	if t < mx:
		_number(row, _value(key, t + 1), "next", Paper.NIGHT_GOLD)
	_field.gap(8, v)
	var steps: Steps = Steps.new()
	for i: int in mx + 1:
		var free: int = _free_at(l, i)
		var gate: int = _gate_at(l, i)
		steps.each.append([_value(key, i), "" if i <= t else "%s ⟡" % Js.thousands(_cost(key, i)), "" if i <= t else ("free at Fishing %d" % free if free > 0 else ("Fishing %d" % gate if gate > 0 else ""))])
	steps.at = t
	steps.custom_minimum_size = Vector2(0, 172)
	v.add_child(steps)
	_field.gap(10, v)
	if t >= mx:
		_words(v, "This is as far as she goes.", 26)
		return
	var cost: float = _cost(key, t + 1)
	var purse: float = Js.num(session.profile().get("doubloons"))
	var need: int = _gate_at(l, t + 1)
	if _busy:
		_button(v, "Fitting her out", func() -> void: pass, true)
	elif need > 0 and session.level() < need:
		_button(v, "Opens at Fishing %d" % need, func() -> void: pass, true)
	elif purse < cost:
		_button(v, "%s ⟡ short" % Js.thousands(cost - purse), func() -> void: pass, true)
	elif not _asking:
		_button(v, "Refit for %s ⟡" % Js.thousands(cost), func() -> void:
			_asking = true
			_paint())
	else:
		var two: HBoxContainer = _row(v, 16)
		_button(two, "Pay %s ⟡" % Js.thousands(cost), func() -> void: _fit_out(l)).grab_focus.call_deferred()
		_button(two, "Not yet", func() -> void:
			_asking = false
			_paint(), false, true).size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _number(row: Control, t: String, under: String, c: Color) -> Label:
	var one: VBoxContainer = VBoxContainer.new()
	one.mouse_filter = Control.MOUSE_FILTER_IGNORE
	one.add_theme_constant_override("separation", -8)
	row.add_child(one)
	var l: Label = Side.word(one, t, 58, c, true)
	Side.word(one, under, 23, Side.ink(true), true, "read")
	return l


## Pay for the next rung.
func _fit_out(l: Array) -> void:
	if _busy:
		return
	_busy = true
	_error = ""
	_asking = false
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
		_error = "That did not go through. Try again."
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
	if _boat == null or _big == null or not is_instance_valid(_big):
		return
	var full: String = _value(key, _tier(key))
	var unit: String = full.lstrip("0123456789.")
	var places: String = "%.1f" if full.contains(".") else "%.0f"
	Motion.count(_big, was, full.to_float(), func(x: float) -> void:
		if is_instance_valid(_big):
			_big.text = (places % x) + unit)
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
	var g: GridContainer = _shelf(box, 3)
	for o: Array in LockerLoadout.options(session, _slot):
		var on: bool = (o[0] == null and worn == null) or (o[0] != null and worn != null and str(o[0]) == str(worn))
		var art: String = str(o[2])
		# Nothing worn: the captain as they come.
		var tex: Texture2D = Skipper.look_art(session.profile().get("character_color"))
		if art.begins_with("look:"):
			tex = Skipper.look_art(art.trim_prefix("look:"))
		elif art != "":
			tex = Skipper.tex(art.trim_prefix("/"))
		var r: Side.Row = _thing(g, 138.0, on, tex, str(o[1]), "", "", func() -> void: _wear(o[0]))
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


## THE LADDER AS STEPS: a flat slip a tier, each taller than the last; what is
## fitted in cream, the next in gold, the rest faint. Its number stands on it,
## its price and the level it wants under it.
class Steps:
	extends Control
	## [[value, price, level], ...]
	var each: Array = []
	var at: int = 0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _words(f: Font, t: String, px: int, x: float, y: float, w: float, c: Color) -> void:
		while px > 14 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w:
			px -= 1
		var p: Vector2 = Vector2(x + (w - f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) / 2.0, y)
		draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Side.OUTLINE)
		draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)

	func _draw() -> void:
		var n: int = each.size()
		if n == 0:
			return
		var w: float = minf(132.0, size.x / n)
		var x0: float = (size.x - w * n) / 2.0
		var foot: float = size.y - 50.0
		var f: Font = Kit.font("read", 700)
		for i: int in n:
			var h: float = lerpf(16.0, foot - 30.0, float(i + 1) / n)
			var x: float = x0 + w * i
			var c: Color = Side.paper(false) if i <= at else (Paper.NIGHT_GOLD if i == at + 1 else Color(Side.ink(true), 0.22))
			Side.slip(self, PackedVector2Array([Vector2(x + 5, foot - h + 3), Vector2(x + w - 6, foot - h), Vector2(x + w - 4, foot), Vector2(x + 4, foot)]), c)
			var ink: Color = Color(Side.ink(true), 1.0 if i <= at + 1 else 0.75)
			_words(f, str(each[i][0]), 21, x, foot - h - 8.0, w - 4.0, ink)
			_words(f, str(each[i][1]), 20, x, foot + 21.0, w - 4.0, Color(Paper.NIGHT_GOLD, ink.a))
			_words(f, str(each[i][2]), 18, x, foot + 42.0, w - 4.0, ink)
