class_name HomeHearth
extends RefCounted
## THE BOOSTS PAGE of the Homestead (core/home_boosts.gd): every boost by its
## group, for only one of a group runs at a time; the one picked stands large with
## how strong it is and what would make it stronger. While there is room for one,
## its own button sets it going. With room for more, boosts are CHOSEN into a set
## that stands under it and goes on in one press, and a set can be saved. The room
## itself is a line of the list, with what opens the next.

var room: HomesteadRoom


func _db() -> CaptainStore:
	return room.session.store


func on() -> bool:
	return not HomeBoosts.cfg().is_empty()


## The tab's dot: never tried one yet and there is fish for it, or all that the
## next room needs is here.
func dot() -> bool:
	return not HomeBoosts.tried(_db()) and not HomeBoosts.fish_for(_db(), room.session.uid).is_empty() or _can_open("raid") or _can_open("fishing")


func _can_open(side: String) -> bool:
	var s: Dictionary = HomeBoosts.next_slot(_db(), side)
	return not s.is_empty() and Homestead.tier(Homestead.of(_db())) >= int(s["house"]) \
		and (s["goods"] as Dictionary).keys().all(func(g: String) -> bool: return _left(s, g) <= _have(g))


func _left(s: Dictionary, good: String) -> int:
	return int(float(s["goods"][good]) - Js.num(s["got"].get(good)))


func _have(good: String) -> int:
	return int(Js.num(room.session.profile().get(good)))


## The boosts shown: those for a crew only to a crew; the house's own first, then
## the ones won out there.
func _shown() -> Array:
	var all: Array = HomeBoosts.kinds().keys().filter(func(k: String) -> bool: return HomeBoosts.group(k) != "crew" or HomeWorks.crewed(_db()))
	return all.filter(func(k: String) -> bool: return not HomeBoosts.won(k)) + all.filter(HomeBoosts.won)


func fill(box: VBoxContainer, v: VBoxContainer) -> void:
	var db: CaptainStore = _db()
	var uid: String = room.session.uid
	var all: Array = _shown()
	var sets: Array = HomeBoosts.sets(room.session.profile())
	var many: bool = HomeBoosts.slots(db, "raid") > 1
	var more: bool = not HomeBoosts.next_slot(db, "raid").is_empty()
	var more_f: bool = not HomeBoosts.next_slot(db, "fishing").is_empty()
	var keys: Array = all + (["slot:raid"] if more else []) + (["slot:fishing"] if more_f else []) + (range(sets.size()).map(func(i: int) -> String: return "set:%d" % i) if many else [])
	var pick: String = str(room._picked(keys, "hearth"))
	if more:
		room._head(box, "Raids and dives, room for %d" % HomeBoosts.slots(db, "raid"))
		_room_line(box, pick, "raid")
	if many:
		for i: int in sets.size():
			if i == 0:
				room._head(box, "Your sets")
			var id: String = "set:%d" % i
			room._line(box, 84.0, pick == id, _tex(sets[i][0]), _names(sets[i]), "%d boosts" % sets[i].size() if sets[i].size() > 1 else "1 boost", "Chosen" if HomeBoosts.same_set(HomeBoosts.packed(db, uid, "raid"), sets[i]) else "", func() -> void: _choose_set(id, sets[i]))
	for g: Array in [["attack", "Attack"], ["survive", "Survive"], ["crew", "With friends"], ["reward", "Rewards"], ["catch", "For fishing"], ["sail", "For sailing"]]:
		var of: Array = all.filter(func(k: String) -> bool: return HomeBoosts.group(k) == g[0])
		if of.is_empty():
			continue
		if g[0] == "catch":
			room._head(box, "Fishing and sailing, room for %d" % HomeBoosts.slots(db, "fishing"))
			if more_f:
				_room_line(box, pick, "fishing")
		room._head(box, g[1])
		for slot: String in of:
			var n: float = HomeBoosts.strength(db, uid, slot)
			var side: String = HomeBoosts.kinds()[slot]["side"]
			var mark: String = "On" if HomeBoosts.on(db, slot) > 0.0 else ("Chosen" if HomeBoosts.slots(db, side) > 1 and HomeBoosts.packed(db, uid, side).has(slot) else "")
			var r: Side.Row = room._line(box, 84.0, pick == slot, _tex(slot), str(HomeBoosts.kinds()[slot]["name"]), HomeBoosts.words(slot, n) if n > 0.0 else _wants(slot), mark, func() -> void: room._choose(slot))
			if n <= 0.0 and pick != slot:
				(r.get_meta("pic") as Control).modulate.a = 0.45
	if pick.begins_with("slot:"):
		_room_for(v, pick.trim_prefix("slot:"))
	elif pick.begins_with("set:"):
		_a_set(v, int(pick.trim_prefix("set:")))
	else:
		_one(v, pick)


## The line that opens the next room of a side.
func _room_line(box: VBoxContainer, pick: String, side: String) -> void:
	var id: String = "slot:" + side
	var house: int = int(HomeBoosts.next_slot(_db(), side)["house"])
	var early: bool = Homestead.tier(room._home) < house
	var r: Side.Row = room._line(box, 84.0, pick == id, Skipper.tex("boost_slot.png"), "Room for one more", "Needs %s" % _house_low(house) if early else "Bring what it needs", "Ready" if _can_open(side) else "", func() -> void: room._choose(id))
	if early and pick != id:
		(r.get_meta("pic") as Control).modulate.a = 0.45


static func _tex(slot: String) -> Texture2D:
	return Skipper.tex(str(HomeBoosts.kinds()[slot]["image"]))


static func _names(slots: Array) -> String:
	return ", ".join(PackedStringArray(slots.map(func(s: String) -> String: return str(HomeBoosts.kinds()[s]["name"]))))


## "the great hall"
static func _house_low(house: int) -> String:
	return Portal.house_name(house)


## What a boost still needs before it can give anything.
func _wants(slot: String) -> String:
	if HomeBoosts.won(slot):
		# (A raid not reached yet is not named.)
		var after: Variant = HomeBoosts.kinds()[slot]["from"].get("after")
		if after != null and _db().clear_count(room.session.uid, str(after)) == 0:
			return "From a raid you haven't met yet"
		return str(HomeBoosts.kinds()[slot]["where"])
	var house: int = HomeBoosts.house_for(slot)
	if Homestead.tier(room._home) < house:
		return "Needs %s" % _house_low(house)
	return str(HomeBoosts.kinds()[slot].get("none", "Buy a piece for it in the house first"))


func _one(v: VBoxContainer, slot: String) -> void:
	var db: CaptainStore = _db()
	var uid: String = room.session.uid
	var k: Dictionary = HomeBoosts.kinds()[slot]
	var side: String = k["side"]
	var n: float = HomeBoosts.strength(db, uid, slot)
	var t: int = Homestead.tier(room._home)
	room._picture(v, _tex(slot), 0.24)
	room._title(v, str(k["name"]))
	room._words(v, str(k["text"]), 26)
	if n > 0.0:
		var big: Label = Side.word(v, HomeBoosts.words(slot, n), 52, Paper.NIGHT_GOLD, true)
		if HomeBoosts.group(slot) == "crew":
			Side.more(big, "It helps everyone in your crew. Only one can run at a time.").size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		room._words(v, "for %d minutes at sea" % HomeBoosts.lasts(db), 26)
	else:
		room._words(v, _wants(slot) + (" and it's yours." if HomeBoosts.won(slot) and not _wants(slot).begins_with("From") else "."), 28)
	if n > 0.0 and HomeBoosts.won(slot) or not HomeBoosts.won(slot) and t >= HomeBoosts.house_for(slot):
		_better(v, slot, t)
	if HomeBoosts.slots(db, side) > 1:
		if n > 0.0:
			_choosing(v, slot, side)
		_the_set(v, side)
		return
	if n <= 0.0:
		return
	_one_for_all(v, slot)
	room._field.gap(6, v)
	_fish(v, 1)
	var again: bool = HomeBoosts.on(db, slot) > 0.0
	var cost: int = HomeBoosts.cost(db)
	room._button(v, "Start it over for %d fish" % cost if again else "Set it going for %d fish" % cost, func() -> void: _light(slot), HomeBoosts.fish_for(db, uid).is_empty())
	var other: Array = HomeBoosts._kept(db, side, true).filter(func(b: Dictionary) -> bool: return Js.num(b.get("until")) > HomeBoosts.now())
	if not again and not other.is_empty():
		room._words(v, "It takes the place of %s." % str(HomeBoosts.kinds()[other[0]["slot"]]["name"]).to_lower(), 23)
	# (Another one running says so in the list.)
	if again:
		_running(v, side)


## A crew boost helps everyone and there is one at a time: said on its page.
func _one_for_all(v: VBoxContainer, slot: String) -> void:
	if HomeBoosts.group(slot) != "crew":
		return
	var on: Dictionary = HomeBoosts.crewmates(_db())
	if not on.is_empty():
		room._words(v, "A friend has this one on for you already." if on["slot"] == slot else "A friend has %s on for everyone. This would take its place." % str(HomeBoosts.kinds()[on["slot"]]["name"]).to_lower(), 23, Paper.NIGHT_GOLD)


## The fish it would take, or how many it wants.
func _fish(v: VBoxContainer, of: int) -> void:
	var fish: Array = HomeBoosts.fish_for(_db(), room.session.uid, of)
	if fish.is_empty():
		room._words(v, "It takes %d fish from your hold." % (HomeBoosts.cost(_db()) * of), 25)
		return
	var row: HBoxContainer = room._row(v, 10)
	for f: Dictionary in fish.slice(0, 6):
		Side.picture(row, Skipper.fish_thumb(f["name"]), 48.0, 68.0)
		Side.word(row, "×%d" % f["n"], 25, Side.ink(true), true).size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _running(v: VBoxContainer, side: String) -> void:
	room._field.gap(6, v)
	var live: BoostRow = BoostRow.new(room.session, side)
	live.alignment = BoxContainer.ALIGNMENT_CENTER
	live.ended.connect(func(_s: String) -> void: room._again())
	v.add_child(live)


# ── A set of them ─────────────────────────────────────────────────────────────

## Into the set, or out of it; and what it would push out.
func _choosing(v: VBoxContainer, slot: String, side: String) -> void:
	_one_for_all(v, slot)
	var now: Array = HomeBoosts.packed(_db(), room.session.uid, side)
	if now.has(slot):
		room._button(v, "Leave it behind", func() -> void: _pack(side, now.filter(func(s: String) -> bool: return s != slot)), false, true)
		return
	var then: Array = HomeBoosts.fit(_db(), room.session.uid, side, now + [slot])
	var out: Array = now.filter(func(s: String) -> bool: return not then.has(s))
	room._button(v, "Bring it" if out.is_empty() else "Bring it instead of %s" % _names(out).to_lower(), func() -> void: _pack(side, then), false, true)


func _pack(side: String, slots: Array) -> void:
	await room._act("homeBoostPack", [side, slots])


## The set as it is chosen: a place for each, and the one button.
func _the_set(v: VBoxContainer, side: String) -> void:
	var db: CaptainStore = _db()
	var now: Array = HomeBoosts.packed(db, room.session.uid, side)
	var live: Array = HomeBoosts.active(db, side).map(func(b: Dictionary) -> String: return str(b["slot"]))
	room._field.gap(8, v)
	# (Running, it stands there with its time instead.)
	var going: bool = not now.is_empty() and now.all(func(s: String) -> bool: return live.has(s))
	if going:
		_running(v, side)
	var row: HBoxContainer = room._row(v, 26)
	for i: int in 0 if going else HomeBoosts.slots(db, side):
		var had: bool = i < now.size()
		Side.want(row, _tex(now[i]) if had else Skipper.tex("boost_slot.png"), "", str(HomeBoosts.kinds()[now[i]]["name"]) if had else "Room for one", had, 74.0, 120.0)
	if now.is_empty():
		return
	# Together they are weaker: said where the set is made, the rest on hover.
	var fight: int = (live if going else now).filter(func(s: String) -> bool: return HomeBoosts._fights(s, { "dive": true, "friends": true })).size()
	if fight > 1:
		Side.more(Side.word(v, "Together they run at %d%% strength" % int(round(HomeBoosts.share(fight) * 100.0)), 23, Side.ink(true), true, "read"), "Two fight boosts run at %d%% each, three at %d%%. Rewards don't count." % [int(HomeBoosts.share(2) * 100.0), int(HomeBoosts.share(3) * 100.0)]).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_fish(v, now.size())
	var cost: int = HomeBoosts.cost(db) * now.size()
	room._button(v, ("Start them over for %d fish" if going else "Set them going for %d fish") % cost if now.size() > 1 else "Set it going for %d fish" % cost, func() -> void: _light_set(side), HomeBoosts.fish_for(db, room.session.uid, now.size()).is_empty())
	if side == "raid" and now.size() > 1 and HomeBoosts.sets(room.session.profile()).size() < HomeBoosts.SETS and not HomeBoosts.sets(room.session.profile()).any(func(s: Array) -> bool: return HomeBoosts.same_set(s, now)):
		room._button(v, "Save this set", func() -> void:
			if await room._act("keepBoostSet", []) is Dictionary and room.is_inside_tree():
				room._say("Saved!", SideMenu.GOOD)
				room._paint(), false, true)


func _choose_set(id: String, slots: Array) -> void:
	room._picks[room._tab] = id
	await _pack("raid", slots)


func _a_set(v: VBoxContainer, i: int) -> void:
	var s: Array = HomeBoosts.sets(room.session.profile())[i]
	room._picture(v, _tex(s[0]), 0.24)
	room._title(v, _names(s))
	for slot: String in s:
		var n: float = HomeBoosts.strength(_db(), room.session.uid, slot)
		room._words(v, HomeBoosts.words(slot, n) if n > 0.0 else _wants(slot), 28)
	_the_set(v, "raid")
	room._button(v, "Remove this set", func() -> void:
		room._picks.erase(room._tab)
		await room._act("dropBoostSet", [float(i)]), false, true)


# ── Room for one more ─────────────────────────────────────────────────────────

func _room_for(v: VBoxContainer, side: String) -> void:
	var s: Dictionary = HomeBoosts.next_slot(_db(), side)
	room._picture(v, Skipper.tex("boost_slot.png"), 0.24)
	room._title(v, "Room for one more")
	room._words(v, "Then you can sail with %d boosts at once. They can't be the same kind, so pick a mix." % (HomeBoosts.slots(_db(), side) + 1) if side == "raid" else "Then you can bring one for fishing and one for sailing at the same time.", 26)
	room._field.gap(10, v)
	var row: HBoxContainer = room._row(v, 44)
	for g: String in s["goods"]:
		var d: Dictionary = HomeBoosts.cfg()["goods"][g]
		var one: VBoxContainer = VBoxContainer.new()
		one.custom_minimum_size.x = 250
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(one)
		Side.want(one, Skipper.tex(str(d["image"])), "%d of %d" % [int(Js.num(s["got"].get(g))), int(s["goods"][g])], str(d["name"]), true, 110.0)
		Side.word(one, str(d["from"]), 24, Side.soft(true), true, "read", true).custom_minimum_size.x = 250
		if _have(g) > 0:
			Side.word(one, "You have %d" % _have(g), 26, SideMenu.GOOD, true, "read")
	room._field.gap(10, v)
	if Homestead.tier(room._home) < int(s["house"]):
		room._words(v, "You'll need %s first." % _house_low(int(s["house"])), 28, Paper.NIGHT_GOLD)
		return
	var any: bool = (s["goods"] as Dictionary).keys().any(func(g: String) -> bool: return _have(g) > 0 and _left(s, g) > 0)
	room._button(v, "Hand over what you have", func() -> void: _open_room(side), not any)


func _open_room(side: String) -> void:
	var r: Variant = await room._act("homeBoostSlot", [side], true)
	if r is Dictionary and (r as Dictionary).get("opened") == true and room.is_inside_tree():
		room._say("You can bring %d boosts now!" % HomeBoosts.slots(_db(), side), SideMenu.GOOD)
		room._paint()


## A boost that is won: how many more times, and what it is then.
func _harder(v: VBoxContainer, slot: String) -> void:
	var left: int = HomeBoosts.more(_db(), room.session.uid, slot)
	if left <= 0:
		if (HomeBoosts.kinds()[slot]["n"] as Array).size() > 1:
			room._words(v, "It doesn't get any stronger than this.", 24, Side.soft(true))
		return
	var k: Dictionary = HomeBoosts.kinds()[slot]
	var then: float = float(k["n"][HomeBoosts.level(slot, HomeBoosts.tally(_db(), room.session.uid, slot))])
	var how: String = str(k["again"]) % left
	if left == 1:
		how = how.replace("1 more times", "once more").replace("1 more Challenge raids", "1 more Challenge raid").replace("1 more raids", "1 more raid").replace("1 depths", "1 depth").replace("1 more islands", "1 more island")
	room._words(v, "%s and it's %s." % [how, "+%d%%" % int(round(then * 100.0))], 24, Side.soft(true))


## The next piece and the next house, and what they would make of it.
func _better(v: VBoxContainer, slot: String, t: int) -> void:
	# [its picture, what it makes of it, its name]
	var say: Array = []
	var k: Dictionary = HomeBoosts.kinds()[slot]
	if HomeBoosts.won(slot):
		_harder(v, slot)
		return
	if k.has("room"):
		var at_n: int = HomeBoosts.count(_db(), room.session.uid, slot)
		if t >= HomeBoosts.house_for(slot) and at_n + 1 < (k["n"] as Array).size():
			say.append([null, HomeBoosts.figure(float(k["n"][at_n + 1])), str(k["more"])])
	elif Homestead.open_slots(room._home).has(slot):
		var opts: Array = Homestead.slot_def(slot)["options"]
		var at: int = opts.find(Homestead.in_slot(room._home, slot))
		if at + 1 < opts.size():
			say.append([Skipper.tex(opts[at + 1].get("art")), HomeBoosts.figure(HomeBoosts.of_item(opts[at + 1]["id"])), str(opts[at + 1]["name"])])
	if t + 1 < (Homestead.data()["house"] as Array).size():
		var h: Dictionary = Homestead.data()["house"][t + 1]
		say.append([Skipper.tex(h["seaArt"]), "%d min" % HomeBoosts.minutes(t + 1), str(h["name"])])
	if say.is_empty():
		return
	# Where a set is made there is more under it: a line, so its button is in sight.
	if HomeBoosts.slots(_db(), k["side"]) > 1:
		room._words(v, "Better still with %s." % " and ".join(PackedStringArray(say.map(func(o: Array) -> String: return "%s (%s)" % [str(o[2]).to_lower(), o[1]]))), 24, Side.soft(true))
		return
	room._field.gap(4, v)
	room._words(v, "Better still with", 24, Side.soft(true))
	var row: HBoxContainer = room._row(v, 44)
	for o: Array in say:
		Side.want(row, o[0], o[1], o[2], true, 72.0)


func _light(slot: String) -> void:
	var r: Variant = await room._act("homeBoost", [slot], true)
	if r is Dictionary and (r as Dictionary).has("ok") and room.is_inside_tree():
		_lit([HomeBoosts.words(slot, float(r["n"]))], float(r["total"]), [slot])


func _light_set(side: String) -> void:
	var r: Variant = await room._act("homeBoostSet", [side], true)
	if r is Dictionary and (r as Dictionary).has("ok") and room.is_inside_tree():
		_lit(r["says"], float(r["total"]), r["slots"])


func _lit(says: Array, total: float, slots: Array) -> void:
	var crew: Array = slots.filter(func(s: String) -> bool: return HomeBoosts.group(s) == "crew")
	room._say("%s for %d minutes.%s" % [", ".join(PackedStringArray(says)), int(total / 60000.0), " Your crew get the %s too." % str(HomeBoosts.kinds()[crew[0]]["name"]).to_lower() if not crew.is_empty() else ""], SideMenu.GOOD)
	room._paint()
