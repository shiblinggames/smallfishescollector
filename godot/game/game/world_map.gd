class_name WorldMap
extends Control
## THE WORLD CHART (Godot, 2026-10-01; the web's Minimap.tsx rebuilt and
## widened at Kong's word: "a lot more feature rich", "take advantage of
## Godot", and GPS routing). Full screen, a sea chart in flat paint on paper:
##
##   THE SHEET    fx/chart_paper.gdshader: each water one flat tone with a
##                brushed edge, thin waves, an inked outline, lamplight at night.
##   THE LAND     every port and isle drawn from its own painted plate.
##   THE FOG      fx/chart_fog.gdshader over it, from the captain's real fog
##                grid: unsailed water lies under the sea's own heaped cloud,
##                which opens puff by puff.
##   LIVE         her (heading and wake), crewmates, the regulars where they
##                are now, the buyers, strangers she can see, today's hotspots
##                with their time left, the weather fronts on the move,
##                the currents flowing, kelp, the portal, buried sites she
##                holds a bearing for, and her own pins.
##   GPS          click open water and the course is set there; click any mark
##                for its card (what it is, how far, how long at her speed) and
##                Set course, or Set course and sail it (the autopilot), or drop
##                a pin. The course draws on the chart and on the water.
##   PROGRESS     each water's share sailed, isles landed and sites dug.
## Zoom with the wheel (about the pointer), drag to pan, M or Escape to close.

const SeaPortal: GDScript = preload("res://game/sea_portal.gd")
const Page = preload("res://game/charter_cards.gd")

signal closed

## The ink the chart's lines are drawn in (fx/chart_paper.gdshader's INK).
const CHART_INK: Color = Color(0.16, 0.21, 0.24)

var sea: Sea
var _center: Vector2 = Vector2(0, 9500)
## The middle of the world: the crossing between the fishing sea and the
## anchorage (Kong, 2026-10-02), where the whole chart centres.
const WORLD_CENTRE: Vector2 = Vector2(-900.0, -1500.0)
var _center_to: Variant = null
var _scale: float = 0.03
var _scale_to: float = 0.03
var _paper: ColorRect
var _fog: ColorRect
var _land: Control
var _bays: Control
var _xcloud: ColorRect
var _marks: Control
## THE SIDE: what the chart has to say, on the one flat field (game/side.gd).
var _side: Side.Field
## This captain has never opened it before.
var _first: bool = false
## The mark picked (empty: the sea at a glance).
var _shown: Dictionary = {}
const WIDE: float = 470.0
## Its words' room, clear of the screen's edge and the cut.
const IN_L: float = 48.0
const IN_R: float = 62.0
const ROOM: float = WIDE - IN_L - IN_R
var _layers: Dictionary = { "ports": true, "people": true, "hotspots": true, "weather": true, "currents": true, "finds": true, "pins": true }
var _drag_from: Variant = null
var _dragged: bool = false
var _hover: Dictionary = {}
var _t: float = 0.0
var _plates: Array = []
## What stands on the land: [its picture, its foot (as marks lie), how wide].
var _stood: Array = []
var _fog_t: float = 99.0
var _pins: Array = []


## The chart's two shaders drawn once, unseen, when the sea opens, so the first
## opening of the chart does not stop to build them.
static func warm(on: Node) -> void:
	for sh: Shader in [preload("res://game/fx/chart_paper.gdshader"), preload("res://game/fx/chart_fog.gdshader")]:
		var dot: ColorRect = ColorRect.new()
		dot.size = Vector2.ONE
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = sh
		dot.material = m
		on.add_child(dot)
		on.get_tree().create_timer(0.5).timeout.connect(dot.queue_free)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.make()
	_paper = ColorRect.new()
	_paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm: ShaderMaterial = ShaderMaterial.new()
	pm.shader = preload("res://game/fx/chart_paper.gdshader")
	_paper.material = pm
	add_child(_paper)
	# The campaign's bays: each a wash of its own water, under the land.
	_bays = Control.new()
	_bays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bays.draw.connect(_draw_bays)
	add_child(_bays)
	_land = Control.new()
	_land.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_land.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_land.draw.connect(_draw_lights)
	add_child(_land)
	for p: Dictionary in Chart.ports() + (Rules.data()["isles"] as Array):
		var pl: Variant = p.get("plate")
		if pl == null:
			continue
		var tr: TextureRect = TextureRect.new()
		tr.texture = Lit.diffuse(Skipper.tex(String((pl as Dictionary).get("map", (pl as Dictionary)["art"]))))
		if tr.texture == null:
			continue
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_land.add_child(tr)
		_plates.append([tr, p, float((pl as Dictionary).get("width", 1.0))])
	_stand_all()
	# The campaign's islands, drawn while they are on the water and sailed.
	for i: Dictionary in Campaign.water()["isles"]:
		var pl2: Dictionary = Js.obj(i.get("plate"))
		var tr2: TextureRect = TextureRect.new()
		tr2.texture = Lit.diffuse(Skipper.tex(str(pl2.get("art", ""))))
		if tr2.texture == null:
			continue
		tr2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_land.add_child(tr2)
		_plates.append([tr2, i, float(pl2.get("width", 1.0)), true])
	# The campaign's fog: the chart's own cloud, over its own grid.
	_xcloud = ColorRect.new()
	_xcloud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_xcloud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var xm: ShaderMaterial = ShaderMaterial.new()
	xm.shader = preload("res://game/fx/chart_fog.gdshader")
	xm.set_shader_parameter("u_side", 1)
	_xcloud.material = xm
	add_child(_xcloud)
	_fog = ColorRect.new()
	_fog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fm: ShaderMaterial = ShaderMaterial.new()
	fm.shader = preload("res://game/fx/chart_fog.gdshader")
	_fog.material = fm
	add_child(_fog)
	_marks = Control.new()
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	_pins = _load_pins()
	var opened: String = FishingHud.chart_key(sea.session.uid)
	_first = not bool(Prefs.get_value(opened, false))
	if _first:
		Prefs.set_value(opened, true)
	_build_chrome()
	_center = sea._boat.position
	_scale = _fit_scale() * 3.0
	_scale_to = _scale
	# The first time, it draws back from her boat to the whole sea.
	if _first:
		_scale_to = _fit_scale()
		_center_to = WORLD_CENTRE
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, Motion.PANEL_FADE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _fit_scale() -> float:
	# The whole world, centred on the crossing (where the two seas meet): the fishing
	# sea below it, the anchorage and the campaign's water above.
	var half: float = Chart.LAST_OUTER + 1500.0
	return minf((size.x - WIDE) / (half * 2.0), size.y / (half * 2.0)) if size.x > 0.0 else 0.03


# ── The side: the sea at a glance, or the mark picked ─────────────────────────

func _build_chrome() -> void:
	_side = Side.Field.new(WIDE, true)
	add_child(_side)
	_side.come_in()
	# Out, top right.
	var out: Side.Tag = Side.Tag.new("Close", false, true)
	out.tooltip_text = "Back to the sea (Esc)"
	out.pressed.connect(close)
	out.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	out.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	out.offset_right = -30
	out.offset_top = 26
	add_child(out)
	# Bottom right: back to her, and the recall.
	var right: HBoxContainer = HBoxContainer.new()
	right.add_theme_constant_override("separation", 12)
	right.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.grow_vertical = Control.GROW_DIRECTION_BEGIN
	right.offset_right = -30
	right.offset_bottom = -22
	add_child(right)
	var me: Side.Tag = Side.Tag.new("Find my boat", false, true)
	me.pressed.connect(func() -> void: _center_to = sea._boat.position)
	right.add_child(me)
	var left_ms: float = Portal.recall_left_ms(sea.session.profile(), "fishing")
	var ready_n: int = Portal.recalls_ready(sea.session.profile(), "fishing")
	var rc: Side.Tag = Side.Tag.new(("Recall home, %d ready" % ready_n if ready_n > 1 else "Recall home") if left_ms <= 0.0 else "Recall in %dm" % int(ceil(left_ms / 60000.0)), false, true)
	rc.disabled = left_ms > 0.0
	rc.pressed.connect(func() -> void:
		close()
		sea._press_recall())
	right.add_child(rc)
	_paint_side()


## Pick a mark ({}: put it down again).
func _show(m: Dictionary) -> void:
	_shown = m
	_paint_side()


func _is_shown(m: Dictionary) -> bool:
	return not _shown.is_empty() and _shown["kind"] == m["kind"] and _shown["name"] == m["name"] and (m["kind"] in ["regular", "buyer", "stranger", "mate"] or _shown["at"] == m["at"])


func _paint_side() -> void:
	if _side == null or has_meta("_closing"):
		return
	for c: Node in _side.col.get_children():
		_side.col.remove_child(c)
		c.queue_free()
	if _shown.is_empty():
		_glance()
	else:
		_about(_shown)


## THE CASTLE'S PORTAL (core/portal.gd): straight off the chart, to anywhere this
## captain has been.
func _portal_there(v: Control, at: Vector2) -> void:
	if not HomeWorks.has(sea.session.store, "recall") or not _been(at) or SeaPortal.no_way(sea, at) != "" or at.distance_to(sea._boat.position) < 600.0:
		return
	_do(v, "Open a portal there", func() -> void:
		close()
		SeaPortal.open_at(sea, at))


## Has this captain been here? (No cloud over it.)
func _been(at: Vector2) -> bool:
	return _xseen(at) if North.is_north(at) else _seen(at)


## Room for words in the side, clear of its edges.
func _in(gap: int = 4, parent: Node = null) -> VBoxContainer:
	var v: VBoxContainer = _side.pad(gap, parent)
	(v.get_parent() as Control).add_theme_constant_override("margin_left", int(IN_L))
	(v.get_parent() as Control).add_theme_constant_override("margin_right", int(IN_R + Side.Field.WANDER))
	return v


func _head(v: Control, t: String) -> void:
	_side.gap(12, v)
	Side.word(v, t, 28, Side.ink(true))


## THE SEA AT A GLANCE: the course she is on, the weather, how much of each
## water is charted, and what the chart shows.
func _glance() -> void:
	var top: VBoxContainer = _in(0)
	var name_l: Label = Side.word(top, "The Chart", 58, Side.ink(true))
	var how: String = "Click anywhere to set a course!" if Rules.skill_block(_xp(), "set_course") == "" else "Click a mark to see what it is!"
	# The first look says how; after that it is on the title's hover.
	if not _first:
		Side.more(name_l, how)
	else:
		Side.word(top, how, 21, Side.soft(true), false, "read", true)
		Side.word(top, "The clouds cover sea you haven't sailed yet. Sail there to clear them.", 21, Kit.SEA_GOLD, false, "read", true)
	_side.gap(6)
	var v: VBoxContainer = _in(5, _side.list()["box"])
	if sea._course != null and sea._course.active():
		_head(v, "On course")
		_pair(v, sea._course.label, Course.eta_text(sea._course.eta()), "Riding the currents, %s sooner." % Course.eta_text(sea._course.saved) if sea._course.saved > 0.0 else "")
		var stop: Side.Say = Side.Say.new("Clear the course", 21, Side.soft(true), Side.ink(true))
		stop.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		stop.pressed.connect(func() -> void:
			sea._course.clear()
			_paint_side())
		v.add_child(stop)
		_portal_there(v, sea._course.dest)
	_hunting(v)
	_head(v, "Weather")
	_weather(v)
	_head(v, "Charted")
	_charted(v)
	# What the chart shows: the ones on are underlined.
	var foot: VBoxContainer = _in(2)
	_side.gap(20, foot)
	Side.word(foot, "Shown on the chart", 21, Side.soft(true), false, "read")
	var h: HFlowContainer = HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 20)
	h.add_theme_constant_override("v_separation", 0)
	foot.add_child(h)
	for key: String in _layers:
		var b: Side.Say = Side.Say.new(key.capitalize(), 22, Side.ink(true) if _layers[key] else Color(Side.soft(true), 0.6), Side.ink(true))
		b.under = _layers[key]
		var k: String = key
		b.pressed.connect(func() -> void:
			_layers[k] = not _layers[k]
			_paint_side())
		h.add_child(b)
	_side.gap(26)


## THE HUNT (the Smithy at level 3): what this captain has pinned at home, and
## the raids that drop it. Read once; nothing pins with the chart open.
var _hunts: Dictionary = {}


func _hunt(nid: String) -> Array:
	if not _hunts.has(nid):
		_hunts[nid] = HomeWorks.hunts(sea.session.store, sea.session.uid, str(Js.nz(Campaign.node(nid).get("raidId"), "")))
	return _hunts[nid]


## Each thing pinned, and the raids it drops from: pressed, that raid's mark.
func _hunting(v: Control) -> void:
	if HomeWorks.level(sea.session.store, "smithy") < 3:
		return
	var pins: Array = Js.list(sea.session.profile().get("wants")).filter(func(w: Variant) -> bool: return str(w).begins_with("item:"))
	if pins.is_empty():
		return
	_head(v, "You're after")
	var camps: Array = _all_marks().filter(func(m: Dictionary) -> bool: return m["kind"] == "camp" and m["data"]["ship"])
	for w: Variant in pins:
		var id: String = str(w).get_slice(":", 1)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		v.add_child(row)
		Side.picture(row, SideMenu.item_tex(id), 50.0, 50.0)
		var words: VBoxContainer = VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_theme_constant_override("separation", -2)
		row.add_child(words)
		Side.word(words, SideMenu.item_name(id), 25, Side.ink(true), false, "read")
		var from: Array = camps.filter(func(m: Dictionary) -> bool: return _hunt(str(m["data"]["id"])).has(id))
		for m: Dictionary in from:
			var go: Side.Say = Side.Say.new(str(m["name"]), 21, Paper.NIGHT_GOLD, Side.ink(true))
			go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			go.pressed.connect(func() -> void:
				_center_to = m["at"]
				_show(m))
			words.add_child(go)
		if from.is_empty():
			Side.word(words, "No raid on your chart drops it yet.", 20, Side.soft(true), false, "read", true)


## A name, and its number large at the right; a few words under.
func _pair(v: Control, name_s: String, big: String, under: String = "") -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	Side.give(Side.word(row, name_s, 25, Side.ink(true), false, "read"))
	Side.word(row, big, 28, Side.ink(true))
	if under != "":
		Side.word(v, under, 20, Side.soft(true), false, "read", true)


## What a skill still wants, as a bar.
func _wants(v: Control, id: String, what: String) -> void:
	Side.more(Side.word(v, str(Rules.skill(id)["name"]), 23, Side.soft(true), false, "read"), what)
	Side.climb(v, "Fishing", Rules.level_from_xp(_xp()), float(Rules.skill(id)["level"]), "", true, ROOM)


## The weather where she is, and what is coming (Storm Glass, Sky Reader).
func _weather(v: Control) -> void:
	var now: float = Clock.now_ms()
	var at: Vector2 = sea._boat.position
	var f: Dictionary = Weather.current(now)
	var glass: bool = Rules.skill("storm_glass").is_empty() or Rules.has_skill(_xp(), "storm_glass") or HomeWorks.level(sea.session.store, "watchtower") >= 2
	if not glass:
		_pair(v, str(f["name"]) if Weather.depth(f, at, now) > 0.0 else "Fair weather", "Now")
		_wants(v, "storm_glass", "See the weather before it hits!")
		return
	var when: Vector2 = Weather.passage(f, at) if not f.is_empty() else Vector2.ZERO
	if now >= when.x and now < when.y:
		_pair(v, "%s, clears in" % f["name"], Weather.mins(when.y - now), _stirs(f))
	else:
		_pair(v, "Fair weather", "Now")
		if now < when.x:
			_pair(v, str(f["name"]), "in %s" % Weather.mins(when.x - now), _stirs(f))
	for nf: Dictionary in Weather.ahead(now, (2 if Rules.has_skill(_xp(), "sky_reader") else 1) + (1 if HomeWorks.level(sea.session.store, "watchtower") >= 2 else 0)):
		_pair(v, str(nf["name"]), "in %s" % Weather.mins(Weather.passage(nf, at).x - now), _stirs(nf))


## The fish a front stirs in the water she is in (core/fish_bias.gd).
func _stirs(f: Dictionary) -> String:
	var cond: String = "storm" if f["kind"] in ["squall", "gale", "tempest"] else ("fog" if f["kind"] == "fog" else "")
	var water: String = str(Chart.water_at(sea._boat.position).get("id", ""))
	if cond == "" or water == "":
		return ""
	var out: PackedStringArray = []
	for sp: Dictionary in Js.list(sea.session.save.get("species")):
		if sp["habitat"] == water and Js.list(FishBias.cfg().get(cond)).has(str(sp["name"])):
			out.append(str(sp["name"]))
	return "" if out.is_empty() else "Stirs %s here" % " and ".join(out)


## Every water and every open bay: a bar of how much is charted.
func _charted(v: Control) -> void:
	var bits: PackedByteArray = sea._fog
	var landed: Array = sea.session.save.get("discoveries", [])
	# Every water's cells counted in one pass (the water each cell lies in is
	# worked out once a session: it was 15,000 steps on every opening).
	if _cell_water.is_empty():
		for i0: int in Explore.water_cells():
			var r0: float = Explore.fog_centre(i0).length()
			for wi: int in Chart.WATERS.size():
				if r0 >= float(Chart.WATERS[wi]["inner"]) and r0 < float(Chart.WATERS[wi]["outer"]):
					_cell_water.append(Vector2i(i0, wi))
					break
	var seen_of: Array = []
	var total_of: Array = []
	for wi2: int in Chart.WATERS.size():
		seen_of.append(0)
		total_of.append(0)
	for cw: Vector2i in _cell_water:
		total_of[cw.y] += 1
		if Explore.fog_has(bits, cw.x):
			seen_of[cw.y] += 1
	var in_now: Variant = Chart.water_at(sea._boat.position).get("id")
	for wi3: int in Chart.WATERS.size():
		var w: Dictionary = Chart.WATERS[wi3]
		var isles: Array = (Rules.data()["isles"] as Array).filter(func(i: Dictionary) -> bool: return i["band"] == w["id"])
		var got: int = isles.filter(func(i: Dictionary) -> bool: return Js.includes(landed, i["id"])).size()
		v.add_child(Share.new(str(w["name"]), float(seen_of[wi3]) / maxf(1.0, total_of[wi3]), "" if isles.is_empty() else "%d of %d isles" % [got, isles.size()], w["id"] == in_now))
	if sea._xfog == null:
		return
	# Charting a bay whole pays Navigation XP.
	var bays: Array = (Campaign.water()["bays"] as Array).filter(func(b: Dictionary) -> bool: return not CampaignWater.shut.has(b) and Charting.BONUS.has(str(b["id"])))
	if bays.is_empty():
		return
	_side.gap(8, v)
	Side.more(Side.word(v, "Bays", 23, Side.soft(true), false, "read"), "Uncover a whole bay for bonus XP!")
	for b: Dictionary in bays:
		var sh: float = Charting.share(str(b["id"]), sea._xfog.bits)
		var done: bool = sh >= Charting.DONE_AT
		v.add_child(Share.new(str(b["name"]), 1.0 if done else sh, "" if done else "+%s XP" % Js.thousands(float(Charting.BONUS[str(b["id"])])), false))


## One water: its name, a few words, its share, and the bar under them.
class Share:
	extends Control
	var what: String
	var share: float
	var more: String
	var here: bool

	func _init(n: String, s: float, m: String, in_it: bool) -> void:
		what = n
		share = clampf(s, 0.0, 1.0)
		more = m
		here = in_it
		custom_minimum_size = Vector2(ROOM, 47)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var big: Font = Kit.font("title", 800)
		var f: Font = Kit.font("read", 700)
		var ink: Color = Side.ink(true)
		draw_string(f, Vector2(0, 23), what, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, ink)
		if here:
			# She is in this one: her own mark, as on the chart.
			var x: float = f.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x + 15.0
			draw_colored_polygon(PackedVector2Array([Vector2(x, 23), Vector2(x - 6, 9), Vector2(x, 12), Vector2(x + 6, 9)]), Paper.NIGHT_GOLD)
		var t: String = "%d%%" % int(floor(share * 100.0))
		draw_string(big, Vector2(size.x - 62, 23), t, HORIZONTAL_ALIGNMENT_RIGHT, 62, 24, Paper.NIGHT_GOLD if share >= 1.0 else ink)
		draw_string(f, Vector2(size.x - 200, 23), more, HORIZONTAL_ALIGNMENT_RIGHT, 134, 20, Side.soft(true))
		Side.slip(self, PackedVector2Array([Vector2(0, 32), Vector2(size.x, 31), Vector2(size.x - 1, 38), Vector2(1, 39)]), Color(ink, 0.2))
		if share > 0.0:
			var w: float = maxf(4.0, size.x * share)
			Side.slip(self, PackedVector2Array([Vector2(0, 32), Vector2(w, 31), Vector2(w - 1, 38), Vector2(1, 39)]), Paper.NIGHT_GOLD)


## THE MARK PICKED: its picture, what it is, how long to sail there, and what
## can be done about it.
func _about(m: Dictionary) -> void:
	var top: VBoxContainer = _in(0)
	var back: Side.Say = Side.Say.new("Back to the whole chart", 22, Side.soft(true), Side.ink(true))
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(func() -> void: _show({}))
	top.add_child(back)
	_side.gap(14)
	var v: VBoxContainer = _in(8, _side.list()["box"])
	_mark_picture(v, m)
	var d: Dictionary = m["data"]
	var title: String = str(d["name"]) if m["kind"] == "salter" else str(m["name"])
	Side.word(v, title, 44, Side.ink(true), false, "title", true)
	for line: String in _card_lines(m):
		if line != "":
			Side.word(v, line, 23, Side.ink(true), false, "read", true)
	_side.gap(6, v)
	# What is worth knowing, as numbers.
	var figs: Array = []
	var way: Dictionary = sea._course.way(sea._boat.position, _goal(m))
	if (way["path"] as PackedVector2Array).size() > 1:
		figs.append([Course.eta_text(way["secs"]), "to sail there"])
		if way["saved"] > 0.0:
			figs.append([Course.eta_text(way["saved"]), "saved by the currents"])
	if m["kind"] == "isle" and _timber().has(d["id"]):
		figs.append([str(int(_timber()[d["id"]])), "timber to gather"])
	if m["kind"] in ["buyer", "salter"]:
		figs.append(["%d%%" % int(round(float(d.get("rate", 0.8)) * 100.0)), "of market value"])
	if m["kind"] == "hotspot":
		var begins: float = float(d["endsAt"]) - Hotspots.WINDOW_MS - Clock.now_ms()
		figs.append(["%dm" % int(ceil(maxf(0.0, begins if begins > 0.0 else float(d["endsAt"]) - Clock.now_ms()) / 60000.0)), "until it starts" if begins > 0.0 else "until it is gone"])
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 34)
	v.add_child(row)
	for o: Array in figs:
		var one: VBoxContainer = VBoxContainer.new()
		one.add_theme_constant_override("separation", -2)
		row.add_child(one)
		Side.word(one, o[0], 42, Paper.NIGHT_GOLD)
		Side.word(one, o[1], 21, Side.soft(true), false, "read")
	_side.gap(10, v)
	if Rules.skill_block(_xp(), "set_course") != "":
		_wants(v, "set_course", "sets a course from the chart.")
	else:
		var sails: bool = Rules.skill_block(_xp(), "autopilot") == ""
		if sails:
			_do(v, "Set course and sail", func() -> void:
				_set_course(_goal(m), title, true)
				close())
		_do(v, "Set course", func() -> void:
			_shown = {}
			_set_course(_goal(m), title, false), sails)
	_portal_there(v, _goal(m))
	if m["kind"] == "pin":
		_do(v, "Remove the pin", func() -> void:
			_pins.remove_at(int(d["i"]))
			_save_pins()
			_show({}), true)
	else:
		_do(v, "Drop a pin here", func() -> void:
			_pins.append({ "x": (m["at"] as Vector2).x, "y": (m["at"] as Vector2).y, "name": "Pin: %s" % title })
			_save_pins()
			_show({}), true)


func _do(v: Control, t: String, press: Callable, quiet: bool = false) -> void:
	var b: Side.Tag = Side.Tag.new(t, true, quiet, quiet)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(press)
	v.add_child(b)


## The mark's own picture: the land as painted, whoever it is in their boat,
## the fight's or the stop's face.
func _mark_picture(v: Control, m: Dictionary) -> void:
	var tex: Texture2D = null
	match m["kind"]:
		"port", "isle":
			var pd: Dictionary = m["data"]
			tex = Skipper.tex(str(Js.obj(pd.get("plate")).get("art", "")))
			# (On a shared island: the place's own building.)
			if pd["id"] == "home":
				tex = Skipper.tex(str(Homestead.sea_building(sea.session.store)["art"]))
			elif pd["id"] == "crew_hall":
				tex = Skipper.tex("crew/hall_%d.png" % Crew.clamp_hall(sea.session.profile().get("crew_hall_tier")))
			elif (pd.has("on") or pd.has("mark")) and not Js.list(pd.get("buildings")).is_empty():
				tex = Skipper.tex(str(pd["buildings"][0]["art"]))
		"camp":
			tex = NodeSheet.face_of(Campaign.node(str(m["data"]["id"])))
		"regular", "buyer", "stranger", "salter", "mate":
			Page.afloat(v, _look_of(m), 230.0)
			return
		"hotspot":
			v.add_child(HotspotPatch.View.new(m["data"], 380.0))
			return
		"great":
			v.add_child(GreatShadow.View.new(m["data"], 380.0))
			return
	if tex != null:
		Side.picture(v, tex, 210.0, ROOM)


func _look_of(m: Dictionary) -> Dictionary:
	if m["kind"] == "mate":
		for k: String in sea._mates:
			if (sea._mates[k] as Shipmate).mate_name == m["name"]:
				return (sea._mates[k] as Shipmate)._look
	return BuyerPanel.look(m["data"])


## Their face for the chart, drawn once each while it is open.
var _faces: Dictionary = {}


func _face(m: Dictionary) -> Texture2D:
	var key: String = "%s:%s" % [m["kind"], m["name"]]
	if not _faces.has(key):
		var l: Dictionary = _look_of(m)
		_faces[key] = Avatar.texture_of({ "characterColor": l.get("color", "default"), "hat": l.get("hat"), "bg": "#e9dfc6" }, self)
	return _faces[key]


## A line or two on what it is (its numbers stand apart).
func _card_lines(m: Dictionary) -> Array:
	var d: Dictionary = m["data"]
	match m["kind"]:
		"port":
			return [] if Chart.dock_label(d).begins_with("Go ashore at") else [Chart.dock_label(d) + "."]
		"isle":
			var been: bool = Js.includes(sea.session.save.get("discoveries", []), d["id"])
			return ["You have been ashore." if been else ("A note post waits ashore." if d["kind"] == "note" else "A chest waits ashore.")] + (["More timber washes up %s." % SeaClock.next_month(Clock.now_ms())] if been and HomeWorks.level(sea.session.store, "watchtower") >= 1 and not _timber().has(d["id"]) else [])
		"portal":
			return ["Reaches %s." % Portal.tier_def(sea._portal.tier).get("name", "the Shallows") if sea._portal.live else "Dead water. It wants a portal stone."]
		"regular":
			var f: Dictionary = Folk.by_id(str(d.get("folkId", "")))
			return [str(f.get("blurb", f.get("role", "")))]
		"buyer":
			return ["Buys the whole hold."]
		"stranger":
			return [str(Rules.data()["traders"]["kindLabel"].get(d.get("kind", ""), "")), "Gone at sunrise."]
		"salter":
			return ["Buys the whole hold. Gone at sunrise."]
		"mate":
			return ["Sailing in your Charter."]
		"hotspot":
			return [str(Hotspots.DEFS[d["kind"]]["tiers"][int(d["tier"]) - 1][1])]
		"great":
			if d.has("long"):
				var rec: Dictionary = Js.obj(Js.obj(sea.session.save.get("charter")).get("crewFish"))
				var best: Dictionary = Js.obj(rec.get("best"))
				return ["Too big for one captain. Bring two or more of the crew here and fight it together.",
					"Not landed yet." if best.is_empty() else "Landed %d time%s. Best %s, by %s." % [int(Js.num(rec["landed"])), "" if Js.num(rec["landed"]) == 1.0 else "s", CrewHunt.clock(Js.num(best["secs"])), CrewHunt._and(Js.list(best["names"]))]]
			return ["Finn marked this for you. Cast here and it always bites."]
		"dig":
			return ["Dug." if d["dug"] else "Something lies on the bottom here. Sail over it and drop the grapple."]
		"pin":
			return ["Your own mark on the chart."]
		"camp":
			var ch: Dictionary = Campaign.chapter_for(str(d["id"]))
			var st: String = {"cleared": "Done.", "available": "Waiting on you.", "locked": "Not yet."}.get(str(sea._campaign.status.get(d["id"], "locked")), "")
			var hunt: Array = _hunt(str(d["id"])) if d["ship"] else []
			return [str(ch["title"]), str(Campaign.node(str(d["id"])).get("flavor", "")), st] + ([] if hunt.is_empty() else ["You're after its %s!" % " and ".join(PackedStringArray(hunt.map(func(id: String) -> String: return SideMenu.item_name(id))))])
	return []


var _salters_day: int = -1
var _salters_list: Array = []


## Today's salters across the whole sea (hashed from the cell and the day,
## the same people the sea puts out there).
func _salters(now: float) -> Array:
	var day: int = Traders.sea_day(now)
	if day != _salters_day:
		_salters_day = day
		var outer: float = Explore._outer()
		_salters_list = Traders.around(0.0, outer / 2.0, outer * 0.75, day, now).filter(func(w: Dictionary) -> bool: return w.get("kind", "") == "salter")
	return _salters_list


# ── Weather ────────────────────────────────────────────────────────────────────

const FRONT_INK: Dictionary = { "squall": Color(0.3, 0.34, 0.42), "gale": Color(0.24, 0.27, 0.36), "tempest": Color(0.2, 0.18, 0.3), "fog": Color(0.62, 0.66, 0.7), "wind": Color(0.32, 0.5, 0.36) }


## THE FORECAST on the chart (the Storm Glass and Sky Reader skills): the
## front over the sea now, shaded across the water it covers, its edges
## inked; with Sky Reader, the next two drawn as the road each will take.
func _draw_weather(now: float, small: Font) -> void:
	var xp: float = _xp()
	if not Rules.has_skill(xp, "storm_glass") and HomeWorks.level(sea.session.store, "watchtower") < 2 and Rules.skill("storm_glass").size() > 0:
		return
	var f: Dictionary = Weather.current(now)
	if not f.is_empty():
		var e: Vector2 = Weather.edges(f, now)
		var r: float = Weather.reach()
		var s0: float = maxf(e.y, -r)
		var s1: float = minf(e.x, r)
		if s1 > s0:
			var d: Vector2 = f["dir"]
			var n: Vector2 = d.orthogonal() * r * 2.0
			var c: Vector2 = Weather.centre()
			var col: Color = FRONT_INK[f["kind"]]
			var pts: PackedVector2Array = PackedVector2Array([to_screen(c + d * s0 - n), to_screen(c + d * s0 + n), to_screen(c + d * s1 + n), to_screen(c + d * s1 - n)])
			_marks.draw_colored_polygon(pts, Color(col, 0.16 + 0.03 * sin(_t * 1.5)))
			if e.x < r:
				_marks.draw_line(pts[2], pts[3], Color(col, 0.7), 2.5, true)
			if e.y > -r:
				_marks.draw_line(pts[0], pts[1], Color(col, 0.5), 1.5, true)
			var mid: Vector2 = c + d * ((s0 + s1) / 2.0)
			_name(small, to_screen(mid), str(f["name"]), 20, col.darkened(0.3), true, true)
	if Rules.has_skill(xp, "sky_reader"):
		for nf: Dictionary in Weather.ahead(now, 2):
			var d2: Vector2 = nf["dir"]
			var c2: Vector2 = Weather.centre()
			var col2: Color = FRONT_INK[nf["kind"]]
			var a: Vector2 = to_screen(c2 - d2 * Weather.reach() * 0.7)
			var b: Vector2 = to_screen(c2 + d2 * Weather.reach() * 0.7)
			var steps: int = 22
			for k: int in steps:
				if k % 2 == 0:
					_marks.draw_line(a.lerp(b, float(k) / steps), a.lerp(b, float(k + 1) / steps), Color(col2, 0.55), 2.0, true)
			var head: Vector2 = (b - a).normalized()
			_marks.draw_colored_polygon(PackedVector2Array([b, b - head * 16.0 + head.orthogonal() * 8.0, b - head * 16.0 - head.orthogonal() * 8.0]), Color(col2, 0.7))
			_name(small, a + Vector2(8, -8), "%s in %s" % [nf["name"], Weather.mins(float(nf["start"]) - now)], 18, col2.darkened(0.3), false, true)


## Each sea cell and the water it lies in (Chart.WATERS index), worked out once.
static var _cell_water: Array[Vector2i] = []


# ── Pins (kept per captain on this machine) ────────────────────────────────────

func _load_pins() -> Array:
	return Prefs.get_value("pins:%s" % sea.session.uid, []) as Array


func _save_pins() -> void:
	Prefs.set_value("pins:%s" % sea.session.uid, _pins)


# ── View ───────────────────────────────────────────────────────────────────────

func to_screen(w: Vector2) -> Vector2:
	return _mid() + (w - _center) * _scale


## The middle of what the side leaves clear.
func _mid() -> Vector2:
	return Vector2((WIDE + size.x) / 2.0, size.y / 2.0)


func to_world(s: Vector2) -> Vector2:
	return _center + (s - _mid()) / _scale


func _process(delta: float) -> void:
	_t += delta
	var before: float = _scale
	_scale = lerpf(_scale, _scale_to, 1.0 - exp(-delta * 12.0))
	if absf(before - _scale) > 0.000001 and _zoom_about != Vector2.INF:
		# Keep the point under the pointer under the pointer.
		var w: Vector2 = _zoom_world
		_center = w - (_zoom_about - _mid()) / _scale
	if _center_to != null:
		_center = _center.lerp(_center_to, 1.0 - exp(-delta * 6.0))
		if _center.distance_to(_center_to) < 5.0:
			_center_to = null
	var pm2: ShaderMaterial = _paper.material
	var ws: Array[Dictionary] = Chart.WATERS
	pm2.set_shader_parameter("u_bands_a", Vector4(float(ws[0]["inner"]), float(ws[1]["inner"]), float(ws[2]["inner"]), float(ws[3]["inner"])))
	pm2.set_shader_parameter("u_bands_b", Vector2(float(ws[4]["inner"]), Chart.LAST_OUTER))
	pm2.set_shader_parameter("u_outer", Chart.LAST_OUTER)
	var fm2: ShaderMaterial = _fog.material
	fm2.set_shader_parameter("u_outer", Chart.LAST_OUTER)
	fm2.set_shader_parameter("u_wall", Explore.NORTH_WALL)
	fm2.set_shader_parameter("u_home", Vector3(North.EXP_ORIGIN.x, North.EXP_ORIGIN.y, North.EXP_EDGE))
	pm2.set_shader_parameter("u_wall", Explore.NORTH_WALL)
	pm2.set_shader_parameter("u_anchor", Vector3(North.EXP_ORIGIN.x, North.EXP_ORIGIN.y, North.EXP_EDGE))
	var dark: float = float(SeaClock.at(Clock.now_ms())["darkness"])
	(_xcloud.material as ShaderMaterial).set_shader_parameter("u_wall", Explore.NORTH_WALL)
	for m: ShaderMaterial in [_paper.material, _fog.material, _xcloud.material]:
		m.set_shader_parameter("u_center", to_world(size / 2.0))
		m.set_shader_parameter("u_scale", _scale)
		m.set_shader_parameter("u_res", size)
		m.set_shader_parameter("u_dark", dark)
	_fog_t += delta
	if _fog_t > 1.0:
		_fog_t = 0.0
		_upload_fog()
		_upload_xfog()
	for e: Array in _plates:
		var tr: TextureRect = e[0]
		var p: Dictionary = e[1]
		var r: float = float(p["r"])
		var w2: float = r * 2.0 * float(e[2]) * _scale
		var h2: float = w2 * tr.texture.get_height() / tr.texture.get_width()
		var c: Vector2 = to_screen(Vector2(float(p["x"]), float(p["y"])))
		tr.position = c - Vector2(w2 / 2.0, h2 * float(Js.obj(p.get("plate")).get("water", 0.42)))
		tr.size = Vector2(w2, h2)
		tr.visible = w2 > 3.0 and (e.size() < 4 or _camp_isle_seen(p))
		tr.modulate = Color(1, 1, 1, 0.92).lerp(Color(0.55, 0.5, 0.5, 0.92), dark * 0.5)
	for e: Array in _stood:
		var st: TextureRect = e[0]
		var sw: float = float(e[2]) * _scale
		st.size = Vector2(sw, sw * st.texture.get_height() / st.texture.get_width())
		st.position = to_screen(e[1]) - Vector2(sw / 2.0, st.size.y)
		st.visible = sw > 5.0
		st.modulate = Color(1, 1, 1, 0.95).lerp(Color(0.55, 0.5, 0.5, 0.95), dark * 0.5)
	_marks.queue_redraw()
	_bays.queue_redraw()
	_land.queue_redraw()


## The lantern buoys where the two seas meet, under the land and the cloud.
func _draw_lights() -> void:
	var r: float = clampf(_scale * 46.0, 1.6, 4.5)
	for b: Vector2 in North.buoys():
		var at: Vector2 = to_screen(b)
		if at.x < -10.0 or at.x > size.x + 10.0 or at.y < -10.0 or at.y > size.y + 10.0:
			continue
		_land.draw_circle(at, r * 2.6, Color(1.0, 0.76, 0.40, 0.28))
		_land.draw_circle(at, r + 1.2, Color(0.20, 0.15, 0.12))
		_land.draw_circle(at, r, Color(1.0, 0.80, 0.42))


## The buildings on the ports' land, as the captain has them. (The home harbor's
## are in its own picture already: plate.map.)
func _stand_all() -> void:
	var rows: Array = []
	for p: Dictionary in Chart.ports():
		var land: Dictionary = Chart.port(str(p["on"])) if p.has("on") else p
		if Js.obj(land.get("plate")).has("map"):
			continue
		var bds: Array = p.get("buildings", [])
		match p["id"]:
			"home":
				bds = [Homestead.sea_building(sea.session.store)]
			"forge_isle":
				var fp: Dictionary = sea.session.profile()
				bds = [Rules.data()["seaForge"][2 if Forge.has_transmute(fp) else (1 if Forge.has_abyssal(fp) else 0)]]
			"crew_hall":
				var tier: int = Crew.clamp_hall(sea.session.profile().get("crew_hall_tier"))
				var h: Array = Rules.data()["seaHall"]["tiers"][tier - 1]["hall"]
				bds = [{ "art": "/crew/hall_%d.png" % tier, "scale": h[0], "x": h[1], "y": h[2] }]
		var d: float = float(p["r"]) * 2.0
		for b: Dictionary in bds:
			var off: Vector2 = (Vector2(float(b["x"]), float(b["y"])) / 100.0 - Vector2(0.5, 0.5)) * d
			rows.append([str(b["art"]), _drawn_at(p) + off * Vector2(1.0, Chart.GROUND), d * float(b["scale"])])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1].y < b[1].y)
	for r: Array in rows:
		var t: TextureRect = TextureRect.new()
		t.texture = Lit.diffuse(Skipper.tex(r[0]))
		if t.texture == null:
			t.free()
			continue
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_land.add_child(t)
		_stood.append([t, r[1], r[2]])


## Where a port lies in the chart's pictures: a place on another's land is drawn
## as it looks at sea, not as deep as the plane.
static func _drawn_at(p: Dictionary) -> Vector2:
	var at: Vector2 = Vector2(float(p["x"]), float(p["y"]))
	if p.has("on"):
		var mid: float = float(Chart.port(str(p["on"]))["y"])
		at.y = mid + (at.y - mid) * Chart.GROUND
	return at


## Which side of its land a place's name goes on, when several share it: -1 left,
## 1 right, 0 over it; the land's own name (null) goes under.
static func _sign(p: Dictionary) -> Variant:
	if not p.has("on") and not p.has("mark"):
		return null
	var land: Dictionary = Chart.port(str(p["on"])) if p.has("on") else p
	var x: float = float((p["mark"] as Array)[0]) if p.has("mark") else float(p["x"])
	var off: float = (x - float(land["x"])) / float(land["r"])
	return 0 if absf(off) < 0.2 else signi(int(off * 100.0))


## A campaign island is on the chart while it is on the water and sailed.
func _camp_isle_seen(i: Dictionary) -> bool:
	var n: Node2D = sea._campaign._isles.get(i["id"])
	return n != null and n.visible and _xseen(Vector2(float(i["x"]), float(i["y"])))


## Has this campaign water been sailed (or is it never fogged)?
func _xseen(w: Vector2) -> bool:
	if sea._xfog == null:
		return true
	var i: int = Explore.xfog_index(w.x, w.y)
	return i < 0 or Explore.xfog_open(sea._xfog.bits, i)


## Each bay a wash of its own colours, deepest in the middle; a shut bay
## hatched over, with what opens it.
func _draw_bays() -> void:
	for b: Dictionary in Campaign.water()["bays"]:
		var c: Vector2 = to_screen(Vector2(float(b["centre"]["x"]), float(b["centre"]["y"])))
		var r: float = float(b["r"]) * _scale
		var sea_c: Array = b["sea"]
		# Flat steps of the bay's own water, deepest in the middle, each edge
		# drawn by hand.
		for k: int in 3:
			_bays.draw_colored_polygon(_round(c, r * [1.0, 0.76, 0.48][k], float(b["r"]) + k), Color(sea_c[2 - k]).lerp(Color(0.24, 0.38, 0.43), 0.4))
		var ring: PackedVector2Array = _round(c, r, float(b["r"]))
		ring.append(ring[0])
		_bays.draw_polyline(ring, Color(CHART_INK, 0.6), 1.6, true)
		var shut: bool = CampaignWater.shut.has(b)
		if shut:
			for k: int in range(-12, 13):
				# Hatched only as far as its own rim.
				var off: float = k * r / 6.0
				var half: float = sqrt(maxf(0.0, r * r * 0.96 - off * off / 2.0)) / sqrt(2.0)
				if half > 1.0:
					var mid: Vector2 = c + Vector2(off, -off) / 2.0
					_bays.draw_line(mid - Vector2(half, half), mid + Vector2(half, half), Color(CHART_INK, 0.3), 1.5, true)


## The bays' names over the cloud, only those she has been into (a name half
## under the cloud read as a broken one).
func _name_bays(big: Font, small: Font, ink: Color) -> void:
	if sea._xfog == null:
		return
	for b: Dictionary in Campaign.water()["bays"]:
		var share: float = Charting.share(str(b["id"]), sea._xfog.bits)
		if share <= 0.0:
			continue
		var r: float = float(b["r"]) * _scale
		var c: Vector2 = to_screen(Vector2(float(b["centre"]["x"]), float(b["centre"]["y"])))
		var fs: int = clampi(int(r * 0.14), 17, 32)
		_name(big, c + Vector2(0, -r * 0.62), str(b["name"]), fs, ink, true)
		if r < 160.0:
			continue
		if CampaignWater.shut.has(b):
			_name(small, c + Vector2(0, -r * 0.62 + 26), str(b["shutLine"]), 18, Paper.RED, true)
		elif Charting.BONUS.has(str(b["id"])):
			_name(small, c + Vector2(0, -r * 0.62 + 26), "Charted whole" if share >= Charting.DONE_AT else "%d%% charted" % int(floor(share * 100.0)), 18, ink, true)


## A circle by hand: its rim wanders a little, the same way every time.
static func _round(c: Vector2, r: float, seed_v: float) -> PackedVector2Array:
	var pts: PackedVector2Array = []
	for i: int in 72:
		var a: float = TAU * i / 72.0
		pts.append(c + Vector2.from_angle(a) * r * (1.0 + 0.022 * sin(a * 3.0 + seed_v) + 0.014 * sin(a * 7.0 + seed_v * 1.7)))
	return pts


## The campaign's fog mask, stamped soft at four times its grid like the
## fishing side's: every cell sailed or never fogged a round blot of clear.
func _upload_xfog() -> void:
	if sea._xfog == null:
		return
	if _xfog_mask == null or _xfog_mask.uid != sea.session.uid:
		_xfog_mask = FogMask.new(sea.session.uid, Explore.xfog_w(), Explore.xfog_h())
	var bits: PackedByteArray = sea._xfog.bits
	_xfog_mask.sync(func(i: int) -> bool: return Explore.xfog_open(bits, i))
	var m: ShaderMaterial = _xcloud.material
	m.set_shader_parameter("u_fog", _xfog_mask.tex)
	m.set_shader_parameter("u_origin", Explore.xfog_box().position)
	m.set_shader_parameter("u_span", Vector2(Explore.xfog_w(), Explore.xfog_h()) * Explore.XFOG_CELL)


## The fog mask at four times the grid, each sailed cell stamped as a soft
## round blot, so clearings are rounded and run into each other.
func _upload_fog() -> void:
	if _fog_mask == null or _fog_mask.uid != sea.session.uid:
		_fog_mask = FogMask.new(sea.session.uid, Explore.fog_w(), Explore.fog_h())
	var bits: PackedByteArray = sea._fog
	_fog_mask.sync(func(i: int) -> bool: return Explore.fog_has(bits, i))
	var m: ShaderMaterial = _fog.material
	m.set_shader_parameter("u_fog", _fog_mask.tex)
	m.set_shader_parameter("u_origin", Vector2(-float(Explore._outer()), Explore.NORTH_WALL))
	m.set_shader_parameter("u_span", Vector2(Explore.fog_w(), Explore.fog_h()) * Explore.FOG_CELL)


## THE FOG MASKS, KEPT (Kong, 2026-10-09: the chart opened with a stall, and
## re-stamped every cell each second while open: about 45ms each time on a
## well-sailed captain). Kept across openings for the captain; only cells
## newly sailed are stamped, by the engine's own blend of one soft blot.
static var _fog_mask: FogMask = null
static var _xfog_mask: FogMask = null


class FogMask:
	const K: int = 4
	var uid: String
	var w: int
	var h: int
	var img: Image
	var tex: ImageTexture
	var done: PackedByteArray
	var _blot: Image

	func _init(id: String, cw: int, ch: int) -> void:
		uid = id
		w = cw
		h = ch
		img = Image.create(w * K, h * K, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 1))
		done.resize(w * h)
		tex = ImageTexture.create_from_image(img)
		# One blot: white, its alpha 1 - d squared out to 1.45 cells.
		var r: float = K * 1.45
		var sz: int = int(ceil(r)) * 2 + 2
		_blot = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		for y: int in sz:
			for x: int in sz:
				var d: float = Vector2(x + 0.5 - sz / 2.0, y + 0.5 - sz / 2.0).length() / r
				_blot.set_pixel(x, y, Color(1, 1, 1, maxf(0.0, 1.0 - d * d)))

	## Stamp every cell open now and not stamped before; true when any was.
	func sync(open: Callable) -> bool:
		var changed: bool = false
		var sz: int = _blot.get_width()
		var full: Rect2i = Rect2i(0, 0, sz, sz)
		for i: int in w * h:
			if done[i] != 0 or not open.call(i):
				continue
			done[i] = 1
			changed = true
			var cx: int = (i % w) * K + K / 2
			var cy: int = (i / w) * K + K / 2
			img.blend_rect(_blot, full, Vector2i(cx - sz / 2, cy - sz / 2))
		if changed:
			tex.update(img)
		return changed


var _zoom_about: Vector2 = Vector2.INF
var _zoom_world: Vector2 = Vector2.ZERO


func _gui_input(event: InputEvent) -> void:
	if has_meta("_closing"):
		accept_event()
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			_zoom_about = mb.position
			_zoom_world = to_world(mb.position)
			_scale_to = clampf(_scale_to * (1.18 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.18), _fit_scale(), 0.3)
			# All the way out, the chart settles on the crossing at its centre.
			if _scale_to <= _fit_scale() * 1.01:
				_zoom_about = Vector2.INF
				_center_to = WORLD_CENTRE
			accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_drag_from = mb.position
				_dragged = false
			else:
				if not _dragged:
					_click(mb.position)
				_drag_from = null
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_set_course(to_world(mb.position), "A spot on the chart", false)
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if _drag_from != null and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			if mm.position.distance_to(_drag_from) > 6.0:
				_dragged = true
			if _dragged:
				_center_to = null
				_center -= mm.relative / _scale
				_zoom_about = Vector2.INF
		_hover = _pick(mm.position)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("chart") or event.is_action_pressed("fish_back"):
		get_viewport().set_input_as_handled()
		if not _shown.is_empty() and event.is_action_pressed("fish_back"):
			_show({})
		else:
			close()


func close() -> void:
	if has_meta("_closing"):
		return
	set_meta("_closing", true)
	closed.emit()
	# Nothing on it answers while it goes (closed first, input off, then
	# freed); it still holds the clicks, so none fall through to the sea.
	set_process_unhandled_input(false)
	var block: Control = Control.new()
	block.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	block.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(block)
	var tw: Tween = create_tween()
	Motion.ease_exit(tw, self, "modulate:a", 0.0, Motion.PANEL_OUT)
	tw.tween_callback(queue_free)


# ── What is on the chart ───────────────────────────────────────────────────────

## The marks as read once this frame: drawing and every pointer move in the
## same frame share the one list, not a fresh build of every dictionary each.
var _marks_now: Array = []
var _marks_frame: int = -1


func _marks_this_frame() -> Array:
	var f: int = Engine.get_process_frames()
	if f != _marks_frame:
		_marks_frame = f
		_marks_now = _all_marks()
	return _marks_now


## Where a course to a mark goes.
static func _goal(m: Dictionary) -> Vector2:
	return m.get("go", m["at"])


## Every mark, as { kind, at (world), name, color, data }.
func _all_marks() -> Array:
	var out: Array = []
	var now: float = Clock.now_ms()
	if _layers["ports"]:
		for p: Dictionary in Chart.ports():
			var pat: Vector2 = Vector2(float(p["x"]), float(p["y"]))
			var row: Dictionary = { "kind": "port", "at": pat, "name": p["name"], "color": Color(0.72, 0.5, 0.18), "data": p }
			# On a shared island: over its own building in the picture, and a
			# course goes to its quay.
			if p.has("on"):
				row["at"] = _drawn_at(p)
			elif p.has("mark"):
				row["at"] = Vector2(float(p["mark"][0]), pat.y + (float(p["mark"][1]) - pat.y) * Chart.GROUND)
			row["go"] = Vector2(float(p["berth"]["x"]), float(p["berth"]["y"]))
			out.append(row)
		for i: Dictionary in Rules.data()["isles"]:
			var c: Vector2 = Vector2(float(i["x"]), float(i["y"]))
			if not _seen(c) and not Js.includes(sea.session.save.get("discoveries", []), i["id"]):
				continue
			out.append({ "kind": "isle", "at": c, "name": i["name"], "color": Color(0.45, 0.4, 0.3), "data": i })
		# The campaign: its fights, its posts and chests, as far as the
		# chain has shown them and the fog has lifted.
		if sea._campaign != null:
			var cw: CampaignWater = sea._campaign
			for e: Dictionary in Campaign.water()["encounters"]:
				var nid: String = str(e["node"])
				var at: Vector2 = Vector2(float(e["at"]["x"]), float(e["at"]["y"]))
				if cw.shown(nid) and _xseen(at):
					out.append({ "kind": "camp", "at": at, "name": str(Campaign.node(nid)["label"]), "color": Color(0.55, 0.15, 0.12), "data": { "id": nid, "ship": true } })
			for bt: Dictionary in Campaign.water()["beats"] + Campaign.water()["caches"]:
				var nid2: String = str(bt["node"])
				var isl: Node2D = cw._isles.get(bt["isle"])
				if isl == null or not cw.shown(nid2) or not _xseen(isl.position):
					continue
				out.append({ "kind": "camp", "at": isl.position, "name": str(Campaign.node(nid2)["label"]), "color": Color(0.35, 0.25, 0.15), "data": { "id": nid2, "ship": false } })
		if sea._portal != null:
			out.append({ "kind": "portal", "at": sea._portal.position, "name": "Home Portal", "color": Color(str(Portal.tier_def(sea._portal.tier).get("accent", "#7fc8de"))), "data": {} })
	if _layers["people"]:
		for k: String in sea._regulars:
			var w: Wanderer = sea._regulars[k]
			out.append({ "kind": "regular", "at": w.position, "name": str(w.info["name"]), "color": w.accent, "data": w.info })
		for b: Buyer in sea._buyers:
			out.append({ "kind": "buyer", "at": b.position, "name": str(b.info["name"]), "color": Color(0.85, 0.62, 0.2), "data": b.info })
		for k: String in sea._strangers:
			var w: Wanderer = sea._strangers[k]
			out.append({ "kind": "stranger", "at": w.position, "name": str(w.info["name"]), "color": Color(0.5, 0.45, 0.42), "data": w.info })
		# Market Sense (a skill): every salter buying today, out of sight too.
		if Rules.has_skill(_xp(), "market_sense"):
			for s: Dictionary in _salters(now):
				if not sea._strangers.has(str(s["key"])):
					out.append({ "kind": "salter", "at": Vector2(float(s["x"]), float(s["y"])), "name": "%s  ·  %d%%" % [s["name"], int(round(float(s["rate"]) * 100.0))], "color": Color(0.85, 0.62, 0.2), "data": s })
		for k: String in sea._mates:
			var m: Shipmate = sea._mates[k]
			out.append({ "kind": "mate", "at": m.position, "name": m.mate_name, "color": Color(0.25, 0.45, 0.75), "data": {} })
	# The great fish Finn is waiting on: always on the chart, he marked it.
	var gf: Dictionary = GreatFish.asked(sea.session.profile())
	if not gf.is_empty():
		out.append({ "kind": "great", "at": GreatFish.spot(gf), "name": str(gf["name"]), "color": Color(0.05, 0.2, 0.25), "data": gf })
	# The crew's great fish: where every Charter can find it.
	if sea.net != null:
		out.append({ "kind": "great", "at": CrewHunt.spot(), "name": str(CrewHunt.def()["name"]), "color": Color(0.05, 0.2, 0.25), "data": CrewHunt.def() })
	if _layers["hotspots"]:
		for h: Dictionary in Hotspots.at_time(now):
			out.append({ "kind": "hotspot", "at": Vector2(float(h["x"]), float(h["y"])), "name": _hotspot_name(h), "color": _hotspot_color(h), "data": h })
		# The Watchtower at home sees the next ones coming.
		if HomeWorks.level(sea.session.store, "watchtower") >= 2:
			for h2: Dictionary in Hotspots.coming(now):
				out.append({ "kind": "hotspot", "at": Vector2(float(h2["x"]), float(h2["y"])), "name": "%s, in %s" % [_hotspot_name(h2), Weather.mins(float(h2["endsAt"]) - Hotspots.WINDOW_MS - now)], "color": _hotspot_color(h2).lerp(Color(0.6, 0.6, 0.6), 0.55), "data": h2 })
	# Buried sites are a treasure hunt's to find, not the chart's (port rules).
	if _layers["finds"] and not Clues.on():
		var digs: Dictionary = Explore.get_dig_state(sea.session.store, sea.session.uid)
		for d: Dictionary in Rules.data()["digSites"]:
			if not digs["bearings"].has(d["id"]):
				continue
			out.append({ "kind": "dig", "at": Vector2(float(d["x"]), float(d["y"])), "name": str(d["name"]), "color": Color(0.6, 0.2, 0.15), "data": { "dug": digs["dug"].has(d["id"]) } })
	if _layers["pins"]:
		for i: int in _pins.size():
			var p: Dictionary = _pins[i]
			out.append({ "kind": "pin", "at": Vector2(float(p["x"]), float(p["y"])), "name": str(p["name"]), "color": Color(0.75, 0.2, 0.25), "data": { "i": i } })
	return out


func _hotspot_color(h: Dictionary) -> Color:
	return Color({ "shoal": "#3fa37a", "trench": "#7b5fd0", "flotsam": "#c99a1e" }.get(h["kind"], "#999999"))


func _hotspot_name(h: Dictionary) -> String:
	return str(Hotspots.DEFS[h["kind"]]["tiers"][int(h["tier"]) - 1][0])


func _seen(w: Vector2) -> bool:
	if w.y < Explore.NORTH_WALL or North.is_north(w):
		return true
	return Explore.fog_has(sea._fog, Explore.fog_index(w.x, w.y))


func _pick(s: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = 20.0
	for m: Dictionary in _marks_this_frame():
		var d: float = to_screen(m["at"]).distance_to(s)
		var r: float = 20.0 if m["kind"] in ["port", "isle", "hotspot"] else 14.0
		if d < minf(bd, r):
			bd = d
			best = m
	return best


## Timber lying on the isles, by isle (the Watchtower's; worked out once an opening:
## none can be gathered with the chart up).
func _timber() -> Dictionary:
	if _timber_on == null:
		_timber_on = HomeWorks.isles_marked(sea.session.store, sea.session.uid)
	return _timber_on


var _timber_on: Variant = null


func _draw_marks() -> void:
	var font: Font = Kit.font("title", 800)
	var small: Font = Kit.font("read", 800)
	var ink: Color = Paper.INK
	var now: float = Clock.now_ms()
	if _layers["weather"]:
		_draw_weather(now, small)
	# The currents: flowing dashes down each lane.
	if _layers["currents"]:
		for lane: Dictionary in SeaFlow.flow()["currents"]:
			var pts: Array = lane["pts"]
			var walked: float = 0.0
			for k: int in range(1, pts.size()):
				var a: Vector2 = Vector2(float(pts[k - 1][0]), float(pts[k - 1][1]))
				var b: Vector2 = Vector2(float(pts[k][0]), float(pts[k][1]))
				var seg: float = a.distance_to(b)
				var s: float = fposmod(_t * 900.0 - walked, 900.0)
				while s < seg:
					if not _seen(a.move_toward(b, s)):
						s += 900.0
						continue
					var p0: Vector2 = to_screen(a.move_toward(b, s))
					var p1: Vector2 = to_screen(a.move_toward(b, minf(s + 380.0, seg)))
					_marks.draw_line(p0, p1, Color(0.95, 0.98, 1.0, 0.55), maxf(1.5, float(lane["half"]) * _scale * 0.35), true)
					s += 900.0
				walked += seg
		for k: Dictionary in SeaFlow.flow()["kelp"]:
			if not _seen(Vector2(float(k["x"]), float(k["y"]))):
				continue
			var c: Vector2 = to_screen(Vector2(float(k["x"]), float(k["y"])))
			var r: float = float(k["r"]) * _scale
			for j: int in 3:
				_marks.draw_circle(c + Vector2.from_angle(j * 2.1 + float(k["seed"])) * r * 0.25, r * (0.8 - j * 0.12), Color(0.36, 0.5, 0.3, 0.16))
			for j: int in 5:
				var a: float = j * 1.25 + float(k["seed"]) * 0.7
				var p0: Vector2 = c + Vector2.from_angle(a) * r * 0.55
				var pts: PackedVector2Array = PackedVector2Array()
				for q: int in 5:
					pts.append(p0 + Vector2(sin(q * 1.3 + j) * r * 0.06, -q * r * 0.09))
				_marks.draw_polyline(pts, Color(0.22, 0.34, 0.18, 0.55), 1.2, true)
	# The course: ink dashes from her to the destination, and a flag there.
	var crs: Course = sea._course
	if crs != null and crs.active():
		var path: PackedVector2Array = crs.path
		for k: int in range(1, path.size()):
			var a: Vector2 = to_screen(path[k - 1])
			var b: Vector2 = to_screen(path[k])
			var seg: float = a.distance_to(b)
			var s: float = fposmod(_t * 30.0, 14.0)
			while s < seg:
				_marks.draw_line(a.move_toward(b, s), a.move_toward(b, minf(s + 8.0, seg)), Color(Paper.RED, 0.9), 2.5, true)
				s += 14.0
		var d: Vector2 = to_screen(crs.dest)
		_marks.draw_line(d, d - Vector2(0, 26), ink, 2.0, true)
		_marks.draw_colored_polygon(PackedVector2Array([d - Vector2(0, 26), d - Vector2(-16, 20), d - Vector2(0, 14)]), Paper.RED)
		var info: String = "%s  ·  %s" % [crs.label, Course.eta_text(crs.eta())]
		_marks.draw_string(small, d + Vector2(10, -28), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ink)
	# Every mark (names that would land on another are left off).
	_taken.clear()
	for m0: Dictionary in _marks_this_frame():
		if m0["kind"] in ["regular", "buyer", "mate", "hotspot"]:
			var half0: float = 19.0 if _scale > 0.05 else 6.0
			_taken.append(Rect2(to_screen(m0["at"]) - Vector2(half0, half0), Vector2(half0, half0) * 2.0))
	_taken.append(Rect2(to_screen(sea._boat.position) - Vector2(12, 12), Vector2(24, 24)))
	_name_bays(font, small, ink)
	for m: Dictionary in _marks_this_frame():
		var at: Vector2 = to_screen(m["at"])
		if at.x < -60 or at.y < -60 or at.x > size.x + 60 or at.y > size.y + 60:
			continue
		var c: Color = m["color"]
		var hot: bool = (not _hover.is_empty() and _hover["at"] == m["at"]) or _is_shown(m)
		match m["kind"]:
			"port":
				# On a shared island: out beside it, clear of the picture.
				var side: Variant = _sign(m["data"])
				if side != null:
					if _scale > 0.05 or hot:
						var land: Dictionary = Chart.port(str(m["data"].get("on", m["data"]["id"])))
						var lc: Vector2 = to_screen(Vector2(float(land["x"]), float(land["y"])))
						var lr: float = float(land["r"]) * _scale
						var ns: String = str(m["name"])
						# (sign: "under" the land, where its side has no room.)
						var want: Variant = m["data"].get("sign")
						if want == "under":
							_name(font, Vector2(at.x, lc.y + lr * float(land["plate"]["aspect"]) + 22.0), ns, 20, ink, true, hot)
						elif side == 0:
							_name(font, Vector2(at.x, lc.y - lr * float(land["plate"]["aspect"]) - 8.0), ns, 20, ink, true, hot)
						else:
							var nw: float = font.get_string_size(ns, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
							_name(font, Vector2(lc.x + lr + 8.0 if side > 0 else lc.x - lr - 8.0 - nw, at.y + 4.0), ns, 20, ink, false, hot)
					continue
				# Under the land; no room there, over it. (The Mainland's own over
				# it: its places' names have the rest.)
				var under: float = 32.0
				if Js.obj(m["data"].get("plate")).has("map"):
					under = -float(m["data"]["r"]) * _scale * float(m["data"]["plate"]["aspect"]) - 8.0
				if not _name(font, at + Vector2(0, under), str(m["name"]), 20 if _scale > 0.05 else 17, ink, true, hot) and _scale > 0.05:
					_name(font, at - Vector2(0, float(m["data"]["r"]) * _scale * 0.45 + 8.0), str(m["name"]), 20, ink, true)
			"isle":
				var been: bool = Js.includes(sea.session.save.get("discoveries", []), m["data"]["id"])
				if _timber().has(m["data"]["id"]):
					var logs: Texture2D = Skipper.tex("goods_timber.png")
					var ls: Vector2 = logs.get_size() * ((30.0 if _scale > 0.045 else 19.0) / logs.get_width())
					_marks.draw_texture_rect(logs, Rect2(at - Vector2(ls.x / 2.0, ls.y + 6.0), ls), false)
				if _scale > 0.045 or hot:
					_name(small, at + Vector2(0, 24), ("\u2713 " if been else "") + str(m["name"]), 17, Color(ink, 0.85), true, hot)
			"portal":
				_marks.draw_arc(at, 9.0, 0.0, TAU, 32, c, 2.5, true)
				_marks.draw_arc(at, 5.0, _t * 2.0, _t * 2.0 + 4.0, 16, c, 2.0, true)
			"salter":
				_marks.draw_circle(at + Vector2(1, 1.5), 5.0, Color(0, 0, 0, 0.25))
				_marks.draw_circle(at, 5.0, Color(c, 0.85))
				_marks.draw_arc(at, 8.0, 0.0, TAU, 20, Color(c.darkened(0.3), 0.8), 1.4, true)
				if _scale > 0.035 or hot:
					_name(small, at + Vector2(10, 4), str(m["name"]), 17, ink, false, hot)
			"regular", "buyer", "stranger", "mate":
				var rr: float = 6.0 if m["kind"] != "stranger" else 4.0
				# (Too far out for a face to be made out: a dot of their colour.)
				if m["kind"] != "stranger" and _scale > 0.05:
					rr = 19.0
					_marks.draw_circle(at, rr + 1.5, ink)
					_marks.draw_texture_rect(_face(m), Rect2(at - Vector2(rr, rr), Vector2(rr, rr) * 2.0), false)
				else:
					_marks.draw_circle(at, rr, c)
					_marks.draw_arc(at, rr, 0.0, TAU, 20, ink, 1.2, true)
				if m["kind"] != "stranger" and (_scale > 0.05 or hot):
					_name(small, at + Vector2(rr + 5, 6), str(m["name"]), 17, ink, false, hot)
			"hotspot":
				var hr: float = HotspotPatch.mark(_marks, at, float(m["data"]["r"]) * _scale, str(m["data"]["kind"]), int(m["data"]["tier"]), c, _t)
				var left: float = maxf(0.0, (float(m["data"]["endsAt"]) - now) / 60000.0)
				_name(small, at + Vector2(hr + 4, 4), "%s  \u00b7  %dm" % [m["name"], int(ceil(left))], 17, ink, false, hot)
			"great":
				var gl: float = maxf(46.0, GreatShadow.LONG * _scale)
				GreatShadow.shape(_marks, at, -0.2, gl, Color(c, 0.95), _t, str(m["data"].get("shape", "")))
				_name(small, at + Vector2(gl * 0.5 + 6.0, 5), str(m["name"]), 17, ink, false, true)
			"dig":
				var dug: bool = m["data"]["dug"]
				var xc: Color = Color(0.4, 0.4, 0.38) if dug else c
				_marks.draw_line(at - Vector2(7, 7), at + Vector2(7, 7), xc, 3.0, true)
				_marks.draw_line(at - Vector2(7, -7), at + Vector2(7, -7), xc, 3.0, true)
				if _scale > 0.05 or hot:
					_name(small, at + Vector2(10, 4), ("\u2713 " if dug else "") + str(m["name"]), 17, ink, false, hot)
			"camp":
				var nid3: String = str(m["data"]["id"])
				var st3: String = str(sea._campaign.status.get(nid3, "locked"))
				var next: bool = nid3 == sea._campaign.next_id
				if m["data"]["ship"]:
					var hull: PackedVector2Array = PackedVector2Array([at + Vector2(-9, -1), at + Vector2(9, -1), at + Vector2(6, 5), at + Vector2(-6, 5)])
					_marks.draw_colored_polygon(hull, Color(c, 0.9) if st3 != "cleared" else Color(0.45, 0.42, 0.38))
					_marks.draw_line(at + Vector2(0, -1), at + Vector2(0, -12), ink, 1.4, true)
					_marks.draw_colored_polygon(PackedVector2Array([at + Vector2(1, -12), at + Vector2(8, -6), at + Vector2(1, -4)]), Color(ink, 0.8))
				else:
					_marks.draw_rect(Rect2(at - Vector2(4, 4), Vector2(8, 8)), Color(c, 0.85) if st3 != "cleared" else Color(0.45, 0.42, 0.38))
				if next:
					var bob: float = sin(_t * 2.4) * 3.0
					_marks.draw_circle(at + Vector2(0, -24 + bob), 10.0, Color(0.15, 0.1, 0.05, 0.9))
					_marks.draw_arc(at + Vector2(0, -24 + bob), 10.0, 0.0, TAU, 24, Color(1.0, 0.8, 0.35), 2.0, true)
					_marks.draw_string(font, at + Vector2(-4, -19 + bob), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.82, 0.38))
				elif st3 == "cleared":
					_marks.draw_string(small, at + Vector2(7, -6), "\u2713", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.2, 0.5, 0.25))
				# What is pinned at home and drops here, over its mast.
				var after: Array = _hunt(nid3) if m["data"]["ship"] else []
				for q: int in after.size():
					var hc: Vector2 = at + Vector2((q - (after.size() - 1) * 0.5) * 44.0, -58.0 if next else -36.0)
					_marks.draw_circle(hc, 20.0, Side.bar(false))
					_marks.draw_arc(hc, 20.0, 0.0, TAU, 32, Paper.NIGHT_GOLD, 2.5, true)
					var ht: Texture2D = SideMenu.item_tex(after[q])
					var hs: Vector2 = ht.get_size() * (30.0 / maxf(ht.get_width(), ht.get_height()))
					_marks.draw_texture_rect(ht, Rect2(hc - hs * 0.5, hs), false)
				if _scale > 0.04 or hot or next or not after.is_empty():
					_name(small, at + Vector2(0, 24), str(m["name"]), 17, ink, true, hot or next)
			"pin":
				_marks.draw_line(at, at - Vector2(0, 18), ink, 1.6, true)
				_marks.draw_circle(at - Vector2(0, 20), 6.0, c)
				_name(small, at + Vector2(8, -14), str(m["name"]), 17, ink, false, true)
		if hot:
			_marks.draw_arc(at, 21.0, 0.0, TAU, 32, Color(Paper.RED, 0.9), 2.5, true)
	# Her: a hull mark pointing the way she is going, and her wake behind.
	var me: Vector2 = to_screen(sea._boat.position)
	var dir: Vector2 = Vector2.from_angle(sea._boat.heading)
	for j: int in 5:
		_marks.draw_circle(me - dir * (8.0 + j * 7.0), 3.0 - j * 0.45, Color(1, 1, 1, 0.45 - j * 0.08))
	var pts: PackedVector2Array = PackedVector2Array([me + dir * 12.0, me - dir * 7.0 + dir.orthogonal() * 7.0, me - dir * 3.0, me - dir * 7.0 - dir.orthogonal() * 7.0])
	_marks.draw_circle(me, 16.0 + 3.0 * sin(_t * 3.0), Color(Paper.RED, 0.18))
	_marks.draw_colored_polygon(pts, Paper.RED)
	_marks.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), ink, 1.2, true)
	# The compass rose, bottom right.
	_rose(Vector2(size.x - 90, size.y - 140), 42.0, ink)
	# The hover note.
	if not _hover.is_empty():
		var at2: Vector2 = to_screen(_hover["at"])
		var dist: float = sea._boat.position.distance_to(_hover["at"])
		var secs: float = dist / maxf(1.0, Boat.SPEED * sea._boat.hull * sea._boat.boat_speed * 0.92)
		var note: String = "%s  ·  about %s" % [_hover["name"], Course.eta_text(secs)]
		var w: float = small.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		# Kept on the screen, whichever side of the mark that is.
		var o: Vector2 = Vector2(minf(at2.x + 20.0, size.x - w - 44.0), maxf(8.0, at2.y - 52.0))
		Side.slip(_marks, PackedVector2Array([o + Vector2(0, 2), o + Vector2(w + 26, 0), o + Vector2(w + 30, 33), o + Vector2(4, 35)]), Side.bar(false))
		_marks.draw_string(small, o + Vector2(15, 24), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Side.ink(true))


var _taken: Array[Rect2] = []


## Draw a name unless it would land on one already drawn (hovered marks
## always get theirs).
func _name(font: Font, at: Vector2, text: String, size_px: int, col: Color, centred: bool, force: bool = false) -> bool:
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var pos: Vector2 = at - Vector2(w / 2.0, 0) if centred else at
	var rect: Rect2 = Rect2(pos - Vector2(2, size_px), Vector2(w + 4, size_px + 4))
	if not force:
		for r: Rect2 in _taken:
			if r.intersects(rect):
				return false
	_taken.append(rect)
	# A pale edge all round, so it reads on any water.
	_marks.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 6, Color(Paper.PAPER.lightened(0.45), 0.85))
	_marks.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)
	return true


func _rose(c: Vector2, r: float, ink: Color) -> void:
	_marks.draw_circle(c, r * 1.05, Color(Paper.PAPER.lightened(0.5), 0.6))
	_marks.draw_arc(c, r, 0.0, TAU, 48, Color(ink, 0.6), 1.2, true)
	for k: int in 8:
		var a: float = k * TAU / 8.0 - PI / 2.0
		var long: float = r * (0.95 if k % 2 == 0 else 0.6)
		var tip: Vector2 = c + Vector2.from_angle(a) * long
		var side: Vector2 = Vector2.from_angle(a + PI / 2.0) * r * 0.12
		var fill: Color = Paper.RED if k == 0 else Color(ink, 0.75 if k % 2 == 0 else 0.45)
		_marks.draw_colored_polygon(PackedVector2Array([c + side, tip, c - side]), fill)
	_marks.draw_string(Kit.font("title", 800), c + Vector2(-5, -r - 6), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)


# ── Clicking ───────────────────────────────────────────────────────────────────

func _click(s: Vector2) -> void:
	var m: Dictionary = _pick(s)
	if m.is_empty():
		# Open water: set the course there straight away (GPS), and say so.
		_set_course(to_world(s), "A spot on the chart", false)
		return
	_show(m)


func _xp() -> float:
	return Js.num(sea.session.profile().get("fishing_xp"))


func _set_course(w: Vector2, name: String, sail: bool) -> void:
	if sea._course.set_to(w, name, sail):
		Sound.bell()
	_paint_side()
