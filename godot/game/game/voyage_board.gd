class_name VoyageBoard
extends SideMenu
## THE CHARTERHOUSE'S VOYAGE BOARD (Godot port of DailyVoyagePanel; core/
## voyages.gd). The board is a chart (game/voyage_chart.gd): the routes inked on
## it, who sails in a tray below, and beside it the route picked, what it pays,
## how long it takes, how it tends to go and what it risks, and Set sail. While
## they are out, how long until they are home. Home: their tale and the haul,
## the route's own painting over them. Past voyages are a tab. Esc steps back,
## then closes.

const Pull: GDScript = preload("res://game/crew_pull.gd")

## The seat being filled (-1 when none).
var _seat: int = -1
var _chart: VoyageChart = null
## They have only now set out.
var _sent: bool = false
## The last haul, shown until put away.
var _haul: Dictionary = {}
var _tick: float = 0.0
## The countdown on the sea, as [Label, endsMs]: refreshed in place, so
## browsing never loses pad focus or hover to it.
var _clock: Array = []


func _init() -> void:
	heading = "Voyages"
	wide = 760.0
	_tab = "board"


func _tabs() -> Array:
	if _seat >= 0 or not _haul.is_empty() or not Js.list(session.store.save.get("voyages")).any(func(x: Dictionary) -> bool: return x.get("status") == "revealed"):
		return []
	return [["board", "The board"], ["past", "Past voyages"]]


func _purses() -> Array:
	return [["doubloons", Js.num(session.profile().get("doubloons")), "%s ⟡"]]


func _place() -> String:
	return _tab


func _paint() -> void:
	if _field == null or not is_inside_tree() or Motion.closing(self):
		return
	var up: bool = _haul.is_empty() and _tab == "board"
	_field.visible = not up
	wide = VoyageChart.WIDE if up else 760.0
	_right.offset_left = wide + Side.Field.WANDER
	if not up:
		if _chart != null:
			_chart.queue_free()
			_chart = null
		super._paint()
		return
	_clock = []
	for c: Node in _right.get_children():
		_right.remove_child(c)
		c.queue_free()
	if _chart == null:
		_chart = VoyageChart.new(self)
		add_child(_chart)
		move_child(_chart, _right.get_index())
	var st: Dictionary = RulesApi.run(session.store, session.uid, "voyageState", [])
	var o: Dictionary = st["voyage"]
	var routes: Array = st["routes"]
	var first: String = str((st["history"] as Array)[0]["route"]) if not (st["history"] as Array).is_empty() else "coastal"
	var key: String = str(o["route"]) if not o.is_empty() else str(_picked(routes.map(func(r: Dictionary) -> String: return str(r["key"])), first))
	_chart.refresh(st, key, _sent)
	_sent = false
	_top_bar()
	var v: VBoxContainer = Side.show_col(_right)
	v.offset_left = 6
	v.offset_right = -30
	v.offset_bottom = -VoyageChart.TRAY - 4.0
	if not o.is_empty():
		_out(v, st)
	else:
		_route(v, routes.filter(func(r: Dictionary) -> bool: return r["key"] == key)[0], st)
		Side.settle(v, _rest())
	_refocus = false


func _step_back() -> bool:
	if _seat < 0 and _haul.is_empty() and _tab == "board":
		return false
	_seat = -1
	_haul = {}
	_tab = "board"
	_say("")
	_paint()
	return true


func _process(delta: float) -> void:
	_tick += delta
	if _tick < 20.0:
		return
	_tick = 0.0
	if _clock.is_empty() or not is_instance_valid(_clock[0]):
		return
	var left: float = float(_clock[1]) - Clock.now_ms()
	if left <= 0.0:
		_paint()
	else:
		(_clock[0] as Label).text = _back(left)


## Time left, in minutes or hours. Static: the Trawl Harbor uses it too.
static func _left(ms: float) -> String:
	var mins: int = int(ceil(maxf(0.0, ms) / 60000.0))
	return "%dm" % mins if mins < 60 else "%dh %dm" % [mins / 60, mins % 60]


static func _days(ms: float) -> String:
	var d: float = ms / SeaClock.CYCLE_MS
	return "%s sea day%s" % [Js.text(snappedf(d, 0.1)), "" if is_equal_approx(d, 1.0) else "s"]


static func _back(ms: float) -> String:
	return "Back today, in %s" % _left(ms) if ms <= SeaClock.CYCLE_MS else "Home in about %s" % _days(ms)


static func _mark(key: String) -> Texture2D:
	return Skipper.tex("voy_%s.png" % key)


# ── The field ─────────────────────────────────────────────────────────────────

func _rest() -> Array:
	if not _haul.is_empty():
		return []
	return { "board": [12, 0] }.get(_tab, [])


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	_clock = []
	if not _haul.is_empty():
		_haul_page(box, v)
	else:
		_past(box, v, RulesApi.run(session.store, session.uid, "voyageState", [])["history"])


# ── Who sails ─────────────────────────────────────────────────────────────────

func _seat_name(k: int) -> String:
	return "Captain's seat" if k == 0 else "Seat %d" % (k + 1)


## Beside "Who sails": what went wrong last, or nothing.
func _note_seats() -> String:
	return "" if not _in_seat(0).is_empty() else "You need a crew first. Hire someone at the Crew Hall." if Crew.live(session.store).is_empty() else "Press a seat to fill it."


## Whoever has seat `k` ({} when it is empty).
func _in_seat(k: int) -> Dictionary:
	for c: Dictionary in Crew.live(session.store):
		if c.get("voyage_slot") != null and int(c["voyage_slot"]) == k:
			return Voyages.hand(c)
	return {}


## Everyone who could take a seat, the strongest first.
func _free_hands() -> Array:
	var trawling: Array = Js.list(session.store.save.get("trawls")).map(func(t: Dictionary) -> float: return float(t["crew_id"]))
	var hands: Array = []
	for c: Dictionary in Crew.live(session.store):
		if trawling.has(float(c["id"])) or Crew._reassign_error(session.store, session.uid, c) != "":
			continue
		var h: Dictionary = Voyages.hand(c)
		h["raid"] = c.get("raid_slot") != null
		h["voyage"] = c.get("voyage_slot")
		hands.append(h)
	hands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["power"] + a["dodge"] + a["fortune"] > b["power"] + b["dodge"] + b["fortune"])
	return hands


# ── A route on the sea ────────────────────────────────────────────────────────

## The route's own painting along the top of the open sea, fading into the
## water under it: no frame, no edge (Kong: nothing boxed).
func _painting(v: VBoxContainer, key: String, dim: bool = false) -> void:
	var b: Painting = Painting.new()
	b.tex = Skipper.tex(str(Voyages.route(key)["image"]).trim_prefix("/"))
	b.keel = float({ "open": 0.66 }.get(key, 0.58))
	b.shade = Color(0.4, 0.45, 0.5) if dim else Color.WHITE
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	b.offset_left = -100.0
	b.offset_bottom = get_viewport_rect().size.y * 0.64
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right.add_child(b)
	_right.move_child(b, 0)
	b.modulate.a = 0.0
	Motion.ease_fade(b.create_tween(), b, "modulate:a", 1.0, 0.3)
	v.alignment = BoxContainer.ALIGNMENT_END


class Painting:
	extends Control
	var tex: Texture2D
	var shade: Color = Color.WHITE
	## How far down the painting the boat's keel is: it stays clear of the fade.
	var keel: float = 0.58

	func _draw() -> void:
		if tex == null or size.x <= 0.0:
			return
		# As wide as the open side; the boat just over halfway down.
		var tall: float = size.y / size.x * float(tex.get_width()) / float(tex.get_height())
		var from: float = clampf(keel - tall * 0.6, 0.0, 1.0 - tall)
		var n: int = 24
		for i: int in n:
			var a: float = float(i) / n
			var b: float = float(i + 1) / n
			var ca: Color = Color(shade, 1.0 - smoothstep(0.6, 1.0, a))
			var cb: Color = Color(shade, 1.0 - smoothstep(0.6, 1.0, b))
			draw_polygon(PackedVector2Array([Vector2(0, a * size.y), Vector2(size.x, a * size.y), Vector2(size.x, b * size.y), Vector2(0, b * size.y)]),
				PackedColorArray([ca, ca, cb, cb]), PackedVector2Array([Vector2(0, from + a * tall), Vector2(1, from + a * tall), Vector2(1, from + b * tall), Vector2(0, from + b * tall)]), tex)


func _route(v: VBoxContainer, r: Dictionary, st: Dictionary) -> void:
	var key: String = r["key"]
	_title(v, str(r["name"]))
	if not r["open"]:
		_words(v, str(r["tagline"]), 25)
		_field.gap(20, v)
		Side.climb(v, "Navigation", int(st["navLevel"]), int(r["minLevel"]))
		return
	var e: Dictionary = r["expected"]
	var ch: Dictionary = r["chances"]
	# Three things in the order they matter: what comes home and when, how good
	# the haul may be, and whether the crew is safe (Kong, 2026-12-28: six
	# numbers side by side were "so hard to understand").
	_words(v, "Home in %s with about" % _days(float(r["durationMs"])), 27)
	Side.word(v, "%s ⟡" % Js.thousands(float(e["doubloons"])), 68, Paper.NIGHT_GOLD, true)
	_field.gap(10, v)
	var great: float = float(ch["triumph"])
	var poor: float = float(ch["setback"])
	Side.shares(v, [[great, "great haul"], [maxf(0.0, 1.0 - great - poor), "fair haul"], [poor, "poor haul", Side.HURTS]])
	(v.get_child(-1) as Control).custom_minimum_size.x = 540.0
	_field.gap(8, v)
	_words(v, "%s Navigation XP for you, %s XP for each hand." % [Js.thousands(float(e["xp"])), Js.thousands(float(e["crewXp"]))], 25)
	var lost: float = float(r["lossChance"])
	if float(r["baseCrewLossChance"]) <= 0.0 or st["safe"]:
		_words(v, "Every hand comes home safe.", 26, GOOD)
	elif lost > 0.0:
		_words(v, "%d%% chance one hand is lost for good. Fortune %d makes it safe." % [int(round(lost * 100.0)), int(r["minLevel"])], 26, BAD)
	else:
		_words(v, "Your Fortune keeps every hand safe.", 26, GOOD)
	_field.gap(10, v)
	var short: bool = (st["hands"] as Array).size() < int(r["needCrew"])
	_button(v, "Set sail" if not short else ("Seat a hand first" if int(r["needCrew"]) == 1 else "Needs %d hands aboard" % int(r["needCrew"])), func() -> void: _sail(key), short)


# ── At sea, home, the haul ────────────────────────────────────────────────────

func _out(v: VBoxContainer, st: Dictionary) -> void:
	var o: Dictionary = st["voyage"]
	var home: bool = st["home"]
	_title(v, str(Voyages.route(str(o["route"]))["name"]))
	var due: Dictionary = st["due"]
	if home:
		_words(v, ("Your crew is home." if due["home"] else "Your crew came home and went back out.") if int(due["n"]) == 1 else "Your crew is home, with %d tales to tell." % int(due["n"]) if due["home"] else "They're back out, with %d tales to tell you." % int(due["n"]), 28)
		_field.gap(16, v)
		_button(v, "Hear their tale", func() -> void: _hear(float(o["id"])))
	if Trips.alone(session.store):
		_keep_going(v, "voyage", "", o.get("again") == true)
	if home:
		return
	var ends: float = float(due["ends"])
	var left: float = ends - Clock.now_ms()
	var l: Label = Side.word(v, _back(left), 34, Side.ink(true), true)
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	l.tooltip_text = "About %s of real time" % _left(left)
	_clock = [l, ends]
	_field.gap(8, v)
	Side.Level.on(v, 1.0 - left / maxf(1.0, float(o["duration_ms"])))
	_field.gap(8, v)
	_words(v, "How it went was settled when they sailed. You will hear it when they are home.", 24)


## One of those aboard, on a shelf (nothing to press).
func _aboard(g: GridContainer, id: float, sub: String, lost: bool = false) -> void:
	for c: Dictionary in Js.list(session.store.save.get("crew")):
		if float(c["id"]) != id:
			continue
		var h: Dictionary = Voyages.hand(c)
		var r: Side.Row = _thing(g, 210.0, false, _thumb(h), str(h["name"]), sub if sub != "" else "Level %d" % int(h["level"]), "" if lost else _light(id), func() -> void: pass)
		r.focus_mode = Control.FOCUS_NONE
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if lost:
			(r.get_meta("pic") as Control).self_modulate = Color(0.35, 0.4, 0.45)


func _haul_page(box: VBoxContainer, v: VBoxContainer) -> void:
	var ev: Dictionary = _haul["event"]
	var lost: Array = Js.list(_haul.get("crewLost"))
	_head(box, "Home from %s" % str(Voyages.route(str(_haul["route"]))["name"]))
	var g: GridContainer = _shelf(box, 3)
	for gr: Dictionary in Js.list(_haul.get("crewGrants")):
		_aboard(g, float(gr["id"]), "Now level %d" % int(gr["newLevel"]) if int(gr["newLevel"]) > int(gr["oldLevel"]) else "+%s XP" % Js.thousands(float(_haul["crewXp"])))
	for id: Variant in lost:
		_aboard(g, float(id), "Lost", true)
	for n: Variant in Js.list(_haul.get("crewLostNames")):
		_field.gap(12, box)
		Side.word(_field.pad(0, box), "%s didn't come home. They are remembered in the Crew Hall." % str(n), 24, BAD, false, "read", true)
	# What else came back, as pictures.
	var found: Array = []
	for b: Dictionary in Js.list(_haul.get("earnedBait")):
		found.append(["Golden lure" if b["type"] == "golden" else "Luminous lure", Side.picture(null, Skipper.tex("goldenlure.png" if b["type"] == "golden" else "luminouslure.png"), 130.0, 130.0)])
	for nt: Variant in Js.obj(_haul.get("notices")):
		var fan: Control = Pull.Fan.new(str(nt), true)
		fan.custom_minimum_size = Vector2(169, 130)
		found.append([str(Js.obj(Crew.notice_defs().get(nt)).get("name", nt)), fan])
	if Js.num(_haul.get("iron")) > 0.0:
		found.append(["%d iron" % int(_haul["iron"]), Side.picture(null, Skipper.tex("goods_iron.png"), 130.0, 130.0)])
	if not found.is_empty():
		_head(box, "They also brought back")
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 26)
		_field.pad(0, box).add_child(row)
		for o: Array in found:
			var one: VBoxContainer = VBoxContainer.new()
			row.add_child(one)
			one.add_child(o[1])
			Side.word(one, o[0], 23, Side.ink(true)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_painting(v, str(_haul["route"]))
	if ev.get("booty") == true:
		Side.word(v, "Massive Booty", 34, Paper.NIGHT_GOLD, true)
	_title(v, str(ev["title"]))
	_words(v, str(ev["narrative"]), 25)
	_field.gap(8, v)
	Side.numbers(v, [["+%s ⟡" % Js.thousands(float(_haul["earnedDoubloons"])), "Doubloons"], ["+%s" % Js.thousands(float(_haul["xpEarned"])), "Navigation XP"]])
	if int(_haul["newExpeditionLevel"]) > int(_haul["oldExpeditionLevel"]):
		_words(v, "Navigation %d" % int(_haul["newExpeditionLevel"]), 30, GOOD)
	_field.gap(12, v)
	var h: HBoxContainer = _row(v)
	_button(h, "Empty the hold", func() -> void: _step_back())
	if Trips.again(session.store) and Voyages.out(session.store).is_empty() and lost.is_empty():
		_button(h, "Send them again", func() -> void: _sail(str(_haul["route"])))
	_field.gap(20, v)


func _past(box: VBoxContainer, v: VBoxContainer, history: Array) -> void:
	_field.gap(8, box)
	var now: float = float(_picked(history.map(func(x: Dictionary) -> float: return float(x["id"])), float(history[0]["id"])))
	for x: Dictionary in history:
		var id: float = float(x["id"])
		var ev: Dictionary = (x["events"] as Array)[0]
		_line(box, 92.0, id == now, _mark(str(x["route"])), str(ev["title"]), str(Voyages.route(str(x["route"]))["name"]), "%s ⟡" % Js.thousands(float(x["total_doubloons"])), func() -> void: _choose(id))
		if id != now:
			continue
		_painting(v, str(x["route"]))
		if ev.get("booty") == true:
			Side.word(v, "Massive Booty", 34, Paper.NIGHT_GOLD, true)
		_title(v, str(ev["title"]))
		_words(v, str(ev["narrative"]), 25)
		_field.gap(8, v)
		var each: Array = [["%s ⟡" % Js.thousands(float(x["total_doubloons"])), "Doubloons"], [Js.list(x["crew_variant_ids"]).size(), "Sailed"]]
		var lost: int = Js.list(x.get("crew_lost")).size()
		if lost > 0:
			each.append([lost, "Lost", "", null, Side.HURTS_LIT])
		Side.numbers(v, each)
		_field.gap(70, v)


# ── What is pressed ───────────────────────────────────────────────────────────

func _sit(id: float) -> void:
	var was: bool = _in_seat(_seat).is_empty()
	var r: Variant = await session.act("assignToVoyage", [id, float(_seat)])
	session.persist()
	if not is_inside_tree():
		return
	_refocus = true
	if _refused(r):
		Sound.slack()
		_seat = -1
	else:
		Sound.knock()
		_seat = _next_empty() if was else -1
	_paint()


## The next seat with nobody in it, if somebody is free for it.
func _next_empty() -> int:
	if not _free_hands().any(func(h: Dictionary) -> bool: return h["voyage"] == null and not h["raid"]):
		return -1
	for k: int in Crew.party_slots(session.profile()):
		if _in_seat(k).is_empty():
			return k
	return -1


func _bench(id: float) -> void:
	var r: Variant = await session.act("benchCrew", [id])
	session.persist()
	if _refused(r):
		Sound.slack()
	_seat = -1
	_paint()


func _sail(key: String) -> void:
	var r: Variant = await session.act("sendVoyage", [key])
	session.persist()
	if _refused(r):
		Sound.slack()
	else:
		Sound.horn()
		_haul = {}
		_seat = -1
		_sent = true
	_paint()


func _hear(id: float) -> void:
	var r: Variant = await session.act("revealVoyage", [id])
	session.persist()
	if not _refused(r) and r is Dictionary and (r as Dictionary).get("ok") == true:
		_haul = r
		Sound.chest(true)
	else:
		Sound.slack()
	_paint()


# ── A hand's picture ──────────────────────────────────────────────────────────

func _card_of(id: float) -> Dictionary:
	for c: Dictionary in Js.list(session.store.save.get("crew")):
		if float(c["id"]) == id:
			return Crew.card(Js.num(c.get("card_id")))
	return {}


func _skin_of(id: float) -> Dictionary:
	return Skins.by_id(Skins.equipped(session.profile()).get(str(_card_of(id).get("slug", ""))))


## The picture they wear: their skin's, when they have one on.
func _hand_file(id: float, base: String) -> String:
	return Skins.filename_for(session.profile(), str(_card_of(id).get("slug", "")), base).get_basename()


func _thumb(h: Dictionary) -> Texture2D:
	return Skipper.tex("card_thumbs/%s.png" % _hand_file(float(h["id"]), str(h["filename"])))


## How rare they are, or their skin is: their light.
func _light(id: float) -> String:
	var skin: Dictionary = _skin_of(id)
	return Skins.tier_of(skin) if not skin.is_empty() else CrewHall.rare_name(_card_of(id))
