class_name CaptainsLog
extends SideMenu
## THE CAPTAIN'S LOG (Godot port of /achievements and /profile; core/journey.gd),
## opened by pressing your name at the top left, in the side menu since
## 2026-12-28:
##   CAPTAIN  who you are: levels, the record in numbers, and on the sea you
##            in your boat with your rarest catches and the crew you sail with
##   STORY    every stop on the campaign you have cleared, its words under it
##            when picked, and where the trail goes next (Finn's words live in
##            the Journal, game/journal.gd)
##   JOURNEY  every goal by pursuit, how far along you are
## A crewmate's face in the Tavern opens their Captain page alone, read only.
## The web's AI voyage log is left out (Kong, 2026-10-05).

const Page = preload("res://game/charter_cards.gd")
const KIND_LABEL: Dictionary = { "story": "Story", "combat": "Battle", "milestone": "Milestone", "shop": "Port of call" }

## The captain read: yours, or a crewmate's (then `own` is false).
var store: CaptainStore
var uid: String
var own: bool = true
## The tab to open on.
var view: String = "captain"
## The pursuit whose goals are listed ("" for the pursuits themselves).
var _group: String = ""


func _init() -> void:
	night = false
	live = true
	out_word = "Close"


func _ready() -> void:
	_tab = view
	heading = "The Captain's Log" if own else "%s's papers" % _name()
	super()


## The log of a crewmate's captain, read from their berth (never adopted as a
## session: nothing here writes, and nothing here rolls a die).
static func for_berth(ch: Charter, key: String) -> CaptainsLog:
	var log: CaptainsLog = CaptainsLog.new()
	log.own = false
	if ch.sessions.has(key):
		var s: Session = ch.sessions[key]
		log.store = s.store
		log.uid = s.uid
		return log
	var b: Dictionary = ch.berth_of(key)
	if b.is_empty():
		return null
	var loaded: Dictionary = SaveFile.deserialize(b["captain"], Captains._species())
	if loaded.has("error"):
		return null
	log.store = CaptainStore.new(loaded["save"])
	log.uid = loaded["save"]["uid"]
	return log


func _name() -> String:
	return str(Js.nz(store.me(uid).get("username"), "Captain"))


func _tabs() -> Array:
	return [["captain", "Captain"], ["story", "Story"], ["journey", "Journey"]] if own else []


func _place() -> String:
	return _tab + _group


func _opened() -> void:
	_group = ""


func _step_back() -> bool:
	if _tab != "journey" or _group == "":
		return false
	_group = ""
	_paint()
	return true


func _rest() -> Array:
	return { "story": [540, 440], "journey": [370, 306] }.get(_tab, [])


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	match _tab:
		"story": _story(box, v)
		"journey": _journey(box, v)
		_: _captain(box, v)


# ── Captain ───────────────────────────────────────────────────────────────────

func _captain(box: VBoxContainer, v: VBoxContainer) -> void:
	var p: Dictionary = store.me(uid)
	var fish: int = Rules.level_from_xp(Js.num(p.get("fishing_xp")))
	var nav: int = Loadout.nav_level_from_xp(Js.num(p.get("expedition_xp")))
	var defs: Array = Achievements.defs()
	var have: Array = Js.list(p.get("unlocked_badges"))
	var badges: int = defs.filter(func(d: Dictionary) -> bool: return Js.includes(have, d["id"])).size()
	Side.along(_field.pad(0, box), "Fishing", fish, 100, false)
	Side.along(_field.pad(0, box), "Navigation", nav, 100, false)
	Side.along(_field.pad(0, box), "Badges", badges, defs.size(), false)
	_head(box, "The record")
	var g: GridContainer = GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 16)
	_field.pad(0, box).add_child(g)
	for r: Array in Journey.record(store, uid):
		# What has never happened is left out.
		var n: String = str(r[1]).replace("depth ", "").get_slice(" of ", 0)
		if n in ["0", "not yet", "0 ⟡"]:
			continue
		var cell: VBoxContainer = VBoxContainer.new()
		cell.custom_minimum_size = Vector2(floorf((_inner() - 32.0) / 3.0), 0)
		cell.add_theme_constant_override("separation", 0)
		g.add_child(cell)
		Side.word(cell, n, 38, Side.ink(false))
		Side.word(cell, str(r[0]), 23, Side.soft(false), false, "read")
	_captain_side(v, p)


func _captain_side(v: VBoxContainer, p: Dictionary) -> void:
	Page.afloat(v, Skipper.look_of(p), 340.0)
	_title(v, _name())
	var hull: Dictionary = Hulls.hull(Hulls.tier_of(p))
	var ship: String = str(Js.nz(p.get("ship_name"), ""))
	_words(v, "%s, %s" % [ship, str(hull.get("name", "Sloop"))] if ship != "" else "Sails the %s" % str(hull.get("name", "Sloop")), 26)
	var fishes: Array = []
	for id: Variant in store.collection_ids(uid):
		var sp: Variant = store.species(float(id))
		if sp != null:
			fishes.append(sp)
	fishes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return [-Js.num(a.get("bite_rarity")), -Js.num(a.get("catch_score")), a["name"]] < [-Js.num(b.get("bite_rarity")), -Js.num(b.get("catch_score")), b["name"]])
	if not fishes.is_empty():
		_field.gap(8, v)
		_words(v, "Rarest catches", 25, Side.soft(true))
		var row: HBoxContainer = _row(v, 16)
		for sp: Dictionary in fishes.slice(0, 5):
			Side.picture(row, Skipper.fish_thumb(sp["name"]), 84.0, 104.0).tooltip_text = str(sp["name"])
	var crew: Array = _crew(p)
	if not crew.is_empty():
		_field.gap(8, v)
		_words(v, "The crew", 25, Side.soft(true))
		var row2: HBoxContainer = _row(v, 16)
		for c: Dictionary in crew.slice(0, 5):
			var m: Dictionary = Crew._member(c, p)
			var fn: String = str(m["filename"])
			if fn != "":
				Side.want(row2, Skipper.tex("card_thumbs/%s.png" % fn.get_basename()), "", str(m["name"]), true, 88.0, 104.0)


## Who stands with them: the ones they chose, else their rarest.
func _crew(p: Dictionary) -> Array:
	var aboard: Array = Crew.live(store)
	var pick: Array = Js.list(p.get("showcase_crew_ids"))
	var shown: Array = aboard.filter(func(c: Dictionary) -> bool: return Js.includes(pick, c["id"]))
	if shown.is_empty():
		shown = aboard.duplicate()
		shown.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return [-Js.num(a.get("rarity")), -Js.num(a.get("xp"))] < [-Js.num(b.get("rarity")), -Js.num(b.get("xp"))])
	# (Two of the same hand are one picture.)
	var met: Dictionary = {}
	return shown.filter(func(c: Dictionary) -> bool:
		var k: Variant = c.get("card_id")
		if met.has(k):
			return false
		met[k] = true
		return true)


# ── Story ─────────────────────────────────────────────────────────────────────

func _story(box: VBoxContainer, v: VBoxContainer) -> void:
	var st: Dictionary = Journey.story(store, uid)
	var done: Array = (st["done"] as Array).duplicate()
	done.reverse()
	var nx: Dictionary = st["next"]
	Side.along(_field.pad(0, box), "The Finndicate", done.size(), st["total"], false)
	_field.gap(10, box)
	var all: Array = ([] if nx.is_empty() else [nx]) + done
	if all.is_empty():
		_says(box, "The campaign water waits past the fog.")
		return
	var pick: String = str(_picked(all.map(func(d: Dictionary) -> String: return str(d["id"])), str(all[0]["id"])))
	for d: Dictionary in all:
		var id: String = str(d["id"])
		var ahead: bool = d == nx
		var tex: Texture2D = NodeSheet.face_of(d["node"])
		_line(box, 92.0, id == pick, tex, str(d["label"]), KIND_LABEL[d["kind"]], "Next" if ahead else "", func() -> void: _choose(id))
		if id != pick:
			continue
		# Its words under it, on the cream where they can be read.
		if str(d["text"]) != "":
			_field.gap(14, box)
			Side.word(_field.pad(0, box), str(d["text"]), 25, Side.ink(false), false, "read", true)
			_field.gap(22, box)
		_picture(v, tex, 0.5)
		_title(v, str(d["label"]))
		_words(v, "The trail goes on here." if ahead else KIND_LABEL[d["kind"]], 27)


# ── Journey ───────────────────────────────────────────────────────────────────

static func _frac(g: Dictionary) -> float:
	if g["done"]:
		return 1.0
	return float(g["current"]) / float(g["target"]) if float(g["target"]) > 0.0 else 0.0


## Nearest first: met goals sink to the bottom, the rest by how close.
static func _nearest(goals: Array) -> Array:
	var out: Array = goals.duplicate()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["done"] != b["done"]:
			return not a["done"]
		return _frac(a) > _frac(b))
	return out


func _journey(box: VBoxContainer, v: VBoxContainer) -> void:
	var gs: Array = Journey.groups(store, uid)
	for g: Dictionary in gs:
		if str(g["title"]) == _group:
			_goals(box, v, g)
			return
	var total: int = 0
	var met: int = 0
	for g: Dictionary in gs:
		total += (g["goals"] as Array).size()
		met += int(g["done"])
	Side.along(_field.pad(0, box), "Goals met", met, total, false)
	_field.gap(10, box)
	var pick: String = str(_picked(gs.map(func(g: Dictionary) -> String: return str(g["title"])), str(gs[0]["title"])))
	for g: Dictionary in gs:
		var key: String = str(g["title"])
		var near: Dictionary = _nearest(g["goals"])[0]
		var n: int = (g["goals"] as Array).size()
		_line(box, 84.0, key == pick, Skipper.tex(near["image"]), key, "", "%d of %d" % [int(g["done"]), n], func() -> void: _choose(key))
		if key != pick:
			continue
		_picture(v, Skipper.tex(near["image"]), 0.34)
		_title(v, key)
		_words(v, str(g["flavor"]), 26)
		_field.gap(10, v)
		Side.climb(v, "Goals met", int(g["done"]), n)
		_field.gap(8, v)
		_button(v, "See the goals", func() -> void:
			_group = key
			_paint())


func _goals(box: VBoxContainer, v: VBoxContainer, g: Dictionary) -> void:
	var back: Side.Say = Side.Say.new("Back to every pursuit", 24, Side.soft(false), Side.ink(false))
	back.under = true
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(func() -> void: _step_back())
	_field.pad(0, box).add_child(back)
	_field.gap(8, box)
	Side.along(_field.pad(0, box), str(g["title"]), int(g["done"]), (g["goals"] as Array).size(), false)
	_field.gap(10, box)
	var goals: Array = _nearest(g["goals"])
	# (Which pursuit is picked is remembered apart from which goal.)
	var pick: String = str(_picks.get("goal:" + _group, goals[0]["id"]))
	for o: Dictionary in goals:
		var id: String = str(o["id"])
		var far: String = "Earned" if o["done"] else ("%s of %s" % [Js.thousands(float(o["current"])), Js.thousands(float(o["target"]))] if float(o["target"]) > 1.0 else "")
		var r: Side.Row = _line(box, 84.0, id == pick, Skipper.tex(o["image"]), str(o["label"]), "", far, func() -> void:
			_picks["goal:" + _group] = id
			_paint())
		if not o["done"]:
			LevelsSheet._dim(r)
		if id == pick:
			LevelsSheet.badge_side(self, v, o, o["done"], float(o["current"]), float(o["target"]))
