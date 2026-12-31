extends RefCounted
## Part of Locker (game/locker.gd): THE HOLD tab. The whole hold first (how
## full, what it all fetches at the Market and from this water's buyer, and the
## Quick Sell), then every fish aboard as a picture; the one picked stands
## large on the sea with what it fetches. Static helpers that take the Locker
## as their first parameter.


## Every fish aboard: { id, name, qty, each, base, trend, rarity }.
static func aboard(o: Locker, eye: bool) -> Array:
	var session: Session = o.session
	# A crewmate reads the founder's stored market and never rolls one of its own.
	var mstate: Dictionary = {}
	if eye:
		mstate = Market.read(session.save) if session.remote != null else Market.current(session.save)
	var mkt: Dictionary = Js.obj(mstate.get("fish"))
	var hold: Dictionary = session.save["hold"]
	var rows: Array = []
	for k: Variant in hold:
		var id: float = float(str(k))
		var f: Variant = session.store.species(id)
		if f == null or float(hold[k]) <= 0:
			continue
		var fd: Dictionary = f
		var base: float = Js.num(session.store.species_value(id))
		var mf: Dictionary = Js.obj(mkt.get(Js.key(id)))
		var m: float = float(mf.get("m", 1.0))
		rows.append({ "id": id, "name": fd["name"], "qty": float(hold[k]), "each": Market.price_each(base, m) if eye else base, "base": base,
			"trend": signf(m - float(mf.get("prev", m))) if eye else 0.0, "rarity": Js.num(fd.get("bite_rarity")), "kept": Rack.kept(session.store, session.uid, id) })
	match o._hold_sort:
		"value":
			rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["each"]) * float(a["qty"]) > float(b["each"]) * float(b["qty"]))
		"rarity":
			rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return [-float(a["rarity"]), a["name"]] < [-float(b["rarity"]), b["name"]])
		_:
			rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["name"]) < String(b["name"]))
	return rows


static func build(o: Locker, box: VBoxContainer, v: VBoxContainer) -> void:
	var p: Dictionary = o.session.profile()
	var cap: int = HomeWorks.hold(o.session.store, p)
	# Merchant's Eye (a skill): today's Market price, and which way it went.
	var eye: bool = Rules.has_skill(Js.num(p.get("fishing_xp")), "merchants_eye")
	var rows: Array = aboard(o, eye)
	var count: int = 0
	var total: float = 0.0
	for r: Dictionary in rows:
		count += int(r["qty"])
		total += 0.0 if r["kept"] else float(r["each"]) * float(r["qty"])
	var zone: Dictionary = Chart.water_at(o.sea._boat.position)
	var res: Dictionary = Selling.resident(str(zone.get("id", "")))
	var keys: Array = ["all"] + rows.map(func(r: Dictionary) -> String: return "%d" % int(r["id"]))
	var now: String = o._picked(keys, "all")
	o._line(box, 104.0, now == "all", Skipper.tex("refit_hold.png"), "The whole hold", "Full. Sell before you cast again" if count >= cap else "", "", func() -> void: o._choose("all"))
	if now == "all":
		whole(o, v, rows.filter(func(r: Dictionary) -> bool: return not r["kept"]), count, cap, total, res, eye)
	if rows.is_empty():
		return
	o._field.gap(14, box)
	o._field.tabs(o._field.pad(0, box), [["value", "By worth"], ["rarity", "By rarity"], ["name", "By name"]], o._hold_sort, func(k: Variant) -> void:
		o._hold_sort = String(k)
		o._paint(), 20)
	o._field.gap(10, box)
	var g: GridContainer = o._shelf(box, 3)
	for r: Dictionary in rows:
		var key: String = "%d" % int(r["id"])
		var way: String = "" if float(r["trend"]) == 0.0 else ("  ▲" if float(r["trend"]) > 0.0 else "  ▼")
		var t: Side.Row = o._thing(g, 146.0, key == now, Skipper.fish_thumb(r["name"]), r["name"], "×%d%s" % [int(r["qty"]), ", keeping" if r["kept"] else way], Kit.rarity_key(r["rarity"]), func() -> void: o._choose(key))
		Side.fit((t.get_meta("pic") as Control).get_parent().get_child(1) as Label, 148.0, 21, 16)
		if key == now:
			fish(o, v, r, res)


static func whole(o: Locker, v: VBoxContainer, rows: Array, count: int, cap: int, total: float, res: Dictionary, eye: bool) -> void:
	var session: Session = o.session
	var p: Dictionary = session.profile()
	o._picture(v, Skipper.tex("refit_hold.png"), 0.34)
	o._title(v, "Empty" if count == 0 else ("Full" if count >= cap else "%d of %d aboard" % [count, cap]))
	o._field.gap(4, v)
	Side.Level.on(v, float(count) / maxf(1.0, cap))
	o._field.gap(12, v)
	if rows.is_empty():
		o._words(v, "Every fish you catch goes in here until you sell it." if count == 0 else "You're keeping all of it.")
	else:
		var each: Array = [["%s ⟡" % Js.thousands(total), "at the Market, today" if eye else "at the Market, about"]]
		if not res.is_empty():
			var sum: float = 0.0
			for r: Dictionary in rows:
				sum += float(r["base"]) * float(r["qty"])
			each.append(["%s ⟡" % Js.thousands(floor(sum * float(res["rate"]))), "from %s, here" % res["name"]])
		Side.numbers(v, each)
		quick(o, v, rows)
	var tiers: Array = Rules.data()["fishHoldTiers"]
	var at: int = clampi(int(Js.num(p.get("fish_hold_tier"))), 0, tiers.size() - 1)
	# (Only once it is filling up: with room to spare it is not news.)
	if at + 1 < tiers.size() and count >= cap * 0.75:
		var nxt: Dictionary = tiers[at + 1]
		o._field.gap(8, v)
		o._words(v, "The Shipyard makes room for %d, for %s ⟡." % [int(nxt["capacity"]), Js.thousands(float(nxt["cost"]))], 21, Side.soft(true))


## Quick Sell (a skill): the whole hold, from right here.
static func quick(o: Locker, v: VBoxContainer, rows: Array) -> void:
	var session: Session = o.session
	var qs: float = Rules.quick_sell_rate(Js.num(session.profile().get("fishing_xp")))
	if qs <= 0.0:
		return
	var today: float = 0.0
	for r: Dictionary in rows:
		var fid: float = float(r["id"])
		# A crewmate's estimate reads the stored market (Market.read_multiplier), never rolls.
		var mult: float = Market.read_multiplier(session.save, fid) if session.remote != null else Market.multiplier(session.save, fid)
		today += Market.price_each(float(r["base"]), mult) * float(r["qty"])
	o._field.gap(10, v)
	o._button(v, "Quick sell it all for %s ⟡" % Js.thousands(floor(today * qs)), func() -> void: sell(o), o.line_out())
	o._words(v, "Bring the line in first." if o.line_out() else "Right here, at %d%% of the Market." % int(round(qs * 100.0)), 21)


static func sell(o: Locker) -> void:
	if o.has_meta("selling"):
		return
	o.set_meta("selling", true)
	var hud: FishingHud = o.hud
	var r: Dictionary = await o.session.act("quickSellHold")
	if not r.has("error") and is_instance_valid(hud):
		hud.refresh()
	if not is_instance_valid(o):
		return
	o.remove_meta("selling")
	if not o._refused(r):
		o.session.persist()
		Rumble.buzz([0, 30, 40, 60])
		o._say("Sold %d fish for %s ⟡" % [int(r["fishSold"]), Js.thousands(float(r["earned"]))], SideMenu.GOOD)
	o._paint()


static func fish(o: Locker, v: VBoxContainer, r: Dictionary, res: Dictionary) -> void:
	var each: float = float(r["each"])
	o._picture(v, Skipper.tex(Almanac._art(r["name"])), 0.4, Kit.rarity_key(r["rarity"]))
	o._title(v, r["name"])
	o._words(v, Almanac.RARITY_NAMES[clampi(int(r["rarity"]) - 1, 0, 4)])
	o._field.gap(6, v)
	var market: Array = ["%s ⟡" % Js.thousands(each), "each at the Market"]
	if float(r["trend"]) != 0.0:
		var up: bool = float(r["trend"]) > 0.0
		market.append_array([("up %s" if up else "down %s") % ("today" if Market.daily() else "this hour"), SideMenu.GOOD if up else SideMenu.BAD])
	Side.numbers(v, [["×%d" % int(r["qty"]), "aboard"], market, ["%s ⟡" % Js.thousands(each * float(r["qty"])), "for all of them"]])
	o._field.gap(6, v)
	o._words(v, "Nobody buys in this water." if res.is_empty() else "%s pays about %s ⟡ each here." % [res["name"], Js.thousands(floor(float(r["base"]) * float(res["rate"])))])
	keep(o, v, r)


## Keep this fish, or stop keeping it (the Smokehouse; core/rack.gd).
static func keep(o: Locker, v: VBoxContainer, r: Dictionary) -> void:
	if not Rack.keeps(o.session.store):
		return
	o._field.gap(10, v)
	if r["kept"]:
		o._words(v, "You're keeping these. Selling everything leaves them be.", 24, SideMenu.GOOD)
	o._button(v, "Stop keeping them" if r["kept"] else "Keep these", func() -> void:
		var a: Variant = await o.session.act("keepFish", [r["id"]])
		if not is_instance_valid(o):
			return
		o._refused(a)
		o.session.persist()
		Sound.knock()
		o._paint(), false, true)
