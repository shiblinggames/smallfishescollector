class_name PortalSheet
extends SideMenu
## WHERE TO? (redone 2026-12-28 on the open side): opened by stepping through
## the Home Portal. The five waters down the side, each a well in its own
## colour; the one picked turns large on the sea, with one button: sail there,
## or open the way with its stone, its Fishing level and its doubloons.

## Sail there: the sea takes the passage.
signal sail(x: float, y: float, accent: Color)
## A rung was built (the well redraws).
signal built

var _busy: bool = false


func _init() -> void:
	heading = "Where to?"
	night = false


func _tier() -> int:
	return int(Js.num(Js.nz(session.profile().get("portal_tier"), 1.0)))


func _stone_for(tier: int) -> bool:
	return Portal.has_stone_for(tier, session.save.get("discoveries", []))


## Can the portal take her there now? (The Shallows wants its stone too.)
func reached(n: int) -> bool:
	return n <= _tier() and (n > 1 or _tier() > 1 or _stone_for(1))


func _level(t: Dictionary) -> int:
	return int(Js.num((Rules.data()["zones"]["minLevel"] as Dictionary).get(t["band"])))


## What this water still wants before the portal can be opened to it, "" when
## there is nothing but to pay.
func wants(t: Dictionary) -> String:
	var n: int = int(t["tier"])
	if n > 1 and not reached(n - 1):
		return "Open the way to %s first" % _the(n - 1)
	if Rules.level_from_xp(Js.num(session.profile().get("fishing_xp"))) < _level(t):
		return "Needs Fishing %d" % _level(t)
	var lock: String = Finn.water_lock(str(t["band"]), 999, Js.list(session.profile().get("finn_quests_done")), session.profile().get("waters_kept"))
	if lock != "":
		return lock.trim_suffix(".")
	if not _stone_for(n):
		return "Needs its portal stone"
	return ""


## Kinds of fish landed there, of all there are: "12/40".
func _kinds(band: String) -> String:
	var all: Array = Js.list(session.store.save["species"]).filter(func(f: Dictionary) -> bool: return f["habitat"] == band)
	var got: int = all.filter(func(f: Dictionary) -> bool: return session.store.collection_row(session.uid, float(f["id"])) != null).size()
	return "%d/%d" % [got, all.size()]


func _the(n: int) -> String:
	var nm: String = str(Portal.tier_def(n)["name"])
	return nm.substr(0, 1).to_lower() + nm.substr(1) if nm.begins_with("The ") else nm


func _purses() -> Array:
	return [["doubloons", Js.num(session.profile().get("doubloons")), "%s ⟡"]]


func _rest() -> Array:
	return [352, 330]


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	# The next one, when there is nothing left but to open it; else the
	# furthest water it reaches.
	var first: int = clampi(_tier(), 1, Portal.tiers().size())
	var next: Dictionary = Portal.tier_def(first + 1)
	if not next.is_empty() and wants(next) == "":
		first += 1
	var pick: int = int(_picked(Portal.tiers().map(func(t: Dictionary) -> int: return int(t["tier"])), first))
	for t: Dictionary in Portal.tiers():
		var n: int = int(t["tier"])
		var there: bool = reached(n)
		var w: String = "" if there else wants(t)
		var r: Side.Row = _line(box, 112.0, pick == n, WellPaint.flat(), str(t["name"]), "The way is open" if there else (w if w != "" else "Ready to open"), "" if there or w != "" else "%s ⟡" % Js.thousands(float(t["cost"])), func() -> void: _choose(n))
		WellPaint.on_picture(r.get_meta("pic") as Control, Color(str(t["accent"])), there)
	_one(v, Portal.tier_def(pick))


func _one(v: VBoxContainer, t: Dictionary) -> void:
	var n: int = int(t["tier"])
	var there: bool = reached(n)
	var pic: TextureRect = Side.picture(v, WellPaint.flat(), get_viewport_rect().size.y * 0.38, get_viewport_rect().size.x - wide - 90.0)
	WellPaint.on_picture(pic, Color(str(t["accent"])), there)
	_title(v, str(t["name"]))
	if there:
		Side.numbers(v, [[_kinds(str(t["band"])), "Kinds of fish landed"], ["Free", "To sail there"]], 46)
		_field.gap(12, v)
		_button(v, "Sail there", func() -> void: _go(t))
		return
	var w: String = wants(t)
	var cost: float = float(t["cost"])
	var stone: bool = _stone_for(n)
	var lvl: int = Rules.level_from_xp(Js.num(session.profile().get("fishing_xp")))
	var purse: float = Js.num(session.profile().get("doubloons"))
	_field.gap(10, v)
	Side.climb(v, "Fishing", lvl, _level(t))
	if cost > 0.0:
		Side.climb(v, "Your purse", purse, cost, " ⟡")
	Side.want(v, Skipper.tex("sea/isle-chest-open.png" if stone else "sea/isle-chest.png"), "", "Its portal stone is found" if stone else "Its portal stone is on an isle there", stone, 84.0)
	_field.gap(12, v)
	if w != "":
		# (The level and the stone are said above.)
		if not w.begins_with("Needs"):
			_words(v, w + ".", 25)
		return
	_button(v, "Working…" if _busy else "Open the way for %s ⟡" % Js.thousands(cost), _build, _busy or purse < cost)


func _go(t: Dictionary) -> void:
	sail.emit(float(t["to"]["x"]), float(t["to"]["y"]), Color(str(t["accent"])))
	close()


func _build() -> void:
	if _busy:
		return
	_busy = true
	_paint()
	var r: Variant = await session.act("buyPortalTier", [])
	_busy = false
	if not is_inside_tree():
		return
	if not _refused(r):
		session.persist()
		Rumble.buzz([0, 30, 40, 60])
		Sound.chest(true)
		_picks[_tab] = _tier()
		built.emit()
		_say("The way to %s is open." % _the(_tier()), GOOD)
	_paint()
