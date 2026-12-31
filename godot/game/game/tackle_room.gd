class_name TackleRoom
extends Room
## THE TACKLE SHOP (docking). A menu with no panel (game/side.gd; Kong,
## 2026-12-28): the shelf open down the left as pictures side by side, a word
## for each shelf over them (a dot where something new can be bought now), and
## the one picked shown large on the sea, with what it does as numbers and one
## button. Rods, hooks, reels, lines (earned by species, never bought), bait
## by the bundle, hats and specials.
##
## Opening a shelf picks what comes next for this captain. Selling a rod asks
## once more on its own button. EVERY ROD IS ON THE SHELF (Kong, 2026-12-29),
## the four only met out at sea too: "Not sold here", and a word of where to
## look. The Completionist stands last among the rods;
## owned, up to three rods' own effects are forged into it (the shelf becomes
## the rods to choose from). Every purchase is Harbour.*, the ported rules; a
## refusal shows along the top of the sea.

const Loads: GDScript = preload("res://game/locker_loadout.gd")

const Pull = preload("res://game/crew_pull.gd")
const SHELVES: Array = [["rod", "Rods"], ["hook", "Hooks"], ["reel", "Reels"], ["line", "Line"], ["bait", "Bait"], ["hat", "Hats"], ["special", "Specials"]]
const COMPLETIONIST_TIER: float = 14.0
const FIELD_W: float = 820.0
## The words' room inside the field.
const INNER: float = FIELD_W - Side.LEFT - Side.RIGHT
const GAP: int = 8
## The light behind gear on the sea: dark rods and hooks need one.
const LAMP: Color = Color(0.93, 0.86, 0.68)
const GOOD: Color = Color(0.62, 0.92, 0.66)
const BAD: Color = Color(1.0, 0.64, 0.54)
## What two rods do that no number says, in full where there is room for it.
const GIFTS: Dictionary = {
	"galaxy": "After a catch, you can swap it for a different fish from the same water.",
	"yoons": "3 perfect catches in a row bring quicker bites, 5 land three fish at a time, and 10 draw rarer fish.",
}
const BUNDLES: Array[int] = [10, 25]

## The shelf last open, kept between visits.
static var _last: String = "rod"

var section: String = ""
var _error: String = ""
## Which rods are listed: all, owned, unowned.
var _ownership: String = "all"
var _sell_confirm: float = -1.0
var _busy: String = ""
## What is picked on each shelf (its tier, id or type).
var _picks: Dictionary = {}
var _forging: bool = false
## The rods chosen for the Completionist (their tiers), null until opened.
var _comp_pick: Variant = null
var _field: Side.Field = null
var _right: Control = null
var _list_scroll: ScrollContainer = null
var _keep: Dictionary = {}
var _drawn: String = ""
var _refocus: bool = false
var _purse_was: float = -1.0


func _init() -> void:
	title = "Tackle Shop"
	section = _last


func _ready() -> void:
	super._ready()
	_field.come_in()


## The sea, the open side's holder and the field; the Room's own column is
## not used here.
func _backdrop() -> void:
	Side.sea(self)
	_right = Side.open_side(self, FIELD_W)
	_field = Side.Field.new(FIELD_W, false)
	add_child(_field)


func rebuild() -> void:
	_scroll.visible = false
	if _list_scroll != null and is_instance_valid(_list_scroll):
		_keep[_drawn] = _list_scroll.scroll_vertical
	for holder: Control in [_field.col, _right]:
		for c: Node in holder.get_children():
			holder.remove_child(c)
			c.queue_free()
	_list_scroll = null
	_drawn = "forge" if _forging else section
	_build()
	_refocus = false
	if _list_scroll != null:
		_list_scroll.set_deferred("scroll_vertical", int(_keep.get(_drawn, 0)))


# ── What the captain has ───────────────────────────────────────────────────────

func _p() -> Dictionary:
	return session.profile()


func _lvl() -> int:
	return session.level()


func _dbl() -> float:
	return Js.num(_p().get("doubloons"))


func _tier(col_name: String) -> int:
	return int(Js.num(_p().get(col_name)))


func _req(rod: Dictionary) -> int:
	return int(((Rules.data()["rodShop"] as Dictionary)[Js.key(rod["tier"])] as Dictionary)["levelReq"])


## Every rod held, with the free Bamboo counted as always owned.
func _owned_rods() -> Dictionary:
	var out: Dictionary = {}
	for t: Variant in session.store.held_rod_tiers(session.uid):
		out[float(t)] = true
	for r: Dictionary in Rules.data()["rods"]:
		if float(r["cost"]) == 0.0 and r.get("earnedOnly") != true and r.get("traderOnly") != true:
			out[float(r["tier"])] = true
	return out


static func speed_pct(rod: Dictionary) -> int:
	return int(Js.round((1.0 - Rules.rod_wait_mult(rod)) * 100.0))


static func _pct(x: float) -> String:
	return "%d%%" % int(Js.round(x * 100.0))


## WHAT A ROD DOES, as numbers and what each is (Side.numbers), its own gift
## first.
static func effects(rod: Dictionary) -> Array:
	var out: Array = []
	var dc: float = Js.num(rod.get("doubleCatchChance"))
	if dc > 0.0:
		out.append([_pct(dc), "Double catch"])
	if Js.num(rod.get("retryOnMissChance")) > 0.0:
		out.append([_pct(float(rod["retryOnMissChance"])), "Miss retry"])
	if Js.num(rod.get("instantBiteChance")) > 0.0:
		out.append([_pct(float(rod["instantBiteChance"])), "Instant bite"])
	if Js.num(rod.get("jackpotChance")) > 0.0:
		out.append(["×%s" % Js.text(rod.get("jackpotMultiplier")), "Jackpot"])
	if float(Js.nz(rod.get("crateChanceMult"), 1.0)) > 1.0:
		out.append(["×%s" % Js.text(rod["crateChanceMult"]), "Crate odds"])
	if float(Js.nz(rod.get("perfectXpMult"), 1.0)) > 1.0:
		out.append(["×%s" % Js.text(rod["perfectXpMult"]), "Perfect XP"])
	if Js.num(rod.get("rarityBonus")) > 0.0:
		out.append(["+%s" % _pct(float(rod["rarityBonus"])), "Rare bias"])
	if Js.num(rod.get("catchZoneBonus")) > 0.0:
		out.append(["+%s°" % Js.text(rod["catchZoneBonus"]), "Catch zone"])
	if Js.num(rod.get("perfectZoneBonus")) > 0.0:
		out.append(["+%s°" % Js.text(rod["perfectZoneBonus"]), "Perfect zone"])
	if speed_pct(rod) > 0:
		out.append(["%d%%" % speed_pct(rod), "Faster bites"])
	return out


## What it does that is not a number.
static func effect_words(rod: Dictionary) -> String:
	var out: Array[String] = []
	if rod.get("snagImmune") == true:
		out.append("Never snags.")
	if Js.truthy(rod.get("wormhole")):
		out.append("Wormhole reroll.")
	if Js.num(rod.get("jackpotChance")) > 0.0:
		out.append("The jackpot's odds rise in the Shallows.")
	return " ".join(out)


## The same in one line ("+8° catch zone").
static func effect_lines(rod: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for e: Array in effects(rod):
		out.append("%s %s" % [e[0], str(e[1]).to_lower()])
	if effect_words(rod) != "":
		out.append(effect_words(rod).trim_suffix("."))
	return out


func _completionist() -> Dictionary:
	return Harbour.completionist_progress(session.store, session.uid)


## Level reached and purse deep enough.
func _can(cost: float, req: int) -> bool:
	return _lvl() >= req and _dbl() >= cost


## Whether this shelf has something new to buy now (its dot).
func _waiting(key: String) -> bool:
	match key:
		"hook", "reel":
			var list: Array = Rules.data()[key + "s"]
			var t: int = _tier(key + "_tier") + 1
			return t < list.size() and _can(float(list[t]["cost"]), int(list[t]["levelReq"]))
		"rod":
			var owned: Dictionary = _owned_rods()
			return _shop_rods().any(func(r: Dictionary) -> bool: return _sold(r) and not owned.has(float(r["tier"])) and _can(float(r["cost"]), _req(r))) \
				or (session.store.rod_held(session.uid, "completionist") <= 0.0 and _completionist()["eligible"])
		"bait":
			return Harbour.worms_ready(_p())
		"special":
			return _special_list().any(func(d: Dictionary) -> bool: return _special_deal(d)["can"])
	return false


# ── The page ───────────────────────────────────────────────────────────────────

func _back() -> void:
	if _forging:
		_forging = false
		_comp_pick = null
		rebuild()
	else:
		close()


func _open(key: String) -> void:
	Rumble.buzz([0, 14])
	section = key
	_last = key
	_error = ""
	_sell_confirm = -1.0
	_forging = false
	_comp_pick = null
	_keep.erase(key)
	rebuild()


func _build() -> void:
	var top: VBoxContainer = _field.pad(0)
	Side.word(top, "Forge gifts in" if _forging else title, 66, Side.ink(false))
	_field.gap(4, top)
	if _forging:
		Side.word(top, "Pick up to %d rods. The Completionist takes on what they do." % int(Rules.data()["completionist"]["maxEffects"]), 22, Side.soft(false), false, "read")
	else:
		_field.tabs(top, SHELVES.map(func(s: Array) -> Array: return [s[0], s[1], _waiting(s[0])]), section, func(k: Variant) -> void: _open(String(k)), 22)
	if section == "rod" and not _forging:
		_field.gap(2, top)
		var o: Array = [["all", "Every rod"], ["owned", "Yours"], ["unowned", "Not yours yet"]]
		_field.tabs(top, o, _ownership, func(k: Variant) -> void:
			_ownership = String(k)
			_keep.erase("rod")
			rebuild(), 18)
	_field.gap(14)
	_top_bar()
	var l: Dictionary = _field.list()
	_list_scroll = l["scroll"]
	var box: VBoxContainer = l["box"]
	var v: VBoxContainer = Side.show_col(_right)
	if _forging:
		_forge_shelf(box)
		_forge_side(v)
		return
	Side.settle.call_deferred(v, { "rod": [348, 312], "hook": [302, 270], "reel": [302, 270], "line": [440, 370], "bait": [330, 300], "hat": [470, 342], "special": [440, 342] }.get(section, []))
	match section:
		"rod": _rods(box, v)
		"hook", "reel": _rungs(box, v, section)
		"line": _lines(box, v)
		"bait": _bait(box, v)
		"hat": _hats(box, v)
		"special": _specials(box, v)


## The purse beside the way out, and a refusal before them.
func _top_bar() -> void:
	var bar: HBoxContainer = Side.top_bar(_right, close)
	var now: float = _dbl()
	var pl: Label = Side.word(bar, "%s ⟡" % Js.thousands(now), 34, Paper.NIGHT_GOLD, true)
	bar.move_child(pl, 0)
	if _purse_was >= 0.0 and _purse_was != now:
		Motion.count(pl, _purse_was, now, func(x: float) -> void:
			pl.text = "%s ⟡" % Js.thousands(round(x)))
	_purse_was = now
	if _error != "":
		Side.bar_word(bar, _error, 22, BAD)


## A shelf: pictures side by side, `cols` to a row.
func _shelf(box: VBoxContainer, cols: int) -> GridContainer:
	var g: GridContainer = GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", GAP)
	g.add_theme_constant_override("v_separation", GAP)
	_field.pad(0, box).add_child(g)
	return g


## One thing on it. mine: owned; shut: not yet within reach (its picture is
## faint).
func _thing(g: GridContainer, h: float, key: Variant, art: String, name: String, sub: String, shut: bool = false) -> Side.Row:
	var on: bool = _picks.get(section) == key and not _forging
	var w: float = floorf((INNER - GAP * (g.columns - 1)) / g.columns)
	var r: Side.Row = Side.tile(_field, g, w, h, on, Skipper.shelf_tex(art), name, sub)
	if shut and not on:
		(r.get_meta("pic") as Control).modulate.a = 0.5
	r.pressed.connect(func() -> void:
		_picks[section] = key
		_error = ""
		_sell_confirm = -1.0
		_refocus = true
		Rumble.tap(8)
		rebuild())
	if on and _refocus:
		r.grab_focus.call_deferred()
	return r


## What stands picked on this shelf: still there, or `first`.
func _picked(keys: Array, first: Variant) -> Variant:
	if not _picks.has(section) or not keys.has(_picks[section]):
		_picks[section] = first
	return _picks[section]


# ── On the sea ─────────────────────────────────────────────────────────────────

## The picture, `tall` of the screen's height, a soft light behind it.
## own: its own colour of light; grand: a Legendary's (Side.Splendor).
func _picture(v: VBoxContainer, art: String, tall: float, own: Color = LAMP, grand: bool = false) -> void:
	var h: float = get_viewport_rect().size.y * tall
	var p: TextureRect = Side.picture(v, Skipper.shelf_tex(art), h, h * 1.25)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	Side.shine(p, "chase" if grand else "rare", false, grand, own)
	_field.gap(10, v)


func _title(v: VBoxContainer, t: String) -> void:
	Side.fit(Side.word(v, t, 68, Side.ink(true), true), get_viewport_rect().size.x - FIELD_W - Side.Field.WANDER - 80.0, 68, 36)


func _words(v: VBoxContainer, t: String, px: int = 25) -> void:
	if t != "":
		Side.word(v, t, px, Side.ink(true), true, "read", true)


## THE BUTTON for something sold: what it costs, or what is still missing.
func _buy(v: VBoxContainer, key: String, cost: float, req: int, on_press: Callable) -> void:
	_field.gap(14, v)
	var b: Side.Tag
	if _lvl() < req:
		b = Side.Tag.new("Opens at Fishing %d" % req)
		b.disabled = true
		v.add_child(b)
		_field.gap(4, v)
		Side.climb(v, "Fishing", _lvl(), req)
		return
	b = Side.Tag.new("Buying" if _busy == key else "Buy for %s ⟡" % Js.thousands(cost))
	b.disabled = _busy != "" or _dbl() < cost
	b.pressed.connect(on_press)
	v.add_child(b)
	if _dbl() < cost:
		Side.climb(v, "Your purse", _dbl(), cost, " ⟡")


## What a tile says under its name.
func _price(cost: float, req: int) -> String:
	return "Fishing %d" % req if _lvl() < req else "%s ⟡" % Js.thousands(cost)


# ── Rods ───────────────────────────────────────────────────────────────────────

## Every rod but the Completionist: the ones sold here, cheapest first, then
## the ones only met out at sea.
func _shop_rods() -> Array:
	var rods: Array = (Rules.data()["rods"] as Array).filter(func(r: Dictionary) -> bool: return r.get("earnedOnly") != true)
	rods.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["cost"]) < float(b["cost"]) if _sold(a) == _sold(b) else _sold(a))
	return rods


static func _sold(rod: Dictionary) -> bool:
	return rod.get("traderOnly") != true


## Where to look for a rod this shop does not sell: a water, never a name.
static func _whereabouts(rod: Dictionary) -> String:
	for f: Dictionary in Rules.data()["regulars"]["folk"]:
		if f.get("rodTier") != null and float(f["rodTier"]) == float(rod["tier"]):
			for w: Dictionary in Chart.WATERS:
				if w["id"] == f["zoneId"]:
					return "Someone out in the %s has one, and only parts with it for a friend." % str(w["name"]).trim_prefix("The ")
	return "They say there is a captain out at sea who will wager one."


static func _rod_art(rod: Dictionary) -> String:
	return "%s_thumb.png" % rod.get("slug", "")


func _rods(box: VBoxContainer, v: VBoxContainer) -> void:
	var owned: Dictionary = _owned_rods()
	var comp: Dictionary = Rules.rod(COMPLETIONIST_TIER)
	var has_comp: bool = session.store.rod_held(session.uid, "completionist") > 0.0
	if has_comp:
		owned[COMPLETIONIST_TIER] = true
	else:
		owned.erase(COMPLETIONIST_TIER)
	var hand: float = float(_tier("rod_tier"))
	owned[hand] = true
	var list: Array = (_shop_rods() + [comp]).filter(func(r: Dictionary) -> bool:
		return _ownership == "all" or owned.has(float(r["tier"])) == (_ownership == "owned"))
	if list.is_empty():
		Side.word(_field.pad(0, box), "You own every rod there is.", 24, Side.soft(false), false, "read")
		return
	# What comes next: the first you can buy, else the one in hand.
	var tiers: Array = list.map(func(r: Dictionary) -> float: return float(r["tier"]))
	var first: float = hand if tiers.has(hand) else float(tiers[0])
	for r: Dictionary in list:
		if _sold(r) and not owned.has(float(r["tier"])) and float(r["tier"]) != COMPLETIONIST_TIER and _can(float(r["cost"]), _req(r)):
			first = float(r["tier"])
			break
	var pick: float = _picked(tiers, first)
	var g: GridContainer = _shelf(box, 3)
	for r: Dictionary in list:
		var t: float = float(r["tier"])
		var mine: bool = owned.has(t)
		var sub: String = "In your hand" if t == hand else ("Yours" if mine else ("Earned" if t == COMPLETIONIST_TIER else (_price(float(r["cost"]), _req(r)) if _sold(r) else "Not sold here")))
		_thing(g, 172.0, t, _rod_art(r), str(r["name"]).replace("Completionist Rod", "Completionist"), sub, not mine and (t == COMPLETIONIST_TIER or not _sold(r) or _lvl() < _req(r)))
	var rod: Dictionary = Rules.rod(pick)
	if pick == COMPLETIONIST_TIER:
		_completionist_side(v, rod, has_comp, hand)
	else:
		_rod_side(v, rod, owned.has(pick), pick == hand)


func _rod_side(v: VBoxContainer, rod: Dictionary, mine: bool, in_hand: bool) -> void:
	var tier: float = float(rod["tier"])
	var key: String = "rod%s" % Js.key(tier)
	_picture(v, _rod_art(rod), 0.44 if mine or _sold(rod) else 0.36, Color(str(rod.get("color", "#ffffff"))) if rod.get("glow") == true else LAMP)
	_title(v, str(rod["name"]))
	_does(v, rod)
	if not mine and not _sold(rod):
		_field.gap(14, v)
		_words(v, "Not sold here.", 28)
		_words(v, _whereabouts(rod), 26)
		return
	if not mine:
		_buy(v, key, float(rod["cost"]), _req(rod), func() -> void: _do(key, "purchaseRod", [tier], ["equipTackleRod", [tier]]))
		return
	_field.gap(14, v)
	if in_hand:
		_words(v, "In your hand.", 26)
	else:
		_use_rod(v, tier)
	# A friend's rod is a keepsake: it is not sold back here.
	if float(rod["cost"]) > 0.0 and _sold(rod):
		_field.gap(6, v)
		var refund: float = floorf(float(rod["cost"]) * float(Rules.data()["rodSellRate"]))
		var sure: bool = _sell_confirm == tier
		var sell: Side.Tag = Side.Tag.new("%s for %s ⟡" % ["Press again to sell" if sure else "Sell back", Js.thousands(refund)], true, true, true)
		sell.disabled = _busy != ""
		sell.pressed.connect(func() -> void:
			if _sell_confirm != tier:
				_sell_confirm = tier
				rebuild()
				return
			_sell_confirm = -1.0
			_do(key, "sellRod", [tier]))
		v.add_child(sell)
		if sure:
			sell.grab_focus.call_deferred()


func _use_rod(v: VBoxContainer, tier: float) -> void:
	var use: Side.Tag = Side.Tag.new("Fish with it")
	use.disabled = _busy != ""
	use.pressed.connect(func() -> void: _do("rod%s" % Js.key(tier), "equipTackleRod", [tier]))
	v.add_child(use)


## What it does: the numbers, then anything that is not one.
func _does(v: VBoxContainer, rod: Dictionary) -> void:
	var each: Array = effects(rod)
	var gift: String = str(GIFTS.get(rod.get("id"), effect_words(rod)))
	if each.is_empty() and gift == "":
		_words(v, "A plain, honest rod.", 26)
	for i: int in range(0, each.size(), 4):
		Side.numbers(v, each.slice(i, i + 4), 54 if each.size() <= 3 else 44)
	if gift != "":
		_field.gap(6, v)
		_words(v, gift, 24)


## The Completionist: how far off it is, or what is forged into it.
func _completionist_side(v: VBoxContainer, rod: Dictionary, have: bool, hand: float) -> void:
	var prog: Dictionary = _completionist()
	var eligible: bool = prog["eligible"]
	_picture(v, _rod_art(rod), 0.4, Color(str(rod.get("color", "#e8c84a"))), have or eligible)
	_title(v, str(rod["name"]))
	if not have:
		_words(v, "You have seen everything the sea holds. This is yours." if eligible else "For the captain who has seen everything the sea holds.")
		var each: Array = []
		for i: int in 4:
			var r: Dictionary = (prog["all"] as Array)[i]
			each.append(["%d/%d" % [int(r["have"]), int(r["need"])], ["Fishing level", "Species", "Best friends", "Isles"][i]])
		Side.numbers(v, each, 36)
		if eligible:
			_field.gap(14, v)
			var claim: Side.Tag = Side.Tag.new("Claim it")
			claim.disabled = _busy != ""
			claim.pressed.connect(_claim)
			v.add_child(claim)
		return
	_does(v, Rules.resolve_completionist_rod(Js.list(_p().get("completionist_effects"))))
	_field.gap(14, v)
	if hand == COMPLETIONIST_TIER:
		_words(v, "In your hand.", 26)
	else:
		_use_rod(v, COMPLETIONIST_TIER)
	_field.gap(6, v)
	var fb: Side.Tag = Side.Tag.new("Forge gifts into it", true, true, true)
	fb.pressed.connect(func() -> void:
		_forging = true
		_comp_pick = Js.list(_p().get("completionist_effects")).duplicate()
		rebuild())
	v.add_child(fb)


# ── The forge ──────────────────────────────────────────────────────────────────

## Owned rods with a gift of their own; a press puts one in or takes it out
## (Loadout.set_completionist_effects: up to three, the first forge free).
func _forge_shelf(box: VBoxContainer) -> void:
	var cap: int = int(Rules.data()["completionist"]["maxEffects"])
	var held: Array = session.store.held_rod_tiers(session.uid)
	var pick: Array = _comp_pick
	var g: GridContainer = null
	for r: Dictionary in Rules.data()["rods"]:
		var t: float = float(r["tier"])
		if not Js.includes(held, t) or not Rules.rod_has_unique_effect(r):
			continue
		if g == null:
			g = _shelf(box, 3)
		var on: bool = Js.includes(pick, t)
		var gift: Array = effects(r)
		var b: Side.Row = Side.tile(_field, g, floorf((INNER - GAP * 2) / 3.0), 178.0, on, Skipper.tex(_rod_art(r)), str(r["name"]), effect_words(r).trim_suffix(".") if gift.is_empty() or Js.truthy(r.get("wormhole")) else "%s %s" % [gift[0][0], str(gift[0][1]).to_lower()])
		b.disabled = not on and pick.size() >= cap
		if b.disabled:
			b.modulate.a = 0.5
		b.pressed.connect(func() -> void:
			if Js.includes(pick, t):
				pick.erase(t)
			elif pick.size() < cap:
				pick.append(t)
			Rumble.tap(8)
			rebuild())
	if g == null:
		Side.word(_field.pad(0, box), "You own no rod with a gift of its own yet: a double catch, a jackpot, a wormhole.", 24, Side.soft(false), false, "read", true)


func _forge_side(v: VBoxContainer) -> void:
	var comp: Dictionary = Rules.data()["completionist"]
	var rod: Dictionary = Rules.rod(COMPLETIONIST_TIER)
	var pick: Array = _comp_pick
	var current: Array = Js.list(_p().get("completionist_effects"))
	_picture(v, _rod_art(rod), 0.4, Color(str(rod.get("color", "#e8c84a"))), true)
	_title(v, str(rod["name"]))
	_does(v, Rules.resolve_completionist_rod(pick))
	_field.gap(14, v)
	var same: bool = pick.size() == current.size() and pick.all(func(x: Variant) -> bool: return Js.includes(current, x))
	var cost: float = float(comp["reforgeCost"]) if Js.truthy(_p().get("has_seen_forge_flourish")) else 0.0
	if not same and not pick.is_empty():
		var fb: Side.Tag = Side.Tag.new("Forge for free" if cost <= 0.0 else "Forge for %s ⟡" % Js.thousands(cost))
		fb.disabled = _busy != "" or _dbl() < cost
		fb.pressed.connect(func() -> void: _forge(pick.duplicate()))
		v.add_child(fb)
		if _dbl() < cost:
			Side.climb(v, "Your purse", _dbl(), cost, " ⟡")
	_field.gap(6, v)
	var back: Side.Tag = Side.Tag.new("Back to the rods", true, true, true)
	back.pressed.connect(_back)
	v.add_child(back)


func _forge(pick: Array) -> void:
	await _do("compfx", "setCompletionistEffects", [pick])
	if _error == "" and is_inside_tree():
		_back()


func _claim() -> void:
	if _busy != "":
		return
	_busy = "claim"
	var r: Dictionary = await session.act("claimCompletionistRod")
	_busy = ""
	if not is_inside_tree():
		return
	if r.has("error"):
		_error = r["error"]
		rebuild()
		return
	session.persist()
	Rumble.buzz([0, 55, 70, 45, 90, 60])
	Sound.chest(true)
	rebuild()
	var reveal: CompletionistReveal = CompletionistReveal.new()
	reveal.gifts = effect_lines(Rules.resolve_completionist_rod([]))
	reveal.gifts.append("Room for %d forged gifts" % int(Rules.data()["completionist"]["maxEffects"]))
	reveal.rod_name = String(Rules.rod(COMPLETIONIST_TIER)["name"])
	add_child(reveal)


# ── Hooks and reels ────────────────────────────────────────────────────────────

## The large copy of a small drawing (port_art/*_big.png: the same picture,
## its edges made clean at that size).
static func _gear_art(item: Dictionary, big: bool) -> String:
	return String(item.get("imageUrl", "")).replace(".png", "_big.png" if big else "_thumb.png")


## What a rung gives: the number and its words.
static func _rung(kind: String, item: Dictionary) -> Array:
	if kind == "hook":
		return ["+%d°" % (int(item["tier"]) * 3), "Catch zone"]
	return [_pct(1.0 - float(item["needleSpeedMultiplier"])), "Slower needle"]


func _rungs(box: VBoxContainer, v: VBoxContainer, kind: String) -> void:
	var list: Array = Rules.data()[kind + "s"]
	var tier: int = _tier(kind + "_tier")
	var pick: int = _picked(range(list.size()), mini(tier + 1, list.size() - 1))
	var g: GridContainer = _shelf(box, 3)
	for item: Dictionary in list:
		var t: int = int(item["tier"])
		_thing(g, 212.0, t, _gear_art(item, true), item["name"], "In use" if t == tier else ("Yours" if t < tier else _price(float(item["cost"]), int(item["levelReq"]))), t > tier and _lvl() < int(item["levelReq"]))
	var it: Dictionary = list[pick]
	_picture(v, _gear_art(it, true), 0.4)
	_title(v, it["name"])
	_words(v, Kit.clean_copy(str(it.get("description", ""))), 24)
	if pick <= tier:
		Side.numbers(v, [_rung(kind, it)])
		_words(v, "In use." if pick == tier else "Yours. You fish with a better one now.", 24)
		return
	_field.gap(6, v)
	_turns(v, kind, it, list[tier])
	if pick > tier + 1:
		_field.gap(8, v)
		_words(v, "First the %s." % list[tier + 1]["name"], 26)
		return
	_buy(v, "tier", float(it["cost"]), int(it["levelReq"]), func() -> void: _do("tier", "buyHook" if kind == "hook" else "buyReel", []))


## WHAT IT DOES, ON THE DIAL: a hook widens the green and two marks show
## where yours ends; a reel slows the needle and the pale one is yours.
func _turns(v: VBoxContainer, kind: String, it: Dictionary, mine: Dictionary) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 30)
	v.add_child(row)
	var dial: Loads.ZoneGauge = Loads.ZoneGauge.new()
	dial.custom_minimum_size = Vector2(196, 196)
	dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hook: float = _tier("hook_tier")
	var bonus: float = Rules.level_catch_bonus(float(_lvl()))
	dial.now_zones = Dial.build_zones(3.0, hook, 1.0, 1.0, bonus, 1.0)
	dial.zones = Dial.build_zones(3.0, float(it["tier"]) if kind == "hook" else hook, 1.0, 1.0, bonus, 1.0)
	if kind == "reel":
		dial.pace = float(it["needleSpeedMultiplier"])
		dial.now_pace = float(mine["needleSpeedMultiplier"])
	row.add_child(dial)
	var col: VBoxContainer = VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 3)
	row.add_child(col)
	Side.word(col, _rung(kind, it)[0], 60, Side.ink(true), true)
	Side.word(col, "wider catch zone" if kind == "hook" else "slower needle", 26, Side.ink(true), true, "read")
	Side.word(col, "White marks: yours now" if kind == "hook" else "Pale needle: yours now", 24, Side.soft(true), true, "read")


# ── Lines ──────────────────────────────────────────────────────────────────────

func _lines(box: VBoxContainer, v: VBoxContainer) -> void:
	var list: Array = Rules.data()["lines"]
	var lt: int = _tier("line_tier")
	var pick: int = _picked(range(list.size()), mini(lt + 1, list.size() - 1))
	var g: GridContainer = _shelf(box, 3)
	for i: int in list.size():
		var l: Dictionary = list[i]
		var th: Side.Row = _thing(g, 230.0, i, l["imageUrl"], l["name"], "In use" if i == lt else ("Yours" if i < lt else "%d species" % int(l["unlockAt"])), i > lt)
		# A thin pale line is lost on the cream; it is drawn darker there.
		if not th.on:
			(th.get_meta("pic") as Control).self_modulate = Color(0.55, 0.55, 0.55)
	var line: Dictionary = list[pick]
	_picture(v, line["imageUrl"], 0.42)
	_title(v, line["name"])
	_words(v, Kit.clean_copy(str(line.get("description", ""))), 24)
	var each: Array = [[_pct(1.0 - float(line["penaltyMultiplier"])), "Smaller snags"]]
	if pick > lt:
		each.append(["%d/%d" % [int(((_completionist()["all"] as Array)[1] as Dictionary)["have"]), int(line["unlockAt"])], "Species found"])
	Side.numbers(v, each)
	_field.gap(8, v)
	_words(v, "In use." if pick == lt else ("Yours. You fish with a better one now." if pick < lt else "Lines are never sold. Find new species and it is yours."), 24)


# ── Bait ───────────────────────────────────────────────────────────────────────

func _bait(box: VBoxContainer, v: VBoxContainer) -> void:
	var list: Array = Rules.data()["baits"]
	var pick: String = _picked(list.map(func(b: Dictionary) -> String: return b["type"]), list[0]["type"])
	var tin: Dictionary = session.save["bait"]
	var g: GridContainer = _shelf(box, 3)
	var bait: Dictionary = {}
	for b: Dictionary in list:
		var held: int = int(Js.num(tin.get(b["type"])))
		var locked: bool = _bait_lock(b) != ""
		_thing(g, 212.0, b["type"], b["imageUrl"], b["name"], "%d in your tin" % held if held > 0 else (_bait_lock(b).trim_prefix("Needs ") if locked else ("Not sold here" if float(b["shopCost"]) <= 0.0 else "%s ⟡ each" % Js.thousands(float(b["shopCost"])))), locked and held <= 0)
		if b["type"] == pick:
			bait = b
	_picture(v, bait["imageUrl"], 0.4)
	_title(v, bait["name"])
	var each: Array = [[int(Js.num(tin.get(pick))), "In your tin"]]
	if float(bait["waitMult"]) < 1.0:
		each.append([_pct(1.0 - float(bait["waitMult"])), "Faster bites"])
	if float(bait["catchZoneBonus"]) > 0.0:
		each.append(["+%s°" % Js.text(bait["catchZoneBonus"]), "Catch zone"])
	Side.numbers(v, each)
	if pick == "worm":
		# The day's free twenty, over the counter at each sunrise.
		if Harbour.worms_ready(_p()):
			_field.gap(6, v)
			var free: Side.Tag = Side.Tag.new("Take %d free" % int(Harbour.FREE_WORMS))
			free.disabled = _busy != ""
			free.pressed.connect(func() -> void: _do("worms", "claimWorms", []))
			v.add_child(free)
			_words(v, "Today's free worms. There are more every sunrise.", 24)
		else:
			_words(v, "%d more free at sunrise, %s." % [int(Harbour.FREE_WORMS), Pull.sea_left(Harbour.worms_in(), SeaClock.CYCLE_MS)], 24)
	if bait.get("hint") != null:
		_words(v, str(bait["hint"]), 24)
	_field.gap(14, v)
	var cost: float = float(bait["shopCost"])
	if cost <= 0.0:
		_words(v, "Found on voyages, or sold for Fathoms in Davy's Locker." if Js.includes(bait["acquisition"], "fathoms") else "Found on voyages.", 24)
		return
	var lock: String = _bait_lock(bait)
	if lock != "":
		var shut: Side.Tag = Side.Tag.new(lock.replace("Needs", "Opens at"))
		shut.disabled = true
		v.add_child(shut)
		return
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	v.add_child(row)
	for q: int in BUNDLES:
		var b2: Side.Tag = Side.Tag.new("%d for %s ⟡" % [q, Js.thousands(cost * q)])
		b2.disabled = _busy != "" or _dbl() < cost * q
		b2.pressed.connect(func() -> void: _do("bait%d" % q, "buyBait", [pick, float(q)]))
		row.add_child(b2)
	if Harbour.keeps_bait(session.store):
		# The Storehouse at home: how many of these are always aboard.
		_field.gap(16, v)
		_words(v, "Always keep", 24)
		var keep: HBoxContainer = HBoxContainer.new()
		keep.alignment = BoxContainer.ALIGNMENT_CENTER
		keep.add_theme_constant_override("separation", 8)
		v.add_child(keep)
		var now: int = Harbour.bait_kept(session.store, pick)
		for n: int in [0] + Harbour.KEEPS:
			var k: Side.Tag = Side.Tag.new("None" if n == 0 else str(n), true, true, n != now)
			k.pressed.connect(func() -> void: _do("keep%d" % n, "keepBait", [pick, float(n)]))
			keep.add_child(k)
		_words(v, "Bought at this price when you dock%s." % (", or run low at sea" if HomeWorks.level(session.store, "storehouse") >= 2 else ""), 24)
	if _dbl() < cost * BUNDLES[0]:
		Side.climb(v, "Your purse", _dbl(), cost * BUNDLES[0], " ⟡")


## "" or "Needs Fishing 15" (the port's rules), for bait that is sold.
func _bait_lock(b: Dictionary) -> String:
	return "" if float(b["shopCost"]) <= 0.0 else Rules.gate_block("bait", b["type"], Js.num(_p().get("fishing_xp")))


# ── Hats ───────────────────────────────────────────────────────────────────────

func _hats(box: VBoxContainer, v: VBoxContainer) -> void:
	var owned: Array = Js.list(_p().get("unlocked_hats"))
	# What is sold here, by kind. The rest are found or earned, and the Locker
	# shows those.
	var kinds: Array = []
	var hats: Array = []
	for k: Array in Skipper.hats_by_kind():
		var sold: Array = (k[2] as Array).filter(func(h: Dictionary) -> bool: return not h["crateOnly"] and h.get("earned") != true)
		if not sold.is_empty():
			kinds.append([k[1], sold])
			hats += sold
	var first: String = hats[0]["id"]
	for h: Dictionary in hats:
		if not Js.includes(owned, h["id"]):
			first = h["id"]
			break
	var pick: String = _picked(hats.map(func(h: Dictionary) -> String: return h["id"]), first)
	var hat: Dictionary = {}
	for k: Array in kinds:
		if k != kinds[0]:
			_field.gap(18, box)
		Side.word(_field.pad(0, box), k[0], 30, Side.ink(false))
		_field.gap(6, box)
		var g: GridContainer = _shelf(box, 3)
		for h: Dictionary in k[1]:
			_thing(g, 172.0, h["id"], h["restImageUrl"], h["name"], "Yours" if Js.includes(owned, h["id"]) else "%s ⟡" % Js.thousands(float(h["cost"])))
			if h["id"] == pick:
				hat = h
	_field.gap(14, box)
	Side.word(_field.pad(0, box), "There are more out there. Your Locker shows what's missing!", 24, Side.soft(false), false, "read", true)
	_picture(v, hat["restImageUrl"], 0.38)
	_title(v, str(hat["name"]) if hat.get("bare") == true else "%s bandana" % hat["name"])
	if Js.includes(owned, pick):
		_words(v, "Yours. Wear it from the Locker.", 26)
	else:
		_words(v, "Buy it and it goes straight on your head.", 26)
		_buy(v, "hat", float(hat["cost"]), 0, func() -> void: _do("hat", "buyHat", [pick]))


# ── Specials ───────────────────────────────────────────────────────────────────

## The Auto Caster and the Auto Catcher are one thing (docs/systems/gear.md):
## the Caster until it is owned, then the Catcher it grows into.
func _special_list() -> Array:
	var has_caster: bool = _p().get("has_auto_caster") == true
	return (Rules.data()["specialItems"] as Array).filter(func(d: Dictionary) -> bool:
		return not d["finaleSlotOnly"] and d["id"] != ("auto_caster" if has_caster else "auto_catcher"))


## Where it stands: { have, sold, why (what is still missing), cost, fathoms,
## short, can }.
func _special_deal(d: Dictionary) -> Dictionary:
	var p: Dictionary = _p()
	var fathoms: bool = d.get("costFathoms") != null
	var have: bool = p.get((Rules.data()["specialOwnedColumn"] as Dictionary)[d["id"]]) == true
	var sold: bool = Js.truthy(d.get("shopCost")) or fathoms
	var why: String = ""
	if sold and not have:
		why = Rules.gate_block("special", d["id"], Js.num(p.get("fishing_xp")))
		if Js.truthy(d.get("requiresGauntletDepth")) and Js.num(p.get("gauntlet_deepest")) < float(d["requiresGauntletDepth"]):
			why = "Reach depth %d in Davy Jones' Gauntlet first." % int(d["requiresGauntletDepth"])
	var cost: float = float(d["costFathoms"]) if fathoms else Js.num(d.get("shopCost"))
	var short: float = maxf(0.0, cost - (Js.num(p.get("gauntlet_fathoms")) if fathoms else _dbl()))
	return { "have": have, "sold": sold, "why": why, "cost": cost, "fathoms": fathoms, "short": short, "can": sold and not have and why == "" and short <= 0.0 }


func _specials(box: VBoxContainer, v: VBoxContainer) -> void:
	var list: Array = _special_list()
	var ids: Array = list.map(func(d: Dictionary) -> String: return d["id"])
	var pick: String = _picked(ids, "auto_caster" if ids.has("auto_caster") else "auto_catcher")
	var infos: Dictionary = Js.obj(Rules.data().get("specialInfo"))
	var g: GridContainer = _shelf(box, 2)
	var picked: Dictionary = {}
	for d: Dictionary in list:
		var deal: Dictionary = _special_deal(d)
		var sub: String = "Yours" if deal["have"] else ("From voyages" if not deal["sold"] else ("%s Fathoms" if deal["fathoms"] else "%s ⟡") % Js.thousands(float(deal["cost"])))
		_thing(g, 260.0, d["id"], str(Js.obj(infos.get(d["id"])).get("image", "")), d["name"], sub, not deal["have"] and (not deal["sold"] or deal["why"] != ""))
		if d["id"] == pick:
			picked = d
	var info: Dictionary = Js.obj(infos.get(pick))
	var deal2: Dictionary = _special_deal(picked)
	_picture(v, str(info.get("image", "")), 0.38)
	_title(v, picked["name"])
	_words(v, Kit.clean_copy(str(info.get("description", ""))), 24)
	_field.gap(14, v)
	if deal2["have"]:
		_words(v, "Yours. Put it in the Locker's Special slot. One rides with you at a time.", 24)
		return
	if not deal2["sold"]:
		_words(v, "Comes back from %s." % info["obtainedFrom"] if info.has("obtainedFrom") else "Not sold.", 26)
		return
	var unit: String = "Fathoms" if deal2["fathoms"] else "⟡"
	var b: Side.Tag = Side.Tag.new("Buying" if _busy == "special" else "Buy for %s %s" % [Js.thousands(float(deal2["cost"])), unit])
	b.disabled = _busy != "" or not deal2["can"]
	b.pressed.connect(func() -> void: _do("special", "buySpecialItem", [pick], ["equipSpecialItem", ["auto_caster" if pick == "auto_catcher" else pick]]))
	v.add_child(b)
	if deal2["why"] != "":
		_words(v, deal2["why"], 22)
	elif deal2["short"] > 0.0:
		_words(v, "You are %s %s short." % [Js.thousands(float(deal2["short"])), unit], 22)


# ── Doing things ───────────────────────────────────────────────────────────────

## Run one purchase (a rules call by name, and one to follow it if it lands,
## as buying a rod puts it in hand): tap on the press, the refusal along the
## top of the sea or the commit bump and a fresh page when it lands.
func _do(key: String, op: String, args: Array, then: Array = []) -> void:
	if _busy != "":
		return
	_error = ""
	Rumble.tap(10)
	_busy = key
	rebuild()
	var r: Dictionary = await session.act(op, args)
	if not r.has("error") and not then.is_empty():
		await session.act(then[0], then[1])
	_busy = ""
	if not is_inside_tree():
		return
	if r.has("error"):
		_error = r["error"]
	else:
		session.persist()
		Rumble.tap(24)
	rebuild()
