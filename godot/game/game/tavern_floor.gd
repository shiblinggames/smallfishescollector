class_name TavernFloor
extends Control
## THE TAVERN'S FLOOR (Kong, 2026-12-29, the last of the screens that "look
## like menu but shouldn't"): the room itself, no tabs and no list. The nine
## regulars stand at the bar; three tables in front are talking, and the fourth
## is your crew's. Press anyone and what they say, or where you stand with
## them, is in the tray along the bottom. The rules' calls and what is picked
## are the menu's own (game/tavern_room.gd).

const TRAY: float = 216.0
## Where the bar's top is on the screen, and in the painting.
const BAR: float = 316.0
const BAR_IN: float = 0.383
## The tables' tops.
const TABLE: float = 566.0
## How far down the table's picture its near rim is.
const RIM: float = 0.2

var menu: TavernRoom
var _room: Control
var _tray: FitOut.Tray
var _seats: Dictionary = {}
var _talk: Array = []


func _init(of: TavernRoom) -> void:
	menu = of
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var full: Vector2 = get_viewport_rect().size
	var wall: TextureRect = Side.picture(self, Skipper.tex("tavern_room.png"), 0.0)
	wall.stretch_mode = TextureRect.STRETCH_SCALE
	wall.size = full
	wall.position.y = BAR - BAR_IN * full.y
	_room = Control.new()
	_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_room)
	_room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tray = FitOut.Tray.new()
	add_child(_tray)
	_tray.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_tray.offset_bottom = TRAY + 40.0
	_tray.position.y = full.y
	Motion.ease_rise(_tray.create_tween(), _tray, "position:y", full.y - TRAY, 0.32)
	_seat_all()


# ── The room ──────────────────────────────────────────────────────────────────

func _seat_all() -> void:
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.position = Vector2(Side.LEFT, 14)
	v.custom_minimum_size.x = 700
	_room.add_child(v)
	Side.word(v, menu.heading, 52, Side.ink(true), true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var full: float = get_viewport_rect().size.x
	# At the bar.
	var known: Array = Folk.state(menu.session.store, menu.session.uid)
	var pitch: float = (full - 90.0) / known.size()
	for i: int in known.size():
		var r: Dictionary = known[i]
		var f: Dictionary = Folk.by_id(str(r["folkId"]))
		var face: Dictionary = Js.obj(f.get("face")).merged({ "mirrored": i % 2 == 0 }, true)
		var s: Seat = _seat(["folk", str(r["folkId"])], [face], 146.0, Vector2(45.0 + pitch * (i + 0.5), BAR))
		s.under(str(f.get("short", f["name"])), Folk.TIER_NAME[int(r["tier"])] if float(r["points"]) > 0.0 else "")
	# The three tables, and your crew's.
	_talk = Tavern.overheard(menu.session.uid, Clock.now_ms())
	var crew: Array = menu.crew()
	# A full Charter needs a longer table, and the others move up for it.
	var many: bool = crew.size() > 2
	var at: Array = [186.0, 506.0, 826.0] if many else [220.0, 584.0, 948.0]
	for i: int in _talk.size():
		var h: Dictionary = _talk[i]
		var two: bool = (h["say"] as Array).size() > 1
		var faces: Array = [TavernRoom._turned(h["faces"][0], 0), TavernRoom._turned(h["faces"][1], 1)] if two else [h["faces"][0]]
		var s: Seat = _seat(["talk", i], faces, 158.0, Vector2(at[i], TABLE + [0.0, 34.0, 6.0][i]))
		_table(s.position + s.foot, 326.0 if many else 370.0)
		s.talking = not menu.heard.has(str(h["say"][0]))
	var px: float = 118.0 if many else 158.0
	var mid: float = 1290.0 if many else 1346.0
	var step: float = px - 14.0 if many else px + 6.0
	for i: int in crew.size():
		var c: Dictionary = crew[i]
		var s: Seat = _seat(["crew", str(c["key"])], [TavernRoom._turned(c["face"], 0 if i < crew.size() / 2 else 1)], px, Vector2(mid + step * (i - (crew.size() - 1) / 2.0), TABLE + 14.0))
		s.over(str(c["name"]))
		s.ashore(not c["here"])
	_table(Vector2(mid, TABLE + (34.0 if many else 14.0)), 580.0 if many else 370.0)


func _seat(key: Array, faces: Array, px: float, at: Vector2) -> Seat:
	var s: Seat = Seat.new(faces, px, at)
	_room.add_child(s)
	_seats[str(key)] = s
	s.pressed.connect(func() -> void:
		Rumble.tap(8)
		Sound.page()
		menu.pick(key))
	return s


func _table(at: Vector2, w: float) -> void:
	var tex: Texture2D = Skipper.tex("tavern_table.png")
	var t: TextureRect = Side.picture(_room, tex, 0.0)
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.size = Vector2(w, 370.0 * tex.get_height() / tex.get_width())
	t.position = at - Vector2(w / 2.0, t.size.y * RIM)


# ── What is said ──────────────────────────────────────────────────────────────

func show_pick(key: Array) -> void:
	for k: String in _seats:
		(_seats[k] as Seat).light(k == str(key))
	for c: Node in _tray.get_children():
		_tray.remove_child(c)
		c.queue_free()
	var m: MarginContainer = MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.offset_top = 10
	m.offset_bottom = -44
	m.offset_left = Side.LEFT
	m.offset_right = -Side.LEFT
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tray.add_child(m)
	match str(key[0]):
		"talk":
			_overheard(m, int(key[1]))
		"folk":
			_regular(m, str(key[1]))
		"crew":
			_captain(m, str(key[1]))


## The talk, line by line the first time; each with who is saying it.
func _overheard(m: Control, i: int) -> void:
	var h: Dictionary = _talk[i]
	var says: Array = h["say"]
	var seat: Seat = _seats[str(["talk", i])]
	var first: bool = not menu.heard.has(str(says[0]))
	menu.heard[str(says[0])] = true
	seat.talking = false
	var v: VBoxContainer = VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	# Four or five lines sit closer, with smaller faces: the tray holds three.
	var many: int = says.size()
	var face: float = 150.0 if many == 1 else (78.0 if many < 4 else (58.0 if many == 4 else 52.0))
	v.add_theme_constant_override("separation", 4 if many < 4 else 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)
	for k: int in says.size():
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(row)
		var b: Control = Avatar.bust(TavernRoom._turned(h["faces"][k % 2], 0), face)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
		var l: Label = Side.word(row, "“%s”" % says[k], 27 if says.size() > 1 else 30, Side.ink(true), false, "read", true)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if not first:
			continue
		var tw: Tween = row.create_tween()
		if k > 0:
			row.modulate.a = 0.0
			tw.tween_interval(1.3 * k)
			tw.tween_property(row, "modulate:a", 1.0, 0.25)
		tw.tween_callback(seat.nod.bind(k % 2))


func _sides(m: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(row)
	return row


func _words(row: Control, grow: bool) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if grow:
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	return v


func _regular(m: Control, id: String) -> void:
	var f: Dictionary = Folk.by_id(id)
	var r: Dictionary = {}
	for o: Dictionary in Folk.state(menu.session.store, menu.session.uid):
		if str(o["folkId"]) == id:
			r = o
	var tier: int = int(r["tier"])
	var row: HBoxContainer = _sides(m)
	var a: VBoxContainer = _words(row, true)
	Side.word(a, str(f["name"]), 42, Side.ink(true))
	Side.word(a, "%s, in %s." % [str(f["role"]), TavernRoom._water(str(f["zoneId"]))], 24, Side.soft(true), false, "read", true)
	Side.word(a, Kit.clean_copy(str(f.get("blurb", ""))), 25, Side.ink(true), false, "read", true)
	var b: VBoxContainer = _words(row, false)
	b.custom_minimum_size.x = 440
	Side.word(b, Folk.TIER_NAME[tier], 36, Side.ink(true))
	var next: String = "Next, %s." % Folk.TIER_NAME[tier + 1].to_lower() if tier < 4 else "They could not think more of you."
	if float(r["points"]) <= 0.0:
		next = "Pull alongside out on the water and have a word."
	Side.word(b, next, 23, Side.soft(true), false, "read", true)
	if r["want"] != null:
		var fish: String = str(r["want"]["name"])
		var c: VBoxContainer = _words(row, false)
		c.custom_minimum_size.x = 270
		Side.picture(c, Skipper.fish_thumb(fish), 92.0, 150.0).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var l: Label = Side.word(c, "Would love a %s." % fish, 23, Side.ink(true), true, "read", true)
		l.custom_minimum_size.x = 270


func _captain(m: Control, key: String) -> void:
	var row: HBoxContainer = _sides(m)
	var a: VBoxContainer = _words(row, true)
	var all: Array = menu.crew()
	for c: Dictionary in all:
		if str(c["key"]) != key:
			continue
		Side.word(a, str(c["name"]), 42, Side.ink(true))
		if all.size() == 1:
			Side.word(a, "Your own table. A Charter is a crew of captains sharing one sea, one purse and one homestead. Found one from the title screen, and friends can join it there.", 25, Side.ink(true), false, "read", true)
			return
		Side.word(a, "Aboard now." if c["here"] else "Ashore.", 25, Side.ink(true), false, "read")
		var b: Side.Tag = Side.Tag.new("Read the papers", true)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func() -> void: menu._papers(menu.session.charter, key))
		row.add_child(b)


# ── Whoever sits there ────────────────────────────────────────────────────────

## One or two captains behind the bar's edge or a table's, pressed to hear them.
class Seat:
	extends Button
	## Where they meet the wood.
	var foot: Vector2
	## They have something you have not heard yet.
	var talking: bool = false:
		set(on):
			talking = on
			queue_redraw()
	var _px: float
	var _tall: float
	var _busts: Array = []
	var _lamp: Control
	var _on: bool = false
	var _t: float = randf() * 9.0

	func _init(faces: Array, px: float, at: Vector2) -> void:
		_px = px
		flat = true
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		_tall = px * Avatar.BUST.size.y / Avatar.BUST.size.x
		var gap: float = 4.0
		size = Vector2(px * faces.size() + gap * (faces.size() - 1), _tall + 56.0)
		foot = Vector2(size.x / 2.0, _tall)
		position = at - foot
		_lamp = Control.new()
		_lamp.size = Vector2(size.x, _tall)
		_lamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_lamp)
		for i: int in faces.size():
			var one: Control = Control.new()
			one.size = Vector2(px, _tall)
			one.position.x = i * (px + gap)
			one.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_lamp.add_child(one)
			Side.shine(one, "legendary", false, false, SideMenu.LAMP)
		_lamp.modulate.a = 0.0
		for i: int in faces.size():
			var hold: Control = Control.new()
			hold.size = Vector2(px, _tall + 3.0)
			hold.position.x = i * (px + gap)
			hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(hold)
			var b: Control = Avatar.bust(faces[i], px)
			b.pivot_offset = Vector2(px / 2.0, _tall)
			hold.add_child(b)
			_busts.append(b)
		for sig: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
			sig.connect(_warm)

	## Their name on the bar's front, and how they think of you.
	func under(t: String, sub: String) -> void:
		for o: Array in [[t, 23, Side.ink(true), "title", _tall + 8.0], [sub, 19, Side.ink(true), "read", _tall + 34.0]]:
			_name(o)

	func over(t: String) -> void:
		_name([t, 21, Side.ink(true), "title", -30.0])

	func _name(o: Array) -> void:
		var l: Label = Side.word(self, o[0], o[1], o[2], false, o[3])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size.x = size.x + 20.0
		l.position = Vector2(-10.0, o[4])

	func ashore(on: bool) -> void:
		if on:
			for b: Control in _busts:
				b.modulate = Color(0.55, 0.55, 0.6)

	func light(on: bool) -> void:
		_on = on
		_warm()

	func _warm() -> void:
		var a: float = 1.0 if _on else (0.5 if is_hovered() or has_focus() else 0.0)
		create_tween().tween_property(_lamp, "modulate:a", a, 0.15)
		queue_redraw()

	## Saying something: a dip and up again.
	func nod(who: int) -> void:
		var b: Control = _busts[mini(who, _busts.size() - 1)]
		b.scale = Vector2(1.07, 0.9)
		Motion.ease_pop(b.create_tween(), b, "scale", Vector2.ONE, 0.4)

	## Never quite still.
	func _process(delta: float) -> void:
		_t += delta
		for i: int in _busts.size():
			(_busts[i] as Control).position.y = 1.5 + sin(_t * 1.3 + i * 2.1) * 1.5

	func _draw() -> void:
		if talking:
			var c: Vector2 = Vector2(size.x / 2.0, -26.0)
			Side.slip(self, PackedVector2Array([c + Vector2(-34, -15), c + Vector2(33, -18), c + Vector2(35, 13), c + Vector2(8, 14), c + Vector2(-2, 27), c + Vector2(-9, 15), c + Vector2(-36, 14)]), Side.paper(false))
			for i: int in 3:
				draw_circle(c + Vector2(-14.0 + i * 14.0, -1.0), 3.6, Side.ink(false))
		if has_focus():
			Paper.ring(self, Vector2(size.x / 2.0, _tall * 0.52), Vector2(size.x / 2.0 + 8.0, _tall * 0.62), 0.0, Color(Side.ink(true), 0.7))
