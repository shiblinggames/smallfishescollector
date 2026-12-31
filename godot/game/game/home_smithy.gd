class_name HomeSmithy
extends RefCounted
## THE SMITHY'S PAGE (core/forge.gd, "The Smithy at home"), in the Homestead:
## every spare raid item as a picture with what it breaks into, and one button
## for the lot; the one picked large on the sea, to break down alone or to keep.
## At level 2 the Forge opens from here.

var room: SideMenu
var _busy: bool = false
## The lot asked for once already: it is gone for good, so it is asked twice.
var _sure: String = ""


func fill(box: VBoxContainer, v: VBoxContainer) -> void:
	var db: CaptainStore = room.session.store
	var p: Dictionary = room.session.profile()
	var all: Array = Forge.spares(db, room.session.uid)
	var go: Array = all.filter(func(o: Dictionary) -> bool: return not o["keep"])
	var pays: float = go.reduce(func(a: float, o: Dictionary) -> float: return a + float(o["n"]) * float(o["worth"]), 0.0)
	var many: int = go.reduce(func(a: int, o: Dictionary) -> int: return a + int(o["n"]), 0)
	if HomeWorks.level(db, "smithy") >= 2:
		if Forge.has_forge(p):
			_foot(box, "Open the Forge", _to_forge)
		else:
			room._says(box, "Your Forge opens from here once you own it. It's in the Davy Jones Gauntlet's Locker.")
		room._field.gap(8, box)
	room._head(box, "Spare raid items")
	if all.is_empty():
		room._says(box, "No spares right now. Anything you have two of shows up here.")
	var pick: String = str(room._picked(all.map(func(o: Dictionary) -> String: return o["id"]), "" if all.is_empty() else all[0]["id"]))
	if not go.is_empty():
		_foot(box, "They're gone for good. Press again" if _sure == "all" else "Break down %s for %s scrap" % ["all %d" % many if many > 1 else "it", Js.thousands(pays)], _all)
		room._field.gap(12, box)
	var g: GridContainer = room._shelf(box, 3)
	for o: Dictionary in all:
		var id: String = o["id"]
		var r: Side.Row = room._thing(g, 172.0, id == pick, SideMenu.item_tex(id), o["name"], "Keeping" if o["keep"] else "×%d spare" % o["n"], SideMenu.item_shine(id), func() -> void:
			_sure = ""
			room._choose(id))
		r.tooltip_text = SideMenu.item_tip(id, Forge.grade_of(p, id))
	for o: Dictionary in all:
		if o["id"] == pick:
			_one(v, o)
	if all.is_empty():
		room._picture(v, Skipper.tex(str(HomeWorks.yard("smithy")["levels"][HomeWorks.level(db, "smithy") - 1]["image"])), 0.4)
		Side.numbers(v, [[Js.thousands(Js.num(p.get("forge_scrap"))), "scrap"]], 46)


func _one(v: VBoxContainer, o: Dictionary) -> void:
	var p: Dictionary = room.session.profile()
	var id: String = o["id"]
	var n: int = o["n"]
	room._picture(v, SideMenu.item_tex(id), 0.32, SideMenu.item_shine(id))
	room._title(v, o["name"])
	Side.numbers(v, [["×%d" % n, "spare"], [Js.thousands(float(n) * float(o["worth"])), "scrap in %s" % ("it" if n == 1 else "them")], [Js.thousands(Js.num(p.get("forge_scrap"))), "scrap you have"]], 46)
	room._field.gap(8, v)
	room._button(v, "Press again to break %s down" % ("it" if n == 1 else "them") if _sure == id else "Break %s down" % ("it" if n == 1 else "them"), func() -> void:
		if _sure != id:
			_sure = id
			room._paint()
			return
		_act("smithyBreak", [id]))
	room._button(v, "Stop keeping %s" % ("it" if n == 1 else "them") if o["keep"] else "Keep %s" % ("it" if n == 1 else "them"), func() -> void: _act("smithyKeep", [id]), false, true)
	# What else a spare is good for, to one who can use it.
	var use: String = ""
	if Forge.has_transmute(p) and Forge.EPIC_TO_LEGENDARY.has(id):
		use = "Two of these make a %s at the Forge." % SideMenu.item_name(Forge.EPIC_TO_LEGENDARY[id])
	elif Forge.has_forge(p) and Forge.temperable(id) and Forge.grade_of(p, id) < Forge.MAX_GRADE:
		use = "A spare can also make yours stronger at the Forge."
	elif not Forge.has_forge(p):
		use = "Own the Forge and you'd get about twice the scrap."
	if use != "":
		room._words(v, use, 23)


func _foot(box: VBoxContainer, t: String, press: Callable) -> void:
	var h: HBoxContainer = room._row(room._field.pad(0, box))
	h.alignment = BoxContainer.ALIGNMENT_BEGIN
	var b: Side.Tag = Side.Tag.new(t, false, true, true)
	b.disabled = _busy
	b.pressed.connect(press)
	h.add_child(b)


func _all() -> void:
	if _sure != "all":
		_sure = "all"
		room._paint()
		return
	_act("smithyBreak", [])


func _act(op: String, args: Array) -> void:
	if _busy:
		return
	_busy = true
	_sure = ""
	var r: Variant = await room._act(op, args)
	_busy = false
	if op == "smithyBreak" and r is Dictionary and (r as Dictionary).get("ok") == true and is_instance_valid(room) and room.is_inside_tree():
		room._say("+%s scrap." % Js.thousands(Js.num(r["scrap"])), SideMenu.GOOD)
		room._paint()


## The Forge over the Homestead; closed, home is there again as it was left.
func _to_forge() -> void:
	var fb: ForgeBench = ForgeBench.new()
	fb.session = room.session
	fb.closed.connect(func() -> void:
		if is_instance_valid(room) and room.is_inside_tree():
			room.visible = true
			room._paint())
	room.get_parent().add_child(fb)
	room.visible = false
