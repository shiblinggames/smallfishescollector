class_name CrewHuntView
extends Control
## THE CREW'S GREAT FISH, ON THIS GAME'S SCREEN (game/crew_hunt.gd runs it on
## the founder's): the count while the crew gathers, then the fight: the fish's
## strength across the top in its three parts, your own dial in the middle over
## the open sea, the crew down the left with how each is doing, and one line
## under the dial for what matters now. Then the landing (AncientScenes).

var sea: Sea
var hunt: CrewHunt
var my_key: String = ""
var _count: Label
var _fight: Fight = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count = Side.word(self, "", 34, Side.ink(true), true)
	_count.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_count.offset_left = -500
	_count.offset_right = 500
	_count.offset_top = 150
	_count.visible = false
	hunt.changed.connect(_on)
	_on(hunt.st)


## What pressing here does ("" for nothing), for the sea's reach pill.
func reach(at: Vector2) -> Array:
	if not CrewHunt.near(at) or _fight != null:
		return []
	match hunt.phase():
		"muster":
			return [] if hunt.has(my_key) else ["Join the crew on %s" % CrewHunt.def()["name"], _ask.bind("join")]
		"fight":
			return []
	return ["Call the crew to %s" % CrewHunt.def()["name"], _ask.bind("call")]


func _ask(verb: String) -> void:
	var r: Variant = await sea.session.act("crewHunt", [verb, sea._hud._bait])
	if r is Dictionary and (r as Dictionary).has("error") and is_inside_tree():
		sea._hud.toast(str(r["error"]))


func _on(st: Dictionary) -> void:
	var p: String = hunt.phase()
	var mine: bool = hunt.has(my_key)
	_count.visible = p == "muster" and (mine or CrewHunt.near(sea._boat.position))
	if p == "fight" and mine and _fight == null:
		_fight = Fight.new()
		_fight.v = self
		sea._hold(_fight, sea._hud_layer)
	elif p != "fight" and _fight != null:
		var was: Fight = _fight
		_fight = null
		was.finish()
		if p == "won":
			_landed(st)
		elif p == "lost":
			sea._hud.toast("%s got away. %s" % [CrewHunt.def()["name"], st.get("why", "")])
	elif p == "lost" and mine:
		sea._hud.toast(str(st.get("why", "")))


func _landed(st: Dictionary) -> void:
	var w: Dictionary = st["won"]
	var pay: Dictionary = Js.obj(Js.obj(w.get("pay")).get(my_key))
	var time: String = CrewHunt.clock(float(w["secs"]))
	var line: String = "Landed in %s" % time
	if w.get("first", false):
		line = "The crew's first, in %s" % time
	elif w.get("best", false):
		line = "The crew's best time: %s, down from %s" % [time, CrewHunt.clock(float(w["was"]))]
	await get_tree().create_timer(0.7).timeout
	if not is_inside_tree():
		return
	await sea._hud._loop._scene("great", CrewHunt.def().merged({ "id": "landlord", "line": line, "foot": "+%s Fishing XP    +%s ⟡" % [Js.thousands(Js.num(pay.get("xp"))), Js.thousands(Js.num(pay.get("coin")))] }))
	if is_inside_tree():
		sea._hud.refresh()
		sea._hud._loop._after_catch(true, false, true)


func _process(_delta: float) -> void:
	if _count.visible:
		var n: int = Js.list(hunt.st.get("rows")).size()
		_count.text = "%s: %d in, casting in %d" % [CrewHunt.def()["name"], n, int(ceil(hunt.left()))] if n > 1 else "Waiting on one more captain: %d" % int(ceil(hunt.left()))


## The fight itself. Holds the sea (FishingHud.hold_for) while it is up.
class Fight:
	extends Control

	const FACE: float = 84.0
	const ROW: float = 112.0
	## How long each result holds the needle before the next try.
	const HOLD: Dictionary = { "perfect": 0.7, "catch": 0.7, "miss": 1.4, "penalty": 2.1 }
	const WIDE: float = 860.0

	var v: CrewHuntView
	var dial: Dial
	var _scrim: ColorRect
	var _clock: Label
	var _chain: Label
	var _says: Label
	var _big: Label
	var _names: Dictionary = {}
	var _mods: Dictionary = {}
	var _shown: float = 0.0
	var _part: int = -1
	var _pull: bool = false
	var _n: int = 0
	var _next: float = 0.5
	var _say_t: float = 0.0
	var _t: float = 0.0
	var _leave_t: float = 0.0
	var _done: bool = false
	var _flash: Dictionary = {}
	var _faces: Dictionary = {}
	var _loud: float = 0.0

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		_scrim = ColorRect.new()
		_scrim.color = Color(Kit.SCRIM_BASE, 0.0)
		_scrim.show_behind_parent = true
		_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_scrim)
		create_tween().tween_property(_scrim, "color:a", 0.7, 0.4)
		# (Its own words have the screen: the sea's step out, and come back after.)
		create_tween().tween_property(v.sea._hud, "modulate:a", 0.0, 0.3)
		var name_l: Label = _at_top(str(CrewHunt.def()["name"]), 54, 26.0)
		name_l.add_theme_color_override("font_color", Side.ink(true))
		_clock = _at_top("", 30, 142.0)
		_chain = _at_top("", 32, 178.0)
		dial = Dial.new()
		dial.size = Vector2(360, 360)
		dial.easy = true
		dial.water = str(CrewHunt.def()["zone"])
		dial.mouse_filter = Control.MOUSE_FILTER_STOP
		dial.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				dial.strike())
		dial.struck.connect(_struck)
		add_child(dial)
		_big = Side.word(self, "", 62, Paper.NIGHT_GOLD, true)
		_says = Side.word(self, "", 32, Side.ink(true), true, "read")
		for l: Label in [_big, _says]:
			l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
			l.offset_left = -640
			l.offset_right = 640
		_big.offset_top = -196
		_says.offset_top = -112
		_mods = v.sea._hud._tackle()
		v.sea._boat.set_pose("wait")
		Sound.bite()
		Rumble.buzz(Rumble.BITE)
		resized.connect(_place)
		_place()
		_shown = 3.0
		v.hunt.changed.connect(_on)
		_on(v.hunt.st)

	func _at_top(t: String, px: int, y: float) -> Label:
		var l: Label = Side.word(self, t, px, Side.soft(true), true, "title" if px > 40 else "read")
		l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		l.offset_left = -500
		l.offset_right = 500
		l.offset_top = y
		return l

	func _place() -> void:
		dial.position = (size - dial.size) / 2.0 + Vector2(0, 24)

	func _me() -> Dictionary:
		for r: Dictionary in Js.list(v.hunt.st.get("rows")):
			if r["key"] == v.my_key:
				return r
		return {}

	func _say(t: String, hold: float = 3.0) -> void:
		_says.text = t
		_say_t = hold

	func _on(st: Dictionary) -> void:
		if _done or str(st.get("phase", "")) != "fight":
			return
		var pull: bool = st["pull"]
		if int(st["part"]) != _part:
			_part = int(st["part"])
			_next = maxf(_next, 0.9)
			dial.spinning = false
			_say(["Pass perfects between you. Each one after a crewmate's hits harder.", "It puts out your lights now. A crewmate's perfect lights your dial again.", "Last of its strength. Hold on together."][_part], 6.0)
		if pull != _pull:
			_pull = pull
			_loud = 1.0
			if pull:
				# (A needle already turning may be this captain's perfect.)
				_say("Every captain, land a perfect before it gets its breath back", 60.0)
				Rumble.buzz(Rumble.PERFECT)
			else:
				_say_t = minf(_say_t, 5.0)
		var last: Dictionary = Js.obj(st.get("last"))
		if int(Js.num(last.get("n"))) > _n:
			_n = int(last["n"])
			_told(last)
		if _me().get("pulled", false) and _pull:
			dial.spinning = false
			_next = 0.0

	## What someone's strike did, on their row and, when it touches you, in words.
	func _told(last: Dictionary) -> void:
		var res: String = str(last["result"])
		if res == "slack":
			_say("One perfect short. It took some strength back.", 3.5)
			return
		var off: float = float(last["off"])
		_flash[last["key"]] = { "t": 1.5, "good": res in ["perfect", "catch"], "word": { "perfect": "Perfect", "catch": "Holding", "miss": "Missed", "penalty": "Snagged" }[res] + ("  %s" % String.num(off, 1).trim_suffix(".0") if off > 0.0 else "") }
		if last["lit"] == v.my_key:
			_say("%s lit your dial again" % last["name"])
			Sound.streak(4)
		elif last["key"] == v.my_key and str(last["lit"]) != "":
			for r: Dictionary in v.hunt.st["rows"]:
				if r["key"] == last["lit"]:
					_say("You lit %s's dial" % r["name"])
		elif res == "perfect" and last["key"] != v.my_key:
			Sound.streak(clampi(int(v.hunt.st["chain"]), 1, 8))

	func _begin() -> void:
		var d: Dictionary = CrewHunt.def()
		var diff: float = float(d["difficulty"])
		var zd: Dictionary = (Rules.data()["dial"]["zoneDifficulty"] as Dictionary).get(d["zone"], {})
		var zones: Array = Dial.build_zones(diff, _mods["hook"], _mods["line"], float(zd.get("catchMultiplier", 1.0)),
			Rules.level_catch_bonus(float(_mods["level"])) + float(_mods["baitCatch"]) + float(_mods["rodCatch"]), float(_mods["rodPerfect"]) + 1.0)
		var sp: Dictionary = (Rules.data()["dial"]["fishDifficultySpeed"] as Array)[clampi(int(diff) - 1, 0, 4)]
		dial.mechanic = str((d["stages"] as Array)[_part])
		dial.streak = mini(int(v.hunt.st.get("chain", 0)), 8)
		dial.begin(zones, randf_range(float(sp["speedMin"]), float(sp["speedMax"])) * float(_mods["reel"]))
		Sound.dial_start(diff)

	func _struck(raw: String, _angle: float) -> void:
		var res: String = "miss" if raw == "penalty" and _mods["snagImmune"] else raw
		if not res in ["perfect", "catch"] and float(_mods["retry"]) > 0.0 and randf() < float(_mods["retry"]):
			_say("Second Wind", 1.2)
			dial.respin()
			return
		Sound.dial_stop()
		if res == "perfect":
			Sound.perfect()
			Rumble.buzz(Rumble.PERFECT)
		else:
			Rumble.tap(6)
			if res == "catch":
				Sound.line_in()
		_next = float(HOLD[res])
		v.hunt.strike(res)

	func _process(delta: float) -> void:
		_t += delta
		_loud = move_toward(_loud, 0.0, delta)
		_leave_t = maxf(0.0, _leave_t - delta)
		var st: Dictionary = v.hunt.st
		if _done or str(st.get("phase", "")) != "fight":
			queue_redraw()
			return
		var me: Dictionary = _me()
		var waits: bool = _pull and me.get("pulled", false)
		if not dial.spinning and not waits:
			_next -= delta
			if _next <= 0.0:
				_begin()
		# The dark holds until a crewmate lights it.
		if me.get("dark", false):
			dial._dark = maxf(dial._dark, 0.25)
		dial.modulate.a = move_toward(dial.modulate.a, 0.35 if waits else 1.0, delta * 3.0)
		# The strength runs down smoothly, one part after another.
		var want: float = 3.0 - _part - 1.0 + (0.0 if _pull else float(st["left"]) / maxf(0.01, float(st["full"])))
		_shown = move_toward(_shown, want, delta * maxf(0.25, absf(_shown - want) * 3.0))
		_clock.text = "%s left" % CrewHunt.clock(v.hunt.left())
		_clock.add_theme_color_override("font_color", Kit.DANGER_INK if v.hunt.left() < 30.0 else Side.soft(true))
		var chain: int = int(st["chain"])
		_chain.text = "Chain of %d perfects: each hits %s times as hard" % [chain, String.num(CrewHunt.power(chain), 2).trim_suffix(".0")] if chain >= 2 and not _pull else ""
		_chain.add_theme_color_override("font_color", Paper.NIGHT_GOLD)
		_say_t -= delta
		_big.text = "All together  %d" % int(ceil(v.hunt.left("pullSecs"))) if _pull else ""
		if _leave_t > 0.0:
			_says.text = "Press again to let go of the line"
		elif waits:
			_says.text = "Yours is in. Waiting on the rest of the crew."
		elif me.get("dark", false):
			_says.text = "Your dial is dark. A crewmate's perfect will light it."
		elif _say_t <= 0.0:
			_says.text = ""
		for k: String in _flash.keys():
			_flash[k]["t"] = float(_flash[k]["t"]) - delta
			if float(_flash[k]["t"]) <= 0.0:
				_flash.erase(k)
		queue_redraw()

	func _draw() -> void:
		# Its strength: three strokes of the brush, one for each part.
		var x0: float = size.x / 2.0 - WIDE / 2.0
		var each: float = WIDE / 3.0
		for i: int in 3:
			var a: Vector2 = Vector2(x0 + i * each + 8.0, 118.0)
			var full: float = each - 16.0
			_bar(a, full, 22.0, Color(0.03, 0.09, 0.12, 0.8))
			var part: float = clampf(_shown - i, 0.0, 1.0)
			if part > 0.004:
				_bar(a, full * part, 17.0, Side.ink(true).lerp(Paper.NIGHT_GOLD, 0.6 * _loud))
		# The crew: each captain's own face, their name, and how they are doing.
		var rows: Array = Js.list(v.hunt.st.get("rows"))
		var y: float = maxf(230.0, size.y / 2.0 - rows.size() * ROW / 2.0)
		var title: Font = Kit.font("title", 800)
		var read: Font = Kit.font("read", 700)
		for r: Dictionary in rows:
			var pic: Texture2D = _face(str(r["key"]))
			var dark: bool = r["dark"]
			if pic != null:
				var w: float = FACE * pic.get_width() / maxf(1.0, pic.get_height())
				draw_texture_rect(pic, Rect2(56.0 + (FACE - w) / 2.0, y, w, FACE), false, Color(0.3, 0.35, 0.42) if dark else Color.WHITE)
			Side.breath(self, title, Vector2(158, y + 38), "You" if r["key"] == v.my_key else str(r["name"]), 30)
			draw_string(title, Vector2(158, y + 38), "You" if r["key"] == v.my_key else str(r["name"]), HORIZONTAL_ALIGNMENT_LEFT, 330.0, 30, Side.ink(true))
			var word: String = "%d perfect%s" % [int(r["perfects"]), "" if int(r["perfects"]) == 1 else "s"]
			var col: Color = Side.soft(true)
			if _pull:
				word = "Ready" if r["pulled"] else "Still to land one"
				col = Paper.NIGHT_GOLD if r["pulled"] else Side.ink(true)
			elif _flash.has(r["key"]):
				word = _flash[r["key"]]["word"]
				col = Side.ink(true) if _flash[r["key"]]["good"] else Kit.DANGER_INK
			elif dark:
				word = "In the dark"
				col = Kit.DANGER_INK
			Side.breath(self, read, Vector2(158, y + 72), word, 26)
			draw_string(read, Vector2(158, y + 72), word, HORIZONTAL_ALIGNMENT_LEFT, 330.0, 26, col)
			y += ROW

	## A level stroke with a square start and a dry end.
	func _bar(a: Vector2, w: float, h: float, c: Color) -> void:
		var b: Vector2 = a + Vector2(w, 0)
		var dry: float = minf(10.0, w * 0.4)
		FxSheet.ribbon(self, PackedVector2Array([a, a + Vector2(minf(6.0, w * 0.2), 0), b - Vector2(dry, 0), b]), PackedFloat32Array([h * 0.8, h, h, h * 0.55]), c)

	func _face(key: String) -> Texture2D:
		if not _faces.has(key):
			var look: Variant = v.sea.session.profile().get("character_color") if key == v.my_key else null
			if key != v.my_key and v.sea._mates.has(key):
				look = (v.sea._mates[key] as Shipmate)._look.get("color")
			_faces[key] = Skipper.look_art(Js.nz(look, "default"))
		return _faces[key]

	func _unhandled_input(event: InputEvent) -> void:
		if _done:
			return
		if event.is_action_pressed("fish_act") and not event.is_echo():
			dial.strike()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("fish_back") and not event.is_echo():
			get_viewport().set_input_as_handled()
			if _leave_t > 0.0:
				v.sea.session.act("crewHunt", ["leave"])
				v._fight = null
				finish()
			else:
				_leave_t = 2.5

	func finish() -> void:
		if _done:
			return
		_done = true
		dial.spinning = false
		Sound.dial_stop()
		v.sea._boat.set_pose("rest")
		v.sea._hud.create_tween().tween_property(v.sea._hud, "modulate:a", 1.0, 0.4)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if v.hunt.changed.is_connected(_on):
			v.hunt.changed.disconnect(_on)
		var tw: Tween = create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.45)
		tw.tween_callback(queue_free)
