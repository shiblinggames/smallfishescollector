class_name PauseMenu
extends SideMenu
## THE ESC MENU (Godot port, 2026-10-04; no panel since 2026-12-28, game/
## side_menu.gd): over the game when Esc (B on a pad) is pressed with nothing
## else to close. The field: Resume, Settings, Captains (back to the captain
## select, saved) and Quit to Desktop (saved), large. Beside it the game itself
## goes on, softened, with your own captain and where they stand. In a Charter
## the crew's game does not stop for one captain's menu, so nothing is paused;
## alone, the world keeps its clock too (nothing is lost by a menu).

signal resumed

var on_captains: Callable
var on_quit: Callable
## Opens the Captain's Log on the sea (left out where there is none).
var on_log: Callable
## The crew line, in a Charter: the founder is told how a friend joins.
var friends: CrewNet = null
var captains_label: String = "Captains"
## In a Charter, what leaving (the captains button) and quitting do to the
## crew ("" for no question): the first press asks, with these words under it,
## and the second goes (the walkthrough: Leave went at once and the founder's
## sent everyone home without a word).
var leave_ask: String = ""
var quit_ask: String = ""
## The night field (true) or the day's (false); null: read off the sea.
var night_side: Variant = null
## Which one is asking now ("leave", "quit" or "").
var _asking: String = ""
## The word that takes the focus when the page is drawn.
var _at: String = "resume"


func _init() -> void:
	heading = "Paused"
	wide = 540.0
	live = true


func _ready() -> void:
	# The day's paper on the fishing grounds, the night's north of the seam and
	# in a fight.
	night = _night_side()
	super()


## Which side: given by the opener, or read off the sea (north of the seam, or
## a fight on the water).
func _night_side() -> bool:
	if night_side != null:
		return bool(night_side)
	var main: Node = get_tree().current_scene if is_inside_tree() else null
	var scr: Variant = main.get("_screen") if main != null else null
	if scr is Sea:
		var sea: Sea = scr
		if sea.stage != null:
			return true
		var boat: Variant = sea.get("_boat")
		if boat is Node2D:
			return North.is_north((boat as Node2D).position)
	if session != null:
		var y: Variant = session.profile().get("sea_y")
		if y != null:
			return North.is_north(Vector2(0, Js.num(y)))
	return false


## Resume is the way out: nothing along the top.
func _top_bar() -> void:
	pass


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	_field.gap(20, box)
	for o: Array in [["resume", "Resume", _resume, ""]] + ([["log", "Captain's Log", _log, ""]] if on_log.is_valid() else []) + [["settings", "Settings", _settings, ""], ["leave", captains_label, _captains, leave_ask], ["quit", "Quit to Desktop", _quit, quit_ask]]:
		var key: String = o[0]
		var r: Side.Row = Side.Row.new(_field, 88.0, key == "resume")
		r.set_meta("key", key)
		box.add_child(r)
		var h: HBoxContainer = r.inside()
		var l: Label = Side.word(h, str(o[1]) + ("?" if _asking == key else ""), 40, r.ink())
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Side.fit(l, _inner(), 40, 26)
		r.pressed.connect(o[2])
		if _asking == key:
			_says(box, str(o[3]))
		if key == _at:
			r.grab_focus.call_deferred()
	_field.gap(26, box)
	Side.word(_field.pad(0, box), GameSettings.build(), 20, Side.soft(night), false, "read")
	if session != null:
		_you(v)


## Your own captain, and where they stand.
func _you(v: VBoxContainer) -> void:
	var p: Dictionary = session.profile()
	var tall: float = get_viewport_rect().size.y * 0.42
	var stand: Control = Control.new()
	stand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stand.custom_minimum_size = Vector2(0, tall)
	v.add_child(stand)
	var sk: Skipper = Skipper.new()
	sk.box_scale = tall / 150.0
	stand.add_child(sk)
	sk.set_look(Skipper.look_of(p))
	var put: Callable = func() -> void: sk.position = Vector2(stand.size.x * 0.52, tall * 0.62)
	stand.resized.connect(put)
	put.call()
	_title(v, str(Js.nz(p.get("username"), "Your captain")))
	Side.numbers(v, [
		[Rules.level_from_xp(Js.num(p.get("fishing_xp"))), "Fishing"],
		[Loadout.nav_level_from_xp(Js.num(p.get("expedition_xp"))), "Navigation"],
		["%s ⟡" % Js.thousands(Js.num(p.get("doubloons"))), "Doubloons"]])
	_friends(v)


## A berth still open in a Charter this game hosts: how a friend asks for it.
func _friends(v: VBoxContainer) -> void:
	if friends == null or not friends.hosting or friends.charter == null or friends.charter.locked():
		return
	var open: int = Charter.BERTHS - (friends.charter.data["berths"] as Array).size()
	if open <= 0:
		return
	_field.gap(14, v)
	var left: String = "%d %s open." % [open, "berth is" if open == 1 else "berths are"]
	if SteamLayer.up:
		_words(v, left, 24)
		var b: Side.Tag = Side.Tag.new("Invite friends", true, true, true)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(friends.invite)
		v.add_child(b)
	else:
		_words(v, "%s A friend can ask to join from their title screen at %s" % [left, friends.address()], 24)


# ── What is pressed ───────────────────────────────────────────────────────────

func close() -> void:
	if Motion.closing(self):
		return
	Sound.plip()
	resumed.emit()
	super()


func _resume() -> void:
	close()


func _log() -> void:
	close()
	on_log.call()


var _set: SettingsSheet


func _settings() -> void:
	# One at a time: "Settings" keeps the focus behind it, so Enter pressed
	# again put a second page on the first, and a third on that.
	if is_instance_valid(_set) and not Motion.closing(_set):
		return
	Sound.plip()
	var s: SettingsSheet = SettingsSheet.new()
	s.session = session
	s.night = night
	_set = s
	add_child(s)


## The first press of one that sends the crew home: it asks, in words under it.
## True when this press is only the asking.
func _ask(which: String, words: String) -> bool:
	if words == "" or _asking == which:
		return false
	Sound.plip()
	_asking = which
	_at = which
	_paint()
	return true


func _captains() -> void:
	if Motion.closing(self) or _ask("leave", leave_ask):
		return
	Sound.plip()
	Motion.dismiss(self)
	if on_captains.is_valid():
		on_captains.call()


func _quit() -> void:
	if _ask("quit", quit_ask):
		return
	if session != null:
		session.persist()
	if on_quit.is_valid():
		on_quit.call()
	get_tree().quit()
