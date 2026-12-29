class_name SettingsSheet
extends SideMenu
## SETTINGS (Godot port, 2026-10-04; Kong: "a much more robust settings page"),
## with no panel (game/side_menu.gd, 2026-12-28), opened from the title screen
## or the Esc menu, on that menu's side. The field: every setting, a picture
## and what changes it. On the sea: the one you are at, large, with how it
## stands and what it does. Tabs:
##   SOUND     everything, music, effects, the sea, quiet in the background.
##   DISPLAY   window mode and size, VSync, the frame limit, the FPS counter.
##   PLAY      the bite timer (this captain's), rumble, reduced flashes, the
##             combat log, how the story is told.
##   CONTROLS  every key and button: at sea in the field, a fight's on the sea.
##   ABOUT     the build, the saves and logs folders, the credits and licences.
## Kept by GameSettings (Prefs); applied as they change.

## Each setting: its picture, its name, what it does.
const WHAT: Dictionary = {
	"vol_master": ["set_bell.png", "Everything", "Every sound in the game, all together."],
	"vol_music": ["set_music.png", "Music", "The tunes at sea, in port and in a fight."],
	"vol_sfx": ["set_cannon.png", "Sound effects", "Reels, splashes, cannons and coins."],
	"vol_amb": ["set_shell.png", "The sea", "Waves, wind, gulls and rain."],
	"quiet_unfocused": ["set_hush.png", "Hush when away", "No sound while another window is in front."],
	"window_mode": ["set_port.png", "Window", "Whether the game fills the screen."],
	"window_size": ["set_frame.png", "Window size", "How big the window is."],
	"vsync": ["set_cogs.png", "VSync", "Matches the frames to your screen, so the picture never tears."],
	"fps_cap": ["set_reel.png", "Frame limit", "The most frames drawn in a second. Fewer is easier on your machine."],
	"show_fps": ["navigatorscompass.png", "Show the frame count", "A small counter in the corner."],
	"bite_timer": ["set_watch.png", "Bite timer", "While a line is out, how long until something bites. For this captain only."],
	"rumble": ["set_drum.png", "Rumble", "The controller shakes with your catches, fights and presses."],
	"reduce_flash": ["set_lantern.png", "Softer flashes", "Gentler bursts and lightning in fights."],
	"combat_log_open": ["set_log.png", "Full combat log", "Fights start with the whole log open down the right. L opens and shuts it."],
	"news": ["set_bell.png", "News", "What happens while you sail: finds, achievements, your crew. Shown as it comes, or only counted on the News button."],
	"story_speed": ["set_quill.png", "Story speed", "How fast the story's words are written out."],
	"story_auto": ["set_book.png", "Story turns itself", "Each line moves on by itself once you have had time to read it."],
	"story_voices": ["set_horn.png", "Voices", "A soft sound under each speaker's words."],
}
const TABS: Dictionary = {
	"sound": ["vol_master", "vol_music", "vol_sfx", "vol_amb", "quiet_unfocused"],
	"display": ["window_mode", "window_size", "vsync", "fps_cap", "show_fps"],
	"play": ["bite_timer", "rumble", "reduce_flash", "combat_log_open", "news", "story_speed", "story_auto", "story_voices"],
}
## What is done, its keys (a list per way of doing it), and its button on a pad.
const AT_SEA: Array = [
	["Sail", [["W", "A", "S", "D"], ["Arrows"]], "Left stick"],
	["Cast, reel in, confirm", [["Space"], ["Enter"]], "A"],
	["Back, walk away, this menu", [["Esc"]], "B"],
	["Talk, dock, reach", [["E"]], "Y"],
	["The chart", [["M"]], "Back"],
	["The locker", [["I"]], "X"],
	["Swap bait", [["Q"]], "LB"],
	["The news", [["N"]], "RB"],
]
const IN_A_FIGHT: Array = [
	["Fire", "F"], ["Volley", "V"], ["The Mega", "M"], ["Reload", "R"], ["Dodge", "D"], ["Repair kit", "S"],
	["War drum", "B"], ["Next target", "Tab"], ["Lock the shot", "Space"], ["The full log", "L"], ["Flee", "X"],
]

var _col: VBoxContainer
## The setting shown on the sea, and the words saying how it stands.
var _shown: String = ""
var _value: Label
## The choice just made, as "key/option": it keeps the focus.
var _hold: String = ""


func _init() -> void:
	heading = "Settings"
	wide = 860.0
	_tab = "sound"


func _tabs() -> Array:
	return [["sound", "Sound"], ["display", "Display"], ["play", "Play"], ["controls", "Controls"], ["about", "About"]]


func _opened() -> void:
	Sound.plip()


func _top_bar() -> void:
	for t: Node in Side.top_bar(_right, close).get_children():
		(t as Button).text = "Back"
		(t as Button).tooltip_text = "Back (Esc)"


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	_col = v
	_shown = ""
	if _tab == "controls":
		_controls(box, v)
	elif _tab == "about":
		_about(box, v)
	else:
		_field.gap(8, box)
		var keys: Array = (TABS[_tab] as Array).filter(func(k: String) -> bool:
			return (k != "bite_timer" or session != null) and (k != "window_size" or str(_now("window_mode")) == "windowed"))
		for k: String in keys:
			_setting(box, k)
		_show(str(_picked(keys, keys[0])))
	_hold = ""


# ── How each stands ───────────────────────────────────────────────────────────

func _now(key: String) -> Variant:
	match key:
		"bite_timer": return session.profile().get("show_wait_timer") != false
		"combat_log_open": return bool(Prefs.get_value("combat_log_open", false))
	return GameSettings.value(key)


func _put(key: String, to: Variant) -> void:
	match key:
		"bite_timer":
			await session.act("setShowWaitTimer", [to])
			session.persist()
		"combat_log_open": Prefs.set_value("combat_log_open", to)
		_: GameSettings.set_value(key, to)


## The choices a setting has, as [value, words] ([] for a switch or a volume).
static func options(key: String) -> Array:
	match key:
		"window_mode": return [["windowed", "Windowed"], ["borderless", "Borderless"], ["fullscreen", "Full screen"]]
		"window_size": return GameSettings.SIZES.map(func(s: String) -> Array: return [s, s.replace("x", "×")])
		"fps_cap": return GameSettings.CAPS.map(func(c: int) -> Array: return [c, "None" if c == 0 else str(c)])
		"news": return [["show", "Show it"], ["count", "Only count it"]]
		"story_speed": return [["slow", "Slow"], ["normal", "Normal"], ["fast", "Fast"], ["instant", "Instant"]]
	return []


func _stands(key: String) -> String:
	var now: Variant = _now(key)
	if key.begins_with("vol_"):
		return "%d%%" % int(round(float(now) * 100.0))
	for o: Array in options(key):
		if (int(o[0]) == int(now)) if key == "fps_cap" else (str(o[0]) == str(now)):
			return "No limit" if key == "fps_cap" and int(now) == 0 else str(o[1])
	return "On" if now is bool and now else "Off"


# ── A setting ─────────────────────────────────────────────────────────────────

func _setting(box: VBoxContainer, key: String) -> void:
	var r: Side.Row = Side.Row.new(_field, 88.0, false)
	# What changes it takes the focus, not the line.
	r.focus_mode = Control.FOCUS_NONE
	r.mouse_default_cursor_shape = Control.CURSOR_ARROW
	r.set_meta("key", key)
	r.mouse_entered.connect(_show.bind(key))
	box.add_child(r)
	var h: HBoxContainer = r.inside(20)
	Side.picture(h, Skipper.tex(WHAT[key][0]), 72.0, 76.0).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l: Label = Side.word(h, WHAT[key][1], 28, r.ink())
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if key.begins_with("vol_"):
		var s: Slide = Slide.new(night, float(_now(key)))
		s.value_changed.connect(func(to: float) -> void:
			_put(key, to)
			_show(key))
		s.drag_ended.connect(func(_c: bool) -> void: Sound.plip())
		_control(h, s, key)
	elif options(key).is_empty():
		var sw: Switch = Switch.new(night, bool(_now(key)))
		sw.toggled.connect(func(to: bool) -> void:
			Sound.plip()
			await _put(key, to)
			_show(key))
		_control(h, sw, key)
		r.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		r.pressed.connect(func() -> void: sw.button_pressed = not sw.button_pressed)
	else:
		h.add_theme_constant_override("separation", 14 if key == "window_size" else 22)
		for o: Array in options(key):
			var on: bool = str(o[0]) == str(_now(key)) or (key == "fps_cap" and int(o[0]) == int(_now(key)))
			var b: Side.Say = Side.Say.new(str(o[1]), 20 if key == "window_size" else 23, Side.ink(night) if on else Color(Side.soft(night), 0.85), Side.ink(night))
			b.under = on
			var to: Variant = o[0]
			var name_of: String = "%s/%s" % [key, str(to)]
			b.pressed.connect(func() -> void:
				Sound.plip()
				_put(key, to)
				_picks[_tab] = key
				_hold = name_of
				_paint())
			_control(h, b, key)
			if _hold == name_of:
				b.grab_focus.call_deferred()


func _control(h: HBoxContainer, c: Control, key: String) -> void:
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.set_meta("key", key)
	c.mouse_entered.connect(_show.bind(key))
	c.focus_entered.connect(_show.bind(key))
	h.add_child(c)


## The setting you are at, large on the sea.
func _show(key: String) -> void:
	if Motion.closing(self) or not is_instance_valid(_col):
		return
	if key == _shown:
		_value.text = _stands(key)
		return
	_shown = key
	_picks[_tab] = key
	for c: Node in _col.get_children():
		_col.remove_child(c)
		c.queue_free()
	_picture(_col, Skipper.tex(WHAT[key][0]), 0.4)
	_field.gap(10, _col)
	_title(_col, WHAT[key][1])
	_value = Side.word(_col, _stands(key), 46, Paper.NIGHT_GOLD, true)
	_field.gap(4, _col)
	_words(_col, WHAT[key][2], 26)


## A VOLUME: a flat slip that fills, dragged or moved with left and right.
class Slide:
	extends HSlider
	var night: bool

	func _init(on_dark: bool, at: float) -> void:
		night = on_dark
		min_value = 0.0
		max_value = 1.0
		step = 0.05
		value = at
		custom_minimum_size = Vector2(300, 44)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st: String in ["slider", "grabber_area", "grabber_area_highlight"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		var none: ImageTexture = ImageTexture.create_from_image(Image.create_empty(18, 18, false, Image.FORMAT_RGBA8))
		for ic: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
			add_theme_icon_override(ic, none)
		value_changed.connect(func(_v: float) -> void: queue_redraw())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _draw() -> void:
		var y: float = size.y / 2.0
		var x: float = 9.0 + (size.x - 18.0) * value
		Side.slip(self, PackedVector2Array([Vector2(0, y - 5), Vector2(size.x, y - 7), Vector2(size.x - 2, y + 5), Vector2(2, y + 7)]), Color(Side.ink(night), 0.22))
		if value > 0.0:
			Side.slip(self, PackedVector2Array([Vector2(0, y - 5), Vector2(x, y - 6), Vector2(x, y + 6), Vector2(2, y + 7)]), Paper.NIGHT_GOLD if night else Paper.MONEY)
		var g: float = 3.0 if has_focus() else 0.0
		Side.slip(self, PackedVector2Array([Vector2(x - 8 - g, y - 17 - g), Vector2(x + 9 + g, y - 19 - g), Vector2(x + 7 + g, y + 17 + g), Vector2(x - 7 - g, y + 19 + g)]), Side.ink(night))


## ON OR OFF: a slip with its handle at one end, filled when it is on.
class Switch:
	extends Button
	var night: bool

	func _init(on_dark: bool, at: bool) -> void:
		night = on_dark
		toggle_mode = true
		button_pressed = at
		flat = true
		custom_minimum_size = Vector2(92, 40)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		toggled.connect(func(_v: bool) -> void: queue_redraw())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _draw() -> void:
		var on: bool = button_pressed
		if has_focus():
			draw_polyline(PackedVector2Array([Vector2(-5, -2), Vector2(size.x + 4, -5), Vector2(size.x + 5, size.y + 2), Vector2(-2, size.y + 5), Vector2(-5, -2)]), Color(Side.ink(night), 0.6), 2.0, true)
		Side.slip(self, PackedVector2Array([Vector2(0, 9), Vector2(size.x - 2, 7), Vector2(size.x, size.y - 9), Vector2(3, size.y - 7)]), (Paper.NIGHT_GOLD if night else Paper.MONEY) if on else Color(Side.ink(night), 0.22))
		# The same handle as a volume's.
		var x: float = size.x - 24.0 if on else 0.0
		Side.slip(self, PackedVector2Array([Vector2(x, 2), Vector2(x + 24, 0), Vector2(x + 22, size.y - 2), Vector2(x + 2, size.y)]), Side.ink(night) if on else Color(Side.soft(night), 1.0))


# ── Controls ──────────────────────────────────────────────────────────────────

## A KEY: its letter on a flat slip.
class Cap:
	extends Label

	func _init(t: String, on_dark: bool, px: int = 24) -> void:
		text = t
		horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_theme_font_override("font", Kit.font("title", 800))
		add_theme_font_size_override("font_size", px)
		add_theme_color_override("font_color", Side.ink(not on_dark))
		var s: Cut = Cut.new()
		s.col = Side.paper(false) if on_dark else Paper.tone(Paper.NIGHT_PAPER)
		s.content_margin_left = 12
		s.content_margin_right = 12
		s.content_margin_top = 3
		s.content_margin_bottom = 5
		add_theme_stylebox_override("normal", s)
		custom_minimum_size = Vector2(42, 0)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE


class Cut:
	extends StyleBox
	var col: Color

	func _draw(to: RID, r: Rect2) -> void:
		RenderingServer.canvas_item_add_polygon(to, PackedVector2Array([r.position + Vector2(0, 2), Vector2(r.end.x - 2, r.position.y), r.end - Vector2(0, 2), Vector2(r.position.x + 2, r.end.y)]), PackedColorArray([col, col, col, col]))


func _controls(box: VBoxContainer, v: VBoxContainer) -> void:
	var top: HBoxContainer = _line_of(box)
	Side.word(top, "At sea", 34, Side.ink(night)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pad: Label = Side.word(top, "Controller", 22, Side.soft(night), false, "read")
	pad.size_flags_vertical = Control.SIZE_SHRINK_END
	for o: Array in AT_SEA:
		_field.gap(12, box)
		var h: HBoxContainer = _line_of(box)
		h.add_theme_constant_override("separation", 6)
		var l: Label = Side.word(h, o[0], 25, Side.ink(night), false, "read")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for i: int in (o[1] as Array).size():
			if i > 0:
				Side.word(h, " or ", 21, Side.soft(night), false, "read").size_flags_vertical = Control.SIZE_SHRINK_CENTER
			for k: String in o[1][i]:
				h.add_child(Cap.new(k, night))
		var b: Label = Side.word(h, o[2], 24, Side.ink(night))
		b.custom_minimum_size = Vector2(130, 0)
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_field.gap(26, box)
	_says(box, "Keys cannot be changed yet.")
	_title(v, "In a fight")
	_field.gap(12, v)
	var g: GridContainer = GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 9)
	v.add_child(g)
	for o: Array in IN_A_FIGHT:
		var c: Cap = Cap.new(o[1], true)
		c.size_flags_horizontal = Control.SIZE_SHRINK_END
		g.add_child(c)
		var l: Label = Side.word(g, o[0], 28, Side.ink(true), true, "read")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


func _line_of(box: VBoxContainer) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_field.pad(0, box).add_child(h)
	return h


# ── About ─────────────────────────────────────────────────────────────────────

func _about(box: VBoxContainer, v: VBoxContainer) -> void:
	_head(box, "Something wrong?")
	_says(box, "Send us the newest file in the logs folder, and what you were doing.")
	var h: HBoxContainer = _line_of(box)
	h.add_theme_constant_override("separation", 14)
	for o: Array in [["Open the logs", "user://logs"], ["Open the saves", "user://"]]:
		var b: Side.Tag = Side.Tag.new(o[0], night, true)
		b.pressed.connect(func() -> void: OS.shell_open(ProjectSettings.globalize_path(o[1])))
		h.add_child(b)
	_field.gap(12, box)
	_head(box, "Made with")
	_says(box, "The Godot Engine (godotengine.org/license), MIT licence. Copyright (c) 2014-present Godot Engine contributors; (c) 2007-2014 Juan Linietsky, Ariel Manzur.")
	_says(box, "GodotSteam (godotsteam.com), MIT licence. Copyright (c) 2015-present Gramps and contributors. Steamworks SDK (c) Valve Corporation.")
	_says(box, "Sansita and Alegreya Sans, both under the SIL Open Font Licence 1.1.")
	_picture(v, Skipper.tex("voy_coastal.png"), 0.42)
	_title(v, "Seas the Booty")
	_words(v, "By Shibling Games", 30)
	_words(v, "Build: %s" % GameSettings.build(), 24)
