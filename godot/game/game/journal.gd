class_name Journal
extends SideMenu
## THE JOURNAL (Kong, 2026-10-02: "the Salt Road doesn't make sense; give it
## a more sensible title"), in the side menu since 2026-12-28.
##
## STORY: The Long Cast. The five chapters in the list (one not open yet has
## its numeral and nothing else), the job in hand large on the sea with a bar
## for how far, and what Finn has told you written under the chapters. Only
## what you have heard is here, so it keeps his secrets.
##
## PEOPLE: who you know on the water, the ones with something waiting first;
## the ones you have not met are question marks with their water and no more.

const Page = preload("res://game/charter_cards.gd")
const ISLE: Dictionary = { "shallows": "shallows", "open_waters": "open", "deep": "deep", "abyss": "abyss", "ancient_deep": "ancient" }

## The tab to open on.
var tab: String = "story"
var _story_open: bool = false
var _faces: Dictionary = {}


func _init() -> void:
	heading = "The Journal"
	night = false
	live = true
	out_word = "Close"


func _ready() -> void:
	_tab = tab
	super()


func _tabs() -> Array:
	return [["story", "Story"], ["people", "People"]]


func _rest() -> Array:
	return { "story": [440, 320], "people": [130, 0] }.get(_tab, [])


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	if _tab == "people":
		_people(box, v)
	else:
		_story(box, v)


# ── Story ─────────────────────────────────────────────────────────────────────

func _story(box: VBoxContainer, v: VBoxContainer) -> void:
	var st: Variant = Finn.state(session.store, session.uid)
	if not (st is Dictionary):
		return
	var s: Dictionary = st
	var done: Array = Js.list(s.get("questsDone"))
	var level: int = int(Js.num(s.get("fishingLevel")))
	var views: Array = Finn.chapter_views(done, level)
	# The one you are in: the current, or the first not finished.
	var cur: String = ""
	for w: Dictionary in views:
		if w["current"]:
			cur = str(w["chapter"]["id"])
	if cur == "":
		for w: Dictionary in views:
			if not w["complete"]:
				cur = str(w["chapter"]["id"])
				break
	var ids: Array = views.map(func(w: Dictionary) -> String: return str(w["chapter"]["id"]))
	var pick: String = str(_picked(ids, cur if cur != "" else ids[0]))
	for w: Dictionary in views:
		var ch: Dictionary = w["chapter"]
		var id: String = str(ch["id"])
		var tex: Texture2D = Skipper.tex("sea/isle-%s.webp" % ISLE.get(str(ch["band"]), "shallows"))
		var r: Side.Row = _line(box, 96.0, id == pick, tex, "Chapter %s" % str(ch["romanNumeral"]), str(ch["title"]) if w["open"] else "Opens at Fishing %d" % int(ch["minLevel"]),
			"Done" if w["complete"] else ("%d of %d" % [int(w["done"]), int(w["total"])] if w["open"] else ""), func() -> void: _choose(id))
		if not w["open"]:
			LevelsSheet._dim(r)
		if id == pick:
			_chapter_side(v, w, s, id == cur, done, level)
	_told(box, s)


func _chapter_side(v: VBoxContainer, w: Dictionary, s: Dictionary, now: bool, done: Array, level: int) -> void:
	var ch: Dictionary = w["chapter"]
	var isle: Texture2D = Skipper.tex("sea/isle-%s.webp" % ISLE.get(str(ch["band"]), "shallows"))
	if not w["open"]:
		_picture(v, isle, 0.3).self_modulate = Color(0.42, 0.47, 0.52)
		_title(v, "Chapter %s" % str(ch["romanNumeral"]))
		_field.gap(12, v)
		Side.climb(v, "Fishing", level, int(ch["minLevel"]))
		return
	if not now or w["complete"]:
		_picture(v, isle, 0.34)
		_title(v, str(ch["title"]))
		_field.gap(8, v)
		Side.pips(v, int(w["done"]), int(w["total"]))
		_words(v, "Every job done." if w["complete"] else "Finish the chapter before it first.", 26)
		return
	# The job in hand: Finn, what he wants, how far, what it pays.
	var pic: TextureRect = _picture(v, Skipper.tex("finn_portrait.png"), 0.34)
	pic.flip_h = bool((Rules.data()["finnAvatar"] as Dictionary).get("mirrored", true))
	var q: Variant = s.get("quest")
	if q is Dictionary:
		var job: Dictionary = q
		var def: Dictionary = Finn.quest_by_id(job.get("id"))
		var title: Label = Side.word(v, str(job.get("label", def.get("label", ""))), 40, Side.ink(true), true, "title", true)
		title.custom_minimum_size.x = 620
		title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_field.gap(6, v)
		var target: float = float(job.get("target", def.get("target", 1)))
		if job.get("done", false):
			_words(v, "Done. Take it back to Finn.", 28, GOOD)
		elif target > 1.0:
			Side.climb(v, "Best run" if def.get("type") == "zone_streak" else "So far", float(job["have"]), target)
		Side.numbers(v, [["%s ⟡" % Js.thousands(float(def.get("reward", 0))), "he pays"], ["+%s" % Js.thousands(float(def.get("xp", 0))), "Fishing XP"]], 40)
	else:
		_title(v, "Finn has work for you" if not Finn.next_quest(done, level).is_empty() else str(ch["title"]))
	_field.gap(10, v)
	Side.pips(v, int(w["done"]), int(w["total"]))
	_words(v, "Jobs in this chapter", 24, Side.soft(true))


static func _line_text(l: Variant) -> String:
	return (str(l) if typeof(l) == TYPE_STRING else str((l as Dictionary)["text"])).replace("*", "")


## What he has told you, on the cream where it can be read: the last of it,
## and all of it when asked.
func _told(box: VBoxContainer, s: Dictionary) -> void:
	var heard: Array = []
	for b: Dictionary in Finn.d()["beats"]:
		if Js.list(s.get("seenBeats")).has(b["id"]):
			heard.append(b)
	if s.get("revealed", false):
		heard.append(Finn.d()["reveal"])
	if heard.is_empty():
		return
	_head(box, "What Finn has told you")
	heard.reverse()
	for b: Dictionary in heard.slice(0, heard.size() if _story_open else 1):
		var words: Array = (b["lines"] as Array).map(func(l: Variant) -> String: return _line_text(l))
		Side.word(_field.pad(0, box), " ".join(PackedStringArray(words)), 25, Side.ink(false), false, "read", true)
		_field.gap(18, box)
	if heard.size() > 1:
		var more: Side.Say = Side.Say.new("Only the last of it" if _story_open else "All he has told you", 24, Side.soft(false), Side.ink(false))
		more.under = true
		more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		more.pressed.connect(func() -> void:
			_story_open = not _story_open
			_paint())
		_field.pad(0, box).add_child(more)


# ── People ────────────────────────────────────────────────────────────────────

func _water_name(id: String) -> String:
	for w: Dictionary in Chart.WATERS:
		if w["id"] == id:
			return str(w["name"])
	return "the open sea"


## How they look out on the water (their mooring's), so the face here is the
## one you meet.
static func _look(f: Dictionary) -> Dictionary:
	for m: Dictionary in Rules.data()["regulars"]["moorings"]:
		if m["folkId"] == f["id"]:
			return BuyerPanel.look(m)
	return { "color": f["face"].get("characterColor", "default"), "hat": f["face"].get("hat") }


## Their face, drawn once.
func _face(f: Dictionary) -> Texture2D:
	if not _faces.has(f["id"]):
		_faces[f["id"]] = Avatar.texture_of((f["face"] as Dictionary).merged({ "characterColor": _look(f)["color"], "hat": _look(f)["hat"] }, true), self)
	return _faces[f["id"]]


func _people(box: VBoxContainer, v: VBoxContainer) -> void:
	var by: Dictionary = {}
	for r: Dictionary in Folk.state(session.store, session.uid):
		by[r["folkId"]] = r
	var known: Array = []
	var unknown: Array = []
	for f: Dictionary in Folk.roster():
		var r: Dictionary = by.get(f["id"], {})
		(known if Js.num(r.get("points")) > 0.0 or not Js.list(r.get("seenLines")).is_empty() else unknown).append(f)
	# A fish of theirs in your hold first, then one they wait on, then the rest.
	var rank: Callable = func(f: Dictionary) -> int:
		var r: Dictionary = by.get(f["id"], {})
		return 0 if r.get("wantReady", false) else (1 if r.get("want") != null else 2)
	var ordered: Array = []
	for k: int in 3:
		ordered.append_array(known.filter(func(f: Dictionary) -> bool: return rank.call(f) == k))
	var all: Array = ordered + unknown
	var pick: String = str(_picked(all.map(func(f: Dictionary) -> String: return str(f["id"])), str(all[0]["id"])))
	for f: Dictionary in all:
		var id: String = str(f["id"])
		var r: Dictionary = by.get(id, {})
		var met: bool = known.has(f)
		if met:
			var right: String = "Bring it" if r.get("wantReady", false) else ("Wants a fish" if r.get("want") != null else ("" if r.get("chattedToday", false) else "Say hello"))
			_line(box, 92.0, id == pick, _face(f), str(f["short"]), Folk.TIER_NAME[Folk.tier_for(Js.num(r.get("points")))], right, func() -> void: _choose(id))
		else:
			var row: Side.Row = _line(box, 92.0, id == pick, null, "Someone", _water_name(str(f.get("zoneId", ""))), "", func() -> void: _choose(id))
			# (A question mark, where their face would be.)
			var hb: Node = row.get_child(row.get_child_count() - 1)
			var qm: Label = Side.word(hb, "?", 54, row.soft())
			qm.custom_minimum_size = Vector2(94, 0)
			qm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			hb.move_child(qm, 0)
		if id == pick:
			_who(v, f, r, met)


func _who(v: VBoxContainer, f: Dictionary, r: Dictionary, met: bool) -> void:
	var water: String = _water_name(str(f.get("zoneId", "")))
	if not met:
		Side.word(v, "?", 220, Side.soft(true), true)
		_title(v, "Someone")
		Side.want(_row(v), Skipper.tex("sea/isle-%s.webp" % ISLE.get(str(f.get("zoneId", "")), "shallows")), "", "Out in %s" % water, true, 110.0)
		return
	Page.afloat(v, _look(f), 330.0)
	_title(v, str(f["short"]))
	var points: float = Js.num(r.get("points"))
	var tier: int = Folk.tier_for(points)
	if tier < 4:
		Side.climb(v, Folk.TIER_NAME[tier], points, Folk.TIER_AT[tier + 1])
	else:
		_words(v, Folk.TIER_NAME[4], 28, Paper.NIGHT_GOLD)
	var want: Variant = r.get("want")
	if want == null:
		_words(v, "Out in %s%s" % [water, "." if r.get("chattedToday", false) else ", with a word for you today."], 26)
		return
	var ready: bool = r.get("wantReady", false)
	Side.want(_row(v), Skipper.fish_thumb(str(want["name"])), "", "%s is in your hold. Take it to them." % want["name"] if ready else "Wants a %s" % want["name"], ready, 96.0)
