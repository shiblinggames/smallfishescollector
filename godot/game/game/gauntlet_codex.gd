class_name GauntletCodex
extends SideMenu
## THE CODEX (the web's SynergiesModal): every synergy a descent holds. A
## synergy (confluence) is two powers held together and then TAKEN when it is
## offered at a draft; the Don's convergences fuse two synergies. One taken
## for the first time is DISCOVERED for good (gauntlet_confluences_seen,
## shared by both descents); until then it is a question mark.
##
##   THIS DIVE   (from inside a dive) what this captain's powers make: the
##               synergies online, the ones ready to be offered, the ones a
##               single power away (and which power).
##   ALL         every synergy of the descent.
##
## They stand as pictures on the field; the one picked is large on the sea,
## its two halves under it and what it does at each level. Opened by itself
## from inside a dive (this class), or a tab of the dive's entry screen (fill).

const Rewards = preload("res://game/rewards.gd")

var variant: String = "davy"
var profile: Dictionary = {}
## This captain's run, when opened from inside a dive (boons, taken, takenCv).
var run_cap: Dictionary = {}


func _init() -> void:
	night = true
	wide = 760.0
	heading = "The Codex"


func _ready() -> void:
	_tab = "dive" if not run_cap.is_empty() else "all"
	super._ready()


func _tabs() -> Array:
	return [["dive", "This dive"], ["all", "All synergies"]] if not run_cap.is_empty() else []


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	GauntletCodex.fill(self, box, v, variant, profile, run_cap, _tab == "dive")


# ── What there is ─────────────────────────────────────────────────────────────

## The descent's synergies, then (the Don's) its convergences.
static func _all(variant: String) -> Array:
	return (Gauntlet.confluences() + Js.list(Gauntlet.t().get("convergences"))).filter(func(c: Dictionary) -> bool: return Gauntlet.in_pool(c.get("gauntlet"), variant))


static func _is_conv(e: Dictionary) -> bool:
	var r: Array = Js.list(e.get("requires"))
	return not r.is_empty() and (r[0] as Dictionary).has("confluenceId")


static func _art(e: Dictionary) -> Texture2D:
	var p: String = str(Js.nz(e.get("image"), "")).trim_prefix("/")
	return Skipper.tex(p) if p != "" else null


## A synergy's two halves: [[name, picture], [name, picture]].
static func _halves(e: Dictionary) -> Array:
	return Js.list(e.get("requires")).map(func(r: Dictionary) -> Array:
		var d: Dictionary = Gauntlet.boon_def(str(r["boonId"])) if r.has("boonId") else Gauntlet.confluence_def(str(r["confluenceId"]))
		return [str(d.get("name", "")), _art(d)])


## One entry: { id, name, tex, seen, halves, levels, level, note, kind }.
static func _entry(e: Dictionary, seen: Array, level: int = 0, note: String = "") -> Dictionary:
	return { "id": str(e["id"]), "name": str(e["name"]), "tex": _art(e), "seen": seen.has(e["id"]) or level > 0 or note != "",
		"halves": _halves(e), "levels": Js.list(e.get("levels")).map(func(l: Dictionary) -> String: return str(l.get("desc", ""))),
		"level": level, "note": note, "kind": "convergence" if _is_conv(e) else "synergy" }


## [[heading, a line, [entry, ...]], ...]
static func _sections(variant: String, profile: Dictionary, run_cap: Dictionary) -> Array:
	var seen: Array = Js.list(profile.get("gauntlet_confluences_seen")) + Js.list(run_cap.get("taken")) + Js.list(run_cap.get("takenCv"))
	var all: Array = _all(variant)
	var make: Callable = func(e: Dictionary) -> Dictionary: return _entry(e, seen)
	var out: Array = [["Synergies", "Hold both powers of a pair, then take the synergy when a draft offers it.",
		all.filter(func(e: Dictionary) -> bool: return not _is_conv(e) and not e.get("coop", false)).map(make)]]
	var convs: Array = all.filter(func(e: Dictionary) -> bool: return _is_conv(e))
	if not convs.is_empty():
		out.append(["Convergences", "Two synergies, both taken and online, fused.", convs.map(make)])
	out.append(["Bond powers", "Co-op dives only. Powers that reach your crewmates.", Gauntlet.bonds().map(func(b: Dictionary) -> Dictionary:
		return { "id": str(b["id"]), "name": str(b["name"]), "tex": _art(b), "seen": seen.has(b["id"]), "halves": [], "level": 0, "note": "", "kind": "bond power",
			"levels": Js.list(b["tiers"]).map(func(t: Dictionary) -> String: return str(t.get("desc", ""))) })])
	var crew: Array = all.filter(func(e: Dictionary) -> bool: return not _is_conv(e) and e.get("coop", false) == true)
	if not crew.is_empty():
		out.append(["Crew synergies", "Co-op dives only. A bond power and a power: one captain may hold both, or two captains one each.", crew.map(make)])
	var found: Array = Js.list(profile.get("gauntlet_reactions_seen"))
	out.append(["Reactions", "Co-op dives only. Two captains' elements meeting on one ship. Nobody writes these down for you: set one off to learn it.",
		Js.list(Js.obj(Battle.cfg().get("gauntlet")).get("reactions")).map(func(r: Dictionary) -> Dictionary:
			var parts: Array = [str(r["a"]), str(r["b"])] + ([str(r["c"])] if r.has("c") else [])
			return { "id": "reaction:" + str(r["id"]), "name": str(r["name"]), "tex": null, "seen": found.has(r["id"]), "level": 0, "note": "", "kind": "reaction",
				"halves": parts.map(func(s: String) -> Array: return [s, null]), "levels": [str(r.get("desc", ""))] })])
	return out


static func _dive_sections(variant: String, run_cap: Dictionary) -> Array:
	var owned: Dictionary = Js.obj(run_cap.get("boons"))
	var taken: Array = Js.list(run_cap.get("taken"))
	var taken_cv: Array = Js.list(run_cap.get("takenCv"))
	var on: Array = []
	var ready: Array = []
	var near: Array = []
	for c: Dictionary in _all(variant):
		var conv: bool = _is_conv(c)
		var lv: int = Gauntlet.convergence_level(c, owned, taken) if conv else Gauntlet.confluence_level(c, owned)
		if lv >= 1:
			if (taken_cv if conv else taken).has(c["id"]):
				on.append(_entry(c, [], lv))
			else:
				ready.append(_entry(c, [], lv, "Ready. A draft will offer it."))
		elif not conv:
			var halves: Array = Js.list(c["requires"]).map(func(r: Dictionary) -> String: return str(r["boonId"]))
			var want: Array = halves.filter(func(id: String) -> bool: return Js.num(owned.get(id)) < 1.0)
			if want.size() == 1:
				near.append(_entry(c, [], 0, "One away. Take %s." % Gauntlet.boon_def(want[0]).get("name", want[0])))
	return [["Online", "Taken, and both halves held.", on], ["Ready", "You hold both halves. Take it when a draft offers it.", ready], ["One away", "You hold one half.", near]]


# ── The page ──────────────────────────────────────────────────────────────────

static func fill(m: SideMenu, box: VBoxContainer, v: VBoxContainer, variant: String, profile: Dictionary, run_cap: Dictionary = {}, dive: bool = false) -> void:
	var secs: Array = _dive_sections(variant, run_cap) if dive else _sections(variant, profile, run_cap)
	var by: Dictionary = {}
	for s: Array in secs:
		for e: Dictionary in s[2]:
			by[e["id"]] = e
	# The first one known, else the first.
	var first: Variant = by.keys()[0] if not by.is_empty() else null
	for id: String in by:
		if by[id]["seen"]:
			first = id
			break
	var at: Variant = m._picked(by.keys(), first)
	for s: Array in secs:
		var known: int = s[2].filter(func(e: Dictionary) -> bool: return e["seen"]).size()
		m._head(box, s[0] if dive else "%s, %d of %d found" % [s[0], known, s[2].size()])
		Side.word(m._field.pad(0, box), s[1] if not s[2].is_empty() else "None yet.", 21, Side.soft(true), false, "read", true)
		m._field.gap(8, box)
		if s[2].is_empty():
			continue
		var g: GridContainer = m._shelf(box, 4)
		for e: Dictionary in s[2]:
			var id: String = e["id"]
			var r: Side.Row = m._thing(g, 146.0, at == id, e["tex"] if e["seen"] else null, str(e["name"]) if e["seen"] else "", "", "", func() -> void: m._choose(id))
			if not e["seen"] or e["tex"] == null:
				var l: Label = Side.word(r.get_meta("pic"), "?" if not e["seen"] else _letters(e), 64 if not e["seen"] else 40, Color(r.ink(), 0.45 if not e["seen"] else 1.0))
				l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if at != null:
		_show(m, v, by[at])


## A reaction has no picture: its elements' first letters.
static func _letters(e: Dictionary) -> String:
	return " + ".join(PackedStringArray(e["halves"].map(func(h: Array) -> String: return str(h[0]).left(1))))


static func _show(m: SideMenu, v: VBoxContainer, e: Dictionary) -> void:
	if not e["seen"]:
		Side.word(v, "?", 230, Color(Side.ink(true), 0.8), true)
		m._title(v, "Not found yet")
		m._words(v, "Two captains, two elements, one ship." if e["kind"] == "reaction" else "Take this %s in a dive to learn it." % e["kind"])
		return
	if e["tex"] != null:
		m._picture(v, e["tex"], 0.3)
	m._title(v, e["name"])
	if not e["halves"].is_empty():
		var h: HBoxContainer = m._row(v, 14)
		for i: int in e["halves"].size():
			if i > 0:
				Side.word(h, "+", 44, Side.ink(true), true).size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var half: Array = e["halves"][i]
			var c: VBoxContainer = VBoxContainer.new()
			c.custom_minimum_size = Vector2(150, 0)
			c.alignment = BoxContainer.ALIGNMENT_CENTER
			h.add_child(c)
			if half[1] != null:
				var hp: TextureRect = Side.picture(c, half[1], 84.0, 92.0)
				hp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				# A power stands on blue, a synergy on gold, as in the dive.
				Rewards.backed(hp, Side.TOGETHER if e["kind"] == "convergence" else Side.HELPS)
			Side.word(c, half[0], 22, Side.ink(true), true, "read")
	m._field.gap(12, v)
	# What it does at each level, the live one lit.
	for k: int in e["levels"].size():
		var live: bool = int(e["level"]) == k + 1
		var plain: bool = e["levels"].size() == 1
		m._words(v, e["levels"][k] if plain else "%s   %s" % [Gauntlet.tier_label(k + 1), e["levels"][k]], 26 if live else 23, Paper.NIGHT_GOLD if live else Side.ink(true))
	if e["note"] != "":
		m._field.gap(12, v)
		Side.word(v, e["note"], 28, SideMenu.GOOD if int(e["level"]) > 0 else Side.ink(true), true)
	elif e["levels"].size() > 1 and not e["halves"].is_empty():
		m._field.gap(8, v)
		m._words(v, "Its level is the lower of its two halves'.", 21)
