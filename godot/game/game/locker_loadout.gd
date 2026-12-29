extends RefCounted
## Part of Locker (game/locker.gd): THE LOADOUT tab and the slot data behind
## it. The slots (Rod, Bait, Special, Look, Hat, Pet; the Boat tab reads the
## same data for the hull); what you own as pictures, hover to try it on the
## real boat, press to wear it; and under her its name and, for rods and bait,
## what they do to the dial against what you have now, on a small dial.
##
## The slot data (options, worn, name_for, look_with, equip, HOW_TO_GET) takes
## a Session and no Locker, so the Shipyard's "Your rig" tab
## reads the same lists and wears things through the same calls: the two
## screens were once two copies and drifted. The tab's builders take the
## Locker as their first parameter; its state stays on the Locker.
## Split out of game/locker.gd on 2026-10-10 for size.

const SLOTS: Array = [["rod", "Rod"], ["bait", "Bait"], ["special", "Special"], ["skin", "Look"], ["hat", "Hat"], ["pet", "Pet"]]
## Where to get more, per slot. "boat" is read by the Shipyard's rig tab (the
## Locker's Boat tab has its own line).
const HOW_TO_GET: Dictionary = {
	"rod": "New rods are sold at the Tackle Shop. Stronger ones unlock as your Fishing level climbs.",
	"bait": "Bait is sold at the Tackle Shop, by the traders out on the water, and found in crates.",
	"skin": "Looks unlock with achievement points (see the Fishing Guide), and come from nowhere else.",
	"hat": "Hats are bought with doubloons. A few only come out of crates.",
	"boat": "Boats come only from fishing crates.",
	"pet": "Pets come out of supply crates.",
	"special": "One special rides with you. The Auto Caster is sold at the Tackle Shop; the others come back from voyages.",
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
			for id: Variant in Js.list(p.get("unlocked_hats")):
				var h: Dictionary = Skipper._find("hats", id)
				if not h.is_empty():
					out.append([id, h["name"], h["restImageUrl"], Color(0.7, 0.48, 0.3), ""])
		"boat":
			for id: Variant in Js.list(p.get("unlocked_boats")):
				var b: Dictionary = Skipper._find("boats", id)
				if not b.is_empty():
					out.append([id, b["name"], b["restImageUrl"], sea_blue, ""])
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
	return Skipper.tex(art.trim_prefix("/")) if art != "" else Skipper.look_art(session.profile().get("character_color"))


static func build(o: Locker, box: VBoxContainer, v: VBoxContainer) -> void:
	v.alignment = BoxContainer.ALIGNMENT_END
	o._field.tabs(o._field.pad(0, box), SLOTS, o.slot, func(k: Variant) -> void: o.pick_slot(String(k)), 25)
	o._field.gap(12, box)
	if o.line_out() and o.slot in ["rod", "bait"]:
		o._says(box, "Rods stay put while a line is in the water. Bring it in to change rods." if o.slot == "rod" else "Bait goes on before the cast. Bring the line in to change it.")
	shelf(o, box, options(o.session, o.slot))
	o._field.gap(12, box)
	o._says(box, HOW_TO_GET[o.slot])
	name_plate(o, v)
	o._does_box = VBoxContainer.new()
	o._does_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o._does_box.add_theme_constant_override("separation", 2)
	# As tall whatever is pointed at, so her name stays where it is.
	o._does_box.custom_minimum_size = Vector2(0, 306 if o.slot in ["rod", "bait"] else 290)
	v.add_child(o._does_box)
	try_on(o, [])


## What you own for the slot, three to a row: point to try it on, press to wear.
static func shelf(o: Locker, box: VBoxContainer, opts: Array) -> void:
	var g: GridContainer = o._shelf(box, 3)
	var on_now: Variant = worn(o.session, o.slot, o.hud._bait)
	for op: Array in opts:
		var on: bool = (op[0] == null and on_now == null) or (op[0] != null and on_now != null and str(op[0]) == str(on_now))
		var r: Side.Row = o._thing(g, 142.0, on, art_of(o.session, op), op[1], op[4], "", func() -> void: choose(o, op[0]))
		r.mouse_entered.connect(func() -> void: try_on(o, op))
		r.focus_entered.connect(func() -> void: try_on(o, op))
		r.mouse_exited.connect(func() -> void: try_on(o, []))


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
		o._wear(look_with(o.session, o.slot, op))
		if not op.is_empty() and o.sea._boat.field != null:
			o.sea._boat.field.ring(o.sea._boat.position, 90.0, 0.9, 0.35)
	var shown: String = str(op[1]) if not op.is_empty() else name_for(o.session, o.slot, o.hud._bait)
	if op.is_empty() and worn(o.session, o.slot, o.hud._bait) == null:
		shown = { "hat": "No hat", "pet": "No pet", "special": "No special", "boat": "The hull she came with" }.get(o.slot, shown)
	o._worn_l.text = shown
	if o._does_box != null and is_instance_valid(o._does_box):
		says(o, op)


static func blurb(o: Locker, s: String, op: Array) -> String:
	match s:
		"rod":
			var tier: float = float(op[0]) if not op.is_empty() else Js.num(o.session.profile().get("rod_tier"))
			return Kit.clean_copy(str(Rules.rod(tier).get("description", "")))
		"bait":
			var id: String = str(op[0]) if not op.is_empty() else o.hud._bait
			return "Plain bait." if float(Js.nz(Rules.bait(id).get("waitMult"), 1.0)) >= 1.0 else ""
	if s == "special":
		var sid: Variant = (op[0] if not op.is_empty() else o.session.profile().get("equipped_special"))
		if sid == null:
			return "No special in the slot."
		var e: Dictionary = special_def(str(sid), o.session.profile())
		return "%s. %s" % [e.get("effect", ""), Kit.clean_copy(str(e.get("description", "")))]
	return "A look and nothing more. It never touches the catch."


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
	o._words(v, blurb(o, o.slot, op), 22)
	if o.slot != "rod" and o.slot != "bait":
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
	dial.zones = zones_for(o, rod, bait_id)
	row.add_child(dial)
	var each: Array = []
	if o.slot == "bait":
		change(each, "faster bites", 100.0 - 100.0 * float(Js.nz(Rules.bait(o.hud._bait).get("waitMult"), 1.0)), 100.0 - 100.0 * float(Js.nz(Rules.bait(bait_id).get("waitMult"), 1.0)), "%.0f%%")
	change(each, "catch zone from the rod", Js.num(mine.get("catchZoneBonus")), Js.num(rod.get("catchZoneBonus")), "+%d°")
	change(each, "catch zone from the bait", Js.num(Rules.bait(o.hud._bait).get("catchZoneBonus")), Js.num(Rules.bait(bait_id).get("catchZoneBonus")), "+%d°")
	change(each, "perfect zone", Js.num(mine.get("perfectZoneBonus")), Js.num(rod.get("perfectZoneBonus")), "+%d°")
	var r0: float = Js.num(mine.get("retryOnMissChance"))
	var r1: float = Js.num(rod.get("retryOnMissChance"))
	if r0 > 0 or r1 > 0:
		change(each, "retry on a miss", r0 * 100.0, r1 * 100.0, "%d%%")
	var x0: float = float(Js.nz(mine.get("perfectXpMult"), 1.0))
	var x1: float = float(Js.nz(rod.get("perfectXpMult"), 1.0))
	if x0 != 1.0 or x1 != 1.0:
		change(each, "XP on a perfect", x0, x1, "×%.2f")
	var s0: bool = mine.get("snagImmune") == true
	var s1: bool = rod.get("snagImmune") == true
	if s0 or s1:
		each.append(["Never" if s1 else "Can", "snags"] + ([] if s0 == s1 else ["better" if s1 else "worse", SideMenu.GOOD if s1 else SideMenu.BAD]))
	var nums: VBoxContainer = VBoxContainer.new()
	nums.alignment = BoxContainer.ALIGNMENT_CENTER
	nums.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(nums)
	if each.is_empty():
		Side.word(nums, "Adds nothing to the dial.", 26, Side.ink(true), true, "read")
	for i: int in range(0, each.size(), 3):
		Side.numbers(nums, each.slice(i, i + 3), 40)
	streak_line(o, v)


## One number, and what it is now when it would change.
static func change(each: Array, label: String, was: float, now: float, fmt: String) -> void:
	# (What it does not touch is not listed.)
	if now == 0.0 and was == 0.0:
		return
	each.append([fmt % now, label] + ([] if now == was else ["now " + fmt % was, SideMenu.GOOD if now > was else SideMenu.BAD]))


static func streak_line(o: Locker, v: VBoxContainer) -> void:
	var n: int = int(Js.num(o.session.profile().get("current_perfect_streak")))
	var lvl: int = o.session.level()
	var t: String = ("Perfect streak running: %d, paying ×%.2f XP. It pays up to ×%.2f at 10." % [n, Rules.streak_mult(n, lvl), Rules.streak_mult(10, lvl)]) if n > 0 else ("No perfect streak running. Ten in a row pays ×%.2f XP at your level." % Rules.streak_mult(10, lvl))
	o._words(v, t, 20, Side.soft(true))


static func zones_for(o: Locker, rod: Dictionary, bait_id: String) -> Array:
	var p: Dictionary = o.session.profile()
	var lines: Array = Rules.data()["lines"]
	var line: Dictionary = lines[clampi(int(Js.num(p.get("line_tier"))), 0, lines.size() - 1)]
	var level_bonus: float = Rules.level_catch_bonus(float(o.session.level())) + Js.num(Rules.bait(bait_id).get("catchZoneBonus")) + Js.num(rod.get("catchZoneBonus"))
	return Dial.build_zones(3.0, Js.num(p.get("hook_tier")), float(line["penaltyMultiplier"]), 1.0, level_bonus, Js.num(rod.get("perfectZoneBonus")) + 1.0)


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
