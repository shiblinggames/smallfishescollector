class_name ForgeBench
extends SideMenu
## THE FORGE ISLAND (Godot port, the redesigned forge; core/forge.gd). A menu
## with no panel (game/side_menu.gd; Kong, 2026-12-28).
##            One alone shows everything it can become, by threads of fire
##            (game/forge_web.gd); an empty anvil shows what is ready to forge.
##   ANVIL    no list (game/forge_anvil.gd): press two things you hold and they
##            lie on the anvil. They take to each other (what comes out, large,
##            and Forge it, which the hammer does) or they do not (remembered:
##            the picture goes faint for that pair). Two copies of a
##            transmutable epic show its legendary.
##   BOOK     every recipe found, large with its two parts and what you hold of
##            them; the hints bought with Fathoms, as the two that fuse.
##   ITEMS    each item with its copies and grade: Temper, and Salvage.
## Esc clears the anvil, then closes.

var _slots: Array = ["", ""]
## The place on the anvil the next press fills (-1: the first empty one).
var _picking: int = -1
var _outcome: Dictionary = {}
var _st: Dictionary = {}
var _work: ForgeAnvil = null
## What was just forged, still lying on the anvil ("" for nothing).
var _made: String = ""
## A last copy asked to be salvaged once already.
var _sure: String = ""


func _init() -> void:
	heading = "The Forge"
	_tab = "anvil"


func _paint() -> void:
	if _field == null or not is_inside_tree() or Motion.closing(self):
		return
	_tabs()
	var lit: bool = _tab == "anvil" and _st["forge"] == true
	_field.visible = not lit
	if not lit:
		if _work != null:
			_work.queue_free()
			_work = null
		_made = ""
		super._paint()
		return
	for c: Node in _right.get_children():
		_right.remove_child(c)
		c.queue_free()
	if _work == null:
		_work = ForgeAnvil.new(self)
		add_child(_work)
		move_child(_work, _right.get_index())
	else:
		_work.refresh()
	_top_bar()
	var v: VBoxContainer = Side.show_col(_right)
	v.offset_bottom = -ForgeAnvil.TRAY - 6.0
	_beside(v)
	_refocus = false


func _step_back() -> bool:
	if _work != null and _work.striking:
		return true
	if _tab == "anvil" and (_slots[0] != "" or _slots[1] != "" or _made != ""):
		_made = ""
		_clear()
		_paint()
		return true
	return false


func _clear() -> void:
	_slots = ["", ""]
	_outcome = {}
	_picking = -1
	_say("")


func _opened() -> void:
	_sure = ""


func _tabs() -> Array:
	_st = RulesApi.run(session.store, session.uid, "forgeState", [])
	if not _st["forge"]:
		return []
	return [["anvil", "Anvil"], ["book", "Recipe book"], ["items", "Your items"]]


func _purses() -> Array:
	return [["scrap", _st["scrap"], "%s scrap"], ["fathoms", _st["fathoms"], "%s Fathoms"]]


func _rest() -> Array:
	return { "book": [306, 270], "items": [360, 324] }.get(_tab, [])


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	if not _st["forge"]:
		_says(box, "The anvil is cold. The Forge opens in the Davy Jones Gauntlet's Locker.")
		_says(box, "Once it is lit, two raid items put on the anvil may fuse into a better one. Spare copies make an item stronger, or break down into scrap.")
		_picture(v, item_tex("dreadnought_cannon"), 0.5, "legendary")
		return
	match _tab:
		"book":
			_book(box, v)
		"items":
			_items(box, v)


func _grade(id: String) -> int:
	return int(Js.num(Js.obj(_st["grades"]).get(id)))


func _held(id: String) -> int:
	return int(Js.num(Js.obj(_st["held"]).get(id)))


## "2 held, +1".
func _count(id: String) -> String:
	return "%d held%s" % [_held(id), ", +%d" % _grade(id) if _grade(id) > 0 else ""]


## An item standing small on the sea; press: what pressing it does ({} none).
func _part(row: HBoxContainer, id: String, px: float, sub: String, press: Callable = Callable()) -> void:
	var r: VBoxContainer = VBoxContainer.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_constant_override("separation", 1)
	r.custom_minimum_size = Vector2(px * 1.35, 0)
	row.add_child(r)
	var b: Button = Button.new()
	b.flat = true
	b.custom_minimum_size = Vector2(px, px)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.tooltip_text = item_tip(id, _grade(id))
	r.add_child(b)
	var pic: TextureRect = Side.picture(b, item_tex(id), 0.0)
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Side.shine(pic, item_shine(id))
	if press.is_valid():
		CrewHall.art_hover(b, pic)
		b.pressed.connect(press)
	else:
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_PASS
	Side.fit(Side.word(r, item_name(id), 25, Side.ink(true), true), px * 1.6, 25, 17)
	if sub != "":
		Side.word(r, sub, 20, Side.ink(true), true, "read")


## A sign between two of them.
func _sign(row: HBoxContainer, t: String, px: int) -> void:
	Side.word(row, t, px, Side.ink(true), true).size_flags_vertical = Control.SIZE_SHRINK_CENTER


# ── The anvil ────────────────────────────────────────────────────────────────

## What you hold, each with what is worth saying of it in the tray:
## [{ id, sub, no (tried with the one on the anvil, and it will not) }].
func _shelved() -> Array:
	var ids: Array = (_st["held"] as Dictionary).keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return item_name(a) < item_name(b))
	var known: Dictionary = {}
	for r: Dictionary in _st["book"]:
		known[Forge.pair_key(str(r["parts"][0]["id"]), str(r["parts"][1]["id"]))] = true
	# With one on the anvil, the others say how they took to it before.
	var beside: String = ""
	if _slots[0] == "" or _slots[1] == "":
		beside = str(_slots[0]) + str(_slots[1])
	# Nothing held fits what is still to find: no need to try the rest.
	var worth: bool = beside != "" and _leads(beside).any(func(x: Dictionary) -> bool: return not x["found"] and x["have"])
	return ids.map(func(id: String) -> Dictionary:
		var key: String = Forge.pair_key(beside, id)
		if beside != "" and beside != id:
			if known.has(key):
				return { "id": id, "sub": "These two fuse", "no": false, "much": _much(id) }
			if Js.list(_st["tried"]).has(key):
				return { "id": id, "sub": "Tried, no good", "no": true, "much": _much(id) }
			return { "id": id, "sub": "Not tried yet" if worth else "Won't fuse", "no": not worth, "much": _much(id) }
		return { "id": id, "sub": _progress(id), "no": false, "much": _much(id) })


## "x2 +1": how many are held, and their grade ("" for a plain single one).
func _much(id: String) -> String:
	return " ".join(PackedStringArray((["x%d" % _held(id)] if _held(id) > 1 else []) + (["+%d" % _grade(id)] if _grade(id) > 0 else [])))


func _leads(id: String) -> Array:
	return Forge.leads(session.store, session.uid, id)


## How far an item's recipes are found: "1 of 3 found".
func _progress(id: String) -> String:
	var l: Array = _leads(id).filter(func(x: Dictionary) -> bool: return not x["two"])
	if l.is_empty():
		return "Two make a better one" if Forge.EPIC_TO_LEGENDARY.has(id) else "Nothing to fuse"
	var n: int = l.filter(func(x: Dictionary) -> bool: return x["found"]).size()
	return "All %d found" % n if n == l.size() and n > 1 else ("Found" if n == l.size() else "%d of %d found" % [n, l.size()])


## Beside the anvil: what was just made, what the two would make, or what to do.
func _beside(v: VBoxContainer) -> void:
	_work.web.show_links("", [])
	if _made != "":
		_title(v, item_name(_made))
		_does(v, _made, _grade(_made))
		_field.gap(8, v)
		_words(v, "It is yours. Mount it on your ship at the Gunwharf.", 24)
		return
	if _slots[0] != "" and _slots[1] != "" and _outcome.get("result") != null:
		_outcome_side(v)
		return
	if _slots[0] == "" and _slots[1] == "":
		_ready_now(v)
		return
	if _slots[0] != "" and _slots[1] != "":
		_over(v, "They would fuse, but only at the Abyssal Forge, from the Don's Locker." if _outcome.get("kind") == "abyssal_locked" else "These two won't fuse.", 27, BAD)
	_becomes(v, 0 if _slots[0] != "" else 1)


## How wide a lead may be, and how far the middle ones stand out, so they fan.
const LEAD_W: float = 620.0


## A line over the leads, in line with their words.
func _over(v: VBoxContainer, t: String, px: int = 27, col: Color = Side.ink(true)) -> void:
	var m: MarginContainer = MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 164)
	v.add_child(m)
	Side.word(m, t, px, col, true, "read", true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


func _lead(v: VBoxContainer, i: int, n: int, l: ForgeWeb.Lead) -> void:
	var m: MarginContainer = MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 30 + int(54.0 * sin((i + 0.5) / n * PI)))
	v.add_child(m)
	m.add_child(l)


## THE GUIDE: everything the item in place k can become, each at the end of its
## thread. What is not found is not named; it only says whether you hold what
## it needs.
func _becomes(v: VBoxContainer, k: int) -> void:
	var id: String = _slots[k]
	var all: Array = _leads(id)
	if all.is_empty():
		_words(v, "%s doesn't fuse with anything." % item_name(id), 30)
		_words(v, "Make it stronger, or break it down for scrap, under Your items.", 23)
		return
	v.add_theme_constant_override("separation", 4)
	_over(v, "%s can become" % item_name(id))
	# Found first, then what can be found now, then the rest.
	var rank: Callable = func(x: Dictionary) -> int: return (0 if x["found"] else 4) + (0 if x["have"] else 1) + (0 if x["locked"] == "" else 2)
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return rank.call(a) < rank.call(b))
	var links: Array = []
	for i: int in all.size():
		var x: Dictionary = all[i]
		var hot: bool = x["have"] and x["locked"] == ""
		var col: Color = ForgeWeb.ABYSS if int(Js.nz(Forge.recipe(x["result"]).get("tier"), 2.0)) == 3 or x["two"] else ForgeWeb.EMBER
		var told: bool = x["found"] or x["hinted"]
		var sub: String
		if x["locked"] != "":
			sub = "Needs the Abyssal %s, from the Don's Locker." % ("Forge" if x["locked"] == "abyssal" else "Accelerator")
		elif x["two"]:
			sub = "With a second one." if hot else "With a second one. You hold one."
		elif x["found"]:
			sub = ("With %s." if hot else "With %s, which you don't have.") % item_name(x["with"])
		elif x["hinted"]:
			sub = ("Your hint: try %s." if hot else "Your hint: %s, which you don't have.") % item_name(x["with"])
		else:
			sub = "Something you hold fits. Try a few." if hot else "You don't hold the other part yet."
		var w: String = x["with"]
		var go: Callable = (func() -> void: _to_anvil(id, w)) if told and hot else Callable()
		var l: ForgeWeb.Lead = ForgeWeb.Lead.new(item_tex(x["result"]) if x["found"] else null, item_shine(x["result"]) if x["found"] else "", item_name(x["result"]) if x["found"] else "Not found yet", sub, hot, col, go, LEAD_W)
		if x["found"]:
			l.tooltip_text = item_tip(x["result"], 0)
		if told:
			l.pointed.connect(func(on: bool) -> void: _work.point(w, on))
		_lead(v, i, all.size(), l)
		links.append({ "from": _work.top_of(k), "to": l.dot, "col": col if hot else ForgeWeb.COLD, "heat": 0.75 if hot else 0.12, "wait": 0.1 + 0.07 * i })
	_work.web.show_links(id, links)


## Nothing on the anvil: what could be forged this minute, pressed to lay its
## two parts there.
func _ready_now(v: VBoxContainer) -> void:
	var go: Array = []
	for e: Dictionary in Js.list(_st["book"]):
		if e["ready"]:
			go.append([str(e["result"]), str(e["parts"][0]["id"]), str(e["parts"][1]["id"])])
	if _st["transmute"]:
		for id: String in Forge.EPIC_TO_LEGENDARY:
			if _held(id) >= 2 and float(_st["scrap"]) >= Forge.TRANSMUTE_SCRAP:
				go.append([Forge.EPIC_TO_LEGENDARY[id], id, id])
	if go.is_empty():
		_words(v, "Put a raid item on the anvil to see what it can become.", 30)
		return
	v.add_theme_constant_override("separation", 4)
	_over(v, "You can forge %s now" % ("this" if go.size() == 1 else "these"))
	var n: int = mini(go.size(), 4 if go.size() <= 4 else 3)
	for i: int in n:
		var x: Array = go[i]
		# What it takes is on hover, and on the anvil once pressed.
		var of: String = "Two %ss." % item_name(x[1]) if x[1] == x[2] else "%s and %s." % [item_name(x[1]), item_name(x[2])]
		var l: ForgeWeb.Lead = ForgeWeb.Lead.new(item_tex(x[0]), item_shine(x[0]), item_name(x[0]), of if Pad.on else "", true, ForgeWeb.EMBER, func() -> void: _to_anvil(x[1], x[2]), LEAD_W)
		l.tooltip_text = of
		_lead(v, i, n, l)
	_over(v, "And %d more in the recipe book." % (go.size() - n) if go.size() > n else "Or put any item on the anvil to see what it can become.", 22, Side.soft(true))


func _take_off(k: int) -> void:
	_slots[k] = ""
	_outcome = {}
	_picking = k
	Sound.plip()
	_paint()


## An item pressed: onto the anvil, or off it (a second copy goes on beside
## the first). With both places full it takes the one filled last.
func _press(id: String) -> void:
	_say("")
	var free: int = _picking if _picking >= 0 else _slots.find("")
	if _slots.has(id) and (free < 0 or _held(id) < 2):
		_take_off(_slots.find(id))
		return
	_slots[1 if free < 0 else free] = id
	_picking = -1
	_made = ""
	_try()


func _try() -> void:
	_outcome = {}
	if _slots[0] != "" and _slots[1] != "":
		var r: Variant = await session.act("forgeTry", [_slots[0], _slots[1]])
		session.persist()
		if r is Dictionary:
			_outcome = r
			if r.has("error"):
				_say(str(r["error"]))
	_paint()
	if _work != null and _slots[0] != "" and _slots[1] != "":
		if _outcome.get("result") != null:
			_work.take()
		else:
			_work.refuse()


## They take to each other: what comes out, large.
func _outcome_side(v: VBoxContainer) -> void:
	var a: String = _slots[0]
	var b: String = _slots[1]
	var res: String = str(_outcome["result"])
	# (Told once: a repaint does not find it again.)
	var fresh: bool = _outcome.get("discovered", false)
	_outcome.erase("discovered")
	if fresh:
		_outcome["new"] = true
	var pic: TextureRect = _picture(v, item_tex(res), 0.18, item_shine(res))
	v.add_theme_constant_override("separation", 5)
	var col: Color = ForgeWeb.ABYSS if int(Js.nz(Forge.recipe(res).get("tier"), 2.0)) == 3 or _outcome.get("kind") != "recipe" else ForgeWeb.EMBER
	_work.web.show_links("%s+%s" % [a, b], [0, 1].map(func(k: int) -> Dictionary: return { "from": _work.top_of(k), "to": pic, "mid": true, "col": col, "heat": 0.8, "wait": 0.0 }))
	if fresh:
		_work.bloom(pic)
	_title(v, item_name(res))
	if _outcome.get("new", false):
		_words(v, "New recipe found!", 27, GOOD)
	_does(v, res, _grade(res))
	_field.gap(10, v)
	Side.settle(v, [116, 108])
	match str(_outcome.get("kind", "")):
		"transmute_locked":
			_words(v, "Two of these become this at the Abyssal Accelerator, from the Don's Locker.")
		"transmute":
			_button(v, "Transmute it for %d scrap" % int(Forge.TRANSMUTE_SCRAP), func() -> void: _forge("forgeTransmute", a, res), _held(a) < 2 or float(_st["scrap"]) < Forge.TRANSMUTE_SCRAP)
			_words(v, "It takes both copies." if _held(a) >= 2 else "It takes two copies. You hold one.", 21)
		_:
			var need: Dictionary = Forge.counts([a, b])
			var short: Array = need.keys().filter(func(id: String) -> bool: return _held(id) < int(need[id]))
			_button(v, "Forge it", func() -> void: _forge("forgeRaidItem", res, res), not short.is_empty())
			if not short.is_empty():
				_words(v, "You still need %s." % " and ".join(PackedStringArray(short.map(func(id: String) -> String: return item_name(id)))), 21)
				return
			var warn: Array[String] = []
			for id: String in need:
				if _held(id) == int(need[id]) and (_grade(id) > 0 or Js.list(_st["mounted"]).has(id)):
					warn.append("%s is your last%s%s." % [item_name(id), ", and its +%d goes with it" % _grade(id) if _grade(id) > 0 else "", ", and comes off your ship" if Js.list(_st["mounted"]).has(id) else ""])
			if not warn.is_empty():
				_words(v, " ".join(warn), 21, BAD)
			if not _gives_up(v, need, res) and warn.is_empty():
				_words(v, "It uses up one of each.", 21)


## WHAT FORGING THIS CLOSES OFF: a last copy spent here is gone from everything
## else it could have made. Found ones by picture, the rest by number.
func _gives_up(v: VBoxContainer, need: Dictionary, res: String) -> bool:
	var seen: Array = []
	var more: int = 0
	for id: String in need:
		if _held(id) > int(need[id]):
			continue
		for x: Dictionary in _leads(id):
			if x["result"] == res or seen.has(x["result"]):
				continue
			if x["found"]:
				seen.append(x["result"])
			else:
				more += 1
	if seen.is_empty() and more == 0:
		return false
	_words(v, "It uses up your last ones, which could also make", 21, Side.soft(true))
	var row: HBoxContainer = _row(v, 10)
	for r: String in seen:
		var p: TextureRect = Side.picture(row, item_tex(r), 46.0, 46.0)
		p.mouse_filter = Control.MOUSE_FILTER_PASS
		p.tooltip_text = item_tip(r, 0)
	if more > 0:
		Side.word(row, ("and " if not seen.is_empty() else "") + "%d you haven't found" % more, 21, Side.soft(true), true, "read").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return true


## Every base drop behind a result (forgeBaseLeaves).
func _leaves(id: String) -> Array:
	var r: Dictionary = Forge.recipe(id)
	if r.is_empty():
		return [id]
	var out: Array = []
	for c: Variant in r["components"]:
		out += _leaves(str(c))
	return out


## Forged: the rules first, then the hammer, then the new thing lies there.
func _forge(op: String, arg: String, res: String) -> void:
	if _work == null or _work.striking:
		return
	_work.striking = true
	var r: Variant = await session.act(op, [arg])
	session.persist()
	if not is_inside_tree():
		return
	if not (r is Dictionary and (r as Dictionary).get("ok") == true):
		_work.striking = false
		Sound.slack()
		_say(str((r as Dictionary).get("error", "That didn't work.")) if r is Dictionary else "That didn't work.")
		_paint()
		return
	Motion.ease_fade(_right.create_tween(), _right, "modulate:a", 0.0, 0.15)
	await _work.strike(res)
	if not is_inside_tree() or Motion.closing(self):
		return
	_clear()
	_made = res
	_paint()
	Motion.ease_fade(_right.create_tween(), _right, "modulate:a", 1.0, 0.25)


func _do(op: String, args: Array, ok: String) -> void:
	var r: Variant = await session.act(op, args)
	session.persist()
	_sure = ""
	if r is Dictionary and (r as Dictionary).get("ok") == true:
		Sound.chest(true)
		_clear()
		_say(ok, GOOD)
	else:
		Sound.slack()
		_say(str((r as Dictionary).get("error", "That didn't work.")) if r is Dictionary else "That didn't work.")
	_paint()


# ── The book ─────────────────────────────────────────────────────────────────

func _book(box: VBoxContainer, v: VBoxContainer) -> void:
	var found: Array = Js.list(_st["book"]).duplicate()
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["ready"] == true and b["ready"] != true)
	var names: Array = found.map(func(x: Dictionary) -> String: return x["result"])
	var hints: Array = Js.obj(_st["notes"]).keys().filter(func(res: String) -> bool: return not names.has(res))
	Side.along(_field.pad(0, box), "Recipes found", names.size(), int(_st["total"]))
	var keys: Array = names + hints
	var pick: String = str(_picked(keys, keys[0] if not keys.is_empty() else ""))
	if names.is_empty():
		_says(box, "Try pairs on the anvil to find the first.")
	else:
		var g: GridContainer = _shelf(box, 3)
		for e: Dictionary in found:
			var res: String = e["result"]
			var r: Side.Row = _thing(g, 172.0, res == pick, item_tex(res), item_name(res), "Ready to forge" if e["ready"] else "Parts missing", item_shine(res), func() -> void: _choose(res))
			if not e["ready"] and res != pick:
				(r.get_meta("pic") as Control).modulate.a = 0.55
	if not hints.is_empty():
		_head(box, "Hints")
		for res: String in hints:
			_hint_line(box, res, res == pick)
	if int(_st["undiscovered"]) > 0:
		_field.gap(18, box)
		var nb: Side.Tag = _button(_field.pad(0, box), "Buy a hint for %d Fathoms" % int(Forge.NOTE_COST), _buy_hint, float(_st["fathoms"]) < Forge.NOTE_COST, true)
		nb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if pick == "":
		return
	if hints.has(pick):
		var n: Dictionary = _st["notes"][pick]
		_pair_side(v, str(n["part"]), str(n["with"]))
		return
	for e: Dictionary in found:
		if e["result"] == pick:
			_recipe_side(v, e)


## A hint in the list: the two pictures that fuse.
func _hint_line(box: VBoxContainer, res: String, on: bool) -> void:
	var n: Dictionary = _st["notes"][res]
	var r: Side.Row = Side.Row.new(_field, 104.0, on)
	box.add_child(r)
	_pressing(r, on, func() -> void: _choose(res))
	var h: HBoxContainer = r.inside(10)
	Side.picture(h, item_tex(str(n["part"])), 0.0, 100.0)
	Side.word(h, "+", 40, r.ink()).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Side.picture(h, item_tex(str(n["with"])), 0.0, 100.0)
	var w: Label = Side.give(Side.word(h, "These two fuse", 26, r.ink()))
	w.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _buy_hint() -> void:
	var r: Variant = await session.act("forgeNote", [])
	session.persist()
	if r is Dictionary and (r as Dictionary).get("ok") == true:
		Sound.plip()
		_say("A new hint.", GOOD)
		for res: String in Js.obj(session.profile().get("forge_notes")):
			var n: Dictionary = session.profile()["forge_notes"][res]
			if n.get("part") == r.get("part") and n.get("with") == r.get("with"):
				_picks["book"] = res
	else:
		Sound.slack()
		_say(str((r as Dictionary).get("error", "")) if r is Dictionary else "")
	_paint()


func _pair_side(v: VBoxContainer, a: String, b: String) -> void:
	var row: HBoxContainer = _row(v, 10)
	_part(row, a, 230.0, _count(a) if _held(a) > 0 else "None held")
	_sign(row, "+", 78)
	_part(row, b, 230.0, _count(b) if _held(b) > 0 else "None held")
	_field.gap(16, v)
	var have: bool = _held(a) > 0 and _held(b) > 0
	_button(v, "Put them on the anvil", func() -> void: _to_anvil(a, b), not have)
	_words(v, "These two fuse into something new." if have else "These two fuse. You need one of each to find out into what.", 23)


func _to_anvil(a: String, b: String) -> void:
	_slots = [a, b]
	_picking = -1
	_tab = "anvil"
	_say("")
	_try()


func _recipe_side(v: VBoxContainer, e: Dictionary) -> void:
	var res: String = e["result"]
	var a: Dictionary = e["parts"][0]
	var b: Dictionary = e["parts"][1]
	_picture(v, item_tex(res), 0.3, item_shine(res))
	_title(v, item_name(res))
	_does(v, res, 0)
	_field.gap(8, v)
	var row: HBoxContainer = _row(v, 10)
	for k: int in 2:
		if k == 1:
			_sign(row, "+", 40)
		var id: String = str(e["parts"][k]["id"])
		_part(row, id, 100.0, _count(id) if _held(id) > 0 else "None held")
	var tree: Array = _leaves(res)
	if tree.size() > 2:
		_words(v, "From the ground up: %s." % ", ".join(PackedStringArray(tree.map(func(id: String) -> String: return item_name(id)))), 19)
	_field.gap(8, v)
	_button(v, "Put them on the anvil", func() -> void: _to_anvil(str(a["id"]), str(b["id"])), _held(str(a["id"])) < 1 or _held(str(b["id"])) < 1)
	if int(e["tier"]) == 3 and not _st["abyssal"]:
		_words(v, "Only the Abyssal Forge, from the Don's Locker, can fuse these.", 21)


# ── Your items ───────────────────────────────────────────────────────────────

func _items(box: VBoxContainer, v: VBoxContainer) -> void:
	var held: Dictionary = _st["held"]
	var ids: Array = held.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return int(held[a]) > int(held[b]) if int(held[a]) != int(held[b]) else item_name(a) < item_name(b))
	if ids.is_empty():
		_says(box, "You hold no raid items yet. They come out of raid crates and gauntlet chests.")
		return
	_how_to(box, "Use items and scrap to strengthen your weapons. You can also break down excess ones into scrap.")
	var pick: String = _picked(ids, ids[0])
	var g: GridContainer = _shelf(box, 3)
	for id: String in ids:
		var r: Side.Row = _thing(g, 172.0, id == pick, item_tex(id), item_name(id), _count(id) + (", mounted" if Js.list(_st["mounted"]).has(id) else ""), item_shine(id), func() -> void:
			_sure = ""
			_choose(id))
		r.tooltip_text = item_tip(id, _grade(id))
	_item_side(v, pick)


func _item_side(v: VBoxContainer, id: String) -> void:
	var g: int = _grade(id)
	var n: int = _held(id)
	var mounted: bool = Js.list(_st["mounted"]).has(id)
	var up: bool = g < Forge.MAX_GRADE and Forge.temperable(id)
	_picture(v, item_tex(id), 0.36, item_shine(id))
	_title(v, item_name(id) + ("  +%d" % g if g > 0 else ""))
	_does(v, id, g, g + 1 if up else -1)
	_field.gap(12, v)
	if up:
		var cost: float = float(Forge.TEMPER_SCRAP[g])
		_button(v, "Temper to +%d for %d scrap" % [g + 1, int(cost)], func() -> void: _do("forgeTemper", [id], "%s is +%d now." % [item_name(id), g + 1]), n < 2 or float(_st["scrap"]) < cost)
		_words(v, "It takes a spare copy. You hold %d." % n if n >= 2 else "It takes a spare copy. This is your only one.", 21)
	elif g >= Forge.MAX_GRADE:
		_words(v, "As strong as it gets.", 24)
	var worth: float = float(Forge.SALVAGE.get(str(Armory.item(id).get("rarity", "")), 0.0))
	if worth <= 0.0:
		return
	_field.gap(4, v)
	if n == 1 and mounted:
		_words(v, "Your last copy is on your ship, so it can't be broken down.", 21)
		return
	var ask: bool = n == 1 and _sure == id
	var sb: Side.Tag = _button(v, "Your only one. Press again" if ask else "Break one down for %d scrap" % int(worth), func() -> void:
		if n == 1 and _sure != id:
			_sure = id
			_paint()
			return
		_do("forgeSalvage", [id], "+%d scrap." % int(worth)), false, true)
	if ask:
		sb.grab_focus.call_deferred()
