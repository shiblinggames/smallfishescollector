class_name FitOut
extends Control
## YOUR SHIP, FITTED OUT (Kong, 2026-12-29: equipping items and raid parties
## "feel too much like every other menu"): the Gunwharf's one tab with no list.
## Your own ship stands in the water at the left, and beside her two sections:
## the raid party, the right hand biggest, and her items. (Not on her picture:
## he found that "too jumbled".) An empty place is a faint plus. Press a place
## and what fits there slides up from the bottom: held over, it says what it
## does and what your ship would come to; pressed, it goes on. Every change is
## the rules' own call.
##
## Kong, later that day, of items on both sides: "could be more intuitive". So
## it opens from the Ship button anywhere at sea; every item says what it does
## on its own tile, by kind, the new ones first; held over, it says what is
## gained in green and what is lost in red; and one just won comes in hand.
##
## SETUPS (core/raid_setups.gd) stand over the two sections: the party and items
## on her now saved under a name, and put back with one press.
const KINDS: Array = [["all", "All"], ["damage", "Damage"], ["defense", "Defense"], ["ailments", "Ailments"], ["charge", "Charges"]]
## A kind's colour on the night paper (its tab and its words).
const TINT: Dictionary = { "damage": Color(1.0, 0.77, 0.50), "defense": Color(0.62, 0.82, 1.0), "ailments": Color(0.82, 0.71, 1.0), "charge": Color(0.60, 0.93, 0.83) }

## How wide each ship stands on the screen (HullViews).
const WIDE: Dictionary = { "sloop": 390.0, "schooner": 420.0, "brigantine": 470.0, "galleon": 510.0, "man-o-war": 550.0 }
const HAND: float = 138.0
const CREW: float = 112.0
const MOUNT: float = 108.0
## Where the two sections stand, and how much room there is across.
const LEFT_AT: float = 770.0
const ROOM: float = 770.0
## Where she meets the water, with the tray away and with it up.
const WATER: float = 690.0
const WATER_UP: float = 462.0
const SIDE_AT: float = 196.0
const SIDE_UP: float = 82.0
const TRAY: float = 344.0
const FIGURES: Array = [["hull", "Hull"], ["damage", "Average hit"], ["dodge", "Dodge"], ["fortune", "Fortune"]]

var sheet: GunwharfSheet
## The place pressed: "crew:2", "item:0", "last", or "" with the tray away.
var open: String = ""
var _world: Node2D
var _rig: HullRig
var _name: String = "sloop"
var _zoom: float = 1.0
var _side: Control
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
var _under: Label
var _tray_gain: Label
var _tray_lose: Label
## An item in hand with every mount taken: press the mount it goes on.
var hand: String = ""
## Which kind of item the tray shows, and what came aboard since last looked.
var _kind: String = "all"
var _new: Array = []
var _looked: bool = false
## The words under what is mounted (away while the tray is up).
var _labels: Array = []
## The setups' words: "" as they stand, "new" naming one, "edit" the one on.
var _naming: String = ""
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
	# Over the dark band, not under it: the setups stand that high.
	move_child(_side, -1)
	_top = Control.new()
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top)
	_top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_foot()
	refresh()
	modulate.a = 0.0
	Motion.ease_fade(create_tween(), self, "modulate:a", 1.0, 0.2)
	if sheet.fit_item != "":
		take_in_hand(sheet.fit_item)
		sheet.fit_item = ""


## What was looked at in the tray is not new any more.
func _exit_tree() -> void:
	if _looked:
		_looked = false
		sheet.session.act("seeRaidItems", [false])
		sheet.session.persist()


## An item to fit: straight to the place it would go, or, with every mount
## taken, in hand until one is pressed.
func take_in_hand(id: String) -> void:
	if not Js.list(sheet._p.get("raid_items")).has(id) or _normal.has(id) or id == _last:
		return
	if GunwharfSheet._is_finale(id):
		if Armory.finale_mount(sheet._p):
			show_place("last")
		return
	var off: Array = Armory.conflicts(id, _normal)
	if not off.is_empty():
		show_place("item:%d" % _normal.find(off[0]))
	elif _normal.size() < Armory.slots(sheet._p):
		show_place("item:%d" % _normal.size())
	else:
		hand = id
		_lay_places()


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
	_world = Node2D.new()
	_zoom = float(WIDE[_name]) / HullViews.size(_name).x
	_world.position = Vector2(get_viewport_rect().size.x * 0.245, WATER)
	add_child(_world)
	_rig = HullRig.new()
	_rig.tex = tex
	_rig.rough = 0.35
	_world.add_child(_rig)
	_side = Control.new()
	_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.position = Vector2(LEFT_AT, SIDE_AT)
	add_child(_side)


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
	_new = Armory.unseen(sheet._p)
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


# ── The two sections ──────────────────────────────────────────────────────────

func _lay_places() -> void:
	for c: Node in _side.get_children():
		_side.remove_child(c)
		c.queue_free()
	_spots.clear()
	_labels.clear()
	var was: Dictionary = _stood
	_stood = {}
	_section("Raid party", 0.0)
	var seats: int = Crew.party_slots(sheet._p)
	var step: float = minf(CREW + 24.0, (ROOM - HAND - 14.0) / maxf(1.0, seats - 1))
	for k: int in seats:
		var m: Dictionary = Js.obj(_sat.get(k))
		var big: float = HAND if k == 0 else minf(CREW, step - 12.0)
		var sp: Spot = Spot.new("crew:%d" % k, Vector2(big, big), false)
		_side.add_child(sp)
		sp.position = Vector2(0.0 if k == 0 else HAND + 14.0 + step * (k - 1), 46.0 + HAND - big)
		if not m.is_empty():
			sp.show_crew(GunwharfSheet._face(m), big, GunwharfSheet._crew_shine(m, _skins))
			_stood[sp.key] = str(m["id"])
			var l: Label = Side.fit(Side.word(_side, str(m["name"]), 21, Side.ink(true), true, "read"), maxf(big, step - 4.0) if k > 0 else big, 21, 16)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.size.x = big
			l.position = Vector2(sp.position.x, 46.0 + HAND + 2.0)
		_wire(sp, was)
	_section("Items", 224.0)
	var n: int = Armory.slots(sheet._p)
	var all: int = n + (1 if Armory.finale_mount(sheet._p) else 0)
	var wide: float = minf(190.0, ROOM / all)
	for k: int in all:
		var last: bool = k == n
		var id: String = _last if last else (str(_normal[k]) if k < _normal.size() else "")
		var sp: Spot = Spot.new("last" if last else "item:%d" % k, Vector2.ONE * minf(MOUNT, wide - 14.0), true)
		_side.add_child(sp)
		sp.position = Vector2(wide * k + (wide - 14.0 - sp.size.x) * 0.5, 268.0)
		if id != "":
			sp.show_item(SideMenu.item_tex(id), SideMenu.item_shine(id))
			_stood[sp.key] = id
			_under_item(id, wide * k, wide - 14.0)
		_wire(sp, was)
	if hand != "":
		_lay_hand()
	_lay_setups()


# ── Setups ────────────────────────────────────────────────────────────────────

func _lay_setups() -> void:
	var all: Array = RaidSetups.list(sheet._p)
	var now: Dictionary = RaidSetups.current(sheet.session.store, sheet.session.uid)
	if all.is_empty() and now["crew"].is_empty() and now["items"].is_empty():
		return
	var last: int = RaidSetups.last_used(sheet._p)
	var on: int = last if last >= 0 and RaidSetups.same(all[last], now) else -1
	for i: int in all.size():
		if on < 0 and RaidSetups.same(all[i], now):
			on = i
	if _naming == "edit" and on < 0:
		_naming = ""
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 22)
	row.add_theme_constant_override("v_separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.add_child(row)
	row.position = Vector2(0, -88)
	row.custom_minimum_size.x = ROOM
	row.size.x = ROOM
	row.visible = open == "" and hand == ""
	_labels.append(row)
	if _naming != "":
		_name_setup(row, on)
		return
	for i: int in all.size():
		var b: Side.Say = Side.Say.new(str(all[i]["name"]), 25, Side.ink(true) if i == on else Color(Side.soft(true), 0.95), Side.ink(true))
		b.under = i == on
		b.add_theme_constant_override("outline_size", 6)
		b.add_theme_color_override("font_outline_color", Color(Side.OUTLINE, 0.75))
		b.pressed.connect(_use_setup.bind(i))
		for sig: Signal in [b.mouse_entered, b.focus_entered]:
			sig.connect(func() -> void:
				_tell(_setup_words(all[i], now) if i != on else "%s is on your ship now." % all[i]["name"])
				_compare({} if i == on else _trial(func(db: CaptainStore) -> void: RaidSetups.use(db, sheet.session.uid, i))))
		for sig: Signal in [b.mouse_exited, b.focus_exited]:
			sig.connect(func() -> void:
				_tell("")
				_compare({}))
		row.add_child(b)
	if on >= 0:
		_tag(row, "Rename or remove", _set_naming.bind("edit"))
		return
	if now["crew"].is_empty() and now["items"].is_empty():
		return
	if last >= 0:
		_tag(row, "Save changes to %s" % all[last]["name"], func() -> void: _setup_do("keepSetup", [float(last), ""]))
	if all.size() < RaidSetups.MOST:
		_tag(row, "Save this setup" if all.is_empty() else "Save as new", _set_naming.bind("new"))


func _set_naming(how: String) -> void:
	_naming = how
	_lay_places()
	_tell("")


## A name for it, in the setups' place.
func _name_setup(row: HFlowContainer, on: int) -> void:
	var edit: bool = _naming == "edit"
	var field: LineEdit = Side.write(RaidSetups.LONG, "Name this setup")
	if edit:
		field.text = str(RaidSetups.list(sheet._p)[on]["name"])
	row.add_child(field)
	var save: Callable = func() -> void: _setup_do("nameSetup" if edit else "keepSetup", [float(on) if edit else -1.0, field.text])
	field.text_submitted.connect(func(_t: String) -> void: save.call())
	_tag(row, "Rename" if edit else "Save", save)
	if edit:
		_tag(row, "Remove", func() -> void: _setup_do("dropSetup", [float(on)]))
	_tag(row, "Never mind", _set_naming.bind(""))
	field.grab_focus.call_deferred()
	field.select_all.call_deferred()


func _setup_do(op: String, args: Array) -> void:
	_naming = ""
	await _do(op, args, Sound.plip)


func _use_setup(i: int) -> void:
	Rumble.tap(8)
	var r: Variant = await sheet.session.act("useSetup", [float(i)])
	sheet.session.persist()
	if not is_inside_tree():
		return
	var bad: bool = sheet._refused(r)
	if bad:
		Sound.slack()
	else:
		Sound.clunk()
		_rig.heel = 0.02
		var left: Array = Js.list(Js.obj(r).get("left"))
		if not left.is_empty():
			sheet._say(" ".join(PackedStringArray(left)))
	sheet._paint()


## Who and what a setup would bring aboard.
func _setup_words(s: Dictionary, now: Dictionary) -> String:
	var there: Array = Js.list(now["crew"]).map(func(c: Dictionary) -> float: return float(c["id"]))
	var come: Array = []
	for c: Dictionary in Js.list(s.get("crew")):
		if not there.has(float(c["id"])):
			come.append(str(c["name"]))
	for id: Variant in Js.list(s.get("items")):
		if not Js.list(now["items"]).has(id):
			come.append(SideMenu.item_name(str(id)))
	return "Brings aboard %s." % GunwharfSheet._and(Array(come, TYPE_STRING, "", null)) if not come.is_empty() else "The same crew and items, with fewer aboard or in other seats."


## Its name and the first thing it does, under a mounted item.
func _under_item(id: String, x: float, w: float) -> void:
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.add_child(v)
	v.position = Vector2(x, 268.0 + MOUNT + 2.0)
	v.custom_minimum_size.x = w
	v.size.x = w
	Side.fit(Side.word(v, _item_name(id), 21, Side.ink(true), true, "title", true), w * 1.6, 21 if w > 130.0 else 18, 15)
	var does: Array = Forge.brief(id, sheet._item_grade(id))
	if not does.is_empty():
		var l: Label = Side.word(v, str(does[0]), 24, _tint(id), true, "read", true)
		l.add_theme_font_size_override("font_size", 19)
	v.visible = open == "" and hand == ""
	_labels.append(v)


func _tint(id: String) -> Color:
	var k: Array = Armory.kinds(id)
	return Side.ink(true) if k.is_empty() else TINT[k[0]]


## The item in hand, under the mounts, and what to do with it.
func _lay_hand() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.add_child(row)
	row.position = Vector2(0, 406.0)
	var p: TextureRect = Side.picture(row, SideMenu.item_tex(hand), 120.0, 120.0)
	Side.shine(p, SideMenu.item_shine(hand))
	var v: VBoxContainer = VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(v)
	for o: Array in [[_item_name(hand), 32, "title", Side.ink(true)], [", ".join(PackedStringArray(Forge.brief(hand, sheet._item_grade(hand)).slice(0, 2))), 24, "read", _tint(hand)], ["Press the mount it should go on.", 24, "read", Side.soft(true)]]:
		var l: Label = Side.word(v, o[0], o[1], o[3], true, o[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		Side.fit(l, 460.0, o[1], 19)
	_tag(row, "Not now", func() -> void: step_back())


func _section(t: String, y: float) -> void:
	Side.word(_side, t, 32, Side.ink(true), true).position = Vector2(0, y)


func _wire(sp: Spot, was: Dictionary) -> void:
	_spots[sp.key] = sp
	sp.light(sp.key == open, open != "")
	sp.pressed.connect(func() -> void:
		Rumble.tap(8)
		if hand != "" and sp.key.begins_with("item"):
			var next: Array = _with(hand, sp.key)[0]
			hand = ""
			_do("saveEquippedRaidItems", [next], Sound.clunk)
			return
		show_place("" if open == sp.key else sp.key))
	for sig: Signal in [sp.mouse_entered, sp.focus_entered]:
		sig.connect(func() -> void:
			if hand != "" and sp.key.begins_with("item"):
				var w: Array = _with(hand, sp.key)
				var d: Array = Forge.swap(w[1], hand, _grades())
				_tell("%s comes off.%s%s" % [_and_names(w[1]), " You gain %s." % ", ".join(PackedStringArray(d[0])) if not d[0].is_empty() else "", " You lose %s." % ", ".join(PackedStringArray(d[1])) if not d[1].is_empty() else ""])
				_compare(_trial(func(db: CaptainStore) -> void: Armory.save_equipped(db, sheet.session.uid, w[0])))
			elif open == "":
				_tell(_words_for(sp.key)))
	for sig: Signal in [sp.mouse_exited, sp.focus_exited]:
		sig.connect(func() -> void:
			if hand != "":
				_compare({})
			if open == "":
				_tell(""))
	# Just come aboard: a hop aboard, or bolted on.
	if not was.is_empty() and _stood.has(sp.key) and was.get(sp.key) != _stood[sp.key]:
		sp.come_aboard()


func _grades() -> Dictionary:
	return Js.obj(sheet._p.get("raid_item_grades"))


func _and_names(ids: Array) -> String:
	return GunwharfSheet._and(Array(ids.map(func(x: Variant) -> String: return SideMenu.item_name(str(x))), TYPE_STRING, "", null))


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
	var l: Array = [] if id == "borrowed_jaw" else Forge.brief(id, sheet._item_grade(id))
	return ", ".join(PackedStringArray(l)) + "." if not l.is_empty() else str(Armory.item(id).get("description", ""))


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
		one.custom_minimum_size.x = 310
		one.add_theme_constant_override("separation", -4)
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(one)
		# As she is, then (a choice held over) an arrow and what it would be.
		var pair: HBoxContainer = HBoxContainer.new()
		pair.alignment = BoxContainer.ALIGNMENT_CENTER
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_theme_constant_override("separation", 10)
		one.add_child(pair)
		var big: Label = Side.word(pair, "", 42, Side.ink(true), true)
		var arrow: Label = Side.word(pair, "→", 30, Side.ink(true), true)
		arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var next: Label = Side.word(pair, "", 42, Side.ink(true), true)
		var small: Label = Side.word(one, str(f[1]), 23, Side.ink(true), true, "read")
		small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_cells[f[0]] = { "big": big, "arrow": arrow, "next": next, "small": small }


static func totals(db: CaptainStore, uid: String) -> Dictionary:
	var seat: Dictionary = Battle.seat_for(db, uid)
	var r: Dictionary = Battle.shot_range(float(seat["shipMin"]), float(seat["power"]))
	return { "hull": float(seat["max"]), "damage": (float(r["hitMin"]) + float(r["pmax"])) / 2.0, "least": float(r["hitMin"]), "most": float(r["pmax"]), "dodge": float(seat["nav"]), "fortune": float(seat["fortune"]) }


func _write(key: String, x: float) -> void:
	_cells[key]["big"].text = Js.thousands(round(x))


func _set_now() -> void:
	var was: Dictionary = _now
	_now = totals(sheet.session.store, sheet.session.uid)
	for f: Array in FIGURES:
		var k: String = f[0]
		_write(k, _now[k])
		if was.has(k) and was[k] != _now[k]:
			Motion.count(_cells[k]["big"], was[k], _now[k], func(x: float) -> void: _write(k, x))
	_compare({})


## What each number would turn into: "44 -> 52", the new one green or red
## (Kong, 2026-12-29, of "Dodge, 8 more": "confusing and not intuitive"). One
## that stays the same says nothing. Damage is the average plain hit (any from
## the least to the most is as likely), the range once, in its label: two ranges
## side by side were "still kinda weird", the most alone "one side of the story".
## {} for as she is.
func _compare(then: Dictionary) -> void:
	for f: Array in FIGURES:
		var k: String = f[0]
		var c: Dictionary = _cells[k]
		var was: String = Js.thousands(round(_now[k]))
		var to: String = was if then.is_empty() else Js.thousands(round(then[k]))
		c["arrow"].visible = to != was
		c["next"].visible = to != was
		c["next"].text = to
		var up: bool = not then.is_empty() and float(then[k]) > float(_now[k])
		c["next"].add_theme_color_override("font_color", SideMenu.GOOD if up else SideMenu.BAD)
		c["big"].add_theme_color_override("font_color", Side.ink(true) if to == was else Side.soft(true))
		if k == "damage":
			var of: Dictionary = _now if then.is_empty() else then
			c["small"].text = "%s, %d to %d" % [f[1], int(of["least"]), int(of["most"])]


## Your ship with this done to a copy of the save.
func _trial(change: Callable) -> Dictionary:
	var db: CaptainStore = CaptainStore.new(sheet.session.store.save.duplicate(true))
	change.call(db)
	return totals(db, sheet.session.uid)


## [gained, lost, what comes off] for an item held over, in the tray.
func _weigh(d: Array) -> void:
	_tray_told.visible = false
	_tray_gain.visible = not d[0].is_empty()
	_tray_gain.text = "+  " + ",  ".join(PackedStringArray(d[0]))
	_tray_lose.visible = not d[1].is_empty()
	_tray_lose.text = "−  " + ",  ".join(PackedStringArray(d[1]))
	if d[0].is_empty() and d[1].is_empty():
		_tray_told.visible = true
		_tray_told.text = "Does the same as what is there now."


func _tell(said: Variant) -> void:
	if _tray_gain != null and is_instance_valid(_tray_gain):
		_tray_gain.visible = false
		_tray_lose.visible = false
		_tray_told.visible = true
	if said is Array:
		# (The tray can be gone by now: closed with the pointer still on a tile.)
		if _tray_gain != null and is_instance_valid(_tray_gain):
			_weigh(said)
		return
	var t: String = said
	if t == "":
		if sheet._note != "":
			t = sheet._note
		elif open == "" and _sat.is_empty():
			t = "The fog lifts once your right hand is seated."
	var l: Label = _told if open == "" or _tray_told == null else _tray_told
	_told.text = ""
	l.text = t
	if l == _told:
		Side.fit(l, get_viewport_rect().size.x - 120.0, 24, 17)
	l.add_theme_color_override("font_color", sheet._note_col if sheet._note != "" and t == sheet._note else Side.ink(true))


# ── What fits there ───────────────────────────────────────────────────────────

func show_place(key: String) -> void:
	sheet._say("")
	var held: bool = hand != "" or _naming != ""
	hand = ""
	_naming = ""
	open = key
	if held:
		_lay_places()
	for v: Control in _labels:
		v.visible = key == ""
	_kind = "all"
	for k: String in _spots:
		(_spots[k] as Spot).light(k == key, key != "")
	_compare({})
	_lay_tray()
	_tell("")
	if key != "":
		Sound.page()


## Esc: the tray away first.
func step_back() -> bool:
	if _naming != "":
		_set_naming("")
		return true
	if hand != "":
		hand = ""
		_lay_places()
		_compare({})
		_tell("")
		return true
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
	_tray_gain = null
	_tray_lose = null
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
	# With the tray up she stands farther off, whole, clear of the tabs.
	var high: float = HullViews.size(_name).y * _zoom
	var z: Vector2 = Vector2(_zoom, _zoom * Chart.GROUND) * (minf(1.0, 340.0 / high) if up else 1.0)
	if _foot.position.y == 0.0:
		_world.position.y = water
		_world.scale = z
		_side.position.y = SIDE_UP if up else SIDE_AT
		_foot.position.y = foot
		return
	_tw = create_tween().set_parallel()
	Motion.ease_rise(_tw, _world, "position:y", water, 0.32)
	Motion.ease_rise(_tw, _world, "scale", z, 0.32)
	Motion.ease_rise(_tw, _side, "position:y", SIDE_UP if up else SIDE_AT, 0.32)
	Motion.ease_rise(_tw, _foot, "position:y", foot, 0.32)
	if up:
		Motion.ease_rise(_tw, _tray, "position:y", tall - TRAY, 0.32)


func _fill_tray() -> void:
	var v: VBoxContainer = VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 16
	v.offset_bottom = -44
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tray.add_child(v)
	var head: HBoxContainer = HBoxContainer.new()
	head.custom_minimum_size.y = 62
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
	_under = Side.word(names, under if crew else "Press one to mount it.", 21, Side.soft(true), false, "read")
	var says: VBoxContainer = VBoxContainer.new()
	says.alignment = BoxContainer.ALIGNMENT_CENTER
	says.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	says.add_theme_constant_override("separation", 0)
	says.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(says)
	_tray_told = Side.word(says, "", 22, Side.ink(true), false, "read", true)
	_tray_gain = Side.word(says, "", 22, SideMenu.GOOD, false, "read", true)
	_tray_lose = Side.word(says, "", 22, SideMenu.BAD, false, "read", true)
	for l: Label in [_tray_gain, _tray_lose]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.visible = false
	var here: String = str(_stood.get(open, ""))
	if here != "":
		if crew:
			var m: Dictionary = _sat[open.get_slice(":", 1).to_int()]
			_tag(head, "Send %s back to the hall" % m["name"], func() -> void: _do("benchCrew", [m["id"]], Sound.plip))
		else:
			_tag(head, "Take it off", func() -> void: _do("saveEquippedRaidItems", [_without(here)], Sound.plip))
	_tag(head, "Done", func() -> void: step_back())
	if not crew and open != "last":
		_kind_tabs(v)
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


## The kinds of item in the hold, each in its colour with how many.
func _kind_tabs(v: VBoxContainer) -> void:
	var edge: MarginContainer = MarginContainer.new()
	edge.add_theme_constant_override("margin_left", int(Side.LEFT))
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(edge)
	var all: Array = _in_hold()
	var opts: Array = []
	for o: Array in KINDS:
		var n: int = all.size() if o[0] == "all" else all.filter(func(id: String) -> bool: return Armory.kinds(id).has(o[0])).size()
		if n > 0:
			opts.append([o[0], "%s %d" % [o[1], n]])
	var tabs: HFlowContainer = sheet._field.tabs(edge, opts, _kind, func(k: Variant) -> void:
		_kind = str(k)
		sheet._refocus = get_viewport().gui_get_focus_owner() != null
		_lay_tray()
		_tell("")
		sheet._refocus = false, 21)
	for b: Node in tabs.get_children():
		var k: String = str(b.get_meta("key"))
		var col: Color = TINT.get(k, Side.ink(true))
		(b as Button).add_theme_color_override("font_color", col if k == _kind else Color(col, 0.72))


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
func _with(id: String, at: String = open) -> Array:
	if at == "last":
		return [_normal + [id], [_last] if _last != "" else []]
	var k: int = at.get_slice(":", 1).to_int()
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


## What could go on the open place: the new first, then kind by kind, the
## rarest first in each.
func _in_hold() -> Array:
	var hold: Array = []
	for id: Variant in Js.list(sheet._p.get("raid_items")):
		if not hold.has(str(id)) and not _normal.has(str(id)) and str(id) != _last and GunwharfSheet._is_finale(id) == (open == "last"):
			hold.append(str(id))
	var kinds: Array = Armory.FOR.keys()
	var rank: Callable = func(id: String) -> Array:
		var k: Array = Armory.kinds(id)
		return [0 if _new.has(id) else 1, kinds.find(k[0]) if not k.is_empty() else 9, 0 if Armory.item(id).get("rarity") == "legendary" else 1, SideMenu.item_name(id)]
	hold.sort_custom(func(a: String, b: String) -> bool: return rank.call(a) < rank.call(b))
	return hold


func _item_tiles(row: HBoxContainer, here: String) -> void:
	_looked = true
	var held: Array = Js.list(sheet._p.get("raid_items"))
	var hold: Array = _in_hold().filter(func(id: String) -> bool: return _kind == "all" or Armory.kinds(id).has(_kind))
	if here != "":
		hold.push_front(here)
	for id: String in hold:
		var on: bool = id == here
		var g: int = sheet._item_grade(id)
		var n: int = held.count(id)
		var w: Array = _with(id)
		var r: Side.Row = _tile(row, on, SideMenu.item_tex(id), SideMenu.item_name(id), "", SideMenu.item_shine(id),
			func() -> Variant:
				_under.text = "On your ship now." if on else ("In place of %s." % _and_names(w[1]) if not w[1].is_empty() else "Goes on the empty mount.")
				return _item_words(id) if on else Forge.swap(w[1], id, _grades()),
			func() -> Dictionary: return _trial(func(db: CaptainStore) -> void: Armory.save_equipped(db, sheet.session.uid, w[0])),
			func() -> void:
				if on:
					step_back()
				else:
					_do("saveEquippedRaidItems", [w[0]], Sound.clunk))
		# What it does, the first two things, in its kind's colour.
		var does: Array = Forge.brief(id, g)
		var col: Color = _tint(id)
		var lines: VBoxContainer = (r.get_meta("pic") as Control).get_parent()
		for i: int in mini(2, does.size()):
			var t: String = str(does[i]) if i == 0 or does.size() == 2 else "and %d more" % (does.size() - 1)
			var l: Label = Side.fit(Side.give(Side.word(lines, t, 20, col.darkened(0.62) if on else (col if i == 0 else Side.soft(true)), false, "read")), 184.0, 20, 15)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for o: Array in [["On" if on else ("New" if _new.has(id) else ""), 0, Paper.NIGHT_GOLD if not on else r.ink()], [("+%d" % g if g > 0 else "") + (" x%d" % n if n > 1 else ""), 1, r.ink()]]:
			if o[0] != "":
				var m: Label = Side.word(r, str(o[0]).strip_edges(), 20, o[2])
				m.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT if o[1] == 0 else Control.PRESET_TOP_RIGHT)
				m.grow_horizontal = Control.GROW_DIRECTION_END if o[1] == 0 else Control.GROW_DIRECTION_BEGIN
				m.offset_left = 9 if o[1] == 0 else -11
				m.offset_right = m.offset_left
				m.offset_top = 3


# ── Done ──────────────────────────────────────────────────────────────────────

## The rules' call; then, if this place was empty, on to the next empty one.
func _do(op: String, args: Array, good: Callable) -> void:
	var filled: bool = not _stood.has(open)
	var mine: String = open
	var r: Variant = await sheet.session.act(op, args)
	sheet.session.persist()
	if not is_inside_tree():
		return
	_compare({})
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
				open = k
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
		_put(at, r.size * minf(big / r.size.y, big / r.size.x), shine)

	func show_item(tex: Texture2D, shine: String) -> void:
		_put(tex, size * 0.94, shine)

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

	## A hop aboard, or bolted on.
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
