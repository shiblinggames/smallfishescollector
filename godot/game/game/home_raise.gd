class_name HomeRaise
extends RefCounted
## THE CREW RAISES A HOUSE (Kong, 2026-12-28: "the whole homestead into like a
## group project"; core/home_works.gd), on the Homestead's Build page: what the
## house still needs as pictures with a bar, the feat, and what it gives; the
## one picked stands large with what is missing and a button to bring some. The
## house itself, half built, with every captain in their boat beside what they
## brought. Also the garden's page and the wanted list's.

const BIG: int = 62

var room: HomesteadRoom


func _db() -> CaptainStore:
	return room.session.store


func on() -> bool:
	return not HomeWorks.plan(_db()).is_empty()


func _house() -> int:
	return Homestead.tier(room._home) + 1


## Everything is there but the last press.
func ready() -> bool:
	return HomeWorks.missing(_db()) == "" and room._purse() >= HomeWorks.cost(_db())


## The house as far as it has come: 0 only a pile, 1 its frame, 2 its walls.
static func stage(share: float) -> int:
	return 2 if share >= 0.75 else (1 if share >= 0.25 else 0)


static func art(house: int, share: float) -> Texture2D:
	var st: int = stage(share)
	return Skipper.tex("goods_timber.png" if st == 0 else "sea/home-raise-%d-%d.png" % [house + 1, st])


# ── Build ─────────────────────────────────────────────────────────────────────

func fill(box: VBoxContainer, v: VBoxContainer) -> void:
	var db: CaptainStore = _db()
	var def: Dictionary = Homestead.data()["house"][_house()]
	var goods: Array = Js.obj(HomeWorks.plan(db)["goods"]).keys()
	var perks: Array = HomeWorks.perks(_house()).filter(_ours).map(func(p: Dictionary) -> String: return "perk:" + str(p["id"]))
	var pick: String = room._picked(["house", "feat", "home"] + goods + perks, "house")
	room._line(box, 118.0, pick == "house", art(_house(), HomeWorks.share(db)), str(def["name"]), "", "%d%%" % int(floor(HomeWorks.share(db) * 100.0)), func() -> void: room._choose("house"))
	room._head(box, "What it needs")
	var g: GridContainer = room._shelf(box, 2)
	for good: String in goods:
		var now: int = HomeWorks.got(db, good)
		var need: int = HomeWorks.need(db, good)
		var r: Side.Row = room._thing(g, 182.0, pick == good, tex(good), str(HomeWorks.good_def(good)["name"]), "%d of %d" % [now, need] if now < need else "All here", "", func() -> void: room._choose(good))
		_bar(r, float(now) / float(maxi(1, need)))
	var f: Dictionary = HomeWorks.feat(db)
	if not f.is_empty():
		var fr: Side.Row = room._thing(g, 182.0, pick == "feat", _feat_tex(), str(f["text"]), "Done" if f["now"] >= f["of"] else "%d of %d" % [f["now"], f["of"]], "", func() -> void: room._choose("feat"))
		_bar(fr, float(f["now"]) / float(f["of"]))
	room._head(box, "What it gives everyone" if HomeWorks.crewed(db) else "What it gives")
	for p: Dictionary in HomeWorks.perks(_house()).filter(_ours):
		var id: String = "perk:" + str(p["id"])
		var open: bool = HomeWorks.has(db, str(p["id"]))
		var pr: Side.Row = room._line(box, 92.0, pick == id, Skipper.tex(str(p["image"])), str(p["name"]), "", "Open" if open else _when(p), func() -> void: room._choose(id))
		if not open and pick != id:
			(pr.get_meta("pic") as Control).modulate.a = 0.55
	room._head(box, "Home now")
	room._line(box, 104.0, pick == "home", Skipper.tex(Homestead.built(room._home)["seaArt"]), Homestead.name_of(room._home), str(Homestead.built(room._home)["name"]), "", func() -> void: room._choose("home"))
	if pick == "house":
		_whole(v, def)
	elif pick == "feat":
		_feat(v, f)
	elif pick == "home":
		_name_it(v)
	elif pick.begins_with("perk:"):
		_perk(v, HomeWorks.perk(pick.trim_prefix("perk:")))
	else:
		_good(box, v, pick)


## What only a crew can use is not shown to a captain alone.
func _ours(p: Dictionary) -> bool:
	return p.get("crew") != true or HomeWorks.crewed(_db())


static func _when(p: Dictionary) -> String:
	return { 0.25: "At a quarter", 0.5: "At half", 0.75: "At three quarters" }.get(float(p["at"]), "When it stands")


## The picture that stands for a good: the fish of a water are one of its own.
func tex(good: String) -> Texture2D:
	var water: String = HomeWorks.water_of(good)
	if water == "":
		return Skipper.tex(str(HomeWorks.good_def(good)["image"]))
	var mine: Array = HomeWorks.fish_for(_db(), room.session.uid, good)
	if not mine.is_empty():
		return Skipper.fish_thumb(str(mine[0]["name"]))
	var best: Dictionary = {}
	for f: Dictionary in _db().save["species"]:
		if str(f["habitat"]) == water and (best.is_empty() or Js.num(f.get("sell_value")) < Js.num(best.get("sell_value"))):
			best = f
	return Skipper.fish_thumb(str(best.get("name", "")))


func _feat_tex() -> Texture2D:
	return Skipper.tex(str(Js.obj(HomeWorks.plan(_db())["feat"])["image"]))


## How far along, along the foot of a tile.
func _bar(r: Side.Row, part: float) -> void:
	var under: Control = Control.new()
	under.custom_minimum_size.y = 14
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.get_child(0).add_child(under)
	r.draw.connect(func() -> void:
		var w: float = r.size.x - 44.0
		var y: float = r.size.y - 9.0
		r.draw_line(Vector2(22, y), Vector2(22 + w, y), Color(r.ink(), 0.16), 7.0)
		if part > 0.0:
			r.draw_line(Vector2(22, y), Vector2(22 + w * clampf(part, 0.0, 1.0), y), Color(0.31, 0.58, 0.36), 7.0))


## The house as it stands, and everyone who has brought something to it.
func _whole(v: VBoxContainer, def: Dictionary) -> void:
	var db: CaptainStore = _db()
	var share: float = HomeWorks.share(db)
	room._picture(v, art(_house(), share), 0.34)
	room._title(v, str(def["name"]))
	var why: String = HomeWorks.missing(db)
	var next: Dictionary = {}
	for p: Dictionary in HomeWorks.perks(_house()).filter(_ours):
		if next.is_empty() and float(p["at"]) < 1.0 and share < float(p["at"]):
			next = p
	if why != "":
		Side.numbers(v, [["%d%%" % int(floor(share * 100.0)), "Brought"], ["%s ⟡" % Js.thousands(HomeWorks.cost(db)), "To raise it"], ["%d min" % HomeBoosts.minutes(_house()), "Boosts will last"]], 50)
		if not next.is_empty():
			room._words(v, "%s opens %s." % [next["name"], _when(next).to_lower()], 26, SideMenu.GOOD)
		elif share >= 1.0:
			room._words(v, "Everything is here. %s" % why, 26)
	else:
		room._words(v, "Everything is here.", 28, SideMenu.GOOD)
		room._buy(v, HomeWorks.cost(db), 0, _raise_it, "Raise it")
	if HomeWorks.crewed(db):
		room._field.gap(16, v)
		_crew(v)


func _raise_it() -> void:
	room._picks.erase("build")
	var r: Variant = await room._act("homesteadBuild", [], true)
	if r is Dictionary and (r as Dictionary).has("built") and room.is_inside_tree():
		room._say(("%s is up! Everyone who helped has a new bandana in their Locker." if HomeWorks.crewed(_db()) else "%s is up! There is a new bandana in your Locker.") % r["built"], SideMenu.GOOD)
		room._paint()


## Every captain in their boat, and what they brought under them.
func _crew(v: VBoxContainer) -> void:
	var by: Dictionary = Js.obj(HomeWorks.works(_db()).get("by"))
	var me: Variant = HomeWorks.view(_db()).get("me")
	var row: HBoxContainer = room._row(v, 10)
	for m: Dictionary in Js.list(HomeWorks.view(_db()).get("members")):
		var one: VBoxContainer = VBoxContainer.new()
		one.custom_minimum_size.x = 190
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(one)
		_boat(one, m, 118.0)
		Side.fit(Side.word(one, str(m.get("name", "")), 26, Side.ink(true), true), 186.0, 26, 18)
		var things: HBoxContainer = room._row(one, 8)
		var got: Dictionary = Js.obj(by.get(m.get("key")))
		for good: String in Js.obj(HomeWorks.plan(_db())["goods"]):
			if Js.num(got.get(good)) > 0.0:
				Side.picture(things, tex(good), 34.0, 40.0)
				Side.word(things, str(int(got[good])), 25, Side.ink(true), true)
		if got.is_empty():
			Side.word(things, "Nothing yet", 22, Color(Side.ink(true), 0.75), true, "read")


func _boat(parent: Control, m: Dictionary, h: float) -> void:
	var stand: Control = Control.new()
	stand.custom_minimum_size = Vector2(190, h)
	stand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(stand)
	var look: Dictionary = Js.obj(m.get("look"))
	if m.get("key") == HomeWorks.view(_db()).get("me"):
		look = Skipper.look_of(room.session.profile())
	Title.boat(stand, look if not look.is_empty() else { "color": "default" }, h * 1.35, Vector2(95, h * 0.56))


# ── One good ──────────────────────────────────────────────────────────────────

func _good(box: VBoxContainer, v: VBoxContainer, good: String) -> void:
	var db: CaptainStore = _db()
	var def: Dictionary = HomeWorks.good_def(good)
	var left: int = HomeWorks.need(db, good) - HomeWorks.got(db, good)
	var have: int = HomeWorks.mine(db, room.session.uid, good)
	var fish: Array = HomeWorks.fish_for(db, room.session.uid, good)
	var id: float = 0.0
	var show: Texture2D = tex(good)
	var name: String = str(def["name"])
	if not fish.is_empty() and left > 0:
		# Which fish to part with: the plainest is offered first.
		var ids: Array = fish.map(func(f: Dictionary) -> float: return f["fish_id"])
		id = float(room._picks["fish"]) if ids.has(room._picks.get("fish")) else ids[0]
	room._picture(v, show if id == 0.0 else _fish_tex(fish, id), 0.32)
	room._title(v, name)
	if left <= 0:
		room._words(v, "The crew has brought all of it." if HomeWorks.crewed(db) else "You have brought all of it.", 28, SideMenu.GOOD)
		return
	Side.numbers(v, [[str(left), "Still to bring"], [str(have), "You have"]], BIG)
	if have <= 0:
		room._words(v, str(def["from"]), 26)
		return
	if not fish.is_empty():
		var row: HBoxContainer = room._row(v, 10)
		for f: Dictionary in fish.slice(0, 6):
			var t: Side.Row = Side.tile(room._field, row, 128.0, 118.0, f["fish_id"] == id, Skipper.fish_thumb(str(f["name"])), "", "×%d" % f["n"])
			t.tooltip_text = str(f["name"])
			t.pressed.connect(func() -> void:
				room._picks["fish"] = f["fish_id"]
				room._paint())
			if f["fish_id"] == id:
				have = f["n"]
	room._field.gap(8, v)
	var most: int = mini(have, left)
	var b: HBoxContainer = room._row(v, 14)
	for n: int in [1, 5]:
		if n < most:
			room._button(b, "Bring %d" % n, func() -> void: _bring(good, n, id), false, true)
	room._button(b, "Bring %d" % most, func() -> void: _bring(good, most, id))
	room._words(v, "%d %s XP for each one." % [int(Js.num(def["xp"])), "Fishing" if def["skill"] == "fishing" else "Navigation"], 23)


func _fish_tex(fish: Array, id: float) -> Texture2D:
	for f: Dictionary in fish:
		if f["fish_id"] == id:
			return Skipper.fish_thumb(str(f["name"]))
	return null


func _bring(good: String, n: int, id: float) -> void:
	var r: Variant = await room._act("homesteadBring", [good, float(n), id])
	if not r is Dictionary or not (r as Dictionary).has("ok") or not room.is_inside_tree():
		return
	var say: String = "+%s %s XP" % [Js.thousands(Js.num(r["xp"])), "Fishing" if r["skill"] == "fishing" else "Navigation"]
	for p: Variant in Js.list(r.get("opened")):
		say += ". %s is open!" % str(HomeWorks.perk(str(p))["name"])
		Sound.chest(true)
	room._say(say, SideMenu.GOOD)
	room._paint()


func _feat(v: VBoxContainer, f: Dictionary) -> void:
	room._picture(v, _feat_tex(), 0.4)
	room._title(v, str(f["text"]))
	if f["now"] >= f["of"]:
		room._words(v, "Done.", 30, SideMenu.GOOD)
	else:
		Side.numbers(v, [["%d of %d" % [f["now"], f["of"]], "By any of you" if HomeWorks.crewed(_db()) else "Done so far"]], BIG)


# ── What a house gives ────────────────────────────────────────────────────────

func _perk(v: VBoxContainer, p: Dictionary) -> void:
	room._picture(v, Skipper.tex(str(p["image"])), 0.4)
	room._title(v, str(p["name"]))
	room._words(v, str(p["text"]), 28)
	room._words(v, "Open." if HomeWorks.has(_db(), str(p["id"])) else "Opens %s." % _when(p).to_lower(), 26, SideMenu.GOOD if HomeWorks.has(_db(), str(p["id"])) else Side.ink(true))


## For a house bought with coin: its gifts side by side.
func gives(v: VBoxContainer, house: int) -> void:
	if not HomeWorks.on():
		return
	var list: Array = HomeWorks.perks(house).filter(_ours)
	if list.is_empty():
		return
	room._field.gap(8, v)
	var row: HBoxContainer = room._row(v, 18)
	for p: Dictionary in list:
		var one: VBoxContainer = VBoxContainer.new()
		one.custom_minimum_size.x = 176
		one.tooltip_text = str(p["text"])
		row.add_child(one)
		Side.picture(one, Skipper.tex(str(p["image"])), 84.0, 150.0).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		Side.fit(Side.word(one, str(p["name"]), 24, Side.ink(true), true), 174.0, 24, 17)


func _name_it(v: VBoxContainer) -> void:
	room._picture(v, Skipper.tex(Homestead.built(room._home)["seaArt"]), 0.44)
	room._title(v, Homestead.name_of(room._home))
	var row: HBoxContainer = room._row(v, 12)
	var field: LineEdit = Side.write(24, "Name your island")
	field.text = str(Js.nz(room._home.get("name"), ""))
	row.add_child(field)
	field.text_submitted.connect(func(x: String) -> void: room._act("homesteadRename", [x]))
	room._button(row, "Name it", func() -> void: room._act("homesteadRename", [field.text]), false, true)


# ── The garden ────────────────────────────────────────────────────────────────

func garden(box: VBoxContainer, v: VBoxContainer) -> void:
	var p: Dictionary = HomeWorks.perk("garden")
	var days: int = HomeWorks.garden_days(_db(), room.session.uid)
	var n: int = days * int(p["n"])
	room._says(box, str(p["text"]) + (" Every captain has their own." if HomeWorks.crewed(_db()) else ""))
	for b: Array in room.session.baits():
		if b[0] == p["bait"]:
			room._field.gap(8, box)
			var r: Side.Row = room._line(box, 104.0, false, Skipper.tex(str(Rules.bait(b[0]).get("imageUrl", ""))), str(b[1]), "", "×%s" % Js.thousands(float(b[2])), func() -> void: pass)
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r.focus_mode = Control.FOCUS_NONE
	room._picture(v, Skipper.tex("home_garden.png"), 0.44)
	room._title(v, "The garden")
	if n <= 0:
		room._words(v, "Picked clean. More at sunrise.", 28)
		return
	Side.numbers(v, [[str(n), "Worms ready"]], BIG)
	room._field.gap(8, v)
	room._button(v, "Pick them", func() -> void: room._act("homesteadGarden", []))


# ── The wanted list ───────────────────────────────────────────────────────────

## What can be wanted: what the raids the crew have beaten can pay, what lies in
## the chest, and whatever is already on the wall.
func _wantable() -> Array:
	var out: Array = []
	var view: Dictionary = HomeWorks.view(_db())
	for raid: String in Js.list(view.get("cleared")) + ["corsairs_reckoning"]:
		for row: Dictionary in Js.list(Battle.raid_def(raid).get("loot")):
			if not out.has(row["id"]) and not Armory.item(str(row["id"])).is_empty():
				out.append(row["id"])
	for id: Variant in Js.obj(Js.obj(view.get("chest")).get("items")).keys():
		if not out.has(id):
			out.append(id)
	return out


func wanted(box: VBoxContainer, v: VBoxContainer) -> void:
	var mine: Array = Js.list(room.session.profile().get("wants"))
	var ids: Array = _wantable()
	for w: Variant in mine:
		var id: String = str(w).get_slice(":", 1)
		if not ids.has(id):
			ids.append(id)
	ids.sort_custom(func(a: String, b: String) -> bool:
		var pa: bool = mine.has("item:" + a)
		return pa if pa != mine.has("item:" + b) else SideMenu.item_name(a) < SideMenu.item_name(b))
	room._says(box, "Pin up to three raid items you are after. The crew sees them here and on the chest.")
	var pick: String = str(room._picked(ids, ids[0]))
	var g: GridContainer = room._shelf(box, 3)
	for id: String in ids:
		room._thing(g, 158.0, id == pick, SideMenu.item_tex(id), SideMenu.item_name(id), "Pinned" if mine.has("item:" + id) else "", SideMenu.item_shine(id), func() -> void: room._choose(id))
	room._picture(v, SideMenu.item_tex(pick), 0.26, SideMenu.item_shine(pick))
	room._title(v, SideMenu.item_name(pick))
	room._does(v, pick, 0)
	var has: bool = mine.has("item:" + pick)
	room._button(v, "Take it down" if has else "I want this", func() -> void: room._act("wantItem", ["item:" + pick]), not has and mine.size() >= HomeWorks.WANTS, has)
	room._field.gap(10, v)
	var row: HBoxContainer = room._row(v, 10)
	for m: Dictionary in Js.list(HomeWorks.view(_db()).get("members")):
		var one: VBoxContainer = VBoxContainer.new()
		one.custom_minimum_size.x = 190
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(one)
		_boat(one, m, 104.0)
		Side.fit(Side.word(one, str(m.get("name", "")), 25, Side.ink(true), true), 186.0, 25, 18)
		var theirs: Array = mine if m.get("key") == HomeWorks.view(_db()).get("me") else Js.list(m.get("wants"))
		var things: HBoxContainer = room._row(one, 6)
		things.custom_minimum_size.y = 56
		for w: Variant in theirs:
			var pic: TextureRect = Side.picture(things, SideMenu.item_tex(str(w).get_slice(":", 1)), 54.0, 58.0)
			pic.tooltip_text = SideMenu.item_name(str(w).get_slice(":", 1))
			pic.mouse_filter = Control.MOUSE_FILTER_PASS
		if theirs.is_empty():
			Side.word(things, "Nothing", 21, Color(Side.ink(true), 0.75), true, "read")
