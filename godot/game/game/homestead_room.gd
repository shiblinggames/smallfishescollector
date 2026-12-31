class_name HomesteadRoom
extends SideMenu
## THE HOMESTEAD (Godot port of /home's RoomView and its panels; core/
## homestead.gd), when you tie up at your island. A menu with no panel
## (game/side_menu.gd; Kong, 2026-12-28), on the day's cream: a narrow field at
## the left, and the room you are in, painted, large on the sea with everything
## you have put in it standing where it stands.
##   FURNITURE  what stands in the house as pictures; one picked is tried in the room
##              before it is bought or put there
##   GALLERY    badges to hang on the rail, and the Almanac's count
##   MENAGERIE  every pet you took in
##   TROPHIES   the giants you landed
##   BUILD      the five houses; the next for sale; the island's name. For a
##              Charter's first houses, what the crew must bring in place of
##              the price (game/home_raise.gd, core/home_works.gd)
##   TRIPS      the crew's trawls and voyages, sent and brought in from here
##              (game/home_trips.gd)
##   RACK       fish hung up at home, and the price each is waiting for
##              (game/home_rack.gd)
##   GARDEN, WANTED  the longhouse's free bait, and what each captain is after
##   SAVINGS  money put away for a while, with interest (game/home_savings.gd)
##   SMITHY   spare raid items broken down in one press, and the way to the Forge
##              (game/home_smithy.gd)
##   ROUNDS   every chore waiting at home in one press (game/home_rounds.gd)
##   OUTFITS  what you fish with, and your raid setups, saved and put back on
##              (game/home_outfits.gd)
##   PRACTICE any boss beaten already, for nothing (game/home_practice.gd)
## FOUR GROUPS (Kong, 2026-12-31: "group things and organize things as cleanly
## and effectively as you can"): Build, what there is to collect, what gets you
## ready to go out, and the rooms. A page not built yet is not in the tabs: Build
## says what each house opens.

## Asked for at home, done out on the water once the menu has shut.
signal practise(raid_id: String)

## Every room is one 1280 by 720 picture from one straight-on camera, and every
## furnishing is drawn at its true size for it (port_rules homeRooms): a piece
## needs only the spot it stands on, and _k brings the lot to the page.
var _rw: float = 900.0
var _rh: float = 506.0
var _k: float = 0.7
var _home: Dictionary = {}
var _boosts: HomeHearth = HomeHearth.new()
var _raise: HomeRaise = HomeRaise.new()
var _trips: HomeTrips = HomeTrips.new()
var _rack: HomeRack = HomeRack.new()
var _smithy: HomeSmithy = HomeSmithy.new()
var _savings: HomeSavings = HomeSavings.new()
var _rounds: HomeRounds = HomeRounds.new()
var _outfits: HomeOutfits = HomeOutfits.new()
var _practice: HomePractice = HomePractice.new()
var _busy: bool = false
var _queued: bool = false


func _init() -> void:
	heading = "The Homestead"
	night = false
	wide = 690.0
	_tab = "main"


func _ready() -> void:
	# The house going up is what home is about: it opens there.
	if HomeWorks.on():
		_tab = "build"
		if session.profile().get("home_seen") != true:
			_raise.guide = true
			session.act("homesteadSeen", [])
	super()
	# A crewmate's load shows as it lands.
	session.changed.connect(_again)


func close() -> void:
	if session.changed.is_connected(_again):
		session.changed.disconnect(_again)
	super()


func _again() -> void:
	if _queued or _busy:
		return
	_queued = true
	(func() -> void:
		_queued = false
		_paint()).call_deferred()


func _groups() -> Array:
	return [["build", "Build", ["build"]], ["collect", "Collect", ["rounds", "trips", "garden", "rack", "savings"]],
		["ready", "Get ready", ["boosts", "outfits", "practice", "smithy", "wanted"]], ["rooms", "Rooms", ["main", "gallery", "menagerie", "trophy"]]] if HomeWorks.on() else []


func _tabs() -> Array:
	_home = Homestead.of(session.store)
	_rw = get_viewport_rect().size.x - wide - Side.Field.WANDER - 70.0
	_rh = _rw * 720.0 / 1280.0
	_k = _rw / 1280.0
	var out: Array = [["main", "Furniture"]]
	for r: Array in [["gallery", "Gallery"], ["menagerie", "Menagerie"], ["trophy", "Trophies"]]:
		if _open(r[0]):
			out.append(r)
	var nx: Dictionary = Homestead.next_build(_home)
	_raise.room = self
	var ready: bool = _raise.ready() if _raise.on() else not nx.is_empty() and _purse() >= float(nx["cost"])
	out.push_front(["build", "Build", ready])
	_rounds.room = self
	if Rounds.on(session.store):
		out.append(["rounds", "Do the rounds", Rounds.due(session.store, session.uid)])
	_boosts.room = self
	if _boosts.on():
		out.append(["boosts", "Boosts", _boosts.dot()])
	_outfits.room = self
	if HomeWorks.has(session.store, "outfits"):
		out.append(["outfits", "Outfits"])
	_practice.room = self
	if Practice.open(session.store):
		out.append(["practice", "Practice"])
	_trips.room = self
	if Trips.from_home(session.store):
		out.append(["trips", "Trips", _trips.ready() > 0])
	_rack.room = self
	if HomeWorks.has(session.store, "garden"):
		out.append(["garden", "Garden", HomeWorks.garden_days(session.store, session.uid) > 0])
	if Rack.room(session.store) > 0:
		out.append(["rack", "Rack"])
	_smithy.room = self
	if HomeWorks.level(session.store, "smithy") > 0:
		out.append(["smithy", "Smithy"])
	_savings.room = self
	if Savings.cap(session.store) > 0.0:
		out.append(["savings", "Savings", Savings.done(session.store)])
	if HomeWorks.can_want(session.store):
		out.append(["wanted", "Wanted"])
	return out


func _open(room: String) -> bool:
	for r: Dictionary in Homestead.data()["rooms"]:
		if r["id"] == room:
			return Homestead.tier(_home) >= int(r["needsHouse"])
	return false


func _purse() -> float:
	return Js.num(session.profile().get("doubloons"))


func _purses() -> Array:
	return [["doubloons", _purse(), "%s ⟡"]]


func _rest() -> Array:
	return { "main": [10, 0], "gallery": [56, 0], "menagerie": [56, 0], "boosts": [176, 158], "rack": [330, 290], "savings": [330, 290], "smithy": [330, 290], "wanted": [330, 290], "outfits": [330, 290], "practice": [330, 290] }.get(_tab, [])


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	match _tab:
		"gallery":
			_gallery(box, v)
		"menagerie":
			_menagerie(box, v)
		"trophy":
			_trophies(box, v)
		"build":
			if _raise.on():
				_raise.fill(box, v)
			else:
				_build(box, v)
		"boosts":
			_boosts.fill(box, v)
		"trips":
			_trips.fill(box, v)
		"rack":
			_rack.fill(box, v)
		"smithy":
			_smithy.fill(box, v)
		"savings":
			_savings.fill(box, v)
		"rounds":
			_rounds.fill(box, v)
		"outfits":
			_outfits.fill(box, v)
		"practice":
			_practice.fill(box, v)
		"garden":
			_raise.garden(box, v)
		"wanted":
			_raise.wanted(box, v)
		_:
			_house(box, v)


func _act(op: String, args: Array, big: bool = false) -> Variant:
	if _busy:
		return null
	_busy = true
	var r: Variant = await session.act(op, args)
	_busy = false
	if not is_inside_tree():
		return r
	session.persist()
	if _refused(r):
		Sound.slack()
	elif big:
		Sound.chest(true)
	else:
		Sound.plip()
	_paint()
	return r


## The room on the sea, under the island's name.
func _show_room(v: VBoxContainer, which: String, try_on: Dictionary = {}) -> void:
	_title(v, Homestead.name_of(_home))
	var r: Control = _room_view(_home, which, try_on)
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(r)
	_field.gap(12, v)


## A few words on the room itself.
func _over(box: Control, t: String, at: float) -> void:
	var l: Label = Side.word(box, t, 28, Side.ink(true), true)
	l.position = Vector2(0, _rh * at)
	l.size = Vector2(_rw, 40)


# ── The house ─────────────────────────────────────────────────────────────────

func _house(box: VBoxContainer, v: VBoxContainer) -> void:
	var slots: Array = Homestead.open_slots(_home)
	var ids: Array = []
	for slot: String in slots:
		for o: Dictionary in Homestead.slot_def(slot)["options"]:
			ids.append(o["id"])
	var pick: String = _picked(ids, Homestead.in_slot(_home, slots[0])["id"])
	for slot: String in slots:
		_head(box, str(Homestead.slot_def(slot)["label"]))
		var g: GridContainer = _shelf(box, 3)
		for o: Dictionary in Homestead.slot_def(slot)["options"]:
			var id: String = o["id"]
			var here: bool = Homestead.in_slot(_home, slot)["id"] == id
			var owned: bool = (_home["owned"] as Array).has(id) or float(o["cost"]) == 0.0 and o.get("found") == null
			var far: bool = o.get("found") != null and not owned
			var r: Side.Row = _thing(g, 136.0, id == pick, Skipper.tex(o.get("art")), str(o["name"]), "In place" if here else ("Yours" if owned else ("Far out at sea" if far else "%s ⟡" % Js.thousands(float(o["cost"])))), "", func() -> void: _choose(id))
			if far and id != pick:
				(r.get_meta("pic") as Control).modulate.a = 0.45
			if o.get("art") == null:
				_bare(r)
	if Homestead.tier(_home) < 4:
		_field.gap(16, box)
		_says(box, "A bigger house has room for more.")
	var f: Dictionary = Homestead.furnishing(pick)
	var item: Dictionary = f["item"]
	_show_room(v, "main", f)
	_name(v, str(item["name"]))
	# What it does for the boost that place gives (core/home_boosts.gd).
	if HomeBoosts.of_item(pick) > 0.0:
		_words(v, "%s, as a boost." % HomeBoosts.words(f["slot"], HomeBoosts.of_item(pick)), 26, GOOD)
	if Homestead.in_slot(_home, f["slot"])["id"] == pick:
		_words(v, "In place.", 25)
	elif (_home["owned"] as Array).has(pick) or (float(item["cost"]) == 0.0 and item.get("found") == null):
		_button(v, "Put it here" if item.get("art") != null else "Leave it bare", func() -> void: _act("homesteadFurnish", [pick]))
	elif item.get("found") != null:
		_words(v, "Nobody sells this. There is one on an isle a long way out.", 24)
	else:
		_buy(v, float(item["cost"]), 0, func() -> void: _act("homesteadFurnish", [pick], true))


## Nothing there: only the spot where something could stand.
func _bare(r: Side.Row) -> void:
	var pic: Control = r.get_meta("pic")
	pic.draw.connect(func() -> void:
		var pts: PackedVector2Array = PackedVector2Array()
		for k: int in 28:
			var a: float = TAU * float(k) / 28.0
			pts.append(pic.size / 2.0 + Vector2(cos(a) * 46.0, sin(a) * 15.0))
		pic.draw_colored_polygon(pts, Color(r.ink(), 0.16)))


func _name(v: Control, t: String) -> void:
	Side.word(v, t, 38, Side.ink(true), true)


# ── The other rooms ───────────────────────────────────────────────────────────

func _gallery(box: VBoxContainer, v: VBoxContainer) -> void:
	var cap: int = int(Homestead.data()["pinnedMax"])
	var pinned: Array = (_home["pinned"] as Array).duplicate()
	var earned: Array = Js.list(session.profile().get("unlocked_badges"))
	if earned.is_empty():
		_says(box, "Earn a badge and it can hang here.")
	else:
		_how_to(box, "Show off your badges!")
	var g: GridContainer = _shelf(box, 3)
	for d: Dictionary in Achievements.defs():
		if not earned.has(d["id"]):
			continue
		var id: String = d["id"]
		var on: bool = pinned.has(id)
		_thing(g, 146.0, on, Skipper.tex(d.get("imageUrl")), str(d["name"]), "On the rail" if on else "", "", func() -> void:
			_refocus = false
			if on:
				pinned.erase(id)
			elif pinned.size() < cap:
				pinned.append(id)
			else:
				_say("The rail holds %d. Take one down first." % cap)
				Sound.slack()
				_paint()
				return
			_act("homesteadPin", [pinned]))
	_show_room(v, "gallery")
	Side.numbers(v, [["%d/%d" % [pinned.size(), cap], "On the rail"], ["%d/%d" % [session.store.collection_ids(session.uid).size(), (session.store.save["species"] as Array).size()], "Species logged"]] + _room_boost("gallery"), 46)


func _menagerie(box: VBoxContainer, v: VBoxContainer) -> void:
	var places: Dictionary = Rules.data()["homeRooms"]["pets"]
	var mine: Array = Js.list(session.profile().get("unlocked_pets"))
	var g: GridContainer = _shelf(box, 3)
	var n: int = 0
	var all: Array = places.keys()
	all.sort_custom(func(a: String, b: String) -> bool: return mine.has(a) and not mine.has(b))
	for id: String in all:
		var pt: Dictionary = Skipper._find("pets", id)
		if pt.is_empty():
			continue
		var has: bool = mine.has(id)
		n += 1 if has else 0
		_shape(g, 136.0, _pet_tex(id), str(pt.get("name", "")) if has else "?", has)
	_show_room(v, "menagerie")
	Side.numbers(v, [["%d/%d" % [n, all.size()], "Pets taken in"]] + _room_boost("menagerie"), 46)


## What a room gives the boost of its own.
func _room_boost(slot: String) -> Array:
	if HomeBoosts.cfg().is_empty():
		return []
	return [[HomeBoosts.figure(HomeBoosts.strength(session.store, session.uid, slot)), "%s, as a boost" % HomeBoosts.kinds()[slot]["short"]]]


## A pet, cut out of its mostly empty picture.
static func _pet_tex(id: String) -> Texture2D:
	var tex: Texture2D = Skipper.tex(Skipper._find("pets", id).get("restImageUrl"))
	if tex == null:
		return null
	var bx: Array = Rules.data()["homeRooms"]["petBox"][id.get_slice("_", 0)]
	var at: AtlasTexture = AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(Vector2(float(bx[0]), float(bx[1])) * tex.get_size(), Vector2(float(bx[2]) - float(bx[0]), float(bx[3]) - float(bx[1])) * tex.get_size())
	return at


## Something to look at, not to press; not yours, it is a dark shape.
func _shape(g: GridContainer, h: float, tex: Texture2D, name: String, mine: bool, sub: String = "") -> Side.Row:
	var r: Side.Row = Side.tile(_field, g, floorf((_inner() - GAP * (g.columns - 1)) / g.columns), h, false, tex, name, sub)
	r.focus_mode = Control.FOCUS_NONE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not mine:
		(r.get_meta("pic") as Control).modulate = Color(0.12, 0.16, 0.17, 0.4)
	return r


## Something never seen: a large question mark where its picture would be.
func _unknown(r: Side.Row) -> void:
	var q: Label = Side.word(r.get_meta("pic") as Control, "?", 88, Color(r.ink(), 0.3))
	q.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _trophies(box: VBoxContainer, v: VBoxContainer) -> void:
	var landed: Array = Js.list(session.profile().get("ancient_catches"))
	_says(box, "The giants of the Ancient Deep.")
	var g: GridContainer = _shelf(box, 2)
	var n: int = 0
	var all: int = 0
	for f: Dictionary in session.store.save["species"]:
		if f["habitat"] != "ancient_deep" or Js.num(f.get("sell_value")) != 0.0:
			continue
		all += 1
		var has: bool = landed.has(f["id"])
		n += 1 if has else 0
		# One not landed yet shows nothing of itself, not even its shape: six
		# shapes are six spoilers (Kong, 2026-12-28).
		if has:
			_shape(g, 160.0, Skipper.fish_thumb(str(f["name"])), str(f["name"]), true)
		else:
			_unknown(_shape(g, 160.0, null, "Not landed yet", true))
	_show_room(v, "trophy")
	Side.numbers(v, [["%d/%d" % [n, all], "Giants landed"]] + _room_boost("trophy"), 46)


# ── Building ──────────────────────────────────────────────────────────────────

func _build(box: VBoxContainer, v: VBoxContainer) -> void:
	var t: int = Homestead.tier(_home)
	var house: Array = Homestead.data()["house"]
	var pick: int = _picked(range(house.size()), mini(t + 1, house.size() - 1))
	for k: int in house.size():
		var r: Side.Row = _line(box, 122.0, k == pick, Skipper.tex(house[k]["seaArt"]), str(house[k]["name"]), "", "Home" if k == t else ("" if k < t else "%s ⟡" % Js.thousands(float(house[k]["cost"]))), func() -> void: _choose(k))
		if k > t + 1 and k != pick:
			(r.get_meta("pic") as Control).modulate.a = 0.5
	var b: Dictionary = house[pick]
	_picture(v, Skipper.tex(b["seaArt"]), 0.32)
	_title(v, Homestead.name_of(_home) if pick == t else str(b["name"]))
	_words(v, " ".join([str(b["blurb"]), str(b["adds"])]).strip_edges(), 24)
	var each: Array = [[int(Homestead.data()["slots"][pick]), "Place to furnish" if pick == 0 else "Places to furnish"]]
	if not HomeBoosts.cfg().is_empty():
		each.append(["%d min" % HomeBoosts.minutes(pick), "Boosts last"])
	Side.numbers(v, each)
	for r: Dictionary in Homestead.data()["rooms"]:
		if pick > t and int(r["needsHouse"]) == pick:
			_words(v, "It opens %s." % str(r["name"]).to_lower(), 26, GOOD)
	_field.gap(12, v)
	if pick == t:
		var row: HBoxContainer = _row(v, 12)
		var field: LineEdit = Side.write(24, "Name your island")
		field.text = str(Js.nz(_home.get("name"), ""))
		row.add_child(field)
		field.text_submitted.connect(func(x: String) -> void: _act("homesteadRename", [x]))
		_button(row, "Name it", func() -> void: _act("homesteadRename", [field.text]), false, true)
	elif pick < t:
		_words(v, "You have built past this.", 24)
	elif pick == t + 1:
		_buy(v, float(b["cost"]), 0, func() -> void:
			_picks.erase("build")
			await _act("homesteadBuild", [], true)
			_picks["build"] = Homestead.tier(Homestead.of(session.store))
			_paint(), "Build it")
	else:
		_words(v, "First %s." % str(house[t + 1]["name"]).to_lower(), 26)


# ── The room, painted ────────────────────────────────────────────────────────

## A picture stood on the room at `at` (the room's own pixels): its feet there,
## or its middle for what hangs. `size` is the picture's own unless given.
func _stand(parent: Control, t: Texture2D, at: Vector2, hangs: bool = false, size: Vector2 = Vector2.ZERO, flip: bool = false) -> TextureRect:
	if size == Vector2.ZERO:
		size = t.get_size()
	var tr: TextureRect = TextureRect.new()
	tr.texture = t
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.size = size * _k
	tr.position = (at - Vector2(size.x / 2.0, size.y / 2.0 if hangs else size.y)) * _k
	tr.flip_h = flip
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)
	return tr


## The flat shadow a thing drops where it stands (or, pale, the ring of water
## round a swimmer).
func _shade(parent: Control, at: Vector2, wide: float, tint: Color = Color(0.18, 0.09, 0.04, 0.36)) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for k: int in 28:
		var a: float = TAU * float(k) / 28.0
		pts.append((at + Vector2(cos(a) * wide * 0.56, sin(a) * 14.0)) * _k)
	var p: Polygon2D = Polygon2D.new()
	p.polygon = pts
	p.color = tint
	p.antialiased = true
	parent.add_child(p)


func _v(a: Variant) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


## try_on: a furnishing shown in its place before it is bought or put there.
func _room_view(h: Dictionary, which: String, try_on: Dictionary = {}, t_shown: int = -1) -> Control:
	var box: Control = Control.new()
	box.custom_minimum_size = Vector2(_rw, _rh)
	box.clip_contents = true
	var room: Dictionary = {}
	for r: Dictionary in Homestead.data()["rooms"]:
		if r["id"] == which:
			room = r
	var t: int = Homestead.tier(h) if t_shown < 0 else t_shown
	var bg: TextureRect = TextureRect.new()
	bg.texture = Skipper.tex(Homestead.room_art(room, t).trim_prefix("/"))
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.size = Vector2(_rw, _rh)
	box.add_child(bg)
	var p: Dictionary = session.profile()
	var plan: Dictionary = Rules.data()["homeRooms"]
	match which:
		"main":
			var spots: Dictionary = plan["spots"]
			# Floor first, so what stands on it stands in front.
			for slot: String in ["floor", "mount", "hearth", "cornerL", "cornerR"]:
				if not Homestead.open_slots(h).has(slot) or not spots.has(slot):
					continue
				var art: Variant = (try_on["item"] if try_on.get("slot") == slot else Homestead.in_slot(h, slot)).get("art")
				var tex: Texture2D = Skipper.tex(str(art).trim_prefix("/")) if art != null else null
				if tex == null:
					continue
				var at: Vector2 = _v(spots[slot])
				if slot != "floor" and slot != "mount":
					_shade(box, at, tex.get_size().x)
				_stand(box, tex, at, slot == "mount")
		"gallery":
			var defs: Dictionary = {}
			for d: Dictionary in Achievements.defs():
				defs[d["id"]] = d
			# One to a hook, from the middle out.
			var hooks: Array = plan["hooks"]
			var pins: Array = h["pinned"]
			var first: int = maxi(0, (hooks.size() - pins.size()) / 2)
			for k: int in mini(pins.size(), hooks.size()):
				var d: Dictionary = defs.get(pins[k], {})
				var tex: Texture2D = Skipper.tex(str(d.get("imageUrl", "")).trim_prefix("/"))
				if tex == null:
					continue
				var side: float = 158.0
				var ic: TextureRect = _stand(box, tex, Vector2(float(hooks[first + k]), float(plan["hookY"]) + side), false, Vector2(side, side * tex.get_size().y / tex.get_size().x))
				ic.tooltip_text = str(d.get("name", pins[k]))
				ic.mouse_filter = Control.MOUSE_FILTER_PASS
			if pins.is_empty():
				_over(box, "The rail is bare. Press a badge to hang it.", 0.42)
		"menagerie":
			# Each on its own place (the perch, the ledge, the floor, the pool),
			# the far ones first. A pet's picture is mostly air: petBox is the
			# part its species fills.
			var pets: Dictionary = plan["pets"]
			var mine: Array = Js.list(p.get("unlocked_pets")).filter(func(id: Variant) -> bool: return pets.has(str(id)))
			mine.sort_custom(func(a: Variant, b: Variant) -> bool: return float(pets[str(a)][1]) < float(pets[str(b)][1]))
			for id: Variant in mine:
				var pt: Dictionary = Skipper._find("pets", id)
				var tex: Texture2D = Skipper.tex(str(pt.get("restImageUrl", "")).trim_prefix("/")) if not pt.is_empty() else null
				if tex == null:
					continue
				var sp: Array = pets[str(id)]
				var bx: Array = plan["petBox"][str(id).get_slice("_", 0)]
				var full: Vector2 = tex.get_size()
				var cut: Rect2 = Rect2(_v(bx) * full, (Vector2(float(bx[2]), float(bx[3])) - _v(bx)) * full)
				var tall: float = float(sp[2])
				var swims: bool = (plan["swims"] as Array).has(str(id))
				var size: Vector2 = Vector2(tall * cut.size.x / cut.size.y, tall)
				if swims:
					# Under the waterline there is only water.
					cut.size.y *= 0.8
					size.y *= 0.8
				var at: AtlasTexture = AtlasTexture.new()
				at.atlas = tex
				at.region = cut
				var feet: Vector2 = _v(sp)
				if swims:
					_shade(box, feet, size.x * 1.05, Color(0.62, 0.88, 0.86, 0.55))
				elif feet.y > 200.0:
					_shade(box, feet, size.x * 0.9)
				var ic: TextureRect = _stand(box, at, feet, false, size, float(sp[3]) > 0.0)
				ic.tooltip_text = str(pt.get("name", ""))
				ic.mouse_filter = Control.MOUSE_FILTER_PASS
		"trophy":
			var landed: Array = Js.list(p.get("ancient_catches"))
			var giants: Array = []
			for f: Dictionary in session.store.save["species"]:
				if f["habitat"] == "ancient_deep" and Js.num(f.get("sell_value")) == 0.0 and landed.has(f["id"]):
					giants.append(str(f["name"]))
			# Up to three across, then a second row.
			var rows: int = 1 if giants.size() <= 3 else 2
			var across: int = ceili(float(giants.size()) / float(rows)) if not giants.is_empty() else 1
			for k: int in giants.size():
				var tex: Texture2D = Skipper.fish_thumb(giants[k])
				if tex == null:
					continue
				var r2: int = k / across
				var here: int = mini(across, giants.size() - r2 * across)
				var room_for: Vector2 = Vector2(400, 380 if rows == 1 else 245)
				var fit: float = minf(room_for.x / tex.get_size().x, room_for.y / tex.get_size().y)
				var at: Vector2 = Vector2(640.0 + (float(k % across) - float(here - 1) / 2.0) * 340.0, 245.0 if rows == 1 else 150.0 + 190.0 * r2)
				var ic: TextureRect = _stand(box, tex, at, true, tex.get_size() * fit)
				ic.tooltip_text = giants[k]
				ic.mouse_filter = Control.MOUSE_FILTER_PASS
			if giants.is_empty():
				_over(box, "No giant on the wall yet.", 0.4)
	return box
