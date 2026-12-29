class_name HarbourLobby
extends Control
## THE HARBOR LOBBY (Godot port, the Charter slice): a new Charter's crew
## gathering before it sails. Four berths, filled as friends join and make
## their Charter captains; the founder invites (the Steam overlay) or reads out
## this machine's address (on the local network), and presses SET SAIL, which
## locks a hardcore roster for good. A crewmate waits for that. Either can leave.
##
## STARTING TOGETHER (Kong, 2026-10-11; it was plain text rows on the title's
## day paper, a card that jumped as crew came, the lock-in note shown to the
## founder alone, and Set Sail a one-frame cut):
##   THE BERTHS  four boats side by side on the title's daylight sea (no card
##               since 2026-12-28), each captain as they look, their name, and
##               where they are (Founder, Aboard, Ashore, Choosing a look). An
##               open berth is an empty boat. A new arrival sails in with a
##               soft plip. Nothing else on the screen moves for it.
##   READY       each crewmate has a Ready button under their own boat;
##               everyone else sees a Ready slip thump onto it. The founder's
##               button reads "Set Sail (2 of 3 ready)" and is pressable
##               whenever two berths are filled: the founder sails with whoever
##               is aboard, ready or not. A hardcore roster locks, a normal one
##               does not; which it is, is said to everyone.
##   CASTING OFF Set Sail starts CrewNet.CAST_OFF seconds of "Casting off" in
##               every harbor: the berths seal one by one with a small slip
##               (Sails, or Closed on a hardcore one's open berth), a bar fills, and it all
##               fades into the night; the sea then fades in with the
##               Charter's name on the water (charter_start.gd).

signal set_sail
signal leave

const Cards = preload("res://game/charter_cards.gd")
const Start = preload("res://game/charter_start.gd")
## One berth's room: fixed, so nothing jumps as crew arrive.
const BERTH: Vector2 = Vector2(330, 426)
const BOAT: float = 270.0
const SOFT: float = 0.78
## When each berth seals while casting off (seconds in), and when the card
## starts to fade into the night.
const SEAL_AT: float = 0.45
const SEAL_STEP: float = 0.55
const FADE_AT: float = 2.55

var net: CrewNet
var info: Dictionary = {}
var _slots: Array[Control] = []
## What each slot shows now (a row is rebuilt only when this changes).
var _sigs: Array[String] = ["", "", "", ""]
var _stamps: Array = [null, null, null, null]
var _sail: Side.Tag = null
var _ready_btn: Side.Tag = null
var _line: Label = null
var _out: Side.Tag
var _list: Array = []
## Who was aboard and who was ready when last shown (an arrival slides in, a
## new Ready thumps on); nothing animates on the first showing.
var _was_aboard: Dictionary = {}
var _was_ready: Dictionary = {}
var _shown_once: bool = false
## Escape asked once: the next Escape (or the button) leaves.
var _asking: bool = false
## Casting off: seconds since Set Sail (-1 until then), how many berths have
## sealed, the bar that fills and the night it all fades into.
var _cast_t: float = -1.0
var _sealed: int = 0
var _hair: Side.Level
var _night: ColorRect


func _ready() -> void:
	var v: VBoxContainer = Cards.page(self)
	Cards.title(v, str(info.get("name", "The Charter")), 84)
	Cards.say(v, "Hardcore. The crew gathers here before the Charter sails." if info.get("hardcore", false) else "The crew gathers here before the Charter sails.", 26)
	if net.hosting:
		if SteamLayer.up:
			Cards.gap(v, 8)
			Cards.button(v, "Invite friends", net.invite, true)
		else:
			# With its port (hosting takes the first free one of a few), so a
			# crewmate types exactly this.
			Cards.say(v, "Friends join from their title screen at %s" % net.address(), 26)
	Cards.gap(v, 16)
	var berths: HBoxContainer = Cards.row(v, 10)
	for i: int in Charter.BERTHS:
		var slot: Control = Control.new()
		slot.custom_minimum_size = BERTH
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		berths.add_child(slot)
		_slots.append(slot)
	# One line that says where things stand (who is ready, what Set Sail
	# does now, casting off), on both sides. Its text changes; its height not.
	_line = Cards.say(v, "", 28)
	_line.custom_minimum_size = Vector2(0, 38)
	# The casting off's bar, filling over CAST_OFF (unseen until then).
	_hair = Side.Level.on(v, 0.0)
	_hair.modulate.a = 0.0
	if net.hosting:
		_sail = Cards.button(v, "Set Sail", func() -> void:
			if _cast_t < 0.0:
				set_sail.emit())
		Cards.gap(v, 8)
	# Shown to everyone (it was the founder's alone).
	Cards.say(v, "Setting sail locks a hardcore crew for good. Nobody joins afterwards, and a crewmate who stops playing keeps their berth." if info.get("hardcore", false) else "A friend can still ask to join after you sail, while a berth is open. A crewmate who stops playing keeps theirs.", 22)
	_out = Cards.way_out(self, "Leave", func() -> void: leave.emit())
	# The night it fades into as the crew cast off.
	_night = ColorRect.new()
	_night.color = Color(0.02, 0.035, 0.05, 0.0)
	_night.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_night)
	net.roster_changed.connect(_show)
	net.casting_off.connect(_on_casting)
	_show(net.roster() if net.hosting else net.last_roster)
	if net.casting:
		_on_casting()
	if _sail != null:
		_sail.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("fish_back"):
		return
	get_viewport().set_input_as_handled()
	if _asking:
		leave.emit()
		return
	_asking = true
	Sound.plip()
	_out.text = "Leave the harbor?"
	_out.grab_focus()


# ── The berths ────────────────────────────────────────────────────────────────

## The four berths, each in its own fixed slot; only a slot whose captain,
## look, place or Ready changed is drawn again.
func _show(list: Array) -> void:
	if not is_inside_tree():
		return
	_list = list
	var aboard_now: Dictionary = {}
	var ready_now: Dictionary = {}
	for i: int in Charter.BERTHS:
		var m: Dictionary = list[i] if i < list.size() else {}
		var me: bool = not m.is_empty() and str(m.get("key", "")) == net.key
		var sig: String = "" if m.is_empty() else JSON.stringify([m.get("key"), m.get("name"), m.get("aboard"), m.get("founder"), m.get("look"), m.get("fresh", false), m.get("ready", false), me])
		if not m.is_empty():
			if m.get("aboard", false):
				aboard_now[m["key"]] = true
			if m.get("ready", false) and not m.get("founder", false):
				ready_now[m["key"]] = true
		if sig == _sigs[i] and _slots[i].get_child_count() > 0:
			continue
		_sigs[i] = sig
		var arrived: bool = _shown_once and not m.is_empty() and m.get("aboard", false) and not _was_aboard.has(m["key"])
		var readied: bool = _shown_once and not m.is_empty() and ready_now.has(m["key"]) and not _was_ready.has(m["key"])
		_fill(i, m, me, arrived, readied)
	_was_aboard = aboard_now
	_was_ready = ready_now
	_shown_once = true
	_say()


## One berth: the captain in their boat, or an empty one.
func _fill(i: int, m: Dictionary, me: bool, arrived: bool, readied: bool) -> void:
	var slot: Control = _slots[i]
	for c: Node in slot.get_children():
		slot.remove_child(c)
		c.queue_free()
	_stamps[i] = null
	if me:
		_ready_btn = null
	var filled: bool = not m.is_empty()
	var aboard: bool = m.get("aboard", false) == true
	var col: VBoxContainer = VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", -2)
	slot.add_child(col)
	var pic: Control = Cards.afloat(col, Js.obj(m.get("look")) if filled else { "color": "default", "boat": "mahogany", "empty": true }, BOAT)
	if not aboard:
		pic.modulate.a = 0.5
	if not filled:
		Side.word(col, "Open", 32, Color(Side.ink(true), SOFT), true)
		Side.word(col, "Waiting for a friend", 23, Color(Side.ink(true), SOFT), true, "read")
		_end_mark(i, slot, false)
		return
	Side.fit(Side.word(col, str(m.get("name", "")), 36, Side.ink(true), true), BERTH.x - 20.0, 36, 20)
	var where: String = "Founder" if m.get("founder", false) else ("Choosing a look" if m.get("fresh", false) else ("Aboard" if aboard else "Ashore"))
	Side.word(col, where + (", and you" if me else ""), 23, Side.ink(true), true, "read")
	# Your own Ready button, or the slip others see.
	if me and not m.get("founder", false):
		var on: bool = m.get("ready", false) == true
		Cards.gap(col, 8)
		_ready_btn = Cards.button(col, "Ready!" if on else "Ready up", func() -> void:
			if _cast_t >= 0.0:
				return
			Sound.plip()
			net.harbour_ready(not on), on)
		_ready_btn.tooltip_text = "Press again to stand down." if on else "Tell %s you are ready to sail." % net.founder_name()
		_ready_btn.disabled = _cast_t >= 0.0
		if _sail == null:
			_ready_btn.grab_focus.call_deferred()
	else:
		_end_mark(i, slot, m.get("ready", false) == true and not m.get("founder", false), readied)
	if arrived:
		_slide_in(col)


## Over the boat: a Ready slip (thumping on if `fresh`), else room for the
## casting off's seal.
func _end_mark(i: int, slot: Control, ready: bool, fresh: bool = false) -> void:
	var st: Start.Stamp = Start.Stamp.new()
	st.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	st.offset_top = BOAT * 0.68
	st.offset_bottom = st.offset_top + 52.0
	st.visible = ready
	slot.add_child(st)
	_stamps[i] = st
	if ready and fresh:
		st.thump()
	if _cast_t >= 0.0 and i < _sealed:
		_seal_stamp(i, true)


## A new arrival sails in from the right with a soft plip.
func _slide_in(row: Control) -> void:
	row.modulate.a = 0.0
	Sound.plip()
	await get_tree().process_frame
	if not is_instance_valid(row):
		return
	var goal: float = row.position.x
	row.position.x = goal + 90.0
	var tw: Tween = row.create_tween().set_parallel(true)
	Motion.ease_rise(tw, row, "position:x", goal, 0.6)
	Motion.ease_fade(tw, row, "modulate:a", 1.0, 0.22)


## The one line: who is ready, what Set Sail does now, or casting off.
func _say() -> void:
	if _line == null:
		return
	var cname: String = str(info.get("name", "The Charter"))
	if _cast_t >= 0.0:
		_line.text = "Casting off. %s sets sail." % cname
		_line.add_theme_color_override("font_color", Paper.NIGHT_GOLD)
		return
	var filled: int = 0
	var aboard: int = 0
	var ready: int = 0
	var unready: Array = []
	var founder: String = net.founder_name()
	var me_ready: bool = false
	for m: Dictionary in _list:
		filled += 1
		if m.get("aboard", false):
			aboard += 1
			if m.get("ready", false):
				ready += 1
			else:
				unready.append("you" if str(m.get("key", "")) == net.key else str(m.get("name", "")))
		if str(m.get("key", "")) == net.key:
			me_ready = m.get("ready", false) == true
	_line.add_theme_color_override("font_color", Side.ink(true))
	if net.hosting:
		if _sail != null:
			_sail.text = "Set Sail (%d of %d ready)" % [ready, aboard]
			_sail.disabled = filled < 2
			_sail.tooltip_text = "A Charter sails with at least two captains." if filled < 2 else ""
		if filled < 2:
			_line.text = "A Charter sails with at least two captains."
		elif unready.is_empty():
			_line.text = "Everyone aboard is ready."
		else:
			var who: String = BattleLook.join_names(unready)
			_line.text = "%s %s not ready. You can sail anyway, and everyone with a berth sails." % [who.left(1).to_upper() + who.substr(1), "is" if unready.size() == 1 else "are"]
	else:
		_line.text = ("Ready. Waiting on %s to set sail." % founder) if me_ready else ("Waiting on %s to set sail. Ready up when you are." % founder)


# ── Casting off ───────────────────────────────────────────────────────────────

func _on_casting() -> void:
	if _cast_t >= 0.0:
		return
	_cast_t = 0.0
	_sealed = 0
	if _sail != null:
		_sail.text = "Casting off"
		_sail.disabled = true
		_sail.release_focus()
	if _ready_btn != null and is_instance_valid(_ready_btn):
		_ready_btn.disabled = true
	Sound.bell()
	_say()


func _process(delta: float) -> void:
	if _cast_t < 0.0:
		return
	_cast_t += delta
	_hair.modulate.a = 1.0
	_hair.set_to(_cast_t / CrewNet.CAST_OFF)
	# The berths seal one by one, a small stamp each.
	while _sealed < Charter.BERTHS and _cast_t >= SEAL_AT + SEAL_STEP * _sealed:
		_seal_stamp(_sealed, false)
		_sealed += 1
	if _cast_t >= FADE_AT and _night.color.a == 0.0:
		var tw: Tween = _night.create_tween()
		tw.tween_property(_night, "color:a", 1.0, CrewNet.CAST_OFF - FADE_AT + 0.15).set_trans(Tween.TRANS_SINE)


## Berth i seals: Sails on a filled one (ready or not, it sails), Closed on an
## open one, which goes quiet.
func _seal_stamp(i: int, quiet: bool) -> void:
	var filled: bool = i < _list.size()
	# A normal Charter's open berth stays open: a friend can ask for it at sea.
	if not filled and not info.get("hardcore", false):
		return
	if _stamps[i] == null or not is_instance_valid(_stamps[i]):
		# Your own boat (its Ready button): the button gives way to the seal.
		if _ready_btn != null and is_instance_valid(_ready_btn) and filled and str(_list[i].get("key", "")) == net.key:
			_ready_btn.visible = false
		var s2: Start.Stamp = Start.Stamp.new()
		s2.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		s2.offset_top = BOAT * 0.68
		s2.offset_bottom = s2.offset_top + 52.0
		_slots[i].add_child(s2)
		_stamps[i] = s2
	var stamp: Start.Stamp = _stamps[i]
	stamp.visible = true
	stamp.word = "Sails" if filled else "Closed"
	stamp.ink = Paper.NIGHT_GOLD if filled else Side.soft(true)
	if quiet:
		stamp.queue_redraw()
	else:
		stamp.thump()
	if not filled:
		_slots[i].modulate.a = 0.55
