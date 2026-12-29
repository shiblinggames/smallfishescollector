class_name FitOut
extends Control
## YOUR SHIP, FITTED OUT (Kong, 2026-12-29: equipping items and raid parties
## "feel too much like every other menu"): the Gunwharf's one tab with no list.
## Your own ship stands large in the water; the raid party on her deck, the
## right hand biggest and nearest the bow; her items along her side. An empty
## place is a faint plus. Press a place and what fits there slides up from the
## bottom: held over, it says what it does and what your ship would come to;
## pressed, it goes on. Every change is the rules' own call.

## Each ship's places, as shares of her side picture (HullViews).
##   wide    how wide she stands on the screen
##   seats   where each seat's crewmate comes up from behind the rail, the
##           right hand first
##   rail    the top of the near rail, stern to bow: what is under it is drawn
##           again over the crew, so they stand on the deck and not on her
##   mounts  the row of items: from, to, and how far down
const PLACES: Dictionary = {
	"sloop": { "wide": 620.0, "seats": [[0.73, 0.80], [0.36, 0.825], [0.17, 0.80]],
		"rail": [[0.055, 0.765], [0.16, 0.79], [0.3, 0.815], [0.5, 0.826], [0.65, 0.812], [0.78, 0.782], [0.88, 0.725], [0.94, 0.655]],
		"mounts": [0.13, 0.80, 0.862] },
	"schooner": { "wide": 680.0, "seats": [[0.80, 0.775], [0.62, 0.815], [0.36, 0.815], [0.11, 0.715]],
		"rail": [[0.02, 0.675], [0.10, 0.70], [0.2, 0.735], [0.225, 0.77], [0.26, 0.80], [0.38, 0.822], [0.5, 0.83], [0.65, 0.815], [0.76, 0.79], [0.87, 0.72], [0.95, 0.63]],
		"mounts": [0.13, 0.84, 0.874] },
	"brigantine": { "wide": 780.0, "seats": [[0.72, 0.735], [0.585, 0.765], [0.375, 0.765], [0.26, 0.755], [0.13, 0.475]],
		"rail": [[0.02, 0.45], [0.145, 0.50], [0.15, 0.73], [0.3, 0.755], [0.5, 0.772], [0.62, 0.765], [0.73, 0.74], [0.82, 0.685], [0.85, 0.64]],
		"mounts": [0.13, 0.75, 0.835] },
	"galleon": { "wide": 880.0, "seats": [[0.74, 0.655], [0.61, 0.715], [0.51, 0.72], [0.38, 0.718], [0.29, 0.70], [0.11, 0.475]],
		"rail": [[0.01, 0.45], [0.19, 0.49], [0.2, 0.64], [0.265, 0.695], [0.4, 0.712], [0.5, 0.714], [0.625, 0.71], [0.63, 0.655], [0.8, 0.655], [0.84, 0.58]],
		"mounts": [0.13, 0.76, 0.81] },
	"man-o-war": { "wide": 940.0, "seats": [[0.665, 0.745], [0.565, 0.79], [0.475, 0.795], [0.385, 0.795], [0.295, 0.79], [0.205, 0.78], [0.085, 0.60]],
		"rail": [[0.01, 0.57], [0.16, 0.615], [0.17, 0.765], [0.3, 0.782], [0.45, 0.788], [0.58, 0.782], [0.65, 0.75], [0.72, 0.71], [0.82, 0.64]],
		"mounts": [0.105, 0.70, 0.862] },
}
const HAND: float = 158.0
const CREW: float = 128.0
const MOUNT: float = 92.0
## Where she meets the water, with the tray away and with it up.
const WATER: float = 730.0
const WATER_UP: float = 462.0
const TRAY: float = 318.0
const FIGURES: Array = [["hull", "Hull"], ["damage", "Damage"], ["dodge", "Dodge"], ["fortune", "Fortune"]]

var sheet: GunwharfSheet
## The place pressed: "crew:2", "item:0", "last", or "" with the tray away.
var open: String = ""
var _world: Node2D
var _rig: HullRig
var _name: String = "sloop"
var _to: float = 1.0
var _zoom: float = 1.0
var _crew_on: Node2D
var _items_on: Node2D
var _spots: Dictionary = {}
## Who and what stood where when it was last drawn (for the hop aboard).
var _stood: Dictionary = {}
var _top: Control
var _foot: VBoxContainer
var _told: Label
var _cells: Dictionary = {}
var _now: Dictionary = {}
var _tray: Tray
var _tray_told: Label
var _tw: Tween
var _sat: Dictionary = {}
var _roster: Array = []
var _skins: Dictionary = {}
var _normal: Array = []
var _last: String = ""


func _init(of: GunwharfSheet) -> void:
	sheet = of


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ship()
	var shade: TextureRect = TextureRect.new()
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.gradient = Gradient.new()
	gt.gradient.colors = PackedColorArray([Color(0.02, 0.08, 0.11, 0.82), Color(0.02, 0.08, 0.11, 0.0)])
	gt.fill_to = Vector2(0, 1)
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	shade.offset_bottom = 210
	_top = Control.new()
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top)
	_top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_foot()
	refresh()
	modulate.a = 0.0
	Motion.ease_fade(create_tween(), self, "modulate:a", 1.0, 0.2)


## A press on the open sea puts the tray away.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and open != "":
		show_place("")


# ── The ship ──────────────────────────────────────────────────────────────────

func _build_ship() -> void:
	var tex: Texture2D = GunwharfSheet._ship_tex(Hulls.tier_of(sheet._p), sheet._p.get("equipped_ship_skin"))
	_name = HullViews.ship_of(tex.resource_path)
	if _name == "":
		_name = "brigantine"
	var place: Dictionary = PLACES[_name]
	_world = Node2D.new()
	_zoom = float(place["wide"]) / HullViews.size(_name).x
	_world.position = Vector2(get_viewport_rect().size.x * 0.55, WATER)
	add_child(_world)
	_rig = HullRig.new()
	_rig.tex = tex
	_rig.rough = 0.35
	_world.add_child(_rig)
	# Everything aboard is laid out in her picture's own pixels, and rides with it.
	var px: Vector2 = tex.get_size()
	_to = px.x / float(place["wide"])
	_crew_on = Node2D.new()
	_rig._hull.add_child(_crew_on)
	var near: Polygon2D = Polygon2D.new()
	var pts: PackedVector2Array = PackedVector2Array()
	for r: Array in place["rail"]:
		pts.append(Vector2(r[0], r[1]) * px)
	pts.append(Vector2(px.x, pts[-1].y))
	pts.append(px)
	pts.append(Vector2(0, px.y))
	pts.append(Vector2(0, pts[0].y))
	near.polygon = pts
	near.uv = pts
	near.texture = tex
	near.use_parent_material = true
	_rig._hull.add_child(near)
	_items_on = Node2D.new()
	_rig._hull.add_child(_items_on)


func _tex_px() -> Vector2:
	return _rig.tex.get_size()


# ── Drawn again ───────────────────────────────────────────────────────────────

func refresh() -> void:
	var s: Session = sheet.session
	var st: Dictionary = RulesApi.run(s.store, s.uid, "getCrewState", [])
	_skins = Js.obj(Js.obj(RulesApi.run(s.store, s.uid, "skinsState", [])).get("equipped"))
	_roster = Js.list(st.get("roster"))
	_sat.clear()
	for m: Dictionary in _roster:
		if m.get("raidSlot") != null:
			_sat[int(m["raidSlot"])] = m
	var on: Array = Armory.live_items(sheet._p)
	_normal = on.filter(func(id: Variant) -> bool: return not GunwharfSheet._is_finale(id)).map(GunwharfSheet._bare)
	var fin: Array = on.filter(GunwharfSheet._is_finale).map(GunwharfSheet._bare)
	_last = "" if fin.is_empty() else str(fin[0])
	_draw_top()
	_lay_places()
	_set_now()
	if open != "" and not _spots.has(open):
		open = ""
	_lay_tray()
	_tell("")


func _draw_top() -> void:
	for c: Node in _top.get_children():
		_top.remove_child(c)
		c.queue_free()
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.position = Vector2(Side.LEFT, 30)
	_top.add_child(v)
	Side.word(v, sheet.heading, 48, Side.ink(true), true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var tabs: HFlowContainer = sheet._field.tabs(v, sheet._tabs(), sheet._tab, func(k: Variant) -> void:
		sheet._tab = String(k)
		sheet._say("")
		sheet._opened()
		sheet._paint(), 22)
	tabs.custom_minimum_size.x = 1000
	for b: Node in tabs.get_children():
		(b as Button).add_theme_constant_override("outline_size", 6)
		(b as Button).add_theme_color_override("font_outline_color", Color(Side.OUTLINE, 0.75))
	var bar: HBoxContainer = Side.top_bar(_top, sheet.close, sheet.out_word)
	for o: Array in sheet._purses():
		bar.move_child(Side.word(bar, str(o[2]) % Js.thousands(float(o[1])), 32, Paper.NIGHT_GOLD, true), 0)


# ── The places on her ─────────────────────────────────────────────────────────

func _lay_places() -> void:
	for h: Node2D in [_crew_on, _items_on]:
		for c: Node in h.get_children():
			h.remove_child(c)
			c.queue_free()
	_spots.clear()
	var was: Dictionary = _stood
	_stood = {}
	var place: Dictionary = PLACES[_name]
	var seats: Array = place["seats"]
	# From the stern forward, so the right hand stands in front.
	for k: int in range(mini(Crew.party_slots(sheet._p), seats.size()) - 1, -1, -1):
		var m: Dictionary = Js.obj(_sat.get(k))
		var big: float = HAND if k == 0 else CREW
		var sp: Spot = Spot.new("crew:%d" % k, Vector2(big * 0.86, big * 1.05), false)
		_crew_on.add_child(sp)
		sp.stand(Vector2(seats[k][0], float(seats[k][1]) + 0.022) * _tex_px(), _to, true)
		if not m.is_empty():
			sp.show_crew(GunwharfSheet._face(m), big, GunwharfSheet._crew_shine(m, _skins))
			_stood[sp.key] = str(m["id"])
		_wire(sp, was)
	var row: Array = place["mounts"]
	var n: int = Armory.slots(sheet._p)
	var fin: bool = Armory.finale_mount(sheet._p)
	var all: int = n + (1 if fin else 0)
	var long: float = (float(row[1]) - float(row[0])) * float(place["wide"])
	var step: float = minf(132.0, long / all)
	var x0: float = (float(row[0]) + float(row[1])) * 0.5 * float(place["wide"]) - step * (all - 1) * 0.5
	for k: int in all:
		var last: bool = k == n
		var id: String = _last if last else (str(_normal[k]) if k < _normal.size() else "")
		var sp: Spot = Spot.new("last" if last else "item:%d" % k, Vector2.ONE * minf(MOUNT, step), true)
		_items_on.add_child(sp)
		sp.stand(Vector2((x0 + step * k) * _to, float(row[2]) * _tex_px().y), _to, false)
		if id != "":
			sp.show_item(SideMenu.item_tex(id))
			_stood[sp.key] = id
		_wire(sp, was)


func _wire(sp: Spot, was: Dictionary) -> void:
	_spots[sp.key] = sp
	sp.light(sp.key == open, open != "")
	sp.pressed.connect(func() -> void:
		Rumble.tap(8)
		show_place("" if open == sp.key else sp.key))
	for sig: Signal in [sp.mouse_entered, sp.focus_entered]:
		sig.connect(func() -> void:
			if open == "":
				_tell(_words_for(sp.key)))
	for sig: Signal in [sp.mouse_exited, sp.focus_exited]:
		sig.connect(func() -> void:
			if open == "":
				_tell(""))
	# Just come aboard: a hop onto the deck, or bolted to her side.
	if not was.is_empty() and _stood.has(sp.key) and was.get(sp.key) != _stood[sp.key]:
		sp.come_aboard()


## A place's own name.
func _place_name(key: String) -> String:
	if key == "last":
		return "The last mount"
	var k: int = key.get_slice(":", 1).to_int()
	if key.begins_with("crew"):
		return "Right hand" if k == 0 else "Seat %d" % (k + 1)
	return "Mount %d" % (k + 1)


func _words_for(key: String) -> String:
	var id: String = str(_stood.get(key, ""))
	if id == "":
		return "%s. %s" % [_place_name(key), "Nobody stands here yet." if key.begins_with("crew") else "Nothing is mounted here."]
	if key.begins_with("crew"):
		var m: Dictionary = _sat[key.get_slice(":", 1).to_int()]
		return "%s, %s. %s" % [m["name"], _place_name(key).to_lower(), _crew_words(m)]
	return "%s. %s" % [_item_name(id), _item_words(id)]


func _crew_words(m: Dictionary) -> String:
	var full: Dictionary = Crew.leveled_stats({ "power": m.get("power"), "dodge": m.get("dodge"), "fortune": m.get("fortune"), "xp": m.get("xp", 0.0), "effects": Js.list(m.get("effects")) })
	var out: String = "%d Power, %d Dodge, %d Fortune." % [int(full["power"]), int(full["dodge"]), int(full["fortune"])]
	var order: String = str(Battle.BattleSeat._milestone(Crew.class_of(str(m.get("slug", ""))), Crew.level(Js.num(m.get("xp")))).get("desc", ""))
	return out + (" Order: %s" % order if order != "" else "")


func _item_name(id: String) -> String:
	var g: int = sheet._item_grade(id)
	return SideMenu.item_name(id) + (" +%d" % g if g > 0 else "")


func _item_words(id: String) -> String:
	var l: Array = [] if id == "borrowed_jaw" else Forge.lines(id, sheet._item_grade(id))
	return ". ".join(PackedStringArray(l)) + "." if not l.is_empty() else str(Armory.item(id).get("description", ""))


# ── What she comes to ─────────────────────────────────────────────────────────

func _build_foot() -> void:
	_foot = VBoxContainer.new()
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foot.add_theme_constant_override("separation", 2)
	add_child(_foot)
	_foot.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_told = Side.word(_foot, "", 24, Side.ink(true), true, "read")
	_told.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_told.custom_minimum_size.y = 34
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	_foot.add_child(row)
	for f: Array in FIGURES:
		var one: VBoxContainer = VBoxContainer.new()
		one.custom_minimum_size.x = 250
		one.add_theme_constant_override("separation", -4)
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(one)
		var big: Label = Side.word(one, "", 46, Side.ink(true), true)
		big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var small: Label = Side.word(one, str(f[1]), 23, Side.ink(true), true, "read")
		small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_cells[f[0]] = { "big": big, "small": small, "word": f[1] }


static func totals(db: CaptainStore, uid: String) -> Dictionary:
	var seat: Dictionary = Battle.seat_for(db, uid)
	var r: Dictionary = Battle.shot_range(float(seat["shipMin"]), float(seat["power"]))
	return { "hull": float(seat["max"]), "least": float(r["hitMin"]), "damage": float(r["pmax"]), "dodge": float(seat["nav"]), "fortune": float(seat["fortune"]) }


func _write(key: String, x: float, least: float) -> void:
	var l: Label = _cells[key]["big"]
	l.text = "%d to %d" % [int(least), int(x)] if key == "damage" else Js.thousands(round(x))


func _set_now() -> void:
	var was: Dictionary = _now
	_now = totals(sheet.session.store, sheet.session.uid)
	for f: Array in FIGURES:
		var k: String = f[0]
		var least: float = _now["least"]
		_write(k, _now[k], least)
		if was.has(k) and was[k] != _now[k]:
			Motion.count(_cells[k]["big"], was[k], _now[k], func(x: float) -> void: _write(k, x, least))
	_compare({})


## Beside each number, how much more or less it would be ({} for as she is).
func _compare(then: Dictionary) -> void:
	for f: Array in FIGURES:
		var d: int = 0 if then.is_empty() else int(round(then[f[0]])) - int(round(_now[f[0]]))
		var l: Label = _cells[f[0]]["small"]
		l.text = str(f[1]) if d == 0 else "%s, %d %s" % [f[1], absi(d), "more" if d > 0 else "less"]
		l.add_theme_color_override("font_color", Side.ink(true) if d == 0 else (SideMenu.GOOD if d > 0 else SideMenu.BAD))


## Your ship with this done to a copy of the save.
func _trial(change: Callable) -> Dictionary:
	var db: CaptainStore = CaptainStore.new(sheet.session.store.save.duplicate(true))
	change.call(db)
	return totals(db, sheet.session.uid)


func _tell(t: String) -> void:
	if t == "":
		if sheet._note != "":
			t = sheet._note
		elif open == "" and _sat.is_empty():
			t = "The Sea Gate opens once your right hand is aboard."
	var l: Label = _told if open == "" or _tray_told == null else _tray_told
	_told.text = ""
	l.text = t
	l.add_theme_color_override("font_color", sheet._note_col if sheet._note != "" and t == sheet._note else Side.ink(true))


# ── What fits there ───────────────────────────────────────────────────────────

func show_place(key: String) -> void:
	sheet._say("")
	open = key
	for k: String in _spots:
		(_spots[k] as Spot).light(k == key, key != "")
	_compare({})
	_lay_tray()
	_tell("")
	if key != "":
		Sound.page()


## Esc: the tray away first.
func step_back() -> bool:
	if open == "":
		return false
	var sp: Spot = _spots.get(open)
	show_place("")
	if sp != null:
		sp.grab_focus()
	return true


func _lay_tray() -> void:
	var up: bool = open != ""
	var tall: float = size.y if size.y > 0.0 else get_viewport_rect().size.y
	var fresh: bool = _tray == null
	var old: Tray = _tray
	_tray = null
	_tray_told = null
	if up:
		_tray = Tray.new()
		add_child(_tray)
		_tray.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		_tray.offset_bottom = TRAY + 40.0
		_tray.position.y = tall if fresh else tall - TRAY
		_fill_tray()
	if _tw != null:
		_tw.kill()
		_tw = null
	if old != null:
		if up:
			old.queue_free()
		else:
			var away: Tween = old.create_tween()
			Motion.ease_exit(away, old, "position:y", tall, 0.2)
			away.tween_callback(old.queue_free)
	var water: float = WATER_UP if up else WATER
	var foot: float = tall - TRAY - 92.0 - 34.0 if up else tall - 132.0
	# The biggest stand a little farther off, clear of the tabs.
	var z: Vector2 = Vector2(_zoom, _zoom * Chart.GROUND) * (0.86 if up and float(PLACES[_name]["wide"]) > 800.0 else 1.0)
	if _foot.position.y == 0.0:
		_world.position.y = water
		_world.scale = z
		_foot.position.y = foot
		return
	_tw = create_tween().set_parallel()
	Motion.ease_rise(_tw, _world, "position:y", water, 0.32)
	Motion.ease_rise(_tw, _world, "scale", z, 0.32)
	Motion.ease_rise(_tw, _foot, "position:y", foot, 0.32)
	if up:
		Motion.ease_rise(_tw, _tray, "position:y", tall - TRAY, 0.32)


func _fill_tray() -> void:
	var v: VBoxContainer = VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 20
	v.offset_bottom = -44
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tray.add_child(v)
	var head: HBoxContainer = HBoxContainer.new()
	head.custom_minimum_size.y = 66
	head.add_theme_constant_override("separation", 26)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var edge: MarginContainer = MarginContainer.new()
	edge.add_theme_constant_override("margin_left", int(Side.LEFT))
	edge.add_theme_constant_override("margin_right", int(Side.LEFT))
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(edge)
	edge.add_child(head)
	var crew: bool = open.begins_with("crew")
	var names: VBoxContainer = VBoxContainer.new()
	names.custom_minimum_size.x = 330
	names.add_theme_constant_override("separation", -2)
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(names)
	Side.word(names, _place_name(open), 34, Side.ink(true))
	var under: String = "Gives all of their stats." if open == "crew:0" else "Gives 80% of their stats."
	Side.word(names, under if crew else "Press one to mount it.", 21, Side.soft(true), false, "read")
	_tray_told = Side.word(head, "", 22, Side.ink(true), false, "read", true)
	_tray_told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tray_told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var here: String = str(_stood.get(open, ""))
	if here != "":
		if crew:
			var m: Dictionary = _sat[open.get_slice(":", 1).to_int()]
			_tag(head, "Send %s back to the hall" % m["name"], func() -> void: _do("benchCrew", [m["id"]], Sound.plip))
		else:
			_tag(head, "Take it off", func() -> void: _do("saveEquippedRaidItems", [_without(here)], Sound.plip))
	_tag(head, "Done", func() -> void: step_back())
	var sc: ScrollContainer = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	v.add_child(sc)
	# (It runs to the screen's edges, so no glow is cut off beside the first.)
	var in_from: MarginContainer = MarginContainer.new()
	in_from.add_theme_constant_override("margin_left", int(Side.LEFT))
	in_from.add_theme_constant_override("margin_right", int(Side.LEFT))
	sc.add_child(in_from)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	in_from.add_child(row)
	if crew:
		_crew_tiles(row)
	else:
		_item_tiles(row, here)
	if row.get_child_count() == 0:
		var none: Label = Side.word(row, "Nobody aboard yet. Hire a crew at the Crew Hall." if crew else "Nothing in the hold fits here. Raid crates and the caches out on the water fill it.", 24, Side.soft(true), false, "read")
		none.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	elif get_viewport().gui_get_focus_owner() != null or sheet._refocus:
		(row.get_child(0) as Control).grab_focus.call_deferred()


func _tag(on: Control, t: String, press: Callable) -> void:
	var b: Side.Tag = Side.Tag.new(t, true, true, true)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(press)
	on.add_child(b)


func _tile(row: HBoxContainer, on: bool, tex: Texture2D, name: String, sub: String, shine: String, tell: Callable, then: Callable, press: Callable) -> Side.Row:
	var r: Side.Row = Side.tile(sheet._field, row, 196.0, 186.0, on, tex, name, sub)
	if shine != "":
		Side.shine(r.get_meta("pic") as Control, shine, on)
	r.pressed.connect(func() -> void:
		Rumble.tap(8)
		press.call())
	for sig: Signal in [r.mouse_entered, r.focus_entered]:
		sig.connect(func() -> void:
			sheet._say("")
			_tell(tell.call())
			_compare({} if on else then.call()))
	for sig: Signal in [r.mouse_exited, r.focus_exited]:
		sig.connect(func() -> void:
			_tell("")
			_compare({}))
	return r


# ── The crew ──────────────────────────────────────────────────────────────────

func _crew_tiles(row: HBoxContainer) -> void:
	var seat: int = open.get_slice(":", 1).to_int()
	var list: Array = _roster.duplicate()
	var here: Dictionary = Js.obj(_sat.get(seat))
	if not here.is_empty():
		list.erase(here)
		list.push_front(here)
	# Whoever is busy elsewhere stands last, and says why.
	var busy: Dictionary = {}
	for c: Dictionary in Crew.live(sheet.session.store):
		var why: String = Crew._reassign_error(sheet.session.store, sheet.session.uid, c)
		if why != "":
			busy[float(c["id"])] = why
	list = list.filter(func(m: Dictionary) -> bool: return not busy.has(float(m["id"]))) + list.filter(func(m: Dictionary) -> bool: return busy.has(float(m["id"])))
	for m: Dictionary in list:
		var why: String = str(busy.get(float(m["id"]), ""))
		var at: Variant = m.get("raidSlot")
		var on: bool = at != null and int(at) == seat
		var sub: String = "Level %d" % Crew.level(Js.num(m.get("xp")))
		if at != null:
			sub = _place_name("crew:%d" % int(at))
		elif why != "":
			sub = "Busy"
		var r: Side.Row = _tile(row, on, GunwharfSheet._face(m), str(m["name"]), sub, GunwharfSheet._crew_shine(m, _skins),
			func() -> String: return "%s, level %d. %s" % [m["name"], Crew.level(Js.num(m.get("xp"))), _crew_words(m) if why == "" else why],
			func() -> Dictionary: return _trial(func(db: CaptainStore) -> void: Crew.assign(db, sheet.session.uid, float(m["id"]), "raid", float(seat))),
			func() -> void:
				if on:
					step_back()
				else:
					_do("assignToRaid", [m["id"], float(seat)], Sound.knock))
		if why != "" and not on:
			r.modulate.a = 0.45


# ── Her items ─────────────────────────────────────────────────────────────────

func _with_last(l: Array) -> Array:
	return l + ([_last] if _last != "" else [])


func _without(id: String) -> Array:
	return _with_last(_normal).filter(func(x: Variant) -> bool: return str(x) != id)


## What is on her with id at the place that is open, and what comes off for it.
func _with(id: String) -> Array:
	if open == "last":
		return [_normal + [id], [_last] if _last != "" else []]
	var k: int = open.get_slice(":", 1).to_int()
	var off: Array = [_normal[k]] if k < _normal.size() else []
	for x: Variant in Armory.conflicts(id, _normal):
		if not off.has(x):
			off.append(x)
	var next: Array = _normal.duplicate()
	if k < next.size():
		next[k] = id
	else:
		next.append(id)
	return [_with_last(next.filter(func(x: Variant) -> bool: return not off.has(x))), off]


func _item_tiles(row: HBoxContainer, here: String) -> void:
	var held: Array = Js.list(sheet._p.get("raid_items"))
	var hold: Array = []
	for id: Variant in held:
		if not hold.has(id) and not _normal.has(str(id)) and str(id) != _last and GunwharfSheet._is_finale(id) == (open == "last"):
			hold.append(str(id))
	hold.sort_custom(func(a: String, b: String) -> bool: return SideMenu.item_name(a) < SideMenu.item_name(b))
	if here != "":
		hold.push_front(here)
	for id: String in hold:
		var on: bool = id == here
		var g: int = sheet._item_grade(id)
		var n: int = held.count(id)
		var w: Array = _with(id)
		_tile(row, on, SideMenu.item_tex(id), SideMenu.item_name(id), "On her now" if on else ("%d held" % n if n > 1 else ("+%d" % g if g > 0 else "")), SideMenu.item_shine(id),
			func() -> String:
				var off: Array = [] if on else (w[1] as Array).map(func(x: Variant) -> String: return SideMenu.item_name(str(x)))
				return "%s. %s%s" % [_item_name(id), _item_words(id), "" if off.is_empty() else " %s." % (GunwharfSheet._and(Array(off, TYPE_STRING, "", null)) + (" comes off" if off.size() == 1 else " come off"))],
			func() -> Dictionary: return _trial(func(db: CaptainStore) -> void: Armory.save_equipped(db, sheet.session.uid, w[0])),
			func() -> void:
				if on:
					step_back()
				else:
					_do("saveEquippedRaidItems", [w[0]], Sound.clunk))


# ── Done ──────────────────────────────────────────────────────────────────────

## The rules' call; then, if this place was empty, on to the next empty one.
func _do(op: String, args: Array, good: Callable) -> void:
	var filled: bool = not _stood.has(open)
	var mine: String = open
	var r: Variant = await sheet.session.act(op, args)
	sheet.session.persist()
	if not is_inside_tree():
		return
	if sheet._refused(r):
		Sound.slack()
		_tell("")
		return
	good.call()
	if op == "saveEquippedRaidItems" and good == Callable(Sound.clunk):
		_rig.heel = 0.02
	sheet._refocus = true
	sheet._paint()
	sheet._refocus = false
	if filled:
		for k: String in _spots:
			if k != mine and k.get_slice(":", 0) == mine.get_slice(":", 0) and not _stood.has(k):
				var first: String = k
				# (The crew are laid from the stern: the lowest seat first.)
				for o: String in _spots:
					if o.get_slice(":", 0) == k.get_slice(":", 0) and not _stood.has(o) and o.get_slice(":", 1).to_int() < first.get_slice(":", 1).to_int():
						first = o
				open = first
				for o: String in _spots:
					(_spots[o] as Spot).light(o == open, true)
				_lay_tray()
				_tell("")
				return


# ── A place ───────────────────────────────────────────────────────────────────

## One place on her: whoever or whatever is there, or a faint plus.
class Spot:
	extends Button
	var key: String
	var item: bool
	var lit: bool = false
	var pic: TextureRect = null
	var _hot: float = 0.0
	var _tw: Tween
	static var _painted: Dictionary = {}

	func _init(k: String, room: Vector2, is_item: bool) -> void:
		key = k
		item = is_item
		size = room
		custom_minimum_size = room
		flat = true
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		for sig: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
			sig.connect(_warm)

	## At this point of her picture: by its foot, or by its middle.
	func stand(at: Vector2, to: float, by_foot: bool) -> void:
		scale = Vector2.ONE * to
		position = at - Vector2(size.x * 0.5, size.y if by_foot else size.y * 0.5) * to

	func _put(tex: Texture2D, room: Vector2, shine: String) -> void:
		pic = Side.picture(self, tex, room.y, room.x)
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		pic.size = room
		pic.position = Vector2((size.x - room.x) * 0.5, size.y - room.y)
		pic.pivot_offset = Vector2(room.x * 0.5, room.y if not item else room.y * 0.5)
		if shine != "":
			Side.shine(pic, shine)
		_settle()

	## Sized by what is painted, not by the card's clear margins.
	func show_crew(tex: Texture2D, big: float, shine: String) -> void:
		if tex == null:
			return
		if not _painted.has(tex.resource_path):
			var img: Image = tex.get_image()
			if img.is_compressed():
				img.decompress()
			_painted[tex.resource_path] = Rect2(img.get_used_rect())
		var r: Rect2 = _painted[tex.resource_path]
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = tex
		at.region = r
		_put(at, r.size * minf(big / r.size.y, big * 1.3 / r.size.x), shine if shine in ["legendary", "chase"] else "")

	func show_item(tex: Texture2D) -> void:
		_put(tex, size * 0.94, "")

	## The one that is open; the others stand back in the shade.
	func light(on: bool, any: bool) -> void:
		lit = on
		modulate = Color(0.58, 0.62, 0.66) if any and not on else Color.WHITE
		_warm()

	func _warm() -> void:
		if not is_inside_tree():
			return
		if _tw != null:
			_tw.kill()
		_tw = create_tween()
		_tw.tween_method(func(k: float) -> void:
			_hot = k
			_settle()
			queue_redraw(), _hot, 1.0 if lit or is_hovered() or has_focus() else 0.0, 0.12)

	func _settle() -> void:
		if pic != null:
			pic.scale = Vector2.ONE * (1.0 + 0.09 * _hot)
			pic.self_modulate = Color.WHITE.lerp(Color(1.12, 1.12, 1.1), _hot)

	## A hop onto the deck, or set hard against her side.
	func come_aboard() -> void:
		if pic == null:
			return
		var home: Vector2 = pic.position
		var tw: Tween = pic.create_tween().set_parallel()
		pic.modulate.a = 0.0
		tw.tween_property(pic, "modulate:a", 1.0, 0.1)
		if item:
			pic.scale = Vector2.ONE * 1.7
			pic.rotation = -0.3
			tw.tween_property(pic, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			tw.tween_property(pic, "rotation", 0.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		else:
			pic.position = home + Vector2(-60, -90)
			tw.tween_property(pic, "position:x", home.x, 0.34)
			tw.tween_property(pic, "position:y", home.y, 0.46).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		if item:
			# A little shade on the planks, so whatever is there stands off them.
			var s: Vector2 = size * 0.72
			draw_texture_rect(FxSheet.glow(), Rect2(c - s, s * 2.0), false, Color(0.04, 0.03, 0.03, 0.62))
		if lit or _hot > 0.0:
			var w: Vector2 = size * 0.86
			draw_texture_rect(FxSheet.glow(), Rect2(c - w, w * 2.0), false, Color(SideMenu.LAMP, 0.42 * _hot))
		if pic == null:
			var arm: float = minf(size.x, size.y) * (0.2 if item else 0.17)
			var at: Vector2 = c + Vector2(0, 0 if item else -size.y * 0.02)
			for o: Array in [[Color(Side.OUTLINE, 0.45), 11.0, 2.5], [Color(Side.ink(true), 0.62 + 0.38 * _hot), 5.5, 0.0]]:
				var a: float = arm + float(o[2])
				draw_line(at - Vector2(a, 0), at + Vector2(a, 0), o[0], o[1])
				draw_line(at - Vector2(0, a), at + Vector2(0, a), o[0], o[1])


## The tray itself: a sheet of the night paper, cut a little askew.
class Tray:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _draw() -> void:
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in 33:
			var u: float = i / 32.0
			pts.append(Vector2(size.x * u, 8.0 - 8.0 * u + sin(u * 11.0) * 2.2 + sin(u * 31.0) * 1.0))
		pts.append(Vector2(size.x, size.y))
		pts.append(Vector2(0, size.y))
		draw_colored_polygon(pts, Side.paper(true))
		draw_polyline(pts.slice(0, 33), Side.paper(true), 1.5, true)
