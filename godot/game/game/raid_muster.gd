class_name RaidMuster
extends Control
## THE RAID CALL on the sea (a Charter's raid together, game/raid_table.gd):
## when a captain calls a raid, everyone in the line gets its entry screen
## (game/ready_screen.gd); everyone else aboard sees a small banner at the top
## (who is forming which raid, who is in) with Join, lit only near the raid.
## When the line sails, every captain in it is taken to the fight. The banner
## never blocks the sea under it.

var sea: Sea
var _card: Pane
## The banner's holder (what fades in and out).
var _holder: Control = null
var _body: VBoxContainer
var _last: Dictionary = {}
var _opened_seq: int = -1
var _screen: ReadyScreen = null
var _join: Button = null
var _rang: Array = [-1]
## The invite's own buttons (On my way far off, Join near), swapped by _tick.
var _inv: Dictionary = {}
## When a fight screen of this table last left (a rejoin never reopens one
## that is closing, or one that just closed).
var _stage_left_ms: int = -100000


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.make()
	if RaidTable.live != null:
		RaidTable.live.changed.connect(_on_table)
		if not RaidTable.live.state.is_empty():
			_on_table(RaidTable.live.state)


func _my_key() -> String:
	return sea.net.key if sea.net != null else ""


func _member(st: Dictionary) -> bool:
	return Js.list(st.get("members")).any(func(m: Dictionary) -> bool: return m["key"] == _my_key())


func _on_table(st: Dictionary) -> void:
	_last = st
	match str(st.get("phase", "")):
		"muster":
			if _member(st):
				_close()
				# In the line: the entry screen.
				if _screen == null or not is_instance_valid(_screen) or Motion.closing(_screen):
					_screen = ReadyScreen.new()
					_screen.sea = sea
					_screen.table = RaidTable.live
					_screen.my_key = _my_key()
					sea._hud.hold_for(_screen)
					sea._hud_layer.add_child(_screen)
			else:
				_paint(st)
		"playing":
			_close()
			# The line has formed: a captain in it goes to the fight.
			if _member(st) and int(Js.num(st.get("seq"))) != _opened_seq and Js.list(st.get("ev")).any(func(e: Dictionary) -> bool: return e["t"] == "begin"):
				_opened_seq = int(Js.num(st.get("seq")))
				sea.open_coop_battle(st, _my_key())
			else:
				_back_in(st)
		"idle", "done":
			if str(st.get("result", "")) == "called off" and _card != null:
				sea._hud.toast("The raid was called off.")
			_close()
			RaidMuster.end_left_open(sea, RaidTable.live, st)
		_:
			_close()
			_back_in(st)


## BACK IN THE LINE (the walkthrough, 2026-10-11: a crewmate whose game
## dropped mid-raid was seated again by the founder but sat on the open sea,
## the line waiting on a captain with no screen). Any in-fight state for a
## line this captain is still in (not fled, sunk or gone), with no fight
## screen up for it: the fight opens where it stands.
func _back_in(st: Dictionary) -> void:
	if not st.has("b") or not _member(st) or Js.obj(st.get("gone")).has(_my_key()):
		return
	# Ending (the last round playing out, or a result in): nothing to go back to.
	if str(st.get("after", "")) == "end" or str(st.get("result", "")) != "":
		return
	for s: Dictionary in Js.list(Js.obj(st["b"]).get("seats")):
		if s.get("key") == _my_key() and (s.get("fled", false) or s.get("sunk", false)):
			return
	if RaidMuster.stage_up(sea, RaidTable.live) or Time.get_ticks_msec() - _stage_left_ms < 4000:
		return
	_opened_seq = int(Js.num(st.get("seq")))
	sea.open_coop_battle(st, _my_key())
	var bs: BattleStage = RaidMuster.stage_of(sea, RaidTable.live)
	if bs != null:
		bs.rejoin = true
		bs.tree_exiting.connect(func() -> void: _stage_left_ms = Time.get_ticks_msec())


## The fight screen up for this table on this sea (even one closing), or null.
static func stage_of(sea: Sea, table: Node) -> BattleStage:
	if sea == null or table == null:
		return null
	for c: Node in sea._hud_layer.get_children():
		if c is BattleStage and (c as BattleStage).table == table:
			return c
	return null


static func stage_up(sea: Sea, table: Node) -> bool:
	return stage_of(sea, table) != null


## The table has finished but a screen of it is still up and has not begun
## to end (a moment it was waiting on held it): it ends after a grace, so the
## sea (and the crew's "diving · depth 3" under this captain's name) moves on.
static func end_left_open(sea: Sea, table: Node, st: Dictionary) -> void:
	var bs: BattleStage = stage_of(sea, table)
	if bs == null or bs._ended:
		return
	var won: bool = str(st.get("result", "")) in ["won", "banked"]
	# By its id: the screen has nearly always gone by then.
	var id: int = bs.get_instance_id()
	bs.get_tree().create_timer(6.0).timeout.connect(func() -> void:
		var late: BattleStage = instance_from_id(id) as BattleStage if is_instance_id_valid(id) else null
		if late != null and not late._ended:
			late._gone = true
			late._end(won))


## An invite to this captain on the banner: who is asking, and (far off) On
## my way (the place pinned on the compass, a road to it on the water: they
## sail there themselves) or (near) Join, with Not now either way. A chime the
## first time it arrives. Returns { go, join } for the caller's tick to swap
## by distance (the walkthrough, 2026-10-11: all three showed at once, and a
## toast repeated the banner over it).
static func invite_block(body: VBoxContainer, st: Dictionary, my_key: String, by: String, what: String, sea: Sea, op: String, pin_id: String, rang: Array, join_label: String = "Join") -> Dictionary:
	var inv: String = str(Js.obj(st.get("invites")).get(my_key, ""))
	if inv == "":
		return {}
	var out: Dictionary = {}
	if inv == "asked":
		if int(rang[0]) != int(Js.num(st.get("seq"))):
			rang[0] = int(Js.num(st.get("seq")))
			Sound.bell()
		Kit.text(body, "%s wants you in the line for %s." % [by, what], "body_strong", Kit.GOLD, true)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		body.add_child(row)
		var go: Button = Kit.button("On my way", "primary")
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		go.pressed.connect(func() -> void:
			go.disabled = true
			await sea.session.act(op, ["answer", true])
			if sea._compass != null:
				sea._compass.pinned = pin_id)
		row.add_child(go)
		out["go"] = go
		var jn: Button = Kit.button(join_label, "primary")
		jn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		jn.visible = false
		jn.pressed.connect(func() -> void:
			jn.disabled = true
			var r: Variant = await sea.session.act(op, ["join", { "x": sea._boat.position.x, "y": sea._boat.position.y }])
			if r is Dictionary and (r as Dictionary).has("error"):
				jn.disabled = false
				sea._hud.toast(str(r["error"])))
		row.add_child(jn)
		out["join"] = jn
		var no: Button = Kit.button("Not now", "secondary")
		no.pressed.connect(func() -> void:
			no.disabled = true
			sea.session.act(op, ["answer", false]))
		row.add_child(no)
	elif inv == "coming":
		Kit.text(body, "On your way. It is pinned on your compass.", "small", Kit.GOLD, true)
	return out


## The banner going: it fades away (fade = false: freed at once, for a
## repaint that puts the next one straight in its place).
func _close(fade: bool = true) -> void:
	_join = null
	_inv = {}
	if _holder != null and is_instance_valid(_holder):
		if fade:
			Motion.note_out(_holder)
		else:
			_holder.queue_free()
	_holder = null
	if _card != null:
		_card = null


func _paint(st: Dictionary) -> void:
	# A repaint swaps in place; a banner that was not up arrives (Motion.note_in).
	var was_up: bool = _holder != null and is_instance_valid(_holder)
	_close(false)
	var raid: Dictionary = Battle.raid_def(str(st["raidId"]))
	var node: Dictionary = Campaign.node(str(st["nodeId"]))
	var spec: Dictionary = Kit.modal(Kit.GOLD, 18)
	spec["night"] = true
	var holder: Control = Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	holder.offset_left = -270
	holder.offset_right = 270
	holder.offset_top = 96
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_holder = holder
	if not was_up:
		Motion.note_in(holder)
	_card = Kit.pane(holder, spec)
	_card.custom_minimum_size = Vector2(540, 0)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	_card.add_child(_body)
	var mine: bool = st.get("by") == _my_key()
	var by: String = ""
	var names: Array = []
	for m: Dictionary in Js.list(st.get("members")):
		names.append(str(m["name"]))
		if m["key"] == st.get("by"):
			by = str(m["name"])
	Kit.text(_body, "%s is forming a raid" % by, "small", Dossier.SOFT)
	Kit.text(_body, str(raid.get("raidTitle", node.get("label", "A raid"))), "title")
	Kit.text(_body, "In the line: %s  ·  %d of %d seats" % [", ".join(PackedStringArray(names)), names.size(), RaidTable.MAX_SEATS], "small", Dossier.SOFT, true)
	_inv = invite_block(_body, st, _my_key(), by, str(raid.get("raidTitle", "a raid")), sea, "raidTable", "muster", _rang, "Join the raid")
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_body.add_child(row)
	# Asked: the invite's own Join (near) or On my way (far) stands in for it.
	if _inv.is_empty() and Js.list(st.get("members")).size() < RaidTable.MAX_SEATS:
		var jn: Button = Kit.button("Join the raid", "primary")
		jn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_join = jn
		jn.pressed.connect(func() -> void:
			var r: Variant = await sea.session.act("raidTable", ["join", { "x": sea._boat.position.x, "y": sea._boat.position.y }])
			if r is Dictionary and r.has("error"):
				sea._hud.toast(str(r["error"])))
		row.add_child(jn)
	Pane.set_night(_card, true)
	_tick()


func _process(_delta: float) -> void:
	_tick()


func _tick() -> void:
	if _last.is_empty() or str(_last.get("phase", "")) != "muster":
		return
	var at: bool = sea._boat.position.distance_to(RaidTable.dock_of(str(_last["nodeId"]))) <= RaidTable.NEAR
	# Join lights only near the raid.
	if _join != null and is_instance_valid(_join):
		# The line counting down to sail (STARTING TOGETHER) takes nobody more.
		var counting: bool = not Js.obj(_last.get("count")).is_empty()
		_join.disabled = not at or counting
		_join.text = "The line is casting off" if counting else ("Join the raid" if at else "Sail to the raid to join")
	invite_swap(_inv, at)


## The invite's buttons by distance: near, Join; far, On my way.
static func invite_swap(inv: Dictionary, at: bool) -> void:
	if inv.is_empty():
		return
	var go: Variant = inv.get("go")
	var jn: Variant = inv.get("join")
	if go is Button and is_instance_valid(go):
		(go as Button).visible = not at
	if jn is Button and is_instance_valid(jn):
		(jn as Button).visible = at
