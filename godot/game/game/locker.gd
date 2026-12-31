class_name Locker
extends SideMenu
## THE LOCKER: what she carries, with no panel (game/side_menu.gd, the fishing
## side's cream). The sea does not go away: on LOADOUT, BOAT and CRATES the
## camera pushes in on HER boat (Sea.stage) and sets it on the open side, so
## what is pointed at is tried on the real boat, and a crate is opened on the
## real water. YOUR RIG (tab "loadout"): everything you fish with, each
## piece saying what it does, and what you own for the one pressed. LOOKS:
## colours, hats and pets, which never touch the catch. After what is hers
## comes what is still to find, as shapes (LockerLoadout.missing). BOAT: her hull and what she is fitted with. HOLD:
## every fish aboard and what it fetches. CRATES: what each can hold and how
## much of it is yours. ORDERS: the day's three and the Master's. LOG opens the
## Almanac over it. Equip only; nothing is bought here.
##
## This file is the shell and the Boat and Orders tabs; Loadout, Hold and
## Crates live in locker_loadout.gd, locker_hold.gd and locker_crates.gd.

const LockerLoadout = preload("res://game/locker_loadout.gd")
const LockerHold = preload("res://game/locker_hold.gd")
const LockerCrates = preload("res://game/locker_crates.gd")
const ORDER: Array[String] = ["loadout", "looks", "boat", "hold", "crates", "orders", "log"]
## The tabs that stand on the live sea.
const ON_SEA: Array[String] = ["loadout", "looks", "boat", "crates"]

var sea: Sea
var hud: FishingHud
var tab: String:
	get:
		return _tab
	set(t):
		_tab = t
var slot: String = "rod"

var _veil: ColorRect
var _soft: Control
var _almanac: Almanac
var _worn_l: Label
var _does_box: VBoxContainer
var _trying: Array = ["__"]
var _hold_sort: String = "value"
var _crate_sel: String = ""
## A crate opening on the sea.
var _opening: bool = false


func _init() -> void:
	night = false
	wide = 700.0
	heading = "The Locker"
	_tab = "loadout"


func _ready() -> void:
	session = sea.session
	# The fishing side, whatever opened it.
	set_meta("night_root", false)
	# The live sea dims round her.
	_veil = ColorRect.new()
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm: ShaderMaterial = ShaderMaterial.new()
	vm.shader = preload("res://game/fx/locker_veil.gdshader")
	_veil.material = vm
	add_child(_veil)
	# (Opened straight on the looks, the slot is still a rod until this.)
	_opened()
	super()
	_soft = get_child(1)
	_stand()


func close() -> void:
	if Motion.closing(self):
		return
	sea.stage = null
	if _almanac != null:
		_almanac.mark_read()
	_wear(Skipper.look_of(session.profile()))
	super()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("locker"):
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_TAB:
		get_viewport().set_input_as_handled()
		_show_tab(ORDER[(ORDER.find(_tab) + 1) % ORDER.size()])
	else:
		super(event)


func _process(_delta: float) -> void:
	var m: ShaderMaterial = _veil.material
	m.set_shader_parameter("u_focus", sea._boat.get_global_transform_with_canvas().origin)
	m.set_shader_parameter("u_res", get_viewport_rect().size)


func line_out() -> bool:
	return not (hud.phase == "idle" or hud.phase == "result")


# ── The page ──────────────────────────────────────────────────────────────────

func _tabs() -> Array:
	return [["loadout", "Your rig"], ["looks", "Looks"], ["boat", "Boat"], ["hold", "Hold"], ["crates", "Crates", LockerCrates.crate_count(self) > 0], ["orders", "Orders", Orders.ready_count(session.store, session.uid) > 0], ["log", "Log"]]


func _show_tab(t: String) -> void:
	_tab = t
	_say("")
	_opened()
	_paint()


func _opened() -> void:
	if _tab == "boat":
		slot = "boat"
	elif _tab == "loadout" and slot in ["boat", "skin", "hat", "pet"]:
		slot = "rod"
	elif _tab == "looks" and not slot in ["skin", "hat", "pet"]:
		slot = "skin"
	_trying = ["__"]


func _place() -> String:
	return _tab + (slot if _tab in ["loadout", "looks"] else (_crate_sel if _tab == "crates" else ""))


func _purses() -> Array:
	return [["d", Js.num(session.profile().get("doubloons")), "%s ⟡"]] if _tab in ["hold", "orders"] else []


func _paint() -> void:
	if _tab == "log":
		_open_log()
	elif _almanac != null:
		_almanac.mark_read()
		_almanac.queue_free()
		_almanac = null
	super()
	_stand()


## What stands behind the page: her own boat on the live water, or the water
## softened. The Almanac covers both.
func _stand() -> void:
	if _soft == null:
		return
	var live: bool = _tab in ON_SEA and (_tab != "crates" or _opening)
	_veil.visible = live and not _opening
	_soft.visible = not live
	_field.visible = _tab != "log"
	_right.visible = _tab != "log"
	# She sits in the middle of the open side, high enough to leave room under
	# her for what is said. Not for the Log or the Hold: a push in nobody sees
	# reads as a strange zoom on the way out. With the crates she stands
	# further over: one comes up at her left, its prize over it.
	sea.stage = { "zoom": 2.3 if _tab == "crates" else 2.9, "shift": Vector2(-(wide + Side.Field.WANDER) / 2.0 - (185.0 if _tab == "crates" else 0.0), 0.0 if _tab == "crates" else 165.0) } if _tab in ON_SEA else null


func _rest() -> Array:
	return { "hold": [320, 296], "crates": [308, 288], "orders": [400, 324] }.get(_tab, [])


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	match _tab:
		"loadout", "looks":
			LockerLoadout.build(self, box, v)
		"boat":
			_boat_page(box, v)
		"hold":
			LockerHold.build(self, box, v)
		"crates":
			LockerCrates.build(self, box, v)
		"orders":
			_orders(box, v)


func _open_log() -> void:
	if _almanac != null:
		return
	_almanac = Almanac.new()
	_almanac.session = session
	_almanac.closed.connect(close)
	_almanac.back.connect(_show_tab.bind("loadout"))
	add_child(_almanac)


# ── Boat ───────────────────────────────────────────────────────────────────────

## HER HULL to wear (from crates) and what she is FITTED with (from the
## Shipyard): each one's figure now, the next, and how it comes.
func _boat_page(box: VBoxContainer, v: VBoxContainer) -> void:
	v.alignment = BoxContainer.ALIGNMENT_END
	_head(box, LockerLoadout.counted(self, "Boats", "boat"))
	LockerLoadout.shelf(self, box, LockerLoadout.options(session, "boat") + LockerLoadout.missing(session, "boat"))
	_head(box, "Boat upgrades")
	var fit: String = str(_picks.get("boat", ""))
	for l: Array in ShipyardRoom.LADDERS:
		var at: int = int(Js.num(session.profile().get(l[5])))
		var top: int = (Rules.data()["fishHoldTiers"] as Array).size() - 1 if l[0] == "hold" else Shipyard.max_tier(l[5])
		_line(box, 80.0, l[0] == fit, Skipper.tex(l[1]), l[2], "%s %s" % [ShipyardRoom._value(l[0], float(at)), l[4]], "Full" if at >= top else "%d of %d" % [at, top], func() -> void: _choose("" if l[0] == fit else l[0]))
		if l[0] == fit:
			# As tall a page as the hull's, so the name keeps its line.
			var page: VBoxContainer = VBoxContainer.new()
			page.custom_minimum_size.y = 411.0
			page.add_theme_constant_override("separation", 9)
			page.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(page)
			v = page
			_title(v, l[2])
			var each: Array = [[ShipyardRoom._value(l[0], float(at)), l[4] if at >= top else "now"]]
			if at < top:
				each.append([ShipyardRoom._value(l[0], float(at + 1)), "next"])
			Side.numbers(v, each)
			_words(v, _next_fit(l, at, top))
	if fit == "":
		LockerLoadout.name_plate(self, v)
		_does_box = VBoxContainer.new()
		_does_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_does_box.custom_minimum_size = Vector2(0, 70)
		v.add_child(_does_box)
		LockerLoadout.try_on(self, [])
	# Under her, not at the foot of the screen.
	if fit == "":
		_field.gap(250, v)


func _next_fit(l: Array, at: int, top: int) -> String:
	if at >= top:
		return "You've got the best one."
	var free: int = ShipyardRoom._free_at(l, at + 1)
	if free > 0:
		return "The next is free at Fishing %d." % free
	var gate: int = ShipyardRoom._gate_at(l, at + 1)
	return "The Shipyard fits the next for %s ⟡%s." % [Js.thousands(ShipyardRoom._cost(l[0], at + 1)), "" if gate <= session.level() else ", from Fishing %d" % gate]


# ── Orders ─────────────────────────────────────────────────────────────────────

## THE DAY'S ORDERS (core/orders.gd): three orders, each claimed for its
## doubloons; all three claimed, the board is swept for a fishing crate and a
## new board comes up at once. The Master order (Fishing 75) runs beside it.
func _orders(box: VBoxContainer, v: VBoxContainer) -> void:
	var st: Dictionary = RulesApi.run(session.store, session.uid, "ordersState", [])
	var m: Dictionary = st["master"]
	var rows: Array = []
	for i: int in 3:
		rows.append({ "key": str(i), "o": st["orders"][i], "got": float(st["progress"][i]), "claimed": st["claimed"][i] == true, "pays": "%s ⟡" % Js.thousands(float(st["orders"][i]["reward"])) })
	if not m.is_empty():
		rows.append({ "key": "3", "o": m, "got": float(st["masterProgress"]), "claimed": false, "pays": "a crate of any kind" })
	var first: String = "sweep" if st["sweepable"] else ""
	for r: Dictionary in rows:
		if first == "" and not r["claimed"] and float(r["got"]) >= float(r["o"]["target"]):
			first = r["key"]
	for r: Dictionary in rows:
		if first == "" and not r["claimed"]:
			first = r["key"]
	var now: String = _picked(["0", "1", "2", "3", "sweep"], first)
	for r: Dictionary in rows.slice(0, 3):
		_order_line(box, v, r, now)
	var crate: Texture2D = CrateMoment._tex("crateclosed.png")
	var left: int = (st["claimed"] as Array).filter(func(c: Variant) -> bool: return c != true).size()
	_line(box, 100.0, now == "sweep", crate, "Sweep the board", "Ready" if st["sweepable"] else "%d still to claim" % left, "", func() -> void: _choose("sweep"))
	if now == "sweep":
		_picture(v, crate, 0.36)
		_title(v, "Sweep the board")
		_words(v, "Claim all three orders, then sweep the board for a fishing crate. A new board comes up at once.")
		_field.gap(10, v)
		_button(v, "Sweep it" if st["sweepable"] else "%d still to claim" % left, func() -> void: _order_act("sweepOrders", []), not st["sweepable"])
	_head(box, "The Master order")
	if m.is_empty():
		_says(box, "A harder order of its own, paid with a crate of any kind. It opens at Fishing %d." % int(Rules.data()["daily"]["masterMinLevel"]))
	else:
		_order_line(box, v, rows[3], now)


func _order_line(box: VBoxContainer, v: VBoxContainer, r: Dictionary, now: String) -> void:
	var o: Dictionary = r["o"]
	var goal: float = float(o["target"])
	var got: float = minf(float(r["got"]), goal)
	var done: bool = got >= goal
	var art: Texture2D = order_art(o)
	_line(box, 100.0, r["key"] == now, art, o["label"], "Claimed" if r["claimed"] else ("Done. It pays %s" % r["pays"] if done else "%s of %s" % [Js.thousands(got), Js.thousands(goal)]), "", func() -> void: _choose(r["key"]))
	if r["key"] != now:
		return
	_picture(v, art, 0.34)
	_title(v, o["label"])
	Side.numbers(v, [["%s of %s" % [Js.thousands(got), Js.thousands(goal)], "so far"], [str(r["pays"]).capitalize() if r["key"] == "3" else r["pays"], "it pays"]], 50)
	_field.gap(8, v)
	Side.Level.on(v, got / maxf(1.0, goal))
	_field.gap(14, v)
	if r["claimed"]:
		_words(v, "Claimed.")
	else:
		_button(v, "Claim it" if done else "Not done yet", func() -> void: _order_act("claimOrder", [int(r["key"])]), not done)


## What an order is about: a fish you have landed in that water, a hook for
## perfect catches, the hold for worth.
func order_art(o: Dictionary) -> Texture2D:
	match str(o["type"]):
		"land_perfects":
			return Skipper.tex("hook_gold_big.png")
		"earn_value":
			return Skipper.tex("refit_hold.png")
	var best: Dictionary = {}
	for f: Dictionary in session.save["species"]:
		if Js.num(Js.obj(session.save["lifetime"].get(Js.key(f["id"]))).get("n")) <= 0.0 or (o.has("zone") and f["habitat"] != o["zone"]):
			continue
		if o.has("minRarity") and Js.num(f.get("bite_rarity")) < float(o["minRarity"]):
			continue
		if best.is_empty() or Js.num(f.get("bite_rarity")) < Js.num(best.get("bite_rarity")):
			best = f
	return Skipper.tex(Almanac._art(str(best["name"]))) if not best.is_empty() else Skipper.tex("hook_bronze_big.png")


func _order_act(op: String, args: Array) -> void:
	var r: Variant = await session.act(op, args)
	session.persist()
	hud.refresh()
	if not is_inside_tree():
		return
	if _refused(r):
		Sound.slack()
	else:
		_picks.erase("orders")
		var crate: bool = r is Dictionary and (r as Dictionary).has("crate")
		if crate:
			_say("%s stowed with your crates." % CrateMoment.TIERS.get(str(r["crate"]), CrateMoment.TIERS["wooden"])[0], GOOD)
		Sound.chest(crate)
	_paint()


# ── Crates and Loadout (their own files) ──────────────────────────────────────

## Opens one crate of a tier on the sea (the tests drive this too).
func _open_crate(tier: String) -> void:
	LockerCrates.open_crate(self, tier)


func pick_slot(s: String) -> void:
	slot = s
	_show_tab("looks" if s in ["skin", "hat", "pet"] else "loadout")


func _wear(look: Dictionary) -> void:
	sea._boat.set_look(look)
