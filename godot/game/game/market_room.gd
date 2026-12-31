class_name MarketRoom
extends Room
## THE MARKET (docking): where the hold sells for full price. A menu with no
## panel (game/side.gd; Kong, 2026-12-28): the hold down the left, a line for
## each fish aboard (its picture, how many, what the stack fetches), and the
## one picked shown large on the sea with the button that sells it.
##
## Simple by default: pick a fish, sell it; or Sell everything, which asks once
## more on the button itself. After a sale the next fish is picked, so the
## button can be pressed again and again. Advanced (remembered; it comes at a
## Fishing level) adds, in the same two places: the market's mood, the Sea
## Index, the next prices' countdown and the day's movers over the list, every
## fish you have logged under it, and on the sea the picked fish's price
## history and how many of the stack to sell. Every sale is Selling.*, the
## ported rules.

const UP: Color = Color(0.62, 0.92, 0.66)
const DOWN: Color = Color(1.0, 0.64, 0.54)
const HABITAT: Dictionary = {
	"shallows": ["Shallows", "#38bdf8"], "open_waters": ["Open Waters", "#34d399"],
	"deep": ["Deep", "#818cf8"], "abyss": ["Abyss", "#f87171"],
}
const FIELD_W: float = 820.0
## How many of the known fish are listed before "Show all".
const FEW: int = 12

var _advanced: bool = false
## 'normal' compares to the base price, 'movement' to the last tick.
var _mode: String = "normal"
var _busy: bool = false
var _sort: String = "value"
var _zone: String = ""
var _show_all: bool = false
var _countdown: Label = null
var _next_at: float = 0.0
## The fish picked (its id, -1 none), and how many of it to sell (0: all).
var _pick: float = -1.0
var _qty: float = 0.0
var _field: Side.Field = null
var _right: Control = null
var _rows: Dictionary = {}
var _keep_scroll: int = 0
var _list_scroll: ScrollContainer = null
var _purse_l: Label = null
var _purse_from: float = -1.0
var _all_armed: float = 0.0


func _init() -> void:
	title = "The Market"
	_advanced = Prefs.get_value("market_advanced", false)
	_mode = Prefs.get_value("market_color_mode", "normal")


func _ready() -> void:
	super._ready()
	_field.come_in()
	if session.remote != null:
		await session.act("marketRefresh")
		if is_inside_tree():
			rebuild()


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
		_keep_scroll = _list_scroll.scroll_vertical
	for holder: Control in [_field.col, _right]:
		for c: Node in holder.get_children():
			holder.remove_child(c)
			c.queue_free()
	_rows.clear()
	_list_scroll = null
	_countdown = null
	_build()
	if _list_scroll != null:
		_list_scroll.set_deferred("scroll_vertical", _keep_scroll)


# ── The prices ─────────────────────────────────────────────────────────────────

## MarketFishEntry for every species, sorted by price today: its base value,
## the multiplier now and at the last tick, its history, and how many are
## aboard. `logged` marks the species in the collection (the browse list).
func _entries() -> Array:
	# A crewmate's market is the founder's: read the copy it sent, never roll.
	var state: Dictionary = session.save["market"] if session.remote != null and session.save.get("market") != null else Market.current(session.save)
	var fish: Dictionary = state["fish"]
	var held: Dictionary = {}
	for s: Dictionary in session.store.hold_stacks(session.uid):
		held[float(s["fish_id"])] = float(s["quantity"])
	var logged: Dictionary = {}
	for id: Variant in session.store.collection_ids(session.uid):
		logged[float(id)] = true
	var out: Array = []
	for sp: Dictionary in session.save["species"]:
		var id: float = float(sp["id"])
		var f: Dictionary = Js.obj(fish.get(Js.key(id)))
		out.append({
			"id": id, "name": sp["name"], "habitat": sp["habitat"], "rarity": float(sp["bite_rarity"]),
			"value": Js.num(sp.get("sell_value")), "qty": float(held.get(id, 0.0)),
			"m": float(f.get("m", 1.0)), "prev": float(f.get("prev", 1.0)), "history": Js.list(f.get("history")),
			"logged": logged.has(id), "kept": Rack.kept(session.store, session.uid, id),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["value"] * a["m"] > b["value"] * b["m"])
	_next_at = Market.next_tick_after(float(state["lastTickAt"]))
	return out


## A water's label (and the web's colour, unused: no colour coding); the web
## lists four and shows the rest plainly.
static func _hab(e: Dictionary) -> Array:
	return HABITAT.get(e["habitat"], [String(e["habitat"]).capitalize(), "#9fb4c2"])


func each(e: Dictionary) -> float:
	return Market.price_each(float(e["value"]), float(e["m"]))


## The signal a row shows: up or down, and by how much, against the normal
## price or the last tick.
func _signal(e: Dictionary) -> Array:
	if _mode == "movement":
		var pct: float = (float(e["m"]) - float(e["prev"])) / maxf(0.0001, float(e["prev"])) * 100.0
		return [pct >= 0.0, pct]
	return [float(e["m"]) >= 1.0, (float(e["m"]) - 1.0) * 100.0]


static func pct_text(pct: float) -> String:
	return "%s%.1f%%" % ["+" if pct >= 0.0 else "-", absf(pct)]


func _build() -> void:
	var all: Array = _entries()
	var held: Array = all.filter(func(e: Dictionary) -> bool: return e["qty"] > 0)
	held.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return each(a) * float(a["qty"]) > each(b) * float(b["qty"]))
	var logged: Array = all.filter(func(e: Dictionary) -> bool: return e["logged"])
	var total: float = 0.0
	var count: float = 0.0
	var loose: Array = held.filter(func(e: Dictionary) -> bool: return not e["kept"])
	for e: Dictionary in loose:
		total += each(e) * float(e["qty"])
		count += float(e["qty"])
	# The Advanced board comes at a Fishing level (port rules).
	var adv_block: String = Rules.gate_block("feature", "market_advanced", Js.num(session.profile().get("fishing_xp")))
	if adv_block != "":
		_advanced = false
	# What is picked: still there, or the best stack aboard.
	var can: Array = held + (logged if _advanced else [])
	var e: Dictionary = {}
	for x: Dictionary in can:
		if x["id"] == _pick:
			e = x
			break
	if e.is_empty() and not can.is_empty():
		e = can[0]
	if float(e.get("id", -1.0)) != _pick:
		_pick = float(e.get("id", -1.0))
		_qty = 0.0

	var top: VBoxContainer = _field.pad(0)
	Side.word(top, title, 66, Side.ink(false))
	if adv_block == "":
		_field.gap(4, top)
		_field.tabs(top, [[false, "Your hold"], [true, "Every price"]], _advanced, func(k: Variant) -> void:
			_advanced = k == true
			Prefs.set_value("market_advanced", _advanced)
			_keep_scroll = 0
			rebuild())
	if _advanced:
		_mood(top, logged)
	_field.gap(18)
	if held.is_empty() and not _advanced:
		var none: VBoxContainer = _field.pad(18)
		Side.word(none, "Your hold is empty. Sail out and catch something worth selling.", 25, Side.soft(false), false, "read", true)
		var go: Side.Tag = Side.Tag.new("Go fishing", false)
		go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		go.pressed.connect(close)
		none.add_child(go)
	else:
		var l: Dictionary = _field.list()
		_list_scroll = l["scroll"]
		for x: Dictionary in held:
			_line(l["box"], x)
		if _advanced:
			_known(l["box"], logged.filter(func(x: Dictionary) -> bool: return x["qty"] <= 0))
	if not loose.is_empty():
		_everything(loose, total, count)
	_open_side(e)


## One line of the list: the picture, the name, how many, and the stack's
## worth (a fish not aboard: its price each, and how it moves).
func _line(box: VBoxContainer, e: Dictionary) -> void:
	var aboard: bool = float(e["qty"]) > 0.0
	var on: bool = e["id"] == _pick
	var r: Side.Row = Side.Row.new(_field, 88.0 if aboard else 62.0, on)
	box.add_child(r)
	_rows[e["id"]] = r
	var h: HBoxContainer = r.inside()
	Side.picture(h, Skipper.fish_thumb(str(e["name"])), 0.0, 104.0 if aboard else 72.0)
	var n: Label = Side.give(Side.word(h, str(e["name"]), 31 if aboard else 24, r.ink()))
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if _advanced:
		var sg: Array = _signal(e)
		var p: Label = Side.word(h, pct_text(sg[1]), 19, r.soft(), false, "read")
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if aboard and e["kept"]:
		var kp: Label = Side.word(h, "Keeping", 21, r.soft(), false, "read")
		kp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if aboard:
		var q: Label = Side.word(h, "×%d" % int(e["qty"]), 25, r.ink(), false, "read")
		q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v: Label = Side.word(h, "%s ⟡" % Js.thousands(each(e) * maxf(1.0, float(e["qty"]))), 31 if aboard else 24, r.money())
	v.custom_minimum_size = Vector2(130, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.pressed.connect(func() -> void:
		_pick = float(e["id"])
		_qty = 0.0
		_all_armed = 0.0
		Rumble.tap(8)
		rebuild()
		if _rows.has(e["id"]):
			(_rows[e["id"]] as Control).grab_focus())


## The foot of the field: the lot, asked twice on the button itself.
func _everything(held: Array, total: float, count: float) -> void:
	var armed: bool = _all_armed > 0.0
	var foot: HBoxContainer = _field.foot(20)
	var all: Side.Tag = Side.Tag.new("Press again to sell all %d" % int(count) if armed else "Sell everything", false)
	all.pressed.connect(func() -> void:
		if _all_armed > 0.0:
			_all_armed = 0.0
			_sell_lot(held)
		else:
			_all_armed = 3.0
			rebuild())
	foot.add_child(all)
	if armed:
		all.grab_focus.call_deferred()
	var sum: VBoxContainer = VBoxContainer.new()
	sum.add_theme_constant_override("separation", 1)
	sum.alignment = BoxContainer.ALIGNMENT_CENTER
	sum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sum)
	Side.word(sum, "%s ⟡" % Js.thousands(total), 35, Paper.MONEY).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if _advanced:
		var base: float = 0.0
		for e: Dictionary in held:
			base += Market.price_each(float(e["value"]), 1.0 if _mode == "normal" else float(e["prev"])) * float(e["qty"])
		var d: float = total - base
		Side.word(sum, "%s%s ⟡ against %s" % ["+" if d >= 0.0 else "-", Js.thousands(absf(d)), _against()], 18, Paper.GREEN if d >= 0.0 else Paper.RED, false, "read").horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


## What a change is measured against, in words.
func _against() -> String:
	return "normal" if _mode == "normal" else ("yesterday" if Market.daily() else "the last prices")


# ── The open side ──────────────────────────────────────────────────────────────

func _open_side(e: Dictionary) -> void:
	# The purse, beside the way out.
	var bar: HBoxContainer = Side.top_bar(_right, close)
	var now_purse: float = Js.num(session.profile().get("doubloons"))
	_purse_l = Side.word(bar, "%s ⟡" % Js.thousands(now_purse if _purse_from < 0.0 else _purse_from), 34, Paper.NIGHT_GOLD, true)
	if _purse_from >= 0.0 and _purse_from != now_purse:
		var from: float = _purse_from
		# The count-up waits for the coins to land (Motion.count, CUBIC out).
		var pl: Label = _purse_l
		var wait: Tween = pl.create_tween()
		wait.tween_interval(0.35)
		wait.tween_callback(func() -> void:
			Motion.count(pl, from, now_purse, func(x: float) -> void:
				pl.text = "%s ⟡" % Js.thousands(round(x))))
	_purse_from = -1.0
	bar.move_child(_purse_l, 0)
	if e.is_empty():
		return
	var v: VBoxContainer = Side.show_col(_right)
	var wide: float = maxf(300.0, get_viewport_rect().size.x - FIELD_W - Side.Field.WANDER - 80.0)
	var tex: Texture2D = Skipper.tex(ResultCard.fish_art_path(str(e["name"])))
	var pic: TextureRect = Side.picture(v, tex if tex != null else Skipper.fish_thumb(str(e["name"])), 290.0 if _advanced else 400.0)
	pic.custom_minimum_size.x = pic.custom_minimum_size.y * 1.3
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	Side.shine(pic, str(e.get("rarity", "")))
	Side.fit(Side.word(v, str(e["name"]), 70, Paper.NIGHT_INK, true), wide, 70, 40)
	var have: int = int(e["qty"])
	Side.word(v, ("%d aboard, %s ⟡ each" % [have, Js.thousands(each(e))]) if have > 0 else "None aboard, %s ⟡ each" % Js.thousands(each(e)), 27, Paper.NIGHT_INK, true, "read")
	if _advanced:
		_history(v, e)
	_field.gap(14, v)
	Side.settle.call_deferred(v, [308, 290] if _advanced else [460, 400])
	if have <= 0:
		return
	var n: int = have if _qty <= 0.0 else clampi(int(_qty), 1, have)
	if _advanced and have > 1:
		_how_many(v, n, have)
	var go: Side.Tag = Side.Tag.new("Sell %s for %s ⟡" % ["it" if have == 1 else ("all %d" % have if n == have else str(n)), Js.thousands(each(e) * n)])
	go.disabled = _busy
	go.pressed.connect(func() -> void: _sell_picked(e, float(n)))
	var acts: HBoxContainer = HBoxContainer.new()
	acts.alignment = BoxContainer.ALIGNMENT_CENTER
	acts.add_theme_constant_override("separation", 14)
	v.add_child(acts)
	acts.add_child(go)
	if not Rack.keeps(session.store):
		return
	# Kept, and Sell everything leaves it be (the Smokehouse; core/rack.gd).
	var k: Side.Tag = Side.Tag.new("Stop keeping them" if e["kept"] else "Keep these", true, true, true)
	k.disabled = _busy
	k.pressed.connect(func() -> void:
		await session.act("keepFish", [e["id"]])
		session.persist()
		Sound.knock()
		_all_armed = 0.0
		if is_inside_tree():
			rebuild())
	k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	acts.add_child(k)


## Advanced: the picked fish's prices as a line, and what they are against
## the normal ones.
func _history(v: VBoxContainer, e: Dictionary) -> void:
	var sg: Array = _signal(e)
	var c: Color = UP if sg[0] else DOWN
	Side.word(v, "%s against %s" % [pct_text(sg[1]), _against()], 23, c, true, "read")
	var hi: float = float(e["m"])
	var lo: float = float(e["m"])
	for m: Variant in e["history"]:
		hi = maxf(hi, float(m))
		lo = minf(lo, float(m))
	var sp: Spark = Spark.new()
	var pts: Array = (e["history"] as Array).duplicate()
	pts.append(e["m"])
	sp.points = pts
	sp.color = c
	sp.custom_minimum_size = Vector2(420, 64)
	sp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(sp)
	Side.word(v, "Normally %s ⟡. Lately from %s to %s ⟡. Found in %s." % [Js.thousands(float(e["value"])), Js.thousands(Market.price_each(float(e["value"]), lo)), Js.thousands(Market.price_each(float(e["value"]), hi)), _hab(e)[0]], 20, Paper.NIGHT_INK, true, "read")


## Advanced: how many of the stack to sell.
func _how_many(v: VBoxContainer, n: int, have: int) -> void:
	var h: HBoxContainer = HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	for o: Array in [["Fewer", n - 1], ["Half", maxi(1, have / 2)], ["All", have], ["More", n + 1]]:
		var b: Side.Tag = Side.Tag.new(str(o[0]), true, true, true)
		b.disabled = int(o[1]) < 1 or int(o[1]) > have or int(o[1]) == n
		b.pressed.connect(func() -> void:
			_qty = float(o[1])
			rebuild())
		h.add_child(b)
	_field.gap(8, v)


# ── Every price (Advanced) ─────────────────────────────────────────────────────

## The market's mood, the Sea Index, the next prices, and the day's movers.
func _mood(v: VBoxContainer, logged: Array) -> void:
	var state: Dictionary = session.save["market"]
	var moods: Dictionary = Rules.data()["marketMoods"]
	var mood: Dictionary = moods.get(state["mood"], moods["calm"])
	_field.gap(8, v)
	Side.word(v, "%s. %s" % [mood["label"], mood["desc"]], 21, Side.ink(false), false, "read", true)
	var idx: float = 0.0
	var idx_prev: float = 0.0
	for e: Dictionary in logged:
		idx += float(e["m"])
		idx_prev += float(e["prev"])
	var n: float = maxf(1.0, logged.size())
	idx = idx / n if not logged.is_empty() else 1.0
	idx_prev = idx_prev / n if not logged.is_empty() else 1.0
	var ipct: float = (idx - idx_prev) / maxf(0.0001, idx_prev) * 100.0 if _mode == "movement" else (idx - 1.0) * 100.0
	var row: HBoxContainer = HBoxContainer.new()
	v.add_child(row)
	Side.give(Side.word(row, "Sea Index %.2f× (%s)" % [idx, pct_text(ipct)], 21, Side.soft(false), false, "read"))
	Side.word(row, "New prices at sunrise, in " if Market.daily() else "New prices in ", 21, Side.soft(false), false, "read")
	_countdown = Side.word(row, "", 21, Side.ink(false), false, "read")
	_tick_countdown()
	var up: Dictionary = {}
	var down: Dictionary = {}
	for e: Dictionary in logged:
		var pct: float = _signal(e)[1]
		if pct > 0.05 and (up.is_empty() or pct > _signal(up)[1]):
			up = e
		if pct < -0.05 and (down.is_empty() or pct < _signal(down)[1]):
			down = e
	var said: Array = []
	if not up.is_empty():
		said.append("Up most: %s, %s." % [up["name"], pct_text(_signal(up)[1])])
	if not down.is_empty():
		said.append("Down most: %s, %s." % [down["name"], pct_text(_signal(down)[1])])
	if not said.is_empty():
		Side.word(v, "  ".join(PackedStringArray(said)), 21, Side.soft(false), false, "read", true)


## Every fish logged and not aboard, by worth, change or name, and by water.
func _known(box: VBoxContainer, rows: Array) -> void:
	_field.gap(22, box)
	var v: VBoxContainer = _field.pad(2, box)
	Side.word(v, "Not aboard", 32, Side.ink(false))
	_field.tabs(v, [["value", "By price"], ["change", "By change"], ["name", "By name"]], _sort, func(k: Variant) -> void:
		_sort = String(k)
		rebuild(), 18)
	_field.tabs(v, [["normal", "Against normal"], ["movement", "Against yesterday" if Market.daily() else "Against the last prices"]], _mode, func(k: Variant) -> void:
		_mode = String(k)
		Prefs.set_value("market_color_mode", _mode)
		rebuild(), 18)
	var waters: Array = [["", "All waters"]]
	for k: String in HABITAT:
		waters.append([k, HABITAT[k][0]])
	_field.tabs(v, waters, _zone, func(k: Variant) -> void:
		_zone = String(k)
		rebuild(), 18)
	_field.gap(8, box)
	var list: Array = rows.filter(func(e: Dictionary) -> bool: return _zone == "" or e["habitat"] == _zone)
	match _sort:
		"change":
			list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _signal(a)[1] > _signal(b)[1])
		"name":
			list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["name"]) < String(b["name"]))
	if list.is_empty():
		Side.word(_field.pad(0, box), "Nothing else you know lives there.", 21, Side.soft(false), false, "read")
		return
	for e: Dictionary in (list if _show_all else list.slice(0, FEW)):
		_line(box, e)
	if list.size() > FEW:
		_field.gap(10, box)
		var more: Side.Say = Side.Say.new("Show fewer" if _show_all else "Show all %d" % list.size(), 21, Side.ink(false), Side.ink(false))
		more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		more.pressed.connect(func() -> void:
			_show_all = not _show_all
			rebuild())
		_field.pad(0, box).add_child(more)


func _tick_countdown() -> void:
	if _countdown == null or not is_instance_valid(_countdown):
		return
	var left: int = maxi(0, int((_next_at - Clock.now_ms()) / 1000.0))
	_countdown.text = "%d:%02d" % [left / 60, left % 60]


func _process(delta: float) -> void:
	if _all_armed > 0.0 and not _busy:
		_all_armed -= delta
		if _all_armed <= 0.0:
			rebuild()
	if _countdown != null and is_instance_valid(_countdown):
		_tick_countdown()
		if Clock.now_ms() >= _next_at and _next_at > 0.0:
			_next_at = 0.0
			rebuild.call_deferred()


# ── Selling ────────────────────────────────────────────────────────────────────

func _sell_all() -> void:
	if _busy:
		return
	_busy = true
	var r: Dictionary = await session.act("sellEntireHold")
	_busy = false
	_after_sale(r)


func _sell(id: float, qty: float) -> void:
	if _busy:
		return
	_busy = true
	var r: Dictionary = await session.act("marketSellFish", [id, qty])
	_busy = false
	_after_sale(r)


func _after_sale(r: Dictionary) -> void:
	if not is_inside_tree():
		return
	if r.has("error"):
		_purse_from = -1.0
		toast(str(Js.nz(r.get("error"), "The sale didn't go through.")), Kit.DOWN)
		rebuild()
		return
	session.persist()
	Rumble.buzz([0, 30, 40, 60])
	await get_tree().create_timer(0.25).timeout
	if is_inside_tree() and not Motion.closing(self):
		_qty = 0.0
		rebuild()


## The picked fish sold: its line goes if the whole stack did, and the coins
## fly to the purse.
func _sell_picked(e: Dictionary, n: float) -> void:
	if _busy:
		return
	_purse_from = Js.num(session.profile().get("doubloons"))
	var from: Vector2 = _right.get_global_rect().get_center()
	_coins(from, clampi(int(n) + 3, 4, 14))
	if n >= float(e["qty"]) and _rows.has(e["id"]):
		_sold(_rows[e["id"]])
	Sound.seal(false)
	await _sell(float(e["id"]), n)


## A sold line going: it slides off the way it came (CUBIC in).
func _sold(row: Control) -> void:
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw: Tween = row.create_tween().set_parallel()
	Motion.ease_exit(tw, row, "position:x", -140.0, 0.22)
	Motion.ease_exit(tw, row, "modulate:a", 0.0, 0.22)


## The lot: every line goes, one after another, and the coins with them.
func _sell_lot(held: Array) -> void:
	if _busy:
		return
	_purse_from = Js.num(session.profile().get("doubloons"))
	var k: int = 0
	for e: Dictionary in held:
		var row: Control = _rows.get(e["id"])
		if row == null or k >= 14:
			continue
		var go: Tween = row.create_tween()
		go.tween_interval(0.05 * k + 0.01)
		go.tween_callback(func() -> void:
			_coins(row.get_global_rect().get_center(), 5)
			_sold(row))
		k += 1
	Sound.chest(true)
	await get_tree().create_timer(0.05 * k + 0.2).timeout
	await _sell_all()


## Gold coins arcing from a point up to the purse; each lands with a tick.
func _coins(from: Vector2, n: int) -> void:
	if _purse_l == null or not is_instance_valid(_purse_l):
		return
	var to: Vector2 = _purse_l.get_global_rect().get_center()
	for i: int in n:
		var c: TextureRect = TextureRect.new()
		c.texture = Glow.radial(32, GOLD, false)
		c.size = Vector2(22, 22)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.top_level = true
		add_child(c)
		var off: Vector2 = Vector2(randf_range(-30, 30), randf_range(-20, 20))
		var lift: float = randf_range(60, 140)
		var fly: Callable = func(u: float) -> void:
			var p: Vector2 = (from + off).lerp(to, u * u)
			p.y -= sin(u * PI) * lift
			c.position = p - c.size / 2.0
			c.modulate.a = clampf(u * 6.0, 0.0, 1.0)
		var tw: Tween = c.create_tween()
		tw.tween_interval(i * 0.04)
		tw.tween_method(fly, 0.0, 1.0, 0.55)
		tw.tween_callback(func() -> void:
			Sound.xp_tick()
			c.queue_free())


## A sparkline: the points as a line with a soft fill beneath.
class Spark:
	extends Control
	var points: Array = []
	var color: Color = Color.WHITE

	func _draw() -> void:
		if points.size() < 2:
			draw_line(Vector2(0, size.y / 2.0), Vector2(size.x, size.y / 2.0), Color(color, 0.5), 1.5)
			return
		var lo: float = INF
		var hi: float = -INF
		for p: Variant in points:
			lo = minf(lo, float(p))
			hi = maxf(hi, float(p))
		var span: float = maxf(0.0001, hi - lo)
		var line: PackedVector2Array = PackedVector2Array()
		for i: int in points.size():
			var x: float = size.x * i / float(points.size() - 1)
			var y: float = size.y - 2.0 - (float(points[i]) - lo) / span * (size.y - 4.0)
			line.append(Vector2(x, y))
		var fill: PackedVector2Array = line.duplicate()
		fill.append(Vector2(size.x, size.y))
		fill.append(Vector2(0, size.y))
		draw_colored_polygon(fill, Color(color, 0.12))
		draw_polyline(line, color, 1.6, true)
