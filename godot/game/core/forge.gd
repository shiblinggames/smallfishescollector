class_name Forge
extends RefCounted
## THE FORGE (Godot port, redesigned with Kong 2026-10-04; the web's
## forgeRaidItem / learnForgeRecipe / the Abyssal Accelerator are the base).
## One anvil at the forge island; raid items are held as copies.
##
## DISCOVERY, not a toll: two items on the anvil either take to each other (the
## recipe goes into the book for good, no forging needed to learn it) or they
## do not (the pair is remembered, never tested twice). Fathoms buy RECIPE
## NOTES: one part of an undiscovered recipe that uses something you hold.
## FORGING a discovered recipe takes ONE copy of each part. The tier-3 Abyssal
## recipes need the Don's Abyssal Forge.
##
## TEMPERING: a spare copy and scrap raise an item to +1, +2, +3 (every copy
## held shares the grade); each grade adds a tenth to the item's BONUS part
## (tempered_effects). SALVAGE breaks a copy you do not need into scrap (never
## the last copy of a mounted item). TRANSMUTING (the Accelerator, folded in;
## the Don's "dg_abyssal_accel"): an epic boss item, a second copy of itself and
## scrap make its legendary at once.
##
## The recipes are content/rules.json "forgeRecipes". On the profile:
## forge_recipes_learned (discovered), forge_tried (pairs that would not
## take), forge_notes { result: part }, raid_item_grades { id: grade },
## forge_scrap.

const NOTE_COST: float = 60.0
const TEMPER_SCRAP: Array = [10.0, 25.0, 50.0]
const MAX_GRADE: int = 3
const GRADE_STEP: float = 0.10
const SALVAGE: Dictionary = { "rare": 5.0, "epic": 10.0, "legendary": 25.0, "ancient": 40.0 }
const TRANSMUTE_SCRAP: float = 25.0
## What breaking one down gives before the Forge is theirs, at the Homestead
## (Kong, 2026-12-31: the Forge gets more out of it, a second reason to own it).
const ROUGH: float = 0.5
const EPIC_TO_LEGENDARY: Dictionary = {
	"corsair_cannon": "corsair_prime_cannon", "krusts_carapace": "captains_carapace",
	"cartographers_astrolabe": "captains_astrolabe", "spets_primer": "tollmasters_primer",
	"tell_tale_glass": "admirals_eye", "war_drum": "thunder_drum", "court_fang": "dons_signet",
	"chain_shot": "brackwater_rack",
}
## Effects that are switched on or off, which a grade does not touch.
const FLAGS: Array = ["lethal_save", "ambush_each_phase", "pierce_crit", "ward_refill_on_save", "crit_ramp_turns"]
## Multipliers under 1 that are a cost, not a bonus.
const DOWNSIDES: Array = ["noncrit_damage_mult"]


static func recipes() -> Array:
	return Js.list(Rules.data().get("forgeRecipes"))


static func recipe(result: String) -> Dictionary:
	for r: Dictionary in recipes():
		if r["result"] == result:
			return r
	return {}


static func has_forge(p: Dictionary) -> bool:
	return Gauntlet.owns(p, "forge")


static func has_abyssal(p: Dictionary) -> bool:
	return has_forge(p) and Gauntlet.owns(p, "dg_abyssal_forge")


static func has_transmute(p: Dictionary) -> bool:
	return has_abyssal(p) and Gauntlet.owns(p, "dg_abyssal_accel")


static func counts(list: Array) -> Dictionary:
	var out: Dictionary = {}
	for id: Variant in list:
		out[str(id)] = int(out.get(str(id), 0)) + 1
	return out


static func grade_of(p: Dictionary, id: String) -> int:
	return int(Js.num(Js.obj(p.get("raid_item_grades")).get(id)))


static func pair_key(a: String, b: String) -> String:
	return "%s|%s" % [a, b] if a <= b else "%s|%s" % [b, a]


static func _match(a: String, b: String) -> Dictionary:
	for r: Dictionary in recipes():
		var c: Array = r["components"]
		if c.size() == 2 and ((c[0] == a and c[1] == b) or (c[0] == b and c[1] == a)):
			return r
	return {}


## An item's effects at a grade: each grade adds GRADE_STEP of the bonus part
## (a 1.20 multiplier, +0.02 a grade; a 30% chance, +3%); a cost and an on/off
## effect stay as they are; a chance never passes 1.
static func tempered_effects(effects: Array, grade: int) -> Array:
	if grade <= 0:
		return effects
	var k: float = 1.0 + GRADE_STEP * float(grade)
	var out: Array = []
	for e: Dictionary in effects:
		var t: String = str(e["type"])
		var v: float = float(e["value"])
		var n: float = v
		if FLAGS.has(t) or DOWNSIDES.has(t):
			n = v
		elif t.ends_with("_mult"):
			n = 1.0 + (v - 1.0) * k
		else:
			n = v * k
			if t.ends_with("_chance"):
				n = minf(1.0, n)
		out.append({ "type": t, "value": snappedf(n, 0.0001) })
	return out


## Take one copy; false if none is held.
static func _take(db: CaptainStore, uid: String, id: String) -> bool:
	var held: Array = Js.list(db.me(uid).get("raid_items")).duplicate()
	var i: int = held.find(id)
	if i < 0:
		return false
	held.remove_at(i)
	db.update_profile(uid, { "raid_items": held })
	return true


static func _give(db: CaptainStore, uid: String, id: String) -> void:
	var held: Array = Js.list(db.me(uid).get("raid_items")).duplicate()
	held.append(id)
	db.update_profile(uid, { "raid_items": held })


## After copies leave: an item no longer held comes off the mounts and loses
## its grade.
static func _tidy(db: CaptainStore, uid: String) -> void:
	var p: Dictionary = db.me(uid)
	var held: Array = Js.list(p.get("raid_items"))
	var grades: Dictionary = Js.obj(p.get("raid_item_grades")).duplicate()
	for id: Variant in grades.keys():
		if not held.has(id):
			grades.erase(id)
	db.update_profile(uid, {
		"equipped_raid_items": Js.list(p.get("equipped_raid_items")).filter(func(id: Variant) -> bool: return held.has(id)),
		"raid_item_grades": grades,
	})


static func _scrap(db: CaptainStore, uid: String, n: float) -> void:
	db.update_profile(uid, { "forge_scrap": Js.num(db.me(uid).get("forge_scrap")) + n })


# ── The anvil ────────────────────────────────────────────────────────────────

## Two items on the anvil: a recipe found (and booked), a transmutation, or a
## pair that will not take (remembered).
static func try_pair(db: CaptainStore, uid: String, a: String, b: String) -> Dictionary:
	var p: Dictionary = db.me(uid)
	if not has_forge(p):
		return { "error": "The Forge is locked. Unlock it in the Davy Jones Gauntlet's Locker." }
	if a == b and EPIC_TO_LEGENDARY.has(a):
		if not has_transmute(p):
			return { "fused": false, "kind": "transmute_locked", "result": EPIC_TO_LEGENDARY[a] }
		return { "fused": true, "kind": "transmute", "result": EPIC_TO_LEGENDARY[a] }
	var r: Dictionary = _match(a, b)
	if r.is_empty():
		if not Js.list(p.get("forge_tried")).has(pair_key(a, b)):
			db.add_to_list(uid, "forge_tried", pair_key(a, b))
		return { "fused": false, "kind": "none" }
	if int(Js.nz(r.get("tier"), 2.0)) == 3 and not has_abyssal(p):
		return { "fused": false, "kind": "abyssal_locked" }
	var fresh: bool = not Js.list(p.get("forge_recipes_learned")).has(r["result"])
	if fresh:
		db.add_to_list(uid, "forge_recipes_learned", r["result"])
		db.bump_stat(uid, "forge_recipes_found", 1.0)
	return { "fused": true, "kind": "recipe", "result": r["result"], "discovered": fresh }


static func forge(db: CaptainStore, uid: String, result: String) -> Dictionary:
	var r: Dictionary = recipe(result)
	if r.is_empty():
		return { "error": "Unknown recipe." }
	var p: Dictionary = db.me(uid)
	if not has_forge(p):
		return { "error": "The Forge is locked." }
	if int(Js.nz(r.get("tier"), 2.0)) == 3 and not has_abyssal(p):
		return { "error": "Only the Abyssal Forge can fuse that." }
	if not Js.list(p.get("forge_recipes_learned")).has(result):
		return { "error": "Put the parts on the anvil first to find the recipe." }
	var need: Dictionary = counts(r["components"])
	var have: Dictionary = counts(Js.list(p.get("raid_items")))
	for id: String in need:
		if int(have.get(id, 0)) < int(need[id]):
			return { "error": "You don't hold every part yet." }
	for id: Variant in r["components"]:
		_take(db, uid, str(id))
	_give(db, uid, result)
	_tidy(db, uid)
	db.bump_stat(uid, "raid_items_forged", 1.0)
	return { "ok": true, "result": result }


static func transmute(db: CaptainStore, uid: String, epic: String) -> Dictionary:
	var legend: String = str(EPIC_TO_LEGENDARY.get(epic, ""))
	if legend == "":
		return { "error": "That item can't be transmuted." }
	var p: Dictionary = db.me(uid)
	if not has_transmute(p):
		return { "error": "Transmuting is locked. Unlock the Abyssal Accelerator in the Don's Locker." }
	if int(counts(Js.list(p.get("raid_items"))).get(epic, 0)) < 2:
		return { "error": "Transmuting takes two copies of it." }
	var cost: float = TRANSMUTE_SCRAP
	if Js.num(p.get("forge_scrap")) < cost:
		return { "error": "Transmuting takes %d scrap." % int(cost) }
	_scrap(db, uid, -cost)
	_take(db, uid, epic)
	_take(db, uid, epic)
	_give(db, uid, legend)
	_tidy(db, uid)
	return { "ok": true, "result": legend }


## A recipe note: one part of an undiscovered recipe that uses something held.
static func buy_note(db: CaptainStore, uid: String) -> Dictionary:
	var p: Dictionary = db.me(uid)
	if not has_forge(p):
		return { "error": "The Forge is locked." }
	var held: Array = Js.list(p.get("raid_items"))
	var found: Array = Js.list(p.get("forge_recipes_learned"))
	var notes: Dictionary = Js.obj(p.get("forge_notes"))
	var open: Array = recipes().filter(func(r: Dictionary) -> bool:
		return not found.has(r["result"]) and not notes.has(r["result"]) \
			and (int(Js.nz(r.get("tier"), 2.0)) < 3 or has_abyssal(p)) \
			and Js.list(r["components"]).any(func(c: Variant) -> bool: return held.has(c)))
	if open.is_empty():
		return { "error": "Nothing left to hint at with what you hold." }
	if db.spend(uid, "gauntlet_fathoms", NOTE_COST) == null:
		return { "error": "A note costs %d Fathoms." % int(NOTE_COST) }
	var r: Dictionary = open[int(Dice.next() * open.size())]
	var c: Array = r["components"]
	# Name the part they do NOT hold if there is one: that is the news.
	var part: String = str(c[1]) if held.has(c[0]) and not held.has(c[1]) else str(c[0]) if held.has(c[1]) and not held.has(c[0]) else str(c[0])
	var other: String = str(c[1]) if part == str(c[0]) else str(c[0])
	notes = notes.duplicate()
	notes[r["result"]] = { "part": part, "with": other }
	db.update_profile(uid, { "forge_notes": notes })
	return { "ok": true, "result": r["result"], "part": part, "with": other }


# ── Your items: tempering and salvage ─────────────────────────────────────────

## Whether a grade changes anything (a drum's power is its beat, not a bonus).
static func temperable(id: String) -> bool:
	var base: Array = Armory.effects_of(id)
	return tempered_effects(base, 1) != base


static func temper(db: CaptainStore, uid: String, id: String) -> Dictionary:
	var p: Dictionary = db.me(uid)
	if not has_forge(p):
		return { "error": "The Forge is locked." }
	if not temperable(id):
		return { "error": "Tempering can't strengthen this one." }
	var g: int = grade_of(p, id)
	if g >= MAX_GRADE:
		return { "error": "It is tempered as far as it goes." }
	if int(counts(Js.list(p.get("raid_items"))).get(id, 0)) < 2:
		return { "error": "Tempering takes a spare copy of it." }
	var cost: float = float(TEMPER_SCRAP[g])
	if Js.num(p.get("forge_scrap")) < cost:
		return { "error": "Tempering to +%d takes %d scrap." % [g + 1, int(cost)] }
	_scrap(db, uid, -cost)
	_take(db, uid, id)
	var grades: Dictionary = Js.obj(db.me(uid).get("raid_item_grades")).duplicate()
	grades[id] = float(g + 1)
	db.update_profile(uid, { "raid_item_grades": grades })
	return { "ok": true, "grade": g + 1 }


## The scrap in one of an item, for this captain: all of it once they own the Forge.
static func scrap_in(p: Dictionary, id: String) -> float:
	var full: float = float(SALVAGE.get(str(Armory.item(id).get("rarity", "")), 0.0))
	return full if has_forge(p) else ceilf(full * ROUGH)


static func salvage(db: CaptainStore, uid: String, id: String) -> Dictionary:
	var p: Dictionary = db.me(uid)
	if not has_forge(p):
		return { "error": "The Forge is locked." }
	var it: Dictionary = Armory.item(id)
	var worth: float = float(SALVAGE.get(str(it.get("rarity", "")), 0.0))
	if worth <= 0.0:
		return { "error": "That one can't be broken down." }
	var n: int = int(counts(Js.list(p.get("raid_items"))).get(id, 0))
	if n < 1:
		return { "error": "You don't hold that." }
	if n == 1 and Js.list(p.get("equipped_raid_items")).has(id):
		return { "error": "It is mounted and it is your last. Take it off first." }
	_take(db, uid, id)
	_scrap(db, uid, worth)
	_tidy(db, uid)
	return { "ok": true, "scrap": worth }


# ── The Smithy at home ───────────────────────────────────────────────────────

## THE SMITHY (Kong, 2026-12-31: no more percents; it used to take scrap off the
## bench's prices):
##   level 1  every spare broken down in one press
##   level 2  this Forge, opened from home, once it is theirs
##   level 3  the wanted list, and the raids that drop what is on it marked on
##            the chart (HomeWorks.hunts)
## A SPARE is a copy past the first: one of everything always stays, and all
## that are mounted. An Abyssal one never goes, nor a kind told to stay (profile
## "kept_items"). [{ id, name, n, rank, worth (each), keep }], dearest last.
static func spares(db: CaptainStore, uid: String) -> Array:
	var p: Dictionary = db.me(uid)
	var held: Dictionary = counts(Js.list(p.get("raid_items")))
	var worn: Dictionary = counts(Js.list(p.get("equipped_raid_items")))
	var out: Array = []
	for id: String in held:
		var it: Dictionary = Armory.item(id)
		var rank: int = int(HomeWorks.RANKS.get(str(it.get("rarity", "")), 0))
		var n: int = int(held[id]) - maxi(1, int(worn.get(id, 0)))
		if n > 0 and rank > 0:
			out.append({ "id": id, "name": str(it.get("name", id)), "n": n, "rank": rank, "worth": scrap_in(p, id), "keep": Js.list(p.get("kept_items")).has(id) })
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["rank"] < b["rank"] if a["rank"] != b["rank"] else a["name"] < b["name"])
	return out


## Tell a kind to stay, or let it go again.
static func keep_item(db: CaptainStore, uid: String, id: String) -> Dictionary:
	if HomeWorks.level(db, "smithy") < 1:
		return { "error": "You need the Smithy at home for that." }
	if Armory.item(id).is_empty():
		return { "error": "There is no such thing." }
	var l: Array = Js.list(db.me(uid).get("kept_items")).duplicate()
	var on: bool = not l.has(id)
	if on:
		l.append(id)
	else:
		l.erase(id)
	db.update_profile(uid, { "kept_items": l })
	return { "ok": true, "kept": on }


## Break down one kind's spares, or ("") every spare not told to stay.
static func break_spares(db: CaptainStore, uid: String, id: String = "") -> Dictionary:
	if HomeWorks.level(db, "smithy") < 1:
		return { "error": "You need the Smithy at home for that." }
	var n: int = 0
	var made: float = 0.0
	for o: Dictionary in spares(db, uid):
		if o["id"] == id or (id == "" and not o["keep"]):
			for k: int in int(o["n"]):
				_take(db, uid, o["id"])
			n += int(o["n"])
			made += float(o["n"]) * float(o["worth"])
	if n == 0:
		return { "error": "There's nothing spare to break down." }
	_scrap(db, uid, made)
	_tidy(db, uid)
	return { "ok": true, "broke": float(n), "scrap": made }


# ── The bench, read ──────────────────────────────────────────────────────────

## THE GUIDE: everything an item can become. Each: { result, with (the other
## part), found, hinted, have (the other part is held), locked ("" or what it
## waits for: "abyssal", "accel"), two (it takes a second copy) }. A screen
## must not name a result or a part that is neither found nor hinted.
static func leads(db: CaptainStore, uid: String, id: String) -> Array:
	var p: Dictionary = db.me(uid)
	var held: Array = Js.list(p.get("raid_items"))
	var out: Array = []
	for r: Dictionary in recipes():
		var c: Array = r["components"]
		if not c.has(id):
			continue
		var other: String = str(c[1]) if str(c[0]) == id else str(c[0])
		out.append({ "result": str(r["result"]), "with": other, "two": false,
			"found": Js.list(p.get("forge_recipes_learned")).has(r["result"]), "hinted": Js.obj(p.get("forge_notes")).has(r["result"]),
			"have": held.has(other), "locked": "abyssal" if int(Js.nz(r.get("tier"), 2.0)) == 3 and not has_abyssal(p) else "" })
	if EPIC_TO_LEGENDARY.has(id):
		out.append({ "result": str(EPIC_TO_LEGENDARY[id]), "with": id, "two": true, "found": true, "hinted": false,
			"have": held.count(id) >= 2, "locked": "" if has_transmute(p) else "accel" })
	return out


static func state(db: CaptainStore, uid: String) -> Dictionary:
	var p: Dictionary = db.me(uid)
	var held: Dictionary = counts(Js.list(p.get("raid_items")))
	var found: Array = Js.list(p.get("forge_recipes_learned"))
	var book: Array = []
	for r: Dictionary in recipes():
		if not found.has(r["result"]):
			continue
		var parts: Array = []
		var ready: bool = true
		var need: Dictionary = counts(r["components"])
		for id: Variant in r["components"]:
			parts.append({ "id": id, "held": int(held.get(str(id), 0)) })
			if int(held.get(str(id), 0)) < int(need[str(id)]):
				ready = false
		var tier: int = int(Js.nz(r.get("tier"), 2.0))
		book.append({ "result": r["result"], "tier": tier, "parts": parts, "ready": ready and (tier < 3 or has_abyssal(p)) })
	var undiscovered: int = recipes().filter(func(r: Dictionary) -> bool: return not found.has(r["result"])).size()
	return {
		"forge": has_forge(p), "abyssal": has_abyssal(p), "transmute": has_transmute(p),
		"fathoms": Js.num(p.get("gauntlet_fathoms")), "scrap": Js.num(p.get("forge_scrap")),
		"held": held, "grades": Js.obj(p.get("raid_item_grades")), "mounted": Js.list(p.get("equipped_raid_items")),
		"book": book, "undiscovered": undiscovered, "total": recipes().size(),
		"notes": Js.obj(p.get("forge_notes")), "tried": Js.list(p.get("forge_tried")),
	}


# ── Effects, in words ─────────────────────────────────────────────────────────

const _PCT_UP: Dictionary = {
	"boss_damage_mult": "damage to bosses", "nonboss_damage_mult": "damage to escorts", "crit_damage_mult": "critical damage",
	"afflicted_damage_mult": "damage to burning, frozen or weakened ships", "first_shot_mult": "damage on your first shot",
	"max_hp_mult": "hull", "avenge_elite_mult": "damage once an elite is down", "fire_damage_mult": "Fire damage",
	"volley_damage_mult": "Volley damage", "mega_damage_mult": "Mega damage",
}
const _CHANCE: Dictionary = {
	"burn_chance": "chance to set them burning", "freeze_chance": "chance to freeze them", "parry_chance": "chance to parry a hit",
	"first_blow_parry_chance": "chance to parry the first blow", "charge_on_hit_chance": "chance a hit loads a charge",
	"reload_charge_chance": "chance a reload loads a spare charge", "start_charge_chance": "chance to start with a charge",
	"extra_start_charge_chance": "chance to start with an extra charge", "crit_strip_charge": "chance a critical strips an enemy charge",
	"dodge_pierce_chance": "chance to hit through a dodge", "crit_upgrade_chance": "chance a hit turns critical",
	"crit_spread_chance": "chance a critical splashes the rack", "weaken_on_hit": "chance a hit weakens them",
	"corrode_on_hit": "chance a hit corrodes them", "feeble_on_hit": "chance a hit leaves them feeble",
	"crit_charge_refund_chance": "chance a critical refunds its charge",
}


static func effect_line(e: Dictionary) -> String:
	var t: String = str(e["type"])
	var v: float = float(e["value"])
	if _PCT_UP.has(t):
		return "+%s%% %s" % [_n((v - 1.0) * 100.0), _PCT_UP[t]]
	if _CHANCE.has(t):
		return "%s%% %s" % [_n(v * 100.0), _CHANCE[t]]
	match t:
		"incoming_damage_mult": return "-%s%% damage taken" % _n((1.0 - v) * 100.0)
		"noncrit_damage_mult": return "-%s%% damage on ordinary hits" % _n((1.0 - v) * 100.0)
		"ramp_damage_per_turn": return "+%s%% damage every turn the fight goes on" % _n(v * 100.0)
		"lifesteal_pct": return "Heals %s%% of the damage you deal" % _n(v * 100.0)
		"ward_pct": return "A ward worth %s%% of your hull" % _n(v * 100.0)
		"ward_refill_pct": return "The ward refills %s%% each turn" % _n(v * 100.0)
		"parry_reflect_pct": return "A parry sends back %s%% of the hit" % _n(v * 100.0)
		"max_hit_pct": return "No single hit takes more than %s%% of your hull" % _n(v * 100.0)
		"max_hit_chance": return "%s%% chance that cap holds" % _n(v * 100.0)
		"speed_roll_nav_pct": return "+%s%% of your crew's Navigation to speed" % _n(v * 100.0)
		"lethal_save": return "Survives one lethal hit a fight"
		"ambush_each_phase": return "A free shot at the start of each boss phase"
		"pierce_crit": return "Criticals hit through a dodge"
		"ward_refill_on_save": return "The ward refills when you survive a lethal hit"
		"crit_ramp_turns": return "Each critical adds to the next"
	return t.replace("_", " ")


static func _n(x: float) -> String:
	var r: float = snappedf(x, 0.1)
	return str(int(r)) if is_equal_approx(r, round(r)) else str(r)


## The same effect as a number and a few words, for showing large (the words
## short enough to stand under it); [] for one that is not a number.
const _FIGURES: Dictionary = {
	"boss_damage_mult": "Boss damage", "nonboss_damage_mult": "Escort damage", "crit_damage_mult": "Critical damage",
	"afflicted_damage_mult": "To afflicted ships", "first_shot_mult": "First shot", "max_hp_mult": "Hull",
	"avenge_elite_mult": "Once an elite is down", "fire_damage_mult": "Fire damage", "volley_damage_mult": "Volley damage",
	"mega_damage_mult": "Mega damage", "burn_chance": "Burn chance", "freeze_chance": "Freeze chance",
	"parry_chance": "Parry chance", "first_blow_parry_chance": "First blow parried", "charge_on_hit_chance": "Hit loads a charge",
	"reload_charge_chance": "Spare charge reloading", "start_charge_chance": "Start with a charge",
	"extra_start_charge_chance": "Extra first charge", "crit_strip_charge": "Critical strips a charge",
	"dodge_pierce_chance": "Hit through a dodge", "crit_upgrade_chance": "Hit turns critical",
	"crit_spread_chance": "Critical splashes", "weaken_on_hit": "Hit weakens", "corrode_on_hit": "Hit corrodes",
	"feeble_on_hit": "Hit enfeebles", "crit_charge_refund_chance": "Critical refunded", "incoming_damage_mult": "Damage taken",
	"noncrit_damage_mult": "Ordinary hits", "ramp_damage_per_turn": "Damage every turn", "lifesteal_pct": "Damage healed back",
	"ward_pct": "Of hull, as a ward", "ward_refill_pct": "Ward back a turn", "parry_reflect_pct": "Sent back on a parry",
	"max_hit_pct": "Most one hit takes", "max_hit_chance": "Chance that holds", "speed_roll_nav_pct": "Navigation to speed",
}


static func figure(e: Dictionary) -> Array:
	var t: String = str(e["type"])
	if not _FIGURES.has(t):
		return []
	var num: RegEx = RegEx.create_from_string("[+-]?[0-9.]+%")
	var m: RegExMatch = num.search(effect_line(e))
	return [m.get_string(), _FIGURES[t]] if m != null else []


## What follows the number when it is read in a line, where the words under a
## large number would not do.
const _SHORT: Dictionary = {
	"afflicted_damage_mult": "damage to afflicted ships", "first_shot_mult": "first shot damage", "avenge_elite_mult": "damage once an elite is down",
	"burn_chance": "to burn", "freeze_chance": "to freeze", "parry_chance": "to parry", "first_blow_parry_chance": "to parry the first blow",
	"charge_on_hit_chance": "to load a charge on a hit", "reload_charge_chance": "for a spare charge", "start_charge_chance": "to start charged",
	"extra_start_charge_chance": "for an extra first charge", "crit_strip_charge": "to strip a charge", "dodge_pierce_chance": "to hit through a dodge",
	"crit_upgrade_chance": "to turn a hit critical", "crit_spread_chance": "for criticals to splash", "weaken_on_hit": "to weaken", "corrode_on_hit": "to corrode",
	"feeble_on_hit": "to enfeeble", "crit_charge_refund_chance": "to refund a critical", "noncrit_damage_mult": "ordinary hit damage", "lifesteal_pct": "of damage healed",
	"ward_pct": "of hull as a ward", "ward_refill_pct": "of the ward back a turn", "max_hit_pct": "of hull at most a hit", "max_hit_chance": "that cap holds", "speed_roll_nav_pct": "Navigation to speed",
}


## An effect in the fewest words: "+22% boss damage".
static func short(e: Dictionary) -> String:
	var f: Array = figure(e)
	return effect_line(e) if f.is_empty() else "%s %s" % [f[0], _SHORT.get(str(e["type"]), str(f[1]).to_lower())]


## All an item does, each in the fewest words.
static func brief(id: String, grade: int = 0) -> Array:
	var out: Array = tempered_effects(Armory.effects_of(id), grade).map(short)
	var drum: Dictionary = Js.obj(Armory.item(id).get("activated"))
	if not drum.is_empty():
		var c: float = Js.num(drum.get("chance"))
		out.append("Readies a spent order" if c >= 1.0 else "%s%% to ready a spent order" % _n(c * 100.0))
	return out


## ONE THING ON FOR ANOTHER: [what is gained, what is lost], each a list of
## words. off: the ids that come off, on: the one that goes on. What both do
## the same is not said; what changes says both numbers.
static func swap(off: Array, on: String, grades: Dictionary) -> Array:
	var had: Dictionary = {}
	var gain: Array = []
	var lose: Array = []
	for id: Variant in off:
		for e: Dictionary in tempered_effects(Armory.effects_of(str(id)), int(Js.num(grades.get(id)))):
			had[e["type"]] = e
		if not Js.obj(Armory.item(str(id)).get("activated")).is_empty():
			lose.append("the drum")
	for e: Dictionary in tempered_effects(Armory.effects_of(on), int(Js.num(grades.get(on)))):
		var t: String = str(e["type"])
		# A cost: less of your ordinary damage.
		var worse: bool = t == "noncrit_damage_mult"
		if not had.has(t):
			(lose if worse else gain).append(short(e))
			continue
		var a: float = float(had[t]["value"])
		var b: float = float(e["value"])
		if not is_equal_approx(a, b):
			var up: bool = b > a if not (t in ["incoming_damage_mult", "max_hit_pct"]) else b < a
			var f: Array = figure(had[t])
			(gain if up else lose).append(short(e) if f.is_empty() else "%s, was %s" % [short(e), f[0]])
		had.erase(t)
	if not Js.obj(Armory.item(on).get("activated")).is_empty():
		gain.append_array(brief(on).slice(-1))
	for t: String in had:
		if t == "noncrit_damage_mult":
			gain.append("no more " + short(had[t]))
		else:
			lose.append(short(had[t]))
	return [gain, lose]


## An item's lines at a grade.
static func lines(id: String, grade: int = 0) -> Array:
	return tempered_effects(Armory.effects_of(id), grade).map(func(e: Dictionary) -> String: return effect_line(e))
