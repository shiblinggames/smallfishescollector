class_name HomeHearth
extends RefCounted
## THE BOOSTS PAGE of the Homestead (core/home_boosts.gd): what each corner of
## the room can give, one for raiding and one for fishing at a time; the one
## picked stands large with how strong it is, how long it lasts, what would
## make it better, and the button that sets it going.

var room: HomesteadRoom


func _db() -> CaptainStore:
	return room.session.store


func on() -> bool:
	return not HomeBoosts.cfg().is_empty()


## The tab's dot: never tried one yet, and there is fish for it.
func dot() -> bool:
	return not HomeBoosts.tried(_db()) and not HomeBoosts.fish_for(_db(), room.session.uid).is_empty()


func fill(box: VBoxContainer, v: VBoxContainer) -> void:
	var db: CaptainStore = _db()
	var pick: String = str(room._picked(HomeBoosts.kinds().keys(), "hearth"))
	for side: Array in [["raid", "For raids and dives"], ["fishing", "For fishing"]]:
		room._head(box, side[1])
		for slot: String in HomeBoosts.kinds():
			var k: Dictionary = HomeBoosts.kinds()[slot]
			if k["side"] != side[0]:
				continue
			var n: float = HomeBoosts.strength(db, room.session.uid, slot)
			var live: bool = HomeBoosts.on(db, slot) > 0.0
			var r: Side.Row = room._line(box, 104.0, pick == slot, Skipper.tex(str(k["image"])), str(k["name"]), HomeBoosts.words(slot, n) if n > 0.0 else _wants(slot), "On" if live else "", func() -> void: room._choose(slot))
			if n <= 0.0 and pick != slot:
				(r.get_meta("pic") as Control).modulate.a = 0.45
	_one(v, pick)


## What a slot still needs before it can give anything.
func _wants(slot: String) -> String:
	var house: int = HomeBoosts.house_for(slot)
	if Homestead.tier(room._home) < house:
		var nm: String = str(Homestead.data()["house"][house]["name"])
		return "Needs %s" % (nm.substr(0, 1).to_lower() + nm.substr(1))
	return str(HomeBoosts.kinds()[slot].get("none", "Buy a piece for it in the house first"))


func _one(v: VBoxContainer, slot: String) -> void:
	var db: CaptainStore = _db()
	var k: Dictionary = HomeBoosts.kinds()[slot]
	var n: float = HomeBoosts.strength(db, room.session.uid, slot)
	var t: int = Homestead.tier(room._home)
	room._picture(v, Skipper.tex(str(k["image"])), 0.28)
	room._title(v, str(k["name"]))
	room._words(v, str(k["text"]), 26)
	if n > 0.0:
		Side.word(v, HomeBoosts.words(slot, n), 56, Paper.NIGHT_GOLD, true)
		room._words(v, "for %d minutes at sea" % HomeBoosts.lasts(room.session.store), 27)
	else:
		room._words(v, _wants(slot) + ".", 28)
	if t >= HomeBoosts.house_for(slot):
		_better(v, slot, t)
	if n <= 0.0:
		return
	var fish: Array = HomeBoosts.fish_for(db, room.session.uid)
	var cost: int = HomeBoosts.cost(db)
	room._field.gap(6, v)
	if fish.is_empty():
		room._words(v, "It takes %d fish from your hold." % cost, 25)
	else:
		var row: HBoxContainer = room._row(v, 10)
		for f: Dictionary in fish:
			Side.picture(row, Skipper.fish_thumb(f["name"]), 54.0, 76.0)
			Side.word(row, "×%d" % f["n"], 25, Side.ink(true), true).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var again: bool = HomeBoosts.on(db, slot) > 0.0
	room._button(v, "Start it over for %d fish" % cost if again else "Set it going for %d fish" % cost, func() -> void: _light(slot), fish.is_empty())
	var other: Array = HomeBoosts.active(db, str(k["side"]))
	if not again and not other.is_empty():
		room._words(v, "It takes the place of %s." % str(HomeBoosts.kinds()[other[0]["slot"]]["name"]).to_lower(), 23)
	# (Another one running says so in the list.)
	if again:
		room._field.gap(8, v)
		var live: BoostRow = BoostRow.new(room.session)
		live.alignment = BoxContainer.ALIGNMENT_CENTER
		live.ended.connect(func(_s: String) -> void: room._again())
		v.add_child(live)


## The next piece and the next house, and what they would make of it.
func _better(v: VBoxContainer, slot: String, t: int) -> void:
	# [its picture, what it makes of it, its name]
	var say: Array = []
	var k: Dictionary = HomeBoosts.kinds()[slot]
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
	room._field.gap(4, v)
	room._words(v, "Better still with", 24, Side.soft(true))
	var row: HBoxContainer = room._row(v, 44)
	for o: Array in say:
		Side.want(row, o[0], o[1], o[2], true, 72.0)


func _light(slot: String) -> void:
	var r: Variant = await room._act("homeBoost", [slot], true)
	if r is Dictionary and (r as Dictionary).has("ok") and room.is_inside_tree():
		room._say("%s for %d minutes%s." % [HomeBoosts.words(slot, float(r["n"])), int(float(r["total"]) / 60000.0), ", for everyone aboard" if HomeWorks.crewed(_db()) else ""], SideMenu.GOOD)
		room._paint()
