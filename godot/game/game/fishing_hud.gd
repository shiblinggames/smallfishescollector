class_name FishingHud
extends Control
## THE HUD AND THE FISHING LOOP (Godot port of web/app/(app)/sea/FishingHere.tsx).
##
## The verdicts are the ported rules (Fishing.*); this shows them, on the web's
## timeline:
##   cast      the cast sound and pose at once, the line hitting the water at
##             600ms, the wait pose at 650ms; the waiting dots, "Waiting on a
##             bite" and the timer from 1.5s (an instant bite skips all that
##             and says so);
##   the bite  the dial springs in, the tick starts, the pad buzzes;
##   strike    the needle freezes where it is drawn; the snap, the splash at
##             the bow, and on a perfect the burst, the flash and its sound;
##             the frozen dial holds 620ms (900 on a perfect);
##   result    the XP rises off the boat, the fish flies to the hold, the card
##             arrives; a crate is stowed; a golden is asked about; a level
##             crossed is celebrated.
## The Tide Turner rides the dial while it is up; the wormhole rides the card.
## The loop itself is game/fishing_loop.gd; this file is the HUD it plays on
## (the rows, the corners, the lane, the dial and its readouts, the panels).
##
## Controls: Space, Enter or the pad's A to cast and to reel in; Escape or B
## to walk away (the line stays out and resumes on the next cast here) or to
## close the card. What is in reach (the berth, a buyer) shows as a pill over
## the menus: E or the pad's Y presses it, and so does Space where there is
## no fishing to be had.

signal fishing_changed(active: bool)
## The recall pill was pressed (the sea asks the rules and takes her home).
signal recall_pressed
## The crew's trips, from anywhere (the Boathouse at level 2).
signal trips_pressed
## The settings button at the top right (Kong, 2026-10-09): the Esc menu.
signal menu_pressed
## The chart was asked for (its pill, or M).
signal chart_pressed
## The Locker was asked for, on a tab (and a slot).
signal locker_wanted(tab: String, slot: String)
## North of the seam: "crew", "recruits" or "ship" (the Sea opens it).
signal expedition_wanted(what: String)

const INK: Color = Kit.INK
const DIM: Color = Kit.DIM
const GOLD: Color = Kit.GOLD
## The cast and fishing action's cyan.
const TEAL: Color = Kit.CAST
## The top-centre stack (spec 1.6): the level bar at 12-52, the compass under
## it, the story line, then ONE lane for the cues, the hotspot and the course,
## with the toasts stacked under whatever it holds.
const LANE_Y: float = 136.0
const LANE_W: float = 760.0
const TOAST_W: float = 600.0
## At most this many toasts read at once; an older one leaves early.
const TOAST_MAX: int = 3

var session: Session
var boat: Boat
var water: Dictionary = {}
## Over the seam, on the expedition side (the Sea sets it with the
## change of boat): the level bar reads Navigation and the bottom row is the
## expedition's, not fishing's.
var expedition: bool = false
var _story: StoryLine
var _story_st: Dictionary = {}
var _bottom_fish: HBoxContainer
var _orders_val: Label
var _bottom_exp: HBoxContainer
var _crew_val: Label
var _recruit_val: Label
var _ship_dot: Control
var _recruit_dot: Control
## The bait on the line.
var _bait: String = "worm"

var _xp: XpBar
var _next_for: int = -1
var _next_text: String = ""
var _boosts: BoostRow
var _purse: Label
## The hotspot, lettered on the water in the lane (M6: no box, no discs).
var _spot_badge: VBoxContainer
var _spot_family: Label
var _spot_name: Label
var _spot_left: Label
var _spot_effect: Label
var _spot: Dictionary = {}
## The hotspot after its first few seconds: a chip by the clock, not a block
## in the lane (Kong, 2026-10-16: the top was "incredibly busy").
var _spot_pill: Control
var _spot_chip: Label
const SPOT_BANNER_S: float = 6.0
var _ledger_btn: Button
var _chest_btn: Button
var _where: Label
var _stir: Label
var _clock: Label
var _recall: SeaIcon
var _trips: SeaIcon
const RECALL_TIP: String = "Teleport home"
const NewsSheet = preload("res://game/news_sheet.gd")
var _news_btn: SeaIcon
var _action: DialButton
## The rod's four menus; _hold is the Hold button's count, where fish land.
var _m_loadout: Button
var _m_bait: Button
var _m_hold: Button
var _hold: Label
var _bait_val: Label
var _auto: Button
var _auto_on: bool = false
var _blocked: Label
var _status: Label
var _dots: Label
var _timer: Label
var _tide: Button
var _dial: Dial
## The top-centre lane (cues, hotspot, course) and the corners' columns.
var _lane: VBoxContainer
var _tl: VBoxContainer
var _tr: VBoxContainer
## The hold's count held at what it was until the fish lands in it (-1: live).
var _hold_shown: int = -1
var _modal: Control
## What is in reach, and the pill that offers it.
var _reach_text: String = ""
var _reach_act: Callable = Callable()
var _reach_hold: bool = false
var _reach_btn: Side.Tag
## WHAT THE WATER IS DOING TO HER (SeaMap.tsx's SeaCueChip): riding, against
## or crossing a current, full sail, in the kelp. Under the water's name.
var _cues: HBoxContainer
## THE COURSE (game/course.gd): where she is headed, how long, and the
## autopilot and clear buttons. Under the cues.
var _course: HBoxContainer
signal course_autopilot
signal course_clear
var _reach_l: Label

## THE PARTS (split out of this file on 2026-10-10, for size): the fishing
## loop (game/fishing_loop.gd) holds the loop's state; the notes, the bait
## picker and the treasure hunts' clues each hold their own. What other files
## read of the loop and the notes is forwarded below, under the same names.
const FishingLoop = preload("res://game/fishing_loop.gd")
const HudNotes = preload("res://game/fishing_hud_notes.gd")
const HudBait = preload("res://game/fishing_hud_bait.gd")
const HudClues = preload("res://game/fishing_hud_clues.gd")
var _loop: FishingLoop
var _notes: HudNotes
var _bait_picker: HudBait
var _clues: HudClues

## The loop's phase: idle, waiting, hooked, reeling or result.
var phase: String:
	get:
		return _loop.phase
	set(v):
		_loop.phase = v
var _shot: Dictionary:
	get:
		return _loop._shot
	set(v):
		_loop._shot = v
var _wait_left: float:
	get:
		return _loop._wait_left
	set(v):
		_loop._wait_left = v
var _cast_zone: String:
	get:
		return _loop._cast_zone
	set(v):
		_loop._cast_zone = v
var _mods: Dictionary:
	get:
		return _loop._mods
	set(v):
		_loop._mods = v
var _boss: Dictionary:
	get:
		return _loop._boss
	set(v):
		_loop._boss = v
var _card: Control:
	get:
		return _loop._card
	set(v):
		_loop._card = v
var _level_seen: int:
	get:
		return _loop._level_seen
	set(v):
		_loop._level_seen = v
## The newest toast (its words are what was last said).
var _toast: Label:
	get:
		return _notes._toast


func _init() -> void:
	_loop = FishingLoop.new(self)
	_notes = HudNotes.new(self)
	_bait_picker = HudBait.new(self)
	_clues = HudClues.new(self)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.make()

	var tl: VBoxContainer = _box(Vector2(20, 14), false, 580)
	tl.add_theme_constant_override("separation", 6)
	_tl = tl
	# (No name: you know your own. The Captain's Log is in the Esc menu.)
	# The level bar: centred at the top, always there (game/xp_bar.gd).
	_xp = XpBar.new()
	_place(_xp, Vector2(0.5, 0.0), Vector2(-260, 12), Vector2(520, 40))
	add_child(_xp)
	_xp.pressed.connect(open_guide)
	var purse_row: HBoxContainer = HBoxContainer.new()
	purse_row.add_theme_constant_override("separation", 10)
	purse_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_child(purse_row)
	_purse = Side.word(purse_row, "", 26, GOLD, true)
	# In a Charter the purse is the crew's: its ledger is a press away.
	_ledger_btn = SeaIcon.new("crew", "Your crew and your shared doubloons")
	_ledger_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ledger_btn.visible = session.save.has("charter")
	_ledger_btn.pressed.connect(func() -> void: open_crew())
	purse_row.add_child(_ledger_btn)
	_chest_btn = SeaIcon.new("chest", "Shared gear. Take what you need!")
	_chest_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_chest_btn.visible = session.save.has("charter")
	_chest_btn.pressed.connect(func() -> void: _crew_menu(CrewChest.new()))
	purse_row.add_child(_chest_btn)
	# The boosts from home, with their time (game/boost_row.gd).
	_boosts = BoostRow.new(session)
	_boosts.ended.connect(func(slot: String) -> void: news("sea", "%s has worn off" % str(HomeBoosts.kinds()[slot]["name"]), "Set another going at the Homestead."))
	tl.add_child(_boosts)
	session.changed.connect(func() -> void:
		if is_inside_tree():
			refresh())
	_auto = _water_button("")
	_auto.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_auto.pressed.connect(_toggle_auto)
	tl.add_child(_auto)
	# The story's tracker under them (The Long Cast; game/story_line.gd).
	# Finn himself is on the compass ribbon (game/compass_ribbon.gd).
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_child(gap)
	_story = StoryLine.new()
	tl.add_child(_story)
	_story.pressed.connect(func() -> void: open_journal("story"))
	_auto_on = session.profile().get("auto_fishing_on") == true

	var tr: VBoxContainer = _box(Vector2(-20, 14), true, 520)
	tr.add_theme_constant_override("separation", 4)
	_tr = tr
	# THE TOP RIGHT ROW (Kong, 2026-10-09: it sat "on a different plane" from
	# the Auto Catcher, and the Captains pill "is weird"): the chart, the
	# recall, the clock and the settings button, all water pills like the
	# top left's, level with the captain's name. Settings opens the Esc menu
	# (Captains and Leave the Charter live there now).
	var clock_row: HBoxContainer = HBoxContainer.new()
	clock_row.alignment = BoxContainer.ALIGNMENT_END
	clock_row.add_theme_constant_override("separation", 6)
	clock_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.add_child(clock_row)
	# The time, and the water she is in.
	var place: HBoxContainer = HBoxContainer.new()
	place.alignment = BoxContainer.ALIGNMENT_END
	place.add_theme_constant_override("separation", 20)
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.add_child(place)
	_where = Side.word(place, "", 30, Side.ink(true), true)
	# What is biting best here now (core/fish_bias.gd).
	_stir = Side.word(tr, "", 24, Kit.SEA_GOLD, true, "read")
	_stir.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stir.custom_minimum_size = Vector2(420, 0)
	_stir.size_flags_horizontal = Control.SIZE_SHRINK_END
	for l: Label in [_where, _stir]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# THE FREE RECALL HOME, on the clock's row: ready, or the minutes left.
	# (Kong, 2026-12-29: "recall home" in full was "unnecessary bloat". This row
	# is pictures; pointing at one says what it is.)
	_recall = SeaIcon.new("house", RECALL_TIP)
	_recall.focus_mode = Control.FOCUS_NONE
	_recall.pressed.connect(func() -> void:
		if phase == "idle" or phase == "result":
			recall_pressed.emit()
		else:
			toast("Bring the line in first"))
	clock_row.add_child(_recall)
	_trips = SeaIcon.new("net", "Your crew's trips")
	_trips.focus_mode = Control.FOCUS_NONE
	_trips.visible = false
	_trips.pressed.connect(func() -> void:
		if phase == "idle" or phase == "result":
			trips_pressed.emit()
		else:
			toast("Bring the line in first"))
	clock_row.add_child(_trips)
	var chart: SeaIcon = SeaIcon.new("map", "")
	chart.focus_mode = Control.FOCUS_NONE
	chart.tooltip_text = "See where everything is  (M)"
	chart.pressed.connect(func() -> void: chart_pressed.emit())
	clock_row.add_child(chart)
	clock_row.move_child(chart, 0)
	_chart_btn = chart
	# A new captain who has not opened it yet is asked to, once.
	_chart_call = Side.word(tr, CHART_CALL % Pad.word("M"), 24, Kit.SEA_GOLD, true, "read")
	_chart_call.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_chart_call.visible = false
	tr.move_child(_chart_call, clock_row.get_index() + 1)
	# THE NEWS: what has happened, counted, and all of it on a press.
	_news_btn = SeaIcon.new("bell", "What did I miss?  (N)")
	_news_btn.visible = false
	_news_btn.pressed.connect(open_news)
	clock_row.add_child(_news_btn)
	clock_row.move_child(_news_btn, 0)
	# The hotspot, once its arrival has been read: a small chip by the clock
	# (its effect on hover).
	_spot_pill = MarginContainer.new()
	clock_row.add_child(_spot_pill)
	_spot_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	_spot_pill.visible = false
	_spot_chip = Side.word(_spot_pill, "", 24, Kit.SEA_GOLD, true, "read")
	var clock_in: HBoxContainer = HBoxContainer.new()
	clock_in.add_theme_constant_override("separation", 6)
	clock_in.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place.add_child(clock_in)
	place.move_child(clock_in, 0)
	_sky_arc = SkyArc.new()
	clock_in.add_child(_sky_arc)
	_clock = Side.word(clock_in, "", 24, Side.ink(true), true, "read")
	_clock.custom_minimum_size = Vector2(86, 0)
	var gear: SeaIcon = SeaIcon.new("cog", "Settings, your Captain's Log and quit  (Esc)")
	gear.pressed.connect(func() -> void: menu_pressed.emit())
	clock_row.add_child(gear)

	_bait = str(Js.nz(session.profile().get("last_used_bait"), "worm"))
	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 8)
	# ONE ROW (Kong, 2026-10-01): the bait on the line (a press opens the
	# picker; Q for the wheel), the Locker (gear, hold, crates, log: I), and
	# the hold (a press opens it in the Locker).
	_place(bottom, Vector2(0.5, 1.0), Vector2(-380, -84), Vector2(760, 64))
	add_child(bottom)
	_strip(bottom)
	var bv: Array = _menu(bottom, "Bait", _toggle_bait_picker)
	_m_bait = bv[0]
	_bait_val = bv[1]
	# Its picture says it is bait.
	_menu_say(_bait_val, "None")
	(_bait_val.get_parent().get_child(0) as Label).visible = false
	_m_bait.size_flags_stretch_ratio = 1.5
	_m_bait.tooltip_text = "Swap your bait  (Q)"
	# The bait on the line, pictured, at the button's left; its words clear of it.
	(_bait_val.get_parent() as Control).offset_left = 48.0
	_bait_icon = TextureRect.new()
	_bait_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bait_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_bait_icon.position = Vector2(8, 11)
	_bait_icon.size = Vector2(42, 42)
	_bait_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_m_bait.add_child(_bait_icon)
	var lv: Array = _menu(bottom, "Locker", _open_loadout)
	_m_loadout = lv[0]
	_m_loadout.tooltip_text = "All your gear in one place  (I)"
	_action = DialButton.new(112.0)
	# On the PRESS: a button fires on release by default, which held the
	# needle until the click came back up.
	_action.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_action.pressed.connect(_act)
	# Lettered on the water under the boat (below the waiting cues).
	_place(_action, Vector2(0.5, 0.5), Vector2(-220, 150), Vector2(440, 52))
	add_child(_action)
	var gv: Array = _menu(bottom, "Log", _open_log)
	_m_log = gv[0]
	_log_dot_c = _new_dot(_m_log)
	_log_dot = int(AlmanacData.build(session.store, session.uid).get("newCount", 0)) > 0
	_log_dot_c.set_meta("on", _log_dot)
	var hv: Array = _menu(bottom, "Hold", _open_hold)
	_m_hold = hv[0]
	_hold = hv[1]
	var ov: Array = _menu(bottom, "Orders", func() -> void: locker_wanted.emit("orders", ""))
	_orders_val = ov[1]
	_bottom_fish = bottom
	_build_expedition_row()
	_blocked = Side.word(self, "", 24, Kit.DANGER_INK, true, "read")
	_blocked.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_blocked.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Under the Cast lettering (150 to 202), not across it.
	_place(_blocked, Vector2(0.5, 0.5), Vector2(-360, 208), Vector2(720, 34))

	_status = Side.word(self, "", 28, Side.ink(true), true)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dots = Kit.lift(Kit.text(self, "", "heading", Color(Kit.SEA_INK, 0.9)))
	_dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer = Side.word(self, "", 24, Side.ink(true), true, "read")
	_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_timer, Vector2(0.5, 0.5), Vector2(-150, 146), Vector2(300, 32))
	_loop._readouts(false)

	_dial = Dial.new()
	# The dial sits beside where the line goes in (placed each frame in
	# _process), so the needle, the strike and the fight are in one place.
	_place(_dial, Vector2(0.0, 0.0), Vector2.ZERO, Vector2(320, 320))
	_dial.visible = false
	_dial.mouse_filter = Control.MOUSE_FILTER_STOP
	_dial.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and phase == "hooked":
			_dial.strike())
	_dial.struck.connect(_loop._on_struck)
	add_child(_dial)
	_tide = Kit.button("Tide Turner", "accent", "small", Color("#c9a7ff"))
	# Clear of the Reel In lettering (-220 to 220), at its right.
	_place(_tide, Vector2(0.5, 0.5), Vector2(236, 154), Vector2(230, 44))
	_tide.visible = false
	_tide.pressed.connect(_loop._skip)
	add_child(_tide)

	# THE LANE (spec 1.6): one owner for the top-centre stack under the story
	# line, so each pushes the next down: the cues, the hotspot, the course.
	_lane = VBoxContainer.new()
	_lane.add_theme_constant_override("separation", 6)
	_lane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_lane, Vector2(0.5, 0.0), Vector2(-LANE_W / 2.0, LANE_Y), Vector2(LANE_W, 0))
	add_child(_lane)
	_cues = HBoxContainer.new()
	_cues.alignment = BoxContainer.ALIGNMENT_CENTER
	_cues.add_theme_constant_override("separation", 8)
	_cues.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cues.custom_minimum_size = Vector2(0, 0)
	_lane.add_child(_cues)
	_build_spot()
	_course = HBoxContainer.new()
	_course.alignment = BoxContainer.ALIGNMENT_CENTER
	_course.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_course.visible = false
	_lane.add_child(_course)
	# The one thing in reach: a cream slip with its key.
	_reach_btn = Side.Tag.new("", true)
	_reach_btn.focus_mode = Control.FOCUS_NONE
	_reach_btn.visible = false
	# (One that is held begins as it goes down, not as it comes up.)
	_reach_btn.pressed.connect(func() -> void:
		if not _reach_hold:
			_press_reach())
	_reach_btn.button_down.connect(func() -> void:
		if _reach_hold:
			_press_reach())
	add_child(_reach_btn)
	_reach_l = Side.word(_reach_btn, "", 27, Side.ink(false))
	var key: Label = SettingsSheet.Cap.new(Pad.word("E"), false, 20)
	key.name = "Key"
	_reach_btn.add_child(key)

	add_to_group("pad_hints")
	_notes.build()
	_level_seen = session.level()
	refresh()
	# What the sea owes on opening: levels not yet celebrated, then a golden
	# still waiting on an answer.
	_loop._after_catch.call_deferred(false)


## Pin a control to a point of the screen (anchor, 0..1 each way) at an offset
## from it, with a size. `position` would be measured from the top-left of the
## screen whatever the anchor; offsets are measured from the anchor.
static func _place(c: Control, anchor: Vector2, offset: Vector2, size_px: Vector2) -> void:
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x + size_px.x
	c.offset_bottom = offset.y + size_px.y


## THE STRIP a bottom row's buttons sit on: one painted board behind them all
## (Kong, 2026-12-28: five loose scraps of paper were too much on the sea).
## In a Node2D, so the row does not lay it out, and internal, so the row's
## children are still only its buttons.
func _strip(row: HBoxContainer, night: bool = false) -> void:
	var n: Node2D = Node2D.new()
	n.show_behind_parent = true
	n.draw.connect(func() -> void:
		var w: float = row.size.x
		var h: float = row.size.y
		Side.slip(n, PackedVector2Array([Vector2(-14, -2), Vector2(w + 10, -5), Vector2(w + 15, h + 3), Vector2(-9, h + 6)]), Side.paper(night)))
	row.add_child(n, false, Node.INTERNAL_MODE_FRONT)
	row.resized.connect(n.queue_redraw)


## A menu button: its name small above, its value below.
func _menu(parent: Control, key: String, on_press: Callable, night: bool = false) -> Array:
	# Words on the strip (_strip): bare until it is pointed at.
	var b: Button = Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.draw.connect(func() -> void:
		if b.is_hovered():
			Side.slip(b, PackedVector2Array([Vector2(2, 3), Vector2(b.size.x - 4, 1), Vector2(b.size.x, b.size.y - 3), Vector2(4, b.size.y - 1)]), Color(Side.ink(night), 0.09)))
	b.mouse_entered.connect(b.queue_redraw)
	b.mouse_exited.connect(b.queue_redraw)
	b.custom_minimum_size = Vector2(0, 64)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Kit.tap(b)
	b.pressed.connect(func() -> void:
		Rumble.tap(8)
		on_press.call())
	parent.add_child(b)
	var col: VBoxContainer = VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 0)
	b.add_child(col)
	var k: Label = Side.word(col, key, 20, Side.soft(night), false, "read")
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var v: Label = Side.word(col, "", 23, Side.ink(night))
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.clip_text = true
	v.set_meta("night", night)
	_menu_say(v, "")
	return [b, v]


## What stands under a word on the strip. With nothing worth saying, nothing:
## the word stands alone, larger (it said "Your loadout" under Locker).
static func _menu_say(v: Label, t: String) -> void:
	var k: Label = v.get_parent().get_child(0)
	var night: bool = v.get_meta("night")
	v.text = t
	v.visible = t != ""
	k.add_theme_font_override("font", Kit.font("read" if t != "" else "title", 700 if t != "" else 800))
	k.add_theme_font_size_override("font_size", 20 if t != "" else 25)
	k.add_theme_color_override("font_color", Side.soft(night) if t != "" else Side.ink(night))


## THE EXPEDITION SIDE'S ROW (Kong, 2026-10-02: "once you cross through,
## the bottom menu items should swap to what is relevant for navigation"):
## Crew (the roster), Recruits (the board, with a dot when new hopefuls are
## in) and Ship. More join as voyages and raids are ported.
func _build_expedition_row() -> void:
	_bottom_exp = HBoxContainer.new()
	_bottom_exp.alignment = BoxContainer.ALIGNMENT_CENTER
	_bottom_exp.add_theme_constant_override("separation", 8)
	_place(_bottom_exp, Vector2(0.5, 1.0), Vector2(-240, -84), Vector2(480, 64))
	add_child(_bottom_exp)
	_strip(_bottom_exp, true)
	var cv: Array = _menu(_bottom_exp, "Crew", func() -> void: expedition_wanted.emit("crew"), true)
	_crew_val = cv[1]
	var rv: Array = _menu(_bottom_exp, "Recruits", func() -> void: expedition_wanted.emit("recruits"), true)
	_recruit_val = rv[1]
	_recruit_dot = _new_dot(rv[0] as Control)
	var sv: Array = _menu(_bottom_exp, "Ship", func() -> void: expedition_wanted.emit("ship"), true)
	_ship_dot = _new_dot(sv[0] as Control)
	_bottom_exp.visible = false


## Which side of the seam she is on: the row and the level bar follow.
## With `animate` (a crossing, not opening the sea): the row she leaves sinks
## away, and the other rises in a button at a time.
var _side_tw: Tween


func set_side(on_expedition: bool, animate: bool = false) -> void:
	if expedition == on_expedition:
		return
	expedition = on_expedition
	# North of the seam the whole HUD is on the night paper.
	Pane.set_night(self, expedition)
	set_story(_story_st)
	var going: HBoxContainer = _bottom_exp if not expedition else _bottom_fish
	var coming: HBoxContainer = _bottom_exp if expedition else _bottom_fish
	_update_action()
	refresh()
	if _side_tw != null and _side_tw.is_valid():
		_side_tw.kill()
	if not animate:
		going.visible = false
		coming.visible = true
		return
	var home_y: float = coming.position.y
	_side_tw = create_tween()
	_side_tw.set_parallel()
	Motion.ease_exit(_side_tw, going, "modulate:a", 0.0, 0.22)
	Motion.ease_exit(_side_tw, going, "position:y", going.position.y + 26.0, 0.22)
	_side_tw.chain().tween_callback(func() -> void:
		going.visible = false
		going.modulate.a = 1.0
		going.position.y = home_y
		coming.visible = true
		coming.position.y = home_y + 26.0
		for b: Node in coming.get_children():
			(b as Control).modulate.a = 0.0)
	_side_tw.chain().tween_property(coming, "position:y", home_y, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var k: int = 0
	for b: Node in coming.get_children():
		_side_tw.parallel().tween_property(b, "modulate:a", 1.0, 0.25).set_delay(0.07 * k).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		k += 1


## The side she has crossed into, lettered over the water: its name large,
## a line under it, rising in and fading after a moment.
var _side_banner: Control = null


## why: a plain word on what just happened, once in a captain's life; it stays
## up long enough to read.
func side_banner(title: String, line: String, why: String = "") -> void:
	# One at a time: a newer one takes the sky.
	if is_instance_valid(_side_banner):
		Motion.leave(_side_banner, true, false)
	var v: VBoxContainer = VBoxContainer.new()
	_side_banner = v
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	_place(v, Vector2(0.5, 0.5), Vector2(-400, -260 if why == "" else -280), Vector2(800, 110))
	add_child(v)
	var t: Label = Kit.lift(Kit.text(v, title, "hero", Kit.SEA_INK))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# The letters draw together from wide apart as it arrives.
	var fv: FontVariation = FontVariation.new()
	fv.base_font = t.get_theme_font("font")
	fv.spacing_glyph = 16
	t.add_theme_font_override("font", fv)
	# An ink rule run out under it from the middle.
	var mid: CenterContainer = CenterContainer.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(mid)
	var rule: ColorRect = ColorRect.new()
	rule.color = Color(Kit.SEA_GOLD, 0.85)
	rule.custom_minimum_size = Vector2(0, 2)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(rule)
	var l: Label = Side.word(v, line, 28, Kit.SEA_GOLD, true, "read")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if why != "":
		v.set_meta("why_until", Time.get_ticks_msec() + 4000)
		var w: Label = Side.word(v, why, 26, Kit.SEA_INK, true, "read")
		w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.modulate.a = 0.0
	v.position.y += 14.0
	var tw: Tween = v.create_tween()
	# Its own move, so a newer banner's Motion.leave replaces it.
	v.set_meta("_motion", tw)
	tw.set_parallel()
	tw.tween_property(v, "modulate:a", 1.0, 0.45).set_delay(0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(v, "position:y", v.position.y - 14.0, 0.6).set_delay(0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(g: float) -> void: fv.spacing_glyph = int(round(g)), 16.0, 1.0, 1.1).set_delay(0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(rule, "custom_minimum_size:x", 300.0, 0.8).set_delay(0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(1.6 if why == "" else 7.5)
	tw.chain().tween_property(v, "modulate:a", 0.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.chain().tween_callback(v.queue_free)


## The expedition row's words: crew aboard, and who waits on the board.
func _paint_expedition_row() -> void:
	if _crew_val == null:
		return
	var p: Dictionary = session.profile()
	var live: int = Crew.live(session.store).size()
	var cap: int = Crew.capacity(Crew.nav_level(p), p.get("crew_hall_tier"))
	_menu_say(_crew_val, "%d/%d" % [live, cap])
	var fresh: bool = not Crew.port().is_empty() and str(p.get("last_free_recruit_date", "")) != Crew.board_key(Clock.now_ms())
	var open: int = Js.list(session.save.get("recruits")).filter(func(r: Dictionary) -> bool: return r.get("recruited") != true).size()
	_menu_say(_recruit_val, "New" if fresh else ("%d waiting" % open if open > 0 else ""))
	_recruit_dot.set_meta("on", fresh)
	_recruit_dot.queue_redraw()
	_ship_dot.set_meta("on", not Armory.unseen(p).is_empty())
	_ship_dot.queue_redraw()


## A small button on the water: the corners' one look, a flat dark slip with
## cream words.
func _water_button(t: String) -> SeaTag:
	return SeaTag.new(t)


class SeaTag:
	extends Side.Tag
	## How gold it is lit (0: not at all), for a button that is calling.
	var gold: float = 0.0:
		set(v):
			if v != gold:
				gold = v
				queue_redraw()

	func _init(t: String) -> void:
		super(t, true, true, true)
		for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			var e: StyleBox = get_theme_stylebox(st)
			e.content_margin_left = 15
			e.content_margin_right = 15
			e.content_margin_top = 4
			e.content_margin_bottom = 5
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		focus_mode = Control.FOCUS_NONE

	func _draw() -> void:
		Side.slip(self, _shape(0.0), Color(Side.OUTLINE, 0.78 if is_hovered() else 0.5).lerp(Color(Kit.SEA_GOLD, 0.95), gold * 0.8))
		var f: Font = get_theme_font("font")
		var px: int = get_theme_font_size("font_size")
		draw_string(f, Vector2(0, (size.y - f.get_height(px)) / 2.0 + f.get_ascent(px) - 1.0), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, _words.lerp(Side.OUTLINE, smoothstep(0.35, 0.6, gold)))


## The settings cog, drawn: a ring of eight teeth round a hollow hub.
## A picture on that slip, with a number or a time after it when there is one.
## Plain shapes in the words' own colour; what it is, on hover.
class SeaIcon:
	extends SeaTag
	const PIC: float = 24.0
	const EDGE: float = 11.0
	var glyph: String

	func _init(which: String, tip: String) -> void:
		super("")
		glyph = which
		tooltip_text = tip
		custom_minimum_size = Vector2(PIC + EDGE * 2.0, 38)
		say("")

	func say(t: String) -> void:
		text = t
		for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			get_theme_stylebox(st).content_margin_left = EDGE + PIC + 7.0 if t != "" else EDGE
			get_theme_stylebox(st).content_margin_right = EDGE + 2.0 if t != "" else EDGE
		update_minimum_size()
		queue_redraw()

	func _draw() -> void:
		Side.slip(self, _shape(0.0), Color(Side.OUTLINE, 0.78 if is_hovered() else 0.5).lerp(Color(Kit.SEA_GOLD, 0.95), gold * 0.8))
		var col: Color = _words.lerp(Side.OUTLINE, smoothstep(0.35, 0.6, gold))
		var o: Vector2 = Vector2(EDGE + PIC / 2.0, size.y / 2.0)
		_picture(o, col, Color(Side.OUTLINE, 0.95).lerp(Kit.SEA_GOLD, gold))
		if text != "":
			var f: Font = get_theme_font("font")
			var px: int = get_theme_font_size("font_size")
			draw_string(f, Vector2(EDGE + PIC + 7.0, (size.y - f.get_height(px)) / 2.0 + f.get_ascent(px) - 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)

	func _solid(o: Vector2, pts: Array, col: Color) -> void:
		var p: PackedVector2Array = PackedVector2Array()
		for v: Vector2 in pts:
			p.append(o + v)
		draw_colored_polygon(p, col)
		p.append(p[0])
		draw_polyline(p, col, 1.2, true)

	func _picture(o: Vector2, col: Color, cut: Color) -> void:
		match glyph:
			"house":
				_solid(o, [Vector2(-11, 0), Vector2(0, -10), Vector2(11, 0)], col)
				_solid(o, [Vector2(-7, 0), Vector2(7, 0), Vector2(7, 9), Vector2(-7, 9)], col)
				_solid(o, [Vector2(-2, 3.5), Vector2(2, 3.5), Vector2(2, 9), Vector2(-2, 9)], cut)
			"back":
				# Round and back again.
				var arc: PackedVector2Array = PackedVector2Array()
				for i: int in 19:
					arc.append(o + Vector2.from_angle(lerpf(-2.5, 1.9, i / 18.0)) * 7.8)
				draw_polyline(arc, col, 3.2, true)
				_solid(o, [Vector2(-11, -10), Vector2(-11, 0.5), Vector2(-1.5, -4.5)], col)
			"net":
				# A hull under a sail: the crew, out.
				_solid(o, [Vector2(-10, 3), Vector2(10, 3), Vector2(6.5, 9), Vector2(-6.5, 9)], col)
				_solid(o, [Vector2(-1, -10), Vector2(-1, 1), Vector2(-8, 1)], col)
				_solid(o, [Vector2(1.5, -7), Vector2(1.5, 1), Vector2(8, 1)], col)
			"map":
				# A chart in three folds, and the course across it.
				_solid(o, [Vector2(-11, -6), Vector2(-4.5, -9), Vector2(-4.5, 6), Vector2(-11, 9)], col)
				_solid(o, [Vector2(-3, -9), Vector2(3, -6), Vector2(3, 9), Vector2(-3, 6)], col)
				_solid(o, [Vector2(4.5, -6), Vector2(11, -9), Vector2(11, 6), Vector2(4.5, 9)], col)
			"bell":
				var dome: Array = []
				for i: int in 13:
					dome.append(Vector2(-6.5 * cos(PI * i / 12.0), -2.5 - 6.5 * sin(PI * i / 12.0)))
				_solid(o, dome + [Vector2(7, 3), Vector2(9.5, 6), Vector2(-9.5, 6), Vector2(-7, 3)], col)
				draw_circle(o + Vector2(0, 8.5), 2.6, col, true, -1.0, true)
			"chest":
				_solid(o, [Vector2(-10, -2), Vector2(-9, -6.5), Vector2(-6, -8.5), Vector2(6, -8.5), Vector2(9, -6.5), Vector2(10, -2)], col)
				_solid(o, [Vector2(-10, 0.5), Vector2(10, 0.5), Vector2(10, 8.5), Vector2(-10, 8.5)], col)
				_solid(o, [Vector2(-2, -1.5), Vector2(2, -1.5), Vector2(2, 3.5), Vector2(-2, 3.5)], cut)
			"crew":
				for x: float in [-5.5, 5.5]:
					draw_circle(o + Vector2(x, -5), 3.8, col, true, -1.0, true)
					var body: Array = []
					for i: int in 13:
						body.append(Vector2(x - 5.0 * cos(PI * i / 12.0), 8.0 - 7.5 * sin(PI * i / 12.0)))
					_solid(o, body, col)
			"bars":
				for b: Array in [[-7.0, 6.0], [0.0, 16.0], [7.0, 11.0]]:
					draw_rect(Rect2(o + Vector2(b[0] - 2.5, 8.0 - b[1]), Vector2(5.0, b[1])), col)
			"lines":
				for k: int in 4:
					draw_rect(Rect2(o + Vector2(-9.0, -8.0 + k * 5.0), Vector2(18.0 if k % 2 == 0 else 12.0, 2.4)), col)
			"cog":
				var pts: Array = []
				for i: int in 32:
					pts.append(Vector2.from_angle(TAU * i / 32.0 + TAU / 64.0) * (10.0 if (i % 4) < 2 else 7.4))
				_solid(o, pts, col)
				draw_circle(o, 3.2, cut, true, -1.0, true)


func _box(at: Vector2, right: bool, w: float) -> VBoxContainer:
	var b: VBoxContainer = VBoxContainer.new()
	_place(b, Vector2(1.0 if right else 0.0, 0.0), at + (Vector2(-w, 0) if right else Vector2.ZERO), Vector2(w, 120))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(b)
	return b


## THE "SOMETHING NEW" DOT on a bottom-row button (the Log, the Recruits): one
## amber, breathing while its meta "on" is set. Nothing is wrong, so not red.
func _new_dot(b: Control) -> Control:
	var d: Control = Control.new()
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d.draw.connect(func() -> void:
		if d.get_meta("on", false):
			var col: Color = Kit.CAUTION if Paper.is_night(d) else Kit.ink(Kit.CAUTION)
			var p: Vector2 = Vector2(d.size.x / 2.0 + 50.0, 17.0)
			var k: float = Motion.pulse(Time.get_ticks_msec() / 1000.0)
			d.draw_circle(p, 7.0 + k * 2.0, Color(col, 0.25))
			d.draw_circle(p, 5.0, col))
	b.add_child(d)
	return d


## THE HOTSPOT, LETTERED ON THE WATER (M6): its family and tier as an eyebrow,
## its name, the time left, and what it does, as words in the lane. No box,
## no discs. It fades in when she sails into one and out when it goes.
func _build_spot() -> void:
	_spot_badge = VBoxContainer.new()
	_spot_badge.add_theme_constant_override("separation", 0)
	_spot_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spot_badge.visible = false
	_lane.add_child(_spot_badge)
	_spot_family = Side.word(_spot_badge, "", 24, Kit.SEA_GOLD, true, "read")
	_spot_family.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sh: HBoxContainer = HBoxContainer.new()
	sh.alignment = BoxContainer.ALIGNMENT_CENTER
	sh.add_theme_constant_override("separation", 10)
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spot_badge.add_child(sh)
	_spot_name = Side.word(sh, "", 36, Side.ink(true), true)
	_spot_left = Side.word(sh, "", 24, Side.ink(true), true, "read")
	_spot_left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_spot_effect = Side.word(_spot_badge, "", 24, Side.ink(true), true, "read")
	_spot_effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spot_effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_spot_effect.custom_minimum_size = Vector2(LANE_W - 160.0, 0)
	_spot_effect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER



static func _thousands(n: float) -> String:
	return Js.thousands(n)


static func length_text(inches: float) -> String:
	if inches <= 0.0:
		return ""
	if inches < 36.0:
		return "%.1f in" % inches
	var rounded: int = int(Js.round(inches))
	return "%d' %d in" % [rounded / 12, rounded % 12]


func _streak() -> int:
	return int(Js.num(session.profile().get("current_perfect_streak")))


## Everything read off the save: the purse, the level, the streak, the bait, the hold.
func refresh() -> void:
	_notes._drain_badges()
	_clues._paint_clues()
	_paint_expedition_row()
	_paint_orders()
	var p: Dictionary = session.profile()
	var lvl: int = session.level()
	var table: Array = Rules.data()["xpTable"]
	var xp: float = Js.num(p.get("fishing_xp"))
	var frac: float = 1.0
	var left: float = 0.0
	if lvl < Rules.MAX_LEVEL:
		var lo: float = float(table[lvl - 1])
		var hi: float = float(table[lvl])
		frac = (xp - lo) / maxf(1.0, hi - lo)
		left = hi - xp
	if expedition:
		# Over the seam, on the expedition side: the Navigation level.
		var nxp: float = Js.num(p.get("expedition_xp"))
		var nlv: int = Loadout.nav_level_from_xp(nxp)
		var nt: Array = Rules.data()["navXpTable"]
		var nfrac: float = 1.0
		var nleft: float = 0.0
		if nlv < 100:
			var nlo: float = float(nt[nlv - 1])
			var nhi: float = float(nt[nlv])
			nfrac = (nxp - nlo) / maxf(1.0, nhi - nlo)
			nleft = nhi - nxp
		_xp.set_values(nlv, nfrac, nleft, "", false, -1, "nav")
	else:
		# What the next level that brings anything brings (the Fishing guide).
		if _next_for != lvl:
			_next_for = lvl
			var nx: Array = LevelUp.next_unlock(lvl)
			_next_text = "Next at %d: %s" % [int(nx[0]), nx[1]] if not nx.is_empty() else ""
		_xp.set_values(lvl, frac, left, _next_text, false, _streak(), "fishing")
	_dial.streak = _streak()
	_purse.text = "%s ⟡" % _thousands(Js.num(p.get("doubloons")))
	# The bait on the line: the one chosen while any is left, else the first held.
	var held: Array = session.baits()
	var have: bool = false
	for b: Array in held:
		if b[0] == _bait:
			have = true
			_bait_val.text = "%s  %d" % [b[1], int(b[2])]
	if _bait_icon != null:
		_bait_icon.texture = Skipper.tex(Rules.bait(_bait).get("imageUrl")) if not held.is_empty() else null
	if not have and held.size() > 0:
		_bait = held[0][0]
		_bait_val.text = "%s  %d" % [held[0][1], int(held[0][2])]
	elif held.is_empty():
		_bait_val.text = "None"
	_paint_hold()
	_update_auto()
	_update_action()


## The hold's count. While a fish is in the air to it (_hold_shown >= 0) it
## reads what it was, and changes when the fish lands.
func _paint_hold() -> void:
	var cap: int = HomeWorks.hold(session.store, session.profile())
	var count: int = _hold_shown if _hold_shown >= 0 else int(session.store.hold_count(session.uid))
	_menu_say(_hold, "%d/%d" % [count, cap])
	_hold.add_theme_color_override("font_color", Paper.RED if count >= cap else Kit.PAPER_INK)


## What is stirring in this water now ("Night: ... are feeding."), or "".
## Short on the water, the fish themselves on hover (a pad has them in full).
func set_stir(full: String) -> void:
	var text: String = full
	if full != "" and not Pad.on:
		var when: PackedStringArray = []
		for part: String in full.split("  "):
			when.append(part.get_slice(":", 0).to_lower())
		text = " and ".join(when) + " fish are feeding"
		text = text.left(1).to_upper() + text.substr(1)
	if _stir != null:
		_stir.tooltip_text = Side.folded(full.replace("  ", "\n")) if text != full else ""
		_stir.mouse_filter = Control.MOUSE_FILTER_PASS if text != full else Control.MOUSE_FILTER_IGNORE
	if _stir != null and _stir.text != text:
		_stir.text = text
		if text != "":
			Motion.rise_word(_stir)
		_notes.clear_corner.call_deferred()


func set_water(w: Dictionary) -> void:
	if w.get("id") == water.get("id"):
		return
	water = w
	_where.text = w.get("name", "Harbor approach")
	_where.visible = _where.text != ""
	if not w.is_empty():
		toast(w["name"], "name")
	_update_action()
	# The level bar follows the side of the seam she is on.
	refresh()


const _ROMAN: Array = ["I", "II", "III"]


## The hotspot the boat is in ({} for none): lettered in the lane, with its
## countdown. Its arrival IS the announcement (no toast as well).
func set_spot(h: Dictionary) -> void:
	if h.get("key") != _spot.get("key"):
		_spot = h
		if not h.is_empty():
			var def: Dictionary = Hotspots.DEFS[h["kind"]]
			var tier: int = clampi(int(h["tier"]), 1, 3)
			# The family in its own colour (the ring on the water wears it);
			# the tier in words, not discs.
			_spot_family.text = "%s, tier %s" % [str(def["family"]).left(1).to_upper() + str(def["family"]).substr(1), _ROMAN[tier - 1]]
			_spot_family.add_theme_color_override("font_color", Color(def["color"]).lerp(Kit.SEA_INK, 0.25))
			_spot_name.text = def["tiers"][tier - 1][0]
			_spot_effect.text = def["tiers"][tier - 1][1]
			_spot_badge.visible = true
			_spot_pill.visible = false
			_spot_pill.tooltip_text = _spot_effect.text
			Motion.rise_word(_spot_badge)
			var key: Variant = h.get("key")
			get_tree().create_timer(SPOT_BANNER_S).timeout.connect(func() -> void:
				if _spot.get("key") != key or not _spot_badge.visible or _spot_badge.has_meta("_going"):
					return
				_spot_badge.set_meta("_going", true)
				var tw0: Tween = Motion.note_out(_spot_badge, false)
				if tw0 != null:
					tw0.tween_callback(func() -> void: _spot_badge.remove_meta("_going"))
				else:
					_spot_badge.visible = false
					_spot_badge.remove_meta("_going")
				_spot_pill.visible = true
				Motion.rise_word(_spot_pill))
		elif _spot_pill.visible:
			_spot_pill.visible = false
		elif _spot_badge.visible and not _spot_badge.has_meta("_going"):
			_spot_badge.set_meta("_going", true)
			var tw: Tween = Motion.note_out(_spot_badge, false)
			if tw != null:
				tw.tween_callback(func() -> void: _spot_badge.remove_meta("_going"))
			else:
				_spot_badge.visible = false
				_spot_badge.remove_meta("_going")
	if not h.is_empty():
		var left: int = maxi(0, int((float(h["endsAt"]) - Clock.now_ms()) / 1000.0))
		_spot_left.text = ("%dm left" % ceili(left / 60.0)) if left >= 60 else ("%ds" % left)
		_spot_chip.text = "%s, %s" % [_spot_name.text, ("%dm" % ceili(left / 60.0)) if left >= 60 else ("%ds" % left)]


## THE COURSE CHIP: {label, eta, autopilot}, or {} for none. Built once and
## then only updated (the sea calls this twice a second), so its buttons
## keep their hover and a press never lands on a freed button.
var _course_words: Label
var _course_ap: Button
var _course_auto: bool = false


func set_course(info: Dictionary) -> void:
	if info.is_empty():
		if _course.visible:
			_course.visible = false
		return
	if _course_words == null:
		var row: HBoxContainer = HBoxContainer.new()
		row.name = "Row"
		row.add_theme_constant_override("separation", 10)
		_course.add_child(row)
		_course_words = Side.word(row, "", 28, Side.ink(true), true)
		_course_words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var x: Button = _water_button("Clear")
		x.pressed.connect(func() -> void: course_clear.emit())
		row.add_child(x)
		_course_auto = not info.get("autopilot", false)
	var on: bool = info.get("autopilot", false)
	if on != _course_auto or _course_ap == null:
		_course_auto = on
		var row2: Node = _course_words.get_parent()
		if _course_ap != null:
			_course_ap.queue_free()
		_course_ap = _water_button("Autopilot on" if on else "Autopilot")
		if on:
			(_course_ap as SeaTag)._words = Kit.SEA_GOLD
		_course_ap.pressed.connect(func() -> void: course_autopilot.emit())
		row2.add_child(_course_ap)
		row2.move_child(_course_ap, 1)
	_course_words.text = "%s, %s" % [info["label"], info["eta"]]
	if not _course.visible:
		_course.visible = true
		Motion.rise_word(_course)


## The cues, diffed by their words: a cue that stays does not bounce again,
## one that goes fades away, a new one rises in.
var _cue_labels: Dictionary = {}


func set_cues(c: Dictionary) -> void:
	var want: Array = []
	var cur: String = c.get("current", "")
	if cur != "":
		want.append(["Riding the current" if cur == "with" else ("Against the current" if cur == "against" else "Crossing a current"),
			Color("#8fe0f0") if cur == "with" else (Color("#f0a58f") if cur == "against" else Color("#c9d6e0"))])
	if c.get("full", false):
		want.append(["Full sail", Color("#f0d58a")])
	if c.get("kelp", false):
		want.append(["In the kelp", Color("#a8c483")])
	var w: String = str(c.get("weather", ""))
	if w != "":
		want.append([w, Color("#bcd0e8") if not w.begins_with("Fair wind") else Color("#d8f0c8")])
	var keep: Dictionary = {}
	for x: Array in want:
		keep[x[0]] = true
	# Those that left fade away; the separators are laid again below.
	for t: Variant in _cue_labels.keys():
		if not keep.has(t):
			var gone: Label = _cue_labels[t]
			_cue_labels.erase(t)
			if is_instance_valid(gone):
				Motion.leave(gone, true, false)
	for n: Node in _cues.get_children():
		if n.has_meta("cue_sep"):
			n.queue_free()
	var at: int = 0
	for i: int in want.size():
		if i > 0:
			var dot: Label = Side.word(null, "·", 24, Side.soft(true), true, "read")
			dot.set_meta("cue_sep", true)
			dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_cues.add_child(dot)
			_cues.move_child(dot, at)
			at += 1
		var text: String = want[i][0]
		var l: Label = _cue_labels.get(text)
		if l == null or not is_instance_valid(l):
			l = _cue_chip(text, want[i][1])
			_cue_labels[text] = l
		else:
			l.add_theme_color_override("font_color", want[i][1])
		_cues.move_child(l, at)
		at += 1


## A cue is lettering on the water, not a panel (Kong, 2026-10-01): the words
## in their tint, in the one recipe for lettering on the water.
func _cue_chip(text: String, col: Color) -> Label:
	# "Tempest: 25% slower": the name on the water, what it does on hover.
	var cut: bool = text.contains(": ") and not Pad.on
	var l: Label = Side.word(_cues, text.get_slice(": ", 0) if cut else text, 26, col, true, "read")
	if cut:
		l.tooltip_text = text.get_slice(": ", 1)
		l.mouse_filter = Control.MOUSE_FILTER_PASS
	Motion.rise_word(l)
	return l


func set_clock(label: String, sky: Dictionary = {}) -> void:
	_clock.text = label
	if not sky.is_empty() and _sky_arc != null:
		_sky_arc.u = float(sky["u"])
		_sky_arc.moon = sky["moon"] == true
		_sky_arc.queue_redraw()


var _sky_arc: SkyArc


## THE SKY IN THE CLOCK: a small arc from east to west with the sun or the
## moon where it stands in it now. Drawn in the ink of the paper the clock's
## pill is (the day's or the night's), the moon a stroked crescent.
class SkyArc:
	extends Control
	var u: float = 0.5
	var moon: bool = false

	func _ready() -> void:
		custom_minimum_size = Vector2(34, 19)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var ink: Color = Side.ink(true)
		var c: Vector2 = Vector2(size.x / 2.0, size.y - 2.0)
		var r: float = minf(size.x / 2.0 - 2.0, size.y - 4.0)
		draw_line(Vector2(0, c.y), Vector2(size.x, c.y), Color(ink, 0.35), 1.0, true)
		draw_arc(c, r, PI, TAU, 24, Color(ink, 0.3), 1.0, true)
		# East is on the right: it rises there and sets on the left.
		var at: Vector2 = c + Vector2.from_angle(-PI * u) * r
		if moon:
			draw_arc(at, 3.2, PI * 0.35, PI * 1.65, 14, ink, 1.8, true)
		else:
			draw_circle(at, 4.0, Paper.NIGHT_GOLD)


## THE CHART'S CALL (Kong, 2026-12-29: "a slightly bigger nudge to check out
## the world map at the start"): a captain under Fishing CALL_BELOW who has
## never opened the chart sees its button breathe gold, with one line under it,
## from CALL_AFTER seconds at sea until they open it. Never again after.
const CALL_BELOW: int = 10
const CALL_AFTER: float = 8.0
var _chart_btn: SeaTag
var _chart_call: Label
var _call_t: float = 0.0


const CHART_CALL: String = "There's a lot of sea out there.\nPress %s to see your chart."


## The player picked up a controller, or put it down (Pad).
func pad_changed() -> void:
	(_reach_btn.get_node("Key") as Label).text = Pad.word("E")
	_chart_call.text = CHART_CALL % Pad.word("M")
	# Laid out again round its new key.
	var t: String = _reach_text
	if _reach_btn.visible:
		_reach_text = ""
		set_reach(t, _reach_act, _reach_hold)


static func chart_key(uid: String) -> String:
	return "chart_opened:" + uid


func _chart_step(delta: float) -> void:
	if _call_t < 0.0:
		return
	if bool(Prefs.get_value(chart_key(session.uid), false)) or session.level() >= CALL_BELOW:
		_call_t = -1.0
		_chart_call.visible = false
		_chart_btn.gold = 0.0
		return
	var calm: bool = not busy() and (phase == "idle" or phase == "result")
	if calm:
		_call_t += delta
	var on: bool = calm and _call_t >= CALL_AFTER
	if on and not _chart_call.visible:
		Motion.note_in(_chart_call)
	_chart_call.visible = on
	_chart_btn.gold = (0.55 + 0.45 * Motion.pulse(_call_t)) if on else 0.0


## The recall's state: ready (0), or the milliseconds until it is.
func set_recall(left_ms: float, goes_back: bool = false) -> void:
	var pic: String = "back" if goes_back else "house"
	if _recall.glyph != pic:
		_recall.glyph = pic
		_recall.tooltip_text = "Go back where you were" if goes_back else RECALL_TIP
		_recall.queue_redraw()
	var t: String = "" if left_ms <= 0.0 else HomeBoosts.clock(left_ms)
	if _recall.text != t:
		_recall.say(t)
		_recall.modulate.a = 1.0 if left_ms <= 0.0 else 0.6


func set_trips(on: bool) -> void:
	if _trips.visible != on:
		_trips.visible = on


## The great fish a line put in here would find (GreatFish), "" for none.
var _great: String = ""


func set_great(named: String) -> void:
	if named == _great:
		return
	_great = named
	_update_action()


## The one button: Cast, Reel In, Cast Again, or why it cannot.
func _update_action() -> void:
	_blocked.text = ""
	var teal: bool = true
	match phase:
		"hooked":
			_action.text = "Reel in"
			_action.disabled = false
			teal = false
		"waiting", "reeling":
			_action.text = "…"
			_action.disabled = true
		_:
			_action.text = "Cast for %s" % _great if _great != "" else "Cast again" if phase == "result" else "Cast"
			_action.disabled = false
			if water.is_empty():
				_action.disabled = true
				_action.text = "Sail south"
			else:
				var need: float = float((Rules.data()["zones"]["minLevel"] as Dictionary).get(water["id"], 1.0))
				var p: Dictionary = session.profile()
				var lock: String = Finn.water_lock(str(water["id"]), session.level(), Js.list(p.get("finn_quests_done")), p.get("waters_kept"))
				if lock != "":
					_action.disabled = true
					_blocked.add_theme_color_override("font_color", Kit.WARN)
					_blocked.text = lock
					_action.text = ("Needs Fishing %d" % int(need)) if session.level() < need else "Finn's story first"
				elif session.store.hold_count(session.uid) >= float(HomeWorks.hold(session.store, p)):
					_blocked.add_theme_color_override("font_color", Kit.DANGER_INK)
					if Harbour.runner_ready(session.store, session.uid):
						# The Storehouse's runner: asked twice, for Space is Cast.
						_action.text = "Send it all? Press again" if _send_armed else "Send it to the Market"
						_blocked.text = "Your hold is full. The runner can take it, once a day."
					else:
						_action.disabled = true
						_action.text = "Hold full"
						_blocked.text = NextStep.full_hold(str(water["id"]))
				elif session.baits().is_empty():
					_action.disabled = true
					_action.text = "No bait"
					_blocked.add_theme_color_override("font_color", Kit.WARN)
					_blocked.text = NextStep.no_bait(p)
	_action.accent = TEAL if teal else GOLD
	_action.set_lit(not _action.disabled)
	# No fishing here: the button steps aside (the reach pill takes its place).
	_action.visible = (not water.is_empty() or (phase != "idle" and phase != "result")) and _action.text != "…"


# ── What is in reach ──────────────────────────────────────────────────────────

## The sea says what the boat can reach ("" for nothing) and what pressing it
## does. A new label pops the pill in again, as the web keys it by its text.
func set_reach(text: String, act: Callable, held: bool = false) -> void:
	_reach_act = act
	_reach_hold = held
	var show: bool = text != "" and _modal == null and (phase == "idle" or phase == "result")
	if text == _reach_text and _reach_btn.visible == show:
		return
	_reach_text = text
	_reach_btn.visible = show
	if not show:
		return
	_reach_l.text = text
	_reach_l.reset_size()
	var key: Label = _reach_btn.get_node("Key")
	key.reset_size()
	var full: float = 28.0 + _reach_l.size.x + 14.0 + key.size.x + 26.0
	# Just above the bottom row: Cast is lettered under the boat now.
	_place(_reach_btn, Vector2(0.5, 1.0), Vector2(-full / 2.0, -158.0), Vector2(full, 54))
	_reach_l.position = Vector2(28, (52.0 - _reach_l.size.y) / 2.0)
	key.position = Vector2(28.0 + _reach_l.size.x + 14.0, (52.0 - key.size.y) / 2.0)
	_reach_btn.pivot_offset = Vector2(full / 2.0, 27)
	Motion.arrive(_reach_btn, "s")


## Is it being held down: its key, the pad's button or the mouse on it.
func reach_held() -> bool:
	return _reach_btn.visible and (Input.is_action_pressed("reach") or _reach_btn.is_pressed() or water.is_empty() and Input.is_action_pressed("fish_act"))


func _press_reach() -> void:
	if _modal != null or not _reach_btn.visible or not _reach_act.is_valid():
		return
	_reach_act.call()


## The Long Cast's line under the level bar, from finnState ({} for none).
## Only on the fishing side.
func set_story(st: Dictionary) -> void:
	_story_st = st
	if expedition:
		_story.visible = false
		return
	_story.apply(st)


## Charting the northern water: its XP pours into the Navigation bar from
## the water that lifted (a bay charted whole pours big).
func nav_gain(xp: float, from: Vector2, strength: float = 0.4) -> void:
	_xp.gain(xp, from, strength)


## A job handed back: its XP pours into the level bar from the slip.
func story_pour(xp: float, from: Vector2) -> void:
	_xp.gain(xp, from, 3.0)
	refresh()


## After Finn's scene: a level crossed by a job's XP gets the level card.
func after_story() -> void:
	if session.level() > _level_seen:
		_loop._after_catch(true, false, true)


## A panel or room from the sea (ashore, a buyer, the Market) holds the HUD
## still until it closes.
func hold_for(c: Control) -> void:
	_modal = c
	_reach_btn.visible = false
	# Released once: when it says closed, or when it leaves the tree.
	var gone: Array = [false]
	var free_it: Callable = func() -> void:
		if gone[0]:
			return
		gone[0] = true
		if _modal == c:
			_modal = null
		_reach_text = ""
		refresh()
	c.tree_exited.connect(free_it)
	# A menu now fades out after it closes (Motion.dismiss): the sea is hers
	# again the moment it says closed, not when its fade has finished.
	for sg: Dictionary in c.get_signal_list():
		if sg["name"] == "closed" and (sg["args"] as Array).is_empty():
			c.connect("closed", func() -> void:
				if _modal == c:
					free_it.call(), CONNECT_ONE_SHOT)


## Whether anything is open over the sea, so the boat holds still.
func busy() -> bool:
	return _modal != null


## The Charter: its crew, a derby, the purse (game/crew_sheet.gd).
func open_crew(tab: String = "crew") -> void:
	var s: CrewSheet = CrewSheet.new()
	s.net = _crew_net()
	s._tab = tab
	_crew_menu(s)


func _crew_menu(m: SideMenu) -> void:
	if _modal != null:
		m.free()
		return
	m.session = session
	_modal = m
	m.closed.connect(func() -> void:
		_modal = null
		refresh())
	add_child(m)


## The Captain's Log, over the sea (from the Esc menu).
func open_log(view: String = "captain") -> CaptainsLog:
	if _modal != null:
		return null
	var g: CaptainsLog = CaptainsLog.new()
	g.store = session.store
	g.uid = session.uid
	g.view = view
	_modal = g
	g.closed.connect(func() -> void:
		_modal = null
		refresh())
	add_child(g)
	return g


## THE JOURNAL (the story and the people you know): from the story line, or J.
func open_journal(tab: String = "story") -> Journal:
	if _modal != null:
		return null
	var j: Journal = Journal.new()
	j.session = session
	j.tab = tab
	_modal = j
	j.closed.connect(func() -> void:
		_modal = null
		refresh())
	add_child(j)
	return j


## The Fishing Guide, over the sea (pressing the level bar).
func open_guide(view: String = "levels") -> LevelsSheet:
	if _modal != null:
		return null
	var g: LevelsSheet = LevelsSheet.new()
	g.session = session
	g._levels_view = view
	_modal = g
	g.closed.connect(func() -> void:
		_modal = null
		refresh())
	add_child(g)
	return g


## The crew's line, from the sea this HUD is on (null alone).
func _crew_net() -> CrewNet:
	var n: Node = get_parent()
	while n != null and not n is Sea:
		n = n.get_parent()
	return (n as Sea).net if n != null else null


func _open_sheet(s: Sheet) -> void:
	_modal = s
	s.closed.connect(func() -> void:
		_modal = null
		refresh())
	add_child(s)


## The Orders button: how many are ready to claim, else the board's count.
func _paint_orders() -> void:
	if _orders_val == null:
		return
	var ready: int = Orders.ready_count(session.store, session.uid)
	if ready > 0:
		_menu_say(_orders_val, "%d to claim" % ready)
		_orders_val.add_theme_color_override("font_color", Paper.MONEY)
		return
	var st: Dictionary = RulesApi.run(session.store, session.uid, "ordersState", [])
	var done: int = 0
	for i: int in 3:
		if st["claimed"][i] == true or float(st["progress"][i]) >= float(st["orders"][i]["target"]):
			done += 1
	_menu_say(_orders_val, "%d/3" % done)
	_orders_val.add_theme_color_override("font_color", Kit.PAPER_INK)


func _open_hold() -> void:
	locker_wanted.emit("hold", "")


func _open_loadout() -> void:
	locker_wanted.emit("loadout", "rod")


var _bait_icon: TextureRect


## THE BAIT PICKER (game/fishing_hud_bait.gd): opened by the Bait button.
func _toggle_bait_picker() -> void:
	await _bait_picker._toggle_bait_picker()


## The bait on the line (the Locker's Bait slot).
func set_bait(t: String) -> void:
	_bait = t
	refresh()


func _open_log() -> void:
	_log_dot = false
	_paint_log_dot()
	locker_wanted.emit("log", "")


var _m_log: Button
var _log_dot_c: Control
## Something new in the Log: a species first caught, a personal best, a
## trophy, a golden. Cleared when the Log is opened.
var _log_dot: bool = false


func _paint_log_dot() -> void:
	if _log_dot_c != null:
		_log_dot_c.set_meta("on", _log_dot)
		_log_dot_c.queue_redraw()


# ── The Auto Caster and Auto Catcher ───────────────────────────────────────────
#
# The special slot holds the Auto Caster (or the Auto Catcher, which needs it):
# tier 1 recasts on its own 1.7s after a result (3.3s after a crate), tier 2
# also reels in a fish up to its rarity 0.42s into the bite, on the catch zone
# and never the perfect. It stops for no bait, a full hold or a golden to
# answer. The switch is remembered on the profile.

func _auto_tier() -> int:
	var p: Dictionary = session.profile()
	var slot: Variant = p.get("equipped_special")
	if (slot != "auto_caster" and slot != "auto_catcher") or not Js.truthy(p.get("has_auto_caster")):
		return 0
	return 2 if Js.truthy(p.get("has_auto_catcher")) else 1


func _auto_max_rarity() -> int:
	# Either Locker (the Relentless Catcher is bought in the Don's).
	var p: Dictionary = session.profile()
	if Gauntlet.owns(p, "dg_master_catcher"):
		return 4
	if Gauntlet.owns(p, "tireless_catcher"):
		return 3
	return 2


func _update_auto() -> void:
	var tier: int = _auto_tier()
	_auto.visible = tier > 0
	_auto.text = "%s %s" % ["Auto catcher" if tier == 2 else "Auto caster", "on" if _auto_on else "off"]
	(_auto as SeaTag)._words = Kit.SEA_GOLD if _auto_on else Side.ink(true)
	_auto.queue_redraw()


func _toggle_auto() -> void:
	_auto_on = not _auto_on
	await session.act("setAutoFishing", [_auto_on])
	session.persist()
	_update_auto()


## THE ZOOM, shown while it changes (Kong): the level as a percentage, the
## default being 100%, on a small scale with the default marked; it fades a
## moment after the last change.
var _zoom_l: Label
var _zoom_t: float = 0.0


func show_zoom(z: float) -> void:
	if _zoom_l == null:
		_zoom_l = Kit.text(self, "", "value", Kit.SEA_INK)
		_zoom_l.add_theme_font_size_override("font_size", 15)
		Kit.lift(_zoom_l)
		_zoom_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_place(_zoom_l, Vector2(1.0, 1.0), Vector2(-340, -110), Vector2(320, 26))
	var pct: int = int(round(z / Sea.ZOOM_DEFAULT * 100.0))
	_zoom_l.text = "Zoom %d%%%s" % [pct, "  (default)" if pct == 100 else "  ·  default 100%"]
	_zoom_l.modulate.a = 1.0
	_zoom_t = 1.6


# ── Notes (game/fishing_hud_notes.gd) ────────────────────────────────────────

## Something happened: it comes in at the top right and stays under News.
## kind: "feats", "finds", "crew" or "sea" (HudNotes.KINDS).
func news(kind: String, title: String, line: String = "", art: Texture2D = null) -> void:
	_notes.news(kind, title, line, art)


## The News button: there once there is any, and how much of it is new.
func paint_news() -> void:
	var n: int = _notes.fresh()
	_news_btn.visible = not _notes.told.is_empty()
	_news_btn.say(str(n) if n > 0 else "")
	_news_btn._words = Kit.SEA_GOLD if n > 0 else Side.ink(true)


## Where a note folds away to.
func news_at() -> Vector2:
	return _news_btn.global_position - global_position + _news_btn.size / 2.0


func open_news() -> void:
	if _modal != null or _notes.told.is_empty() or not phase in ["idle", "result"]:
		return
	var s: NewsSheet = NewsSheet.new()
	s.notes = _notes
	_crew_menu(s)
	paint_news()


## Where the top-right lane is free from (the derby sits here).
func notes_bottom() -> float:
	return _notes.notes_bottom()


## A note on the water in the toast lane (the tones are the notes' own).
func toast(text: String, tone: String = "") -> void:
	_notes.toast(text, tone)


func _act() -> void:
	match phase:
		"idle", "result":
			cast()
		"hooked":
			_dial.strike()


# ── The loop (game/fishing_loop.gd), as other files reach it ──────────────────

func cast() -> void:
	if phase in ["idle", "result"] and not water.is_empty() and not _action.disabled and Harbour.runner_ready(session.store, session.uid):
		_send()
		return
	_send_armed = false
	await _loop.cast()


## THE STOREHOUSE'S RUNNER (core/harbour.gd): a full hold off to the Market.
var _send_armed: bool = false
var _sending: bool = false


func _send() -> void:
	if _sending:
		return
	if not _send_armed:
		_send_armed = true
		refresh()
		get_tree().create_timer(4.0).timeout.connect(func() -> void:
			if _send_armed and not _sending:
				_send_armed = false
				refresh())
		return
	_sending = true
	var r: Variant = await session.act("sendRunner", [])
	_sending = false
	_send_armed = false
	if not is_inside_tree():
		return
	if r is Dictionary and not (r as Dictionary).has("error"):
		session.persist()
		Sound.chest(true)
		Rumble.buzz([0, 30, 40, 60])
		toast("The runner sold %d fish for %s ⟡" % [int(r["fishSold"]), Js.thousands(float(r["earned"]))])
	else:
		toast(str(Js.obj(r).get("error", "The runner couldn't go.")))
	refresh()


func _set_phase(p: String) -> void:
	_loop._set_phase(p)


func _tackle() -> Dictionary:
	return _loop._tackle()


func _bite() -> void:
	_loop._bite()


func _on_struck(raw: String, angle: float) -> void:
	await _loop._on_struck(raw, angle)


func _fish_card(r: Dictionary, perfect: bool) -> void:
	_loop._fish_card(r, perfect)


func _stow_card(r: Dictionary) -> void:
	_loop._stow_card(r)


func _close_card() -> void:
	_loop._close_card()


func _process(delta: float) -> void:
	# The boosts stay bright over the darkened sea while the dial is up.
	_boosts.z_index = 2 if _dial.visible and _modal == null else 0
	_notes._badge_step(delta)
	_notes._toast_step(delta)
	_chart_step(delta)
	# One headline at a time: the story line and the lane step back while a
	# side banner has the sky, and the story line while a fight's stage is
	# lettered over the dial where it sits.
	var banner: bool = is_instance_valid(_side_banner)
	var k: float = Motion.hover_k(delta)
	_lane.modulate.a = lerpf(_lane.modulate.a, 0.0 if banner else 1.0, k)
	_story.modulate.a = lerpf(_story.modulate.a, 0.0 if banner or (_dial.visible and _status.text != "") else 1.0, k)
	# The bottom row steps back while a raid's or a dive's entry screen is up
	# (co-op walkthrough, 2026-10-11: Crew, Recruits and Ship showed under
	# it). Not while the row is changing sides (that tween owns its alpha).
	var entry: bool = _modal != null and is_instance_valid(_modal) and (_modal is ReadyScreen or _modal is GauntletEntry)
	if _side_tw == null or not _side_tw.is_valid():
		for row: HBoxContainer in [_bottom_fish, _bottom_exp]:
			if row != null and row.visible:
				row.modulate.a = lerpf(row.modulate.a, 0.0 if entry else 1.0, k)
	if _log_dot and _log_dot_c != null:
		_log_dot_c.queue_redraw()
	if _recruit_dot != null and _recruit_dot.get_meta("on", false):
		_recruit_dot.queue_redraw()
	if _zoom_t > 0.0:
		_zoom_t -= delta
		_zoom_l.modulate.a = clampf(_zoom_t / 0.5, 0.0, 1.0)
	_loop.step(delta)


func _unhandled_input(event: InputEvent) -> void:
	if _modal != null:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_J and not expedition:
		open_journal("story")
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("reach") or (event.is_action_pressed("fish_act") and water.is_empty() and _reach_btn.visible):
		_press_reach()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("fish_act"):
		if phase == "idle" or phase == "result":
			cast()
		elif phase == "hooked":
			_dial.strike()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("fish_back") and not phase in ["idle", ""]:
		# (With no line out it goes on up: Esc is the menu then, Main. It was
		# swallowed here, and only the gear opened the menu.)
		_loop.walk_away()
		get_viewport().set_input_as_handled()
