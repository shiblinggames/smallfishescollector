extends Control
## THE DIAL LAB: try the fishing dial's tricks, one or several at once, with
## no fishing, no captain and no save. Not in the shipped game (tests/ is
## left out of the build).
##   node tools/play.mjs --dials
## Click a trick to switch it on or off; Space (or a click on the dial) reels
## in and the next one starts by itself. Fish 1 to 5 is how hard the fish is.
## For pictures: DIAL_SHOT=<out.png> DIAL_TRICKS=ink,turn DIAL_WAIT=1.4
## (and DIAL_WATER=0 to 4, DIAL_SKY=0 to 3)

const NEW: Array = [["rock", "Rocking"], ["turn", "Rotation"], ["ink", "Ink"], ["lantern", "Lantern"], ["reverse", "Reversal"]]
const OLD: Array = [["gyre", "Fast rocking"], ["drift", "Fast rotation"], ["shrink", "Shrinking"], ["split", "Split"], ["randomize", "Jumping"], ["precision", "Perfect only"], ["blackout", "Blackout"]]
const LINES: Dictionary = {
	"rock": "The ring rocks side to side.", "turn": "The ring turns slowly.", "ink": "Ink covers part of the ring, then drips away.",
	"lantern": "Dark, except for a light at the needle.", "reverse": "The needle turns back now and then.",
}
## Tackle to try it with: hook tier, reel tier, fishing level.
const TACKLE: Array = [["Starter tackle", 0, 0, 1], ["Middle tackle", 4, 3, 40], ["Best tackle", 8, 99, 100]]

const WATER: Array = [["shallows", "Shallows"], ["open_waters", "Open Waters"], ["deep", "Deep"], ["abyss", "Abyss"], ["ancient_deep", "Ancient Deep"]]
const SKY: Array = ["Fair", "Rain", "Storm", "Fog"]

var dial: Dial
var on: Array[String] = []
var fish: int = 2
var gear: int = 1
var water: int = 0
var sky: int = 0
var tally: Dictionary = {}
var _buttons: Dictionary = {}
var _say: Label
var _count: Label
var _about: Label
var _gen: int = 0


func _ready() -> void:
	theme = UiTheme.make()
	add_child(Sound.new())
	var sea: ColorRect = ColorRect.new()
	sea.color = Color(0.07, 0.24, 0.3)
	sea.set_anchors_preset(PRESET_FULL_RECT)
	sea.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(sea)
	dial = Dial.new()
	dial.size = Vector2(320, 320)
	dial.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			dial.strike())
	dial.struck.connect(_struck)
	add_child(dial)
	_say = _line(28, 60.0)
	_count = _line(17, 100.0)
	_about = _line(18, 24.0)

	var side: VBoxContainer = VBoxContainer.new()
	side.position = Vector2(36, 30)
	side.custom_minimum_size = Vector2(230, 0)
	side.add_theme_constant_override("separation", 7)
	add_child(side)
	_head(side, "New tricks")
	for t: Array in NEW:
		_trick(side, t)
	_head(side, "The Ancient Deep's (gentler elsewhere)")
	for t: Array in OLD:
		_trick(side, t)
	_button(side, "Plain dial", func() -> void:
		on.clear()
		_again())

	var right: VBoxContainer = VBoxContainer.new()
	right.set_anchors_preset(PRESET_TOP_RIGHT)
	right.offset_left = -250.0
	right.offset_top = 30.0
	right.offset_right = -36.0
	right.add_theme_constant_override("separation", 7)
	add_child(right)
	_head(right, "Fish")
	for i: int in 5:
		_buttons["fish%d" % (i + 1)] = _button(right, "%d  %s" % [i + 1, ["Easiest", "Easy", "Medium", "Hard", "Hardest"][i]], func() -> void:
			fish = i + 1
			_again())
	_head(right, "Tackle")
	for i: int in TACKLE.size():
		_buttons["gear%d" % i] = _button(right, str(TACKLE[i][0]), func() -> void:
			gear = i
			_again())
	_head(right, "Water")
	for i: int in WATER.size():
		_buttons["water%d" % i] = _button(right, str(WATER[i][1]), func() -> void:
			water = i
			_again())
	_head(right, "Weather")
	for i: int in SKY.size():
		_buttons["sky%d" % i] = _button(right, str(SKY[i]), func() -> void:
			sky = i
			_again())
	water = int(OS.get_environment("DIAL_WATER"))
	sky = int(OS.get_environment("DIAL_SKY"))
	if OS.get_environment("DIAL_TRICKS") != "":
		for t: String in OS.get_environment("DIAL_TRICKS").split(","):
			on.append(t)
	_again()
	if OS.get_environment("DIAL_SHOT") != "":
		_film()


func _film() -> void:
	# DIAL_WAIT=turn: just after the needle first turns back.
	# (crack, black: just after the ring first jumps, the first blackout.)
	var until: Dictionary = {
		"turn": func() -> bool: return dial.tricks._to < 0.0,
		"crack": func() -> bool: return not dial.tricks._cracks.is_empty(),
		"black": func() -> bool: return dial._dark > 0.0,
	}
	var wait_for: Callable = until.get(OS.get_environment("DIAL_WAIT"), func() -> bool: return true)
	while not wait_for.call():
		await get_tree().process_frame
	await get_tree().create_timer(maxf(0.13, float(OS.get_environment("DIAL_WAIT")))).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("DIAL_SHOT"))
	get_tree().quit()


func _line(px: int, below: float) -> Label:
	var l: Label = Label.new()
	l.add_theme_font_size_override("font_size", px)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.set_meta("below", below)
	add_child(l)
	return l


func _head(box: Control, t: String) -> void:
	var l: Label = Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 17)
	box.add_child(l)


func _button(box: Control, t: String, press: Callable) -> Button:
	var b: Button = Kit.button(t, "secondary", "small")
	# Space is the reel's, never a button's.
	b.focus_mode = FOCUS_NONE
	b.pressed.connect(press)
	box.add_child(b)
	return b


func _trick(box: Control, t: Array) -> void:
	_buttons[t[0]] = _button(box, t[1], func() -> void:
		if on.has(t[0]):
			on.erase(t[0])
		else:
			on.append(t[0])
		_again())


func _zones(breath: float = 0.0) -> Array:
	var g: Array = TACKLE[gear]
	var z: Array = Dial.build_zones(fish, float(g[1]), 1.0, 1.0, Rules.level_catch_bonus(float(g[3])) - breath, 1.0)
	for m: String in ["precision", "split"]:
		if on.has(m):
			z = BossFight.apply_mods(z, m, 0.0)
	return BossFight.apply_mods(z, "", breath) if on.has("shrink") else z


func _again() -> void:
	_gen += 1
	for k: String in _buttons:
		var lit: bool = on.has(k) or k == "fish%d" % fish or k in ["gear%d" % gear, "water%d" % water, "sky%d" % sky]
		(_buttons[k] as Button).modulate = Color(1.0, 0.86, 0.5) if lit else Color.WHITE
	var sp: Dictionary = (Rules.data()["dial"]["fishDifficultySpeed"] as Array)[fish - 1]
	var reels: Array = Rules.data()["reels"]
	var reel: Dictionary = reels[clampi(int(TACKLE[gear][2]), 0, reels.size() - 1)]
	dial.mechanic = "+".join(on)
	dial.easy = water != 4
	dial.water = str(WATER[water][0])
	dial.rebuild = _zones if on.has("shrink") else Callable()
	dial.blackout_chance = (DialTricks.EASY_DARK if dial.easy else 0.12 * fish / 5.0) if on.has("blackout") else 0.0
	dial.begin(_zones(), randf_range(float(sp["speedMin"]), float(sp["speedMax"])) * float(reel["needleSpeedMultiplier"]))
	_say.text = ""
	var about: Array = on.filter(func(t: String) -> bool: return LINES.has(t)).map(func(t: String) -> String: return LINES[t])
	_about.text = "  ".join(about) if not about.is_empty() else "Space to reel in"
	_tell()


func _key() -> String:
	return "%s|%d|%d" % [dial.mechanic, fish, gear]


func _tell() -> void:
	var t: Dictionary = tally.get(_key(), {})
	var n: int = 0
	for v: int in t.values():
		n += v
	_count.text = "" if n == 0 else "%d perfect   %d caught   %d missed   %d snagged" % [t.get("perfect", 0), t.get("catch", 0), t.get("miss", 0), t.get("penalty", 0)]


func _struck(result: String, _angle: float) -> void:
	var t: Dictionary = tally.get_or_add(_key(), {})
	t[result] = int(t.get(result, 0)) + 1
	_say.text = { "perfect": "Perfect!", "catch": "Caught", "miss": "Got away", "penalty": "Snagged" }[result]
	if result == "perfect":
		Sound.perfect()
	elif result == "catch":
		Sound.line_in()
	else:
		Sound.slack()
	_tell()
	var gen: int = _gen
	await get_tree().create_timer(1.1).timeout
	if gen == _gen:
		_again()


## A storm's lightning, on the sea's own clock for a strike.
var _strike: float = 0.0


func _process(delta: float) -> void:
	_strike += delta
	if _strike > 5.0:
		_strike = 0.0
	dial.tricks.rain = [0.0, 0.5, 1.0, 0.0][sky]
	dial.tricks.fog = 1.0 if sky == 3 else 0.0
	dial.tricks.flash = SquallFx.strike_light(_strike) if sky == 2 else 0.0
	dial.position = (size - dial.size) / 2.0 + Vector2(0, -40)
	for l: Label in [_say, _count, _about]:
		l.size = Vector2(size.x, 30)
		l.position = Vector2(0, (dial.position.y + dial.size.y + 74.0 + float(l.get_meta("below"))) if l != _about else 40.0)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_accept") or (e is InputEventKey and (e as InputEventKey).pressed and not e.is_echo() and (e as InputEventKey).physical_keycode == KEY_SPACE):
		dial.strike()
