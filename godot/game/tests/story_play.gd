extends SceneTree
## EVERY STOP, ON SCREEN, BY HAND (2026-12-31, Kong's overnight playthrough).
## Takes the saves tests/story_run.gd kept at each step and opens them in the
## real game, where a hand presses what a player can see: sails up, presses E,
## reads the scene, picks, fights the raid turn by turn, and shuts what is
## left. A stop passes when it is done, the sea is clear again, the helm turns
## the ship and the story has a next heading. Real mouse and key events, so a
## button that is covered, off the screen or dead fails as it would for a player.
##
##   godot --headless --fixed-fps 30 --path godot/game -s tests/story_play.gd -- --from=mid [--shard=0/8] [--only=krust] [--mode=play|break] [--seed=1] [--steps=250]
##
## --mode=break: the same saves in clumsy hands: anything on the screen is
## pressed at any moment, menus shut half open, fights walked out on, the
## captain put away and taken up again in the middle of things. After every
## bout the hand leaves everything alone and the sea must come back.

var main: Main
var played: float = 0.0
var ahead: float = 0.0
var base: float = 0.0
var bad: int = 0
var stops: int = 0
var home: String = ""
var uid: String = ""
var last: PackedStringArray = []
var rolls: RandomNumberGenerator = RandomNumberGenerator.new()


func _process(delta: float) -> bool:
	played += delta
	Engine.time_scale = 1.0
	Engine.max_fps = 0
	return false


func _init() -> void:
	var from: String = "mid"
	var only: String = ""
	var mode: String = "play"
	var shard: PackedStringArray = ["0", "1"]
	var steps: int = 250
	var sd: int = 1
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--from="):
			from = a.trim_prefix("--from=")
		elif a.begins_with("--only="):
			only = a.trim_prefix("--only=")
		elif a.begins_with("--mode="):
			mode = a.trim_prefix("--mode=")
		elif a.begins_with("--shard="):
			shard = a.trim_prefix("--shard=").split("/")
		elif a.begins_with("--steps="):
			steps = int(a.trim_prefix("--steps="))
		elif a.begins_with("--seed="):
			sd = int(a.trim_prefix("--seed="))
	seed(sd * 1000 + int(shard[0]))
	rolls.seed = sd * 1000 + int(shard[0])
	home = "user://story_play/%s_%s_%s_%d" % [mode, from, shard[0], sd]
	Captains.dir_override = home + "/captains"
	Charter.dir_override = home + "/charters"
	Prefs.path = home + "/prefs.cfg"
	for d: String in [Captains.dir_override, Charter.dir_override]:
		DirAccess.make_dir_recursive_absolute(d)
		for f: String in DirAccess.get_files_at(d):
			DirAccess.remove_absolute("%s/%s" % [d, f])
	var dir: String = "user://story_run/%s/snaps" % from
	var files: Array = Array(DirAccess.get_files_at(dir)).filter(func(f: String) -> bool: return f.ends_with(".json") and (only == "" or f.contains(only)))
	if mode == "play":
		files = files.filter(func(f: String) -> bool: return f.contains("_node_"))
	files.sort()
	Clock.install(func() -> float: return base + (played + ahead) * 1000.0)
	root.size = Vector2i(1920, 1080)
	var first: bool = true
	for i: int in files.size():
		if i % int(shard[1]) != int(shard[0]):
			continue
		await _load("%s/%s" % [dir, files[i]], first)
		first = false
		stops += 1
		var name: String = str(files[i]).get_basename()
		var ms: int = Time.get_ticks_msec()
		var was: int = bad
		print("> %s" % name)
		if mode == "play":
			await _stop(name.substr(name.find("_node_") + 6))
		else:
			await _bout(name, steps)
		print("%s %s  %.0f s of play in %.0f s" % ["ok    " if bad == was else "FAILED", name, played, (Time.get_ticks_msec() - ms) / 1000.0])
	print("story_play: %d stops, %d failed" % [stops, bad])
	Clock.install(Callable())
	quit(0 if bad == 0 else 1)


func _load(path: String, first: bool) -> void:
	var text: String = FileAccess.get_file_as_string(path)
	var got: Dictionary = SaveFile.deserialize(text, [])
	uid = str(got["save"]["uid"])
	played = 0.0
	ahead = 0.0
	base = Time.get_unix_time_from_datetime_string(str(got["saved_at"]).trim_suffix("Z").get_slice(".", 0)) * 1000.0
	if first:
		_put(path)
		Main.straight_to_sea = true
		main = (load("res://main.tscn") as PackedScene).instantiate()
		root.add_child(main)
	else:
		if main._screen is Sea:
			(main._screen as Sea).left.emit()
			await _pass(1.0)
		# (Leaving writes the save, so the next one goes in after.)
		_put(path)
		(main._screen as Title).play.emit(uid)
	await _pass(2.0)
	if not main._screen is Sea:
		_fail("the save opens")


func _put(path: String) -> void:
	DirAccess.copy_absolute(path, "%s/%s.json" % [Captains.dir_override, uid])


# ── A stop, played ───────────────────────────────────────────────────────────

func _stop(id: String) -> void:
	var sea: Sea = _sea()
	var n: Dictionary = Campaign.node(id)
	last.clear()
	await _clear()
	sea._campaign.refresh()
	var at: Variant = sea._campaign.node_at(id)
	if not at is Vector2:
		_fail("%s stands on the water" % id)
		return
	if sea._campaign.next_id != id:
		_fail("%s is the next heading (it says %s)" % [id, sea._campaign.next_id])
	if not await _sail_to(id, at):
		return
	_key(KEY_E)
	var fights: int = 0
	var fought: bool = false
	var until: float = played + 1500.0
	var quiet: float = 0.0
	while played < until:
		await _pass(0.3)
		if _stage() != null and not fought:
			fought = true
			fights += 1
			_arm()
		if _stage() == null:
			fought = false
		if _calm():
			quiet += 0.3
			if quiet > 3.0 and (_done(id) or fights > 2):
				break
			if quiet > 6.0 and fights > 0:
				# Sunk: towed home, and out to it again.
				print("  (sunk; sails again)")
				if not await _sail_to(id, at):
					return
				_key(KEY_E)
				quiet = 0.0
			if quiet > 12.0:
				break
			continue
		quiet = 0.0
		_hand()
	if not _calm():
		_fail("%s comes to an end (still up: %s)" % [id, _up()])
		return
	if not _done(id):
		_fail("%s is done when it is over (%d fights; %s)" % [id, fights, str(sea._campaign.status.get(id))])
		return
	# The camera's glide to the next heading, a chapter's title.
	await _pass(8.0)
	await _clear()
	if sea._campaign.next_id == id:
		_fail("%s: the story moves on" % id)
	await _helm(id)


func _done(id: String) -> bool:
	return str(_sea()._campaign.status.get(id, "")) == "cleared"


## Put near it, then the last stretch sailed by hand until its offer comes up.
func _sail_to(id: String, at: Vector2) -> bool:
	var sea: Sea = _sea()
	for k: int in 12:
		var from: Vector2 = at + Vector2.from_angle(PI / 2.0 + TAU * k / 12.0) * 900.0
		if from.y > -200.0:
			continue
		sea._boat.position = from
		sea._boat.target = null
		await _pass(0.3)
		sea._boat.target = at
		var stop: float = played + 9.0
		while played < stop:
			await process_frame
			if sea._hud._reach_btn.visible and _offer().begins_with(sea._campaign.label_for(id)):
				sea._boat.target = null
				await _pass(0.2)
				return true
	_fail("%s can be reached (the offer was \"%s\", it wants \"%s\")" % [id, _offer(), sea._campaign.label_for(id)])
	return false


func _offer() -> String:
	var b: Control = _sea()._hud._reach_btn
	var t: String = str(b.get("text")) if b.get("text") != null else ""
	for l: Node in b.find_children("", "Label", true, false):
		t += (l as Label).text
	return t if b.visible else ""


## The helm is the captain's again: she goes where she is pointed.
func _helm(what: String) -> void:
	var sea: Sea = _sea()
	sea._boat.position = Vector2(0, -2600)
	await _pass(0.5)
	await _clear()
	var was: Vector2 = sea._boat.position
	_hold(KEY_A, true)
	await _pass(2.0)
	_hold(KEY_A, false)
	if sea._boat.position.distance_to(was) < 60.0:
		_fail("after %s the ship can be sailed (she went %d; hold_still %s, stage %s, up: %s)" % [what, int(sea._boat.position.distance_to(was)), sea._boat.hold_still, sea.stage != null, _up()])


# ── The hand ─────────────────────────────────────────────────────────────────

const BACK: Array = ["Not yet", "Close", "Back", "Leave", "Read the scene again", "Flee", "Fit her out", "Not now", "Turn back"]


## One press of what a sensible player would press now.
func _hand() -> void:
	var bs: BattleStage = _stage()
	if bs != null:
		_gun(bs)
		return
	var sc: Node = _find("StoryScene")
	if sc != null or _find("TitleCard") != null or _find("LegendaryUnlock") != null or _find("LevelUp") != null:
		_key(KEY_SPACE)
		return
	var board: Node = _find("PuzzleBoard")
	if board != null:
		# (Each board is solved by hand in puzzle_boards_check.)
		if not (board as PuzzleBoard).won:
			(board as PuzzleBoard).win()
		else:
			_press_best()
		return
	_press_best()


## In a fight: a card or scene over it first, then the needle, then a turn.
func _gun(bs: BattleStage) -> void:
	if _find("StoryScene") != null or _find("Dossier") != null:
		if _find("Dossier") != null:
			_key(KEY_ESCAPE)
		else:
			_key(KEY_SPACE)
		return
	if _find("TideCard") != null:
		_key(KEY_1)
		return
	var fb: Node = _find("FlareBarrage")
	if fb != null:
		# Swat what is lit, and leave the iron shells be.
		var sky: FlareBarrage = fb
		for fl: Dictionary in sky._flares:
			if str(fl["state"]) in ["live", "lit", "up"] and not fl["feint"]:
				_click(sky.get_global_transform_with_canvas() * sky._pos(fl))
				return
		return
	var bar: AimBar = bs._aiming
	if bar != null and is_instance_valid(bar):
		if absf(bar._pos - bar._zone) < 0.05 or rolls.randf() < 0.02:
			_key(KEY_SPACE)
		return
	if bs._busy:
		if _find("Crate") != null:
			_key(KEY_SPACE)
		return
	var s: Dictionary = bs.b["seats"][bs.me]
	if OS.has_environment("PLAY_SAY"):
		print("      fight %d, %s %d, me %d/%d x%.0f" % [int(bs.b["fight"]), bs.b["enemy"]["name"], int(bs.b["enemy"]["hp"]), int(s["hp"]), int(s["max"]), float(s["dmgMult"])])
	var lg: Dictionary = Battle.legal(bs.b, s)
	if bs._menu == "fire":
		_key(KEY_V if lg["volley"] else KEY_F)
	elif bs._menu != "":
		_key(KEY_1 if rolls.randf() < 0.6 else KEY_ESCAPE)
	else:
		for i: int in (s["crew"] as Array).size():
			if rolls.randf() < 0.3 and Battle.ability_ok(bs.b, s, s["crew"][i]["id"]) == "" and not bs._plan.has("ability"):
				var card: Control = bs._crew_row.get_child(i) as Control
				_click(card.get_global_rect().get_center())
				return
		var r: float = rolls.randf()
		if r < 0.1:
			_key(KEY_S)
		elif r < 0.2 and lg["dodge"]:
			_key(KEY_D)
		elif lg["fire"] and r < 0.75:
			_key(KEY_F)
		else:
			_key(KEY_R)


## Guns enough that one bout tells: the odds are story_run's to judge.
func _arm() -> void:
	var s: Dictionary = _stage().b["seats"][_stage().me]
	s["dmgMult"] = float(s["dmgMult"]) * 25.0
	s["max"] = float(s["max"]) * 200.0
	s["hp"] = s["max"]


var _empty: int = 0


func _press_best() -> void:
	# The camera out at the next heading, a card fading: nothing to press.
	if not _sea()._hud.busy() and _sea()._room_layer.get_child_count() == 0 and _sea()._locker == null and _sea()._chart == null:
		return
	var all: Array = _buttons()
	var good: Array = all.filter(func(b: Control) -> bool: return not BACK.any(func(w: String) -> bool: return _words(b).begins_with(w)))
	if good.is_empty():
		# Nothing to go on with (not just a sheet still sliding in): shut it.
		_empty += 1
		if _empty > 8:
			_key(KEY_ESCAPE)
		return
	_empty = 0
	# The way on is the last one down the right of the sheet, mostly.
	good.sort_custom(func(a: Control, b: Control) -> bool: return _way_on(a) > _way_on(b))
	var pick: Control = good[0] if rolls.randf() < 0.75 else good[rolls.randi() % good.size()]
	_note(_words(pick))
	_click(pick.get_global_rect().get_center())


func _way_on(b: Control) -> float:
	var c: Vector2 = b.get_global_rect().get_center()
	return c.y + c.x * 0.6


## Every button a click would land on: shown, live, on the screen, with nothing over it.
func _buttons() -> Array:
	var out: Array = []
	var size: Vector2 = root.get_visible_rect().size
	for b: Node in main.find_children("", "BaseButton", true, false):
		var c: BaseButton = b
		if c.disabled or not c.is_visible_in_tree() or c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		var at: Vector2 = c.get_global_rect().get_center()
		if at.x < 0 or at.y < 0 or at.x > size.x or at.y > size.y or c.get_global_rect().size.x < 4.0:
			continue
		if _under_sheet(c):
			continue
		out.append(c)
	return out


## The HUD's own buttons do not count while a sheet is over them.
func _under_sheet(c: Control) -> bool:
	var m: Control = _sea()._hud._modal if main._screen is Sea else null
	return m != null and is_instance_valid(m) and not m.is_ancestor_of(c)


func _words(b: Control) -> String:
	var t: String = str(b.get("text")) if b.get("text") != null else ""
	if t == "":
		for l: Node in b.find_children("", "Label", true, false):
			t += (l as Label).text + " "
	return t.strip_edges()


func _note(w: String) -> void:
	if OS.has_environment("PLAY_SAY"):
		print("    %.1f %s" % [played, w])
	last.append(w.left(40))
	if last.size() > 14:
		last.remove_at(0)


func _key(k: Key) -> void:
	_note(OS.get_keycode_string(k))
	_hold(k, true)
	_hold(k, false)


func _hold(k: Key, down: bool) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func _click(at: Vector2, double: bool = false) -> void:
	var m: InputEventMouseMotion = InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	root.push_input(m, true)
	# (Never Quit to Desktop: it would, and this script's clock with it.)
	var under: Control = root.gui_get_hovered_control()
	if under != null and _words(under).begins_with("Quit"):
		return
	var tell: bool = OS.get_environment("PLAY_SAY") == "2"
	if tell:
		var on: Control = root.gui_get_hovered_control()
		print("      at %s on %s" % [at, on.get_path() if on != null else "the water"])
	for down: bool in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.double_click = double
		e.position = at
		e.global_position = at
		root.push_input(e, true)
		if tell:
			print("      %s went through" % ("down" if down else "up"))


# ── Clumsy hands ─────────────────────────────────────────────────────────────

const KEYS: Array = [KEY_ESCAPE, KEY_ESCAPE, KEY_E, KEY_SPACE, KEY_ENTER, KEY_M, KEY_I, KEY_Q, KEY_N, KEY_F, KEY_R, KEY_D, KEY_V, KEY_X, KEY_S, KEY_1, KEY_2, KEY_3, KEY_TAB, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]


func _bout(name: String, steps: int) -> void:
	last.clear()
	var places: Array = [Vector2(0, 700), Vector2(0, 2600), Vector2(0, -900)]
	var rest: int = 0
	for i: int in steps:
		if not main._screen is Sea:
			# Put away to the title: taken up again.
			await _pass(0.6)
			if main._screen is Title:
				(main._screen as Title).play.emit(uid)
				await _pass(1.2)
			if not main._screen is Sea:
				_fail("%s: the captain can be taken up again" % name)
				return
		var sea: Sea = _sea()
		var r: float = rolls.randf()
		if r < 0.05 and _calm():
			# Off to somewhere with something to do: the next stop, a dock, Finn.
			var to: Variant = sea._campaign.node_at(sea._campaign.next_id)
			var spots: Array = places.duplicate()
			if to is Vector2:
				spots.append((to as Vector2) + Vector2(0, 420))
			for d: Variant in sea._berths:
				spots.append((sea._berths[d] as Node2D).position)
			sea._boat.position = spots[rolls.randi() % spots.size()]
			sea._boat.target = null
			_note("@moved")
		elif r < 0.055 and _calm():
			_note("@left")
			sea.left.emit()
		elif r < 0.5:
			var all: Array = _buttons()
			all = all.filter(func(b: Control) -> bool: return not _words(b).begins_with("Quit") and not _words(b).contains("Retire") and not _words(b).begins_with("Open the ") and not _words(b).contains("Discord"))
			if not all.is_empty():
				var b: Control = all[rolls.randi() % all.size()]
				_note(_words(b))
				_click(b.get_global_rect().get_center(), rolls.randf() < 0.1)
				if rolls.randf() < 0.15:
					_click(b.get_global_rect().get_center())
		elif r < 0.85:
			_key(KEYS[rolls.randi() % KEYS.size()])
		else:
			_note("click")
			_click(Vector2(rolls.randf_range(0, 1600), rolls.randf_range(0, 900)))
		await _pass([0.03, 0.1, 0.3, 0.8, 2.0][rolls.randi() % 5])
		rest += 1
		if rest >= 50:
			rest = 0
			if not await _settles(name):
				return
	await _settles(name)


## Left alone, everything can be shut and the ship sailed.
func _settles(name: String) -> bool:
	for i: int in 900:
		if not main._screen is Sea:
			return true
		if _calm():
			break
		if _stage() != null:
			_gun(_stage())
		elif i % 3 == 0:
			_hand_out()
		else:
			_key(KEY_ESCAPE)
		await _pass(0.8)
	if main._screen is Sea and not _calm():
		_fail("%s: everything can be shut (still up: %s)" % [name, _up()])
		await _force()
		return false
	if main._screen is Sea:
		var was: int = bad
		await _helm(name)
		return bad == was
	return true


## The way out of whatever is up: read it, answer it, or shut it.
func _hand_out() -> void:
	if _find("StoryScene") != null or _find("TitleCard") != null or _find("LevelUp") != null or _find("LegendaryUnlock") != null:
		_key(KEY_SPACE)
		return
	var all: Array = _buttons()
	var out: Array = all.filter(func(b: Control) -> bool: return ["Close", "Back", "Not yet", "Leave", "Done", "Sell", "Resume", "Keep", "Continue"].any(func(w: String) -> bool: return _words(b).begins_with(w)))
	if not out.is_empty():
		_note(_words(out[0]))
		_click((out[0] as Control).get_global_rect().get_center())
	elif not all.is_empty():
		var b2: Control = all[rolls.randi() % all.size()]
		_note(_words(b2))
		_click(b2.get_global_rect().get_center())


func _force() -> void:
	(main._screen as Sea).left.emit()
	await _pass(1.0)


# ── What is up ───────────────────────────────────────────────────────────────

func _sea() -> Sea:
	return main._screen as Sea


func _stage() -> BattleStage:
	if not main._screen is Sea:
		return null
	for n: Node in _sea()._hud_layer.get_children():
		if n is BattleStage and not n.is_queued_for_deletion():
			return n
	return null


func _find(cls: String) -> Node:
	for n: Node in _up_nodes():
		var s: Script = n.get_script()
		while s != null:
			if s.get_global_name() == cls or (cls == "Crate" and "iron" in n and "coin" in n):
				return n
			s = s.get_base_script()
	return null


## Every scripted full-screen thing over the sea, the deepest first.
func _up_nodes() -> Array:
	var out: Array = []
	var walk: Array = main.get_children()
	while not walk.is_empty():
		var n: Node = walk.pop_front()
		if n.is_queued_for_deletion():
			continue
		if n is Control and n.get_script() != null and (n as Control).is_visible_in_tree():
			out.push_front(n)
		if not (main._screen is Sea and n == _sea()._world):
			walk.append_array(n.get_children())
	return out


func _calm() -> bool:
	if not main._screen is Sea:
		return false
	var sea: Sea = _sea()
	if sea._locker != null or sea._chart != null or sea.stage != null or _stage() != null or sea._hud.busy():
		return false
	if main._menu_layer != null and is_instance_valid(main._menu_layer) and main._menu_layer.get_child_count() > 0:
		return false
	return sea._hud.phase in ["idle", ""] and _find("TitleCard") == null and sea._room_layer.get_child_count() == 0


func _up() -> String:
	var out: PackedStringArray = []
	if main._screen is Sea:
		var sea: Sea = _sea()
		out.append("phase %s" % sea._hud.phase)
		for c: Array in [["modal", sea._hud._modal], ["locker", sea._locker], ["chart", sea._chart]]:
			if c[1] != null:
				out.append("%s %s" % [c[0], _kind(c[1])])
		if sea.stage != null:
			out.append("camera held")
		for c2: Node in sea._room_layer.get_children():
			out.append("room %s" % _kind(c2))
		var bs: BattleStage = _stage()
		if bs != null:
			out.append("fight (busy %s, state %s, menu '%s', ended %s)" % [bs._busy, bs.b.get("state"), bs._menu, bs._ended])
		if bs != null:
			for c4: Node in bs.get_children():
				if c4.get_script() != null:
					out.append(_kind(c4))
	if main._menu_layer != null and is_instance_valid(main._menu_layer):
		for c3: Node in main._menu_layer.get_children():
			out.append("menu %s (closing %s, seen %.2f, tree paused %s, speed %.2f)" % [_kind(c3), c3.has_meta("_closing"), (c3 as CanvasItem).modulate.a, paused, Engine.time_scale])
	return ", ".join(out) + " | last presses: " + " > ".join(last)


func _kind(n: Node) -> String:
	var s: Script = n.get_script()
	return n.get_class() if s == null else (str(s.get_global_name()) if s.get_global_name() != &"" else s.resource_path.get_file())


func _clear() -> void:
	for i: int in 60:
		if _calm():
			return
		if not main._screen is Sea:
			return
		if i % 2 == 0:
			_hand_out()
		else:
			_key(KEY_ESCAPE)
		await _pass(0.5)
	_fail("the sea is clear (up: %s)" % _up())


func _pass(secs: float) -> void:
	var until: float = played + secs
	while played < until:
		await process_frame


func _fail(what: String) -> void:
	bad += 1
	print("  FAILED: %s" % what)
