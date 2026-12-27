class_name ReadyScreen
extends Control
## THE RAID'S ENTRY SCREEN (Kong, 2026-10-03: "should function like an actual
## ready screen like going into a group dungeon in like Warcraft"). Opens
## when a raid is called at its hull: solo, or in a Charter for everyone who
## joins (the state comes from the founder's game, game/raid_table.gd).
##
##   THE RAID   its name and what lies ahead (how many fights, the boss).
##   THE TIER   Normal, Co-op, Co-op Challenge, side by side; a shut one says
##              why. The caller picks; a new pick asks everyone again.
##   THE LINE   four seats: each captain who has joined as a card (their
##              avatar, ship, Navigation and hull, the hands seated for raids,
##              the tiers they have beaten) with Ready or Not ready; an empty seat waits
##              for a crewmate at the raid to join.
##   THE BOSS   its portrait and what the crate can pay: each item and the
##              chance it is in this captain's crate on this tier, the coin.
##   THE FOOT   who is still to say ready, the tier's terms, and the buttons:
##              Ready / Not ready and Leave for a crewmate; Sail (when all are
##              ready) and Disband for the caller; Sail and Back alone.
## Flat and clean on the night side's browns, as the stat cards are.
##
## STARTING TOGETHER (Kong, 2026-10-11): each seat stamps READY as its captain
## readies (in turn, a small thump each); the caller's Sail (or everyone's,
## when all are ready, as the caller presses it) starts a 3, 2, 1 in the foot
## on every screen, read off the table's `count`, with Leave still open; then
## the fight opens for all. Sail disabled says why under it; a ready crewmate
## reads "Waiting on Anna to sail".

const Start = preload("res://game/charter_start.gd")

signal sail(tier: String)
signal closed

const W: float = 1180.0
const H: float = 680.0

var sea: Sea
## Solo (no table): the raid and node, and this captain's own card.
var raid_id: String = ""
var node_id: String = ""
## In a Charter: the founder's table and this captain's key.
var table: RaidTable = null
var my_key: String = ""

var _st: Dictionary = {}
var _card: Panel
var _faces: Dictionary = {}
var _body: Control
var _solo_tier: String = "normal"
var _scrim: ColorRect
## The foot's status line (refreshed with the invitees' distances).
var _status_l: Label = null
## When the tier last changed under this captain (its tab pulses).
var _pulse_ms: int = -100000
var _tick_t: float = 0.0
## When each captain's READY was stamped on this screen (key -> msec; one
## already ready when the screen opened is simply there), each count's start
## here (Start.count_start), and the last count stopped that was said.
var _ready_ms: Dictionary = {}
var _count_seen: Dictionary = {}
var _off_seen: float = -1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.make()
	# The sea dims behind it (fading in, never in one frame).
	_scrim = Kit.scrim(self, Kit.SCRIM_SHEET)
	var vp: Vector2 = get_viewport_rect().size
	_card = Panel.new()
	_card.add_theme_stylebox_override("panel", BattleLook.box(Dossier.FILL, Dossier.HAIR, 1, 18, 40.0, Color(0, 0, 0, 0.55)))
	_card.size = Vector2(minf(W, vp.x - 40.0), minf(H, vp.y - 40.0))
	_card.position = (vp - _card.size) / 2.0
	_card.clip_contents = true
	add_child(_card)
	if table != null:
		table.changed.connect(_on_table)
		_on_table(table.state)
	else:
		_st = _solo_state()
		_paint()
	if not Motion.closing(self):
		Motion.panel_in(_card)


func _solo_state() -> Dictionary:
	var me: Dictionary = { "key": "me", "name": sea.session.captain_name(), "ready": true, "card": RaidTable.card_of(sea.session, raid_id) }
	return { "phase": "muster", "raidId": raid_id, "nodeId": node_id, "by": "me", "tier": _solo_tier, "members": [me], "tiers": RaidTable.tiers_open([me]) }


func _on_table(st: Dictionary) -> void:
	match str(st.get("phase", "")):
		"muster":
			var was: Dictionary = _st
			_st = st
			if not Js.list(st.get("members")).any(func(m: Dictionary) -> bool: return m["key"] == my_key):
				_close()
				return
			# A new tier clears every Ready: said, not silent (the walkthrough,
			# 2026-10-11), and its tab pulses.
			if not was.is_empty() and str(was.get("tier", "")) != str(st.get("tier", "")) and st.get("by") != my_key:
				_pulse_ms = Time.get_ticks_msec()
				sea._hud.toast("%s chose %s  ·  ready again" % [ReadyScreen.name_in(st, str(st.get("by", ""))), { "normal": "Normal", "coop": "Co-op", "coopc": "Co-op Challenge" }.get(str(st.get("tier", "")), "a tier")])
			ReadyScreen.invite_news(sea, was, st)
			ReadyScreen.ready_news(was, st, _ready_ms)
			_off_seen = ReadyScreen.count_news(sea, st, _off_seen)
			_paint()
		"playing":
			# The line has sailed: the fight takes it from here (RaidMuster).
			_close()
		_:
			if str(st.get("result", "")) == "called off" and sea != null:
				sea._hud.toast("The raid was called off.")
			_close()


func _close() -> void:
	if Motion.closing(self):
		return
	if table != null and table.changed.is_connected(_on_table):
		table.changed.disconnect(_on_table)
	closed.emit()
	# The card and the dim fade out before it goes.
	Motion.dismiss(self, _card, _scrim)


func _mine() -> String:
	return my_key if table != null else "me"


func _act(args: Array) -> void:
	var r: Variant = await sea.session.act("raidTable", args)
	if r is Dictionary and r.has("error") and sea != null:
		sea._hud.toast(str(r["error"]))


# ── The screen ────────────────────────────────────────────────────────────────

func _paint() -> void:
	if _body != null:
		_body.queue_free()
	_body = Control.new()
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.add_child(_body)
	var raid: Dictionary = Battle.raid_def(str(_st["raidId"]))
	var boss: Dictionary = Js.obj(Js.obj(raid.get("enemies")).get(raid.get("bossId")))
	var w: float = _card.size.x
	var h: float = _card.size.y
	var pad: float = 34.0
	var right_w: float = 340.0
	# THE RAID.
	var of: int = int(Battle.fight_at(raid, 0)["of"])
	_label(_body, Vector2(pad, 30), "Raid  ·  One fight, a boss" if int(of) == 1 else "Raid  ·  %d fights, the last a boss" % of, "karla", 600, 14, Dossier.SOFT)
	_label(_body, Vector2(pad, 50), str(raid.get("raidTitle", "")), "cinzel", 700, 34, Dossier.INK)
	# THE TIER.
	var tiers: HBoxContainer = HBoxContainer.new()
	tiers.position = Vector2(pad, 112)
	tiers.size = Vector2(w - right_w - pad * 2.0 - 24.0, 74)
	tiers.add_theme_constant_override("separation", 10)
	_body.add_child(tiers)
	var caller: bool = _st.get("by") == _mine()
	for t: Array in [["normal", "Normal", "One enemy at a time"], ["coop", "Co-op", "Enemies 1 to 4 at once"], ["coopc", "Co-op Challenge", "More, tougher, elite escorts"]]:
		var tab: TierTab = TierTab.new()
		tab.id = t[0]
		tab.title = t[1]
		tab.note = t[2]
		tab.shut = str(Js.obj(_st.get("tiers")).get(t[0], ""))
		tab.chosen = _st.get("tier", "normal") == t[0]
		for m4: Dictionary in Js.list(_st.get("members")):
			if m4["key"] == _mine():
				tab.cleared = Js.obj(Js.obj(m4.get("card")).get("clears")).get(t[0], false) == true
		tab.can = caller
		tab.pulse_ms = _pulse_ms if tab.chosen else -100000
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size = Vector2(0, 74)
		tab.tooltip_text = ("Every captain in the line must clear this raid on Co-op first." if tab.shut.begins_with("Each") else tab.shut) if tab.shut != "" else ""
		var tid: String = t[0]
		tab.pressed.connect(func() -> void:
			if tab.shut != "" or not caller or tid == _st.get("tier"):
				return
			Sound.plip()
			if table != null:
				_act(["tier", tid])
			else:
				_solo_tier = tid
				_st = _solo_state()
				_paint())
		tiers.add_child(tab)
	# THE LINE.
	var members: Array = Js.list(_st.get("members"))
	var seats: HBoxContainer = HBoxContainer.new()
	seats.position = Vector2(pad, 206)
	seats.size = Vector2(w - right_w - pad * 2.0 - 24.0, h - 206 - 104)
	seats.add_theme_constant_override("separation", 10)
	_body.add_child(seats)
	# The crewmates aboard but not in the line, each in an open seat.
	var crew: Array = Js.list(_st.get("crew")) if table != null else []
	var dock: Vector2 = RaidTable.dock_of(str(_st.get("nodeId", "")))
	for i: int in RaidTable.MAX_SEATS:
		var sc: SeatCard = SeatCard.new()
		sc.solo = table == null
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if i >= members.size() and i - members.size() < crew.size():
			invite_seat(sc, crew[i - members.size()], sea, dock, _act, RaidTable.NEAR)
		if i < members.size():
			var m: Dictionary = members[i]
			fill_seat(sc, m, _face_tex(Js.obj(Js.obj(m.get("card")).get("face"))), m["key"] == _mine(), m["key"] == _st.get("by"))
			sc.stamp_ms = int(_ready_ms.get(m["key"], -100000))
		seats.add_child(sc)
	# THE BOSS.
	var bp: BossPane = BossPane.new()
	bp.position = Vector2(w - right_w, 0)
	bp.size = Vector2(right_w, h - 88)
	bp.boss = boss
	bp.portrait = Skipper.tex(str(boss.get("portrait", boss.get("image", ""))).trim_prefix("/"))
	var my_card: Dictionary = {}
	for m2: Dictionary in members:
		if m2["key"] == _mine():
			my_card = Js.obj(m2.get("card"))
	var tc: Dictionary = Js.obj(Js.obj(Battle.cfg().get("tiers")).get(_st.get("tier", "normal")))
	bp.odds = RaidRun.crate_odds(raid, Js.num(my_card.get("fortune")), tc, Js.list(my_card.get("ownedSkins")), 2.0 if Gauntlet.owns(sea.session.profile(), "dg_kingpin_cut") else 1.0)
	_body.add_child(bp)
	# THE FOOT.
	var foot_y: float = h - 88.0
	var rule: ColorRect = ColorRect.new()
	rule.color = Dossier.HAIR
	rule.position = Vector2(0, foot_y)
	rule.size = Vector2(w, 1)
	_body.add_child(rule)
	var waiting: Array = []
	for m3: Dictionary in members:
		if m3["key"] != _st.get("by") and not m3.get("ready", false):
			waiting.append("you" if m3["key"] == _mine() else str(m3["name"]))
	_status_l = _label(_body, Vector2(pad, foot_y + 18), status_line(_st, _mine(), table == null, sea, dock, RaidTable.NEAR, "at the raid"), "karla", 800, 15, Dossier.INK)
	_status_l.size = Vector2(w - 520 - pad * 3.0, 0)
	_status_l.clip_text = true
	var terms: Label = _label(_body, Vector2(pad, foot_y + 44), _terms(str(_st.get("tier", "normal")), tc), "karla", 500, 13, Dossier.SOFT)
	terms.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Its width now, then again deferred: a label given its words before it
	# wrapped keeps the whole line's width otherwise (it ran under the
	# buttons), and one sized only deferred kept the height it measured at
	# no width at all (833px, down past the panel).
	terms.size = Vector2(w - 520 - pad * 3.0, 0)
	terms.set_deferred("size", Vector2(w - 520 - pad * 3.0, 0))
	# THE COUNT: 3, 2, 1 where the status stood, on every screen alike.
	var counting: bool = not Js.obj(_st.get("count")).is_empty()
	if counting:
		_status_l.visible = false
		terms.visible = false
		var dial: Start.CountDial = Start.CountDial.new()
		dial.position = Vector2(pad, foot_y + 14)
		dial.size = Vector2(w - 520 - pad * 2.0, 60)
		dial.secs = Js.num(Js.obj(_st["count"]).get("secs"))
		dial.start_ms = Start.count_start(_st, _count_seen)
		dial.words = "The line sails in"
		_body.add_child(dial)
	var btns: HBoxContainer = HBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	btns.alignment = BoxContainer.ALIGNMENT_END
	btns.position = Vector2(w - 520 - pad, foot_y + 20)
	btns.size = Vector2(520, 48)
	_body.add_child(btns)
	var my_ready: bool = members.any(func(m: Dictionary) -> bool: return m["key"] == _mine() and m.get("ready", false))
	if table == null:
		_button(btns, "Back", "secondary", func() -> void: _close())
		_button(btns, "Sail", "primary", func() -> void:
			sail.emit(_solo_tier)
			_close())
	elif caller:
		_button(btns, "Disband", "secondary", func() -> void: _act(["leave"]))
		var go: Button = _button(btns, "Sailing" if counting else "Sail", "primary", func() -> void:
			Sound.horn()
			_act(["go"]))
		var shut: String = str(Js.obj(_st.get("tiers")).get(_st.get("tier"), ""))
		go.disabled = counting or not waiting.is_empty() or shut != ""
		# Why it cannot go, under it (it only looked dead).
		var why: String = shut if shut != "" else ("" if waiting.is_empty() else "Waiting on %s to ready" % BattleLook.join_names(waiting))
		go.tooltip_text = why
		if why != "" and not counting:
			go_reason(_body, why, Vector2(w - 520 - pad, foot_y + 68), 520.0)
	else:
		_button(btns, "Leave", "secondary", func() -> void: _act(["leave"]))
		var rb: Button = _button(btns, "Not ready" if my_ready else "Ready", "secondary" if my_ready else "primary", func() -> void: _act(["ready", not my_ready]))
		# Standing down during the count stops it (Leave is the way out).
		rb.disabled = counting
	Pane.set_night(_body, true)


## Every half second: the invitees' "13s away" counts down as they sail in
## (it was worked out once and froze), and the foot's line with it.
func _process(delta: float) -> void:
	_tick_t += delta
	if _tick_t < 0.5 or table == null or _st.is_empty():
		return
	_tick_t = 0.0
	var dock: Vector2 = RaidTable.dock_of(str(_st.get("nodeId", "")))
	if _status_l != null and is_instance_valid(_status_l):
		_status_l.text = status_line(_st, _mine(), false, sea, dock, RaidTable.NEAR, "at the raid")


## The foot's status for a line (the raid's and the dive's): who is still to
## say ready, you first; alone, and anyone on their way ("Ben is on the way
## · 13s").
static func status_line(st: Dictionary, mine: String, solo: bool, sea: Sea, to: Vector2, near: float, where: String, verb: String = "sail") -> String:
	var members: Array = Js.list(st.get("members"))
	var waiting: Array = []
	var me_too: bool = false
	for m3: Dictionary in members:
		if m3["key"] != st.get("by") and not m3.get("ready", false):
			if m3["key"] == mine:
				me_too = true
			else:
				waiting.append(str(m3["name"]))
	if me_too:
		waiting.push_front("you")
	var status: String = "Everyone is ready." if waiting.is_empty() else "Waiting on %s." % BattleLook.join_names(waiting)
	# A crewmate with everyone ready waits on the caller, by name.
	if waiting.is_empty() and str(st.get("by", "")) != mine and members.size() > 1:
		status = "Waiting on %s to %s." % [name_in(st, str(st.get("by", ""))), verb]
	if members.size() == 1:
		status = "Sailing alone." if solo else "Sailing alone, unless a crewmate %s joins." % where
	var coming: Array = []
	for c: Dictionary in Js.list(st.get("crew")):
		if str(c.get("state", "")) == "coming":
			var away: String = away_of(c, sea, to, near)
			coming.append("%s is on the way%s" % [str(c["name"]), ("  ·  " + away) if away != "" else ""])
	if not coming.is_empty():
		status = "  ·  ".join(PackedStringArray(coming)) if members.size() == 1 else status + "  " + "  ·  ".join(PackedStringArray(coming))
	return status


## A disabled Sail or Dive's reason, a small line under the buttons
## (right-aligned to them).
static func go_reason(parent: Control, why: String, at: Vector2, w: float) -> Label:
	var l: Label = Label.new()
	l.text = why
	l.position = at
	l.size = Vector2(w, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.clip_text = true
	l.add_theme_font_override("font", Kit.font("karla", 600))
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Dossier.SOFT)
	parent.add_child(l)
	return l


## Captains newly ready since the last state (the raid's line and the
## dive's): their READY stamps now, one small thump for the change. A screen
## opening on a line already ready shows the stamps simply there.
static func ready_news(was: Dictionary, st: Dictionary, stamped: Dictionary) -> void:
	if was.is_empty():
		return
	var before: Dictionary = {}
	for m: Dictionary in Js.list(was.get("members")):
		before[m["key"]] = m.get("ready", false) == true or m["key"] == was.get("by")
	var any: bool = false
	for m2: Dictionary in Js.list(st.get("members")):
		var now: bool = m2.get("ready", false) == true or m2["key"] == st.get("by")
		if now and before.get(m2["key"], false) != true:
			stamped[m2["key"]] = Time.get_ticks_msec()
			any = true
		elif not now:
			stamped.erase(m2["key"])
	if any:
		Sound.seal(false)


## A count stopped (someone left, stood down, the tier changed): said once.
## Returns the stopped count's n now said.
static func count_news(sea: Sea, st: Dictionary, said: float) -> float:
	var off: Dictionary = Js.obj(st.get("countOff"))
	if off.is_empty() or Js.num(off.get("n")) == said:
		return said
	if sea != null and Js.obj(st.get("count")).is_empty():
		sea._hud.toast("The count stopped  ·  %s" % str(off.get("why", "")))
	return Js.num(off.get("n"))


## A crewmate's name in the line's state (its members, else the crew aboard).
static func name_in(st: Dictionary, key: String) -> String:
	for m: Dictionary in Js.list(st.get("members")) + Js.list(st.get("crew")):
		if str(m.get("key", "")) == key:
			return str(m.get("name", "A crewmate"))
	return "A crewmate"


## An invite answered, told to the line (the walkthrough, 2026-10-11: only
## the small grey words under the seat changed): a chime and "Ben is on the
## way · 13s", or "Ben said not now".
static func invite_news(sea: Sea, was: Dictionary, st: Dictionary) -> void:
	if sea == null or was.is_empty():
		return
	var before: Dictionary = Js.obj(was.get("invites"))
	var now: Dictionary = Js.obj(st.get("invites"))
	for k: Variant in now:
		if str(before.get(k, "")) == str(now[k]):
			continue
		match str(now[k]):
			"coming":
				var row: Dictionary = {}
				for c: Dictionary in Js.list(st.get("crew")):
					if c["key"] == k:
						row = c
				Sound.bell()
				sea._hud.toast("%s is on the way%s" % [name_in(st, str(k)), ("  ·  " + away_of(row, sea, RaidTable.dock_of(str(st.get("nodeId", ""))) if st.has("nodeId") else GauntletTable.maelstrom_of(str(st.get("variant", "davy"))), RaidTable.NEAR if st.has("nodeId") else GauntletTable.NEAR)) if not row.is_empty() else ""])
			"no":
				sea._hud.toast("%s said not now" % name_in(st, str(k)))


## How far a crewmate is from where the line forms: "here" within reach, else
## the sail time ("13s away", "2 min away"), "" when their ship is not seen.
static func away_of(c: Dictionary, sea: Sea, to: Vector2, near: float) -> String:
	if sea == null or c.is_empty() or not sea._mates.has(c["key"]):
		return ""
	var d: float = (sea._mates[c["key"]] as Node2D).position.distance_to(to)
	if d < near:
		return "here"
	var s: float = (d - near) / maxf(1.0, Boat.SPEED * 0.92)
	return "%s away" % ("%ds" % int(ceil(s)) if s < 60.0 else "%d min" % int(round(s / 60.0)))


## An open seat given to a crewmate aboard (the table's "crew" row): their
## name and where things stand, and Invite (or Ask again) for any captain in
## the line. `to` is where the line forms (for how far off they are);
## `act` sends ["invite", key].
## A member's seat (the raid's line and the dive's alike): their face, their
## ship and its name, their crew's thumbnails, and whether it is you or the
## one who called the table. Pictures are loaded here, never first inside
## _draw (they come out white).
static func fill_seat(sc: SeatCard, m: Dictionary, face: Texture2D, me: bool, leader: bool) -> void:
	sc.member = m
	sc.face = face
	var cd0: Dictionary = Js.obj(m.get("card"))
	var sa0: Dictionary = North.ship_art(cd0.get("shipTier"), cd0.get("shipSkin"))
	sc.ship_tex = Skipper.tex(str(sa0["art"]).trim_prefix("/"))
	sc.ship_name = str(Js.obj(sa0["def"]).get("name", "Ship"))
	for cm0: Variant in Js.list(cd0.get("crew")):
		sc.crew_tex.append(Skipper.tex("card_thumbs/%s.png" % str(Js.obj(cm0).get("filename", "")).get_basename()))
	sc.me = me
	sc.leader = leader


static func invite_seat(sc: SeatCard, c: Dictionary, sea: Sea, to: Vector2, act: Callable, near: float = RaidTable.NEAR) -> void:
	var can: String = str(c.get("can", ""))
	var state: String = str(c.get("state", ""))
	sc.invite_row = c
	sc.invite_to = to
	sc.invite_near = near
	sc.sea = sea
	sc.invitee = { "name": c["name"], "line": invite_line(c, sea, to, near), "faint": can != "" }
	if can != "" or state == "coming":
		return
	var b: Button = Kit.button("Ask again" if state == "no" else ("Invited" if state == "asked" else "Invite"), "primary" if state == "" else "secondary", "small")
	# Asked: kept readable (a disabled one drew as an empty dark box), deaf.
	if state == "asked":
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.modulate.a = 0.6
	b.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	b.offset_left = -60
	b.offset_right = 60
	b.offset_top = -64
	b.offset_bottom = -30
	b.pressed.connect(func() -> void:
		b.disabled = true
		Sound.plip()
		act.call(["invite", c["key"]]))
	sc.add_child(b)


## An invitee's line under their name, as things stand now.
static func invite_line(c: Dictionary, sea: Sea, to: Vector2, near: float) -> String:
	var away: String = away_of(c, sea, to, near)
	if str(c.get("can", "")) != "":
		return str(c["can"])
	match str(c.get("state", "")):
		"asked": return "Asked  ·  waiting for an answer"
		"coming": return "On the way  ·  %s" % away if away != "" else "On the way"
		"no": return "Not now"
	return away


static func _terms(tier: String, tc: Dictionary) -> String:
	match tier:
		"coop":
			return "Co-op: enemies come one to four at a time and hit harder. x%s coin and XP, %d extra crate roll." % [str(tc.get("coin", 1.5)), int(Js.num(tc.get("extraRolls")))]
		"coopc":
			return "Co-op Challenge: more ships, tougher, elite escorts. x%s coin and XP, %d extra crate rolls, rarer finds." % [str(tc.get("coin", 2.0)), int(Js.num(tc.get("extraRolls")))]
	return "Normal: one enemy at a time, as the raid was charted."


func _label(parent: Control, at: Vector2, s: String, family: String, weight: int, fs: int, c: Color) -> Label:
	var l: Label = Label.new()
	l.text = s
	l.position = at
	l.add_theme_font_override("font", Kit.font(family, weight))
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", c)
	parent.add_child(l)
	return l


func _button(parent: Control, t: String, kind: String, f: Callable) -> Button:
	var b: Button = Kit.button(t, kind)
	b.custom_minimum_size = Vector2(150, 48)
	b.pressed.connect(f)
	parent.add_child(b)
	return b


## A captain's avatar as a texture (game/avatar.gd), rendered once.
func _face_tex(face: Dictionary) -> Texture2D:
	var k: String = JSON.stringify(face)
	if _faces.has(k):
		return _faces[k]
	_faces[k] = Avatar.texture_of(face, self)
	return _faces[k]


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and (ev as InputEventKey).pressed:
		get_viewport().set_input_as_handled()
		if (ev as InputEventKey).keycode == KEY_ESCAPE:
			if table != null:
				_act(["leave"])
			else:
				_close()


# ── Its pieces ────────────────────────────────────────────────────────────────

## A tier, side by side with the others: its name and what it means; the
## chosen one lifted with a cream hairline; a shut one faint, with why.
class TierTab:
	extends Button
	var id: String = ""
	var title: String = ""
	var note: String = ""
	var shut: String = ""
	var chosen: bool = false
	var can: bool = false
	var cleared: bool = false
	## When it became the chosen one under you (a caller's change): it
	## pulses for a moment.
	var pulse_ms: int = -100000

	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE

	func _process(_d: float) -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can and shut == "" and not chosen else Control.CURSOR_ARROW
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		var hov: bool = is_hovered() and can and shut == "" and not chosen
		var bg: Color = BattleLook.LACQUER_HI.lightened(0.08 if hov else 0.0)
		# The chosen tier lifts (a lighter face and a cream hairline), never a
		# gold rim (Kong, 2026-10-10: coloured borders "look cheap").
		if chosen:
			bg = bg.lightened(0.1)
		BattleLook.draw_box(self, r, BattleLook.box(bg, Color(Dossier.INK, 0.5) if chosen else Color(1, 1, 1, 0.07), 1, 12))
		var since: float = float(Time.get_ticks_msec() - pulse_ms) / 1000.0
		if since >= 0.0 and since < 1.6:
			var u: float = since / 1.6
			BattleLook.draw_box(self, r.grow(3.0 + 8.0 * u), BattleLook.box(Color(0, 0, 0, 0), Color(Dossier.INK, 0.6 * (1.0 - u)), 1, 14))
		var a: float = 0.45 if shut != "" else 1.0
		draw_string(Kit.font("cinzel", 700), Vector2(16, 32), title, HORIZONTAL_ALIGNMENT_LEFT, size.x - 24, 18, Color(Dossier.INK, a))
		draw_string(Kit.font("karla", 600), Vector2(16, 54), shut if shut != "" else note, HORIZONTAL_ALIGNMENT_LEFT, size.x - 56, 12, Color(Dossier.HARM if shut != "" else Dossier.SOFT, 0.8 if shut != "" else 1.0))
		if cleared:
			ReadyScreen.seal(self, Vector2(size.x - 26.0, size.y / 2.0), 14.0, true)


## A seat in the line: a captain's card, or an open seat.
class SeatCard:
	extends Control
	var member: Dictionary = {}
	var face: Texture2D
	var me: bool = false
	var leader: bool = false
	var solo: bool = false
	var ship_tex: Texture2D
	var ship_name: String = "Ship"
	var crew_tex: Array = []
	## An open seat with a crewmate aboard to ask: { name, line, faint }.
	var invitee: Dictionary = {}
	## Its crew row, where the line forms and how near is near, and the
	## sea: the line under the name is worked out again every half second.
	var invite_row: Dictionary = {}
	var invite_to: Vector2 = Vector2.ZERO
	var invite_near: float = 0.0
	var sea: Sea = null
	## Where an empty seat's crewmate must be to join ("at the raid", "at
	## the maelstrom").
	var where: String = "at the raid"
	## When this seat's READY was stamped (msec): it thumps on, then stays.
	var stamp_ms: int = -100000
	var _frames: int = 0
	var _tick: float = 0.0

	# A texture first loaded in _draw is white until the next frame: draw again.
	func _process(d: float) -> void:
		if _frames < 12:
			_frames += 1
			queue_redraw()
		elif Time.get_ticks_msec() - stamp_ms < 500:
			queue_redraw()
		_tick += d
		if _tick >= 0.5 and not invite_row.is_empty():
			_tick = 0.0
			var ln: String = ReadyScreen.invite_line(invite_row, sea, invite_to, invite_near)
			if ln != str(invitee.get("line", "")):
				invitee["line"] = ln
				queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if member.is_empty() and not invitee.is_empty():
			# A crewmate aboard, to be asked: their name and where things stand.
			_dashed(r.grow(-1.0))
			BattleLook.say(self, Kit.font("karla", 600), r.size.x / 2.0, r.size.y * 0.3, "Open seat", 12, Dossier.FAINT)
			BattleLook.say(self, Kit.font("cinzel", 700), r.size.x / 2.0, r.size.y * 0.42, str(invitee.get("name", "")), 18, Dossier.INK)
			# Wrapped to the seat (it ran into the next one).
			BattleLook.say_wrapped(self, Kit.font("karla", 600), r.size.x / 2.0, r.size.y * 0.42 + 22.0, str(invitee.get("line", "")), 12, Dossier.FAINT if invitee.get("faint", false) else Dossier.SOFT, r.size.x - 20.0, 3)
			return
		if member.is_empty():
			_dashed(r.grow(-1.0))
			BattleLook.say(self, Kit.font("cinzel", 700), r.size.x / 2.0, r.size.y * 0.46, "Open seat", 16, Color(Dossier.SOFT, 0.7))
			BattleLook.say_wrapped(self, Kit.font("karla", 600), r.size.x / 2.0, r.size.y * 0.46 + 22.0, "sail in a Charter to fill it" if solo else "a crewmate %s can join" % where, 12, Dossier.FAINT, r.size.x - 20.0, 3)
			return
		var c: Dictionary = Js.obj(member.get("card"))
		var ready: bool = member.get("ready", false) or leader
		# A plain hairline either way: the READY stamp says it (no coloured rim).
		BattleLook.draw_box(self, r, BattleLook.box(BattleLook.LACQUER_HI, Color(1, 1, 1, 0.1 if ready else 0.07), 1, 14))
		var cx: float = r.size.x / 2.0
		BattleLook.medallion(self, Vector2(cx, 60), 42.0, face, Color(Dossier.INK, 0.55) if ready else Color(1, 1, 1, 0.3), str(member.get("name", "?")).substr(0, 1), 1.0, Vector2(0.5, 0.5), 0.5)
		var nm: String = str(member.get("name", ""))
		BattleLook.say(self, Kit.font("cinzel", 700), cx, 126, nm if nm.length() <= 14 else nm.substr(0, 13) + ".", 17, Dossier.INK)
		var role: String = ("Leader" if leader else "") + ("  ·  you" if me else "")
		if role != "":
			BattleLook.say(self, Kit.font("karla", 600), cx, 144, role.trim_prefix("  ·  "), 12, Dossier.FAINT)
		# Their ship.
		var tex: Texture2D = ship_tex
		if tex != null:
			var box: Vector2 = Vector2(r.size.x - 40.0, 70.0)
			var sc: float = minf(box.x / float(tex.get_width()), box.y / float(tex.get_height()))
			var ts: Vector2 = tex.get_size() * sc
			draw_texture_rect(tex, Rect2(Vector2(cx - ts.x / 2.0, 156), ts), false)
		# Two lines, so a long ship's name stays in its own seat.
		BattleLook.say(self, Kit.font("karla", 700), cx, 240, ship_name, 12, Dossier.SOFT)
		BattleLook.say(self, Kit.font("karla", 700), cx, 255, "Nav %d  ·  Hull %d" % [int(Js.num(c.get("nav"))), int(Js.num(c.get("hull")))], 12, Dossier.SOFT)
		# The hands seated for raids.
		var crew: Array = Js.list(c.get("crew"))
		var n: int = mini(crew.size(), 6)
		var x0: float = cx - (n * 26.0 - 4.0) / 2.0 + 11.0
		for k: int in n:
			var cm: Dictionary = crew[k]
			BattleLook.medallion(self, Vector2(x0 + k * 26.0, 274), 11.0, crew_tex[k] if k < crew_tex.size() else null, Color(1, 1, 1, 0.3), str(cm.get("name", "?")).substr(0, 1), 1.0, Vector2(0.5, 0.36), 0.36)
		if crew.is_empty():
			BattleLook.say(self, Kit.font("karla", 600), cx, 278, "no hands seated", 11, Dossier.FAINT)
		# The tiers of this raid they have beaten, as seals.
		var cl: Dictionary = Js.obj(c.get("clears"))
		for q: int in 3:
			var tid: String = ["normal", "coop", "coopc"][q]
			ReadyScreen.seal(self, Vector2(cx - 26.0 + q * 26.0, 300), 9.0, cl.get(tid, false) == true)
		# Ready: a READY stamp (thumping on as it came); not yet, a quiet pill.
		if ready:
			Start.draw_stamp(self, Vector2(cx, r.size.y - 30.0), "READY", Dossier.HELP, float(Time.get_ticks_msec() - stamp_ms) / 1000.0, 15)
			return
		var st: String = "Not ready"
		var f: Font = Kit.font("karla", 800)
		var sw: float = f.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 24.0
		var pr: Rect2 = Rect2(Vector2(cx - sw / 2.0, r.size.y - 44.0), Vector2(sw, 28))
		BattleLook.draw_box(self, pr, BattleLook.box(Color(1, 1, 1, 0.05), Color(0, 0, 0, 0), 0, 14))
		draw_string(f, Vector2(pr.position.x + 12.0, pr.get_center().y + 5), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Dossier.SOFT)

	func _dashed(r: Rect2) -> void:
		var pts: Array = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
		for k: int in 4:
			var a: Vector2 = pts[k]
			var bb: Vector2 = pts[k + 1]
			var L: float = a.distance_to(bb)
			var d: Vector2 = (bb - a) / L
			var t: float = 12.0
			while t < L - 12.0:
				draw_line(a + d * t, a + d * minf(t + 7.0, L - 12.0), Color(1, 1, 1, 0.14), 1.0)
				t += 13.0


## The boss and the crate.
class BossPane:
	extends Control
	var boss: Dictionary = {}
	var portrait: Texture2D
	var odds: Dictionary = {}

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Dossier.ART_FILL
		sb.corner_radius_top_right = 18
		sb.anti_aliasing = true
		sb.draw(get_canvas_item(), r)
		draw_line(Vector2(0.5, 0), Vector2(0.5, r.size.y), Dossier.HAIR, 1.0)
		var c: Vector2 = Vector2(r.size.x / 2.0, 120)
		draw_circle(c, 92.0, Color("#e0a63a", 0.16))
		draw_circle(c, 64.0, Color("#e0a63a", 0.12))
		if portrait != null:
			var box: Vector2 = Vector2(r.size.x - 70.0, 200.0)
			var sc: float = minf(box.x / float(portrait.get_width()), box.y / float(portrait.get_height()))
			var ts: Vector2 = portrait.get_size() * sc
			draw_texture_rect(portrait, Rect2(Vector2(c.x - ts.x / 2.0, 222.0 - ts.y), ts), false)
		draw_string(Kit.font("karla", 600), Vector2(28, 252), "The boss", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Dossier.SOFT)
		# A long name comes down a size or two rather than being cut off.
		var nm: String = str(boss.get("name", ""))
		var npx: int = 22
		while npx > 14 and Kit.font("cinzel", 700).get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, npx).x > r.size.x - 56:
			npx -= 1
		draw_string(Kit.font("cinzel", 700), Vector2(28, 278), nm, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 56, npx, Dossier.INK)
		draw_string(Kit.font("cinzel", 700), Vector2(28, 318), "In the crate", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Dossier.INK)
		draw_string(Kit.font("karla", 600), Vector2(28, 338), "%s–%s ⟡  ·  your odds on this tier" % [Js.thousands(Js.num(odds.get("coinMin"))), Js.thousands(Js.num(odds.get("coinMax")))], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 56, 12, Dossier.SOFT)
		var y: float = 366.0
		var items: Array = Js.list(odds.get("items"))
		items.sort_custom(func(x: Dictionary, z: Dictionary) -> bool: return float(x["chance"]) > float(z["chance"]))
		for it: Dictionary in items:
			if y > r.size.y - 16.0:
				break
			var rk: String = Kit.rarity_key(str(it.get("rarity", "")))
			var rc: Color = Kit.rarity(rk) if rk != "" else (Kit.TEAL if str(it.get("rarity", "")) == "cosmetic" else Dossier.SOFT)
			draw_circle(Vector2(32, y - 4), 3.0, rc)
			draw_string(Kit.font("karla", 700), Vector2(42, y), str(it.get("label", "")), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 130, 13, Dossier.INK)
			var pct: String = "%.1f%%" % (float(it["chance"]) * 100.0)
			var pw: float = Kit.font("karla", 800).get_string_size(pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string(Kit.font("karla", 800), Vector2(r.size.x - 28 - pw, y), pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Dossier.SOFT)
			y += 24.0



## A gold seal with a check: a tier beaten. Hollow and faint when not yet.
static func seal(ci: CanvasItem, c: Vector2, r: float, won: bool) -> void:
	if not won:
		ci.draw_arc(c, r, 0.0, TAU, 32, Color(1, 1, 1, 0.18), 1.2, true)
		return
	# Flat: a gold disc and a dark check (no highlight ring, no shadow).
	ci.draw_circle(c, r, BattleLook.GOLD.darkened(0.15))
	ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.42, 0), c + Vector2(-r * 0.1, r * 0.32), c + Vector2(r * 0.45, -r * 0.34)]), Color(0.18, 0.12, 0.05), maxf(1.6, r * 0.2), true)
