class_name Portal
extends RefCounted
## THE HOMESTEAD PORTAL AND THE FREE RECALL, a port of lib/seaPortal,
## lib/seaRecall and buyPortalTier / spendRecall in lib/core/sea.ts (Godot port,
## the rest of the sea, stage 5).
##
## The portal stands off the Homestead. The Shallows comes free with its stone.
## THE HOUSE GROWS IT (Kong, 2026-12-31: "tie portal benefits to the homestead
## upgrades"): each house takes it one water further, once that water's stone, its
## Fishing level and the story are behind you, and nothing is paid (the web sold
## each rung; one bought before this is kept). The great hall adds the northern
## harbour, the Estate every bay you have finished, the Castle anywhere you have
## been, off the chart. From the longhouse on, a recall home remembers where it
## took you from (go_back). Sailing it is free. The
## recall takes you home to the portal's mouth once a sea day/night cycle (48
## minutes), per side of the seam.

const AT: Dictionary = { "x": 2650.0, "y": -620.0, "r": 230.0 }
## Where the recall sets the fishing side down (CROSS_TO.fish).
const HOME_TO: Dictionary = { "x": 2650.0, "y": -190.0, "accent": "#7fd6a0", "name": "the Homestead Portal" }
const RECALL_MS: float = 48.0 * 60000.0
const RECALL_COL: Dictionary = { "fishing": "last_recall_fish_at", "expedition": "last_recall_exp_at" }


static func tiers() -> Array:
	return Rules.data()["portalTiers"]


static func tier_def(tier: int) -> Dictionary:
	for t: Dictionary in tiers():
		if int(t["tier"]) == tier:
			return t
	return {}


static func inside(x: float, y: float) -> bool:
	return Vector2(x - float(AT["x"]), y - float(AT["y"])).length() < float(AT["r"])


## Has a cache chest in this rung's water been opened?
static func has_stone_for(tier: int, discovered: Array) -> bool:
	var t: Dictionary = tier_def(tier)
	if t.is_empty():
		return false
	for i: Dictionary in Rules.data()["isles"]:
		if i["kind"] == "cache" and i["band"] == t["band"] and Js.includes(discovered, i["id"]):
			return true
	return false


## The house that takes the portal to rung n (1 is the Shallows, with none).
static func house_for(n: int) -> int:
	return n - 1


## The house's name as a sentence has it: "the cottage", "the Estate".
static func house_name(house: int) -> String:
	var n: String = str(Homestead.data()["house"][house]["name"])
	return "the " + n.trim_prefix("A ") if n.begins_with("A ") else n.replace("The ", "the ")


## What this rung still waits for, "" for nothing.
static func wants(db: CaptainStore, uid: String, n: int) -> String:
	var t: Dictionary = tier_def(n)
	var p: Dictionary = db.me(uid)
	if Homestead.tier(Homestead.of(db)) < house_for(n):
		return "Opens with %s" % house_name(house_for(n))
	var need: int = int(Js.num((Rules.data()["zones"]["minLevel"] as Dictionary).get(t["band"])))
	if Rules.level_from_xp(Js.num(p.get("fishing_xp"))) < need:
		return "Needs Fishing %d" % need
	var lock: String = Finn.water_lock(str(t["band"]), 999, Js.list(p.get("finn_quests_done")), p.get("waters_kept"))
	if lock != "":
		return lock.trim_suffix(".")
	return "" if has_stone_for(n, Js.list(db.save.get("discoveries"))) else "Needs its portal stone"


static func reaches(db: CaptainStore, uid: String, n: int) -> bool:
	var bought: int = int(Js.num(Js.nz(db.me(uid).get("portal_tier"), 1.0)))
	return (n > 1 and n <= bought) or wants(db, uid, n) == "" or (n == 1 and bought > 1)


## The furthest rung it reaches (0: a dead well).
static func furthest(db: CaptainStore, uid: String) -> int:
	var out: int = 0
	for t: Dictionary in tiers():
		if reaches(db, uid, int(t["tier"])):
			out = int(t["tier"])
	return out


# ── The north ─────────────────────────────────────────────────────────────────

## The bays whose last fight is behind this captain. (A bay not finished is
## never named here.)
static func bays(db: CaptainStore, uid: String) -> Array:
	var done: Array = Campaign.cleared_set(db, uid, db.me(uid))
	return (Campaign.water()["bays"] as Array).filter(func(b: Dictionary) -> bool:
		return (Campaign.chapters() as Array).any(func(c: Dictionary) -> bool: return c["id"] == b["id"] and done.has(c["lastNodeId"])))


## Just inside a bay, on the side the harbour is.
static func bay_mouth(b: Dictionary) -> Vector2:
	var c: Vector2 = Vector2(float(b["centre"]["x"]), float(b["centre"]["y"]))
	var hub: Dictionary = Campaign.water()["hub"]
	return c + (Vector2(float(hub["x"]), float(hub["y"])) - c).normalized() * float(b["r"]) * 0.86


# ── Back where you were ───────────────────────────────────────────────────────

## Where the last recall took this captain from, or {}.
static func back_to(db: CaptainStore, uid: String) -> Dictionary:
	return Js.obj(db.me(uid).get("recall_from")) if HomeWorks.has(db, "goback") else {}


static func go_back(db: CaptainStore, uid: String) -> Dictionary:
	var at: Dictionary = back_to(db, uid)
	if at.is_empty():
		return { "error": "There's nowhere to go back to." }
	db.update_profile(uid, { "recall_from": null })
	return { "ok": true, "x": at["x"], "y": at["y"] }


static func buy_tier(db: CaptainStore, uid: String) -> Dictionary:
	if HomeWorks.on():
		return { "error": "The house opens the portal. There's nothing to pay." }
	var prof: Dictionary = db.me(uid)
	var discovered: Array = db.save["discoveries"]
	var current: int = int(prof.get("portal_tier", 1) if prof.get("portal_tier") != null else 1)
	var next: Dictionary = tier_def(current + 1)
	if next.is_empty():
		return { "error": "The portal already reaches the Ancient Deep." }
	if not has_stone_for(int(next["tier"]), discovered):
		return { "error": "No stone for %s yet. There is one in a chest out in %s. Go the long way first, and bring it back." % [next["name"], next["name"]] }
	# The port's rule: the portal to a water needs that water's Fishing level.
	if not Js.obj(Rules.data().get("levelGates")).is_empty():
		var need: int = int(Js.num((Rules.data()["zones"]["minLevel"] as Dictionary).get(next["band"])))
		if Rules.level_from_xp(Js.num(prof.get("fishing_xp"))) < need:
			return { "error": "Needs Fishing %d" % need }
		var lock: String = Finn.water_lock(str(next["band"]), 999, Js.list(prof.get("finn_quests_done")), prof.get("waters_kept"))
		if lock != "":
			return { "error": lock }
	var cost: float = float(next["cost"])
	if Js.num(prof.get("doubloons")) < cost:
		return { "error": "That stage costs %s ⟡." % Js.thousands(cost) }
	prof["portal_tier"] = next["tier"]
	var bal: Variant = db.deduct_doubloons(uid, cost)
	if bal == null:
		prof["portal_tier"] = float(current)
		return { "error": "The payment didn't go through." }
	db.ledger(uid, -cost, "Homestead Portal: %s" % next["name"])
	return { "ok": true, "tier": next["tier"], "doubloons": float(bal) }


## How many recalls she may make in how long: one a sea day, two with Second
## Recall, the day halved with Quick Recall (port skills).
static func recall_plan(prof: Dictionary) -> Dictionary:
	var xp: float = Js.num(prof.get("fishing_xp"))
	if prof.get("home_recall") == true:
		# (The Castle's: as often as they like.)
		return { "n": 99, "ms": 60000.0 }
	return {
		# (home_light: the Estate's lighthouse stands.)
		"n": (2 if Rules.has_skill(xp, "second_recall") else 1) + (1 if prof.get("home_light") == true else 0),
		"ms": RECALL_MS * (0.5 if Rules.has_skill(xp, "quick_recall") else 1.0),
	}


## The recalls she made inside the window ending now (ms, oldest first). The
## column holds the last; the port keeps the ones before it alongside.
static func _recent(prof: Dictionary, col: String, ms: float, now: float) -> Array:
	var out: Array = []
	for v: Variant in Js.list(prof.get(col + "_log")) + [prof.get(col)]:
		if v == null:
			continue
		var t: float = Js.parse_ms(v)
		if now - t < ms and not out.has(t):
			out.append(t)
	out.sort()
	return out


static func spend_recall(db: CaptainStore, uid: String, side: String, from: Variant = null) -> Dictionary:
	var r: Dictionary = _spend(db, uid, side)
	# (The longhouse remembers where it took you from.)
	if r["ok"] and from is Dictionary and HomeWorks.has(db, "goback") and is_finite(Js.num(from.get("x"))) and is_finite(Js.num(from.get("y"))):
		db.update_profile(uid, { "recall_from": { "x": Js.num(from["x"]), "y": Js.num(from["y"]) } })
	return r


static func _spend(db: CaptainStore, uid: String, side: String) -> Dictionary:
	if not RECALL_COL.has(side):
		return { "ok": false, "readyAt": null }
	var col: String = RECALL_COL[side]
	var now: float = Clock.now_ms()
	var at: String = Js.iso(now)
	var prof: Dictionary = db.me(uid)
	if Rules.skills().is_empty():
		var cutoff: String = Js.iso(now - RECALL_MS)
		var last: Variant = prof.get(col)
		if last == null or str(last) < cutoff:
			prof[col] = at
			return { "ok": true, "at": at }
		return { "ok": false, "readyAt": Js.iso(Js.parse_ms(last) + RECALL_MS) }
	var plan: Dictionary = recall_plan(prof)
	var recent: Array = _recent(prof, col, float(plan["ms"]), now)
	if recent.size() >= int(plan["n"]):
		return { "ok": false, "readyAt": Js.iso(float(recent[recent.size() - int(plan["n"])]) + float(plan["ms"])) }
	var log: Array = []
	for t: float in recent:
		log.append(Js.iso(t))
	prof[col + "_log"] = log
	prof[col] = at
	return { "ok": true, "at": at }


## Minutes until this side's recall is back (0 when ready).
static func recall_left_ms(prof: Dictionary, side: String) -> float:
	if Rules.skills().is_empty():
		var last: Variant = prof.get(RECALL_COL[side])
		if last == null:
			return 0.0
		return maxf(0.0, Js.parse_ms(last) + RECALL_MS - Clock.now_ms())
	var plan: Dictionary = recall_plan(prof)
	var now: float = Clock.now_ms()
	var recent: Array = _recent(prof, RECALL_COL[side], float(plan["ms"]), now)
	if recent.size() < int(plan["n"]):
		return 0.0
	return maxf(0.0, float(recent[recent.size() - int(plan["n"])]) + float(plan["ms"]) - now)


## How many recalls she has to hand now (port skills; 0 or 1 without them).
static func recalls_ready(prof: Dictionary, side: String) -> int:
	if Rules.skills().is_empty():
		return 1 if recall_left_ms(prof, side) <= 0.0 else 0
	var plan: Dictionary = recall_plan(prof)
	return maxi(0, int(plan["n"]) - _recent(prof, RECALL_COL[side], float(plan["ms"]), Clock.now_ms()).size())
