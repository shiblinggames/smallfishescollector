class_name GauntletEntry
extends SideMenu
## THE DIVE'S ENTRY SCREEN at the maelstrom (the raids' ready check, as Kong
## asked of the raids, for the gauntlets): alone, or the line of a Charter's
## crew who have sailed to it (game/gauntlet_table.gd). With no panel
## (game/side_menu.gd), as the raid's ready screen is.
##
##   THE DIVE     on the field Solo, Co-op and a dive the crew HELD (resume it
##                where it was left, or end it), the chest growing with depth,
##                and the rarest finds; on the sea the host, the line (or your
##                own ship), who is still to say ready, and Dive.
##   THE LOCKER   buy and switch perks (game/dive_locker.gd)
##   THE CODEX    the synergies (game/gauntlet_codex.gd)
##   THE RECORDS  yours, Solo and Co-op (game/gauntlet_records.gd)
##
## Kong, 2026-10-03: "all of it will be in that screen"; so in a Charter who
## is ready stays along the foot while you look at the other three.
##
## STARTING TOGETHER (Kong, 2026-10-11): the raid's beat into the fight, here
## too: Ready thumps on in turn, the caller's Dive starts a 3, 2, 1 on every
## screen (Leave still open); Dive disabled says why over it ("Co-op needs a
## second captain"); a ready crewmate reads "Waiting on Anna to dive".

const Start = preload("res://game/charter_start.gd")

var sea: Sea
var table: GauntletTable
var my_key: String = "me"

var _st: Dictionary = {}
## The foot's status line and the invitees' lines (refreshed with how far off
## they are), the half-second tick.
var _status_l: Label = null
var _asked: Array = []
var _tick_t: float = 0.0
## When each captain readied, each count's start here, the last stopped count
## said (as the raid's ready screen).
var _ready_ms: Dictionary = {}
var _count_seen: Dictionary = {}
var _off_seen: float = -1.0


func _init() -> void:
	night = true
	wide = 760.0
	_tab = "dive"


func _ready() -> void:
	session = sea.session
	_st = table.state
	super._ready()
	table.changed.connect(_on_table)
	_on_table(table.state)


func _on_table(st: Dictionary) -> void:
	if str(st.get("phase", "")) != "muster" or not Js.list(st.get("members")).any(func(m: Dictionary) -> bool: return m["key"] == my_key):
		if str(st.get("result", "")) == "called off":
			sea._hud.toast("The dive was called off.")
		_close()
		return
	var was: Dictionary = _st
	_st = st
	# A new mode clears every Ready: said, as the raid's tier is.
	if not was.is_empty() and str(was.get("mode", "")) != str(st.get("mode", "")) and st.get("by") != my_key:
		sea._hud.toast("%s chose %s  ·  ready again" % [ReadyScreen.name_in(st, str(st.get("by", ""))), "Co-op" if str(st.get("mode", "")) == "coop" else "Solo"])
	ReadyScreen.invite_news(sea, was, st)
	ReadyScreen.ready_news(was, st, _ready_ms)
	_off_seen = ReadyScreen.count_news(sea, st, _off_seen)
	_paint()


func _close() -> void:
	if table != null and table.changed.is_connected(_on_table):
		table.changed.disconnect(_on_table)
	super.close()


## The way out of the line (the caller's leaving ends it for everyone): the
## table's word closes the screen.
func close() -> void:
	if not Motion.closing(self):
		_act(["leave"])


func _act(args: Array) -> Variant:
	var r: Variant
	if table.solo != null:
		r = table.handle(my_key, sea.session, args)
	else:
		r = await sea.session.act("gauntletTable", args)
	if r is Dictionary and (r as Dictionary).has("error"):
		sea._hud.toast(str(r["error"]))
	return r


func _variant() -> String:
	return str(_st.get("variant", "davy"))


# ── The screen ────────────────────────────────────────────────────────────────

func _tabs() -> Array:
	return [["dive", "The Dive"], ["locker", "Locker"], ["codex", "Codex"], ["records", "Records"]]


func _purses() -> Array:
	return [["fathoms", Js.num(session.profile().get("gauntlet_fathoms")), "%s Fathoms"]] if _tab in ["locker", "records"] else []


func _paint() -> void:
	if _st.is_empty():
		return
	heading = str(Gauntlet.NAMES[_variant()])
	_status_l = null
	_asked = []
	super._paint()


func _top_bar() -> void:
	super._top_bar()
	if table.solo == null and _st.get("by") == my_key:
		var bar: Node = _right.get_child(0)
		(bar.get_child(bar.get_child_count() - 1) as Side.Tag).text = "Disband"


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	if _tab != "dive" and table.solo == null:
		_strip()
		v.offset_bottom = -132.0
	match _tab:
		"dive": _dive(box, v)
		"locker": DiveLocker.fill(self, box, v, sea, _variant())
		"codex": GauntletCodex.fill(self, box, v, _variant(), session.profile())
		"records": GauntletRecords.fill(self, box, v, _variant(), session.profile())


func _dive(box: VBoxContainer, v: VBoxContainer) -> void:
	var members: Array = Js.list(_st.get("members"))
	var caller: bool = _st.get("by") == my_key
	var mode: String = str(_st.get("mode", "solo"))
	var resume: bool = _st.get("resume", false) == true
	var held: Dictionary = Js.obj(_st.get("held"))
	_says(box, "A fight at every depth. After each, bank what you have or dive on.")
	_field.gap(6, box)
	var opts: Array = [["solo", "Solo", "One ship, one enemy at a time"], ["coop", "Co-op", "Two to four ships" if table.solo == null else "Needs a Charter's crew"]]
	if not held.is_empty() and Js.list(held.get("keys")).has(my_key):
		var who: Array = []
		for k: String in Js.obj(held.get("names")):
			if k != my_key:
				who.append(str(held["names"][k]))
		opts.append(["held", "Held dive", "Depth %d%s" % [int(Js.num(held.get("depth"))), (", with %s" % BattleLook.join_names(who)) if not who.is_empty() else ""]])
	for t: Array in opts:
		var id: String = t[0]
		var on: bool = resume if id == "held" else (not resume and id == mode)
		var shut: bool = id == "coop" and table.solo != null
		var r: Side.Row = _line(box, 84.0, on, null, t[1], t[2], "%s ⟡" % Js.thousands(Js.num(held.get("pot"))) if id == "held" else "", func() -> void:
			if on or shut or not caller:
				return
			Sound.plip()
			_act(["resume", true] if id == "held" else ["mode", id]))
		if not on and (shut or not caller):
			r.disabled = true
			r.mouse_default_cursor_shape = Control.CURSOR_ARROW
			r.modulate.a = 0.55
	_field.gap(12, box)
	_says(box, _terms(mode, resume, held))
	_chests(box, members)
	_finds(box)
	# On the sea: the host, then the line.
	var don: bool = _variant() == "don"
	var alone: bool = table.solo != null
	var p: TextureRect = Side.picture(v, Skipper.tex("donsgauntlet.png" if don else "davyjones.png"), get_viewport_rect().size.y * (0.42 if alone else 0.29), get_viewport_rect().size.x - wide - 130.0)
	Side.shine(p, "rare", false, false, LAMP)
	_title(v, "Don Finleone's ghost" if don else "Davy Jones")
	_field.gap(6, v)
	if alone:
		var card: Dictionary = Js.obj(Js.obj(members[0]).get("card")) if not members.is_empty() else {}
		ReadyScreen.alone(self, v, card, [[str(int(Js.num(card.get("soloDeepest")))), "your deepest"]])
	else:
		_asked = ReadyScreen.line_up(self, v, _st, my_key, _ready_ms, sea, _pool(), GauntletTable.NEAR, GauntletTable.MAX_SEATS, _act, func(c: Dictionary) -> String:
			var deep: int = int(Js.num(c.get("coopDeepest" if mode == "coop" else "soloDeepest")))
			return "Deepest %d" % deep if deep > 0 else "First dive")
	_foot(v, members, caller, mode, resume)


## What a dive costs when it goes wrong.
func _terms(mode: String, resume: bool, held: Dictionary) -> String:
	if resume:
		return "Resuming at depth %d. The whole crew of that dive must be here." % int(Js.num(held.get("depth")))
	if _st.get("hardcore", false) == true:
		# A hardcore Charter: its own rule, not the towing promise alone.
		return "Hardcore: a lost dive costs each captain in it a life. A ship towed along in a won fight costs none." + ("" if mode == "solo" else " Each captain banks the whole pot.")
	if mode == "solo":
		return "Sink and the pot is lost. Your Fathoms are always paid."
	return "Each captain banks the whole pot. A ship sunk in a fight the crew win is towed along."


## THE CHEST BY DEPTH: the same chest, larger the deeper it is banked; the ones
## the line has reached stand full.
func _chests(box: VBoxContainer, members: Array) -> void:
	var deepest: float = 0.0
	for m: Dictionary in members:
		deepest = maxf(deepest, Js.num(Js.obj(m.get("card")).get("deepest")))
	_head(box, "The chest grows with depth")
	var tex: Texture2D = Skipper.tex("donschestclosed.png" if _variant() == "don" else "davychestclosed.png")
	var all: Array = Js.list(Gauntlet.t().get("chests"))
	var g: GridContainer = _shelf(box, all.size())
	var w: float = floorf((_inner() - GAP * (all.size() - 1)) / all.size())
	for i: int in all.size():
		var ch: Dictionary = all[i]
		var c: VBoxContainer = VBoxContainer.new()
		c.custom_minimum_size = Vector2(w, 0)
		c.add_theme_constant_override("separation", -3)
		c.tooltip_text = Gauntlet.chest_label(ch, _variant(), false)
		g.add_child(c)
		var room: Control = Control.new()
		room.custom_minimum_size = Vector2(w, w * 0.86)
		room.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(room)
		var s: float = w * lerpf(0.52, 1.0, float(i) / maxf(1.0, all.size() - 1.0))
		var p: TextureRect = Side.picture(room, tex, s, s)
		p.size = Vector2(s, s)
		p.position = Vector2((w - s) / 2.0, w * 0.93 - s)
		for o: Array in [["%s×" % str(ch["potMult"]).trim_suffix(".0"), 28, Side.ink(true), "title"], ["Depth %d" % int(ch["minDepth"]) if int(ch["minDepth"]) > 0 else "Any depth", 19, Side.soft(true), "read"]]:
			Side.word(c, o[0], o[1], o[2], false, o[3]).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if deepest < float(ch["minDepth"]):
			c.modulate.a = 0.5
	_field.gap(8, box)
	Side.word(_field.pad(0, box), "The pot is multiplied by the chest you bank it in.", 21, Side.soft(true), false, "read", true)


func _finds(box: VBoxContainer) -> void:
	_head(box, "The rarest finds")
	Side.word(_field.pad(0, box), "The odds climb with depth, to 10% at depth 50.", 21, Side.soft(true), false, "read", true)
	_field.gap(12, box)
	var ids: Array = ["opening_statement", "made_man", "the_shakedown", "galaxy_hull", "dons_ghost_hull"] if _variant() == "don" else ["davys_heavy_cannon", "davys_hand_cannon", "golden_gauntlet_hull"]
	var g: GridContainer = _shelf(box, 3)
	for id: String in ids:
		var l: Array = NodeSheet.loot(id)
		NodeSheet.small(g, l[0], floorf((_inner() - GAP * 2) / 3.0), 124.0, _find_name(id), "", "legendary")


static func _find_name(id: String) -> String:
	for sk: Dictionary in Js.list(Rules.data().get("shipSkins")):
		if sk["id"] == id:
			return str(sk.get("name", id))
	return SideMenu.item_name(id)


# ── Ready ─────────────────────────────────────────────────────────────────────

func _pool() -> Vector2:
	return GauntletTable.maelstrom_of(_variant())


func _foot(v: VBoxContainer, members: Array, caller: bool, mode: String, resume: bool) -> void:
	_field.gap(12, v)
	if _count(v, resume):
		return
	if table.solo == null:
		_status_l = Side.word(v, _status(), 24, Side.ink(true), true, "read", true)
		_field.gap(4, v)
	var h: HBoxContainer = _row(v, 16)
	_go(h, members, caller, mode, resume)
	if resume and caller:
		_button(h, "End it", func() -> void:
			var r: Variant = await _act(["endHeld"])
			if r is Dictionary and not (r as Dictionary).has("error"):
				sea._hud.toast("The held dive is ended. Fathoms paid; the pot is lost."), false, true).tooltip_text = "Your Fathoms are paid and the pot is lost."


## THE COUNT: 3, 2, 1, on every screen alike. True while it runs.
func _count(v: Control, resume: bool) -> bool:
	if Js.obj(_st.get("count")).is_empty():
		return false
	var dial: Start.CountDial = Start.CountDial.new()
	dial.custom_minimum_size = Vector2(250, 60)
	dial.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dial.secs = Js.num(Js.obj(_st["count"]).get("secs"))
	dial.start_ms = Start.count_start(_st, _count_seen)
	dial.words = "The line resumes in" if resume else "The line dives in"
	v.add_child(dial)
	return true


## The one button: Dive for the caller, Ready for a crewmate. Why it
## cannot go yet is the status line's to say.
func _go(h: Control, members: Array, caller: bool, mode: String, resume: bool) -> void:
	if not caller:
		var ready: bool = members.any(func(m: Dictionary) -> bool: return m["key"] == my_key and m.get("ready", false))
		_button(h, "Not ready" if ready else "Ready", func() -> void: _act(["ready", not ready]), false, ready)
		return
	var waiting: bool = members.any(func(m: Dictionary) -> bool: return m["key"] != _st.get("by") and not m.get("ready", false))
	var few: bool = not resume and mode == "coop" and members.size() < 2
	_button(h, "Resume" if resume else "Dive", func() -> void:
		Sound.horn()
		_act(["go"]), waiting or few)


## Who is ready, along the foot of the other tabs.
func _strip() -> void:
	var h: HBoxContainer = HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	h.offset_top = -118.0
	h.offset_bottom = -34.0
	h.offset_right = -36.0
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 22)
	_right.add_child(h)
	var members: Array = Js.list(_st.get("members"))
	for m: Dictionary in members:
		var bust: Control = Avatar.bust(Js.obj(Js.obj(m.get("card")).get("face")), 104.0)
		bust.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(bust)
		h.add_child(ReadyScreen.on_of(m, _st, _ready_ms))
	if not _count(h, _st.get("resume", false) == true):
		var b: Control = VBoxContainer.new()
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
		_go(b, members, _st.get("by") == my_key, str(_st.get("mode", "solo")), _st.get("resume", false) == true)


## The foot's status: who is still to say ready, you first; anyone on their
## way, counting down.
func _status() -> String:
	var s: String = ReadyScreen.status_line(_st, my_key, false, sea, _pool(), GauntletTable.NEAR, "at the maelstrom", "dive")
	if Js.list(_st.get("members")).size() == 1 and not s.contains("on the way"):
		s = "Diving alone, unless a crewmate at the maelstrom joins." if str(_st.get("mode", "solo")) == "solo" else "Co-op needs a second captain. Invite one, or wait for them to sail here."
	return s


## Every half second: the invitees' distances and the foot's line with them.
func _process(delta: float) -> void:
	_tick_t += delta
	if _tick_t < 0.5 or _st.is_empty():
		return
	_tick_t = 0.0
	if _status_l != null and is_instance_valid(_status_l):
		_status_l.text = _status()
	for o: Array in _asked:
		if is_instance_valid(o[0]):
			(o[0] as Label).text = ReadyScreen.invite_line(o[1], sea, _pool(), GauntletTable.NEAR)
