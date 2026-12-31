extends RefCounted
## Part of Locker (game/locker.gd): YOUR RIG and LOOKS, and the slot data
## behind them. YOUR RIG: the six things you fish with, each saying what it
## does; under them what you own for the one pressed (a hook, a reel and a line
## are only ever bettered, so theirs is the next one and how it comes). LOOKS:
## colour, hat, pet. The Boat tab reads the same data for the hull. Hover to try
## a thing on the real boat, press to wear it; under her its name and what it
## would change, on a small dial and in numbers.
##
## The slot data (options, worn, name_for, look_with, equip, HOW_TO_GET) takes
## a Session and no Locker, so the Shipyard's "Your rig" tab
## reads the same lists and wears things through the same calls: the two
## screens were once two copies and drifted. The tab's builders take the
## Locker as their first parameter; its state stays on the Locker.
## Split out of game/locker.gd on 2026-10-10 for size.

const LockerCrates = preload("res://game/locker_crates.gd")
const RIG: Array = [["rod", "Rod"], ["hook", "Hook"], ["reel", "Reel"], ["line", "Line"], ["bait", "Bait"], ["special", "Special"]]
const LOOKS: Array = [["skin", "Color"], ["hat", "Hat"], ["pet", "Pet"]]
## Bettered rung by rung, never swapped.
const RUNGS: Array[String] = ["hook", "reel", "line"]
## Where to get more, per slot. "boat" is read by the Shipyard's rig tab (the
## Locker's Boat tab has its own line).
const HOW_TO_GET: Dictionary = {
	"rod": "You can find new rods at the Tackle Shop...but the strongest ones need to be discovered!",
	"bait": "Buy it at the Tackle Shop or from traders at sea. You'll find some in crates too!",
	"skin": "Earn achievements to unlock more!",
	"hat": "Buy them with doubloons or find them in crates...but the best ones have to be won or earned!",
	"boat": "Open fishing crates to find new ones!",
	"pet": "Open crates and you might find a new friend!",
	"special": "You can only bring one, so pick your favorite!",
}


# ── The slot data (shared with the Shipyard) ────────────────────────────────────

## The name of what is worn in a slot. bait_id is the bait on the line (the
## HUD's), read only for the bait slot.
static func name_for(session: Session, s: String, bait_id: String) -> String:
	var p: Dictionary = session.profile()
	match s:
		"rod":
			return String(Rules.rod(Js.num(p.get("rod_tier")))["name"])
		"bait":
			return String(Rules.bait(bait_id).get("name", "None"))
		"hook", "reel", "line":
			return str(rung(s, rung_at(session, s))["name"])
		"hat":
			return String(Skipper._find("hats", p.get("equipped_hat")).get("name", "None"))
		"boat":
			return String(Skipper._find("boats", p.get("equipped_boat")).get("name", "Default"))
		"pet":
			return String(Skipper._find("pets", p.get("equipped_pet")).get("name", "None"))
		"special":
			var sid: Variant = p.get("equipped_special")
			return "None" if sid == null else str(special_def(str(sid), p).get("name", sid))
		"skin":
			for c: Dictionary in Rules.data()["characterColors"]:
				if c["id"] == str(Js.nz(p.get("character_color"), "default")):
					return c["name"]
			return "Default"
	return ""


## The hook, reel or line this captain fishes with, as its place on the ladder.
static func rung_at(session: Session, s: String) -> int:
	return clampi(int(Js.num(session.profile().get(s + "_tier"))), 0, (Rules.data()[s + "s"] as Array).size() - 1)


static func rung(s: String, tier: int) -> Dictionary:
	return (Rules.data()[s + "s"] as Array)[tier]


## What a hook, reel or line does: [number, words].
static func rung_does(s: String, tier: int) -> Array:
	if tier <= 0:
		return []
	var it: Dictionary = rung(s, tier)
	match s:
		"hook":
			return ["+%d°" % (tier * 3), "catch zone"]
		"reel":
			return ["%d%%" % int(Js.round((1.0 - float(it["needleSpeedMultiplier"])) * 100.0)), "slower needle"]
	return ["%d%%" % int(Js.round((1.0 - float(it["penaltyMultiplier"])) * 100.0)), "smaller snags"]


## WHAT A THING DOES, in a few words each, the most telling first. Empty for a
## plain one, and for anything that is only a look.
static func brief(session: Session, s: String, id: Variant) -> Array:
	match s:
		"rod":
			return TackleRoom.effect_lines(Rules.effective_rod(float(id), session.profile().get("completionist_effects")))
		"bait":
			var b: Dictionary = Rules.bait(str(id))
			var out: Array = []
			var wait: float = float(Js.nz(b.get("waitMult"), 1.0))
			if wait < 1.0:
				out.append("%d%% faster bites" % int(Js.round((1.0 - wait) * 100.0)))
			if Js.num(b.get("catchZoneBonus")) > 0.0:
				out.append("+%s° catch zone" % Js.text(b["catchZoneBonus"]))
			return out
		"hook", "reel", "line":
			var d: Array = rung_does(s, int(id))
			return [] if d.is_empty() else [" ".join(PackedStringArray(d))]
		"special":
			return [] if id == null else [str(special_def(str(id), session.profile()).get("effect", ""))]
	return []


## What this captain owns for a slot: [id, name, art, pigment, corner note]
## (null id = none). Art "look:<id>" is a captain colour (Skipper.look_art).
static func options(session: Session, s: String) -> Array:
	var p: Dictionary = session.profile()
	var out: Array = []
	var sea_blue: Color = Color(0.32, 0.5, 0.6)
	match s:
		"rod":
			var tiers: Array = [0.0] + session.store.held_rod_tiers(session.uid)
			# In the ladder's order, not the save's (a converted web captain's
			# rods came in the order they were bought).
			tiers.sort()
			for t: Variant in tiers:
				var r: Dictionary = Rules.rod(float(t))
				out.append([float(t), r["name"], "%s_thumb.png" % r.get("slug", ""), Paper.rarity(1.0 + minf(4.0, float(t) / 2.0)), ""])
		"bait":
			for b: Array in session.baits():
				var def: Dictionary = Rules.bait(b[0])
				out.append([b[0], b[1], str(def.get("imageUrl", "")), Color(str(def.get("color", "#5f9fb0"))).darkened(0.15), "×" + Js.thousands(float(b[2]))])
		"skin":
			var owned: Array = Js.list(p.get("unlocked_character_colors"))
			for c: Dictionary in Rules.data()["characterColors"]:
				if c["free"] or Js.includes(owned, c["id"]):
					out.append([c["id"], c["name"], "look:" + str(c["id"]), sea_blue, ""])
		"hat":
			out.append([null, "No hat", "", Paper.INK_FAINT, ""])
			for k: Array in Skipper.hats_by_kind():
				for h: Dictionary in k[2]:
					if Js.includes(Js.list(p.get("unlocked_hats")), h["id"]):
						out.append([h["id"], h["name"], h["restImageUrl"], Color(0.7, 0.48, 0.3), ""])
		"boat":
			var hulls: Array = Js.list(p.get("unlocked_boats"))
			for b: Dictionary in Rules.data()["boats"]:
				# (One earned by level or points is hers from the first wearing.)
				if Js.includes(hulls, b["id"]) or gate_met(session, b):
					out.append([b["id"], b["name"], b["restImageUrl"], sea_blue, ""])
		"special":
			out.append([null, "No special", "", Paper.INK_FAINT, ""])
			# The Sunken Hand's slot, beside the first: the Primeval Eye alone.
			if p.get("has_anglers_patience") == true and (p.get("finn_spoil_free") == "fishing" or p.get("finn_spoil_paid") == "fishing"):
				var eye: Dictionary = special_def("anglers_patience", p)
				out.append(["anglers_patience", eye["name"], str(eye.get("image", "")), Color(str(eye.get("color", "#c4a96a"))).darkened(0.2), "Seated" if p.get("equipped_special_2") == "anglers_patience" else "Hand's slot"])
			for d: Dictionary in Rules.data()["specialItems"]:
				if d["finaleSlotOnly"] or d["id"] == "auto_catcher":
					continue
				if p.get((Rules.data()["specialOwnedColumn"] as Dictionary)[d["id"]]) != true:
					continue
				var e: Dictionary = special_def(str(d["id"]), p)
				out.append([d["id"], e["name"], str(e.get("image", "")), Color(str(e.get("color", "#9aa3ad"))).darkened(0.2), ""])
		"pet":
			out.append([null, "No pet", "", Paper.INK_FAINT, ""])
			for id: Variant in Js.list(p.get("unlocked_pets")):
				var pt: Dictionary = Skipper._find("pets", id)
				if not pt.is_empty():
					out.append([id, pt["name"], pt["restImageUrl"], Color(0.4, 0.58, 0.4), ""])
	return out


## A hull earned by level or points, and earned already (Loadout.equip_boat
## takes the same gate).
static func gate_met(session: Session, d: Dictionary) -> bool:
	if d.get("gate") == null:
		return false
	var p: Dictionary = session.profile()
	return Loadout._gate_met(d["gate"], session.level(), Loadout.nav_level_from_xp(Js.num(p.get("expedition_xp"))), session.store.achievement_points(session.uid))


## WHAT IS STILL TO FIND for a slot (Kong: show how much there is to collect,
## but hidden): rows as options() gives them, named "???", with how each one
## comes last. Only what this game can give: the two hulls the web sold for gems
## are not here, nor is the Eye, which would give the story away. Bait is used
## up, not collected, so it has none.
static func missing(session: Session, s: String) -> Array:
	var p: Dictionary = session.profile()
	var have: Array = options(session, s).map(func(o: Array) -> String: return str(o[0]))
	var out: Array = []
	var add: Callable = func(id: Variant, art: String, how: String) -> void:
		if not have.has(str(id)):
			out.append([id, "???", art, Paper.INK_FAINT, "", how])
	match s:
		"rod":
			for r: Dictionary in Rules.data()["rods"]:
				var how: String = "The Tackle Shop sells this one."
				if r.get("earnedOnly") == true:
					how = "Never sold. This one is earned."
				elif r.get("traderOnly") == true:
					how = "No shop has this one. Someone out at sea might!"
				add.call(float(r["tier"]), "%s_thumb.png" % r.get("slug", ""), how)
		"skin":
			var points: float = session.store.achievement_points(session.uid)
			for m: Array in Achievements.colors():
				add.call(m[1], "look:" + str(m[1]), "Yours at %d achievement points. You have %d." % [int(m[0]), int(points)])
		"hat":
			for h: Dictionary in Skipper.hats_by_kind().reduce(func(all: Array, k: Array) -> Array: return all + k[2], []):
				var hc: Array = Clues.hat_count(p, h)
				add.call(h["id"], h["restImageUrl"], (str(h["how"]) + ("" if hc.is_empty() else " You're at %d." % hc[0])) if h.has("how") else "You get this one for building up the Homestead." if h.get("earned") == true else ("Open crates and you might find it!" if h["crateOnly"] else "The Tackle Shop sells this one."))
		"boat":
			for b: Dictionary in Rules.data()["boats"]:
				var how: String = "Open crates and you might find it!"
				if b.get("gate") != null:
					var g: Dictionary = b["gate"]
					how = "Yours at %d achievement points." % int(Js.round(float(Rules.data()["apPool"]) * float(g["share"]))) if g["kind"] == "ap" else "Yours at %s %d." % ["Fishing" if g["kind"] == "fishing" else "Navigation", int(g["level"])]
				add.call(b["id"], b["restImageUrl"], how)
		"pet":
			for pt: Dictionary in Rules.data()["pets"]:
				add.call(pt["id"], pt["restImageUrl"], "Never from a crate. This one is earned." if pt["earnedOnly"] else "Open crates and you might find it!")
		"special":
			for d: Dictionary in Rules.data()["specialItems"]:
				if d["finaleSlotOnly"] or d["id"] == "auto_catcher":
					continue
				add.call(d["id"], str(special_def(str(d["id"]), p).get("image", "")), "The Tackle Shop sells this one." if Js.truthy(d.get("shopCost")) else "Voyages sometimes bring one home.")
	return out


## [yours, all there are], "none" not counted.
static func tally(session: Session, s: String) -> Array:
	var have: int = options(session, s).filter(func(o: Array) -> bool: return o[0] != null and str(o[0]) != "anglers_patience").size()
	return [have, have + missing(session, s).size()]


## A special as shown (content/port_rules.json specialInfo over the rules):
## the Auto Caster wears the Auto Catcher's name once it is upgraded.
static func special_def(id: String, p: Dictionary) -> Dictionary:
	if id == "auto_caster" and p.get("has_auto_catcher") == true:
		id = "auto_catcher"
	var out: Dictionary = {}
	for d: Dictionary in Rules.data()["specialItems"]:
		if d["id"] == id:
			out = d.duplicate()
	out.merge(Js.obj(Js.obj(Rules.data().get("specialInfo")).get(id)), true)
	return out


## The id worn in a slot. bait_id as name_for.
static func worn(session: Session, s: String, bait_id: String) -> Variant:
	var p: Dictionary = session.profile()
	match s:
		"rod":
			return Js.num(p.get("rod_tier"))
		"bait":
			return bait_id
		"hook", "reel", "line":
			return rung_at(session, s)
		"skin":
			return str(Js.nz(p.get("character_color"), "default"))
		"hat":
			return p.get("equipped_hat")
		"boat":
			return p.get("equipped_boat")
		"pet":
			return p.get("equipped_pet")
		"special":
			var sid: Variant = p.get("equipped_special")
			return "auto_caster" if sid == "auto_catcher" else sid
	return null


## The captain's look with option o (an options() row) tried on; o empty is
## the look as worn. Bait and specials change nothing on her.
static func look_with(session: Session, s: String, o: Array) -> Dictionary:
	var look: Dictionary = Skipper.look_of(session.profile())
	if not o.is_empty():
		match s:
			"rod":
				look["rodSlug"] = Rules.rod(float(o[0])).get("slug")
			"skin":
				look["color"] = o[0]
			"hat":
				look["hat"] = o[0]
			"boat":
				look["boat"] = o[0]
			"pet":
				look["pet"] = o[0]
	return look


## Wears id in a slot through the rules (every slot but bait, which is the
## HUD's and never a rule call). Returns the action's result.
static func equip(session: Session, s: String, id: Variant) -> Dictionary:
	var r: Dictionary = {}
	match s:
		"rod":
			r = await session.act("equipTackleRod", [float(id)])
		"skin":
			r = await session.act("updateCharacterColor", [id])
		"hat":
			r = await session.act("equipHat", [id])
		"boat":
			r = await session.act("equipBoat", [id])
		"pet":
			r = await session.act("equipPet", [id, "stern"])
		"special":
			if id == "anglers_patience":
				# Its own slot: press to seat it, again to take it out.
				var seated: bool = session.profile().get("equipped_special_2") == "anglers_patience"
				r = await session.act("equipSecondSpecial", [null if seated else id])
			else:
				r = await session.act("equipSpecialItem", [id])
	return r


# ── The Locker's tab ───────────────────────────────────────────────────────────

## The picture of an options() row; nothing worn is the captain as they come.
static func art_of(session: Session, op: Array) -> Texture2D:
	var art: String = str(op[2])
	if art.begins_with("look:"):
		return Skipper.look_art(art.trim_prefix("look:"))
	return Skipper.shelf_tex(art) if art != "" else Skipper.look_art(session.profile().get("character_color"))


static func build(o: Locker, box: VBoxContainer, v: VBoxContainer) -> void:
	v.alignment = BoxContainer.ALIGNMENT_END
	if o.tab == "looks":
		o._field.tabs(o._field.pad(0, box), LOOKS, o.slot, func(k: Variant) -> void: o.pick_slot(String(k)), 25)
	else:
		rig(o, box)
		var said: String = { "rod": "Your rods", "bait": "Your bait", "special": "Your specials" }.get(o.slot, "The next one")
		var hl: Label = o._head(box, said if o.slot in RUNGS or o.slot == "bait" else counted(o, said, o.slot))
		if not o.slot in RUNGS:
			Side.more(hl, HOW_TO_GET[o.slot])
	o._field.gap(12, box)
	if o.line_out() and o.slot in ["rod", "bait"]:
		o._says(box, "Rods stay put while a line is in the water. Bring it in to change rods." if o.slot == "rod" else "Bait goes on before the cast. Bring the line in to change it.")
	if o.slot in RUNGS:
		next_rung(o, box)
	else:
		if o.slot == "hat":
			hats(o, box)
		elif o.tab == "looks":
			o._head(box, counted(o, { "skin": "Colors", "hat": "Hats", "pet": "Pets" }[o.slot], o.slot))
		if o.slot != "hat":
			shelf(o, box, options(o.session, o.slot) + missing(o.session, o.slot))
		if o.tab == "looks":
			o._how_to(box, HOW_TO_GET[o.slot])
	name_plate(o, v)
	o._does_box = VBoxContainer.new()
	o._does_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o._does_box.add_theme_constant_override("separation", 2)
	# As tall whatever is pointed at, so her name stays where it is.
	o._does_box.custom_minimum_size = Vector2(0, 330 if o.tab == "loadout" else 290)
	v.add_child(o._does_box)
	try_on(o, [])


static func counted(o: Locker, what: String, s: String) -> String:
	var n: Array = tally(o.session, s)
	return "%s  %d of %d" % [what, n[0], n[1]]


## THE RIG: the six pieces, each with what it is, its name and what it does.
static func rig(o: Locker, box: VBoxContainer) -> void:
	var g: GridContainer = o._shelf(box, 3)
	for k: Array in RIG:
		var s: String = k[0]
		var at: Variant = worn(o.session, s, o.hud._bait)
		var tex: Texture2D = null
		if s in RUNGS:
			tex = Skipper.tex(rung_art(s, at))
		elif s == "rod":
			tex = Skipper.tex("%s_thumb.png" % Rules.rod(float(at)).get("slug", ""))
		else:
			for op: Array in options(o.session, s):
				if at != null and str(op[0]) == str(at):
					tex = art_of(o.session, op)
		var does: Array = brief(o.session, s, at)
		var name: String = "None" if at == null else name_for(o.session, s, o.hud._bait)
		var r: Side.Row = o._thing(g, 150.0, s == o.slot, tex, name, "", "", func() -> void: o.pick_slot(s))
		if s == "line":
			dark(r)
		tells(r, does, 1)
		if does.is_empty():
			r.tooltip_text = "Nothing in the slot" if at == null else "Plain, no bonus"
		corner(r, k[1])


## A hook's or reel's picture is the shop's large one: the small file is mostly
## bare round it.
static func rung_art(s: String, tier: int) -> String:
	var it: Dictionary = rung(s, tier)
	return (str(it.get("imageUrl", "")) if s == "line" else TackleRoom._gear_art(it, true)).trim_prefix("/")


## A thin pale line is lost on the cream: drawn darker there, as the shop does.
static func dark(r: Side.Row) -> void:
	if not r.on and r.has_meta("pic"):
		(r.get_meta("pic") as Control).self_modulate = Color(0.55, 0.55, 0.55)


## What a thing does, under its name, a line each.
static func tells(r: Side.Row, lines: Array, most: int) -> void:
	var under: Control = (r.get_meta("pic") as Control).get_parent()
	for i: int in most:
		var l: Label = Side.word(under, str(lines[i]) if i < lines.size() else " ", 19, r.soft(), false, "read")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		Side.fit(Side.give(l), r.custom_minimum_size.x - 14.0, 19, 15)


## What a thing is, small in its corner.
static func corner(r: Side.Row, t: String) -> void:
	var l: Label = Side.word(r, t, 18, r.soft(), false, "read")
	l.position = Vector2(12, 7)


## A hook, a reel and a line: the next one, against yours, and how it comes.
static func next_rung(o: Locker, box: VBoxContainer) -> void:
	var s: String = o.slot
	var at: int = rung_at(o.session, s)
	var all: int = (Rules.data()[s + "s"] as Array).size()
	if at >= all - 1:
		o._says(box, "This is the best %s there is." % s)
	else:
		var it: Dictionary = rung(s, at + 1)
		var right: String = "%d species" % int(it["unlockAt"]) if s == "line" else "%s ⟡" % Js.thousands(float(it["cost"]))
		var op: Array = [at + 1, it["name"], rung_art(s, at + 1), Paper.INK_FAINT, ""]
		var r: Side.Row = o._line(box, 104.0, false, art_of(o.session, op), it["name"], " ".join(PackedStringArray(rung_does(s, at + 1))), right, func() -> void: try_on(o, op))
		if s == "line":
			dark(r)
		pointed(o, r, op)
		o._field.gap(12, box)
		if s == "line":
			o._says(box, "Lines are never sold. Find %d species and it's yours." % int(it["unlockAt"]))
		else:
			var need: int = int(it["levelReq"])
			o._says(box, "The Tackle Shop sells it%s. It goes on by itself." % ("" if need <= o.session.level() else " from Fishing %d" % need))
	# The whole ladder: what she has had, and how much there is still to come.
	o._head(box, "%ss  %d of %d" % [s.capitalize(), at + 1, all])
	var g: GridContainer = o._shelf(box, 4)
	for i: int in all:
		var known: bool = i <= at + 1
		var op: Array = [i, rung(s, i)["name"], rung_art(s, i), Paper.INK_FAINT, ""] if known else [i, "???", rung_art(s, i), Paper.INK_FAINT, "", "Better than the ones before it. They come in order."]
		var r: Side.Row = o._thing(g, 118.0, i == at, art_of(o.session, op), str(op[1]).trim_suffix(" Hook").trim_suffix(" Reel"), "", "", func() -> void: try_on(o, op))
		if i > at:
			Side.shape(r.get_meta("pic"), false)
		elif s == "line":
			dark(r)
		pointed(o, r, op)


## Pointed at, it is tried; left, she is as she was.
static func pointed(o: Locker, r: Side.Row, op: Array) -> void:
	r.mouse_entered.connect(func() -> void: try_on(o, op))
	r.focus_entered.connect(func() -> void: try_on(o, op))
	r.mouse_exited.connect(func() -> void: try_on(o, []))


## Hats by kind, each with its count, what you have and what is still to find.
static func hats(o: Locker, box: VBoxContainer) -> void:
	var all: Array = options(o.session, "hat") + missing(o.session, "hat")
	var bare: Array = all.filter(func(op: Array) -> bool: return op[0] == null)
	for k: Array in Skipper.hats_by_kind():
		var ids: Array = (k[2] as Array).map(func(h: Dictionary) -> String: return h["id"])
		var mine: Array = all.filter(func(op: Array) -> bool: return op[0] != null and ids.has(str(op[0])))
		var got: int = mine.filter(func(op: Array) -> bool: return op.size() <= 5).size()
		o._head(box, "%s  %d of %d" % [k[1], got, mine.size()])
		shelf(o, box, bare + mine)
		bare = []


## What you own for the slot, three to a row: point to try it on, press to
## wear. After it what is still to find, smaller and as shapes: pointed at, it
## says how it comes.
static func shelf(o: Locker, box: VBoxContainer, opts: Array) -> void:
	var g: GridContainer = o._shelf(box, 3)
	var far: GridContainer = null
	var on_now: Variant = worn(o.session, o.slot, o.hud._bait)
	for op: Array in opts:
		if op.size() > 5:
			if far == null:
				o._field.gap(Locker.GAP, box)
				far = o._shelf(box, 5)
			var h: Side.Row = o._thing(far, 104.0, false, LockerCrates.trimmed(art_of(o.session, op)), op[1], "", "", func() -> void: try_on(o, op))
			Side.shape(h.get_meta("pic"), false)
			pointed(o, h, op)
			continue
		var on: bool = (op[0] == null and on_now == null) or (op[0] != null and on_now != null and str(op[0]) == str(on_now))
		var fishes: bool = o.tab == "loadout"
		var r: Side.Row = o._thing(g, 168.0 if fishes else 142.0, on, null if op[0] == null and o.slot == "special" else (LockerCrates.trimmed(art_of(o.session, op)) if o.slot == "pet" and op[0] != null else art_of(o.session, op)), op[1], "" if fishes else op[4], "", func() -> void: choose(o, op[0]))
		if fishes:
			var does: Array = brief(o.session, o.slot, op[0])
			tells(r, does, 2 if o.slot == "rod" else 1)
			if op[4] != "":
				corner(r, op[4])
		pointed(o, r, op)


## The name under her, of what she wears or is trying.
static func name_plate(o: Locker, v: VBoxContainer) -> void:
	o._worn_l = Side.word(v, "", 60, Side.ink(true), true)
	o._does_box = null
	o._trying = ["__"]


## The real boat wears the thing under the pointer; its name and what it would
## change stand under her.
static func try_on(o: Locker, op: Array) -> void:
	if o._trying == op or Motion.closing(o) or o._worn_l == null or not is_instance_valid(o._worn_l):
		return
	o._trying = op
	if o.slot != "bait":
		# (What is not hers yet she does not wear.)
		o._wear(look_with(o.session, o.slot, [] if op.size() > 5 else op))
		if not op.is_empty() and op.size() <= 5 and o.sea._boat.field != null:
			o.sea._boat.field.ring(o.sea._boat.position, 90.0, 0.9, 0.35)
	var shown: String = str(op[1]) if not op.is_empty() else name_for(o.session, o.slot, o.hud._bait)
	if op.is_empty() and worn(o.session, o.slot, o.hud._bait) == null:
		shown = { "hat": "No hat", "pet": "No pet", "special": "No special", "boat": "Your first boat" }.get(o.slot, shown)
	o._worn_l.text = shown
	if o._does_box != null and is_instance_valid(o._does_box):
		says(o, op)


static func blurb(o: Locker, s: String, op: Array) -> String:
	match s:
		"rod":
			var tier: float = float(op[0]) if not op.is_empty() else Js.num(o.session.profile().get("rod_tier"))
			return Kit.clean_copy(str(Rules.rod(tier).get("description", "")))
		"bait":
			return ""
		"hook", "reel", "line":
			return Kit.clean_copy(str(rung(s, int(op[0]) if not op.is_empty() else rung_at(o.session, s)).get("description", "")))
	if s == "special":
		var sid: Variant = (op[0] if not op.is_empty() else o.session.profile().get("equipped_special"))
		if sid == null:
			return "No special in the slot."
		var e: Dictionary = special_def(str(sid), o.session.profile())
		return "%s. %s" % [e.get("effect", ""), Kit.clean_copy(str(e.get("description", "")))]
	if s == "boat":
		return "Just for looks. The Shipyard's upgrades are what make your boat faster."
	return "Just for looks. It won't help you catch anything."


static func choose(o: Locker, id: Variant) -> void:
	var r: Dictionary = {}
	var session: Session = o.session
	var hud: FishingHud = o.hud
	var s: String = o.slot
	if (s == "rod" or s == "bait") and o.line_out():
		return
	if s == "bait":
		hud.set_bait(str(id))
		r = { "ok": true }
	else:
		r = await equip(session, s, id)
		if not is_instance_valid(o):
			return
	session.persist()
	o._refused(r)
	Rumble.tap(10)
	if o.sea._boat.field != null:
		o.sea._boat.field.ring(o.sea._boat.position, 150.0, 1.3, 0.7)
	hud.refresh()
	o._picks.erase("boat")
	o._paint()


# ── What it does to the dial ───────────────────────────────────────────────────

static func says(o: Locker, op: Array) -> void:
	var v: VBoxContainer = o._does_box
	for c: Node in v.get_children():
		v.remove_child(c)
		c.queue_free()
	if op.size() > 5:
		o._words(v, op[5], 26)
		return
	o._words(v, blurb(o, o.slot, op), 22)
	if o.tab != "loadout" or o.slot == "special":
		return
	var p: Dictionary = o.session.profile()
	var effects: Variant = p.get("completionist_effects")
	var mine: Dictionary = Rules.effective_rod(Js.num(p.get("rod_tier")), effects)
	var rod: Dictionary = mine
	var bait_id: String = o.hud._bait
	if not op.is_empty():
		if o.slot == "rod":
			rod = Rules.effective_rod(float(op[0]), effects)
		else:
			bait_id = str(op[0])
	var row: HBoxContainer = o._row(v, 34)
	var dial: ZoneGauge = ZoneGauge.new()
	dial.custom_minimum_size = Vector2(196, 196)
	dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dial.now_zones = zones_for(o, mine, o.hud._bait)
	dial.zones = zones_for(o, rod, bait_id, "" if op.is_empty() else o.slot, 0 if op.is_empty() or not o.slot in RUNGS else int(op[0]))
	row.add_child(dial)
	var each: Array = []
	if o.slot in RUNGS:
		var at: int = rung_at(o.session, o.slot)
		var to: int = at if op.is_empty() else int(op[0])
		var d: Array = rung_does(o.slot, to)
		var had: Array = rung_does(o.slot, at)
		if not d.is_empty():
			each.append(d + ([] if to == at else ["now %s" % (had[0] if not had.is_empty() else "none"), SideMenu.GOOD]))
		if o.slot == "reel":
			dial.pace = float(rung("reel", to)["needleSpeedMultiplier"])
			dial.now_pace = float(rung("reel", at)["needleSpeedMultiplier"])
	elif o.slot == "rod":
		each = against(TackleRoom.effects(mine), TackleRoom.effects(rod))
	if o.slot == "bait":
		change(each, "faster bites", 100.0 - 100.0 * float(Js.nz(Rules.bait(o.hud._bait).get("waitMult"), 1.0)), 100.0 - 100.0 * float(Js.nz(Rules.bait(bait_id).get("waitMult"), 1.0)), "%.0f%%")
		change(each, "catch zone", Js.num(Rules.bait(o.hud._bait).get("catchZoneBonus")), Js.num(Rules.bait(bait_id).get("catchZoneBonus")), "+%d°")
	var s0: bool = mine.get("snagImmune") == true
	var s1: bool = rod.get("snagImmune") == true
	if o.slot == "rod" and (s0 or s1):
		each.append(["Never" if s1 else "Can", "snags"] + ([] if s0 == s1 else ["better" if s1 else "worse", SideMenu.GOOD if s1 else SideMenu.BAD]))
	var nums: VBoxContainer = VBoxContainer.new()
	nums.alignment = BoxContainer.ALIGNMENT_CENTER
	nums.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(nums)
	if each.is_empty():
		Side.word(nums, "Plain, no bonus.", 26, Side.ink(true), true, "read")
	for i: int in range(0, each.size(), 3):
		Side.numbers(nums, each.slice(i, i + 3), 40)
	if o.slot in ["rod", "bait"]:
		# What a streak pays is not this rod's doing: it is on the dial's hover.
		if Pad.on:
			o._words(v, STREAK_TIP, 20, Side.soft(true))
		else:
			dial.mouse_filter = Control.MOUSE_FILTER_STOP
			dial.tooltip_text = Side.folded(STREAK_TIP)


## One rod against another, number by number: what the new one does, and what
## yours does where that differs. What yours does and it does not is said too.
static func against(mine: Array, other: Array) -> Array:
	var had: Dictionary = {}
	for e: Array in mine:
		had[e[1]] = e[0]
	var out: Array = []
	for e: Array in other:
		var was: String = str(had.get(e[1], ""))
		had.erase(e[1])
		var up: bool = _amount(e[0]) > _amount(was)
		out.append([e[0], str(e[1]).to_lower()] + ([] if was == str(e[0]) else ["now " + (was if was != "" else "none"), SideMenu.GOOD if up else SideMenu.BAD]))
	for k: String in had:
		out.append(["None", k.to_lower(), "now " + str(had[k]), SideMenu.BAD])
	return out


static func _amount(t: Variant) -> float:
	return str(t).replace("×", "").replace("+", "").to_float()


## One number, and what it is now when it would change.
static func change(each: Array, label: String, was: float, now: float, fmt: String) -> void:
	# (What it does not touch is not listed.)
	if now == 0.0 and was == 0.0:
		return
	each.append([fmt % now, label] + ([] if now == was else ["now " + fmt % was, SideMenu.GOOD if now > was else SideMenu.BAD]))


const STREAK_TIP: String = "Keep hitting perfects for more XP!"


static func zones_for(o: Locker, rod: Dictionary, bait_id: String, trying: String = "", tier: int = 0) -> Array:
	var p: Dictionary = o.session.profile()
	var lines: Array = Rules.data()["lines"]
	var line: Dictionary = lines[tier if trying == "line" else rung_at(o.session, "line")]
	var level_bonus: float = Rules.level_catch_bonus(float(o.session.level())) + Js.num(Rules.bait(bait_id).get("catchZoneBonus")) + Js.num(rod.get("catchZoneBonus"))
	return Dial.build_zones(3.0, float(tier) if trying == "hook" else Js.num(p.get("hook_tier")), float(line["penaltyMultiplier"]), 1.0, level_bonus, Js.num(rod.get("perfectZoneBonus")) + 1.0)


## A SMALL DIAL: the zones a middling bite would have with what you are
## trying, flat on the ring, and where your catch zone ends now
## as two inked ticks, so a wider or narrower zone shows at a glance.
class ZoneGauge:
	extends Control
	var zones: Array = []
	var now_zones: Array = []
	# A reel: how fast the needle goes with it, and with yours (0: no reel).
	var pace: float = 0.0
	var now_pace: float = 0.0
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _ang(deg: float) -> float:
		return deg_to_rad(deg - 90.0)

	func _catch_span(zs: Array) -> Vector2:
		var lo: float = 999.0
		var hi: float = -1.0
		for z: Array in zs:
			if z[2] == "catch" or z[2] == "perfect":
				lo = minf(lo, float(z[0]))
				hi = maxf(hi, float(z[1]))
		return Vector2(lo, hi)

	func _draw() -> void:
		var c: Vector2 = size / 2.0
		var r: float = minf(size.x, size.y) / 2.0 - 10.0
		draw_circle(c, r + 8.0, Color(Side.OUTLINE, 0.62), true, -1.0, true)
		for z: Array in zones:
			var col: Color = Color(Side.ink(true), 0.2)
			match z[2]:
				"catch":
					col = Color(0.45, 0.74, 0.52)
				"perfect":
					col = Paper.NIGHT_GOLD
				"penalty":
					col = Color(0.78, 0.36, 0.3)
			var a0: float = _ang(float(z[0]))
			var a1: float = _ang(float(z[1]))
			if a1 > a0:
				draw_arc(c, r - 6.0, a0, a1, maxi(4, int((a1 - a0) * 20.0)), col, 12.0, true)
		for k: int in 36:
			var a: float = TAU * k / 36.0
			draw_line(c + Vector2.from_angle(a) * (r + 3.0), c + Vector2.from_angle(a) * (r + (7.0 if k % 3 == 0 else 5.0)), Color(Side.ink(true), 0.45), 1.0, true)
		# Where your catch zone ends today.
		var now: Vector2 = _catch_span(now_zones)
		for d: float in [now.x, now.y]:
			var a: float = _ang(d)
			draw_line(c + Vector2.from_angle(a) * (r - 16.0), c + Vector2.from_angle(a) * (r + 6.0), Color(Side.ink(true), 0.85), 2.0, true)
		# A slow needle so it reads as a dial.
		var na: float = _ang(fposmod(_t * (60.0 if pace <= 0.0 else 110.0 * pace), 360.0))
		if pace > 0.0:
			draw_line(c, c + Vector2.from_angle(_ang(fposmod(_t * 110.0 * now_pace, 360.0))) * (r - 12.0), Color(Side.ink(true), 0.35), 2.0, true)
		draw_line(c, c + Vector2.from_angle(na) * (r - 12.0), Color(Side.ink(true), 0.8), 2.0, true)
		draw_circle(c, 4.0, Side.ink(true))
		var span: Vector2 = _catch_span(zones)
		var f: Font = Kit.font("title", 800)
		var s: String = "%d°" % int(span.y - span.x)
		var w: float = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		draw_string(f, c + Vector2(-w / 2.0, 34.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Side.ink(true))
		var f2: Font = Kit.font("read", 700)
		var s2: String = "catch zone"
		var w2: float = f2.get_string_size(s2, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(f2, c + Vector2(-w2 / 2.0, 54.0), s2, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Side.soft(true))
