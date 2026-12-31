class_name HomeRack
extends RefCounted
## THE FISH RACK (core/rack.gd), a page of the Homestead with the Smokehouse at
## level 2: what hangs there, then what is in the hold; the one picked large on
## the sea, with what it fetches today and, at level 3, the price it waits for.

var room: SideMenu
var _busy: bool = false


func _db() -> CaptainStore:
	return room.session.store


func fill(box: VBoxContainer, v: VBoxContainer) -> void:
	var db: CaptainStore = _db()
	var uid: String = room.session.uid
	# (A crewmate's market is the founder's: read, never rolled.)
	if room.session.remote == null:
		Market.current(db.save)
	var worth: Callable = func(a: Dictionary, b: Dictionary) -> bool: return Js.num(db.species_value(a["fish_id"])) > Js.num(db.species_value(b["fish_id"]))
	var up: Array = Rack.rows(db)
	up.sort_custom(worth)
	var held: Array = db.hold_stacks(uid)
	held.sort_custom(worth)
	var keys: Array = up.map(func(r: Dictionary) -> String: return "r%d" % int(r["fish_id"])) + held.map(func(r: Dictionary) -> String: return "h%d" % int(r["fish_id"]))
	# What was picked in one place is still picked in the other.
	var was: String = str(room._picks.get("rack", ""))
	if was != "" and not keys.has(was):
		var other: String = ("h" if was.begins_with("r") else "r") + was.substr(1)
		if keys.has(other):
			room._picks["rack"] = other
	var pick: String = str(room._picked(keys, "" if keys.is_empty() else keys[0]))
	var n: int = Rack.count(db)
	var cap: int = Rack.room(db)
	room._head(box, "On the rack, %d of %d" % [n, cap])
	for r: Dictionary in up:
		var id: String = "r%d" % int(r["fish_id"])
		var name: String = _name(r["fish_id"])
		room._line(box, 78.0, id == pick, Skipper.fish_thumb(name), name, "Waiting for %s ⟡" % Js.thousands(r["ask"]) if r["ask"] > 0.0 else "%s ⟡ each today" % Js.thousands(Rack.today(db, r["fish_id"])), "×%d" % r["n"], func() -> void: room._choose(id))
		if id == pick:
			_hung(v, r)
	if up.is_empty():
		room._says(box, "Nothing yet. Hang some fish and wait for a good price!")
	elif up.size() > 1:
		room._field.gap(8, box)
		# (Never those waiting for a price.)
		var free: Array = up.filter(func(r: Dictionary) -> bool: return r["ask"] <= 0.0)
		var all: float = 0.0
		var k: int = 0
		for r: Dictionary in free:
			all += Rack.today(db, r["fish_id"]) * float(r["n"])
			k += int(r["n"])
		if not free.is_empty():
			_foot(box, ("Sell all %d for %s ⟡" if free.size() == up.size() else "Sell the other %d for %s ⟡") % [k, Js.thousands(all)], func() -> void: _act("rackSell", []))
	room._head(box, "In your hold")
	for s: Dictionary in held:
		var id: String = "h%d" % int(s["fish_id"])
		var name: String = _name(s["fish_id"])
		room._line(box, 78.0, id == pick, Skipper.fish_thumb(name), name, "Keeping" if Rack.kept(db, uid, s["fish_id"]) else "%s ⟡ each today" % Js.thousands(Rack.today(db, s["fish_id"])), "×%d" % int(s["quantity"]), func() -> void: room._choose(id))
		if id == pick:
			_held(v, s, n >= cap)
	if held.is_empty():
		room._says(box, "No fish aboard.")
	elif Rack.loose(db, uid).size() > 1 and n < cap:
		room._field.gap(8, box)
		_foot(box, "Hang everything", func() -> void: _act("rackHang", []))
	if keys.is_empty():
		room._picture(v, Skipper.tex(str(HomeWorks.yard("smokehouse")["levels"][HomeWorks.level(db, "smokehouse") - 1]["image"])), 0.32)
		room._title(v, "The rack")
		room._words(v, "Come back with a catch and hang it here.", 26)


func _foot(box: VBoxContainer, t: String, press: Callable) -> void:
	var h: HBoxContainer = room._row(room._field.pad(0, box))
	h.alignment = BoxContainer.ALIGNMENT_BEGIN
	var b: Side.Tag = Side.Tag.new(t, false, true, true)
	b.disabled = _busy
	b.pressed.connect(press)
	h.add_child(b)


func _name(id: float) -> String:
	return str((_db().species(id) as Dictionary)["name"])


func _show(v: VBoxContainer, id: float) -> void:
	room._picture(v, Skipper.tex(Almanac._art(_name(id))), 0.32, Kit.rarity_key(Js.num((_db().species(id) as Dictionary).get("bite_rarity"))))
	room._title(v, _name(id))


func _figures(v: VBoxContainer, id: float, n: int, where: String) -> void:
	var l: Array = Rack.lately(_db(), id)
	Side.numbers(v, [["×%d" % n, where], ["%s ⟡" % Js.thousands(Rack.today(_db(), id)), "each today"], ["%s ⟡" % Js.thousands(l[1]), "the best lately"]], 46)
	room._field.gap(8, v)


func _hung(v: VBoxContainer, r: Dictionary) -> void:
	var id: float = r["fish_id"]
	_show(v, id)
	_figures(v, id, r["n"], "on the rack")
	if r["ask"] > 0.0:
		_price(v, r)
	room._button(v, "Sell %s now for %s ⟡" % ["it" if r["n"] == 1 else "them", Js.thousands(Rack.today(_db(), id) * float(r["n"]))], func() -> void: _act("rackSell", [id]))
	var h: HBoxContainer = room._row(v)
	var b: Array = Rack.bounds(_db(), id)
	if Rack.prices(_db()) and r["ask"] <= 0.0 and b[0] <= b[1]:
		room._button(h, "Name your price", func() -> void: _act("rackAsk", [id, Rack.first_ask(_db(), id)]), false, true)
	room._button(h, "Take %s back aboard" % ("it" if r["n"] == 1 else "them"), func() -> void: _act("rackTake", [id]), false, true)


## The price it waits for, a press at a time.
func _price(v: VBoxContainer, r: Dictionary) -> void:
	var id: float = r["fish_id"]
	var b: Array = Rack.bounds(_db(), id)
	var at: float = r["ask"]
	var step: float = Rack.step(_db(), id)
	var h: HBoxContainer = room._row(v)
	room._button(h, "Lower", func() -> void: _act("rackAsk", [id, maxf(b[0], at - step)]), at <= b[0], true)
	Side.word(h, "Sells at %s ⟡" % Js.thousands(at), 34, Paper.NIGHT_GOLD, true).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	room._button(h, "Higher", func() -> void: _act("rackAsk", [id, minf(b[1], at + step)]), at >= b[1], true)
	room._button(h, "No price", func() -> void: _act("rackAsk", [id, 0.0]), false, true)


func _held(v: VBoxContainer, s: Dictionary, full: bool) -> void:
	var id: float = s["fish_id"]
	var one: bool = float(s["quantity"]) == 1.0
	var kept: bool = Rack.kept(_db(), room.session.uid, id)
	_show(v, id)
	_figures(v, id, int(s["quantity"]), "aboard")
	room._button(v, "The rack is full" if full else ("Hang it up" if one else "Hang them up"), func() -> void: _act("rackHang", [id]), full)
	room._button(v, "Stop keeping them" if kept else "Keep these", func() -> void: _act("keepFish", [id]), false, true)


func _act(op: String, args: Array) -> void:
	if _busy:
		return
	_busy = true
	var r: Variant = await room.session.act(op, args)
	_busy = false
	room.session.persist()
	if not room.is_inside_tree():
		return
	if room._refused(r):
		Sound.slack()
	elif op == "rackSell":
		Sound.chest(true)
		room._say("Sold %d fish for %s ⟡" % [int(r["fishSold"]), Js.thousands(float(r["earned"]))], SideMenu.GOOD)
	elif op == "rackHang" or op == "rackTake":
		Sound.plip()
	else:
		Sound.knock()
	room._paint()
