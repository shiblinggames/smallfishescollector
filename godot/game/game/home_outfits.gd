class_name HomeOutfits
extends RefCounted
## THE OUTFITTING ROOM, a page of the Homestead: every outfit for fishing
## (core/outfits.gd) and every raid setup (core/raid_setups.gd) in one list; the
## one picked on the sea with all that is in it, and one button to put it on.

const Loads: GDScript = preload("res://game/locker_loadout.gd")

var room: HomesteadRoom
## Taking one out of the list is asked twice.
var _sure: bool = false


func fill(box: VBoxContainer, v: VBoxContainer) -> void:
	var p: Dictionary = room.session.profile()
	var fits: Array = Outfits.list(p)
	var sets: Array = RaidSetups.list(p)
	var now: Dictionary = Outfits.current(p)
	var ship: Dictionary = RaidSetups.current(room.session.store, room.session.uid)
	var on: int = -1
	for i: int in fits.size():
		if on < 0 and Outfits.same(fits[i], now):
			on = i
	var sail: int = -1
	for i: int in sets.size():
		if sail < 0 and RaidSetups.same(sets[i], ship):
			sail = i
	var bare: bool = ship["crew"].is_empty() and ship["items"].is_empty()
	var keys: Array = range(fits.size()).map(func(i: int) -> String: return "f%d" % i) + (["fnew"] if on < 0 and fits.size() < Outfits.MOST else []) \
		+ range(sets.size()).map(func(i: int) -> String: return "r%d" % i) + (["rnew"] if sail < 0 and not bare and sets.size() < RaidSetups.MOST else [])
	var pick: String = str(room._picked(keys, ("f%d" % on if on >= 0 else keys[0]) if not keys.is_empty() else ""))
	room._head(box, "For fishing")
	for i: int in fits.size():
		var id: String = "f%d" % i
		room._line(box, 88.0, pick == id, _rod(fits[i]), str(fits[i]["name"]), _rod_name(fits[i]), "On now" if i == on else "", func() -> void: _choose(id))
	if keys.has("fnew"):
		room._line(box, 88.0, pick == "fnew", _rod(now), "What you have on", "Not saved yet", "Save", func() -> void: _choose("fnew"))
	room._head(box, "For raids")
	for i: int in sets.size():
		var id: String = "r%d" % i
		room._line(box, 88.0, pick == id, _first(sets[i]), str(sets[i]["name"]), "%d crew, %d items" % [Js.list(sets[i]["crew"]).size(), Js.list(sets[i]["items"]).size()], "On now" if i == sail else "", func() -> void: _choose(id))
	if keys.has("rnew"):
		room._line(box, 88.0, pick == "rnew", _first(ship), "What's on your ship", "Not saved yet", "Save", func() -> void: _choose("rnew"))
	elif sets.is_empty():
		room._says(box, "Seat a crew at the Gunwharf and you can save them here.")
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	if pick == "":
		return
	var i: int = -1 if pick.ends_with("new") else int(pick.substr(1))
	if pick.begins_with("f"):
		_fishing(v, now if i < 0 else fits[i], i, i == on, on)
	else:
		_raiding(v, ship if i < 0 else sets[i], i, i == sail)


func _choose(id: String) -> void:
	_sure = false
	room._choose(id)


static func _rod_of(o: Dictionary) -> Dictionary:
	return Rules.rod(Js.num(o.get("rod")))


static func _rod(o: Dictionary) -> Texture2D:
	return Skipper.tex("%s_thumb.png" % _rod_of(o).get("slug", ""))


static func _rod_name(o: Dictionary) -> String:
	return str(_rod_of(o).get("name", ""))


static func _first(s: Dictionary) -> Texture2D:
	return SideMenu.item_tex(str(s["items"][0])) if not Js.list(s["items"]).is_empty() else Skipper.tex("bty_blades.png")


## All of one, as pictures with a name each, on one row of one height.
func _pieces(v: VBoxContainer, each: Array) -> void:
	var row: HFlowContainer = HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("h_separation", 14)
	row.add_theme_constant_override("v_separation", 8)
	v.add_child(row)
	for o: Array in each:
		var one: VBoxContainer = VBoxContainer.new()
		one.custom_minimum_size.x = 132
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(one)
		Side.picture(one, o[0], 74.0, 120.0).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		Side.fit(Side.word(one, o[1], 21, Side.ink(true), true, "read"), 130.0, 21, 15)


func _fishing(v: VBoxContainer, o: Dictionary, i: int, worn: bool, on: int) -> void:
	var p: Dictionary = room.session.profile().duplicate()
	p.merge({ "rod_tier": o.get("rod"), "equipped_boat": o.get("boat"), "equipped_hat": o.get("hat"), "equipped_pet": o.get("pet"), "equipped_pet_bow": o.get("bow") }, true)
	Title.angler(v, Skipper.look_of(p), room.get_viewport_rect().size.y * 0.3)
	room._title(v, "What you have on" if i < 0 else str(o["name"]))
	var each: Array = [[_rod(o), _rod_name(o)]]
	for id: Variant in [o.get("special"), o.get("eye")]:
		if id != null:
			var d: Dictionary = Loads.special_def(str(id), p)
			each.append([Skipper.tex(str(d.get("image", ""))), str(d.get("name", ""))])
	var bait: Dictionary = Rules.bait(str(o.get("bait", "worm")))
	each.append([Skipper.tex(str(bait.get("imageUrl", ""))), str(bait.get("name", ""))])
	for kind: Array in [["boats", "boat"], ["hats", "hat"], ["pets", "pet"], ["pets", "bow"]]:
		var d: Dictionary = Skipper._find(kind[0], o.get(kind[1])) if o.get(kind[1]) != null else {}
		if not d.is_empty():
			each.append([HomesteadRoom._pet_tex(str(o[kind[1]])) if kind[0] == "pets" else Skipper.tex(str(d.get("restImageUrl", ""))), str(d.get("name", ""))])
	_pieces(v, each)
	room._field.gap(10, v)
	_foot(v, i, worn, "Outfit", Outfits.LONG)
	if i >= 0 and not worn and on < 0:
		room._button(v, "Save what you have on over this", func() -> void: _do("keepOutfit", [float(i), ""], "Saved!"), false, true)


func _raiding(v: VBoxContainer, s: Dictionary, i: int, worn: bool) -> void:
	var p: Dictionary = room.session.profile()
	Side.picture(v, Skipper.tex(str(North.ship_art(p.get("ship_tier"), p.get("equipped_ship_skin"))["art"]).trim_prefix("/")), room.get_viewport_rect().size.y * 0.3, room._rw)
	room._title(v, "What's on your ship" if i < 0 else str(s["name"]))
	var each: Array = []
	for w: Dictionary in Js.list(s["crew"]):
		var tex: Texture2D = null
		for c: Dictionary in Crew.live(room.session.store):
			if float(c["id"]) == float(w["id"]):
				tex = HomeRaise._face(Crew._member(c, p))
		each.append([tex, str(w["name"])])
	for id: Variant in Js.list(s["items"]):
		each.append([SideMenu.item_tex(str(id)), SideMenu.item_name(str(id))])
	_pieces(v, each)
	room._field.gap(10, v)
	_foot(v, i, worn, "Setup", RaidSetups.LONG)


## Put it on, or say that it is; its name, and out of the list. One not saved
## yet has only its name to give.
func _foot(v: VBoxContainer, i: int, worn: bool, kind: String, long: int) -> void:
	if i >= 0:
		if worn:
			room._words(v, "You have this on now.", 27, SideMenu.GOOD)
		else:
			room._button(v, "Put it on", func() -> void: _wear(kind, i))
	room._field.gap(4, v)
	var row: HBoxContainer = room._row(v, 12)
	var field: LineEdit = Side.write(long, "Give it a name")
	if i >= 0:
		field.text = str((Outfits.list(room.session.profile()) if kind == "Outfit" else RaidSetups.list(room.session.profile()))[i]["name"])
	row.add_child(field)
	var save: Callable = func() -> void: _do(("name" if i >= 0 else "keep") + kind, [float(i), field.text], "Saved!")
	field.text_submitted.connect(func(_t: String) -> void: save.call())
	room._button(row, "Rename" if i >= 0 else "Save it", save, false, i >= 0)
	if i >= 0:
		room._button(row, "Press again to remove it" if _sure else "Remove", func() -> void:
			if not _sure:
				_sure = true
				Sound.slack()
				room._paint()
				return
			room._picks.erase("outfits")
			_do("drop" + kind, [float(i)], ""), false, true)


func _do(op: String, args: Array, say: String) -> void:
	_sure = false
	var r: Variant = await room._act(op, args)
	if not is_instance_valid(room) or not room.is_inside_tree() or not (r is Dictionary) or not (r as Dictionary).has("ok"):
		return
	if op == "keepOutfit":
		room._picks["outfits"] = "f%d" % int(r["at"])
	elif op == "keepSetup":
		room._picks["outfits"] = "r%d" % RaidSetups.last_used(room.session.profile())
	if say != "":
		room._say(say, SideMenu.GOOD)
	room._paint()


func _wear(kind: String, i: int) -> void:
	_sure = false
	var r: Variant = await room._act("use" + kind, [float(i)], true)
	if not is_instance_valid(room) or not room.is_inside_tree() or not (r is Dictionary) or not (r as Dictionary).has("ok"):
		return
	var left: Array = Js.list(r.get("left"))
	if left.is_empty():
		room._say("It's all on.", SideMenu.GOOD)
	else:
		room._say(" ".join(PackedStringArray(left)))
	room._paint()
