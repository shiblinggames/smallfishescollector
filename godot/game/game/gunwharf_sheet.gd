class_name GunwharfSheet
extends SideMenu
## THE GUNWHARF (Godot port): her hull, the raid party's seats, what she
## carries, her ultimate, repair kit, refits and paint. A menu with no panel
## (game/side_menu.gd; Kong, 2026-12-28): pictures to press at the left, and
## the ship, crew or gun picked large on the sea with its numbers.
##   HULL      every hull, hers marked; the next for sale. Her name.
##   PARTY     the seats on the sea; press a seat, then who sits in it.
##   ARMORY    her mounts, then the hold; Mount it or Take it off.
##   ULTIMATE  the three weapons: build, change, retool; the full schematics.
##   KIT       the repair kits.
##   YARD      the extra seat, the extra mount, and the Refit (every Captain's
##             Choice again, one chapter at a time).
##   LOOK      her paint.
## Every change is a rules call (core/hulls, armory, repair_kits, campaign).

## The Refit being chosen: { chapter: class } so far, or null.
var _rewalk: Variant = null
## The seat the next press fills.
var _seat: int = 0
var _p: Dictionary = {}


func _init() -> void:
	heading = "The Gunwharf"
	_tab = "hull"


func _step_back() -> bool:
	if _rewalk is Dictionary:
		_rewalk = null
		_paint()
		return true
	return false


func _opened() -> void:
	_rewalk = null


func _place() -> String:
	return _tab + ("walk" if _rewalk is Dictionary else "")


func _tabs() -> Array:
	_p = session.profile()
	return [["hull", "Hull"], ["crew", "Raid party"], ["armory", "Armory"], ["ultimate", "Ultimate"], ["kit", "Repair kit"], ["yard", "Refits"], ["look", "Paint"]]


func _purses() -> Array:
	return [["doubloons", Js.num(_p.get("doubloons")), "%s ⟡"]]


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	match _tab:
		"hull":
			_hull(box, v)
		"armory":
			_armory(box, v)
		"ultimate":
			_ultimate(box, v)
		"kit":
			_kits(box, v)
		"yard":
			if _rewalk is Dictionary:
				_walk(box, v)
			else:
				_yard(box, v)
		"look":
			_look(box, v)
		_:
			_party(box, v)


## A rules call, saved; good: the sound when it goes through.
func _run(op: String, args: Array, good: Callable) -> bool:
	var r: Variant = await session.act(op, args)
	session.persist()
	var bad: bool = _refused(r) or (r is Dictionary and (r as Dictionary).get("ok") == false)
	if bad:
		Sound.slack()
	else:
		good.call()
	_paint()
	return not bad


func _paid() -> void:
	Sound.chest(true)
	Rumble.buzz([0, 40, 30, 60])


static func _ship_tex(tier: int, skin: Variant = null) -> Texture2D:
	return Skipper.tex(str(North.ship_art(tier, skin)["art"]))


# ── Her hull ──────────────────────────────────────────────────────────────────

func _hull(box: VBoxContainer, v: VBoxContainer) -> void:
	var tier: int = Hulls.tier_of(_p)
	var nav: int = Loadout.nav_level_from_xp(Js.num(_p.get("expedition_xp")))
	var list: Array = Hulls.ladder()
	var pick: int = _picked(list.map(func(h: Dictionary) -> int: return int(h["tier"])), tier)
	var h: Dictionary = {}
	for d: Dictionary in list:
		var t: int = int(d["tier"])
		if t == pick:
			h = d
		var right: String = "Yours" if t == tier else ("" if t < tier else ("%s ⟡" % Js.thousands(float(d["cost"])) if nav >= int(d["navLevelReq"]) else "Navigation %d" % int(d["navLevelReq"])))
		var r: Side.Row = _line(box, 124.0, t == pick, _ship_tex(t, _p.get("equipped_ship_skin")), str(d["name"]), "", right, func() -> void: _choose(t))
		if t > tier + 1 and t != pick:
			(r.get_meta("pic") as Control).modulate.a = 0.5
	_picture(v, _ship_tex(pick, _p.get("equipped_ship_skin")), 0.42)
	var mine: bool = pick == tier
	_title(v, str(Js.nz(_p.get("ship_name"), h["name"])) if mine else str(h["name"]))
	if mine and _p.get("ship_name") != null:
		_words(v, "Your %s." % str(h["name"]), 25)
	# What a hull gives, with this captain's own refits and class on top.
	var now: Dictionary = Hulls.combat(tier)
	var that: Dictionary = Hulls.combat(pick)
	var seats: int = Crew.party_slots(_p) - int(Js.num(now.get("crewSlots")))
	var mounts: int = Armory.slots(_p) - int(Js.num(now.get("itemSlots")))
	var each: Array = []
	for o: Array in [["durability", "Hull", 0], ["speed", "Speed", 0], ["minDamage", "Least damage", 0], ["crewSlots", "Crew", seats], ["itemSlots", "Mounts", mounts]]:
		var n: int = int(Js.num(that.get(o[0])))
		var one: Array = [n + int(o[2]), o[1]]
		if not mine:
			var d2: int = n - int(Js.num(now.get(o[0])))
			one.append_array(["Same" if d2 == 0 else "%d %s" % [absi(d2), "more" if d2 > 0 else "less"], Side.ink(true) if d2 == 0 else (GOOD if d2 > 0 else BAD)])
		each.append(one)
	Side.numbers(v, each, 50)
	_field.gap(14, v)
	if mine:
		var row: HBoxContainer = _row(v, 12)
		var field: LineEdit = Side.write(32, "Name her")
		field.text = str(Js.nz(_p.get("ship_name"), ""))
		row.add_child(field)
		var save: Callable = func() -> void: _run("renameShip", [field.text], Sound.plip)
		field.text_submitted.connect(func(_t: String) -> void: save.call())
		_button(row, "Name her", save, false, true)
	elif pick < tier:
		_words(v, "You have sailed past this one.", 24)
	elif pick == tier + 1:
		_buy(v, float(h["cost"]), int(h["navLevelReq"]), func() -> void:
			if await _run("buyShip", [], _paid):
				_picks.erase("hull")
				_paint())
	else:
		_words(v, "First the %s." % str(Hulls.hull(tier + 1)["name"]), 26)


# ── The raid party ────────────────────────────────────────────────────────────

func _party(box: VBoxContainer, v: VBoxContainer) -> void:
	var st: Dictionary = RulesApi.run(session.store, session.uid, "getCrewState", [])
	var skins: Dictionary = Js.obj(Js.obj(RulesApi.run(session.store, session.uid, "skinsState", [])).get("equipped"))
	var roster: Array = Js.list(st.get("roster"))
	var slots: int = Crew.party_slots(_p)
	var sat: Dictionary = {}
	for m: Dictionary in roster:
		if m.get("raidSlot") != null:
			sat[int(m["raidSlot"])] = m
	_seat = clampi(_seat, 0, slots - 1)
	if roster.is_empty():
		_says(box, "Nobody aboard yet. Hire a crew at the Crew Hall.")
	else:
		_says(box, "Press a seat, then who sits in it. One of each fish.")
	var g: GridContainer = _shelf(box, 3)
	for m: Dictionary in roster:
		var at: Variant = m.get("raidSlot")
		var here: bool = at != null and int(at) == _seat
		var words: String = "Level %d" % Crew.level(Js.num(m.get("xp")))
		if at != null:
			words = "Right hand" if int(at) == 0 else "Seat %d" % (int(at) + 1)
		_thing(g, 190.0, here, _face(m), str(m["name"]), words, _crew_shine(m, skins), func() -> void: _sit(m, here, sat, slots))
	# The seats, on the sea.
	var cols: int = mini(slots, 3)
	var tall: float = 206.0 if slots > 3 else 250.0
	var grid: GridContainer = GridContainer.new()
	grid.columns = cols
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	for k: int in slots:
		var who: Dictionary = Js.obj(sat.get(k))
		var b: Side.Row = Side.tile(_field, grid, tall, tall, k == _seat, _face(who) if not who.is_empty() else null, str(who.get("name", "Empty")), "Right hand" if k == 0 else "Seat %d" % (k + 1))
		if who.is_empty():
			_plus(b.get_meta("pic") as Control, Color(b.ink(), 0.4))
		else:
			Side.shine(b.get_meta("pic") as Control, _crew_shine(who, skins), k == _seat)
		b.pressed.connect(func() -> void:
			_seat = k
			Rumble.tap(8)
			_say("")
			_paint())
	_field.gap(10, v)
	var cur: Dictionary = Js.obj(sat.get(_seat))
	if cur.is_empty():
		_words(v, "Nobody sits here yet.", 26)
	else:
		var full: Dictionary = Crew.leveled_stats({ "power": cur.get("power"), "dodge": cur.get("dodge"), "fortune": cur.get("fortune"), "xp": cur.get("xp", 0.0), "effects": Js.list(cur.get("effects")) })
		Side.numbers(v, [[int(full["power"]), "Power"], [int(full["dodge"]), "Dodge"], [int(full["fortune"]), "Fortune"]], 48)
	_words(v, "Your right hand gives you all of their stats." if _seat == 0 else "This seat gives you 80% of their stats.", 22)
	if not cur.is_empty():
		_field.gap(4, v)
		_button(v, "Send %s back to the hall" % str(cur["name"]), func() -> void: _run("benchCrew", [cur["id"]], Sound.plip), false, true)
	elif sat.is_empty():
		_words(v, "The Sea Gate opens once your right hand is seated.", 22)


static func _face(m: Dictionary) -> Texture2D:
	return Skipper.tex("card_thumbs/%s.png" % str(m["filename"]).get_basename())


static func _crew_shine(m: Dictionary, skins: Dictionary) -> String:
	var skin: Dictionary = Skins.by_id(skins.get(str(m.get("slug", ""))))
	return Skins.tier_of(skin) if not skin.is_empty() else str(CrewHall.RARITY_NAMES[clampi(int(Js.num(m.get("rarity"))), 1, 4) - 1])


## A crewmate pressed: into the seat, or out of it; then the next empty seat.
func _sit(m: Dictionary, here: bool, sat: Dictionary, slots: int) -> void:
	if here:
		_run("benchCrew", [m["id"]], Sound.plip)
		return
	var seat: int = _seat
	var next: int = -1
	for k: int in slots:
		if next < 0 and k != seat and not sat.has(k):
			next = k
	var r: Variant = await session.act("assignToRaid", [m["id"], float(seat)])
	session.persist()
	if _refused(r):
		Sound.slack()
	else:
		Sound.plip()
		if next >= 0:
			_seat = next
	_paint()


# ── The armory ────────────────────────────────────────────────────────────────

## The Primeval Maw rides tagged with its charge level; saved, it is untagged.
static func _bare(id: Variant) -> String:
	return str(id).split("#")[0]


static func _is_finale(id: Variant) -> bool:
	return Armory.item(str(id)).get("finaleSlotOnly") == true


func _armory(box: VBoxContainer, v: VBoxContainer) -> void:
	var cap: int = Armory.slots(_p)
	var eq: Array = Armory.live_items(_p)
	var on_her: Array = eq.map(_bare)
	var held: Array = Js.list(_p.get("raid_items"))
	var hold: Array = []
	for id: Variant in held:
		if not hold.has(id) and not on_her.has(str(id)):
			hold.append(id)
	hold.sort_custom(func(a: Variant, b: Variant) -> bool: return item_name(str(a)) < item_name(str(b)))
	var keys: Array = on_her + hold.map(func(x: Variant) -> String: return str(x))
	var pick: String = str(_picked(keys, keys[0] if not keys.is_empty() else ""))
	var normal: Array = eq.filter(func(id: Variant) -> bool: return not _is_finale(id))
	_head(box, "On your ship, %d of %d" % [normal.size(), cap])
	var g: GridContainer = _shelf(box, 3)
	for id: Variant in normal:
		_item_tile(g, _bare(id), pick, 1)
	for k: int in maxi(0, cap - normal.size()):
		_empty(g, "Empty mount")
	if Armory.finale_mount(_p):
		var fin: Array = eq.filter(_is_finale)
		if fin.is_empty():
			_empty(g, "The last mount")
		else:
			_item_tile(g, _bare(fin[0]), pick, 1)
	_head(box, "In the hold")
	if hold.is_empty():
		_says(box, "Nothing else. Raid crates and the caches out on the water fill it.")
	else:
		var g2: GridContainer = _shelf(box, 3)
		for id: Variant in hold:
			_item_tile(g2, str(id), pick, held.count(id))
	if pick != "":
		_item_side(v, pick, on_her, normal, cap)


func _item_grade(id: String) -> int:
	return int(Js.num(Js.obj(_p.get("raid_item_grades")).get(id)))


func _item_tile(g: GridContainer, id: String, pick: String, n: int) -> void:
	var r: Side.Row = _thing(g, 172.0, id == pick, item_tex(id), item_name(id), ("%d held" % n) if n > 1 else ("+%d" % _item_grade(id) if _item_grade(id) > 0 else ""), item_shine(id), func() -> void: _choose(id))
	r.tooltip_text = item_tip(id, _item_grade(id))


func _empty(g: GridContainer, t: String) -> void:
	var v: VBoxContainer = VBoxContainer.new()
	v.custom_minimum_size = Vector2(floorf((INNER - GAP * 2) / 3.0), 172)
	v.add_theme_constant_override("separation", 1)
	g.add_child(v)
	var room: Control = Control.new()
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(room)
	_plus(room, Color(Side.soft(true), 0.45))
	Side.word(v, t, 21, Side.soft(true), false, "read").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_field.gap(8, v)


## Room for one more: a large faint plus.
static func _plus(on: Control, col: Color) -> void:
	var l: Label = Side.word(on, "+", 84, col)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _item_side(v: VBoxContainer, id: String, on_her: Array, normal: Array, cap: int) -> void:
	_picture(v, item_tex(id), 0.42, item_shine(id))
	_title(v, item_name(id) + ("  +%d" % _item_grade(id) if _item_grade(id) > 0 else ""))
	if id == "borrowed_jaw":
		_words(v, str(Armory.item(id).get("description", "")), 22)
	else:
		_does(v, id, _item_grade(id))
	_field.gap(14, v)
	var next: Array = on_her.duplicate()
	if on_her.has(id):
		next.erase(id)
		_button(v, "Take it off", func() -> void: _save(next))
		return
	if _is_finale(id) and not Armory.finale_mount(_p):
		_button(v, "Needs the last mount", Callable(self, "_paint"), true)
		return
	# What comes off for it: whatever cannot ride beside it, then (every mount
	# full) the last one mounted.
	var off: Array = Armory.conflicts(id, on_her)
	if _is_finale(id):
		off.append_array(on_her.filter(_is_finale))
	else:
		var left: Array = normal.map(_bare).filter(func(x: Variant) -> bool: return not off.has(x))
		if left.size() >= cap:
			off.append(left[-1])
	for x: Variant in off:
		next.erase(x)
	next.push_front(id)
	_button(v, "Mount it", func() -> void: _save(next))
	if not off.is_empty():
		_words(v, "%s comes off." % " and ".join(PackedStringArray(off.map(func(x: Variant) -> String: return item_name(str(x))))), 23)


func _save(next: Array) -> void:
	_run("saveEquippedRaidItems", [next], func() -> void: Sound.seal(true))


# ── The ultimate ──────────────────────────────────────────────────────────────

## The one number each weapon has that the others do not, and its catch.
static func _weapon(a: Dictionary) -> Array:
	match str(a["id"]):
		"railgun":
			return [["%d%%" % int(Js.round(float(Armory.aug()["railgunGraze"]) * 100.0)), "Even if they dodge"], "It never misses outright, and no armor stops it."]
		"barrage":
			return [[Js.list(a.get("hits")).size(), "Hits in one"], "Every hit can burn, freeze or weaken. A dodge only softens it."]
		"nuke":
			return [[int(Js.num(Js.obj(a.get("fallout")).get("turns"))), "Turns burning"], "The hardest hit there is. A dodge wastes the whole shot."]
	return [[], Kit.clean_copy(str(a.get("identity", "")))]


func _ultimate(box: VBoxContainer, v: VBoxContainer) -> void:
	var st: Dictionary = RulesApi.run(session.store, session.uid, "getUltimateState", [])
	var aug: Dictionary = Armory.aug()
	var story: Dictionary = aug["story"]
	var active: Variant = st.get("active")
	var build: Variant = st.get("build")
	var schem: bool = st.get("schematics", false)
	_says(box, "One great gun for your Man-o-War. It spends %d cannonballs a shot." % int(aug["megaCost"]))
	var keys: Array = Js.list(aug["list"]).map(func(a: Dictionary) -> String: return a["id"])
	if active != null:
		keys.append("schematics")
	var pick: String = _picked(keys, str(build["id"]) if build != null else (str(active) if active != null else keys[0]))
	var a: Dictionary = {}
	for d: Dictionary in aug["list"]:
		var id: String = d["id"]
		if id == pick:
			a = d
		_line(box, 150.0, id == pick, Skipper.tex("ult_%s.png" % id), str(d["name"]), "", "Mounted" if active == id else ("Being built" if build != null and build["id"] == id else ""), func() -> void: _choose(id))
	if active != null:
		_line(box, 150.0, pick == "schematics", Skipper.tex("schematics.png"), "The full schematics", "", "Yours" if schem else "%s ⟡" % Js.thousands(float(aug["schematicsCost"])), func() -> void: _choose("schematics"))
	if pick == "schematics":
		_picture(v, Skipper.tex("schematics.png"), 0.44)
		_title(v, "The full schematics")
		_words(v, "Change your ultimate whenever you like, for nothing, with no wait.", 26)
		if schem:
			_words(v, "Yours.", 26)
		else:
			_buy(v, float(aug["schematicsCost"]), 0, func() -> void: _run("buyUltimateSchematics", [], _paid))
		return
	var own: Array = _weapon(a)
	_picture(v, Skipper.tex("ult_%s.png" % pick), 0.44, "legendary" if active == pick else "")
	_title(v, str(a["name"]))
	var each: Array = [["×%s" % str(a["megaMult"]), "Damage"], [int(aug["megaCost"]), "Cannonballs"]]
	if not (own[0] as Array).is_empty():
		each.append(own[0])
	Side.numbers(v, each)
	_words(v, str(own[1]), 24)
	_field.gap(12, v)
	var fire: Callable = Sound.horn
	if build != null:
		var left: String = _hm(maxf(0.0, Js.parse_ms(build["completesAt"]) - Clock.now_ms()))
		if build["id"] == pick:
			_words(v, "Ready in %s." % left, 30)
		elif active != pick:
			_button(v, "Build this one instead", func() -> void: _run("swapUltimateBuild", [pick], fire))
			_words(v, "It is ready at the same time, in %s." % left, 22)
		else:
			_words(v, "Mounted until the new one is ready, in %s." % left, 24)
	elif active == pick:
		_words(v, "Mounted on your ship.", 26)
	elif active != null:
		if schem:
			_button(v, "Mount it", func() -> void: _run("switchUltimate", [pick], fire))
		else:
			_buy(v, float(aug["retoolCost"]), 0, func() -> void: _run("startUltimateRetool", [pick], fire), "Change to it")
			_words(v, "It takes %s to build." % _hm(float(aug["buildMs"])), 22)
	else:
		var gates: Dictionary = Armory.ultimate_gates(session.store, session.uid)
		var need: Array[String] = []
		for r: Array in [["chapter3", "beat the Quartermaster"], ["manowar", "sail a Man-o-War"], ["navLevel", "reach Navigation %d" % int(aug["navLevel"])], ["rack", "get the Extra Cannonball Rack from the Gauntlet's Locker"]]:
			if not gates[r[0]]:
				need.append(str(r[1]))
		if need.is_empty():
			_buy(v, float(aug["cost"]), 0, func() -> void: _run("startUltimateBuild", [pick], fire), "Build it")
			_words(v, "It takes %s to build." % _hm(float(aug["buildMs"])), 22)
		else:
			_button(v, "Build for %s ⟡" % Js.thousands(float(aug["cost"])), Callable(self, "_paint"), true)
			_words(v, "First, %s." % _and(need), 23)


static func _and(l: Array[String]) -> String:
	return l[0] if l.size() == 1 else ", ".join(PackedStringArray(l.slice(0, -1))) + " and " + l[-1]


static func _hm(ms: float) -> String:
	var m: int = int(ms / 60000.0)
	if m % 60 == 0 and m > 0:
		return "%d hours" % (m / 60)
	return "%dh %02dm" % [m / 60, m % 60]


# ── The repair kits ───────────────────────────────────────────────────────────

func _kits(box: VBoxContainer, v: VBoxContainer) -> void:
	var fortune: float = Js.num(Battle.seat_for(session.store, session.uid).get("fortune"))
	var worn: String = str(Js.nz(_p.get("equipped_repair_kit"), "basic_repair_kit"))
	var have: Array = RepairKits.owned(_p)
	var nx: Dictionary = RepairKits.next_kit(_p)
	var nav: int = Loadout.nav_level_from_xp(Js.num(_p.get("expedition_xp")))
	_says(box, "Once a fight, it takes your turn and patches your hull.")
	var pick: String = _picked(RepairKits.all().map(func(k: Dictionary) -> String: return k["id"]), str(nx["id"]) if not nx.is_empty() else worn)
	var kit: Dictionary = {}
	for k: Dictionary in RepairKits.all():
		var id: String = k["id"]
		if id == pick:
			kit = k
		var right: String = "Carried" if id == worn else ("Yours" if have.has(id) else ("%s ⟡" % Js.thousands(float(k["cost"])) if nav >= int(k["navLevelReq"]) else "Navigation %d" % int(k["navLevelReq"])))
		var r: Side.Row = _line(box, 116.0, id == pick, Skipper.tex(str(k.get("image", "")).trim_prefix("/")), str(k["name"]), "", right, func() -> void: _choose(id))
		if not have.has(id) and id != str(nx.get("id", "")) and id != pick:
			(r.get_meta("pic") as Control).modulate.a = 0.5
	_picture(v, Skipper.tex(str(kit.get("image", "")).trim_prefix("/")), 0.42, str(kit.get("rarity", "")))
	_title(v, str(kit["name"]))
	_words(v, Kit.clean_copy(str(kit.get("description", "")).replace(" Once per fight.", "")), 23)
	var rg: Vector2 = RepairKits.range_for(kit, fortune)
	Side.numbers(v, [["%d to %d" % [int(rg.x), int(rg.y)], "Hull patched"]], 58)
	_words(v, "Your crew's Fortune lifts the most it can patch.", 21)
	_field.gap(10, v)
	if pick == worn:
		_words(v, "On your ship.", 26)
	elif have.has(pick):
		_button(v, "Carry it", func() -> void: _run("equipRepairKit", [pick], Sound.plip))
	elif str(nx.get("id", "")) == pick:
		_buy(v, float(kit["cost"]), int(kit["navLevelReq"]), func() -> void: _run("buyRepairKit", [], _paid))
	else:
		_words(v, "First the %s." % str(nx["name"]), 26)


# ── Refits ────────────────────────────────────────────────────────────────────

func _yard(box: VBoxContainer, v: VBoxContainer) -> void:
	var refits: Array = [
		["berth", "has_sixth_berth", "buySixthBerth", "The Sixth Berth", "refit_berth.png", float(Rules.data()["sixthBerthCost"]), "the_blockade", "Beat Sal Brackwater first", "Crew seat", "One more of your crew comes to every fight."],
		["armory", "has_armory_expansion", "buyArmoryExpansion", "The Expanded Armory", "refit_armory.png", float(Rules.data()["armoryExpansionCost"]), "the_throne", "Take the Throne first", "Raid item mount", "One more raid item rides on your ship."],
	]
	var walk: bool = not Js.obj(_p.get("ship_classes")).is_empty() and session.store.has_cleared(session.uid, "the_throne")
	var keys: Array = refits.map(func(r: Array) -> String: return r[0])
	if walk:
		keys.append("refit")
	var pick: String = _picked(keys, keys[0])
	for r: Array in refits:
		var open: bool = session.store.has_cleared(session.uid, r[6])
		_line(box, 150.0, r[0] == pick, Skipper.tex(r[4]), r[3], "", "Fitted" if _p.get(r[1]) == true else ("%s ⟡" % Js.thousands(r[5]) if open else ""), func() -> void: _choose(r[0]))
		if r[0] != pick:
			continue
		_picture(v, Skipper.tex(r[4]), 0.44)
		_title(v, r[3])
		Side.numbers(v, [["+1", r[8]]], 60)
		_words(v, r[9], 25)
		_field.gap(8, v)
		if _p.get(r[1]) == true:
			_words(v, "Fitted.", 28)
		elif open:
			_buy(v, r[5], 0, func() -> void: _run(r[2], [], _paid))
		else:
			_button(v, r[7], Callable(self, "_paint"), true)
			_words(v, "It costs %s ⟡." % Js.thousands(r[5]), 22)
	if not walk:
		return
	var cost: float = Campaign.refit_cost(Js.num(_p.get("ship_refits_used")))
	_line(box, 150.0, pick == "refit", Skipper.tex("class_refit.png"), "The Refit", "", "Free" if cost == 0.0 else "%s ⟡" % Js.thousands(cost), func() -> void: _choose("refit"))
	if pick != "refit":
		return
	_picture(v, Skipper.tex("class_refit.png"), 0.34)
	_title(v, "The Refit")
	_words(v, "Make every Captain's Choice again, in order. Your map stays as it is.", 25)
	_field.gap(10, v)
	_choices(v, Js.obj(_p.get("ship_classes")), 110.0)
	_field.gap(12, v)
	_button(v, "Choose again" + (" for free" if cost == 0.0 else ""), func() -> void:
		_rewalk = {}
		_picks.erase("yard")
		_paint(), Js.num(_p.get("doubloons")) < cost)
	if cost > 0.0:
		_words(v, "It costs %s ⟡, paid when you are done." % Js.thousands(cost), 22)


func _chapters() -> Array:
	return Js.list(Rules.data()["shipClasses"]["chapterOrder"]).filter(func(ch: Variant) -> bool: return Js.obj(_p.get("ship_classes")).has(ch))


static func _class(id: Variant) -> Dictionary:
	return Js.obj(Js.obj(Rules.data()["shipClasses"]["classes"]).get(id))


static func _class_tex(id: Variant) -> Texture2D:
	for k: Array in [["master_gunner", "gunner"], ["ironside", "ironside"], ["surgeon", "surgeon"], ["helmsman", "helmsman"], ["armory", "armory"], ["crew_quarters", "berth"]]:
		if str(id).begins_with(k[0]):
			return Skipper.tex(("refit_%s.png" if k[1] in ["armory", "berth"] else "class_%s.png") % k[1])
	return Skipper.tex("class_refit.png")


## The choices made, a picture for each chapter; a "?" where one is to come.
func _choices(v: Control, picks: Dictionary, px: float) -> void:
	var row: HBoxContainer = _row(v, 30)
	var order: Array = _chapters()
	for i: int in order.size():
		var one: VBoxContainer = VBoxContainer.new()
		one.add_theme_constant_override("separation", 1)
		one.custom_minimum_size = Vector2(px * 1.5, 0)
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(one)
		var c: Dictionary = _class(picks.get(order[i]))
		if c.is_empty():
			var q: Label = Side.word(one, "?", int(px * 0.62), Color(Side.ink(true), 0.55), true)
			q.custom_minimum_size = Vector2(0, px)
			q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		else:
			Side.shine(Side.picture(one, _class_tex(picks[order[i]]), px), "rare", false, false, LAMP)
		Side.word(one, str(c.get("name", "To choose")), 24, Side.ink(true), true)
		Side.word(one, "Chapter %s" % ["I", "II", "III", "IV"][mini(i, 3)], 20, Side.ink(true), true, "read")


## THE REFIT: every class pick made again, in the order they were made; what a
## chapter offers follows from the ones before it.
func _walk(box: VBoxContainer, v: VBoxContainer) -> void:
	var walk: Dictionary = _rewalk
	var order: Array = _chapters()
	var next_ch: String = ""
	var at: int = 0
	for i: int in order.size():
		if not walk.has(order[i]):
			next_ch = order[i]
			at = i
			break
	var out: Callable = func() -> void:
		_rewalk = null
		_picks["yard"] = "refit"
		_paint()
	if next_ch == "":
		var cost: float = Campaign.refit_cost(Js.num(_p.get("ship_refits_used")))
		_says(box, "Every choice is made.")
		_choices(v, walk, 170.0)
		_field.gap(24, v)
		_button(v, "Refit her for free" if cost == 0.0 else "Refit her for %s ⟡" % Js.thousands(cost), func() -> void:
			_rewalk = null
			_picks["yard"] = "refit"
			_run("refitShipClasses", [walk], Sound.horn))
	else:
		_says(box, "Chapter %s. Who are you?" % ["I", "II", "III", "IV"][mini(at, 3)] if at == 0 else "Chapter %s. What do you add?" % ["I", "II", "III", "IV"][mini(at, 3)])
		var ids: Array = Campaign.offered_classes(walk)
		var pick: Variant = _picked(ids, ids[0])
		for id: Variant in ids:
			_line(box, 130.0, id == pick, _class_tex(id), str(_class(id)["name"]), str(_class(id).get("tagline", "")), "", func() -> void: _choose(id))
		_choices(v, walk, 84.0)
		var c: Dictionary = _class(pick)
		_picture(v, _class_tex(pick), 0.28)
		_title(v, str(c["name"]))
		for b: Variant in Js.list(c.get("bullets")):
			_words(v, str((b as Dictionary)["label"]).trim_suffix(".") + ".", 24, Side.ink(true) if b["positive"] else BAD)
		_field.gap(12, v)
		_button(v, "Choose %s" % str(c["name"]), func() -> void:
			walk[next_ch] = pick
			_rewalk = walk
			_picks.erase("yard")
			Sound.plip()
			_paint())
	_field.gap(18, box)
	_button(_field.pad(0, box), "Keep what you have", out, false, true).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


# ── Her paint ─────────────────────────────────────────────────────────────────

func _look(box: VBoxContainer, v: VBoxContainer) -> void:
	var mow: bool = Hulls.tier_of(_p) >= Hulls.SKIN_TIER
	var worn: Variant = _p.get("equipped_ship_skin")
	var ids: Array = [null] + Hulls.skins_owned(_p)
	_says(box, "Paint shows on a Man-o-War." if ids.size() > 1 else "No paint yet. It comes from deep in the campaign and out of the gauntlets.")
	var pick: Variant = _picked(ids, worn if ids.has(worn) else null)
	var g: GridContainer = _shelf(box, 2)
	for id: Variant in ids:
		_thing(g, 212.0, id == pick, _ship_tex(Hulls.SKIN_TIER, id), _paint_name(id), "On your ship" if worn == id and mow else "", "", func() -> void: _choose(id))
	_picture(v, _ship_tex(Hulls.SKIN_TIER, pick), 0.6)
	_title(v, _paint_name(pick))
	_field.gap(12, v)
	if not mow:
		_words(v, "Buy a Man-o-War to wear it.", 26)
	elif worn == pick:
		_words(v, "On your ship.", 26)
	else:
		_button(v, "Paint her", func() -> void: _run("equipShipSkin", [pick], Sound.plip))


static func _paint_name(id: Variant) -> String:
	return "Plain hull" if id == null else str(Hulls.skin(str(id)).get("name", id))
