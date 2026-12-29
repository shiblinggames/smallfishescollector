class_name CrewLine
extends Control
## WHO IS LOOKING FOR WORK (Kong, 2026-12-29, of the screens that "look like
## menu but shouldn't"): the Crew Hall's Recruit room with no list. The day's
## three stand in a line behind the quay wall (their pictures end at the waist;
## the wall hides it), each with their name on the planks. Press one and they
## step up, the others step back, and below the wall is how they stand against
## your best of their kind, and Hire. Hired, they walk off along the quay to
## your ship. The notices you can post hang at the right. The rules, the pull
## and the full-roster question are the hall's own (game/crew_hall.gd).

## Where the wall's rail runs, and where the dark ground below it starts.
const RAIL: float = 548.0
const GROUND: float = 648.0
## Where the three stand, and the notices' own place.
const AT: Array = [242.0, 644.0, 1045.0]
## How long one length of the wall is drawn.
const LENGTH: float = 1384.0
const TALL: float = 356.0
const BROAD: float = 388.0
const NOTICES: float = 1290.0
## How far a picture stands down behind the rail.
const SUNK: float = 12.0

var hall: CrewHall
var _hands: Dictionary = {}
var _behind: Control
var _wall: Control
var _names: Control
var _ground: FitOut.Tray
var _side: Control


func _init(of: CrewHall) -> void:
	hall = of
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_behind = _layer()
	_wall = _layer()
	# Laid end to end, every other one turned about so the planks meet, and set
	# so its posts fall between the three and never in front of one.
	var tex: Texture2D = Skipper.tex("crew/quay.png")
	var x: float = -50.0
	var flip: bool = false
	while x < get_viewport_rect().size.x:
		var quay: TextureRect = Side.picture(_wall, tex, 0.0)
		quay.stretch_mode = TextureRect.STRETCH_SCALE
		quay.flip_h = flip
		quay.size = Vector2(LENGTH, tex.get_height() * LENGTH / tex.get_width())
		quay.position = Vector2(x, RAIL - RAIL_IN * LENGTH / tex.get_width())
		x += LENGTH - 1.0
		flip = not flip
	_ground = FitOut.Tray.new()
	add_child(_ground)
	_ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ground.offset_top = GROUND
	_names = _layer()
	_heads()
	_line()
	_notices()
	draw_ground()


## Where the rail's top is in the picture (its posts stand above it).
const RAIL_IN: float = 62.0


func _layer() -> Control:
	var c: Control = Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


## The hall's name, its rooms, and when the next faces come.
func _heads() -> void:
	var shade: TextureRect = TextureRect.new()
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.gradient = Gradient.new()
	gt.gradient.colors = PackedColorArray([Color(0.02, 0.08, 0.11, 0.82), Color(0.02, 0.08, 0.11, 0.0)])
	gt.fill_to = Vector2(0, 1)
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	move_child(shade, 0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	shade.offset_bottom = 230
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.position = Vector2(Side.LEFT, 46)
	v.custom_minimum_size.x = 900
	add_child(v)
	Side.word(v, "Crew Hall", 66, Side.ink(true), true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hall._room_words(v)
	hall._count_label = Side.word(v, "", 23, Side.ink(true), true, "read")
	hall._count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


# ── The line ──────────────────────────────────────────────────────────────────

func _board() -> Array:
	return Js.list(hall._state.get("board"))


func _line() -> void:
	var board: Array = _board()
	for i: int in mini(board.size(), AT.size()):
		var c: Dictionary = board[i]
		var gone: bool = c.get("recruited") == true
		var l: Label = Side.word(_names, "", 30, Side.ink(true), true)
		l.text = str(c.get("name", ""))
		Side.fit(l, BROAD, 30, 20)
		_centre(l, AT[i], RAIL + 32.0)
		var said: String = "Aboard" if gone else ("New face" if c.get("isNew") == true else "")
		if said != "":
			_centre(Side.word(_names, said, 20, Side.soft(true), true, "read"), AT[i], RAIL + 70.0)
		if gone:
			l.modulate.a = 0.55
			continue
		var h: Hand = Hand.new(face(c), AT[i], hall.rare_name(c))
		_behind.add_child(h)
		h.set_meta("name", l)
		_hands[c.get("id")] = h
		h.pressed.connect(func() -> void: _choose(c))
		h.stand(hall._picked("board", "id", c.get("id")), true)
	if board.is_empty() or _hands.is_empty():
		_centre(Side.word(_names, "Everyone here has signed on.", 28, Side.ink(true), true, "read"), AT[1], RAIL - 120.0)


static func face(c: Dictionary) -> Texture2D:
	return Skipper.tex("card-arts/%s.webp" % str(c.get("filename", "")).get_basename())


func _centre(l: Label, x: float, y: float) -> void:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size.x = BROAD
	l.position = Vector2(x - BROAD / 2.0, y)


func _busy() -> bool:
	return hall._pulling or hall._flying or hall._busy


func _choose(c: Dictionary) -> void:
	if _busy() or hall._picked("board", "id", c.get("id")):
		return
	hall._pick = c
	hall._pick_kind = "board"
	Rumble.tap(8)
	Sound.page()
	_step()


## Whoever is picked steps up, the rest step back.
func _step() -> void:
	var keys: bool = get_viewport().gui_get_focus_owner() != null
	for id: Variant in _hands:
		(_hands[id] as Hand).stand(hall._picked("board", "id", id))
	_notices()
	draw_ground()
	if keys:
		focus_pick()


## The pad's or the keys' place, on whoever or whatever is picked.
func focus_pick() -> void:
	var on: Control = _hands.get(hall._pick.get("id")) if hall._pick_kind == "board" else _on_row
	if on != null:
		on.grab_focus.call_deferred()


## A fresh line comes up from behind the wall, one after another.
func come_up() -> void:
	var i: int = 0
	for id: Variant in _hands:
		(_hands[id] as Hand).come_up(0.07 * i)
		i += 1


## HIRED: a hop, then off along the quay to your ship, behind the wall all the
## way, and `done` when they are gone from sight.
func walk_off(id: Variant, done: Callable) -> void:
	var h: Hand = _hands.get(id)
	if h == null:
		done.call()
		return
	var l: Label = h.get_meta("name")
	Motion.ease_fade(l.create_tween(), l, "modulate:a", 0.0, 0.2)
	for c: Control in [_side, _pinned]:
		Motion.ease_fade(c.create_tween(), c, "modulate:a", 0.0, 0.15)
	h.walk_off(size.x + 260.0, done)


# ── The notices ───────────────────────────────────────────────────────────────

var _pinned: Control
var _on_row: Control


func _notices() -> void:
	if _pinned != null:
		_pinned.queue_free()
	_pinned = _layer()
	_on_row = null
	var defs: Dictionary = Crew.notice_defs()
	if defs.is_empty():
		return
	var v: VBoxContainer = VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 6)
	v.position = Vector2(NOTICES, 150)
	v.custom_minimum_size.x = 270
	_pinned.add_child(v)
	if not hall._queue.is_empty():
		_run(v)
		return
	_left(Side.word(v, "Post a notice", 30, Side.ink(true), true))
	var held: Dictionary = Js.obj(hall._state.get("notices"))
	var total: int = 0
	for id: Variant in defs:
		var n: int = maxi(0, int(Js.num(held.get(id))))
		total += n
		var on: bool = hall._picked("notice", "id", id)
		var r: Side.Row = Side.Row.new(hall._field, 104.0, on, false, 270.0)
		v.add_child(r)
		if on:
			_on_row = r
		var fan: CrewHall.Pull.Fan = CrewHall.Pull.Fan.new(str(id), false)
		r.add_child(fan)
		fan.position = Vector2(8, 4)
		fan.size = Vector2(92, 92)
		var w: VBoxContainer = VBoxContainer.new()
		w.mouse_filter = Control.MOUSE_FILTER_IGNORE
		w.add_theme_constant_override("separation", -2)
		r.add_child(w)
		w.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		w.offset_left = 112
		w.alignment = BoxContainer.ALIGNMENT_CENTER
		var nm: Label = Side.word(w, str(defs[id]["name"]), 22, r.ink(), not on, "title", true)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_left(Side.word(w, "%d held" % n if n > 0 else "None held", 19, r.soft(), not on, "read"))
		if n <= 0:
			r.modulate.a = 0.6
		r.pressed.connect(func() -> void:
			if _busy() or on:
				return
			hall._pick = { "id": id }
			hall._pick_kind = "notice"
			Rumble.tap(8)
			_step())
	if total >= 3:
		var pa: Side.Say = Side.Say.new("Post all %d in a row" % total, 21, Side.ink(true), Side.ink(true))
		pa.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		pa.pressed.connect(hall._post_all)
		v.add_child(pa)


func _left(l: Label) -> void:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


## A run of notices is on: which board this is, the next, or stop.
func _run(v: VBoxContainer) -> void:
	_left(Side.word(v, "Board %d of %d" % [hall._queue_total - hall._queue.size(), hall._queue_total], 30, Side.ink(true), true))
	var nb: Side.Tag = Side.Tag.new("Next board", true, true)
	nb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	nb.pressed.connect(func() -> void:
		if _busy() or hall._queue.is_empty():
			return
		hall._pull(str(hall._queue.pop_front())))
	v.add_child(nb)
	hall._next_btn = nb
	var stop: Side.Tag = Side.Tag.new("Stop here", true, true, true)
	stop.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	stop.pressed.connect(func() -> void:
		hall._queue = []
		hall._queue_total = 0
		hall._draw_room())
	v.add_child(stop)


# ── Below the wall ────────────────────────────────────────────────────────────

## Whoever (or whichever notice) is picked: who they are, how they stand, and
## the one thing to do.
func draw_ground() -> void:
	if _side != null:
		_side.queue_free()
	_side = _layer()
	if hall._pick.is_empty():
		return
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 30)
	_side.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_top = GROUND + 20.0
	row.offset_bottom = -20
	row.offset_left = Side.LEFT
	row.offset_right = -56
	if hall._pick_kind == "notice":
		_notice_ground(row)
	else:
		_hand_ground(row)


func _part(row: HBoxContainer, wide: float) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 4)
	if wide > 0.0:
		v.custom_minimum_size.x = wide
	else:
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	return v


func _hand_ground(row: HBoxContainer) -> void:
	var c: Dictionary = hall._pick
	var cmp: Dictionary = hall._compare(c)
	var best: Dictionary = Js.obj(cmp.get("best"))
	var who: VBoxContainer = _part(row, 470)
	Side.fit(Side.word(who, str(c.get("name", "")), 54, Side.ink(true)), 460, 54, 32)
	Side.word(who, hall._kind_words(c), 25, Side.ink(true), false, "read")
	var tl: String = Crew.trait_label(Js.list(c.get("effects")))
	if tl != "":
		Side.word(who, "%s: %s to their stats." % [tl, Crew.trait_effect(Js.list(c.get("effects")))], 22, Side.soft(true), false, "read", true)
	var mid: VBoxContainer = _part(row, 0)
	hall._figures(mid, hall._stats_of(c), cmp if not best.is_empty() else {})
	if not cmp.is_empty() and best.is_empty():
		var first: Label = Side.word(mid, "Your first %s" % str((cmp["cls"] as Dictionary).get("name", "")), 23, Side.soft(true), false, "read")
		first.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var act: VBoxContainer = _part(row, 340)
	if c.get("recruited") == true:
		Side.word(act, "Already aboard.", 26, Side.ink(true), false, "read").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	var b: Side.Tag = Side.Tag.new("Hire %s" % str(c.get("name", "")))
	b.pressed.connect(func() -> void: hall._sign(c))
	act.add_child(b)
	if hall._roster_full():
		Side.word(act, "Your roster is full. You will choose who to let go.", 20, Side.soft(true), false, "read", true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _notice_ground(row: HBoxContainer) -> void:
	var id: String = str(hall._pick["id"])
	var d: Dictionary = Crew.notice_defs()[id]
	var n: int = int(Js.num(Js.obj(hall._state.get("notices")).get(id)))
	var who: VBoxContainer = _part(row, 470)
	Side.fit(Side.word(who, str(d["name"]), 46, Side.ink(true)), 460, 46, 30)
	Side.word(who, "Three new faces, right away.", 24, Side.ink(true), false, "read", true)
	var mid: VBoxContainer = _part(row, 0)
	var odds: Array = []
	for o: Array in [["posts bring an Epic", 3], ["bring a Legendary", 4]]:
		var ch: float = CrewHall.Pull.board_chance(Js.list(d.get("weights")), int(o[1]), int(Crew.t()["dailyRecruits"]))
		if ch > 0.0:
			odds.append([CrewHall.Pull.one_in(ch), o[0]])
	Side.numbers(mid, odds)
	var pity: Dictionary = Js.obj(hall._state.get("pity"))
	var within: int = int(Js.num(pity.get("within")))
	if within > 0:
		var of: int = int(Js.num(pity.get("after"))) + 1
		Side.pips(mid, of - within, of, true)
		Side.word(mid, "The next one is a sure Epic" if within == 1 else "The gold one is a sure Epic", 22, Side.soft(true), false, "read").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var act: VBoxContainer = _part(row, 340)
	if n <= 0:
		Side.word(act, "%s." % CrewHall.Pull.found_in(id), 23, Side.ink(true), false, "read", true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	var b: Side.Tag = Side.Tag.new("Post it")
	b.pressed.connect(func() -> void:
		hall._queue = []
		hall._queue_total = 0
		hall._pull(id))
	act.add_child(b)


# ── One of them ───────────────────────────────────────────────────────────────

## Someone standing at the wall: the button is their picture. They stand with
## their feet (the picture's foot) a little below the rail.
class Hand:
	extends Button
	var pic: TextureRect
	var _on: bool = false
	var _tw: Tween
	var _x: float

	func _init(tex: Texture2D, x: float, shine: String) -> void:
		flat = true
		_x = x
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		var s: Vector2 = tex.get_size() if tex != null else Vector2(300, 300)
		size = s * minf(BROAD / s.x, TALL / s.y)
		position = Vector2(x - size.x / 2.0, RAIL + SUNK - size.y)
		pivot_offset = Vector2(size.x / 2.0, size.y)
		pic = Side.picture(self, tex, 0.0)
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		Side.shine(pic, shine, false, true)
		for sig: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
			sig.connect(_warm)

	func _look() -> Array:
		var hot: bool = is_hovered() or has_focus()
		return [1.12 if _on else (0.86 if not hot else 0.92), Color.WHITE if _on else (Color(0.62, 0.7, 0.74) if not hot else Color(0.9, 0.94, 0.95))]

	func _warm() -> void:
		if not _on:
			_to(0.12)

	## on: they are the one picked.
	func stand(on: bool, at_once: bool = false) -> void:
		_on = on
		if at_once:
			var l: Array = _look()
			scale = Vector2.ONE * float(l[0])
			modulate = l[1]
			return
		_to(0.26)

	func _to(secs: float) -> void:
		if not is_inside_tree():
			return
		if _tw != null:
			_tw.kill()
		var l: Array = _look()
		_tw = create_tween().set_parallel()
		Motion.ease_rise(_tw, self, "scale", Vector2.ONE * float(l[0]), secs)
		Motion.ease_fade(_tw, self, "modulate", l[1], secs)

	func come_up(after: float) -> void:
		var y: float = position.y
		position.y = y + size.y * 1.15
		var tw: Tween = create_tween()
		Motion.ease_pop(tw, self, "position:y", y, 0.42).set_delay(after)

	func walk_off(to_x: float, done: Callable) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var y: float = position.y
		var from: float = position.x
		Sound.chest(false)
		Rumble.buzz([0, 30, 40, 70])
		var tw: Tween = create_tween()
		Motion.ease_rise(tw, self, "position:y", y - 34.0, 0.16)
		Motion.ease_exit(tw, self, "position:y", y, 0.14)
		tw.tween_interval(0.1)
		# Steps: a bob and a small lean for each, the same length whoever it is.
		var way: float = to_x - from
		var secs: float = clampf(way / 1150.0, 0.7, 1.25)
		var steps: float = roundf(secs / 0.17)
		tw.tween_method(func(u: float) -> void:
			position = Vector2(from + way * u * (0.35 + 0.65 * u), y - absf(sin(u * steps * PI)) * 16.0)
			rotation = sin(u * steps * PI) * 0.035, 0.0, 1.0, secs)
		tw.tween_callback(done)
