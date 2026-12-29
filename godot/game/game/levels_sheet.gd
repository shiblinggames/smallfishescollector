class_name LevelsSheet
extends SideMenu
## THE FISHING GUIDE (Kong, 2026-10-02: "the levels page should open from the
## level bar; it does not belong in the Locker"). Opened by pressing the level
## bar: every level and what it brings, the skills alone, Renown, or the
## achievements. In the side menu since 2026-12-28, with pictures and bars in
## place of its lines of small print. Esc or Close shuts it.

## "levels", "skills", "renown" or "achievements": the tab to open on.
var _levels_view: String = "levels"
var _busy: bool = false
## Which badges are listed.
var _earned: bool = false

const SKILL_ART: Dictionary = { "merchants_eye": "sea/market.png", "set_course": "boost_chart.png", "storm_glass": "set_watch.png",
	"full_sail": "boost_wind.png", "autopilot": "refit_turning.png", "quick_sell": "boost_purse.png", "market_sense": "sea/market.png",
	"sky_reader": "telltaleglass.png", "second_recall": "sea/home-house-2.webp", "quick_sell_2": "boost_purse.png", "quick_recall": "sea/home-house-2.webp",
	"quick_sell_3": "boost_purse.png" }
const RENOWN_ART: Dictionary = { "bounty": "sea/market.png", "wisdom": "set_book.png", "patience": "set_watch.png", "providence": "crateclosed.png",
	"plunder": "boost_purse.png", "might": "boost_blade.png", "bulwark": "reinforcedhull.png", "command": "boost_toast.png" }
const BADGE_ORDER: Array = ["rookie", "seasoned", "veteran", "master", "grandmaster"]


func _init() -> void:
	heading = "The Fishing Guide"
	night = false
	live = true
	out_word = "Close"


func _ready() -> void:
	_tab = _levels_view
	super()


func _tabs() -> Array:
	return [["levels", "Every level"], ["skills", "Skills"], ["renown", "Renown"], ["achievements", "Achievements"]]


func _purses() -> Array:
	return [["dbl", Js.num(session.profile().get("doubloons")), "%s ⟡"]] if _tab == "renown" else []


func _place() -> String:
	return _tab + ("yours" if _earned and _tab == "achievements" else "")


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	match _tab:
		"skills": _skills(box, v)
		"renown": _renown(box, v)
		"achievements": _badges(box, v)
		_: _levels(box, v)


## Shut things are dimmer in the list, until picked.
static func _dim(r: Side.Row) -> void:
	if r.has_meta("pic") and not r.on:
		(r.get_meta("pic") as Control).modulate = Color(1, 1, 1, 0.42)


# ── Every level ───────────────────────────────────────────────────────────────

## The picture for one thing a level brings (LevelUp.gains: [kind, words, its
## own picture]).
static func art_of(l: Array) -> Texture2D:
	if l.size() > 2 and l[2] != null:
		return l[2]
	var t: String = str(l[1])
	if l[0] == "Learned":
		for s: Dictionary in Rules.skills():
			if t.begins_with(str(s["name"]) + ":"):
				return Skipper.tex(str(SKILL_ART.get(s["id"], "set_book.png")))
	if l[0] == "Earned":
		# A gift of bait shows the bait.
		if not t.contains("⟡"):
			for b: Dictionary in Rules.data()["baits"]:
				if t.contains(str(b["name"])):
					return Skipper.tex(b.get("imageUrl"))
		return Skipper.tex("boost_purse.png")
	for o: Array in [["Catch zone", "hook_steel_big.png"], ["perfect streak", "hook_gold_big.png"], ["Your hold", "refit_hold.png"], ["Hull speed", "refit_speed.png"],
		["Rudder", "refit_turning.png"], ["Rig ", "refit_pickup.png"], ["Lantern", "refit_lantern.png"], ["at the Shipyard", "refit_hold.png"],
		["Market", "sea/market.png"], ["Roulette", "game_roulette.png"], ["Blackjack", "game_blackjack.png"], ["Minefield", "puzzle_mines.png"],
		["Rigging", "puzzle_rigging.png"], ["The Hold in", "puzzle_hold.png"], ["Pirate King", "game_king.png"], ["The Den", "sea/den.png"], ["Auto Caster", "autocaster.png"], ["Auto Catcher", "autocaster.png"], ["Phantom Hook", "phantomhook.png"], ["Tide Turner", "tideturner.png"], ["Sigil", "perfectedsigil.png"], ["Patience", "set_watch.png"], ["daily challenge", "set_log.png"]]:
		if t.contains(o[0]):
			return Skipper.tex(o[1])
	if t.contains("the portal to it"):
		for k: Array in [["Open Waters", "open"], ["Deep", "deep"], ["Abyss", "abyss"]]:
			if t.contains(k[0]):
				return Skipper.tex("sea/isle-%s.webp" % ("ancient" if t.contains("Ancient") else k[1]))
	return null


## Its name alone, for the list.
static func short_of(l: Array) -> String:
	var t: String = str(l[1])
	if l[0] == "Learned":
		return t.get_slice(":", 0)
	if t.begins_with("Your hold is now a "):
		return t.trim_prefix("Your hold is now a ").get_slice(",", 0) + " for your hold"
	if t.begins_with("The Den:"):
		return "More chips a day at the Den"
	t = t.replace("A full perfect streak pays", "A perfect streak pays")
	return t.replace(" at the Tackle Shop", "").replace(" is open to you, and the portal to it", "").replace(" (free)", "").get_slice(" (", 0).get_slice(": ", 0)


static func _sorted(n: int) -> Array:
	var out: Array = []
	var lines: Array = LevelUp.level_lines(n)
	for sec: String in ["Learned", "Unlocked", "Stronger", "Earned"]:
		out.append_array(lines.filter(func(l: Array) -> bool: return l[0] == sec))
	return out


func _levels(box: VBoxContainer, v: VBoxContainer) -> void:
	var lv: int = session.level()
	var rows: Array = []
	var next: int = 0
	for n: int in range(2, 101):
		var lines: Array = _sorted(n)
		if not lines.is_empty():
			rows.append([n, lines])
			if next == 0 and n > lv:
				next = n
	var first: int = next if next > 0 else 100
	var pick: int = _picked(rows.map(func(r: Array) -> int: return r[0]), first)
	const H: float = 92.0
	var tops: float = 0.0
	for i: int in rows.size():
		var n: int = rows[i][0]
		var lines: Array = rows[i][1]
		var more: int = lines.size() - 1
		var r: Side.Row = _line(box, H, n == pick, art_of(lines[0]), short_of(lines[0]), ("and %d more" % more) if more > 0 else "", "Next, %d" % n if n == next else str(n), func() -> void: _choose(n))
		if n > lv:
			_dim(r)
		if n == first:
			tops = i * H
	# Opened where you are.
	if not _keep.has(_drawn):
		_keep[_drawn] = int(maxf(0.0, tops - H * 2.0))
	_level_side(v, pick, _sorted(pick), lv)


func _level_side(v: VBoxContainer, n: int, lines: Array, lv: int) -> void:
	var num: Label = Side.word(v, str(n), 150, Side.ink(true), true)
	num.add_theme_constant_override("line_spacing", 0)
	Side.word(v, "Fishing level", 34, Side.ink(true), true)
	_field.gap(10, v)
	# Each thing as its picture and its name, three to a row.
	for at: int in range(0, mini(6, lines.size()), 3):
		var row: HBoxContainer = _row(v, 18)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		for l: Array in lines.slice(at, mini(6, at + 3)):
			var one: VBoxContainer = VBoxContainer.new()
			one.mouse_filter = Control.MOUSE_FILTER_IGNORE
			one.custom_minimum_size = Vector2(204, 0)
			one.add_theme_constant_override("separation", 3)
			row.add_child(one)
			var tex: Texture2D = art_of(l)
			if tex != null:
				Side.picture(one, tex, 92.0 if lines.size() > 3 else 128.0, 170.0).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			var name: Label = Side.word(one, short_of(l), 25, Side.ink(true), true, "title", true)
			name.custom_minimum_size = Vector2(204, 0)
	# (One skill alone has room to say what it does.)
	var learned: Array = lines.filter(func(l: Array) -> bool: return l[0] == "Learned")
	if not learned.is_empty():
		_field.gap(6, v)
		_words(v, str(learned[0][1]).substr(str(learned[0][1]).find(": ") + 2), 25)
	_field.gap(14, v)
	if n > lv:
		Side.climb(v, "Fishing", lv, n)
	else:
		_words(v, "Yours.", 27, GOOD)


# ── Skills ────────────────────────────────────────────────────────────────────

func _skills(box: VBoxContainer, v: VBoxContainer) -> void:
	var lv: int = session.level()
	var all: Array = Rules.skills()
	var first: String = str(all[0]["id"])
	for s: Dictionary in all:
		if int(s["level"]) > lv:
			first = str(s["id"])
			break
	var have: int = all.filter(func(s: Dictionary) -> bool: return int(s["level"]) <= lv).size()
	Side.along(_field.pad(0, box), "Learned", have, all.size(), false)
	_field.gap(10, box)
	var pick: String = str(_picked(all.map(func(s: Dictionary) -> String: return str(s["id"])), first))
	for s: Dictionary in all:
		var id: String = s["id"]
		var got: bool = int(s["level"]) <= lv
		var r: Side.Row = _line(box, 92.0, id == pick, Skipper.tex(str(SKILL_ART.get(id, "set_book.png"))), str(s["name"]), "", "Yours" if got else "Fishing %d" % int(s["level"]), func() -> void: _choose(id))
		if not got:
			_dim(r)
		if id != pick:
			continue
		_picture(v, Skipper.tex(str(SKILL_ART.get(id, "set_book.png"))), 0.34)
		_title(v, str(s["name"]))
		_words(v, str(s["text"]), 27)
		_field.gap(14, v)
		if got:
			_words(v, "Yours, for good.", 27, GOOD)
		else:
			Side.climb(v, "Fishing", lv, int(s["level"]))


# ── Renown ────────────────────────────────────────────────────────────────────

## RENOWN (core/renown.gd): past level 100, Fishing and Navigation each earn
## points to spend on their own board; a respec token clears one.
func _renown(box: VBoxContainer, v: VBoxContainer) -> void:
	var keys: Array = []
	for sk: String in ["fishing", "nav"]:
		for s: Dictionary in Renown.STATS[sk]:
			keys.append(str(s["id"]))
	var pick: String = str(_picked(keys, keys[0]))
	_says(box, "Past level 100 your XP earns points. Each one makes something better, for good.")
	for sk: String in ["fishing", "nav"]:
		var st: Dictionary = RulesApi.run(session.store, session.uid, "renownState", [sk])
		var free: int = int(st["available"])
		_head(box, "%s%s" % ["Fishing" if sk == "fishing" else "Navigation", ", %d to spend" % free if free > 0 else ""])
		for s: Dictionary in Renown.STATS[sk]:
			var id: String = s["id"]
			var pts: float = Js.num(Js.obj(st["alloc"]).get(id))
			var r: Side.Row = _line(box, 84.0, id == pick, Skipper.tex(RENOWN_ART[id]), str(s["name"]), Renown.total_text(s, pts) if pts > 0.0 else str(s["unit"]).capitalize(), "%d point%s" % [int(pts), "" if pts == 1.0 else "s"] if pts > 0.0 else "", func() -> void: _choose(id))
			if not st["reached"]:
				_dim(r)
			if id == pick:
				_renown_side(v, sk, s, st, pts)


func _renown_side(v: VBoxContainer, sk: String, s: Dictionary, st: Dictionary, pts: float) -> void:
	var title: String = "Fishing" if sk == "fishing" else "Navigation"
	_picture(v, Skipper.tex(RENOWN_ART[s["id"]]), 0.28)
	_title(v, str(s["name"]))
	_words(v, str(s["blurb"]), 25)
	Side.word(v, Renown.total_text(s, pts if pts > 0.0 else 1.0), 56, Paper.NIGHT_GOLD, true)
	_words(v, "Each point adds %s." % Renown.total_text(s, 1.0) if pts > 0.0 else "for each point", 25)
	_field.gap(10, v)
	if not st["reached"]:
		var lv: int = session.level() if sk == "fishing" else Loadout.nav_level_from_xp(Js.num(session.profile().get("expedition_xp")))
		Side.climb(v, title, lv, 100)
		return
	var free: int = int(st["available"])
	if free > 0:
		_button(v, "Spend a point", func() -> void: _act("allocateRenown", [sk, s["id"]]), _busy)
		_words(v, "%d to spend" % free, 24)
	else:
		var pg: Array = st["progress"]
		Side.climb(v, "XP to the next point", float(pg[0]), float(pg[1]))
	if int(st["spent"]) <= 0:
		return
	_field.gap(12, v)
	var tokens: int = int(st["respecs"])
	if tokens > 0:
		_button(v, "Take back every %s point" % title, func() -> void: _act("respecRenown", [sk]), _busy, true)
		_words(v, "Uses a token. You have %d." % tokens, 24)
	else:
		_button(v, "Buy a token for %s ⟡" % Js.thousands(Renown.RESPEC_COST), func() -> void: _act("buyRenownRespec", []), _busy or Js.num(session.profile().get("doubloons")) < Renown.RESPEC_COST, true)
		_words(v, "A token takes back every %s point, to spend again." % title, 24)


func _act(op: String, args: Array) -> void:
	if _busy:
		return
	_busy = true
	_paint()
	var r: Variant = await session.act(op, args)
	_busy = false
	if not is_inside_tree():
		return
	if _refused(r):
		Sound.slack()
	else:
		session.persist()
		Sound.plip()
	_paint()


# ── Achievements ──────────────────────────────────────────────────────────────

## ACHIEVEMENTS (port rules): your points, the colours they unlock (the only
## way to a colour), and every badge the port can award.
func _badges(box: VBoxContainer, v: VBoxContainer) -> void:
	var pts: float = Achievements.points(session.store, session.uid)
	var nx: Array = Achievements.next_color(pts)
	var have: Array = Js.list(session.profile().get("unlocked_badges"))
	var defs: Array = Achievements.defs()
	defs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return BADGE_ORDER.find(a["difficulty"]) < BADGE_ORDER.find(b["difficulty"]))
	var mine: Array = defs.filter(func(d: Dictionary) -> bool: return Js.includes(have, d["id"]))
	var left: Array = defs.filter(func(d: Dictionary) -> bool: return not Js.includes(have, d["id"]))
	var shown: Array = mine if _earned else left
	var names: Dictionary = {}
	for cc: Dictionary in Rules.data()["characterColors"]:
		names[cc["id"]] = cc["name"]
	Side.along(_field.pad(0, box), "Points to the next colour" if not nx.is_empty() else "Points, every colour yours", pts, float(nx[0]) if not nx.is_empty() else pts, false)
	_field.gap(8, box)
	var cols: Array = Achievements.colors()
	var keys: Array = cols.map(func(m: Array) -> String: return "color:" + str(m[1])) + defs.map(func(d: Dictionary) -> String: return str(d["id"]))
	var pick: String = str(_picked(keys, "color:" + str(nx[1]) if not nx.is_empty() else keys[0]))
	var cg: GridContainer = _shelf(box, 6)
	for m: Array in cols:
		var key: String = "color:" + str(m[1])
		var r: Side.Row = _thing(cg, 128.0, key == pick, Skipper.look_art(m[1]), str(names.get(m[1], m[1])), "", "", func() -> void: _choose(key))
		if pts < float(m[0]):
			_dim(r)
		if key == pick:
			_picture(v, Skipper.look_art(m[1]), 0.42)
			_title(v, str(names.get(m[1], m[1])))
			_field.gap(12, v)
			if pts < float(m[0]):
				Side.climb(v, "Achievement points", pts, float(m[0]))
			else:
				_words(v, "Yours to wear.", 27, GOOD)
	_field.gap(18, box)
	_field.tabs(_field.pad(0, box), [["left", "Badges to earn, %d" % left.size()], ["mine", "Earned, %d" % mine.size()]], "mine" if _earned else "left", func(k: Variant) -> void:
		_earned = str(k) == "mine"
		_paint(), 24)
	_field.gap(8, box)
	var g: GridContainer = _shelf(box, 4)
	for d: Dictionary in shown:
		var id: String = str(d["id"])
		var r: Side.Row = _thing(g, 158.0, id == pick, Skipper.tex(d["imageUrl"]), str(d["name"]), "", "", func() -> void: _choose(id))
		if not _earned:
			_dim(r)
	for d: Dictionary in defs:
		if str(d["id"]) == pick:
			badge_side(self, v, d, Js.includes(have, d["id"]), 0.0, 0.0)


## One badge, large: what it is for and what it is worth (the Captain's Log
## uses it too, with how far along you are).
static func badge_side(m: SideMenu, v: VBoxContainer, d: Dictionary, got: bool, now: float, target: float) -> void:
	var p: TextureRect = m._picture(v, Skipper.tex(d.get("imageUrl", d.get("image"))), 0.36)
	if not got:
		p.self_modulate = Color(0.55, 0.6, 0.62, 0.8)
	m._title(v, str(d.get("name", d.get("label", ""))))
	m._words(v, str(d.get("description", d.get("desc", ""))), 27)
	m._field.gap(10, v)
	if got:
		m._words(v, "Earned.", 27, GOOD)
	elif target > 1.0:
		Side.climb(v, "So far", now, target)
	Side.numbers(v, [["+%d" % int(Js.num(d.get("points"))), "point" if Js.num(d.get("points")) == 1.0 else "points"]], 46)
