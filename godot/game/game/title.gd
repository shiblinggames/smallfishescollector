class_name Title
extends SideMenu
## THE TITLE SCREEN (Godot port of desktop/src/CaptainSelect.tsx, with the
## Charters beside it; docs/systems/steam-port.md, "Captains and worlds").
## No panel since 2026-12-28 (game/side_menu.gd): the field holds two tabs,
## SAIL ALONE (this machine's captains, and a new one) and SAIL WITH FRIENDS
## (the Charters, founding one, joining one). Whichever is picked stands large
## on the sea in its own boat, or every boat of a Charter's crew, with its
## numbers and the one button; the Mainland lies softened in the distance.
## Making a captain, founding and joining are filled in on the sea as well.

signal play(id: String)
signal new_captain(captain_name: String, color: String)
signal host(charter_id: String)
signal found(charter_name: String, hardcore: bool, captain_name: String, color: String)
signal join(address: String, captain_name: String)
## Rejoin a remembered Charter (one this game sailed in as a crewmate, or
## founded and handed on).
signal rejoin(charter_id: String)

const STARTING: Array = ["default", "gray", "blue", "pink"]
const ROW_H: float = 96.0
const TOWN: Array = [["sea/harbor-town.webp", Vector2(0, 0)]]

## The sea in the Shallows at noon.
const DAY: Array = [Color(0.14, 0.43, 0.52), Color(0.24, 0.58, 0.65), Color(0.38, 0.73, 0.74)]

## The tab left open last (leaving a Charter comes back to the Charters).
static var _last_tab: String = "alone"

## Why the player is back here, along the top of the sea.
var note: String = "":
	set(v):
		note = v
		_say(v)
		_paint()
## What asks once more before it goes ("retire|id", "release|id|key",
## "forget|id"), or "".
var _asking: String = ""
var _hardcore: bool = false
var _color: String = "default"
## What was typed: a press that draws the page again keeps it.
var _name_draft: String = ""
var _charter_draft: String = ""
var _addr_draft: String = ""
var _who_draft: String = ""
## Why the open form did not go (a join refused or unanswered, no port free,
## a name missing), over its button.
var _form_note: String = ""
## Why a rejoin was refused, by Charter.
var _card_notes: Dictionary = {}
## Read once, not at every press (a captain's whole save is opened for it).
var _solo: Variant = null
var _founded: Variant = null
## The button or the box that takes the focus when the page is first drawn.
var _first: Control = null
var _settled: bool = false


func _init() -> void:
	heading = "Seas the Booty"
	night = false
	wide = 640.0
	_tab = _last_tab


func _ready() -> void:
	# The store game: playtest captains and Charters set aside (Playtest).
	Playtest.sweep()
	super()
	daylight(get_child(0) as Control, wide)
	SeaWarm.begin()


## A fair day on the water with the Mainland off in the distance, over the
## water and under what softens it. layer: Side.sea's; left: where the open
## side begins. The harbor and a Charter's screens stand on it too.
static func daylight(layer: Control, left: float) -> void:
	var far: Control = Control.new()
	far.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	far.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(far)
	layer.move_child(far, 1)
	# Daylight, and hardly dimmed: the first sight of the game is a fair day.
	var water: ShaderMaterial = (layer.get_child(0) as ColorRect).material
	for i: int in 3:
		water.set_shader_parameter(["u_deep", "u_mid", "u_shallow"][i], DAY[i])
	var over: ShaderMaterial = (layer.get_child(-1) as ColorRect).material
	over.set_shader_parameter("dim", 0.06)
	over.set_shader_parameter("soft", 1.5)
	var pics: Array = []
	for o: Array in TOWN:
		var p: TextureRect = Side.picture(far, Skipper.tex(o[0]), 0.0)
		p.stretch_mode = TextureRect.STRETCH_SCALE
		pics.append([p, o[1]])
	var put: Callable = func() -> void:
		var w: float = minf(1150.0, (far.size.x - left) * 0.92)
		for o: Array in pics:
			var p: TextureRect = o[0]
			p.size = Vector2(w, w * p.texture.get_height() / p.texture.get_width())
			p.position = Vector2(left + (far.size.x - left) * (0.72 if left > 0.0 else 0.82) - w / 2.0, -w * 0.13) + (o[1] as Vector2) * w
	far.resized.connect(put)
	put.call()


# ── The page ──────────────────────────────────────────────────────────────────

func _tabs() -> Array:
	return [["alone", "Sail alone"], ["friends", "Sail with friends"]]


func _opened() -> void:
	_last_tab = _tab
	_asking = ""
	_form_note = ""


## This is the first screen: there is nothing to leave to.
func close() -> void:
	pass


func _step_back() -> bool:
	if _asking != "":
		_asking = ""
		_paint()
	return true


func _top_bar() -> void:
	if _note == "":
		return
	var m: MarginContainer = MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	m.offset_top = 30
	m.offset_left = 60
	m.offset_right = -60
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right.add_child(m)
	Side.word(m, _note, 25, _note_col, true, "read", true)


func _choose(key: Variant) -> void:
	_asking = ""
	_form_note = ""
	super(key)


func _rest() -> Array:
	return [24 if _tab == "alone" else { "join": 150, "found": 0 }.get(_picks.get(_tab), 40), 0]


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	_first = null
	if _tab == "alone":
		_captains(box, v)
	else:
		_charters(box, v)
	_foot()
	if not _settled and _first != null:
		_first.grab_focus.call_deferred()
	_settled = true


## Settings and Quit, and the build.
func _foot() -> void:
	var h: HBoxContainer = _field.foot(30)
	for o: Array in [["Settings", func() -> void:
		Sound.plip()
		var s: SettingsSheet = SettingsSheet.new()
		s.night = night
		add_child(s)], ["Quit", func() -> void: get_tree().quit()]]:
		var b: Side.Say = Side.Say.new(o[0], 26, Side.ink(night), Side.ink(night))
		b.pressed.connect(o[1])
		h.add_child(b)
	var l: Label = Side.word(h, GameSettings.build(), 18, Side.soft(night), false, "read")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


## One line of the list: boats (none for something to do), a name, a few words.
func _entry(box: VBoxContainer, key: String, on: bool, looks: Array, name: String, sub: String) -> void:
	var r: Side.Row = Side.line(_field, box, ROW_H, on, null, name, sub)
	r.set_meta("key", key)
	if not looks.is_empty():
		var pic: Control = Control.new()
		pic.custom_minimum_size = Vector2(124, 0)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var n: int = mini(looks.size(), 3)
		for i: int in n:
			var tall: float = 122.0 if n == 1 else 84.0
			var at: float = 0.5 if n == 1 else 0.24 + 0.52 * i / (n - 1)
			boat(pic, looks[i], tall, Vector2(124.0 * at, ROW_H * (0.55 if n == 1 else 0.44 + 0.16 * (i % 2))))
		var h: Control = r.get_child(0)
		h.add_child(pic)
		h.move_child(pic, 0)
	_pressing(r, on, func() -> void: _choose(key))


## A captain in their boat, `tall` high, the middle of the boat at `at`.
static func boat(on: Control, look: Dictionary, tall: float, at: Vector2, afloat: bool = false) -> Skipper:
	var sk: Skipper = Skipper.new()
	sk.box_scale = tall / 140.0
	sk.position = at + Vector2(tall * 0.1, 0)
	sk.scale.x = -1.0
	sk.water = afloat
	on.add_child(sk)
	# The rod threw the picture off centre (Kong, 2026-10-16).
	var bare: Dictionary = look.duplicate()
	for k: String in ["rodSlug", "reel", "hook"]:
		bare.erase(k)
	sk.set_look(bare)
	return sk


## SOMEBODY AT THEIR FISHING, close to: the same boat, rod and pet they have on
## the water, in a frame `tall` high (Kong, 2026-12-30: "we need it
## consistent"). A TextureRect, so a page can size it like any picture; the
## boat follows the frame.
static func angler(parent: Node, look: Dictionary, tall: float) -> TextureRect:
	var p: TextureRect = Side.picture(parent, null, tall, tall * 1.25)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sk: Skipper = Skipper.new()
	sk.scale.x = -1.0
	sk.water = true
	p.add_child(sk)
	var fit: Callable = func() -> void:
		var at: Vector2 = p.size if p.size.y > 1.0 else p.custom_minimum_size
		sk.box_scale = at.y / 140.0
		sk.position = at * Vector2(0.44, 0.55)
		sk.set_look(look)
	p.resized.connect(fit)
	fit.call()
	return p


## Boats side by side on the sea, each a column with its name under it.
func _fleet(v: Control, looks: Array, tall: float) -> Array:
	var row: HBoxContainer = _row(v, 6)
	var out: Array = []
	for look: Dictionary in looks:
		var c: VBoxContainer = VBoxContainer.new()
		c.add_theme_constant_override("separation", 0)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(c)
		var stand: Control = Control.new()
		stand.custom_minimum_size = Vector2(tall * 1.12, tall)
		stand.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(stand)
		boat(stand, look, tall, Vector2(tall * 0.56, tall * 0.5), true)
		out.append(c)
	return out


## A quiet word that asks once before it goes.
func _once(v: Control, what: String, word: String, ask: String, go: Callable, tip: String = "") -> void:
	var on: bool = _asking == what
	var b: Side.Say = Side.Say.new(ask if on else word, 23, BAD if on else Side.ink(true), Color.WHITE)
	b.set_meta("key", what)
	b.tooltip_text = tip
	b.add_theme_constant_override("outline_size", 7)
	b.add_theme_color_override("font_outline_color", Side.OUTLINE)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func() -> void:
		Sound.plip()
		if _asking != what:
			_asking = what
			_paint()
			return
		_asking = ""
		go.call())
	v.add_child(b)
	if on:
		b.grab_focus.call_deferred()


func _go(v: Control, word: String, press: Callable, off: bool = false) -> Side.Tag:
	_field.gap(14, v)
	var b: Side.Tag = _button(v, word, press, off)
	if not off:
		_first = b
	return b


static func _ago(unix: int) -> String:
	var days: int = int((Time.get_unix_time_from_system() - unix) / 86400.0)
	if days <= 0:
		return "today"
	if days == 1:
		return "yesterday"
	if days < 30:
		return "%d days ago" % days
	return "on " + Time.get_datetime_string_from_unix_time(unix).left(10)


# ── Sail alone ────────────────────────────────────────────────────────────────

func _captains(box: VBoxContainer, v: VBoxContainer) -> void:
	if _solo == null:
		_solo = Captains.list().map(func(id: String) -> Dictionary: return Captains.summary(id))
	var keys: Array = (_solo as Array).map(func(c: Dictionary) -> String: return c["id"])
	keys.append("new")
	var pick: String = _picked(keys, keys[0])
	for c: Dictionary in _solo:
		if c.has("error"):
			_entry(box, c["id"], c["id"] == pick, [{ "color": "gray" }], c["id"], "This save wouldn't open")
		else:
			_entry(box, c["id"], c["id"] == pick, [c["look"]], c["name"], "Sailed %s" % _ago(int(c["at"])))
	_entry(box, "new", pick == "new", [{ "color": _color }], "New captain", "A sea of their own")
	# A test build takes a captain brought from the web (Playtest).
	if not Playtest.release():
		_field.gap(10, box)
		var imp: Side.Say = Side.Say.new("Import a captain", 21, Side.soft(night), Side.ink(night))
		imp.tooltip_text = "Open a captain's save file (a web captain sent to you for the playtest)"
		imp.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		imp.pressed.connect(_pick_import)
		_field.pad(0, box).add_child(imp)
	if pick == "new":
		_new_captain(v)
		return
	_captain((_solo as Array)[keys.find(pick)], v)


func _captain(c: Dictionary, v: VBoxContainer) -> void:
	var id: String = c["id"]
	if c.has("error"):
		_title(v, "This save wouldn't open")
		_words(v, str(c["error"]))
	else:
		_fleet(v, [c["look"]], get_viewport_rect().size.y * 0.36)
		_title(v, c["name"])
		Side.numbers(v, [[c["level"], "Fishing"], [c["nav"], "Navigation"], ["%s ⟡" % Js.thousands(float(c["doubloons"])), "Doubloons"]])
		_go(v, "Play", func() -> void: play.emit(id))
	_field.gap(8, v)
	_once(v, "retire|" + id, "Retire", "Retire %s for good?" % c.get("name", "them"), func() -> void:
		Captains.retire(id)
		_solo = null
		_paint())


func _new_captain(v: VBoxContainer) -> void:
	_fleet(v, [{ "color": _color }], get_viewport_rect().size.y * 0.36)
	_title(v, "New captain")
	_field.gap(6, v)
	var send: Callable = func() -> void: new_captain.emit(_name_draft if _name_draft != "" else SteamLayer.suggested_name(), _color)
	_name_and_colors(v, send)
	_go(v, "Set sail", send)


## Their name, and which of the four starting colors.
func _name_and_colors(v: VBoxContainer, send: Callable) -> LineEdit:
	var nm: LineEdit = write_in(v, _name_draft if _name_draft != "" else SteamLayer.suggested_name(), "Your captain's name", func(t: String) -> void: _name_draft = t)
	nm.text_submitted.connect(func(_t: String) -> void: send.call())
	_field.gap(4, v)
	for r: Face in faces(_row(v, 8), _color):
		_pressing(r, r.on, func() -> void:
			_color = str(r.get_meta("key"))
			_paint())
	_words(v, "You earn more colors as you play.", 21)
	return nm


## The four starting colors to pick from (meta "key"), in a row.
static func faces(row: Control, chosen: String) -> Array[Face]:
	var out: Array[Face] = []
	for id: String in STARTING:
		var r: Face = Face.new(null, 104.0, id == chosen, false, 104.0)
		r.set_meta("key", id)
		for cc: Dictionary in Rules.data()["characterColors"]:
			if cc["id"] == id:
				r.tooltip_text = cc["name"]
		row.add_child(r)
		# Just the captain: a color is a look, not a boat.
		Side.picture(r, Skipper.look_art(id), 0.0).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		out.append(r)
	return out


## A box to write in, on the sea.
static func write_in(v: Control, value: String, hint: String, typed: Callable, long: int = 24) -> LineEdit:
	var e: LineEdit = Side.write(long, hint)
	e.text = value
	e.custom_minimum_size = Vector2(440, 0)
	e.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	e.alignment = HORIZONTAL_ALIGNMENT_CENTER
	e.add_theme_font_size_override("font_size", 25)
	for st: String in ["normal", "focus"]:
		(e.get_theme_stylebox(st) as StyleBoxFlat).bg_color = Color(Side.ink(true), 0.3 if st == "focus" else 0.2)
	e.add_theme_color_override("font_placeholder_color", Color(Side.ink(true), 0.75))
	e.text_changed.connect(typed)
	v.add_child(e)
	return e


## The file picker for a captain's save; the captain is written in and listed.
func _pick_import() -> void:
	var fd: FileDialog = FileDialog.new()
	fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.filters = PackedStringArray(["*.json ; Captain save"])
	fd.use_native_dialog = true
	fd.title = "Import a captain"
	add_child(fd)
	fd.file_selected.connect(func(p: String) -> void:
		var r: Dictionary = Captains.import_file(p)
		if r.has("error"):
			_say(str(r["error"]))
		else:
			_say("%s is aboard." % r["name"], GOOD)
		fd.queue_free()
		_solo = null
		_paint())
	fd.canceled.connect(fd.queue_free)
	fd.popup_centered_ratio(0.6)


# ── Sail with friends ─────────────────────────────────────────────────────────

func _charters(box: VBoxContainer, v: VBoxContainer) -> void:
	if _founded == null:
		_founded = Charter.list()
	var joined: Array = Charter.remembered()
	var each: Dictionary = {}
	for c: Dictionary in _founded:
		each["ch:" + str(c["id"])] = c
	for m: Dictionary in joined:
		each["re:" + str(m.get("id", ""))] = m
	var keys: Array = each.keys() + ["found", "join"]
	var pick: String = _picked(keys, keys[0])
	_says(box, "One sea for 2 to 4 friends, open while its founder hosts.")
	for key: String in each:
		var c: Dictionary = each[key]
		if key.begins_with("ch:"):
			_entry(box, key, key == pick, c["looks"], c["name"], "At sea" if c["sailed"] else "Gathering its crew")
		else:
			_entry(box, key, key == pick, [_look_in(c)], str(c.get("name", "A Charter")), "%s hosts" % str(c.get("founder", "The founder")))
	if not each.is_empty():
		_field.gap(16, box)
	_entry(box, "found", pick == "found", [], "Start a Charter", "You host it")
	_entry(box, "join", pick == "join", [], "Join a friend", "They host it")
	match pick:
		"found":
			_found_form(v)
		"join":
			_join_form(v)
		_:
			if pick.begins_with("ch:"):
				_charter(each[pick], v)
			else:
				_remembered(each[pick], v)


static func _look_in(m: Dictionary) -> Dictionary:
	var l: Dictionary = Js.obj(m.get("look"))
	return l if not l.is_empty() else { "color": "default" }


## A Charter this game founded (or was handed): its crew in their boats, the
## berths still open, and Host.
func _charter(c: Dictionary, v: VBoxContainer) -> void:
	var id: String = c["id"]
	var mine: String = SteamLayer.player_key()
	var founder: bool = c["founder"] == mine
	var names: Array = c["crew"]
	var keys: Array = c.get("keys", [])
	_title(v, c["name"])
	_field.gap(10, v)
	var looks: Array = names.map(func(_n: Variant) -> Dictionary: return { "color": "default" })
	for i: int in mini(looks.size(), (c.get("looks", []) as Array).size()):
		looks[i] = c["looks"][i]
	# A sailed hardcore Charter's crew is fixed: no open berths it can never fill.
	var locked: bool = c["sailed"] and c["hardcore"]
	var open: int = 0 if locked else maxi(0, Charter.BERTHS - names.size())
	for i: int in open:
		looks.append({ "color": "default", "boat": "mahogany", "empty": true })
	var cols: Array = _fleet(v, looks, 178.0)
	for i: int in cols.size():
		var col: VBoxContainer = cols[i]
		if i >= names.size():
			(col.get_child(0) as CanvasItem).modulate.a = 0.6
			Side.word(col, "Open", 24, Color(Side.ink(true), 0.75), true)
			continue
		Side.fit(Side.word(col, names[i], 27, Side.ink(true), true), 190.0, 27, 18)
		# The founder can free a crewmate's berth.
		if founder and i < keys.size() and keys[i] != mine:
			_once(col, "release|%s|%s" % [id, keys[i]], "Release", "Release for good?", func() -> void: _release(id, str(keys[i]), names[i]),
				"Free this berth. Their captain stays in the Charter's file but sails no more.%s" % (" A hardcore Charter that has sailed can't fill it again." if locked else " Somebody new can take it."))
	# Released captains, said plainly (they no longer vanish without a word).
	var gone: Array = c.get("released", [])
	if not gone.is_empty():
		_words(v, "Released: %s" % ", ".join(PackedStringArray(gone)), 21)
	_field.gap(14, v)
	var nums: Array = [["%d of %d" % [names.size(), names.size() if locked else Charter.BERTHS], "Crew"]]
	if c["hardcore"]:
		nums.append([int(c.get("lives", 0.0)), "Lives left"])
	Side.numbers(v, nums, 48)
	if c["hardcore"]:
		_words(v, "Hardcore: when the lives run out, the Charter is gone for good.", 22)
	else:
		_words(v, ("At sea. Every berth is taken." if open == 0 else "At sea. A friend can ask to join while you host it.") if c["sailed"] else "Friends can join, now or once it has sailed.", 22)
	_go(v, "Host", func() -> void: host.emit(id), not founder)
	if not founder:
		_words(v, "Only its founder can host it.", 22)


func _release(id: String, key: String, who: String) -> void:
	var ch: Charter = Charter.open(id)
	if ch != null:
		var why: String = ch.release(key)
		if why != "":
			_say(why)
		else:
			_say("%s's berth is released. Their captain is kept in the Charter's file." % who, GOOD)
		# Opened only to free the berth: let it go again.
		ch.close()
	_founded = null
	_paint()


## A REMEMBERED CHARTER (Kong, 2026-10-11): your captain in it, who hosts, how
## it stands, Rejoin, and a quiet Forget.
func _remembered(m: Dictionary, v: VBoxContainer) -> void:
	var id: String = str(m.get("id", ""))
	var founder: String = str(m.get("founder", "the founder"))
	var cap: String = str(m.get("captain", ""))
	_fleet(v, [_look_in(m)], get_viewport_rect().size.y * 0.36)
	_title(v, str(m.get("name", "A Charter")))
	_words(v, "%sYou sail as %s." % ["Hardcore. " if m.get("hardcore", false) == true else "", cap] if cap != "" else "", 25)
	# How it stands: handed on by this game, moved to a new founder, or nobody
	# answered the last hail.
	var state: String = "%s hosts it." % founder
	if m.get("handed", false) == true:
		state = "You handed it to %s." % founder
	elif m.get("moved", false) == true:
		state = "%s hosts it now." % founder
	elif m.get("waiting", false) == true:
		state = "Waiting for %s to host." % founder
	_words(v, "%s Last sailed %s." % [state, _ago(int(Js.num(m.get("at"))))], 25)
	if str(_card_notes.get(id, "")) != "":
		_words(v, str(_card_notes[id]), 25, BAD)
	var addr: String = str(m.get("addr", ""))
	var b: Side.Tag = _go(v, "Rejoin", func() -> void:
		_card_notes.erase(id)
		rejoin.emit(id), addr == "")
	if addr == "":
		_words(v, "Join from their name in your Steam friends list when they host.", 22)
	else:
		b.tooltip_text = "Hail %s at %s" % [founder, addr]
	_field.gap(8, v)
	_once(v, "forget|" + id, "Forget", "Take it off this list?", func() -> void:
		Charter.forget(id)
		_paint(), "Take it off this list. Your captain stays in the Charter on the founder's game.")


func _found_form(v: VBoxContainer) -> void:
	_fleet(v, [{ "color": _color }], get_viewport_rect().size.y * 0.16)
	_title(v, "Start a Charter")
	_field.gap(4, v)
	var cn: LineEdit = write_in(v, _charter_draft, "The Charter's name", func(t: String) -> void: _charter_draft = t)
	var modes: HBoxContainer = _row(v, 34)
	for hard: bool in [false, true]:
		var b: Side.Say = Side.Say.new("Hardcore" if hard else "Normal", 27, Side.ink(true) if hard == _hardcore else Color(Side.ink(true), 0.7), Side.ink(true))
		b.under = hard == _hardcore
		b.set_meta("key", "hardcore" if hard else "normal")
		b.add_theme_constant_override("outline_size", 7)
		b.add_theme_color_override("font_outline_color", Side.OUTLINE)
		b.pressed.connect(func() -> void:
			_hardcore = hard
			_paint())
		modes.add_child(b)
	_words(v, "The crew shares its lives: one for each captain, and one spare. A sunk ship spends one. With none left, the Charter is gone for good." if _hardcore else "Friends can join any time, even once you have sailed. A Charter can only be made hardcore now, never later.", 22)
	_field.gap(8, v)
	var send: Callable = func() -> void:
		if _charter_draft.strip_edges() == "":
			_form_note = "Name the Charter first."
			_paint()
			return
		found.emit(_charter_draft.strip_edges(), _hardcore, _name_draft if _name_draft != "" else SteamLayer.suggested_name(), _color)
	var nm: LineEdit = _name_and_colors(v, send)
	cn.text_submitted.connect(func(_t: String) -> void: nm.grab_focus())
	_why(v)
	_go(v, "Start it", send)
	if _form_note == "Name the Charter first.":
		cn.grab_focus.call_deferred()


func _join_form(v: VBoxContainer) -> void:
	_title(v, "Join a friend")
	if SteamLayer.up:
		_words(v, "Accept your friend's invite in Steam, or choose Join Game on their name in your friends list.", 25)
		return
	_words(v, "Steam isn't running, so Charters sail over this network. Your friend's harbor shows the address to type here.", 24)
	_field.gap(10, v)
	# The address and name are kept across a failed join; a new form starts on
	# the address last hailed.
	var last: String = Charter.last_address()
	var addr: LineEdit = write_in(v, _addr_draft if _addr_draft != "" else (last if last != "" else "127.0.0.1"), "Their address", func(t: String) -> void: _addr_draft = t, 64)
	var who: LineEdit = write_in(v, _who_draft if _who_draft != "" else SteamLayer.suggested_name(), "Your captain's name", func(t: String) -> void: _who_draft = t)
	# A berth this game already has at that address: no name to give (the
	# founder keeps the captain), so the box gives way to who sails.
	var known: Label = Side.word(v, "", 24, Side.ink(true), true, "read", true)
	var show_known: Callable = func(t: String) -> void:
		var m: Dictionary = Charter.memory_at(t)
		who.visible = m.is_empty()
		known.visible = not m.is_empty()
		if not m.is_empty():
			known.text = "You are already in %s, as %s." % [m.get("name", "the Charter"), m.get("captain", "")]
	addr.text_changed.connect(show_known)
	show_known.call(addr.text)
	var send: Callable = func() -> void:
		_addr_draft = addr.text
		_who_draft = who.text
		var berth: bool = not Charter.memory_at(addr.text).is_empty()
		# A blank name is refused here (it came out as "crew_f9f08").
		if not berth and who.text.strip_edges() == "":
			_form_note = "Name your captain first."
			_paint()
			return
		join.emit(addr.text.strip_edges(), "" if berth else who.text.strip_edges())
	addr.text_submitted.connect(func(_t: String) -> void: send.call())
	who.text_submitted.connect(func(_t: String) -> void: send.call())
	_why(v)
	_go(v, "Join", send)
	if _form_note == "Name your captain first.":
		who.grab_focus.call_deferred()


## Why the open form did not go.
func _why(v: Control) -> void:
	if _form_note != "":
		_words(v, _form_note, 25, BAD)


# ── What main.gd says back ────────────────────────────────────────────────────

## A remembered Charter after a rejoin: why it was refused ("" for none; one
## nobody answered is marked waiting instead).
func card_note(charter_id: String, why: String) -> void:
	if why == "":
		_card_notes.erase(charter_id)
	else:
		_card_notes[charter_id] = why
	_go_to("re:" + charter_id)


## The join form again after a failed join: the address that was tried, the
## name, and why, inside it.
func reopen_join(address: String, captain: String, why: String) -> void:
	_addr_draft = address
	_who_draft = captain
	_form_note = why
	_go_to("join")


## The found form again after its Charter could not open to the crew: as it
## was filled in, with why inside it (and not twice, at the top).
func reopen_found(charter_name: String, hardcore: bool, captain: String, color: String) -> void:
	_charter_draft = charter_name
	_hardcore = hardcore
	_name_draft = captain
	_color = color
	_form_note = note
	_founded = null
	_say("")
	_go_to("found")


## The Charters, with this one picked.
func _go_to(key: String) -> void:
	_tab = "friends"
	_last_tab = _tab
	_picks[_tab] = key
	_paint()


## A color to pick, on the sea: the chosen one stands on a cream slip.
class Face:
	extends Side.Row

	func _draw() -> void:
		var c: Color = Side.paper(false) if on else Color(Side.ink(true), 0.16 * _hot)
		if c.a > 0.0:
			Side.slip(self, PackedVector2Array([Vector2(0, 3), Vector2(size.x - 4, 0), Vector2(size.x, size.y - 3), Vector2(4, size.y)]), c)
		if has_focus():
			draw_line(Vector2(6, size.y + 5), Vector2(size.x - 6, size.y + 4), Side.ink(true), 3.0, true)
