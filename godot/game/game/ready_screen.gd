class_name ReadyScreen
extends SideMenu
## THE RAID'S ENTRY SCREEN (Kong, 2026-10-03: "should function like an actual
## ready screen like going into a group dungeon in like Warcraft"). Opens
## when a raid is called at its hull: solo, or in a Charter for everyone who
## joins (the state comes from the founder's game, game/raid_table.gd). With no
## panel (game/side_menu.gd), as the stop it was opened from is:
##
##   THE FIELD  the raid's name; Normal, Co-op, Co-op Challenge (a shut one
##              says why; the caller picks, a new pick asks everyone again);
##              and the crate: its coin, each thing it can hold as a picture
##              and the chance it is in this captain's on this tier.
##   THE SEA    the boss, large; under it the line: each captain who has
##              joined (their avatar, ship, Navigation, hull and the hands
##              seated for raids), ready or not, and the crewmates who can be
##              asked. Alone, your own ship and what she sails with.
##   THE FOOT   who is still to say ready, and the button: Ready for a
##              crewmate, Sail for the caller when all are ready.
##
## STARTING TOGETHER (Kong, 2026-10-11): each captain's Ready thumps on as they
## ready; the caller's Sail starts a 3, 2, 1 in the foot on every screen, read
## off the table's `count`, with Leave still open; then the fight opens for
## all. Sail disabled says why under it; a ready crewmate reads "Waiting on
## Anna to sail".

const Start = preload("res://game/charter_start.gd")

signal sail(tier: String)

const TIERS: Array = [["normal", "Normal", "One enemy at a time"], ["coop", "Co-op", "Enemies come one to four at a time"], ["coopc", "Co-op Challenge", "More ships, tougher, with elites"]]

var sea: Sea
## Solo (no table): the raid and node, and this captain's own card.
var raid_id: String = ""
var node_id: String = ""
## In a Charter: the founder's table and this captain's key.
var table: RaidTable = null
var my_key: String = ""

var _st: Dictionary = {}
var _solo_tier: String = "normal"
## The foot's status line, and the words under each crewmate who can be asked
## ([label, their row]): refreshed with how far off they are.
var _status_l: Label = null
var _asked: Array = []
var _tick_t: float = 0.0
## When each captain's Ready came on this screen (key -> msec; one already
## ready when the screen opened is simply there), each count's start here
## (Start.count_start), and the last count stopped that was said.
var _ready_ms: Dictionary = {}
var _count_seen: Dictionary = {}
var _off_seen: float = -1.0


func _init() -> void:
	night = true
	wide = 740.0


func _ready() -> void:
	session = sea.session
	if table == null:
		_st = _solo_state()
	super._ready()
	if table != null:
		table.changed.connect(_on_table)
		_on_table(table.state)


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
			# 2026-10-11).
			if not was.is_empty() and str(was.get("tier", "")) != str(st.get("tier", "")) and st.get("by") != my_key:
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
	if table != null and table.changed.is_connected(_on_table):
		table.changed.disconnect(_on_table)
	super.close()


## The way out: alone, back to the sea; in a line, out of it (the caller's
## leaving ends it for everyone, and the table's word closes the screen).
func close() -> void:
	if table != null and not Motion.closing(self):
		_act(["leave"])
	else:
		_close()


func _mine() -> String:
	return my_key if table != null else "me"


func _act(args: Array) -> void:
	var r: Variant = await sea.session.act("raidTable", args)
	if r is Dictionary and r.has("error") and sea != null:
		sea._hud.toast(str(r["error"]))


# ── The screen ────────────────────────────────────────────────────────────────

func _paint() -> void:
	if _st.is_empty():
		return
	heading = str(Battle.raid_def(str(_st["raidId"])).get("raidTitle", ""))
	_status_l = null
	_asked = []
	super._paint()


func _top_bar() -> void:
	super._top_bar()
	if table != null and _st.get("by") == _mine():
		var bar: Node = _right.get_child(0)
		(bar.get_child(bar.get_child_count() - 1) as Side.Tag).text = "Disband"


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	var raid: Dictionary = Battle.raid_def(str(_st["raidId"]))
	var of: int = int(Battle.fight_at(raid, 0)["of"])
	var tier: String = str(_st.get("tier", "normal"))
	var tc: Dictionary = Js.obj(Js.obj(Battle.cfg().get("tiers")).get(tier))
	var members: Array = Js.list(_st.get("members"))
	var mine: Dictionary = {}
	for m: Dictionary in members:
		if m["key"] == _mine():
			mine = Js.obj(m.get("card"))
	Side.word(_field.pad(0, box), "One fight, and it is the boss." if of == 1 else "%d fights back to back, the last a boss." % of, 26, Side.ink(night), false, "read", true)
	_field.gap(20, box)
	var caller: bool = _st.get("by") == _mine()
	for t: Array in TIERS:
		var shut: String = str(Js.obj(_st.get("tiers")).get(t[0], ""))
		var on: bool = tier == t[0]
		var r: Side.Row = _line(box, 92.0, on, null, t[1], shut if shut != "" else t[2], "Beaten" if Js.obj(mine.get("clears")).get(t[0], false) == true else "", func() -> void: _tier(t[0]))
		if not on and (shut != "" or not caller):
			r.disabled = true
			r.mouse_default_cursor_shape = Control.CURSOR_ARROW
			r.modulate.a = 0.55
		if shut.begins_with("Each"):
			r.tooltip_text = "Every captain in the line must clear this raid on Co-op first."
	_crate(box, RaidRun.crate_odds(raid, Js.num(mine.get("fortune")), tc, Js.list(mine.get("ownedSkins")), 2.0 if Gauntlet.owns(sea.session.profile(), "dg_kingpin_cut") else 1.0), tier, tc)
	# On the sea.
	var boss: Dictionary = Js.obj(Js.obj(raid.get("enemies")).get(raid.get("bossId")))
	var p: TextureRect = Side.picture(v, NodeSheet._portrait(boss), get_viewport_rect().size.y * (0.36 if table == null else 0.29), get_viewport_rect().size.x - wide - 130.0)
	Side.shine(p, "rare", false, false, LAMP)
	_title(v, str(boss.get("name", "")))
	_field.gap(6, v)
	if table == null:
		_alone(v, mine)
	else:
		_line_up(v, members)
	_foot(v, members, caller)


func _tier(id: String) -> void:
	if id == _st.get("tier") or _st.get("by") != _mine() or str(Js.obj(_st.get("tiers")).get(id, "")) != "":
		return
	Sound.plip()
	if table != null:
		_act(["tier", id])
		return
	_solo_tier = id
	_st = _solo_state()
	_paint()


func _crate(box: VBoxContainer, odds: Dictionary, tier: String, tc: Dictionary) -> void:
	_field.gap(12, box)
	_head(box, "In the crate")
	var pay: VBoxContainer = _field.pad(0, box)
	Side.word(pay, "%s to %s ⟡" % [Js.thousands(Js.num(odds.get("coinMin"))), Js.thousands(Js.num(odds.get("coinMax")))], 34, Paper.NIGHT_GOLD)
	if tier != "normal":
		var more: int = int(Js.num(tc.get("extraRolls")))
		Side.word(pay, "%s times the coin and XP, and %d more %s at the crate." % [str(Js.num(tc.get("coin"))).trim_suffix(".0"), more, "try" if more == 1 else "tries"], 21, Side.soft(night), false, "read", true)
	_field.gap(10, box)
	var items: Array = Js.list(odds.get("items"))
	items.sort_custom(func(x: Dictionary, z: Dictionary) -> bool: return float(x["chance"]) > float(z["chance"]))
	var g: GridContainer = _shelf(box, 4)
	for it: Dictionary in items:
		var l: Array = NodeSheet.loot(str(it["id"]))
		NodeSheet.small(g, l[0], 134.0, 92.0, str(it.get("label", "")), "%.1f%%" % (float(it["chance"]) * 100.0), l[1])


# ── The line ──────────────────────────────────────────────────────────────────

static func _ship(card: Dictionary) -> Texture2D:
	return Skipper.tex(str(North.ship_art(card.get("shipTier"), card.get("shipSkin"))["art"]).trim_prefix("/"))


## The hands seated for raids, as small faces.
static func _hands(parent: Control, card: Dictionary, px: float) -> void:
	var h: HBoxContainer = HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.custom_minimum_size = Vector2(0, px)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 4)
	parent.add_child(h)
	for c: Variant in Js.list(card.get("crew")).slice(0, 6):
		var tex: Texture2D = Skipper.tex("card_thumbs/%s.png" % str(Js.obj(c).get("filename", "")).get_basename())
		if tex != null:
			Side.picture(h, tex, px, px)


## Alone: your ship, and what she sails with.
func _alone(v: VBoxContainer, card: Dictionary) -> void:
	var h: HBoxContainer = _row(v, 30)
	Side.picture(h, _ship(card), 128.0, 190.0)
	var t: VBoxContainer = VBoxContainer.new()
	t.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(t)
	var hands: int = Js.list(card.get("crew")).size()
	Side.numbers(t, [[Js.thousands(Js.num(card.get("hull"))), "your hull"], [str(int(Js.num(card.get("nav")))), "Navigation"]], 40)
	if hands > 0:
		_hands(t, card, 46.0)
	else:
		_words(t, "Nobody is seated for raids.", 21)


## In a Charter: everyone in the line side by side, then whoever can be asked.
func _line_up(v: VBoxContainer, members: Array) -> void:
	var h: HBoxContainer = _row(v, 10)
	for m: Dictionary in members:
		var card: Dictionary = Js.obj(m.get("card"))
		var lead: bool = m["key"] == _st.get("by")
		var c: VBoxContainer = _col(h, str(m.get("name", "")))
		var bust: Control = Avatar.bust(Js.obj(card.get("face")), 128.0)
		bust.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		c.add_child(bust)
		c.move_child(bust, 0)
		_under(c, "Your line" if lead and m["key"] == _mine() else ("Leads" if lead else ("You" if m["key"] == _mine() else "")))
		Side.picture(c, _ship(card), 66.0, 150.0)
		_under(c, "Hull %s, Nav %d" % [Js.thousands(Js.num(card.get("hull"))), int(Js.num(card.get("nav")))])
		_hands(c, card, 24.0)
		var on: On = On.new()
		on.ok = m.get("ready", false) == true or lead
		on.since = int(_ready_ms.get(m["key"], -100000))
		c.add_child(on)
	var dock: Vector2 = RaidTable.dock_of(str(_st.get("nodeId", "")))
	for w: Dictionary in Js.list(_st.get("crew")).slice(0, RaidTable.MAX_SEATS - members.size()):
		var c2: VBoxContainer = _col(h, str(w.get("name", "")))
		c2.alignment = BoxContainer.ALIGNMENT_CENTER
		_asked.append([_under(c2, invite_line(w, sea, dock, RaidTable.NEAR)), w])
		var state: String = str(w.get("state", ""))
		if str(w.get("can", "")) != "" or state in ["coming", "asked"]:
			continue
		var b: Side.Tag = _button(c2, "Ask again" if state == "no" else "Invite", func() -> void:
			Sound.plip()
			_act(["invite", w["key"]]), false, true)
		b.pressed.connect(func() -> void: b.disabled = true)


func _col(h: HBoxContainer, name: String) -> VBoxContainer:
	var c: VBoxContainer = VBoxContainer.new()
	c.custom_minimum_size = Vector2(176, 0)
	c.add_theme_constant_override("separation", 0)
	h.add_child(c)
	Side.fit(Side.give(Side.word(c, name, 25, Side.ink(true), true)), 164.0, 25, 16)
	return c


func _under(c: VBoxContainer, t: String) -> Label:
	var l: Label = Side.word(c, t, 19, Side.ink(true), true, "read", true)
	l.custom_minimum_size.x = 176
	return l


func _foot(v: VBoxContainer, members: Array, caller: bool) -> void:
	_field.gap(12, v)
	var counting: bool = not Js.obj(_st.get("count")).is_empty()
	if counting:
		# THE COUNT: 3, 2, 1, on every screen alike.
		var dial: Start.CountDial = Start.CountDial.new()
		dial.custom_minimum_size = Vector2(250, 60)
		dial.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		dial.secs = Js.num(Js.obj(_st["count"]).get("secs"))
		dial.start_ms = Start.count_start(_st, _count_seen)
		dial.words = "The line sails in"
		v.add_child(dial)
		return
	if table == null:
		_button(v, "Sail", func() -> void:
			sail.emit(_solo_tier)
			_close())
		return
	_status_l = Side.word(v, status_line(_st, _mine(), false, sea, RaidTable.dock_of(str(_st.get("nodeId", ""))), RaidTable.NEAR, "at the raid"), 24, Side.ink(true), true, "read", true)
	_field.gap(4, v)
	if caller:
		# Why it cannot go is said over it: a shut tier, or who is still to ready.
		var shut: String = str(Js.obj(_st.get("tiers")).get(_st.get("tier"), ""))
		var waiting: bool = members.any(func(m: Dictionary) -> bool: return m["key"] != _st.get("by") and not m.get("ready", false))
		_button(v, "Sail", func() -> void:
			Sound.horn()
			_act(["go"]), waiting or shut != "")
		if shut != "":
			_words(v, shut, 21)
		return
	var ready: bool = members.any(func(m: Dictionary) -> bool: return m["key"] == _mine() and m.get("ready", false))
	_button(v, "Not ready" if ready else "Ready", func() -> void: _act(["ready", not ready]), false, ready)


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
	for o: Array in _asked:
		if is_instance_valid(o[0]):
			(o[0] as Label).text = invite_line(o[1], sea, dock, RaidTable.NEAR)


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


# ── Its pieces ────────────────────────────────────────────────────────────────

## Ready, or not yet: the word, thumping on as it comes.
class On:
	extends Control
	var ok: bool = false
	var since: int = -100000

	func _init() -> void:
		custom_minimum_size = Vector2(0, 40)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_d: float) -> void:
		if Time.get_ticks_msec() - since < 500:
			queue_redraw()

	func _draw() -> void:
		var k: float = clampf(float(Time.get_ticks_msec() - since) / 220.0, 0.0, 1.0) if ok else 1.0
		var s: float = lerpf(1.7, 1.0, 1.0 - pow(1.0 - k, 3.0))
		var f: Font = Kit.font("title", 800)
		var t: String = "Ready" if ok else "Not ready"
		var px: int = 27 if ok else 22
		var at: Vector2 = Vector2(-f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2.0, 9.0)
		draw_set_transform(size / 2.0, 0.0, Vector2(s, s))
		draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 7, Color(Side.OUTLINE, k))
		draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(SideMenu.GOOD, k) if ok else Side.soft(true))
		draw_set_transform(Vector2.ZERO)


# The dive's entry (game/gauntlet_entry.gd) still seats its line in these two.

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
		var bg: Color = Paper.tone(BattleLook.LACQUER_HI).lightened(0.08 if hov else 0.0)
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
		BattleLook.draw_box(self, r, BattleLook.box(Paper.tone(BattleLook.LACQUER_HI), Color(1, 1, 1, 0.1 if ready else 0.07), 1, 14))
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


## A gold seal with a check: a tier beaten. Hollow and faint when not yet.
static func seal(ci: CanvasItem, c: Vector2, r: float, won: bool) -> void:
	if not won:
		ci.draw_arc(c, r, 0.0, TAU, 32, Color(1, 1, 1, 0.18), 1.2, true)
		return
	# Flat: a gold disc and a dark check (no highlight ring, no shadow).
	ci.draw_circle(c, r, BattleLook.GOLD.darkened(0.15))
	ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.42, 0), c + Vector2(-r * 0.1, r * 0.32), c + Vector2(r * 0.45, -r * 0.34)]), Color(0.18, 0.12, 0.05), maxf(1.6, r * 0.2), true)
