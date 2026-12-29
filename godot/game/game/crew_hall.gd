class_name CrewHall
extends Control
## THE CREW HALL. Opened by mooring at the Crew Hall in the anchorage. A menu
## with no panel (game/side.gd; Kong, 2026-12-28): a dark field down the left
## with the rooms as plain words and the open room as a list; whoever or
## whatever is picked stands large on the sea, with the one thing to do.
##   RECRUIT  who is looking for work, and the notices held. A recruit picked
##            shows how they stand against your best of their class, and Hire;
##            hired, they fly to the word Roster. Posting a notice is a moment
##            of its own (game/crew_pull.gd): the field goes, three sealed cards
##            turn on the open sea, and the list comes back with them in it.
##   ROSTER   your crew, highest level first: their skins, a name (once),
##            Dismiss.
##   HALL     the building: every tier built, and the next with its price.
##   BUNKS    who is training, and the two upgrades (game/hall_bunks.gd).
##   TRUNK    skin vouchers, and every crew skin, a line for each crewmate.
##   BOOK     every crewmate in the game; the ones not met are dark shapes.
## Hiring onto a full roster turns the list, right there, into who to let go
## (weakest first). Every change is Crew.*, through the rules (core/crew.gd).

signal closed

const RARITY_NAMES: Array = ["Common", "Rare", "Epic", "Legendary"]
const FIELD_W: float = 760.0
const UP: Color = Color(0.62, 0.92, 0.66)
const DOWN: Color = Color(1.0, 0.64, 0.54)
## How long the three faces stay up before the list comes back (a press is
## sooner): long enough for their lines to be read.
const FACES_S: float = 2.6


## A crew rarity (1-4: Common, Rare, Epic, Legendary) in THE rarity table
## (Kit.RARITY; crew skip "uncommon", so they key in by name).
static func rarity_color(rar: int) -> Color:
	return Kit.rarity(String(RARITY_NAMES[clampi(rar, 1, 4) - 1]))


var session: Session
var room: String = "recruit"
## Moored at the Crew Hall (the building's rooms are shown only there; from
## the expedition row it is the roster and the board).
var at_hall: bool = true
var _state: Dictionary = {}
var _skins: Dictionary = {}
## What stands on the sea, and what kind of thing it is: board, roster,
## notice, skin, voucher, book, tier, bunk, ladder, offer.
var _pick: Dictionary = {}
var _pick_kind: String = ""
## The list turned over to a question: { "kind": "release", "c" } (who to let
## go for this recruit) or { "kind": "train", "slot", "hours" }; {} for none.
var _ask: Dictionary = {}
var _field: Side.Field
var _right: Control
var _list: VBoxContainer
var _scroll: ScrollContainer
var _status: Label
## The picture standing on the sea (it flies when a recruit is hired).
var _art: Control
var _roster_tab: Side.Say
## Where each room's list was scrolled to (a redraw keeps it).
var _keep: Dictionary = {}
var _drawn: String = ""
var _busy: bool = false
var _refocus: bool = false
## THE PULL (game/crew_pull.gd): the cards turning, up only for the moment.
const Pull = preload("res://game/crew_pull.gd")
var _stage: Pull.Stage
var _stage_left: float = 0.0
var _reveal_mode: String = ""
var _pulling: bool = false
var _count_label: Label
var _next_board_at: float = 0.0
## POST ALL: the notices still to post after the board on show, and how many
## the run started with (for "board 2 of 5").
var _queue: Array = []
var _queue_total: int = 0
var _next_btn: Side.Tag
## A hired recruit in the air (nothing else acts meanwhile).
var _flying: bool = false
## The board each captain last saw, by uid: a free board that came in since
## plays the light reveal (for the life of the game; a fresh start just shows it).
static var _seen_boards: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.make()
	set_meta("night_root", true)
	Side.sea(self)
	_right = Side.open_side(self, FIELD_W)
	_field = Side.Field.new(FIELD_W, true)
	add_child(_field)
	_field.come_in()
	resized.connect(_place_stage)
	_load()


func close() -> void:
	if Motion.closing(self):
		return
	closed.emit()
	Motion.dismiss(self)


## Back: out of a question first, then out of the hall.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fish_back"):
		get_viewport().set_input_as_handled()
		if not _ask.is_empty():
			_end_ask()
			return
		close()


func _load() -> void:
	var r: Variant = await session.act("getCrewState")
	var k: Variant = await session.act("skinsState")
	session.persist()
	if r is Dictionary:
		_state = r
	if k is Dictionary:
		_skins = k
	# A picked hand is redrawn from the fresh roster (its skin may have changed).
	if not is_inside_tree() or Motion.closing(self):
		return
	if _pick_kind == "roster":
		for m: Dictionary in Js.list(_state.get("roster")):
			if m["id"] == _pick.get("id"):
				_pick = m
	_draw_room()


## A crew action: the new state, or its refusal as a toast; then redraw.
func _act(op: String, args: Array) -> Dictionary:
	if _busy:
		return {}
	_busy = true
	var r: Variant = await session.act(op, args)
	_busy = false
	session.persist()
	var res: Dictionary = r if r is Dictionary else {}
	if res.has("error"):
		_note(str(res["error"]))
	elif res.has("state"):
		_state = res["state"]
	return res


## A refusal (or, good, a plain word), along the top of the sea.
func _note(text: String, good: bool = false) -> void:
	if _status != null and is_instance_valid(_status):
		Paper.say(_status, text, UP if good else DOWN)


# ── The field ──────────────────────────────────────────────────────────────────

func _draw_room() -> void:
	if _scroll != null and is_instance_valid(_scroll):
		_keep[_drawn] = _scroll.scroll_vertical
	for holder: Control in [_field.col, _right]:
		for c: Node in holder.get_children():
			holder.remove_child(c)
			c.queue_free()
	_art = null
	_count_label = null
	_next_btn = null
	_scroll = null
	if room in ["hall", "bunks"] and not at_hall:
		room = "recruit"
	var top: VBoxContainer = _field.pad(4)
	Side.word(top, "Crew Hall", 66, Side.ink(true))
	_room_words(top)
	_field.gap(14)
	var l: Dictionary = _field.list()
	_list = l["box"]
	_scroll = l["scroll"]
	_drawn = room + str(_ask.get("kind", ""))
	_status = Side.give(Side.word(null, "", 21, UP, true, "read"))
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_status.modulate.a = 0.0
	var bar: HBoxContainer = Side.top_bar(_right, close)
	bar.add_child(_status)
	bar.move_child(_status, 0)
	match str(_ask.get("kind", "")):
		"release":
			_release_list()
		"train":
			_bunks().train_list()
		_:
			match room:
				"recruit":
					_recruit_room()
				"roster":
					_roster_room()
				"trunk":
					_trunk_room()
				"book":
					_book_room()
				"bunks":
					_bunks().build()
				_:
					_hall_room()
	_scroll.set_deferred("scroll_vertical", int(_keep.get(_drawn, 0)))
	_show_pick()
	_refocus = false


## The rooms, as words; the one open is underlined, one with something waiting
## has a dot.
func _room_words(top: VBoxContainer) -> void:
	var rooms: Array = [["recruit", "Recruit"], ["roster", "Roster"]]
	if at_hall:
		var ready_n: bool = false
		for k: String in Js.obj(_state.get("bunkTerms")):
			var tm: Dictionary = _state["bunkTerms"][k]
			ready_n = ready_n or Bunks.stint_done(tm["since"], Clock.now_ms(), float(tm["cap"]))
		for m: Dictionary in Js.list(_state.get("roster")):
			ready_n = ready_n or m.get("pendingTrait") != null
		rooms.append(["hall", "Hall"])
		rooms.append(["bunks", "Bunks", ready_n])
	var waiting: int = 0
	for kv: Variant in Js.obj(_skins.get("vouchers")):
		waiting += int(Js.num(_skins["vouchers"][kv]))
	rooms.append(["trunk", "Trunk", waiting > 0])
	if _state.has("crewSeen"):
		rooms.append(["book", "Book"])
	var row: HFlowContainer = _field.tabs(top, rooms, room, func(k: Variant) -> void:
		if _pulling or _flying or (room == k and _ask.is_empty()):
			return
		room = str(k)
		_pick = {}
		_pick_kind = ""
		_ask = {}
		_draw_room())
	for b: Side.Say in row.get_children():
		if b.get_meta("key") == "roster":
			_roster_tab = b


func _bunks() -> HallBunks:
	var hb: HallBunks = HallBunks.new()
	hb.hall = self
	_list.add_child(hb)
	return hb


## A sentence at the top of a list.
func _says(t: String) -> Label:
	var v: VBoxContainer = _field.pad(0, _list)
	var l: Label = Side.word(v, t, 23, Side.soft(true), false, "read", true)
	_field.gap(12, _list)
	return l


func _heading(t: String) -> void:
	_field.gap(20, _list)
	Side.word(_field.pad(0, _list), t, 32, Side.ink(true))
	_field.gap(6, _list)


## A line of the list that, pressed, stands its thing on the sea.
## shine: how rare, as the light behind its picture (Side.shine).
func _line(h: float, kind: String, what: Dictionary, on: bool, tex: Texture2D, name: String, sub: String = "", right: String = "", shine: String = "") -> Side.Row:
	var r: Side.Row = Side.line(_field, _list, h, on, tex, name, sub, right)
	if shine != "" and r.has_meta("pic"):
		Side.shine(r.get_meta("pic") as Control, shine, on)
	r.pressed.connect(func() -> void:
		if _pulling or _flying:
			return
		_pick = what
		_pick_kind = kind
		_refocus = true
		Rumble.tap(8)
		_draw_room())
	if on and _refocus:
		r.grab_focus.call_deferred()
	return r


func _picked(kind: String, key: String, v: Variant) -> bool:
	return _pick_kind == kind and _pick.get(key) == v


## Nothing of these kinds picked yet: this one is.
func _pick_first(kinds: Array, kind: String, what: Dictionary) -> void:
	if not kinds.has(_pick_kind) or _pick.is_empty():
		_pick = what
		_pick_kind = kind


static func rare_name(c: Dictionary) -> String:
	return str(RARITY_NAMES[clampi(int(Js.num(c.get("rarity"))), 1, 4) - 1])


## How rare a crewmate looks: their own rarity, or that of the skin they wear.
func _shine_of(c: Dictionary) -> String:
	var skin: Dictionary = _worn(c) if c.has("xp") else {}
	return Skins.tier_of(skin) if not skin.is_empty() else rare_name(c)


## Who they are in two words: "Common Anchor".
func _kind_words(c: Dictionary) -> String:
	var cls: Dictionary = Crew.class_of(str(c.get("slug", "")))
	return ("%s %s" % [RARITY_NAMES[clampi(int(Js.num(c.get("rarity"))), 1, 4) - 1], cls.get("name", "")]).strip_edges()


# ── Recruit ────────────────────────────────────────────────────────────────────

func _recruit_room() -> void:
	var board: Array = Js.list(_state.get("board"))
	var open: Array = board.filter(func(b: Dictionary) -> bool: return b["recruited"] != true)
	if _pick_kind == "notice" and int(Js.num(Js.obj(_state.get("notices")).get(_pick.get("id")))) <= 0:
		_pick = {}
	if _pick_kind == "board":
		var had: Variant = _pick.get("id")
		_pick = {}
		for b: Dictionary in board:
			if b.get("id") == had:
				_pick = b
	if not open.is_empty():
		_pick_first(["board", "notice"], "board", open[0])
	elif not board.is_empty():
		_pick_first(["board", "notice"], "board", board[0])
	var every: float = Js.num(Crew.port().get("boardEveryMs"))
	_next_board_at = 0.0
	if every > 0.0:
		var off: float = Js.num(Crew.port().get("boardOffsetMs"))
		_next_board_at = off + (floor((Clock.now_ms() - off) / every) + 1.0) * every
	_count_label = _says("")
	_count_label.set_meta("lead", ["Nobody left looking for work.", "One hand looking for work.", "Two hands looking for work.", "Three hands looking for work."][clampi(open.size(), 0, 3)])
	_tick_countdown()
	for c: Dictionary in board:
		var gone: bool = c.get("recruited") == true
		var r: Side.Row = _line(100.0, "board", c, _picked("board", "id", c.get("id")), _thumb(str(c.get("filename", ""))), str(c.get("name", "")), _kind_words(c), "Aboard" if gone else ("New face" if c.get("isNew") == true else ""), "" if gone else rare_name(c))
		if gone:
			(r.get_meta("pic") as Control).modulate.a = 0.4
	_notices()
	_post_all_bar()
	_reveal(board)


## THE REVEAL: a notice just posted plays the pull; a free board the captain
## has not seen yet (it came in at sunrise, the room open or shut) plays the
## light version; anything else is simply there.
func _reveal(board: Array) -> void:
	var ids: String = ",".join(PackedStringArray(board.map(func(c: Dictionary) -> String: return str(c.get("id")))))
	var uid: String = str(session.uid)
	var mode: String = _reveal_mode
	if mode == "" and _seen_boards.has(uid) and _seen_boards[uid] != ids and not board.is_empty():
		mode = "light"
	_seen_boards[uid] = ids
	_reveal_mode = ""
	if mode == "":
		return
	var src: String = str((board[0] as Dictionary).get("source", "free")) if not board.is_empty() else "free"
	_drop_stage()
	_stage = Pull.Stage.new(str(Js.obj(Crew.notice_defs().get(src)).get("name", "Tavern Notice")))
	add_child(_stage)
	for c: Dictionary in board:
		var cd: Pull.Card = Pull.Card.new(c, Skipper.tex("card-arts/%s.webp" % str(c.get("filename", "")).get_basename()))
		var lk: Array = Pull.Fan.look(src)
		cd.back = lk[0]
		cd.wax = lk[1]
		cd.dress(c.get("isNew") == true, Crew.quip(str(c.get("slug", ""))))
		_stage.add_card(cd)
	_place_stage()
	_field.visible = false
	_right.visible = false
	_pulling = true
	_stage.finished.connect(func() -> void:
		_pulling = false
		_stage_left = FACES_S)
	_stage.run.call_deferred(mode)


## The cards in the middle of the screen, as large as they fit.
func _place_stage() -> void:
	if _stage == null or not is_instance_valid(_stage):
		return
	var sc: float = minf(1.35, minf((size.x - 80.0) / _stage.custom_minimum_size.x, (size.y - 60.0) / _stage.custom_minimum_size.y))
	_stage.size = _stage.custom_minimum_size
	_stage.scale = Vector2.ONE * sc
	_stage.position = (size - _stage.size * sc) / 2.0


func _drop_stage() -> void:
	if _stage != null and is_instance_valid(_stage):
		_stage.queue_free()
	_stage = null
	_stage_left = 0.0


## The faces seen: the cards go and the list comes back, the best of the three
## standing on the sea.
func _settle() -> void:
	var st: Pull.Stage = _stage
	_stage = null
	_stage_left = 0.0
	var tw: Tween = st.create_tween()
	Motion.ease_exit(tw, st, "modulate:a", 0.0, 0.2)
	tw.tween_callback(st.queue_free)
	var best: Dictionary = {}
	for c: Dictionary in Js.list(_state.get("board")):
		if best.is_empty() or Js.num(c.get("rarity")) > Js.num(best.get("rarity")):
			best = c
	_pick = best
	_pick_kind = "board"
	_field.visible = true
	_right.visible = true
	_draw_room()
	_field.come_in()
	_right.modulate.a = 0.0
	Motion.ease_fade(_right.create_tween(), _right, "modulate:a", 1.0, 0.25)
	if _next_btn != null and is_instance_valid(_next_btn):
		_next_btn.grab_focus()


func _roster_full() -> bool:
	return Js.list(_state.get("roster")).size() >= int(Js.num(_state.get("capacity")))


## HOW A RECRUIT STACKS UP: against your best hand of the same class (the
## most Power, Dodge and Fortune together, as they would sail today), stat by
## stat as this recruit would sign on. { cls, best ({} with none aboard),
## best_st, mine }; {} for a recruit with no class.
func _compare(c: Dictionary) -> Dictionary:
	var slug: String = str(c.get("slug", ""))
	var cls: Dictionary = Crew.class_of(slug)
	if cls.is_empty():
		return {}
	var by: Dictionary = Js.obj(Crew.t().get("classBySlug"))
	var want: Variant = by.get(slug)
	var best: Dictionary = {}
	var best_st: Dictionary = {}
	var best_sum: float = -1.0
	for m: Dictionary in Js.list(_state.get("roster")):
		if by.get(str(m.get("slug", ""))) != want:
			continue
		var st: Dictionary = Crew.leveled_stats(m)
		var sum: float = float(st["power"]) + float(st["dodge"]) + float(st["fortune"])
		if sum > best_sum:
			best = m
			best_st = st
			best_sum = sum
	var mine: Dictionary = Crew.leveled_stats({ "power": c.get("power"), "dodge": c.get("dodge"), "fortune": c.get("fortune"), "xp": c.get("startXp", 0.0), "effects": Js.list(c.get("effects")) })
	return { "cls": cls, "best": best, "best_st": best_st, "mine": mine }


## The countdown to the free board, on the sea's clock.
func _tick_countdown() -> void:
	if _count_label == null or not is_instance_valid(_count_label):
		return
	var t: String = "New faces each day."
	if _next_board_at > 0.0:
		t = "New faces at sunrise, %s." % Pull.sea_left(_next_board_at - Clock.now_ms(), Js.num(Crew.port().get("boardEveryMs")))
	_count_label.text = "%s %s" % [_count_label.get_meta("lead", ""), t]


func _process(delta: float) -> void:
	if _stage_left > 0.0:
		_stage_left -= delta
		if _stage_left <= 0.0:
			_settle()
			return
	if _count_label == null or not is_instance_valid(_count_label) or room != "recruit":
		return
	_tick_countdown()
	# Sunrise with the room open: the rules fill the fresh free board on the
	# next read, and the room shows it coming in.
	if _next_board_at > 0.0 and Clock.now_ms() >= _next_board_at and not _busy and not _pulling and not _flying and _stage == null:
		_next_board_at = 0.0
		_load()


## A press or a key while the cards are up: every card left turns at once;
## with them all turned, on to the list.
func _input(event: InputEvent) -> void:
	if _stage == null or not is_instance_valid(_stage) or _stage.torn:
		return
	var press: bool = false
	if event is InputEventMouseButton:
		press = (event as InputEventMouseButton).pressed
	elif event is InputEventKey:
		press = (event as InputEventKey).pressed and not (event as InputEventKey).echo
	elif event is InputEventJoypadButton:
		press = (event as InputEventJoypadButton).pressed
	if not press:
		return
	get_viewport().set_input_as_handled()
	if _pulling and _stage.revealing:
		_stage.skip()
	elif _stage_left > 0.0:
		_settle()


## THE NOTICES (port rules, core/crew.gd): a line for each kind, held or not.
func _notices() -> void:
	var defs: Dictionary = Crew.notice_defs()
	if defs.is_empty():
		return
	_heading("Post a notice")
	var held: Dictionary = Js.obj(_state.get("notices"))
	var total: int = 0
	for id: Variant in defs:
		var n: int = int(Js.num(held.get(id)))
		total += maxi(0, n)
		var r: Side.Row = _line(84.0, "notice", { "id": id }, _picked("notice", "id", id), null, str(defs[id]["name"]), "", "×%d" % n if n > 0 else "None")
		var fan: Pull.Fan = Pull.Fan.new(str(id), false)
		fan.custom_minimum_size = Vector2(86, 0)
		r.get_child(0).add_child(fan)
		r.get_child(0).move_child(fan, 0)
		if n <= 0:
			r.modulate.a = 0.6
	# POST ALL: three or more held, and no run already on.
	if total >= 3 and _queue.is_empty():
		_field.gap(8, _list)
		var pa: Side.Say = Side.Say.new("Post all %d, one after another" % total, 21, Side.ink(true), Side.ink(true))
		pa.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		pa.pressed.connect(_post_all)
		_field.pad(0, _list).add_child(pa)


## A notice on the sea: its three sealed cards, and the odds in numbers.
func _notice_side(v: VBoxContainer) -> void:
	var id: String = str(_pick["id"])
	var d: Dictionary = Crew.notice_defs()[id]
	var n: int = int(Js.num(Js.obj(_state.get("notices")).get(id)))
	var faces: int = int(Crew.t()["dailyRecruits"])
	var h: float = get_viewport_rect().size.y * 0.42
	var fan: Pull.Fan = Pull.Fan.new(id, true)
	fan.custom_minimum_size = Vector2(h * 1.3, h)
	fan.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(fan)
	_field.gap(18, v)
	_title(v, str(d["name"]))
	var odds: Array = []
	for o: Array in [["posts bring an Epic", 3], ["bring a Legendary", 4]]:
		var ch: float = Pull.board_chance(Js.list(d.get("weights")), int(o[1]), faces)
		if ch > 0.0:
			odds.append([Pull.one_in(ch), o[0]])
	var within: int = int(Js.num(Js.obj(_state.get("pity")).get("within")))
	Side.numbers(v, odds)
	if within > 0:
		_field.gap(4, v)
		var of: int = int(Js.num(Js.obj(_state.get("pity")).get("after"))) + 1
		Side.pips(v, of - within, of, true)
		_words(v, "The next one is a sure Epic" if within == 1 else "The gold one is a sure Epic", 24)
	_field.gap(16, v)
	if n <= 0:
		_words(v, "%s." % Pull.found_in(id), 25)
		return
	var b: Side.Tag = Side.Tag.new("Post it")
	b.pressed.connect(func() -> void:
		_queue = []
		_queue_total = 0
		_pull(id))
	v.add_child(b)


## POST ALL, while a run is on: which board this is, Next board, Stop.
func _post_all_bar() -> void:
	if _queue.is_empty():
		return
	var row: HBoxContainer = _field.foot()
	var nb: Side.Tag = Side.Tag.new("Next board, %d left" % _queue.size(), true, true)
	nb.pressed.connect(func() -> void:
		if _pulling or _busy or _queue.is_empty():
			return
		_pull(str(_queue.pop_front())))
	row.add_child(nb)
	_next_btn = nb
	var stop: Side.Tag = Side.Tag.new("Stop here", true, true, true)
	stop.pressed.connect(func() -> void:
		_queue = []
		_queue_total = 0
		_draw_room())
	row.add_child(stop)
	Side.give(Side.word(row, "Board %d of %d" % [_queue_total - _queue.size(), _queue_total], 21, Side.soft(true), false, "read")).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


## Every notice held, in the order the rules list them, one board after
## another (the rules are unchanged: each is one postNotice).
func _post_all() -> void:
	if _pulling or _busy:
		return
	var held: Dictionary = Js.obj(_state.get("notices"))
	var q: Array = []
	for id: Variant in Crew.notice_defs():
		for i: int in int(Js.num(held.get(id))):
			q.append(str(id))
	if q.is_empty():
		return
	_queue_total = q.size()
	var first: String = q.pop_front()
	_queue = q
	_pull(first)


## THE PULL: the field goes off to the left while the notice posts; the fresh
## board comes in sealed on the open sea and turns (Pull.Stage.run). The rules'
## board is the board shown. before_reveal is for tests/shot.gd and the trailer
## only (to set the board up for a picture before it is shown).
func _pull(id: String, before_reveal: Callable = Callable()) -> void:
	if _pulling or _busy or _flying:
		return
	_pulling = true
	_stage_left = 0.0
	_pick = {}
	_pick_kind = ""
	var off: Tween
	if _stage != null and is_instance_valid(_stage):
		off = _stage.tear_down()
	else:
		off = create_tween().set_parallel()
		Motion.ease_exit(off, _field, "position:x", -_field.w - 60.0, 0.24)
		Motion.ease_exit(off, _right, "modulate:a", 0.0, 0.18)
		Sound.whoosh()
	var r: Dictionary = await _act("postNotice", [id])
	if off.is_running():
		await off.finished
	_drop_stage()
	_field.position.x = 0.0
	_right.modulate.a = 1.0
	if not r.has("state"):
		_pulling = false
		_field.visible = true
		_right.visible = true
		_draw_room()
		if r.has("error"):
			_note(str(r["error"]))
		return
	Rumble.buzz([0, 30, 30, 60])
	if before_reveal.is_valid():
		await before_reveal.call()
		var s: Variant = await session.act("getCrewState")
		if s is Dictionary:
			_state = s
	_reveal_mode = "pull"
	_draw_room()


## HIRE: the rules sign them, then the moment: the painting on the sea lifts
## and flies to the word Roster.
func _sign(c: Dictionary) -> void:
	if _pulling or _busy or _flying:
		return
	# A full roster: choose who to let go, right here, then sign.
	if _roster_full():
		_open_release(c)
		return
	var r: Dictionary = await _act("recruitCrew", [c["id"]])
	if str(r.get("error", "")) == "Roster full":
		_open_release(c)
		return
	if not r.has("state"):
		return
	if room == "recruit" and _ask.is_empty() and _picked("board", "id", c.get("id")) and _art != null and _roster_tab != null and _roster_tab.is_inside_tree():
		_fly_aboard(_art)
		return
	_sign_on_moment(str(c.get("name", "")), rarity_color(clampi(int(Js.num(c.get("rarity"))), 1, 4)))
	_pick = {}
	_draw_room()


## The painting goes aboard: a small lift, then along an arc, shrinking, into
## the word Roster, which pops as they land.
func _fly_aboard(art: Control) -> void:
	_flying = true
	var g: Rect2 = art.get_global_rect()
	art.get_parent().remove_child(art)
	_right.visible = false
	add_child(art)
	art.global_position = g.position
	art.size = g.size
	art.pivot_offset = g.size / 2.0
	Sound.chest(false)
	Rumble.buzz([0, 30, 40, 70])
	var from: Vector2 = art.position + Vector2(0, -18)
	var to: Vector2 = art.position + _roster_tab.get_global_rect().get_center() - g.get_center()
	var bend: Vector2 = (from + to) / 2.0 + Vector2(0, -120)
	var tw: Tween = art.create_tween()
	Motion.ease_rise(tw, art, "position", from, 0.18)
	Motion.ease_rise(tw.parallel(), art, "scale", Vector2.ONE * 1.06, 0.18)
	tw.tween_interval(0.12)
	tw.tween_method(func(u: float) -> void:
		art.position = from.lerp(bend, u).lerp(bend.lerp(to, u), u), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(art, "scale", Vector2.ONE * 0.08, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(art, "modulate:a", 0.0, 0.14).set_delay(0.42)
	tw.parallel().tween_callback(func() -> void: Sound.whoosh()).set_delay(0.05)
	tw.tween_callback(func() -> void:
		art.queue_free()
		_landed())


## Landed: the next one looking for work stands up, and the word Roster pops.
func _landed() -> void:
	_flying = false
	_pick = {}
	_right.visible = true
	_draw_room()
	_note("%d of %d aboard." % [Js.list(_state.get("roster")).size(), int(Js.num(_state.get("capacity")))], true)
	Sound.plip()
	Rumble.tap(10)
	var tab: Side.Say = _roster_tab
	await get_tree().process_frame
	if not is_instance_valid(tab):
		return
	tab.pivot_offset = tab.size / 2.0
	var tw: Tween = tab.create_tween()
	Motion.ease_rise(tw, tab, "scale", Vector2.ONE * 1.25, 0.1)
	Motion.ease_pop(tw, tab, "scale", Vector2.ONE, 0.28)


# ── Roster full: who to let go ─────────────────────────────────────────────────

## THE CHOOSER (Kong, 2026-10-10): the list becomes the roster, weakest first
## (level, then rarity, then their stats together); letting one go (the
## dismiss rule, pressed twice to be sure) signs the recruit waiting.
func _open_release(c: Dictionary) -> void:
	_ask = { "kind": "release", "c": c }
	_pick = {}
	_pick_kind = ""
	_draw_room()


func _end_ask() -> void:
	var was: Dictionary = _ask
	_ask = {}
	_pick = was.get("c", {})
	_pick_kind = "board" if was.has("c") else ""
	if was.get("kind") == "train":
		_pick = { "slot": was["slot"] }
		_pick_kind = "bunk"
	_draw_room()


## The way back out of a question, at the foot of the field.
func _ask_foot(t: String) -> void:
	var keep: Side.Tag = Side.Tag.new(t, true, true, true)
	keep.pressed.connect(_end_ask)
	_field.foot().add_child(keep)


func _release_list() -> void:
	var c: Dictionary = _ask["c"]
	_says("Your roster is full. Let someone go to hire %s. It is for good. Weakest first." % str(c.get("name", "")))
	var roster: Array = Js.list(_state.get("roster")).duplicate()
	roster.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var la: int = Crew.level(Js.num(a.get("xp")))
		var lb: int = Crew.level(Js.num(b.get("xp")))
		if la != lb:
			return la < lb
		if float(a["rarity"]) != float(b["rarity"]):
			return float(a["rarity"]) < float(b["rarity"])
		return Js.num(a.get("power")) + Js.num(a.get("dodge")) + Js.num(a.get("fortune")) < Js.num(b.get("power")) + Js.num(b.get("dodge")) + Js.num(b.get("fortune")))
	if not roster.is_empty():
		_pick_first(["release"], "release", roster[0])
	for m: Dictionary in roster:
		_hand_line(m, "release")
	_ask_foot("Keep everyone")


func _release_side(v: VBoxContainer) -> void:
	var m: Dictionary = _pick
	_hand_words(v, m, 0.4)
	_field.gap(16, v)
	var b: Side.Tag = Side.Tag.new("Let %s go" % str(m.get("name", "")))
	b.pressed.connect(func() -> void:
		if b.get_meta("armed", false) != true:
			b.set_meta("armed", true)
			b.text = "For good? Press again"
			b.queue_redraw()
			return
		_release_and_sign(m, _ask["c"]))
	v.add_child(b)


## Release one (the rules' dismiss, which refuses a hand at sea, on a trawl
## or in a bunk), then sign the recruit waiting.
func _release_and_sign(m: Dictionary, c: Dictionary) -> void:
	if _busy:
		return
	var r: Dictionary = await _act("dismissCrew", [m["id"]])
	if r.has("error") or not r.has("state"):
		return
	_ask = {}
	_pick = c
	_pick_kind = "board"
	_draw_room()
	_sign(c)


# ── Roster ─────────────────────────────────────────────────────────────────────

func _hand_line(c: Dictionary, kind: String) -> void:
	_line(76.0, kind, c, _picked(kind, "id", c.get("id")), _thumb(str(c.get("filename", ""))), str(c.get("name", "")), _kind_words(c), "Level %d" % Crew.level(Js.num(c.get("xp"))), _shine_of(c))


func _roster_room() -> void:
	var roster: Array = Js.list(_state.get("roster"))
	if roster.is_empty():
		_says("Nobody aboard yet. Hire someone from Recruit.")
		_pick = {}
		return
	Side.along(_field.pad(0, _list), "Aboard", roster.size(), Js.num(_state.get("capacity")))
	_pick_first(["roster"], "roster", roster[0])
	for c: Dictionary in roster:
		_hand_line(c, "roster")


## Picture, name, who they are, and their three numbers. against: the numbers
## of the hand they are set beside ({} for nobody).
func _hand_words(v: VBoxContainer, c: Dictionary, tall: float, against: Dictionary = {}, line: String = "") -> void:
	_picture(v, str(c.get("filename", "")), tall, _worn(c) if c.has("xp") else {}, null, _shine_of(c))
	_title(v, str(c.get("name", "")))
	_words(v, line if line != "" else "%s, level %d" % [_kind_words(c), Crew.level(Js.num(c.get("xp")))], 26)
	_figures(v, _stats_of(c), against)


static func _stats_of(c: Dictionary) -> Dictionary:
	return Crew.leveled_stats({ "power": c.get("power"), "dodge": c.get("dodge"), "fortune": c.get("fortune"), "xp": c.get("xp", c.get("startXp", 0.0)), "effects": Js.list(c.get("effects")) })


func _roster_side(v: VBoxContainer) -> void:
	var c: Dictionary = _pick
	_hand_words(v, c, 0.32)
	_trait_words(v, c)
	var cls: Dictionary = Crew.class_of(str(c.get("slug", "")))
	if not cls.is_empty():
		var now_m: Dictionary = {}
		for m: Dictionary in cls["milestones"]:
			if Crew.level(Js.num(c.get("xp"))) >= int(m["unlockLevel"]):
				now_m = m
		_words(v, str(now_m["desc"]) if not now_m.is_empty() else str(cls["blurb"]), 21)
	_skin_row(v, c)
	_field.gap(8, v)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	if c.get("nickname") == null:
		var field: LineEdit = Side.write(30, "Give them a name, once")
		row.add_child(field)
		var nb: Side.Tag = Side.Tag.new("Name", true, true, true)
		nb.pressed.connect(func() -> void:
			var r: Dictionary = await _act("renameCrew", [c["id"], field.text])
			if r.has("state"):
				for m: Dictionary in Js.list(_state.get("roster")):
					if m["id"] == c["id"]:
						_pick = m
				_draw_room())
		row.add_child(nb)
	var dis: Side.Tag = Side.Tag.new("Dismiss", true, true, true)
	dis.pressed.connect(func() -> void:
		if dis.get_meta("armed", false) != true:
			dis.set_meta("armed", true)
			dis.text = "For good? Press again"
			dis.queue_redraw()
			return
		var r: Dictionary = await _act("dismissCrew", [c["id"]])
		if r.has("state"):
			_pick = {}
			_draw_room())
	row.add_child(dis)


## The skins this crewmate owns, the plain one first; press one to wear it.
func _skin_row(v: VBoxContainer, c: Dictionary) -> void:
	var slug: String = str(c.get("slug", ""))
	var owned: Array = Js.list(_skins.get("owned"))
	var kins: Array = Skins.for_slug(slug).filter(func(k: Dictionary) -> bool: return owned.has(k["id"]))
	if kins.is_empty():
		return
	var opts: Array = [{ "id": null, "filename": str(c.get("baseFilename", "")), "name": "Plain" }]
	opts.append_array(kins)
	_strip(v, opts, Js.obj(_skins.get("equipped")).get(slug), owned, func(k: Dictionary) -> void: _equip(slug, k["id"]))


## Small pictures in a line on the sea, the one that counts on a cream slip.
func _strip(v: VBoxContainer, kins: Array, cur: Variant, owned: Array, on_pick: Callable) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	for k: Dictionary in kins:
		var on: bool = k["id"] == cur
		var b: Side.Row = Side.Row.new(_field, 72.0, on, false, 80.0)
		b.tooltip_text = str(k["name"])
		var pic: TextureRect = Side.picture(b, _thumb(str(k["filename"])), 0.0)
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
		if k["id"] != null and not owned.has(k["id"]):
			Kit.grey(pic)
		elif k["id"] != null:
			Side.shine(pic, Skins.tier_of(k), on)
		if not on:
			b.pressed.connect(func() -> void: on_pick.call(k))
		row.add_child(b)


# ── The hall ───────────────────────────────────────────────────────────────────

func _hall_room() -> void:
	var tier: int = int(Js.num(_state.get("hallTier")))
	var nxt: Dictionary = Crew.next_hall(tier)
	_says("Room for %d aboard." % int(Js.num(_state.get("capacity"))))
	_pick_first(["tier"], "tier", { "tier": tier })
	for t: int in range(1, tier + (1 if nxt.is_empty() else 2)):
		var right: String = "Yours" if t == tier else ("" if t < tier else "%s ⟡" % Js.thousands(float(nxt["cost"])))
		_line(96.0, "tier", { "tier": t }, _picked("tier", "tier", t), Skipper.tex("crew/hall_%d.png" % t), str(Crew.hall_def(t)["name"]), "Next" if t > tier else "", right)
	if nxt.is_empty():
		_field.gap(14, _list)
		_says("The hall is built as far as it goes.")


func _tier_side(v: VBoxContainer) -> void:
	var tier: int = int(Js.num(_state.get("hallTier")))
	var t: int = int(_pick["tier"])
	var def: Dictionary = Crew.hall_def(t)
	_picture(v, "", 0.46, {}, Skipper.tex("crew/hall_%d.png" % t))
	_title(v, str(def["name"]))
	_words(v, str(def["flavor"]), 25)
	var per: int = int(Rules.data()["crew"]["capacity"]["perHallTier"])
	Side.numbers(v, [["+%d" % (per * (t - 1)), "Crew"], [int(def["bunks"]), "Bunk" if int(def["bunks"]) == 1 else "Bunks"]])
	if t <= tier:
		return
	var gate_name: String = "Fishing" if Crew.port().get("navFromFishing") == true else "Navigation"
	_field.gap(12, v)
	var met: bool = Js.num(_state.get("navLevel")) >= float(def["minNav"])
	var b: Side.Tag = Side.Tag.new("Build it for %s ⟡" % Js.thousands(float(def["cost"])) if met else "Needs %s %d" % [gate_name, int(def["minNav"])])
	b.disabled = not met or Js.num(_state.get("doubloons")) < float(def["cost"])
	b.pressed.connect(func() -> void:
		var r: Dictionary = await _act("upgradeCrewHall", [])
		if r.has("state"):
			Sound.chest(true)
			Rumble.buzz([0, 40, 30, 60])
			_draw_room())
	v.add_child(b)


# ── The Book ───────────────────────────────────────────────────────────────────

## Every crewmate in the game: the crew species (content/cards.json) the rules
## give a rarity, by rarity then name.
static func book_cards() -> Array:
	var out: Array = Crew.cards().filter(func(cd: Dictionary) -> bool: return Crew.group_for(str(cd.get("slug", ""))) > 0)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ga: int = Crew.group_for(str(a["slug"]))
		var gb: int = Crew.group_for(str(b["slug"]))
		if ga != gb:
			return ga < gb
		return Crew.display_name(str(a["slug"]), str(a["name"])) < Crew.display_name(str(b["slug"]), str(b["name"])))
	return out


func _book_met() -> int:
	var seen: Array = Js.list(_state.get("crewSeen"))
	return book_cards().filter(func(cd: Dictionary) -> bool: return seen.has(float(cd["id"]))).size()


## A crewmate as the book holds them (the hand's fields the detail reads).
func _book_entry(cd: Dictionary) -> Dictionary:
	var slug: String = str(cd["slug"]).to_lower()
	return {
		"cardId": float(cd["id"]), "slug": slug, "name": Crew.display_name(slug, str(cd["name"])), "filename": str(cd.get("filename", "")),
		"rarity": float(Crew.group_for(slug)), "met": Js.list(_state.get("crewSeen")).has(float(cd["id"])),
		"signed": Js.list(_state.get("crewSigned")).has(float(cd["id"])),
	}


func _book_room() -> void:
	var all: Array = book_cards()
	var signed_n: int = all.filter(func(cd: Dictionary) -> bool: return Js.list(_state.get("crewSigned")).has(float(cd["id"]))).size()
	Side.along(_field.pad(0, _list), "Met", _book_met(), all.size())
	Side.along(_field.pad(0, _list), "Hired", signed_n, all.size())
	for cd: Dictionary in all:
		var e: Dictionary = _book_entry(cd)
		var met: bool = e["met"] == true
		_pick_first(["book"], "book", e)
		var r: Side.Row = _line(72.0, "book", e, _picked("book", "cardId", e["cardId"]), _thumb(str(e["filename"])), str(e["name"]) if met else "Not met yet", _kind_words(e) if met else RARITY_NAMES[clampi(int(e["rarity"]), 1, 4) - 1], "Hired" if e["signed"] == true else "", rare_name(e) if met else "")
		if not met:
			(r.get_meta("pic") as Control).modulate = Color(0.0, 0.0, 0.0, 0.55)


func _book_side(v: VBoxContainer) -> void:
	var e: Dictionary = _pick
	var met: bool = e["met"] == true
	_picture(v, str(e["filename"]), 0.46, {}, null, rare_name(e) if met else "")
	if not met:
		_art.modulate = Color(0.0, 0.02, 0.03, 0.8)
		_title(v, "Not met yet")
		var how: String = "Any board may bring them, the free one at sunrise or a posted notice."
		if int(e["rarity"]) >= 4:
			how = "A Legendary only answers a posted notice."
			if Crew.legendary_locked(str(e["slug"]), Js.list(session.profile().get("legendary_unlocks"))):
				how += " The campaign has yet to bring this one within reach."
		_words(v, how, 25)
		return
	_title(v, str(e["name"]))
	_words(v, _kind_words(e), 26)
	var line: String = Crew.quip(str(e["slug"]))
	if line != "":
		_words(v, "\u201C%s\u201D" % line, 27)
	var cls: Dictionary = Crew.class_of(str(e["slug"]))
	if not cls.is_empty():
		_words(v, str(cls["blurb"]), 22)


# ── The Trunk ──────────────────────────────────────────────────────────────────

const TIER_NAMES: Dictionary = { "rare": "Rare", "epic": "Epic", "legendary": "Legendary", "chase": "Chase" }


func _trunk_room() -> void:
	var owned: Array = Js.list(_skins.get("owned"))
	var eq: Dictionary = Js.obj(_skins.get("equipped"))
	for kind: String in Skins.KINDS:
		var d: Dictionary = Skins.kind_def(kind)
		var n: int = int(Js.num(Js.obj(_skins.get("vouchers")).get(kind)))
		if n > 0:
			_pick_first(["voucher", "skin"], "voucher", { "kind": kind })
		var r: Side.Row = _line(72.0, "voucher", { "kind": kind }, _picked("voucher", "kind", kind), Skipper.tex(str(d.get("art", ""))), str(d.get("name", kind)), "", "%d to open" % n if n > 0 else "None held")
		if n <= 0:
			r.modulate.a = 0.6
	_heading("Skins, %d of %d" % [owned.size(), int(Js.num(_skins.get("total")))])
	# A line for each crewmate, the Legendaries first.
	var slugs: Array = []
	for k: Dictionary in Skins.all():
		if not slugs.has(k["slug"]):
			slugs.append(k["slug"])
	slugs.sort_custom(func(a: String, b: String) -> bool:
		var ta: int = int(Skins.for_slug(a)[0].get("crewTier", 1))
		var tb: int = int(Skins.for_slug(b)[0].get("crewTier", 1))
		return ta > tb if ta != tb else a < b)
	for slug: String in slugs:
		var kins: Array = Skins.for_slug(slug)
		var got: Array = kins.filter(func(k: Dictionary) -> bool: return owned.has(k["id"]))
		# Its face: the skin worn, else one owned, else the first, in grey.
		var face: Dictionary = got[0] if not got.is_empty() else kins[0]
		for k: Dictionary in got:
			if k["id"] == eq.get(slug):
				face = k
		_pick_first(["voucher", "skin"], "skin", face)
		var r: Side.Row = _line(72.0, "skin", face, _picked("skin", "slug", slug), _thumb(str(face["filename"])), Crew.display_name(slug, slug.capitalize()), "", "%d of %d" % [got.size(), kins.size()], "" if got.is_empty() else Skins.tier_of(face))
		if got.is_empty():
			Kit.grey(r.get_meta("pic") as TextureRect)


func _voucher_side(v: VBoxContainer) -> void:
	var kind: String = str(_pick["kind"])
	var d: Dictionary = Skins.kind_def(kind)
	var n: int = int(Js.num(Js.obj(_skins.get("vouchers")).get(kind)))
	_picture(v, "", 0.36, {}, Skipper.tex(str(d.get("art", ""))))
	_title(v, str(d.get("name", kind)))
	var w: Dictionary = Js.obj(d.get("weights"))
	var odds: Array = []
	for tier: String in Skins.ROLLS:
		if float(w.get(tier, 0.0)) > 0.0:
			var pc: float = float(w[tier])
			odds.push_front([pc / 100.0, TIER_NAMES[tier]])
	_field.gap(6, v)
	Side.shares(v, odds)
	_words(v, "1 Legendary in %d is a chase skin, one that moves." % int(round(1.0 / maxf(0.01, Skins.chase_share()))), 22)
	_field.gap(16, v)
	if n <= 0:
		_words(v, str(d.get("from", "")), 24)
		return
	var b: Side.Tag = Side.Tag.new("Open it")
	b.pressed.connect(func() -> void: _open_voucher(kind))
	v.add_child(b)


func _open_voucher(kind: String) -> void:
	if _busy:
		return
	_busy = true
	var r: Variant = await session.act("openSkinVoucher", [kind])
	session.persist()
	_busy = false
	var res: Dictionary = r if r is Dictionary else {}
	if res.has("error"):
		_note(str(res["error"]))
		return
	if res.has("doubloons"):
		Sound.chest(false)
		_note("Every skin is already yours. The voucher pays %s ⟡." % Js.thousands(float(res["doubloons"])), true)
		_load()
		return
	var show: SkinReveal = SkinReveal.play(self, res)
	show.done.connect(func() -> void:
		_pick = res["skin"]
		_pick_kind = "skin"
		_load())


func _skin_side(v: VBoxContainer) -> void:
	var k: Dictionary = _pick
	var owned: Array = Js.list(_skins.get("owned"))
	var have: bool = owned.has(k["id"])
	var slug: String = str(k["slug"])
	var worn: bool = Js.obj(_skins.get("equipped")).get(slug) == k["id"]
	var crew_name: String = Crew.display_name(slug, slug.capitalize())
	_picture(v, str(k["filename"]), 0.4, k if have else {}, null, Skins.tier_of(k) if have else "")
	if not have:
		Kit.grey(_art as TextureRect)
	_title(v, "%s %s" % [k["name"], crew_name])
	_words(v, "%s skin" % TIER_NAMES[Skins.tier_of(k)], 26)
	_words(v, str(k.get("blurb", "")), 22)
	_field.gap(6, v)
	_strip(v, Skins.for_slug(slug), k["id"], owned, func(o: Dictionary) -> void:
		_pick = o
		_draw_room())
	_field.gap(10, v)
	if not have:
		_words(v, "Not found yet. A skin voucher can open to it.", 23)
	elif not Js.list(_skins.get("crewSlugs")).has(slug):
		_words(v, "Yours. It waits here for the day you hire %s." % crew_name, 23)
	else:
		var b: Side.Tag = Side.Tag.new("Take it off" if worn else "Put it on")
		b.pressed.connect(func() -> void: _equip(slug, null if worn else k["id"]))
		v.add_child(b)


func _equip(slug: String, id: Variant) -> void:
	if _busy:
		return
	_busy = true
	var r: Variant = await session.act("equipCrewSkin", [slug, id])
	session.persist()
	_busy = false
	if r is Dictionary and (r as Dictionary).has("error"):
		_note(str(r["error"]))
		return
	Sound.seal(false)
	Rumble.tap(12)
	_load()


## The skin a crew member wears ({} for the plain card).
func _worn(c: Dictionary) -> Dictionary:
	return Skins.by_id(Js.obj(_skins.get("equipped")).get(str(c.get("slug", ""))))


func _thumb(filename: String) -> Texture2D:
	return Skipper.tex("card_thumbs/%s.png" % filename.get_basename()) if filename != "" else null


# ── On the sea ─────────────────────────────────────────────────────────────────

## Whatever is picked, large on the sea.
func _show_pick() -> void:
	if _pick.is_empty():
		return
	var v: VBoxContainer = Side.show_col(_right)
	match _pick_kind:
		"board":
			_board_side(v)
		"roster":
			_roster_side(v)
		"release":
			_release_side(v)
		"notice":
			_notice_side(v)
		"tier":
			_tier_side(v)
		"skin":
			_skin_side(v)
		"voucher":
			_voucher_side(v)
		"book":
			_book_side(v)
		_:
			for hb: Node in _list.get_children():
				if hb is HallBunks:
					(hb as HallBunks).side(v)


## A RECRUIT: how they stand beside your best of their class, and Hire.
func _board_side(v: VBoxContainer) -> void:
	var c: Dictionary = _pick
	var cmp: Dictionary = _compare(c)
	var best: Dictionary = Js.obj(cmp.get("best"))
	var line: String = _kind_words(c)
	if not cmp.is_empty() and best.is_empty():
		line += "\nYour first %s" % str((cmp["cls"] as Dictionary).get("name", ""))
	_hand_words(v, c, 0.42, cmp if not best.is_empty() else {}, line)
	_trait_words(v, c)
	_field.gap(14, v)
	if c.get("recruited") == true:
		_words(v, "Already aboard.", 27)
		return
	var b: Side.Tag = Side.Tag.new("Hire %s" % str(c.get("name", "")))
	b.pressed.connect(func() -> void: _sign(c))
	v.add_child(b)
	if _roster_full():
		_words(v, "Your roster is full. You will choose who to let go.", 21)


func _trait_words(v: VBoxContainer, c: Dictionary) -> void:
	var tl: String = Crew.trait_label(Js.list(c.get("effects")))
	if tl != "":
		_words(v, "%s: %s to their stats." % [tl, Crew.trait_effect(Js.list(c.get("effects")))], 23)


## The painting, whole, `tall` of the screen's height; skin: its effect with it.
func _picture(v: VBoxContainer, filename: String, tall: float, skin: Dictionary = {}, tex: Texture2D = null, shine: String = "") -> void:
	var h: float = get_viewport_rect().size.y * tall
	var p: TextureRect = Side.picture(v, tex if tex != null else Skipper.tex("card-arts/%s.webp" % filename.get_basename()), h, h * 1.25)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	Side.shine(p, shine, false, true, Color(str(skin["color"])) if skin.has("color") and skin.get("chase", false) else null)
	if not skin.is_empty():
		ChaseFx.over(p, skin, true)
	_art = p


func _title(v: VBoxContainer, t: String) -> void:
	Side.fit(Side.word(v, t, 68, Side.ink(true), true), _right.size.x - 70.0, 68, 36)


func _words(v: VBoxContainer, t: String, px: int) -> void:
	if t != "":
		Side.word(v, t, px, Side.ink(true), true, "read", true)


## POWER, DODGE, FORTUNE; against: under each, how much more or less than that
## hand's.
func _figures(v: VBoxContainer, st: Dictionary, against: Dictionary) -> void:
	var three: Array = [["power", "Power"], ["dodge", "Dodge"], ["fortune", "Fortune"]]
	if against.is_empty():
		Side.numbers(v, three.map(func(s2: Array) -> Array: return [int(st[s2[0]]), s2[1]]))
		return
	# Beside the best you have of their kind: bars, and a mark for each.
	var b: Side.Beside = Side.Beside.new()
	b.each = three.map(func(s2: Array) -> Array: return [s2[1], float(st[s2[0]]), float((against["best_st"] as Dictionary)[s2[0]])])
	b.face = _thumb(str((against["best"] as Dictionary).get("filename", "")))
	b.who = "%s, your best %s" % [str((against["best"] as Dictionary).get("name", "")), str((against["cls"] as Dictionary).get("name", ""))]
	v.add_child(b)


# ── Kept for other menus ───────────────────────────────────────────────────────

## Something waiting behind a tab: a small CHOSEN dot at its top right.
## Public: the Chart Room's tabs wear the same dot.
static func notice_dot(b: Control) -> void:
	var d: Control = Control.new()
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d.draw.connect(func() -> void: d.draw_circle(Vector2(d.size.x - 5.0, 7.0), 3.0, Paper.CHOSEN))
	b.add_child(d)


## THE ART TILE'S FEEL (Paper.Tile's): the art swells a little under the
## pointer or the pad's focus, a press squeezes (Kit.tap), and a pad can reach
## it (its focus ring: CHOSEN on the night paper; pass the inked gold, Kit.ink
## (Kit.GOLD), on the day's).
static func art_hover(b: Button, pic: Control, ring: Color = Paper.CHOSEN) -> void:
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_stylebox_override("focus", UiTheme.focus_ring(Kit.R_SMALL, ring))
	var grow: Callable = func(on: bool) -> void:
		if not is_instance_valid(pic) or (on and b.disabled):
			return
		pic.pivot_offset = pic.size / 2.0
		Motion.ease_rise(pic.create_tween(), pic, "scale", Vector2.ONE * (1.06 if on else 1.0), 0.15)
	b.mouse_entered.connect(func() -> void: grow.call(true))
	b.mouse_exited.connect(func() -> void: grow.call(false))
	b.focus_entered.connect(func() -> void: grow.call(true))
	b.focus_exited.connect(func() -> void: grow.call(false))
	Kit.tap(b)


## THE INKED RING (Paper.ring) round the chosen art, filling `holder`.
static func ring_over(holder: Control) -> void:
	var r: Control = Control.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.draw.connect(func() -> void: Paper.ring(r, r.size / 2.0, r.size * Vector2(0.48, 0.5)))
	holder.add_child(r)


## SIGNING ON IS A MOMENT (the web's SignOnMoment): the name blooms up in
## the middle in their rarity's colour with a ring breaking out behind it.
func _sign_on_moment(name: String, col: Color) -> void:
	Sound.chest(false)
	Rumble.buzz([0, 30, 40, 70])
	var layer: Control = Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	var t: Array = [0.0]
	# No ring or disc behind it (Kong, 2026-10-05: they "look so cheap"): the
	# words alone over a soft dark band, so they read on anything.
	layer.draw.connect(func() -> void:
		var c: Vector2 = layer.size / 2.0
		var u: float = clampf(t[0] / 1.7, 0.0, 1.0)
		var a: float = minf(1.0, u * 6.0) * (1.0 - smoothstep(0.75, 1.0, u))
		layer.draw_texture_rect(FxSheet.glow(), Rect2(c - Vector2(520, 90), Vector2(1040, 180)), false, Color(0, 0, 0, 0.55 * a)))
	var l: Label = Kit.text(layer, name if name.ends_with("!") else "%s is aboard!" % name, "hero", Paper.NIGHT_INK)
	l.add_theme_color_override("font_shadow_color", Color(col.darkened(0.5), 0.9))
	l.add_theme_constant_override("shadow_outline_size", 14)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	l.offset_left = -400
	l.offset_right = 400
	l.offset_top = -30
	l.offset_bottom = 30
	l.pivot_offset = Vector2(400, 30)
	# The name starts unseen and blooms in with its band (words: no BACK).
	l.scale = Vector2(0.85, 0.85)
	l.modulate.a = 0.0
	var tw: Tween = layer.create_tween().set_parallel()
	tw.tween_method(func(v: float) -> void:
		t[0] = v
		layer.queue_redraw(), 0.0, 1.7, 1.7)
	Motion.ease_fade(tw, l, "modulate:a", 1.0, Motion.WORD_IN)
	Motion.ease_rise(tw, l, "scale", Vector2.ONE, 0.35)
	Motion.ease_exit(tw, l, "modulate:a", 0.0, 0.4).set_delay(1.3)
	tw.chain().tween_callback(layer.queue_free)
