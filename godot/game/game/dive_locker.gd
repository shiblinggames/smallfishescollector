class_name DiveLocker
## THE LOCKER on the dive's entry screen (game/gauntlet_entry.gd): this
## descent's perks as pictures, bought with Fathoms (one purse for both
## descents), the ones for your dives each with its own switch for the next dive, and Davy's
## lures by the bundle. A perk that comes in steps (I, II, III) is one picture:
## what you hold of it, and the next step to buy.

## Which picture a perk has (its own, or the thing it is about).
const ART: Dictionary = {
	"diving_bell": "perk_bell", "dg_hp": "perk_bell", "sounding_line": "perk_line", "dg_peek": "perk_line",
	"calm_before": "perk_calm", "dg_calm": "perk_calm", "second_cast": "perk_net", "dg_reroll_boon": "perk_net",
	"salt_ward": "perk_salt", "dg_reroll_curse": "perk_salt", "iron_hide": "perk_plate", "dg_armor": "perk_plate",
	"vigor": "perk_bandage", "dg_lifedrain": "perk_bandage", "veterans_start": "perk_anchor", "dg_veteran": "perk_anchor",
	"diviners_charm": "perk_pearl", "dg_luck": "perk_pearl", "salvagers_eye": "perk_shovel", "dg_haul": "perk_shovel",
	"navigators_log": "perk_log", "dg_xp": "perk_log", "safe_voyages": "perk_ring",
	"forge": "perk_anvil", "dg_abyssal_forge": "perk_anvil", "dg_abyssal_accel": "schematics",
	"dg_boon_filter": "perk_spot", "dg_blood_oath": "perk_goblet", "dg_consigliere": "perk_conch",
	"lucky_locker": "davychestclosed", "dg_fathoms": "donschestopen", "gunners_eye": "gunnerssight", "dg_power": "forge_heavygunnerssight",
	"cannonball_rack": "chainshotrack", "swift_sails": "tradewindsails", "seasoned_timbers": "repair_reinforced",
	"tireless_catcher": "autocaster", "dg_master_catcher": "autocaster", "dg_deep_plating": "reinforcedhull",
	"dg_loan_shark": "gauntlet/extras/mark_shark", "dg_kingpin_cut": "diamondcrateclosed",
}


## A perk's steps share a name: "dg_hp_2" is "dg_hp".
static func stem(id: String) -> String:
	return id.substr(0, id.length() - 2) if id.right(2) in ["_2", "_3"] else id


static func tex_of(id: String) -> Texture2D:
	return Skipper.tex("%s.png" % ART.get(stem(id), "perk_anvil"))


## [[step, step, ...], ...]: each perk with its steps, cheapest first.
static func perks(variant: String, scope_run: bool) -> Array:
	var by: Dictionary = {}
	for u: Dictionary in Gauntlet.upgrades_for(variant):
		if (str(u.get("scope", "")) == "gauntlet") == scope_run:
			by.get_or_add(stem(str(u["id"])), []).append(u)
	var out: Array = by.values()
	for f: Array in out:
		f.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["cost"]) < float(b["cost"]))
	out.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]["cost"]) < float(b[0]["cost"]))
	return out


static func fill(m: SideMenu, box: VBoxContainer, v: VBoxContainer, sea: Sea, variant: String) -> void:
	var p: Dictionary = m.session.profile()
	var col: String = "dons_gauntlet_upgrades" if variant == "don" else "gauntlet_upgrades"
	var own: Array = Js.list(p.get(col))
	var off: Array = Js.list(p.get(col + "_off"))
	var deep: float = Js.num(p.get("dons_gauntlet_deepest" if variant == "don" else "gauntlet_deepest"))
	var run: Array = perks(variant, true)
	var always: Array = perks(variant, false)
	var lures: Array = Gauntlet.lures_for_sale() if variant == "davy" else []
	var keys: Array = (run + always).map(func(f: Array) -> String: return stem(str(f[0]["id"])))
	keys.append_array(lures.map(func(b: Dictionary) -> String: return "lure:" + str(b["type"])))
	var at: String = m._picked(keys, keys[0])
	for sec: Array in [["For your dives", run], ["Always on, everywhere", always]]:
		m._head(box, sec[0])
		var g: GridContainer = m._shelf(box, 4)
		for f: Array in sec[1]:
			var key: String = stem(str(f[0]["id"]))
			var held: Array = f.filter(func(u: Dictionary) -> bool: return own.has(u["id"]))
			var sub: String = ""
			if held.is_empty():
				sub = "Depth %d" % int(Js.num(f[0].get("depthRequired"))) if deep < Js.num(f[0].get("depthRequired")) else "%s Fathoms" % Js.thousands(Js.num(f[0]["cost"]))
			else:
				sub = "Yours" if sec[1] == always else ("Off" if off.has(held[-1]["id"]) else "On")
				if f.size() > 1:
					sub += ", %d of %d" % [held.size(), f.size()]
			var r: Side.Row = m._thing(g, 158.0 if sec[1] == always else 192.0, at == key, tex_of(key), str(f[0]["name"]), sub, "", func() -> void: m._choose(key))
			# What is on for the next dive is switched where it stands.
			if sec[1] == run:
				for w: Node in r.get_children():
					if w is Control:
						(w as Control).offset_bottom -= 34.0
			if sec[1] == run and not held.is_empty():
				_switch(m, r, key, held, off)
			# What is not yours yet stands back a little.
			(r.get_meta("pic") as Control).modulate.a = 1.0 if not held.is_empty() or at == key else 0.62
		if at in sec[1].map(func(f: Array) -> String: return stem(str(f[0]["id"]))):
			_perk(m, v, sea, sec[1].filter(func(f: Array) -> bool: return stem(str(f[0]["id"])) == at)[0], own, off, deep)
	if lures.is_empty():
		return
	m._head(box, "Lures, by the bundle")
	var gl: GridContainer = m._shelf(box, 4)
	for b: Dictionary in lures:
		var key: String = "lure:" + str(b["type"])
		m._thing(gl, 158.0, at == key, Skipper.tex(str(b["imageUrl"]).trim_prefix("/")), str(b["name"]), "%d Fathoms" % int(b["fathomCost"]), "", func() -> void: m._choose(key))
		if at == key:
			_lure(m, v, b)


## Every step of a perk goes the same way.
static func _flip(m: SideMenu, held: Array, off: Array) -> void:
	var is_off: bool = off.has((held[-1] as Dictionary)["id"])
	for one: Dictionary in held:
		if off.has(one["id"]) == is_off:
			await m.session.act("toggleGauntletUpgrade", [one["id"]])
	if m.is_inside_tree():
		m._paint()


## A perk's own switch, under its name.
static func _switch(m: SideMenu, r: Side.Row, key: String, held: Array, off: Array) -> void:
	var sw: SettingsSheet.Switch = SettingsSheet.Switch.new(m.night != r.on, not off.has((held[-1] as Dictionary)["id"]))
	# Drawn at its own size and made smaller, to fit under the words.
	sw.scale = Vector2(0.62, 0.62)
	sw.tooltip_text = "On for your next dive, or off"
	sw.set_meta("key", "switch/" + key)
	r.add_child(sw)
	var stand: Callable = func() -> void: sw.position = Vector2((r.size.x - sw.size.x * sw.scale.x) / 2.0, r.size.y - 36.0)
	r.resized.connect(stand)
	sw.resized.connect(stand)
	stand.call()
	sw.toggled.connect(func(_to: bool) -> void:
		sw.disabled = true
		Sound.plip()
		m.set_meta("switched", key)
		_flip(m, held, off))
	if m.get_meta("switched", "") == key:
		m.remove_meta("switched")
		sw.grab_focus.call_deferred()


## A perk on the sea: what you hold of it and its switch, then its next step.
static func _perk(m: SideMenu, v: VBoxContainer, sea: Sea, f: Array, own: Array, off: Array, deep: float) -> void:
	var held: Array = f.filter(func(u: Dictionary) -> bool: return own.has(u["id"]))
	var left: Array = f.filter(func(u: Dictionary) -> bool: return not own.has(u["id"]))
	m._picture(v, tex_of(str(f[0]["id"])), 0.3)
	if not held.is_empty():
		var u: Dictionary = held[-1]
		m._title(v, str(u["name"]))
		m._words(v, str(u.get("description", "")))
		m._field.gap(12, v)
		if str(u.get("scope", "")) == "gauntlet":
			var is_off: bool = off.has(u["id"])
			m._button(v, "Switch it on" if is_off else "Switch it off", func() -> void: _flip(m, held, off), false, not is_off)
			m._words(v, "Off. Your next dive goes without it." if is_off else "On for your next dive.", 22)
		else:
			m._words(v, "Yours, always on.", 26, SideMenu.GOOD)
		if left.is_empty():
			return
		m._field.gap(20, v)
		Side.word(v, "Next, %s" % left[0]["name"], 32, Side.ink(true), true)
	else:
		m._title(v, str(left[0]["name"]))
	var n: Dictionary = left[0]
	m._words(v, str(n.get("description", "")))
	m._field.gap(12, v)
	var gate: float = Js.num(n.get("depthRequired"))
	var needs: String = str(Js.nz(n.get("requires"), ""))
	if needs != "" and not Gauntlet.owns(m.session.profile(), needs):
		m._button(v, "Needs %s first" % Gauntlet.upgrade_def(needs).get("name", needs), Callable(m, "_paint"), true)
		return
	if deep < gate:
		m._button(v, "Opens at depth %d" % int(gate), Callable(m, "_paint"), true)
		m._words(v, "Your deepest here is %d. It costs %s Fathoms." % [int(deep), Js.thousands(Js.num(n["cost"]))], 22)
		return
	_for_fathoms(m, v, Js.num(n["cost"]), func() -> void:
		if not m._refused(await m.session.act("buyGauntletUpgrade", [n["id"]])):
			Sound.chest(true)
			Sea.SeaPorts.refresh_forge(sea)
		m._paint())


static func _lure(m: SideMenu, v: VBoxContainer, b: Dictionary) -> void:
	m._picture(v, Skipper.tex(str(b["imageUrl"]).trim_prefix("/")), 0.3)
	m._title(v, str(b["name"]))
	m._words(v, str(b.get("hint", "")))
	m._field.gap(8, v)
	Side.numbers(v, [[str(int(b["fathomBundle"])), "in a bundle"], [str(int(Js.num((m.session.save["bait"] as Dictionary).get(b["type"])))), "in your hold"]])
	m._field.gap(12, v)
	_for_fathoms(m, v, Js.num(b["fathomCost"]), func() -> void:
		if not m._refused(await m.session.act("buyBaitWithFathoms", [str(b["type"])])):
			Sound.chest(true)
		m._paint())


static func _for_fathoms(m: SideMenu, v: VBoxContainer, cost: float, press: Callable) -> void:
	var purse: float = Js.num(m.session.profile().get("gauntlet_fathoms"))
	m._button(v, "Buy for %s Fathoms" % Js.thousands(cost), press, purse < cost)
	if purse < cost:
		Side.climb(v, "Your Fathoms", purse, cost)
		m._words(v, "Every dive pays them, win or lose.", 24)
