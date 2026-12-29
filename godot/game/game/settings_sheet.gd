class_name SettingsSheet
extends SideMenu
## SETTINGS (Godot port, 2026-10-04; Kong: "a much more robust settings page"),
## with no panel (game/side_menu.gd, 2026-12-28), opened from the title screen
## or the Esc menu, on that menu's side. Plain on purpose (Kong, 2026-12-29:
## "it should be more simple for settings"): a name and what changes it, no
## pictures, and a line under the name only where the name does not say it all.
##   SOUND     everything, music, effects, the sea, quiet in the background.
##   DISPLAY   window mode and size, VSync, the frame limit, the FPS counter.
##   PLAY      the bite timer (this captain's), rumble, softer flashes, the
##             combat log, the news.
##   STORY     how the story is told.
##   CONTROLS  every key and button: at sea in the field, a fight's on the sea.
##   ABOUT     the build, the saves and logs folders, the credits and licences.
## Kept by GameSettings (Prefs); applied as they change.

## Each setting: its name, and what it does where the name leaves a doubt.
const WHAT: Dictionary = {
	"vol_master": ["Everything", ""],
	"vol_music": ["Music", ""],
	"vol_sfx": ["Sound effects", ""],
	"vol_amb": ["Sea and weather", ""],
	"quiet_unfocused": ["Mute when away", "No sound while another window is in front"],
	"window_mode": ["Window", ""],
	"window_size": ["Window size", ""],
	"vsync": ["VSync", "Stops the picture tearing"],
	"fps_cap": ["Frame limit", "Fewer frames are easier on your machine"],
	"show_fps": ["Show the frame count", ""],
	"bite_timer": ["Bite timer", "Counts down to the next bite, for this captain"],
	"rumble": ["Controller rumble", ""],
	"reduce_flash": ["Softer flashes", "Gentler bursts and lightning in fights"],
	"combat_log_open": ["Full combat log", "Fights start with it open. L opens and shuts it"],
	"news": ["News", "Finds, achievements and your crew"],
	"story_speed": ["Text speed", ""],
	"story_auto": ["Turn pages by itself", "Moves on once you have had time to read"],
	"story_voices": ["Voices", "A soft sound under each speaker's words"],
}
const TABS: Dictionary = {
	"sound": ["vol_master", "vol_music", "vol_sfx", "vol_amb", "quiet_unfocused"],
	"display": ["window_mode", "window_size", "vsync", "fps_cap", "show_fps"],
	"play": ["bite_timer", "rumble", "reduce_flash", "combat_log_open", "news"],
	"story": ["story_speed", "story_auto", "story_voices"],
}
## What is done, its keys (a list per way of doing it), and its button on a pad.
const AT_SEA: Array = [
	["Sail", [["W", "A", "S", "D"], ["Arrows"]], "Left stick"],
	["Cast, reel in, confirm", [["Space"], ["Enter"]], "A"],
	["Back, walk away", [["Esc"]], "B"],
	["Talk, dock, reach", [["E"]], "Y"],
	["The chart", [["M"]], "View"],
	["The locker", [["I"]], "X"],
	["Swap bait", [["Q"]], "LB"],
	["The news", [["N"]], "RB"],
	["This menu, any time", [["Esc"]], "Menu"],
]
const IN_A_FIGHT: Array = [
	["Fire", "F", "A"], ["Volley", "V", "A, then X"], ["The Mega", "M", "A, then Y"], ["Reload", "R", "X"], ["Dodge", "D", "B"], ["Special", "S", "Y"],
	["Crew's orders", "1 to 6", "D-pad"], ["War drum", "B", "LB"], ["Next target", "Tab", "RB"], ["Lock the shot", "Space", "A"], ["The full log", "L", ""], ["Flee", "X", "View"],
]

## The choice just made, as "key/option": it keeps the focus.
var _hold: String = ""


func _init() -> void:
	heading = "Settings"
	wide = 860.0
	_tab = "sound"


func _tabs() -> Array:
	return [["sound", "Sound"], ["display", "Display"], ["play", "Play"], ["story", "Story"], ["controls", "Controls"], ["about", "About"]]


func _opened() -> void:
	Sound.plip()


func _top_bar() -> void:
	for t: Node in Side.top_bar(_right, close).get_children():
		(t as Button).text = "Back"
		(t as Button).tooltip_text = "Back (Esc)"


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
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


# ── A setting ─────────────────────────────────────────────────────────────────

func _setting(box: VBoxContainer, key: String) -> void:
	var r: Side.Row = Side.Row.new(_field, 80.0, false)
	# What changes it takes the focus, not the line.
	r.focus_mode = Control.FOCUS_NONE
	r.mouse_default_cursor_shape = Control.CURSOR_ARROW
	r.set_meta("key", key)
	box.add_child(r)
	var h: HBoxContainer = r.inside(20)
	var t: VBoxContainer = VBoxContainer.new()
	t.add_theme_constant_override("separation", -2)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(t)
	Side.word(t, WHAT[key][0], 28, r.ink())
	if WHAT[key][1] != "":
		Side.word(t, WHAT[key][1], 21, Side.soft(night), false, "read")
	if key.begins_with("vol_"):
		var s: Slide = Slide.new(night, float(_now(key)))
		var pc: Label = Side.word(h, "%d%%" % int(round(s.value * 100.0)), 24, Side.ink(night))
		pc.custom_minimum_size = Vector2(72, 0)
		pc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.value_changed.connect(func(to: float) -> void:
			_put(key, to)
			pc.text = "%d%%" % int(round(to * 100.0)))
		s.drag_ended.connect(func(_c: bool) -> void: Sound.plip())
		_control(h, s, key)
		h.move_child(pc, -1)
	elif options(key).is_empty():
		var sw: Switch = Switch.new(night, bool(_now(key)))
		sw.toggled.connect(func(to: bool) -> void:
			Sound.plip()
			_put(key, to))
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
				_hold = name_of
				_paint())
			_control(h, b, key)
			if _hold == name_of:
				b.grab_focus.call_deferred()


func _control(h: HBoxContainer, c: Control, key: String) -> void:
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.set_meta("key", key)
	h.add_child(c)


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
	_says(box, "You can't change the keys yet.")
	_title(v, "In a fight")
	_field.gap(12, v)
	var g: GridContainer = GridContainer.new()
	g.columns = 3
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
		Side.word(g, o[2], 24, Side.soft(true)).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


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
