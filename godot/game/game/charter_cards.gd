extends RefCounted
## CONNECTING AND COMING BACK (Kong, 2026-10-11; docs/systems/steam-port.md):
## what a Charter's crew see when the line opens, closes or goes down. No card
## since 2026-12-28: everything stands straight on the title's daylight sea.
##
##   Hailing   joining or rejoining: "Hailing <Charter>" (or the address), the
##             lantern swinging and calling out in rings, and Cancel (Esc).
##   Parted    the founder closed the Charter, their game was lost, or it
##             changed hands: who, your captain safe in their boat, and
##             Rejoin or Back to port.
##   Ending    a hardcore Charter sunk: its name, how long it sailed, each
##             captain and their best, every life it spent, and Back to port.
##   sink_on_sea  the ending on the water first: "<Charter> is lost" in words
##             on the water, every boat settling with a small local wake, then
##             the Ending over it.
##
## No class_name (main.gd preloads this file): the classes are inner ones.

const BAD: Color = Color(1.0, 0.64, 0.54)
## This file, for its inner classes to reach the helpers above them.
const CharterCards_ = preload("res://game/charter_cards.gd")


## The whole screen as open water (the title's fair day; live: the sea already
## on the screen, softened and dimmed), and the column everything stands in.
static func page(host: Control, live: bool = false) -> VBoxContainer:
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.mouse_filter = Control.MOUSE_FILTER_STOP
	host.theme = UiTheme.make()
	host.set_meta("night_root", true)
	var layer: Control = Side.sea(host, 0.4 if live else 0.2, Vector2(0.5, 0.5), live)
	if not live:
		Title.daylight(layer, 0.0)
	var v: VBoxContainer = Side.show_col(host)
	v.offset_top = 40
	v.add_theme_constant_override("separation", 9)
	v.offset_left = 110
	v.offset_right = -110
	Motion.ease_fade(v.create_tween(), v, "modulate:a", 1.0, 0.25)
	return v


## How wide a line of reading runs.
const READ: float = 800.0


static func say(v: Control, t: String, px: int = 25, col: Color = Side.ink(true), wide: float = READ) -> Label:
	# Short lines, in the middle: long ones are hard to follow.
	var l: Label = Side.word(v, t, maxi(px, 26), col, true, "read", true)
	l.custom_minimum_size = Vector2(wide, 0)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l


static func title(v: Control, t: String, px: int = 72) -> Label:
	return Side.fit(Side.word(v, t, px, Side.ink(true), true), 1280.0, px, 36)


static func gap(v: Control, h: float) -> void:
	var g: Control = Control.new()
	g.custom_minimum_size = Vector2(0, h)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(g)


## The one button, or a quiet one beside it.
static func button(v: Control, t: String, press: Callable, quiet: bool = false) -> Side.Tag:
	var b: Side.Tag = Side.Tag.new(t, true, quiet, quiet)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(press)
	v.add_child(b)
	return b


static func row(v: Control, sep: int = 20) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", sep)
	v.add_child(h)
	return h


## The way out, at the top right as on every menu.
static func way_out(host: Control, t: String, press: Callable) -> Side.Tag:
	var bar: HBoxContainer = Side.top_bar(host, press)
	var b: Side.Tag = bar.get_child(0)
	b.text = t
	b.tooltip_text = "Esc"
	return b


## A captain in their boat on the water, in a box `tall` high.
static func afloat(v: Control, look: Dictionary, tall: float) -> Control:
	var stand: Control = Control.new()
	stand.custom_minimum_size = Vector2(tall * 1.12, tall)
	stand.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(stand)
	Title.boat(stand, look if not look.is_empty() else { "color": "default" }, tall, Vector2(tall * 0.56, tall * 0.5), true)
	return stand


# ── Hailing ───────────────────────────────────────────────────────────────────

## CONNECTING: who is being hailed, the lantern, Cancel (Esc).
class Hailing:
	extends Control

	signal cancelled

	var address: String = ""
	## Known when rejoining a remembered Charter ("" for a first join).
	var charter_name: String = ""
	var founder: String = ""
	var captain: String = ""
	var _status: Label
	var _head: Label
	var _who: Label
	var _doing: String = "Calling across the water"
	var _t: float = 0.0

	func _ready() -> void:
		var v: VBoxContainer = CharterCards_.page(self)
		var known: bool = charter_name != ""
		var mark: Lantern = Lantern.new()
		mark.custom_minimum_size = Vector2(0, 400)
		v.add_child(mark)
		_head = CharterCards_.title(v, "Hailing %s" % (charter_name if known else address))
		_who = CharterCards_.say(v, "")
		_who.visible = known
		if known:
			_who.text = "%s hosts it%s." % [founder if founder != "" else "Its founder", ", and your captain %s waits aboard" % captain if captain != "" else ""]
		CharterCards_.gap(v, 6)
		_status = CharterCards_.say(v, _doing, 28)
		CharterCards_.gap(v, 22)
		var c: Side.Tag = CharterCards_.button(v, "Cancel", func() -> void: cancelled.emit())
		c.tooltip_text = "Esc"
		c.grab_focus.call_deferred()

	func _process(delta: float) -> void:
		_t += delta
		if _status != null:
			# The dots fill as the seconds go: plain, never a spinner.
			_status.text = _doing + ".".repeat(int(_t * 1.5) % 4)

	## Answered, and the Charter is already at sea: its founder is being asked.
	func wait_for(cname: String, by: String) -> void:
		_head.text = "Asking to join %s" % cname
		Side.fit(_head, 1280.0, 72, 36)
		_who.text = "It is already at sea, and %s has been asked to take you on." % by
		_who.visible = true
		_doing = "Waiting for %s" % by

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("fish_back"):
			get_viewport().set_input_as_handled()
			cancelled.emit()


## A YES OR NO ON THE SEA (Kong, 2026-12-28): somebody asks to join, or the
## crew vote. The sea softened behind, whoever asks in their boat, the words,
## and two buttons. Esc is the no. `answered` once, then it goes.
class Asking:
	extends Control

	signal answered(yes: bool)
	signal closed

	var look: Dictionary = {}
	var head: String = ""
	var words: String = ""
	var note: String = ""
	var yes_word: String = "Agree"
	var no_word: String = "Not now"

	func _ready() -> void:
		var v: VBoxContainer = CharterCards_.page(self, true)
		CharterCards_.afloat(v, look, 330.0)
		CharterCards_.title(v, head, 66)
		CharterCards_.say(v, words, 30)
		if note != "":
			CharterCards_.say(v, note, 24)
		CharterCards_.gap(v, 24)
		var h: HBoxContainer = CharterCards_.row(v, 26)
		CharterCards_.button(h, no_word, done.bind(false), true)
		var yes: Side.Tag = CharterCards_.button(h, yes_word, done.bind(true))
		# It comes up over whatever they were at: a key already on its way down
		# (a cast) must not answer it.
		await get_tree().create_timer(0.6).timeout
		if is_instance_valid(yes) and not Motion.closing(self):
			yes.grab_focus()

	func done(yes: bool) -> void:
		if Motion.closing(self):
			return
		Sound.plip()
		answered.emit(yes)
		away()

	## Gone without an answer (whoever asked has left).
	func away() -> void:
		if Motion.closing(self):
			return
		closed.emit()
		Motion.dismiss(self)

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("fish_back"):
			get_viewport().set_input_as_handled()
			done(false)


## The lantern, swinging from its ring, its light going out over the water in
## rings that lie flat on it (the hail).
class Lantern:
	extends Control

	var _t: float = 0.0
	var _pic: TextureRect

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pic = Side.picture(self, Skipper.tex("set_lantern.png"), 0.0)
		Side.shine(_pic, "rare", false, false, SideMenu.LAMP)

	func _process(delta: float) -> void:
		_t += delta
		var tall: float = size.y * 0.74
		_pic.size = Vector2(tall, tall)
		_pic.position = Vector2(size.x / 2.0 - tall / 2.0, 0.0)
		_pic.pivot_offset = Vector2(tall / 2.0, tall * 0.04)
		_pic.rotation = sin(_t * 1.7) * 0.13
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = Vector2(size.x / 2.0, size.y * 0.86)
		for i: int in 3:
			var k: float = fposmod(_t / 3.3 + i / 3.0, 1.0)
			draw_set_transform(c, 0.0, Vector2(1.0, 0.3))
			draw_arc(Vector2.ZERO, 50.0 + k * 330.0, 0.0, TAU, 72, Color(SideMenu.LAMP, sin(k * PI) * 0.26), 13.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ── The founder left ──────────────────────────────────────────────────────────

## THE FOUNDER LEFT. info: CrewNet.end_info (kind "closed", "lost" or
## "handed"; charter, founder, to).
class Parted:
	extends Control

	signal rejoin
	signal back

	var info: Dictionary = {}
	## No address to hail (a Steam join): Rejoin is not offered.
	var can_rejoin: bool = true

	func _ready() -> void:
		var v: VBoxContainer = CharterCards_.page(self)
		var cname: String = str(info.get("charter", "the Charter"))
		var who: String = str(info.get("founder", "the founder"))
		var head: String = "%s closed %s" % [who, cname]
		var again: String = "Rejoin when %s hosts it again." % who
		match str(info.get("kind", "lost")):
			"lost":
				head = "Lost touch with %s" % who
				again = "Their game may have closed or lost its connection. Rejoin when they host %s again." % cname
			"handed":
				var to: String = str(info.get("to", "a crewmate"))
				head = "%s handed %s to %s" % [who, cname, to]
				again = "%s hosts it from now on. Rejoin when they do." % to
		CharterCards_.afloat(v, Js.obj(Charter.memory_of(str(info.get("id", ""))).get("look")), 380.0)
		CharterCards_.title(v, head, 64)
		CharterCards_.say(v, "Your captain is safe aboard it.", 30)
		CharterCards_.say(v, again)
		if not can_rejoin:
			CharterCards_.say(v, "Join from their name in your Steam friends list when they host.", 22)
		CharterCards_.gap(v, 22)
		if can_rejoin:
			CharterCards_.button(v, "Rejoin", func() -> void: rejoin.emit()).grab_focus.call_deferred()
			CharterCards_.gap(v, 10)
		var b: Side.Tag = CharterCards_.button(v, "Back to port", func() -> void: back.emit(), can_rejoin)
		b.tooltip_text = "Esc"
		if not can_rejoin:
			b.grab_focus.call_deferred()

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("fish_back"):
			get_viewport().set_input_as_handled()
			back.emit()


# ── The hardcore ending ───────────────────────────────────────────────────────

## THE END: the Charter's name, days sailed, each captain and their best, every
## life spent (Charter.ending), Back to port. Over the sinking water
## (sink_on_sea), or on water of its own when no sea is up (standalone).
class Ending:
	extends Control

	signal back

	var summary: Dictionary = {}
	var standalone: bool = false

	func _ready() -> void:
		var v: VBoxContainer = CharterCards_.page(self, not standalone)
		var crew: Array = Js.list(summary.get("crew"))
		var days: int = int(Js.num(summary.get("days")))
		var log: Array = Js.list(summary.get("log"))
		CharterCards_.title(v, "%s is lost" % str(summary.get("name", "The Charter")))
		Side.numbers(v, [[days, "Day sailed" if days == 1 else "Days sailed"], [log.size(), "Life spent" if log.size() == 1 else "Lives spent"]], 48)
		CharterCards_.gap(v, 14)
		var each: HBoxContainer = CharterCards_.row(v, 10)
		for i: int in crew.size():
			var c: Dictionary = crew[i]
			var col: VBoxContainer = VBoxContainer.new()
			col.custom_minimum_size = Vector2(320, 0)
			col.mouse_filter = Control.MOUSE_FILTER_IGNORE
			col.add_theme_constant_override("separation", 1)
			each.add_child(col)
			CharterCards_.afloat(col, Js.obj(c.get("look")), 190.0)
			Side.fit(Side.word(col, str(c.get("name", "?")), 34, Side.ink(true), true), 300.0, 34, 20)
			CharterCards_.say(col, "Fishing %d" % int(Js.num(c.get("level"))), 26, Side.ink(true), 320.0)
			var deep: int = int(Js.num(c.get("deepest")))
			var raids: int = int(Js.num(c.get("raids")))
			CharterCards_.say(col, "%s, %s" % [("%d raid" if raids == 1 else "%d raids") % raids if raids > 0 else "No raids", "dived to %d" % deep if deep > 0 else "no dives"], 26, Side.ink(true), 320.0)
			# Their biggest catch, by its picture.
			if str(c.get("big", "")) != "":
				var h: HBoxContainer = CharterCards_.row(col, 10)
				Side.picture(h, Skipper.fish_thumb(str(c["big"])), 66.0, 92.0)
				var bv: VBoxContainer = VBoxContainer.new()
				bv.alignment = BoxContainer.ALIGNMENT_CENTER
				bv.add_theme_constant_override("separation", 1)
				h.add_child(bv)
				Side.fit(Side.word(bv, str(c["big"]), 22, Side.ink(true), true, "read"), 190.0, 22, 15)
				Side.word(bv, FishingHud.length_text(Js.num(c.get("big_len"))), 22, Side.ink(true), true, "read")
			Motion.stagger(col, i)
		CharterCards_.gap(v, 16)
		# Every life, in the order they went: down one side, then the other.
		var lives: GridContainer = GridContainer.new()
		lives.columns = 2 if log.size() > 2 else 1
		lives.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		lives.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lives.add_theme_constant_override("h_separation", 40)
		lives.add_theme_constant_override("v_separation", 6)
		v.add_child(lives)
		for i: int in log.size():
			var e: Dictionary = log[i]
			var left: int = int(Js.num(e.get("left")))
			var l: Label = CharterCards_.say(lives, "%s. %s. %s" % [str(e.get("by", "A captain")), str(e.get("what", "Sunk")).trim_suffix("."), "The last life." if left <= 0 else ("%d life left." if left == 1 else "%d lives left.") % left], 24, CharterCards_.BAD if left <= 0 else Side.ink(true), 640.0)
			Motion.stagger(l, crew.size() + i)
		CharterCards_.gap(v, 18)
		CharterCards_.button(v, "Back to port", func() -> void: back.emit()).grab_focus.call_deferred()

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("fish_back"):
			get_viewport().set_input_as_handled()
			back.emit()


## Over the sea while the Charter goes down: holds the sea (no sailing, no
## Esc menu) until the card is up.
class Hush:
	extends Control

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("fish_back"):
			get_viewport().set_input_as_handled()


## THE ENDING ON THE WATER: the words "<Charter> is lost" (the name bare, it
## often starts with "The"), every boat on this sea settling low with a small
## local wake of bubbles and rings, then the Ending card over it. on_back:
## Back to port.
static func sink_on_sea(sea: Sea, summary: Dictionary, on_back: Callable) -> void:
	if sea.has_node("CharterEnding"):
		return
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "CharterEnding"
	layer.layer = 85
	sea.add_child(layer)
	var hush: Hush = Hush.new()
	hush.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hush.mouse_filter = Control.MOUSE_FILTER_STOP
	hush.theme = UiTheme.make()
	layer.add_child(hush)
	sea._hud.hold_for(hush)
	sea._boat.velocity = Vector2.ZERO
	sea._boat.target = null
	# The words on the water, just under her boat (the sky lane holds the
	# names of places, and the words printed over a port's).
	var words: VBoxContainer = VBoxContainer.new()
	words.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	words.offset_left = -400
	words.offset_right = 400
	words.offset_top = 90
	words.offset_bottom = 190
	words.add_theme_constant_override("separation", 4)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hush.add_child(words)
	var head: Label = Side.word(words, "%s is lost" % str(summary.get("name", "The Charter")), 64, Side.ink(true), true)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var log: Array = Js.list(summary.get("log"))
	var last: String = str(Js.obj(log.back()).get("by", "")) if not log.is_empty() else ""
	var sub: Label = Side.word(words, "The last life went down with %s." % last if last != "" else "Its last life is spent.", 28, Side.ink(true), true, "read")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Motion.rise_word(head)
	Motion.rise_word(sub, 0.4)
	# Every boat settles: this captain's and each crewmate's.
	_settle(sea, sea._boat, sea._boat.get("_ship_rig"))
	for k: String in sea._mates:
		var m: Shipmate = sea._mates[k]
		if is_instance_valid(m):
			_settle(sea, m, m._hull)
	Sound.plip()
	await sea.get_tree().create_timer(4.2).timeout
	if not is_instance_valid(hush):
		return
	Motion.note_out(words)
	var e: Ending = Ending.new()
	e.summary = summary
	e.back.connect(func() -> void: on_back.call())
	hush.add_child(e)


## One boat going down: its hull rig sinks low (or the boat dims and drops a
## little), a few rings on the water round it, and a short wake of bubbles.
static func _settle(sea: Sea, boat: Node2D, rig: Variant) -> void:
	if not is_instance_valid(boat):
		return
	var at: Vector2 = boat.position
	for i: int in 3:
		sea._field.ring(at + Vector2(randf_range(-60, 60), randf_range(0, 20)), 130.0, 1.6 + i * 0.4, 0.5)
	if rig is HullRig and is_instance_valid(rig):
		(rig as HullRig).create_tween().tween_property(rig, "sink", 0.62, 3.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		var tw: Tween = boat.create_tween().set_parallel(true)
		tw.tween_property(boat, "modulate", Color(0.62, 0.68, 0.74, 0.7), 3.0).set_trans(Tween.TRANS_SINE)
	var p: CPUParticles2D = CPUParticles2D.new()
	p.position = at + Vector2(0, 10)
	p.z_index = boat.z_index + 1
	p.amount = 26
	p.lifetime = 1.6
	p.explosiveness = 0.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 34.0
	p.direction = Vector2(0, -1)
	p.spread = 30.0
	p.gravity = Vector2(0, -24)
	p.initial_velocity_min = 8.0
	p.initial_velocity_max = 26.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.5
	var g: Gradient = Gradient.new()
	g.set_color(0, Color(0.92, 0.96, 1.0, 0.75))
	g.set_color(1, Color(0.92, 0.96, 1.0, 0.0))
	p.color_ramp = g
	sea._world.add_child(p)
	p.emitting = true
	var tw2: Tween = p.create_tween()
	tw2.tween_interval(3.4)
	tw2.tween_callback(func() -> void: p.emitting = false)
	tw2.tween_interval(2.0)
	tw2.tween_callback(p.queue_free)
