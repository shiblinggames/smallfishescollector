class_name VoyageBoard
extends Control
## THE CHARTERHOUSE'S VOYAGE BOARD (Godot port of DailyVoyagePanel; core/
## voyages.gd), on the night paper. Who sails (the voyage seats, filled from
## the free hands here), their Power, Navigation and Fortune, and the five
## routes as tall cards, each with its painting, what it pays, how long it
## takes in sea days, how the one event tends to go and what it risks; a
## press chooses one and a confirm sends them. While they are out: how long
## until they are home. Home: their tale and the haul. Esc steps back, then
## closes.

signal closed

var session: Session
var _body: VBoxContainer
## The route chosen and awaiting Set Sail ("" when none).
var _chosen: String = ""
## The seat being filled (-1 when none).
var _seat: int = -1
## The last haul, shown until dismissed.
var _haul: Dictionary = {}
var _log: bool = false
var _tick: float = 0.0
## Whether the painted view has a countdown in it (a voyage out, not yet
## home): only then does the 20 s repaint run, so browsing the routes or the
## crew never loses pad focus or hover to it.
var _ticking: bool = false

const RED: Color = Paper.NIGHT_RED
const GREEN: Color = Paper.NIGHT_GREEN

var _parts: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.make()
	# THE shell every sheet shares (Paper.open), on the night paper.
	_parts = Paper.open(self, Paper.SHEET_WIDE, true, close, 26)
	_body = _parts["body"]
	_paint()


func close() -> void:
	if Motion.closing(self):
		return
	closed.emit()
	Paper.close(self, _parts)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fish_back"):
		get_viewport().set_input_as_handled()
		if _chosen != "" or _seat >= 0 or not _haul.is_empty() or _log:
			_chosen = ""
			_seat = -1
			_haul = {}
			_log = false
			_paint()
			return
		close()


func _process(delta: float) -> void:
	_tick += delta
	if _tick >= 20.0 and _ticking and _chosen == "" and _seat < 0 and _haul.is_empty():
		_tick = 0.0
		_paint()


## Time left, in minutes or hours. Static: the Trawl Harbor uses it too.
static func _left(ms: float) -> String:
	var mins: int = int(ceil(maxf(0.0, ms) / 60000.0))
	return "%dm" % mins if mins < 60 else "%dh %dm" % [mins / 60, mins % 60]


static func _days(ms: float) -> String:
	var d: float = ms / SeaClock.CYCLE_MS
	return "%s sea day%s" % [Js.text(snappedf(d, 0.1)), "" if is_equal_approx(d, 1.0) else "s"]


func _paint() -> void:
	Paper.night = true
	for c: Node in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	var st: Dictionary = RulesApi.run(session.store, session.uid, "voyageState", [])
	_ticking = false
	# THE shared header: the Charterhouse over the title; Past voyages and
	# Close on the right; the rule.
	var hd: Dictionary = Paper.header(_body, "The voyage board", "The Charterhouse", close)
	if not (st["history"] as Array).is_empty():
		var lb: Pane.PaneButton = Paper.button("Past voyages", _log)
		lb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lb.pressed.connect(func() -> void:
			_log = not _log
			_paint())
		(hd["right"] as HBoxContainer).add_child(lb)
	if not _haul.is_empty():
		_paint_haul()
	elif _log:
		_paint_log(st["history"])
	elif not (st["voyage"] as Dictionary).is_empty():
		_ticking = not bool(st["home"])
		_paint_out(st)
	else:
		_paint_crew(st)
		if _seat >= 0:
			_paint_picker(st)
		else:
			_paint_routes(st)
	Paper.night = false


# ── The crew ─────────────────────────────────────────────────────────────────

## A crewmate's face. Static: the Trawl Harbor uses it too.
## The wide redrawn portraits (2026-12-27) and where their faces are in the
## thumbnail: under about 100 px only this part is shown, or they are specks.
const CLOSE: Dictionary = {
	"Catfish": Rect2(22, 0, 150, 150),
	"Catfish_ancient": Rect2(24, 0, 150, 150),
	"Catfish_cursed": Rect2(18, 8, 150, 150),
	"Catfish_galaxy": Rect2(40, 16, 140, 140),
	"Catfish_prismatic": Rect2(22, 0, 150, 150),
	"Coelacanth": Rect2(82, 14, 176, 176),
	"Doby_Mick_v2": Rect2(32, 20, 160, 160),
	"Doby_huntersbane": Rect2(76, 54, 136, 136),
	"Doby_moltenmaw": Rect2(52, 42, 146, 146),
	"Doby_spectral": Rect2(38, 32, 146, 146),
	"Doby_warmachine": Rect2(78, 50, 146, 146),
	"Dole": Rect2(128, 58, 130, 130),
	"Dole_cursedghost": Rect2(136, 70, 120, 120),
	"Dole_frostbite": Rect2(134, 66, 122, 122),
	"Dole_krakenhunter": Rect2(146, 92, 118, 118),
	"Dole_royaladmiral": Rect2(138, 72, 118, 118),
	"Giant_Squid_abyssal": Rect2(98, 54, 130, 130),
	"Giant_Squid_ghoul": Rect2(102, 62, 128, 128),
	"Giant_Squid_sorcerer": Rect2(92, 54, 134, 134),
	"Giant_Squid_v2": Rect2(102, 50, 130, 130),
	"Jellyfish": Rect2(116, 80, 112, 112),
	"Jellyfish_ancientspirit": Rect2(122, 80, 112, 112),
	"Jellyfish_arcanist": Rect2(112, 80, 114, 114),
	"Jellyfish_blizzard": Rect2(118, 76, 114, 114),
	"Clownfish": Rect2(90, 53, 146, 146),
	"Bass": Rect2(46, 0, 150, 150),
	"Krill": Rect2(62, 74, 124, 124),
	"Piranha": Rect2(108, 44, 146, 146),
	"Red_Snapper": Rect2(74, 38, 144, 144),
	"Goldfish_v2": Rect2(112, 62, 138, 138),
	"Koi_v2": Rect2(52, 0, 160, 160),
	"Angelfish_v2": Rect2(150, 20, 120, 120),
	"Angelfish_archangel": Rect2(136, 80, 94, 94),
	"Angelfish_fallenangel": Rect2(144, 70, 94, 94),
	"Angelfish_gildedsaint": Rect2(130, 26, 118, 118),
	"Whale_Shark_v2": Rect2(140, 72, 140, 140),
	"Whale_Shark_afterlife": Rect2(140, 74, 140, 140),
	"Whale_Shark_enforcer": Rect2(138, 68, 140, 140),
	"Orca_v2": Rect2(122, 20, 135, 135),
	"Orca_detective": Rect2(120, 22, 140, 140),
	"Orca_stormchaser": Rect2(138, 56, 126, 126),
	"Orca_royalty": Rect2(112, 10, 142, 142),
	"Blue_Whale_v2": Rect2(56, 88, 165, 165),
	"Blue_Whale_bulwark": Rect2(70, 93, 160, 160),
	"Blue_Whale_songkeeper": Rect2(78, 88, 165, 165),
	"Blue_Whale_opulent": Rect2(62, 88, 165, 165),
	"Blue_Marlin_v2": Rect2(62, 14, 130, 130),
	"Blue_Marlin_aristocrat": Rect2(60, 4, 136, 136),
	"Blue_Marlin_royalty": Rect2(58, 0, 140, 140),
	"Sailfish_v2": Rect2(88, 52, 130, 130),
	"Sailfish_futurespeed": Rect2(86, 70, 130, 130),
	"Sailfish_opulent": Rect2(92, 56, 130, 130),
	"Goblin_Shark": Rect2(126, 74, 150, 150),
	"Goblin_Shark_bloodbaron": Rect2(126, 72, 150, 150),
	"Goblin_Shark_eldrich": Rect2(126, 74, 150, 150),
	"Goblin_Shark_ghastly": Rect2(118, 76, 150, 150),
	"Humpback_Whale_v2": Rect2(92, 44, 168, 168),
	"Humpback_admiral": Rect2(88, 40, 172, 172),
	"Humpback_glacial": Rect2(92, 42, 170, 170),
	"Humpback_goldenhelmsman": Rect2(90, 42, 170, 170),
	"Great_White_Shark": Rect2(84, 54, 140, 140),
	"Great_White_blackout": Rect2(74, 58, 140, 140),
	"Great_White_ghostrelic": Rect2(78, 64, 140, 140),
	"Great_White_iceborn": Rect2(86, 66, 136, 136),
	"Swordfish_v2": Rect2(116, 42, 140, 140),
	"Swordfish_cavalier": Rect2(98, 48, 140, 140),
	"Swordfish_superspeed": Rect2(118, 24, 150, 150),
	"Tiger_Shark": Rect2(44, 88, 146, 146),
	"Tiger_Shark_bloodcrimson": Rect2(44, 88, 146, 146),
	"Tiger_Shark_embermaw": Rect2(44, 82, 146, 146),
	"Tiger_Shark_warlord": Rect2(42, 76, 146, 146),
	"Hammerhead_Shark_v2": Rect2(58, 2, 208, 208),
	"Hammerhead_bloodtide": Rect2(58, 2, 208, 208),
	"Hammerhead_kingpin": Rect2(72, 54, 164, 164),
	"Anglerfish_v2": Rect2(98, 28, 168, 168),
	"Anglerfish_dealer": Rect2(86, 26, 160, 160),
	"Anglerfish_sailor": Rect2(88, 24, 160, 160),
	"Manta_Ray_v2": Rect2(114, 74, 118, 118),
	"Manta_Ray_mannyjones": Rect2(112, 62, 128, 128),
	"Manta_Ray_spectral": Rect2(114, 72, 118, 118),
	"Lionfish_v2": Rect2(62, 12, 142, 142),
	"Lionfish_crimsoncavalier": Rect2(62, 12, 144, 144),
	"Lionfish_potionmaster": Rect2(68, 20, 142, 142),
	"Nurse_Shark_v2": Rect2(48, 0, 164, 164),
	"Nurse_Shark_plaguedoctor": Rect2(62, 12, 166, 166),
	"Nurse_Shark_royalnurse": Rect2(48, 0, 164, 164),
	"Beluga_Whale_v2": Rect2(76, 22, 142, 142),
	"Beluga_Whale_bard": Rect2(76, 22, 142, 142),
	"Beluga_Whale_tavernkeeper": Rect2(76, 22, 142, 142),
	"Oarfish_v2": Rect2(62, 28, 132, 132),
	"Oarfish_collector": Rect2(74, 36, 130, 130),
	"Oarfish_frozen": Rect2(62, 28, 132, 132),
	"Blobfish": Rect2(92, 0, 176, 176),
	"Blobfish_captain": Rect2(98, 14, 172, 172),
	"Blobfish_partyblob": Rect2(124, 14, 150, 150),
	"Eel_v2": Rect2(58, 0, 160, 160),
	"Flounder_v2": Rect2(100, 0, 140, 140),
	"Minnow_v2": Rect2(62, 0, 146, 146),
	"Pufferfish_v2": Rect2(82, 2, 164, 164),
	"Sardine_v2": Rect2(124, 2, 130, 130),
	"Salmon": Rect2(66, 24, 158, 158),
	"Tuna_v2": Rect2(88, 2, 144, 144),
	"Laz_deadeye": Rect2(66, 26, 176, 176),
	"Laz_fossil": Rect2(84, 16, 176, 176),
	"Laz_goldenrelic": Rect2(84, 14, 176, 176),
	"Laz_undying": Rect2(84, 16, 176, 176),
	"Mako_Shark": Rect2(108, 56, 140, 140),
	"Mako_bloodtide": Rect2(88, 16, 146, 146),
	"Mako_highroller": Rect2(92, 34, 140, 140),
	"Mako_tempest": Rect2(134, 62, 122, 122),
	"Mako_wraithfin": Rect2(108, 38, 134, 134),
	"Mira": Rect2(120, 52, 112, 112),
	"Mira_corsairqueen": Rect2(122, 58, 112, 112),
	"Mira_cursedghost": Rect2(118, 66, 116, 116),
	"Mira_goldencommand": Rect2(118, 60, 110, 110),
	"Mira_idol": Rect2(118, 52, 122, 122),
}


## A crewmate's picture for a small tile.
static func small(filename: String) -> Texture2D:
	if filename == "":
		return null
	var base: String = filename.get_basename()
	var tex: Texture2D = Skipper.tex("card_thumbs/%s.png" % base)
	if tex == null or not CLOSE.has(base):
		return tex
	var at: AtlasTexture = AtlasTexture.new()
	at.atlas = tex
	at.region = CLOSE[base]
	return at


static func _face(filename: String, px: float) -> TextureRect:
	var pic: TextureRect = TextureRect.new()
	pic.custom_minimum_size = Vector2(px, px)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if filename != "":
		pic.texture = small(filename) if px < 100.0 else Skipper.tex("card_thumbs/%s.png" % filename.get_basename())
	return pic


func _paint_crew(st: Dictionary) -> void:
	var seats: int = Crew.party_slots(session.profile())
	var t: Dictionary = st["totals"]
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_body.add_child(row)
	var lead: VBoxContainer = VBoxContainer.new()
	lead.add_theme_constant_override("separation", 2)
	lead.custom_minimum_size = Vector2(230, 0)
	row.add_child(lead)
	Paper.text(lead, "WHO SAILS  ·  %d SEAT%s" % [seats, "" if seats == 1 else "S"], "eyebrow", Paper.ink_soft())
	Paper.text(lead, "Power %d  ·  Navigation %d  ·  Fortune %d" % [int(t["power"]), int(t["dodge"]), int(t["fortune"])], "body_strong", Paper.ink())
	Paper.text(lead, "Power sets how the voyage goes, Navigation how long it takes, Fortune what comes home and how safe the crew are. The first seat counts in full, the rest at 80%.", "small", Paper.ink_soft(), true)
	var hands: Array = st["hands"]
	var seated: Dictionary = {}
	for c: Dictionary in Crew.live(session.store):
		if c.get("voyage_slot") != null:
			seated[int(c["voyage_slot"])] = Voyages.hand(c)
	for k: int in seats:
		var who: Dictionary = seated.get(k, {})
		var b: Pane.PaneButton = Paper.button("")
		# The seat being filled stands out by the others stepping back (no gold fill).
		b.modulate.a = 0.45 if _seat >= 0 and _seat != k else 1.0
		b.custom_minimum_size = Vector2(150, 96)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var kk: int = k
		b.pressed.connect(func() -> void:
			_seat = -1 if _seat == kk else kk
			_chosen = ""
			_paint())
		row.add_child(b)
		var h: HBoxContainer = HBoxContainer.new()
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 8
		h.offset_right = -8
		h.add_theme_constant_override("separation", 6)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		if who.is_empty():
			var e: Label = Paper.text(h, ("Captain's seat" if k == 0 else "Seat %d" % (k + 1)) + "\nempty", "small", Paper.ink_faint())
			e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			e.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		else:
			h.add_child(_face(str(who["filename"]), 64))
			var v: VBoxContainer = VBoxContainer.new()
			v.add_theme_constant_override("separation", 0)
			v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(v)
			Paper.text(v, str(who["name"]), "body_strong", Paper.ink())
			Paper.text(v, "Lv %d" % int(who["level"]), "small", Paper.ink_soft())
			Paper.text(v, "P %d  N %d  F %d" % [int(who["power"]), int(who["dodge"]), int(who["fortune"])], "small", Paper.ink_soft())
		for n: Node in h.get_children():
			(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	if hands.is_empty():
		Paper.text(_body, "Press a seat to put a hand in it.", "small", Paper.ink_soft())


## The hands who can fill the seat being chosen.
func _paint_picker(st: Dictionary) -> void:
	Paper.rule(_body)
	var top: HBoxContainer = HBoxContainer.new()
	_body.add_child(top)
	var tl: Label = Paper.text(top, "WHO TAKES %s" % ("THE CAPTAIN'S SEAT" if _seat == 0 else "SEAT %d" % (_seat + 1)), "eyebrow", Paper.ink_soft())
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var clear: Pane.PaneButton = Paper.button("Empty this seat")
	clear.pressed.connect(func() -> void:
		for c: Dictionary in Crew.live(session.store):
			if c.get("voyage_slot") != null and int(c["voyage_slot"]) == _seat:
				await session.act("benchCrew", [float(c["id"])])
		session.persist()
		_seat = -1
		_paint())
	top.add_child(clear)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(grid)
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
	for h: Dictionary in hands:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(row)
		row.add_child(_face(str(h["filename"]), 44))
		var v: VBoxContainer = VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(v)
		var where: String = "  ·  in your raid party" if h["raid"] else ("  ·  seat %d" % (int(h["voyage"]) + 1) if h["voyage"] != null else "")
		Paper.text(v, "%s  ·  Lv %d%s" % [h["name"], int(h["level"]), where], "body_strong", Paper.ink())
		Paper.text(v, "Power %d, Navigation %d, Fortune %d" % [int(h["power"]), int(h["dodge"]), int(h["fortune"])], "small", Paper.ink_soft())
		var b: Pane.PaneButton = Paper.button("Seat")
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var id: float = float(h["id"])
		b.pressed.connect(func() -> void:
			var r: Variant = await session.act("assignToVoyage", [id, float(_seat)])
			session.persist()
			if r is Dictionary and (r as Dictionary).has("error"):
				Sound.slack()
			else:
				Sound.plip()
			_seat = -1
			_paint())
		row.add_child(b)
	if hands.is_empty():
		Paper.text(grid, "Every hand is busy: out on a trawl, training in the hall, or away.", "small", Paper.ink_soft(), true)


# ── The routes ───────────────────────────────────────────────────────────────

func _paint_routes(st: Dictionary) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(row)
	var crew_n: int = (st["hands"] as Array).size()
	for r: Dictionary in st["routes"]:
		row.add_child(_route_card(r, crew_n, st))
	if _chosen != "":
		var r: Dictionary = {}
		for x: Dictionary in st["routes"]:
			if x["key"] == _chosen:
				r = x
		var bar: HBoxContainer = HBoxContainer.new()
		bar.add_theme_constant_override("separation", 10)
		_body.add_child(bar)
		var lost: float = float(r["lossChance"])
		var note: Label = Paper.text(bar, "%s: %s aboard, home in about %s.%s" % [r["name"], "%d hand%s" % [crew_n, "" if crew_n == 1 else "s"], _days(float(r["durationMs"])), (" %d%% chance one hand does not come back." % int(round(lost * 100.0))) if lost > 0.0 else " No crew at risk."], "body_strong", RED if lost > 0.0 else Paper.ink(), true)
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var go: Pane.PaneButton = Paper.primary("Set sail", true)
		go.pressed.connect(func() -> void:
			var res: Variant = await session.act("sendVoyage", [_chosen])
			session.persist()
			if res is Dictionary and (res as Dictionary).has("error"):
				Sound.slack()
			else:
				Sound.horn()
			_chosen = ""
			_paint())
		bar.add_child(go)
		var no: Pane.PaneButton = Paper.button("Not yet")
		no.pressed.connect(func() -> void:
			_chosen = ""
			_paint())
		bar.add_child(no)


func _route_card(r: Dictionary, crew_n: int, st: Dictionary) -> Control:
	var key: String = r["key"]
	var open: bool = r["open"]
	var enough: bool = crew_n >= int(r["needCrew"])
	var b: Pane.PaneButton = Paper.button("")
	b.modulate.a = 0.4 if _chosen != "" and _chosen != key else 1.0
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.disabled = not open or not enough
	b.pressed.connect(func() -> void:
		_chosen = "" if _chosen == key else key
		_paint())
	var v: VBoxContainer = VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 6
	v.offset_right = -6
	v.offset_top = 6
	v.offset_bottom = -8
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var art: TextureRect = TextureRect.new()
	art.texture = Skipper.tex(str(r["image"]).trim_prefix("/"))
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.custom_minimum_size = Vector2(0, 330)
	art.clip_contents = true
	art.modulate = Color.WHITE if open else Color(0.5, 0.5, 0.5)
	v.add_child(art)
	Paper.text(v, str(r["name"]), "body_strong", Paper.ink() if open else Paper.ink_faint())
	Paper.text(v, str(r["tagline"]), "small", Paper.ink_soft(), true)
	if not open:
		Paper.text(v, "Opens at Navigation %d" % int(r["minLevel"]), "small", Paper.ink_faint())
		return b
	var e: Dictionary = r["expected"]
	Paper.text(v, "About %s ⟡" % Js.thousands(float(e["doubloons"])), "body_strong", Paper.NIGHT_GOLD)
	Paper.text(v, "%s Navigation XP  ·  %s crew XP each" % [Js.thousands(float(e["xp"])), Js.thousands(float(e["crewXp"]))], "small", Paper.ink_soft(), true)
	Paper.text(v, "Home in about %s" % _days(float(r["durationMs"])), "small", Paper.ink_soft())
	var ch: Dictionary = r["chances"]
	Paper.text(v, "Goes well %d%%  ·  badly %d%%" % [int(round(float(ch["triumph"]) * 100.0)), int(round(float(ch["setback"]) * 100.0))], "small", Paper.ink_soft())
	var lost: float = float(r["lossChance"])
	var base: float = float(r["baseCrewLossChance"])
	if base <= 0.0 or st["safe"]:
		Paper.text(v, "No crew at risk", "small", GREEN)
	elif lost > 0.0:
		Paper.text(v, "%d%% a hand is lost  ·  Fortune %d makes it safe" % [int(round(lost * 100.0)), int(r["minLevel"])], "small", RED, true)
	else:
		Paper.text(v, "Your Fortune keeps the crew safe", "small", GREEN, true)
	if not enough:
		Paper.text(v, "Needs %d crew aboard" % int(r["needCrew"]), "small", Paper.ink_faint())
	for n: Node in v.get_children():
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


# ── At sea, home, the haul ───────────────────────────────────────────────────

func _paint_out(st: Dictionary) -> void:
	var o: Dictionary = st["voyage"]
	var r: Dictionary = Voyages.route(str(o["route"]))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	_body.add_child(row)
	var art: TextureRect = TextureRect.new()
	art.texture = Skipper.tex(str(r["image"]).trim_prefix("/"))
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.custom_minimum_size = Vector2(300, 520)
	row.add_child(art)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	var home: bool = st["home"]
	Paper.text(v, ("HOME FROM " if home else "OUT ON ") + str(r["name"]).to_upper(), "eyebrow", Paper.ink_soft())
	var left: float = float(o["created_ms"]) + float(o["duration_ms"]) - Clock.now_ms()
	Paper.text(v, "Your crew is home" if home else ("Back today, in %s" % _left(left) if left <= SeaClock.CYCLE_MS else "Home in about %s" % _days(left)), "display", Paper.ink())
	var faces: HBoxContainer = HBoxContainer.new()
	faces.add_theme_constant_override("separation", 10)
	v.add_child(faces)
	for c: Dictionary in Js.list(session.store.save.get("crew")):
		if Js.list(o["crew_variant_ids"]).has(float(c["id"])):
			var f: VBoxContainer = VBoxContainer.new()
			f.add_theme_constant_override("separation", 0)
			faces.add_child(f)
			f.add_child(_face(Voyages.hand(c)["filename"], 72))
			Paper.text(f, str(Voyages.hand(c)["name"]), "small", Paper.ink_soft())
	if home:
		Paper.text(v, "They are tied up at the Charterhouse with a tale to tell and a hold to empty.", "body", Paper.ink_soft(), true)
		var b: Pane.PaneButton = Paper.button("Hear their tale", true)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(func() -> void:
			var res: Variant = await session.act("revealVoyage", [float(o["id"])])
			session.persist()
			if res is Dictionary and (res as Dictionary).get("ok") == true:
				_haul = res
				Sound.chest(true)
			else:
				Sound.slack()
			_paint())
		v.add_child(b)
	else:
		Paper.text(v, "Nothing to do but wait. What happens out there was settled when they sailed; you will hear it when they are back. Their seats are held until then.", "body", Paper.ink_soft(), true)


func _paint_haul() -> void:
	var ev: Dictionary = _haul["event"]
	var r: Dictionary = Voyages.route(str(_haul["route"]))
	Paper.text(_body, str(r["name"]).to_upper(), "eyebrow", Paper.ink_soft())
	if ev.get("booty") == true:
		Paper.text(_body, "Massive Booty", "heading", Paper.NIGHT_GOLD)
	Paper.text(_body, str(ev["title"]), "display", Paper.ink())
	Paper.text(_body, str(ev["narrative"]), "body", Paper.ink(), true)
	Paper.rule(_body)
	Paper.stat(_body, "Doubloons", "+%s ⟡" % Js.thousands(float(_haul["earnedDoubloons"])))
	Paper.stat(_body, "Navigation XP", "+%s" % Js.thousands(float(_haul["xpEarned"])))
	if int(_haul["newExpeditionLevel"]) > int(_haul["oldExpeditionLevel"]):
		Paper.text(_body, "Navigation %d." % int(_haul["newExpeditionLevel"]), "body_strong", GREEN)
	for g: Dictionary in Js.list(_haul.get("crewGrants")):
		var up: String = "  ·  Lv %d" % int(g["newLevel"]) if int(g["newLevel"]) > int(g["oldLevel"]) else ""
		Paper.stat(_body, str(g["name"]), "+%s crew XP%s" % [Js.thousands(float(_haul["crewXp"])), up])
	for b: Dictionary in Js.list(_haul.get("earnedBait")):
		Paper.text(_body, "They brought back a %s lure." % ("Golden" if b["type"] == "golden" else "Luminous"), "body_strong", Paper.NIGHT_GOLD)
	for nt: Variant in Js.obj(_haul.get("notices")):
		Paper.text(_body, "They brought back a %s, for the Crew Hall." % str(Js.obj(Crew.notice_defs().get(nt)).get("name", nt)), "body_strong", Paper.NIGHT_GOLD)
	for n: Variant in Js.list(_haul.get("crewLostNames")):
		Paper.text(_body, "%s did not come home. They are remembered in the Crew Hall." % str(n), "body_strong", RED, true)
	var ok: Pane.PaneButton = Paper.button("Back to the board", true)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	ok.pressed.connect(func() -> void:
		_haul = {}
		_paint())
	_body.add_child(ok)


func _paint_log(history: Array) -> void:
	Paper.text(_body, "PAST VOYAGES", "eyebrow", Paper.ink_soft())
	for v: Dictionary in history:
		var ev: Dictionary = (v["events"] as Array)[0]
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_body.add_child(row)
		var c: VBoxContainer = VBoxContainer.new()
		c.add_theme_constant_override("separation", 0)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
		Paper.text(c, "%s  ·  %s" % [Voyages.route(str(v["route"]))["name"], ev["title"]], "body_strong", Paper.ink())
		Paper.text(c, str(ev["narrative"]), "small", Paper.ink_soft(), true)
		var lost: int = Js.list(v.get("crew_lost")).size()
		Paper.text(row, "%s ⟡%s" % [Js.thousands(float(v["total_doubloons"])), "  ·  %d lost" % lost if lost > 0 else ""], "small", RED if lost > 0 else Paper.ink_soft())
