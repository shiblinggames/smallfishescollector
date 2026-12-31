class_name HomeRaise
extends RefCounted
## THE CREW RAISES A HOUSE (Kong, 2026-12-28: "the whole homestead into like a
## group project"; core/home_works.gd), on the Homestead's Build page. Two
## questions, two places (Kong, 2026-12-31: "what upgrade material requirements
## are, what the benefits are ... group things"): the field says WHAT IT NEEDS, a
## line for each with where it comes from and how much is in; the sea says WHAT
## YOU GET, every benefit by name with a line of its own. Any of the five houses
## can be looked at, and all three levels of the six buildings round it. A need
## pressed stands large with a button to bring some. Also the garden's page and
## the wanted list's.

const BIG: int = 62

var room: HomesteadRoom
## What is being built on this page: "" the house, else one of the six
## buildings round it (HomeWorks.yards).
var site: String = ""
## The house looked at (0: the next one).
var look: int = 0


func _shown() -> int:
	return look if look > 0 else mini(_house(), (Homestead.data()["house"] as Array).size() - 1)


## Is what this page shows the thing being built now?
func _live() -> bool:
	return HomeWorks.shut(_db(), site) == "" and not HomeWorks.next_level(_db(), site).is_empty() if site != "" else _shown() == _house() and not HomeWorks.plan(_db()).is_empty()


func _db() -> CaptainStore:
	return room.session.store


func on() -> bool:
	return HomeWorks.on()


## The building picked, or the house. With the Estate up there is no next
## house, so it falls to the first building that can still grow.
func _settle() -> void:
	if site == "" and look > 0:
		return
	if site != "" and Homestead.tier(room._home) >= 1 or not HomeWorks.plan(_db()).is_empty():
		return
	site = str(HomeWorks.yards()[0]["id"])
	for y: Dictionary in HomeWorks.yards():
		if not HomeWorks.next_level(_db(), y["id"]).is_empty():
			site = str(y["id"])
			return


func _go(id: String) -> void:
	# (Where it is now in the list, so that it is still there once it has opened.)
	look = 0
	var l: Side.Row = _lines.get(id) if id != "" else null
	if l != null and is_instance_valid(l) and l.is_inside_tree():
		_hold = [id, l.position.y - room._scroll.scroll_vertical, room._scroll.size.y]
	site = id
	_was = -1.0
	_since = -10000
	room._picks.erase("which")
	room._choose("house")


## Look at one of the five houses.
func _see(house: int) -> void:
	_go("")
	look = 0 if house == _house() else house
	room._paint()


func _pic() -> Texture2D:
	if site == "":
		return art(_house(), HomeWorks.share(_db(), site)) if _live() else Skipper.tex(str(Homestead.data()["house"][_shown()]["seaArt"]))
	return Skipper.tex(str(HomeWorks.yard(site)["levels"][mini(HomeWorks.level(_db(), site), 2)]["image"]))


func _house() -> int:
	return Homestead.tier(room._home) + 1


## Everything is there but the last press.
func ready() -> bool:
	if not HomeWorks.plan(_db()).is_empty() and HomeWorks.missing(_db()) == "":
		return true
	return HomeWorks.yards().any(func(y: Dictionary) -> bool:
		return not HomeWorks.next_level(_db(), y["id"]).is_empty() and HomeWorks.shut(_db(), y["id"]) == "" and HomeWorks.missing(_db(), y["id"]) == "")


## The house as far as it has come: 0 only a pile, 1 its frame, 2 its walls.
static func stage(share: float) -> int:
	return 2 if share >= 0.75 else (1 if share >= 0.25 else 0)


static func art(house: int, share: float) -> Texture2D:
	var st: int = stage(share)
	return Skipper.tex("goods_timber.png" if st == 0 else "sea/home-raise-%d-%d.png" % [house + 1, st])


## THE PICTURE NEVER MOVES (Kong, 2026-12-30): whatever is picked, and however
## much is said under it, it stands in the same place at the same size, with its
## name on the same line. The words run down from there.
const TALL: float = 146.0


func _stand(v: VBoxContainer, tex: Texture2D, name: String, shine: String = "") -> void:
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	room._picture(v, tex, TALL / room.get_viewport_rect().size.y, shine)
	room._title(v, name)
	var l: Label = v.get_child(-1)
	l.custom_minimum_size.y = 74.0
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


# ── Build ─────────────────────────────────────────────────────────────────────

func fill(box: VBoxContainer, v: VBoxContainer) -> void:
	var db: CaptainStore = _db()
	_settle()
	var goods: Array = Js.obj(HomeWorks.plan(db, site).get("goods")).keys() if _live() else []
	var feats: Array = range(HomeWorks.feat_defs(db, site).size() if _live() else 0).map(func(k: int) -> String: return "feat" if k == 0 else "feat%d" % k)
	var pick: String = room._picked(["house", "home"] + feats + goods, "house")
	var whole: bool = pick == "house"
	_lines = {}
	_open_end = null
	room._head(box, "Your house")
	var g: GridContainer = room._shelf(box, 5)
	for h: int in range(1, (Homestead.data()["house"] as Array).size()):
		var def: Dictionary = Homestead.data()["house"][h]
		var sub: String = "Yours" if h < _house() else ("%d%%" % int(floor(HomeWorks.share(db) * 100.0)) if h == _house() else "")
		var r: Side.Row = room._thing(g, 116.0, whole and site == "" and _shown() == h, Skipper.tex(str(def["seaArt"])), str(def["name"]).trim_prefix("A ").capitalize().replace("Great Hall", "Great hall"), sub, "", func() -> void: _see(h))
		if h > _house():
			(r.get_meta("pic") as Control).modulate.a = 0.5
		if h == _house():
			_lines[""] = r
	if site == "" and _shown() >= _house():
		_needs(box, pick)
	if HomeWorks.crewed(db) and _live():
		_crew(box)
	if Homestead.tier(room._home) >= 1:
		_round(box, whole, pick)
	_held(box)
	room._head(box, "Your island")
	room._line(box, 76.0, pick == "home", Skipper.tex(Homestead.built(room._home)["seaArt"]), Homestead.name_of(room._home), "", "Rename", func() -> void: room._choose("home"))
	if guide:
		_guide(v)
	elif pick == "home":
		_name_it(v)
	elif whole:
		_whole(v)
	elif pick.begins_with("feat"):
		_feat(v, maxi(0, int(pick.trim_prefix("feat"))))
	else:
		_good(box, v, pick)


## The lines of the list by what they build, and the last thing under the open one.
var _lines: Dictionary = {}
var _open_end: Control = null
## What was pressed, how far down the list it was, and how much of it shows.
var _hold: Array = []


## WHAT IT NEEDS, a line each: what, where it comes from, how much is in. One
## that is not being built yet says the same, only there is nothing to press.
func _needs(box: VBoxContainer, pick: String) -> void:
	var db: CaptainStore = _db()
	var live: bool = _live()
	var asks: Dictionary = {}
	if site == "":
		asks = HomeWorks.asks(db, _shown())
	else:
		for good: String in Js.obj(HomeWorks.plan(db, site).get("goods")):
			asks[good] = HomeWorks.need(db, good, site)
	if asks.is_empty():
		return
	if site == "":
		room._head(box, "What it needs")
	for good: String in asks:
		var d: Dictionary = HomeWorks.good_def(good)
		var right: String = _sum(good) if live else (Js.thousands(float(asks[good])) + (" ⟡" if good == "coin" else ""))
		var r: Side.Row = room._line(box, 66.0, live and pick == good, tex(good), str(d["name"]), str(d["where"]) if Pad.on else "", right, func() -> void: room._choose(good))
		_open_end = r
		if live:
			_bar(r, HomeWorks.part(db, good, site))
			_on_you(r, good, pick == good)
		else:
			_still(r)
		Side.hush(r, str(d["where"]) + ".")
	var defs: Array = HomeWorks.feat_defs(db, site) if live else (HomeWorks.asks_feats(_shown()) if site == "" else [])
	for k: int in defs.size():
		var id: String = "feat" if k == 0 else "feat%d" % k
		if not live:
			# (A captain up north they have not met yet is not given away.)
			var hid: bool = str(defs[k]["kind"]) == "raid" and not _met(str(defs[k]["raid"]))
			var r2: Side.Row = room._line(box, 66.0, false, Skipper.tex("boost_chart.png" if hid else str(defs[k]["image"])), "Get further up north" if hid else str(defs[k]["text"]), "", "", func() -> void: pass)
			_still(r2)
			_open_end = r2
			continue
		var f: Dictionary = HomeWorks.feat(db, site, k)
		var fr: Side.Row = room._line(box, 66.0, pick == id, _feat_tex(k), str(f["text"]), "", "Done" if f["now"] >= f["of"] else (str(Js.nz(f.get("not"), "Not sunk yet")) if f["of"] == 1 else "%d of %d" % [f["now"], f["of"]]), func() -> void: room._choose(id))
		_bar(fr, float(f["now"]) / float(f["of"]))
		_open_end = fr


## Only to be read.
func _still(r: Side.Row) -> void:
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.focus_mode = Control.FOCUS_NONE
	r.mouse_default_cursor_shape = Control.CURSOR_ARROW


func _met(raid: String) -> bool:
	var st: Dictionary = Campaign.statuses(Campaign.view(_db(), room.session.uid))
	return Campaign.nodes().any(func(n: Dictionary) -> bool: return n.get("raidId") == raid and st.get(n["id"], "locked") != "locked")


## How much of it this captain could put in now, in green before the figure.
func _on_you(r: Side.Row, good: String, on: bool) -> void:
	var n: int = mini(HomeWorks.left(_db(), good, site), HomeWorks.mine(_db(), room.session.uid, good))
	if n <= 0:
		return
	var hb: Node = r.get_child(0)
	var l: Label = Side.word(hb, "+" + _short(n), 23, SideMenu.GOOD if on else Color(0.16, 0.42, 0.22))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.move_child(l, hb.get_child_count() - 2)
	r.tooltip_text = "You can bring %s now." % (Js.thousands(float(n)) + (" ⟡" if good == "coin" else ""))


## The six buildings round the house, a line each: what it gives, its level (faint
## till it stands), and whether the next one can be started. The one picked opens.
func _round(box: VBoxContainer, whole: bool, pick: String) -> void:
	var db: CaptainStore = _db()
	room._head(box, "Around the house")
	for y: Dictionary in HomeWorks.yards():
		var id: String = y["id"]
		var lv: int = HomeWorks.level(db, id)
		var share: float = HomeWorks.share(db, id)
		var next: Dictionary = HomeWorks.next_level(db, id)
		var gives: String = str(next["gives"] if not next.is_empty() else y["levels"][lv - 1]["gives"])
		var can: String = "Can build" if lv <= 0 else "Can improve"
		if next.is_empty():
			can = "Finished"
		elif HomeWorks.shut(db, id) != "":
			can = "Needs the " + ["cottage", "longhouse", "great hall"][mini(lv, 2)]
		elif share > 0.0:
			can = "%d%%" % int(floor(share * 100.0))
		var r: Side.Row = room._line(box, 88.0, whole and site == id, Skipper.tex(str(y["levels"][maxi(0, lv - 1)]["image"])), str(y["name"]).trim_prefix("The "), gives if lv <= 0 else "Level %d. %s" % [lv, gives], can, func() -> void: _go(id))
		_lines[id] = r
		if lv <= 0:
			(r.get_meta("pic") as Control).modulate.a = 0.4
		if site == id:
			_needs(box, pick)
			room._field.gap(12, box)


## The line pressed stays under the pointer while another one closes over it,
## and moves up only as far as it takes to show all it needs.
func _held(box: VBoxContainer) -> void:
	if _hold.is_empty():
		return
	var line: Control = _lines.get(_hold[0])
	if _hold[0] == "":
		room._keep[room._drawn] = 0
		line = null
	if line != null:
		var at: float = _down(box, line)
		var y: float = float(_hold[1])
		if _open_end != null:
			y = minf(y, float(_hold[2]) - (_down(box, _open_end) + _open_end.get_combined_minimum_size().y - at) - 8.0)
		room._keep[room._drawn] = int(maxf(0.0, at - maxf(0.0, y)))
	_hold = []


## How far down the list this stands, before it has been laid out.
static func _down(box: VBoxContainer, of: Control) -> float:
	var y: float = 0.0
	for c: Node in box.get_children():
		if c == of:
			break
		y += (c as Control).get_combined_minimum_size().y + box.get_theme_constant("separation")
	return y


## "The cottage", as it is spoken of while it goes up.
func _built_name() -> String:
	return _name_of(site)


func _name_of(id: String) -> String:
	if id != "":
		return str(HomeWorks.yard(id)["name"])
	var n: String = str(Homestead.data()["house"][_shown()]["name"])
	return "The " + n.trim_prefix("A ") if n.begins_with("A ") else n


## "14 of 24", or how a crewmate's work is going.
func _sum(good: String) -> String:
	var db: CaptainStore = _db()
	var now: int = HomeWorks.got(db, good, site)
	var need: int = HomeWorks.need(db, good, site)
	if now >= need:
		return "All here"
	if good == "coin":
		return "%s of %s ⟡" % [_short(now), _short(need)]
	if good.begins_with("hand:") and HomeWorks.left(db, good, site) <= 0:
		return "Working"
	return "%d of %d" % [now, need]


static func _short(n: int) -> String:
	if n >= 1000000:
		return ("%.1fm" % (n / 1000000.0)).replace(".0m", "m")
	return "%dk" % (n / 1000) if n >= 1000 else str(n)


# ── The first visit ───────────────────────────────────────────────────────────

## Open while a captain's first look at home is up (Kong, 2026-12-29: "a very
## high level guide on it when they first interact"): one page, three pictures.
var guide: bool = false
## Where the bar stood when it was last drawn, so a load is seen to go in.
var _was: float = -1.0
var _from: float = -1.0
var _since: int = -10000


## Where the bar starts from now: the page is drawn again while it climbs, and
## it goes on from there.
func _start(share: float) -> float:
	if _was < 0.0:
		_was = share
	if not is_equal_approx(_was, share):
		_from = _was
		_was = share
		_since = Time.get_ticks_msec()
	var k: float = clampf(float(Time.get_ticks_msec() - _since) / 1000.0, 0.0, 1.0)
	return share if k >= 1.0 else lerpf(_from, share, 1.0 - pow(1.0 - k, 3.0))


func _guide(v: VBoxContainer) -> void:
	room._title(v, "Make this place yours")
	room._field.gap(10, v)
	var row: HBoxContainer = room._row(v, 34)
	var w: float = minf(292.0, (_wide() - 68.0) / 3.0)
	var ours: bool = HomeWorks.crewed(_db())
	for o: Array in [
		["goods_timber.png", "Bring things here", "Fish, timber, iron, doubloons. A little at a time is fine." if not ours else "Fish, timber, iron, doubloons. Everyone aboard can chip in."],
		["sea/home-raise-2-2.png", "Watch it go up", "Everything you drop off fills the bar, and the house goes up on your island."],
		["home_garden.png", "Finish it, get the lot", "Everything a house gives is yours the moment it's done."],
	]:
		var one: VBoxContainer = VBoxContainer.new()
		one.custom_minimum_size.x = w
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		one.add_theme_constant_override("separation", 8)
		row.add_child(one)
		Side.picture(one, Skipper.tex(o[0]), 190.0, w - 24.0).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		Side.fit(Side.word(one, o[1], 34, Side.ink(true), true), w - 2.0, 34, 24)
		var l: Label = Side.word(one, o[2], 24, Side.ink(true), true, "read", true)
		l.custom_minimum_size.x = w - 2.0
	room._field.gap(20, v)
	room._button(v, "Let's build", func() -> void:
		guide = false
		room._choose("house"))


## What only a crew can use is not shown to a captain alone.
func _ours(p: Dictionary) -> bool:
	return p.get("crew") != true or HomeWorks.crewed(_db())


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
		if str(f["habitat"]) == water and (not good.begins_with("rare:") or int(Js.num(f.get("bite_rarity"))) >= 5) and (best.is_empty() or Js.num(f.get("sell_value")) < Js.num(best.get("sell_value"))):
			best = f
	return Skipper.fish_thumb(str(best.get("name", "")))


func _feat_tex(k: int) -> Texture2D:
	return Skipper.tex(str(HomeWorks.feat_defs(_db(), site)[k]["image"]))


## How far along, along the foot of a line.
func _bar(r: Side.Row, part: float) -> void:
	r.draw.connect(func() -> void:
		var w: float = r.size.x - 44.0
		var y: float = r.size.y - 3.0
		r.draw_line(Vector2(22, y), Vector2(22 + w, y), Color(r.ink(), 0.14), 4.0)
		if part > 0.0:
			r.draw_line(Vector2(22, y), Vector2(22 + w * clampf(part, 0.0, 1.0), y), Color(0.31, 0.58, 0.36), 4.0))


## The sea beside the field, for what is laid across it.
func _wide() -> float:
	return room.get_viewport_rect().size.x - room.wide - Side.Field.WANDER - 70.0


## The one bar: how far what is being built has come. named: with its name over
## it, under a single good.
func _bar_of(v: VBoxContainer, named: bool = false) -> void:
	var share: float = HomeWorks.share(_db(), site)
	v.add_child(HomeBar.new(share, _start(share), _built_name() if named else ""))


## The house or building as it stands: how far it has come, the one button, and
## everything it gives.
func _whole(v: VBoxContainer) -> void:
	var db: CaptainStore = _db()
	var share: float = HomeWorks.share(db, site)
	_stand(v, _pic(), _built_name())
	if not _live():
		_not_now(v)
		_gives(v)
		return
	var why: String = HomeWorks.missing(db, site)
	if why == "":
		room._words(v, "Everything is here.", 27, SideMenu.GOOD)
	elif Js.obj(HomeWorks.plan(db, site)["goods"]).keys().all(func(g: String) -> bool: return HomeWorks.left(db, g, site) <= 0):
		room._words(v, why, 27)
	else:
		room._words(v, ("%d%% built" if site == "" else "Level " + str(HomeWorks.level(db, site) + 1) + ", %d%% built") % int(floor(share * 100.0)), 27, Paper.NIGHT_GOLD)
	_bar_of(v)
	if why == "":
		room._button(v, "Raise it", _raise_it)
	else:
		_drop_off(v)
	_gives(v)


## Where one that is not being built now stands.
func _not_now(v: VBoxContainer) -> void:
	if site == "":
		if _shown() < _house():
			room._words(v, "You live here now." if _shown() == _house() - 1 else "Built, and all of it is yours.", 27, SideMenu.GOOD)
		else:
			room._words(v, "First comes %s." % Portal.house_name(_shown() - 1), 27, Paper.NIGHT_GOLD)
	elif HomeWorks.next_level(_db(), site).is_empty():
		room._words(v, "Finished. It doesn't get any grander than this!", 27, SideMenu.GOOD)
	else:
		room._words(v, HomeWorks.shut(_db(), site), 27, Paper.NIGHT_GOLD)


## WHAT YOU GET, every one of them said: a house's benefits two by two, a
## building's three levels one under another.
func _gives(v: VBoxContainer) -> void:
	# [picture, name, what it does, is it yours]
	var each: Array = []
	if site == "":
		for p: Dictionary in HomeWorks.perks(_shown()).filter(_ours):
			each.append([str(p["image"]), str(p["name"]), str(p["text"]), HomeWorks.has(_db(), str(p["id"]))])
		# (The Castle's own line about its boosts says it.)
		if not HomeWorks.perks(_shown()).any(func(p: Dictionary) -> bool: return p["id"] == "boosts"):
			each.append(["boost_stew.png", "Boosts last %d minutes" % HomeBoosts.minutes(_shown()), "Room for %d furniture pieces." % int(Homestead.data()["slots"][_shown()]), _shown() < _house()])
		var rooms: Array = HomeBoosts.cfg()["slots"]["raid"]
		for k: int in rooms.size():
			if int(Js.num(rooms[k].get("house"))) == _shown() and k > 0:
				each.append(["boost_slot.png", "Room for %d raid boosts" % (k + 1), "Bring what it needs on the Boosts page.", HomeBoosts.slots(_db(), "raid") > k])
		rooms = HomeBoosts.cfg()["slots"]["fishing"]
		for k: int in range(1, rooms.size()):
			if int(rooms[k]["house"]) == _shown():
				each.append(["boost_slot.png", "Room for a sailing boost beside a fishing one", "Bring what it needs on the Boosts page.", HomeBoosts.slots(_db(), "fishing") > k])
	else:
		var lv: int = HomeWorks.level(_db(), site)
		var all: Array = HomeWorks.yard(site)["levels"]
		for k: int in all.size():
			each.append([str(all[k]["image"]), "Level %d: %s" % [k + 1, all[k]["gives"]], str(all[k]["text"]), k < lv])
	room._field.gap(6, v)
	# What each one does is on its hover (Kong, 2026-12-31: "clogging everything
	# with words").
	var head: Label = Side.word(v, "What you get" if not each.all(func(o: Array) -> bool: return o[3]) else "What it gives you", 30, Side.ink(true), true)
	if not Pad.on:
		Side.more(head, "Point at any of these to see what it does.")
	var cols: int = 2 if site == "" else 1
	var g: GridContainer = GridContainer.new()
	g.columns = cols
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 6 if Pad.on else 14)
	v.add_child(g)
	var w: float = floorf((minf(_wide(), 900.0) - 26.0 * (cols - 1)) / cols)
	for o: Array in each:
		var row: HBoxContainer = HBoxContainer.new()
		row.custom_minimum_size.x = w if cols > 1 else minf(w, 640.0)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 12)
		g.add_child(row)
		var pic: TextureRect = Side.picture(row, Skipper.tex(o[0]), 56.0, 64.0)
		pic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if Pad.on else Control.SIZE_SHRINK_CENTER
		var t: VBoxContainer = VBoxContainer.new()
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.add_theme_constant_override("separation", -2)
		row.add_child(t)
		t.alignment = BoxContainer.ALIGNMENT_CENTER
		Side.fit(Side.word(t, o[1], 25, SideMenu.GOOD if o[3] else Paper.NIGHT_GOLD, true), row.custom_minimum_size.x - 78.0, 25, 20).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var does: String = Side.hush(row, o[2])
		if does != "":
			Side.word(t, does, 21, Side.ink(true), true, "read", true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


## The plain goods go in at one press: timber, iron, and the common and uncommon
## fish. Whatever is hard to come by is picked by hand, and so are doubloons.
func _drop_off(v: VBoxContainer) -> void:
	var db: CaptainStore = _db()
	var say: PackedStringArray = []
	var give: Array = []
	for good: String in Js.obj(HomeWorks.plan(db, site)["goods"]):
		var left: int = HomeWorks.left(db, good, site)
		if good in ["timber", "iron"]:
			var n: int = mini(left, HomeWorks.mine(db, room.session.uid, good))
			if n > 0:
				say.append("%d %s" % [n, good])
				give.append([good, n, null])
		elif good.begins_with("fish:"):
			var all: int = 0
			for f: Dictionary in HomeWorks.fish_for(db, room.session.uid, good):
				var k: int = mini(int(f["n"]), left - all)
				if int(f["rarity"]) <= 2 and k > 0 and not Rack.kept(db, room.session.uid, f["fish_id"]):
					give.append([good, k, f["fish_id"]])
					all += k
			if all > 0:
				say.append("%d fish" % all)
	if give.is_empty():
		return
	var what: String = " and ".join(say) if say.size() < 3 else ", ".join(say.slice(0, -1)) + " and " + say[-1]
	room._button(v, "Drop off " + what, func() -> void: _bring_all(give, what))


## Several loads as one: one line says what went in and what it paid.
func _bring_all(give: Array, what: String) -> void:
	var into: String = site
	var xp: Dictionary = {}
	for o: Array in give:
		var r: Variant = await room._act("homesteadBring", [o[0], float(o[1]), o[2], into])
		if not r is Dictionary or not (r as Dictionary).has("ok") or not room.is_inside_tree():
			return
		var k: String = "Fishing" if r["skill"] == "fishing" else "Navigation"
		xp[k] = Js.num(xp.get(k)) + Js.num(r["xp"])
	var say: String = what + " in"
	for k: String in xp:
		if xp[k] > 0.0:
			say += ". +%s %s XP" % [Js.thousands(xp[k]), k]
	_said(say)


func _raise_it() -> void:
	room._picks.erase("build")
	_was = -1.0
	if site != "":
		var up: Variant = await room._act("homesteadRaise", [site], true)
		if up is Dictionary and (up as Dictionary).has("built") and room.is_inside_tree():
			room._say("%s is at level %d! %s" % [up["built"], int(up["level"]), HomeWorks.yard(site)["levels"][int(up["level"]) - 1]["text"]], SideMenu.GOOD)
			room._paint()
		return
	var r: Variant = await room._act("homesteadBuild", [], true)
	if r is Dictionary and (r as Dictionary).has("built") and room.is_inside_tree():
		# (The Castle has no bandana of its own.)
		var line: String = "%s is up, and everything it gives is yours!"
		if Homestead.tier(room._home) < 5:
			line = "%s is up, and everything it gives is yours! Everyone who helped has a new bandana in their Locker." if HomeWorks.crewed(_db()) else "%s is up, and everything it gives is yours! There's a new bandana in your Locker too."
		room._say(line % r["built"], SideMenu.GOOD)
		room._paint()


## Everyone aboard, and how much of it is theirs.
func _crew(box: VBoxContainer) -> void:
	var by: Dictionary = Js.obj(HomeWorks.works(_db(), site).get("by"))
	room._head(box, "Who's helped")
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	room._field.pad(0, box).add_child(row)
	for m: Dictionary in Js.list(HomeWorks.view(_db()).get("members")):
		var one: VBoxContainer = VBoxContainer.new()
		one.custom_minimum_size.x = 142
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(one)
		_boat(one, m, 58.0)
		var part: float = 0.0
		var got: Dictionary = Js.obj(by.get(m.get("key")))
		var goods: Dictionary = Js.obj(HomeWorks.plan(_db(), site)["goods"])
		for good: String in goods:
			part += Js.num(got.get(good)) / float(maxi(1, HomeWorks.need(_db(), good, site))) / float(goods.size())
		for l: Label in [Side.fit(Side.word(one, str(m.get("name", "")), 24, Side.ink(false)), 138.0, 24, 16),
				Side.word(one, "Nothing yet" if got.is_empty() else "Brought %d%%" % maxi(1, int(round(part * 100.0))), 21, Side.soft(false), false, "read")]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _boat(parent: Control, m: Dictionary, h: float) -> void:
	var stand: Control = Control.new()
	stand.custom_minimum_size = Vector2(142, h)
	stand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(stand)
	var look: Dictionary = Js.obj(m.get("look"))
	if m.get("key") == HomeWorks.view(_db()).get("me"):
		look = Skipper.look_of(room.session.profile())
	Title.boat(stand, look if not look.is_empty() else { "color": "default" }, h * 1.35, Vector2(71, h * 0.56))


# ── One good ──────────────────────────────────────────────────────────────────

func _good(_box: VBoxContainer, v: VBoxContainer, good: String) -> void:
	var db: CaptainStore = _db()
	var uid: String = room.session.uid
	var def: Dictionary = HomeWorks.good_def(good)
	var left: int = HomeWorks.left(db, good, site)
	var have: int = HomeWorks.mine(db, uid, good)
	var have_all: int = have
	# Which one to part with, the plainest offered first: [id, name, picture, how many, a line under it].
	var each: Array = []
	if left > 0:
		if HomeWorks.water_of(good) != "":
			for f: Dictionary in HomeWorks.fish_for(db, uid, good):
				each.append([f["fish_id"], f["name"], Skipper.fish_thumb(str(f["name"])), f["n"], "×%d" % f["n"]])
		elif good == "scrap":
			# (Scrap already made first, then what could be broken down for more.)
			var made: int = int(Js.num(room.session.profile().get("forge_scrap")))
			if made > 0:
				each.append(["", "Scrap", tex(good), made, "%d made" % made])
			for o: Dictionary in HomeWorks.spare_items(db, uid):
				each.append([o["id"], o["name"], SideMenu.item_tex(o["id"]), int(o["worth"]), "%d scrap" % int(o["worth"])])
		elif good.begins_with("hand:"):
			for c: Dictionary in HomeWorks.free_hands(db, uid, good):
				var m: Dictionary = Crew._member(c, room.session.profile())
				each.append([float(c["id"]), m["name"], _face(m), 1, "Lv %d" % Crew.level(Js.num(c.get("xp")))])
	var on: Array = []
	for o: Array in each:
		if o[0] == room._picks.get("which"):
			on = o
	if on.is_empty() and not each.is_empty():
		on = each[0]
	_stand(v, tex(good) if on.is_empty() else on[2], str(def["name"]))
	_working(v, good)
	if left <= 0:
		if HomeWorks.got(db, good, site) >= HomeWorks.need(db, good, site):
			room._words(v, "All here.", 28, SideMenu.GOOD)
		_foot(v)
		return
	var unit: String = " ⟡" if good == "coin" else ""
	Side.numbers(v, [[Js.thousands(float(left)) + unit, "Still to bring"], [Js.thousands(float(have)) + unit, "Free to help" if good.begins_with("hand:") else ("You could make" if good == "scrap" else "You have")]], 46)
	if have <= 0:
		room._words(v, str(def["from"]), 26)
		_foot(v)
		return
	if not each.is_empty():
		var row: HBoxContainer = room._row(v, 10)
		for o: Array in each.slice(0, int((_wide() + 10.0) / 138.0)):
			var t: Side.Row = Side.tile(room._field, row, 128.0, 104.0, o[0] == on[0], o[2], "", o[4])
			t.tooltip_text = str(o[1])
			for l: Node in t.find_children("*", "Label", true, false):
				(l as Label).add_theme_color_override("font_color", Side.ink(true))
			t.pressed.connect(func() -> void:
				room._picks["which"] = o[0]
				room._paint())
		have = int(on[3])
	room._field.gap(6, v)
	var most: int = mini(have, left)
	var b: HBoxContainer = room._row(v, 14)
	var which: Variant = null if on.is_empty() else on[0]
	if good == "coin":
		for part: float in [0.05, 0.25]:
			var n: int = maxi(100, int(HomeWorks.need(db, good, site) * part) / 100 * 100)
			if n < most:
				room._button(b, "Put in %s ⟡" % Js.thousands(float(n)), func() -> void: _bring(good, n, null), false, true)
		room._button(b, "Put in %s ⟡" % Js.thousands(float(most)), func() -> void: _bring(good, most, null))
	elif good.begins_with("hand:"):
		room._button(b, "Put %s to work" % on[1], func() -> void: _bring(good, 1, which))
		room._words(v, "They'll be busy for %s, then they're free again." % HomeWorks.wait(Js.num(def["days"]) * SeaClock.CYCLE_MS), 24)
	elif good == "scrap" and which != "":
		room._button(b, "Break down the %s" % str(on[1]).trim_prefix("The "), func() -> void: _bring(good, most, which))
		room._words(v, ("It's gone for good, so only spares are shown." if have <= left else "It's gone for good. You keep the other %d scrap." % (have - left)) if Forge.has_forge(room.session.profile()) else "It's gone for good. Own the Forge and you'd get about twice the scrap.", 24)
	else:
		for n: int in [1, 5]:
			if n < most:
				room._button(b, "Bring %d" % n, func() -> void: _bring(good, n, null if good == "scrap" else which), false, true)
		room._button(b, "Bring %d" % most, func() -> void: _bring(good, most, null if good == "scrap" else which))
	if Js.num(def["xp"]) > 0.0:
		var pays: String = "%s %s XP for each one." % [Js.thousands(Js.num(def["xp"])), "Fishing" if def["skill"] == "fishing" else "Navigation"]
		# Where more comes from, while there isn't enough on you (on the one line:
		# another would make the picture give way).
		if have_all < left:
			pays += " " + str(def["from"])
		room._words(v, pays, 23)
	_foot(v)


## The house's bar again, under a single good: what the load does to it.
func _foot(v: VBoxContainer) -> void:
	room._field.gap(14, v)
	_bar_of(v, true)


static func _face(m: Dictionary) -> Texture2D:
	var f: String = str(m.get("filename", ""))
	return Skipper.tex("card_thumbs/%s.png" % f.get_basename()) if f != "" else null


## The crew at work on the house now, and how long they have left.
func _working(v: VBoxContainer, good: String) -> void:
	for w: Dictionary in HomeWorks.hands(_db(), good, site):
		var ms: float = Js.num(w["until"]) - Clock.now_ms()
		if ms > 0.0:
			var row: HBoxContainer = room._row(v, 10)
			Side.picture(row, _face(Crew._member({ "id": 0.0, "card_id": w["card"], "nickname": null, "rarity": 1.0, "power": 0.0, "dodge": 0.0, "fortune": 0.0 })), 54.0, 60.0)
			Side.word(row, "%s is working. Done in %s." % [w["name"], HomeWorks.wait(ms)], 26, Side.ink(true), true).size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _bring(good: String, n: int, which: Variant) -> void:
	var name: String = str(HomeWorks.good_def(good)["name"])
	var r: Variant = await room._act("homesteadBring", [good, float(n), which, site])
	if not r is Dictionary or not (r as Dictionary).has("ok") or not room.is_inside_tree():
		return
	var say: String = "%s ⟡ in" % Js.thousands(float(n)) if good == "coin" else ("They're on it" if good.begins_with("hand:") else "%d %s in" % [n, name.to_lower() if HomeWorks.water_of(good) == "" else name])
	if Js.num(r["xp"]) > 0.0:
		say += ". +%s %s XP" % [Js.thousands(Js.num(r["xp"])), "Fishing" if r["skill"] == "fishing" else "Navigation"]
	_said(say)


## What went in, along the top.
func _said(line: String) -> void:
	room._say(line, SideMenu.GOOD)
	room._paint()


func _feat(v: VBoxContainer, k: int) -> void:
	var f: Dictionary = HomeWorks.feat(_db(), site, k)
	_stand(v, _feat_tex(k), str(f["text"]))
	if f["now"] >= f["of"]:
		room._words(v, "Done.", 30, SideMenu.GOOD)
	else:
		Side.numbers(v, [["%d of %d" % [f["now"], f["of"]], "By any of you" if HomeWorks.crewed(_db()) else "Done so far"]], BIG)


func _name_it(v: VBoxContainer) -> void:
	_stand(v, Skipper.tex(Homestead.built(room._home)["seaArt"]), Homestead.name_of(room._home))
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
	_stand(v, Skipper.tex("home_garden.png"), "The garden")
	if n <= 0:
		room._words(v, "Picked clean. More at sunrise.", 28)
		return
	Side.numbers(v, [[str(n), "Worms ready"]], BIG)
	room._field.gap(8, v)
	room._button(v, "Pick them", func() -> void: room._act("homesteadGarden", []))


# ── The wanted list ───────────────────────────────────────────────────────────

## The raids the captain or the crew have beaten, and the first of all.
func _raids() -> Array:
	var out: Array = []
	for raid: String in Js.list(HomeWorks.view(_db()).get("cleared")) + Js.list(_db().save.get("clears")) + ["corsairs_reckoning"]:
		if not out.has(raid.trim_suffix("_challenge")):
			out.append(raid.trim_suffix("_challenge"))
	return out


## A raid by its mark's name on the chart.
static func _where(raid: String) -> String:
	for n: Dictionary in Campaign.nodes():
		if n.get("raidId") == raid:
			return str(n["label"])
	return ""


## What can be wanted: what the raids the crew have beaten can pay, what lies in
## the chest, and whatever is already on the wall.
func _wantable() -> Array:
	var out: Array = []
	var view: Dictionary = HomeWorks.view(_db())
	for raid: String in _raids():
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
	var marks: bool = HomeWorks.level(_db(), "smithy") >= 3
	room._how_to(box, ("Pin what you're after! The chart marks the raids that drop it" + (", and your crew can help." if HomeWorks.crewed(_db()) else ".")) if marks else "Pin what you're hunting for so your crew can help!")
	var pick: String = str(room._picked(ids, ids[0]))
	var g: GridContainer = room._shelf(box, 3)
	for id: String in ids:
		room._thing(g, 158.0, id == pick, SideMenu.item_tex(id), SideMenu.item_name(id), "Pinned" if mine.has("item:" + id) else "", SideMenu.item_shine(id), func() -> void: room._choose(id))
	_stand(v, SideMenu.item_tex(pick), SideMenu.item_name(pick), SideMenu.item_shine(pick))
	room._does(v, pick, 0)
	if marks:
		var from: Array = []
		for raid: String in _raids():
			if Js.list(Battle.raid_def(raid).get("loot")).any(func(o: Dictionary) -> bool: return o["id"] == pick):
				from.append(_where(raid))
		if not from.is_empty():
			room._words(v, "Drops at %s" % " and ".join(PackedStringArray(from)), 24)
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
