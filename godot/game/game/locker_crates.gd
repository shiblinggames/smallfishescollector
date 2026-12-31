extends RefCounted
## Part of Locker (game/locker.gd): THE CRATES tab. The five crates in a row,
## and under them everything the chosen one can give, yours in colour and the
## rest as shapes; the crate, or the thing picked, large on the sea with its
## odds; and opening one on the real water. Static helpers that take the Locker as their first
## parameter; the tab's state (_crate_sel, _opening) stays on the Locker.
## Split out of game/locker.gd on 2026-10-10 for size.

const TIER_ORDER: Array = ["wooden", "metal", "gold", "diamond", "ancient"]


static func stash(o: Locker) -> Dictionary:
	return Js.obj(o.session.profile().get("crate_stash"))


static func crate_count(o: Locker) -> int:
	var n: int = 0
	for k: Variant in stash(o):
		n += int(Js.num(stash(o)[k]))
	return n


static func build(o: Locker, box: VBoxContainer, v: VBoxContainer) -> void:
	var st: Dictionary = stash(o)
	if o._crate_sel == "":
		o._crate_sel = "wooden"
		for t: String in TIER_ORDER:
			if Js.num(st.get(t)) > 0.0:
				o._crate_sel = t
	var sel: String = o._crate_sel
	var row: GridContainer = o._shelf(box, 5)
	for tier: String in TIER_ORDER:
		var t: Array = CrateMoment.TIERS[tier]
		var n: int = int(Js.num(st.get(tier)))
		o._thing(row, 120.0, tier == sel, CrateMoment._tex("%sclosed.png" % t[2]), str(t[0]).replace(" Crate", "").replace(" Chest", ""), "×%d" % n if n > 0 else "", "", func() -> void:
			o._crate_sel = tier
			o._choose(""))
	var got: Array = collection(o, sel)
	o._head(box, "What it can give you to keep")
	Side.along(o._field.pad(0, box), "Yours", got[0], got[1], false)
	# [key, picture, name, what it is, yours]
	var things: Array = []
	for e: Array in cosmetics(o, sel):
		var d: Dictionary = e[0]
		var kind: String = { "skin": "look", "boat": "boat" }.get(d["kind"], "hat")
		things.append(["%s:%s" % [d["kind"], d["id"]], e[2], d["name"], "%s %s" % [str(e[1]).capitalize(), kind], e[3]])
	for pe: Array in pets(o, sel):
		things.append(["pet:" + str(pe[0]["id"]), pe[2], pe[0]["name"], "Pet", pe[3]])
	var now: String = str(o._picks.get("crates", ""))
	var g: GridContainer = o._shelf(box, 4)
	var shown: bool = false
	for t: Array in things:
		var on: bool = t[0] == now
		var r: Side.Row = o._thing(g, 132.0, on, t[1], t[2], t[3], "", func() -> void: o._choose("" if on else t[0]))
		if not t[4]:
			Side.shape(r.get_meta("pic"), on)
		if on and not o._opening:
			shown = true
			var pic: TextureRect = o._picture(v, t[1], 0.42)
			if not t[4]:
				Side.shape(pic, true)
			o._title(v, t[2])
			o._words(v, "%s. %s" % [t[3], "It is yours." if t[4] else "Not yours yet."])
	if not shown and not o._opening:
		crate(o, v, sel, int(Js.num(st.get(sel))), got)


## [collected, total] of what a crate can give that can be collected.
static func collection(o: Locker, tier: String) -> Array:
	var have: int = 0
	var total: int = 0
	for e: Array in cosmetics(o, tier):
		total += 1
		if e[3]:
			have += 1
	for p: Array in pets(o, tier):
		total += 1
		if p[3]:
			have += 1
	return [have, total]


## The cosmetics a tier can hold: [entry, band, art, owned], best band first.
static func cosmetics(o: Locker, tier: String) -> Array:
	var c: Dictionary = Rules.data()["crate"]
	var bands: Dictionary = Js.obj(Js.obj(c.get("cosmeticBands")).get(tier))
	var rarity: Dictionary = Js.obj(c.get("cosmeticRarity"))
	var p: Dictionary = o.session.profile()
	var out: Array = []
	if float(Js.nz((c["outcomeWeights"][tier] as Dictionary).get("cosmetic"), 0.0)) <= 0.0:
		return out
	for e: Dictionary in c["cosmeticPool"]:
		var band: String = str(rarity.get("%s:%s" % [e["kind"], e["id"]], "common"))
		if not rarity.is_empty() and float(bands.get(band, 0.0)) <= 0.0:
			continue
		var owned: bool
		var art: Texture2D
		match e["kind"]:
			"skin":
				owned = Js.includes(Js.list(p.get("unlocked_character_colors")), e["id"])
				art = Skipper.look_art(e["id"])
			"boat":
				owned = Js.includes(Js.list(p.get("unlocked_boats")), e["id"])
				art = Skipper.tex(e.get("imageUrl"))
			_:
				owned = Js.includes(Js.list(p.get("unlocked_hats")), e["id"])
				art = Skipper.shelf_tex(e.get("imageUrl"))
		out.append([e, band, art, owned])
	var order: Array = ["epic", "rare", "uncommon", "common"]
	out.sort_custom(func(a: Array, b: Array) -> bool: return order.find(a[1]) < order.find(b[1]))
	return out


## The pets a crate can hold (its own set, content/port_rules.json; every
## crate-borne pet without one): [pet, species, art, owned].
static func pets(o: Locker, tier: String) -> Array:
	var owned: Array = Js.list(o.session.profile().get("unlocked_pets"))
	var own: Array = Js.list(Js.obj(Rules.data()["crate"].get("petTiers")).get(tier))
	var out: Array = []
	for pt: Dictionary in Rules.data()["pets"]:
		if pt["earnedOnly"]:
			continue
		if not own.is_empty() and not Js.includes(own, pt["id"]):
			continue
		out.append([pt, pt["species"], trimmed(Skipper.tex(pt["restImageUrl"])), Js.includes(owned, pt["id"])])
	return out


static var _trims: Dictionary = {}


## A picture cut to where it is painted (the pet sheets are mostly margin).
static func trimmed(t: Texture2D) -> Texture2D:
	if t == null:
		return null
	# (A cut of a sheet has no path to be kept by, and is framed already.)
	if t is AtlasTexture:
		return t
	if _trims.has(t.resource_path):
		return _trims[t.resource_path]
	var img: Image = t.get_image()
	var out: Texture2D = t
	if img != null:
		if img.is_compressed():
			img.decompress()
		var r: Rect2i = img.get_used_rect()
		if r.size.x > 0:
			var at: AtlasTexture = AtlasTexture.new()
			at.atlas = t
			at.region = Rect2(r).grow(4.0)
			out = at
	_trims[t.resource_path] = out
	return out


## The crate itself: where it comes up, what is in it and how often.
static func crate(o: Locker, v: VBoxContainer, tier: String, stowed: int, got: Array) -> void:
	var c: Dictionary = Rules.data()["crate"]
	var t: Array = CrateMoment.TIERS[tier]
	o._picture(v, CrateMoment._tex("%sclosed.png" % t[2]), 0.32)
	o._title(v, t[0])
	var waters: Array = []
	for h: String in ["shallows", "open_waters", "deep", "abyss", "ancient_deep"]:
		if float(Js.nz((Rules.data()["zones"]["crateTiers"][h] as Dictionary).get(tier), 0.0)) > 0.0:
			for w: Dictionary in Chart.WATERS:
				if w["id"] == h:
					waters.append(w["name"])
	o._words(v, "Comes up in %s." % ", ".join(PackedStringArray(waters)) if not waters.is_empty() else "Doesn't come up in any water.")
	o._field.gap(10, v)
	var w: Dictionary = c["outcomeWeights"][tier]
	var tot: float = float(w["doubloons"]) + float(w["bait"]) + float(w["cosmetic"])
	var r: Array = c["doubloonRange"][tier]
	var parts: Array = [[float(w["doubloons"]) / tot, "doubloons"], [float(w["bait"]) / tot, "bait"]]
	if float(w["cosmetic"]) > 0.0:
		parts.append([float(w["cosmetic"]) / tot, "a look, hat or boat"])
	Side.shares(v, parts)
	# What is in it, to be seen.
	o._field.gap(8, v)
	var row: HBoxContainer = o._row(v, 34)
	Side.want(row, null, "%s to %s ⟡" % [Js.thousands(float(r[0])), Js.thousands(float(r[1]))], "")
	for b: Dictionary in c["baitPools"][tier]:
		var bd: Dictionary = Rules.bait(b["type"])
		Side.want(row, Skipper.tex(str(bd.get("imageUrl", ""))), "", "%d %s" % [int(c["baitQty"][tier]), bd.get("name", b["type"])], true, 60.0)
	var logs: int = int(Js.num(Js.obj(Js.obj(HomeWorks.cfg().get("timber")).get("crate")).get(tier)))
	o._words(v, "Always %d timber too, and %s%% bring a pet." % [logs, str(snappedf(float(c["petChance"][tier]) * 100.0, 0.1)).trim_suffix(".0")], 24, Side.soft(true))
	if got[0] >= got[1] and got[1] > 0:
		o._words(v, "Everything it can give you to keep is yours.", 22, SideMenu.GOOD)
	o._field.gap(12, v)
	if stowed > 0:
		o._button(v, "Open one", func() -> void: open_crate(o, tier))
	else:
		o._words(v, "None stowed.", 22)


static func open_crate(o: Locker, tier: String) -> void:
	if o._opening:
		return
	o._opening = true
	o._crate_sel = tier
	var hud: FishingHud = o.hud
	var r: Dictionary = await o.session.act("openCrate", [tier])
	if not is_instance_valid(o):
		return
	o.session.persist()
	if r.has("error"):
		o._opening = false
		o._refused(r)
		o._paint()
		return
	var cs: CrateSurface = CrateSurface.new()
	cs.tier = tier
	cs.mode = "open"
	cs.loot = r
	cs.boat = o.sea._boat
	cs.side = -1.0
	# The water clears while the camera is staged (Sea._fight_alpha); she and
	# this are what it is staged for.
	cs.set_meta("fight", true)
	o.sea._boat.get_parent().add_child(cs)
	o._show_tab("crates")
	after_crate(cs, hud, r, o)


## Waits out the crate on the sea, then posts what was found in it. Static, and
## nothing here runs on the Locker unless it is still open: the Locker can be
## shut (Esc, I) while the crate plays, and a coroutine on a freed Locker would
## be dropped with the notices unsent.
static func after_crate(cs: CrateSurface, h: FishingHud, r: Dictionary, lk: Locker) -> void:
	await cs.done
	if is_instance_valid(lk):
		lk._opening = false
	if not is_instance_valid(h):
		return
	# A notice for the Crew Hall in the crate (port rules, core/crew.gd).
	for nt: Variant in Js.obj(r.get("notices")):
		h.news("finds", "A %s" % Js.obj(Crew.notice_defs().get(nt)).get("name", nt), "Post it at the Crew Hall for a fresh board of hopefuls.", Skipper.tex("crew/hall_1.png"))
	# A skin voucher (core/skins.gd): opened in the Crew Hall's Trunk.
	for kv: Variant in Js.obj(r.get("vouchers")):
		var vd: Dictionary = Skins.kind_def(str(kv))
		Sound.chest(kv == "captain")
		h.news("finds", "A %s!" % vd.get("name", kv), "Open it in the Crew Hall's Trunk for a crew skin you don't own yet.", Skipper.tex(str(vd.get("art", ""))))
	h.refresh()
	if is_instance_valid(lk) and lk.is_inside_tree() and lk.tab == "crates":
		lk._show_tab("crates")
