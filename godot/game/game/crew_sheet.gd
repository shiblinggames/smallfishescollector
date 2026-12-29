class_name CrewSheet
extends SideMenu
## THE CHARTER AT SEA (the "Charter" button by the purse; no panel since
## 2026-12-28, game/side_menu.gd): the crew in their boats, who is aboard and
## what each is at, a hardcore Charter's lives, how a friend joins, and the
## founder's Hand over; the derby that is on, or one to start, and the crew's
## records; and the purse's ledger, who earned what and spent what. Drawn again
## as any of it changes.

const TABS: Array = [["crew", "Crew"], ["derby", "Derby"], ["ledger", "Purse"]]
const ROW: float = 104.0
const PIC: float = 118.0
const LEDGER_SHOWN: int = 30
const DERBY_ART: Dictionary = { "biggest": "Swordfish", "species": "" }

## The crew's line on this game (null in a photograph).
var net: CrewNet = null
## Handing over: asked about whom, and under way.
var _asking: String = ""
var _handing: bool = false
var _starting: bool = false
var _clock: Label = null
var _queued: bool = false


func _init() -> void:
	live = true
	# "Leave" would read as leaving the Charter.
	out_word = "Close"
	_tab = "crew"


func _ready() -> void:
	heading = str(_crew().get("name", "The Charter"))
	super()
	session.changed.connect(_again)
	if net != null:
		net.roster_changed.connect(_again)
		net.hand_failed.connect(_hand_failed)
		if net.fishing != null:
			net.fishing.derby_changed.connect(_again)


func close() -> void:
	if session.changed.is_connected(_again):
		session.changed.disconnect(_again)
	if net != null and is_instance_valid(net):
		if net.roster_changed.is_connected(_again):
			net.roster_changed.disconnect(_again)
		if net.hand_failed.is_connected(_hand_failed):
			net.hand_failed.disconnect(_hand_failed)
		if net.fishing != null and net.fishing.derby_changed.is_connected(_again):
			net.fishing.derby_changed.disconnect(_again)
	super()


## Something changed: drawn once at the end of the frame, however many said so.
func _again(_a: Variant = null) -> void:
	if _queued:
		return
	_queued = true
	(func() -> void:
		_queued = false
		_paint()).call_deferred()


func _hand_failed(why: String) -> void:
	_handing = false
	_asking = ""
	_say(why)
	_paint()


func _crew() -> Dictionary:
	return Js.obj(session.save.get("charter"))


func _tabs() -> Array:
	return TABS


func _opened() -> void:
	_asking = ""


func _purses() -> Array:
	return [["purse", Js.num(session.profile().get("doubloons")), "%s ⟡"]]


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	_clock = null
	match _tab:
		"crew": _crew_page(box, v)
		"derby": _derby_page(box, v)
		"ledger": _ledger_page(box, v)


# ── A captain in a list ───────────────────────────────────────────────────────

## How each captain looks: name and key both lead to it.
func _looks() -> Dictionary:
	var out: Dictionary = {}
	if net != null:
		for m: Dictionary in net.last_roster:
			out[str(m.get("key", ""))] = Js.obj(m.get("look"))
			out[str(m.get("name", ""))] = Js.obj(m.get("look"))
	out[session.captain_name()] = Skipper.look_of(session.profile())
	return out


func _look_for(who: String, looks: Dictionary) -> Dictionary:
	var l: Dictionary = Js.obj(looks.get(who))
	return l if not l.is_empty() else { "color": "default" }


## One line with a captain in their boat at its left.
func _person(box: VBoxContainer, h: float, on: bool, look: Dictionary, name: String, sub: String, right: String = "") -> Side.Row:
	var r: Side.Row = Side.line(_field, box, h, on, null, name, sub, right)
	var stand: Control = Control.new()
	stand.custom_minimum_size = Vector2(PIC, 0)
	stand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Title.boat(stand, look, h * 1.1, Vector2(PIC * 0.5, h * 0.55))
	r.get_child(0).add_child(stand)
	r.get_child(0).move_child(stand, 0)
	return r


## Something to read, not to press.
func _still(r: Side.Row) -> Side.Row:
	r.focus_mode = Control.FOCUS_NONE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


# ── The crew ──────────────────────────────────────────────────────────────────

func _aboard(m: Dictionary) -> bool:
	if net == null:
		return true
	return net.last_roster.any(func(r: Dictionary) -> bool: return r.get("key") == m.get("key") and r.get("aboard", false))


func _doing(m: Dictionary) -> String:
	if not _aboard(m):
		return "Away. Their captain waits aboard."
	var d: String = net.doing_of(str(m.get("key", ""))) if net != null else ""
	return d.left(1).to_upper() + d.substr(1) if d != "" else "Aboard"


func _is_me(m: Dictionary) -> bool:
	return str(m.get("key", "")) == net.key if net != null else str(m.get("name", "")) == session.captain_name()


func _crew_page(box: VBoxContainer, v: VBoxContainer) -> void:
	var crew: Dictionary = _crew()
	var looks: Dictionary = _looks()
	var members: Array = Js.list(crew.get("members"))
	var hard: bool = Js.num(crew.get("lives", -1.0)) >= 0.0
	var open: int = 0 if hard else maxi(0, Charter.BERTHS - members.size())
	var keys: Array = members.map(func(m: Dictionary) -> String: return str(m.get("key", "")))
	if open > 0:
		keys.append("open")
	var pick: String = str(_picked(keys, keys[0] if not keys.is_empty() else ""))
	for m: Dictionary in members:
		var k: String = str(m.get("key", ""))
		var here: bool = _aboard(m)
		var me: bool = _is_me(m)
		var r: Side.Row = _person(box, ROW, k == pick, _look_for(k, looks) if looks.has(k) else _look_for(str(m.get("name", "")), looks), str(m.get("name", "?")), "You" if me else _doing(m), "Founder" if m.get("founder", false) else "")
		if not here:
			r.modulate.a = 0.6
		_pressing(r, k == pick, func() -> void:
			_asking = ""
			_choose(k))
	if open > 0:
		var o: Side.Row = _person(box, ROW, pick == "open", { "color": "default", "boat": "mahogany", "empty": true }, "Open", "%d %s for a friend" % [open, "berth" if open == 1 else "berths"])
		_pressing(o, pick == "open", func() -> void:
			_asking = ""
			_choose("open"))
	if hard:
		_field.gap(20, box)
		_says(box, "Hardcore: a captain sunk in a lost raid or dive spends a life. With none left, the Charter is gone for good.")
	if pick == "open":
		_open_side(v)
		return
	for m2: Dictionary in members:
		if str(m2.get("key", "")) == pick:
			_captain_side(v, m2, looks, hard)


func _stand(v: VBoxContainer, look: Dictionary) -> void:
	var tall: float = get_viewport_rect().size.y * 0.42
	var stand: Control = Control.new()
	stand.custom_minimum_size = Vector2(tall * 1.12, tall)
	stand.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(stand)
	Title.boat(stand, look, tall, Vector2(tall * 0.56, tall * 0.5), true)


func _captain_side(v: VBoxContainer, m: Dictionary, looks: Dictionary, hard: bool) -> void:
	var k: String = str(m.get("key", ""))
	var who: String = str(m.get("name", "?"))
	var me: bool = _is_me(m)
	_stand(v, _look_for(k if looks.has(k) else who, looks))
	_title(v, who)
	if me:
		var p: Dictionary = session.profile()
		var each: Array = [[Rules.level_from_xp(Js.num(p.get("fishing_xp"))), "Fishing"], [Loadout.nav_level_from_xp(Js.num(p.get("expedition_xp"))), "Navigation"]]
		if hard:
			var lives: Array = ["%d of %d" % [int(Js.num(_crew().get("lives"))), int(Js.num(_crew().get("livesMax")))], "Crew lives"]
			each.append(lives + ["", BAD] if Js.num(_crew().get("lives")) <= 1.0 else lives)
		Side.numbers(v, each, 54)
		return
	_words(v, _doing(m), 28)
	# The founder can hand the whole Charter to a crewmate who is aboard.
	if net == null or not net.hosting or m.get("founder", false) or not _aboard(m):
		return
	_field.gap(20, v)
	if _asking == k:
		_words(v, "Hand the Charter to %s? It moves to their computer, they host it from then on, and everyone goes back to port." % who, 24)
		_field.gap(8, v)
	var b: Side.Tag = _button(v, "Handing over" if _handing else ("Yes, hand it over" if _asking == k else "Hand over the Charter"), func() -> void: _hand(k), _handing, _asking != k)
	if _asking == k and not _handing:
		b.grab_focus.call_deferred()


func _hand(k: String) -> void:
	_say("")
	if _asking != k:
		_asking = k
		_paint()
		return
	_handing = true
	_paint()
	var why: String = net.hand_over(k)
	if why != "":
		_hand_failed(why)


## An empty berth: how a friend asks for it.
func _open_side(v: VBoxContainer) -> void:
	_stand(v, { "color": "default", "boat": "mahogany", "empty": true })
	_title(v, "Open")
	if net == null or not net.hosting:
		_words(v, "A friend can ask %s to join while they host." % (net.founder_name() if net != null else "the founder"), 26)
		return
	_words(v, "A friend can ask to join any time you host. You say yes or no, and the berth is theirs for good.", 26)
	_field.gap(14, v)
	if SteamLayer.up:
		_button(v, "Invite friends", net.invite)
	else:
		_words(v, "From their title screen, at", 22)
		Side.word(v, net.address(), 40, Side.ink(true), true)


# ── The derby ─────────────────────────────────────────────────────────────────

func _derby_art(kind: String) -> Texture2D:
	return Skipper.fish_thumb(DERBY_ART["biggest"]) if kind == "biggest" else Skipper.tex("set_book.png")


func _derby_page(box: VBoxContainer, v: VBoxContainer) -> void:
	var looks: Dictionary = _looks()
	var cf: CrewFishing = net.fishing if net != null else null
	if cf != null and cf.on_now():
		_derby_on(box, v, cf, looks)
	else:
		_derby_start(box, v)
	_records(box, looks)


## The derby that is on: the time left, large, and the standings.
func _derby_on(box: VBoxContainer, v: VBoxContainer, cf: CrewFishing, looks: Dictionary) -> void:
	var st: Dictionary = cf.derby
	_picture(v, _derby_art(str(st.get("kind", ""))), 0.3)
	_clock = Side.word(v, "", 120, Side.ink(true), true)
	_tick()
	_title(v, "%s wins" % (str(st.get("title", "")).left(1).to_upper() + str(st.get("title", "")).substr(1)))
	_words(v, "%s started it. Everyone aboard is in: every fish you land counts." % st.get("by", "A crewmate"), 24)
	_field.gap(14, v)
	_button(v, "Fish on", close)
	var rows: Array = Js.list(st.get("rows"))
	_head(box, "Standings")
	if rows.is_empty():
		_says(box, "No catches yet. The first fish anyone lands leads it.")
	for i: int in rows.size():
		var r: Dictionary = rows[i]
		var me: bool = net != null and str(r.get("key", "")) == net.key
		_still(_person(box, 92.0, i == 0, _look_for(str(r.get("name", "")), looks), "You" if me else str(r.get("name", "?")), str(r.get("label", "")), "%d" % (i + 1)))


func _tick() -> void:
	if _clock == null or not is_instance_valid(_clock) or net == null or net.fishing == null:
		return
	var left: int = int(net.fishing.time_left())
	_clock.text = "%d:%02d" % [left / 60, left % 60] if left > 0 else "Finishing"


func _process(_delta: float) -> void:
	_tick()


## None on: what kind to start, for everyone aboard.
func _derby_start(box: VBoxContainer, v: VBoxContainer) -> void:
	var kinds: Array = CrewFishing.DERBY_KINDS.keys()
	var pick: String = str(_picked(kinds, kinds[0]))
	_head(box, "Start one")
	for kind: String in kinds:
		var words: String = str(CrewFishing.DERBY_KINDS[kind])
		_line(box, ROW, kind == pick, _derby_art(kind), words.left(1).to_upper() + words.substr(1), "The longest catch wins" if kind == "biggest" else "The most different fish wins", "", func() -> void: _choose(kind))
	_picture(v, _derby_art(pick), 0.4)
	_title(v, "%s wins" % (str(CrewFishing.DERBY_KINDS[pick]).left(1).to_upper() + str(CrewFishing.DERBY_KINDS[pick]).substr(1)))
	Side.numbers(v, [["%d" % int(CrewFishing.DERBY_S / 60.0), "Minutes"]], 64)
	_words(v, "Everyone aboard is in it, and the standings show on the water.", 24)
	_field.gap(14, v)
	_button(v, "Starting" if _starting else "Start the derby", func() -> void: _start(pick), _starting)


func _start(kind: String) -> void:
	_starting = true
	_paint()
	var r: Variant = await session.act("crewDerby", ["start", kind])
	_starting = false
	if not is_inside_tree() or Motion.closing(self):
		return
	if _refused(r):
		_paint()
	else:
		close()


func _records(box: VBoxContainer, looks: Dictionary) -> void:
	var cs: Dictionary = Js.obj(_crew().get("crewStreak"))
	var dl: Array = Js.list(_crew().get("derbies")).filter(func(d: Dictionary) -> bool: return str(d.get("winner", "")) != "")
	dl.reverse()
	if cs.is_empty() and dl.is_empty():
		return
	_head(box, "The crew's best")
	if not cs.is_empty():
		var names: Array = Js.list(cs.get("names")).map(func(x: Variant) -> String: return str(x))
		_still(_person(box, 92.0, false, _look_for(str(names[0]) if not names.is_empty() else "", looks), "Longest perfect streak", ", ".join(PackedStringArray(names)), str(int(Js.num(cs.get("n"))))))
	for d: Dictionary in dl.slice(0, 12):
		_still(_person(box, 92.0, false, _look_for(str(d["winner"]), looks), "%s won" % d["winner"], "%s, %s" % [str(d.get("label", "")), str(CrewFishing.DERBY_KINDS.get(d.get("kind"), "")) + " derby"]))


# ── The purse ─────────────────────────────────────────────────────────────────

func _ledger_page(box: VBoxContainer, v: VBoxContainer) -> void:
	var looks: Dictionary = _looks()
	var rows: Array = Js.list(_crew().get("ledger")).duplicate()
	rows.reverse()
	if rows.is_empty():
		_says(box, "Nothing earned or spent yet.")
	for r: Dictionary in rows.slice(0, LEDGER_SHOWN):
		var amt: float = Js.num(r.get("amount"))
		var by: String = str(r.get("by", "?"))
		_still(_person(box, 84.0, false, _look_for(by, looks), by, str(r.get("reason", "")), "%s%s ⟡" % ["+" if amt > 0.0 else "-", Js.thousands(absf(amt))]))
	# Who brought in what, side by side.
	var sums: Dictionary = {}
	for m: Dictionary in Js.list(_crew().get("members")):
		sums[str(m.get("name", "?"))] = [0.0, 0.0]
	for r2: Dictionary in rows:
		var who: String = str(r2.get("by", "?"))
		if not sums.has(who):
			sums[who] = [0.0, 0.0]
		var a: float = Js.num(r2.get("amount"))
		sums[who][0 if a > 0.0 else 1] += absf(a)
	var fleet: HBoxContainer = _row(v, 0)
	for who2: String in sums.keys().slice(0, Charter.BERTHS):
		var col: VBoxContainer = VBoxContainer.new()
		col.custom_minimum_size = Vector2(168, 0)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", 0)
		fleet.add_child(col)
		var stand: Control = Control.new()
		stand.custom_minimum_size = Vector2(168, 170)
		stand.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(stand)
		Title.boat(stand, _look_for(who2, looks), 150.0, Vector2(84, 78), true)
		Side.fit(Side.word(col, who2, 27, Side.ink(true), true), 160.0, 27, 17)
		for o: Array in [[sums[who2][0], "Earned"], [sums[who2][1], "Spent"]]:
			Side.fit(Side.word(col, Js.thousands(o[0]), 34, Side.ink(true), true), 160.0, 34, 20)
			Side.word(col, o[1], 20, Side.ink(true), true, "read")
	_field.gap(12, v)
	_title(v, "One purse")
	_words(v, "Every doubloon any of you earns goes in, and every captain spends from it.", 24)
