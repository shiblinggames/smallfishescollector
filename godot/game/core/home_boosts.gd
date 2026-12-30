class_name HomeBoosts
extends RefCounted
## BOOSTS FROM HOME (Kong, 2026-12-28: "how in world of Warcraft you get global
## buffs", "you have to go to the home and activate it and it lasts for a
## certain amount of time"; port rules homeBoosts). Each furniture slot gives
## one: the better the piece in it, the stronger; the bigger the house, the
## longer. One raid boost and one fishing boost at a time, set going at the
## Homestead for a few fish. Nothing here touches the dial.
##
## WHERE IT LIVES: the save's homestead.boosts { raid | fishing: { slot, n,
## until, total } }, which a Charter already shares, so one captain sets it
## going for everyone. THE CLOCK STOPS WHILE NOBODY PLAYS: tick() leaves its
## mark every few seconds (homestead.boostSeen) and a gap in the marks is put
## back on the end.

const GAP_MS: float = 60000.0

## A crewmate's computer may run ahead of the founder's: how far (CrewNet).
static var skew: float = 0.0


static func cfg() -> Dictionary:
	return {} if Rules.web_only else Js.obj(Rules.data().get("homeBoosts"))


static func kinds() -> Dictionary:
	return Js.obj(cfg().get("kinds"))


static func now() -> float:
	return Clock.now_ms() - skew


## A boost's n is a plain number from 1 up ("+3 hull": what the early pieces
## give, so a small ship feels them) and a share below 1 ("+8% hull").
static func words(slot: String, n: float) -> String:
	return str(kinds()[slot]["flat"]) % int(n) if n >= 1.0 else str(kinds()[slot]["effect"]) % int(round(n * 100.0))


## "+3", or "+8%"
static func figure(n: float) -> String:
	return "+%d" % int(n) if n >= 1.0 else "+%d%%" % int(round(n * 100.0))


## What it comes to on a ship: a share of base, never less than the last plain
## number before it, so a better piece is never worse.
static func amount(slot: String, n: float, base: float) -> float:
	if n >= 1.0 or n <= 0.0:
		return maxf(0.0, n)
	var least: float = 0.0
	for x: float in kinds()[slot]["n"]:
		if x >= 1.0:
			least = maxf(least, x)
	return maxf(least, ceil(base * n - 0.001) if slot == "mount" else float(Js.round(base * n)))


## A crate's tier with the odds on its items lifted (Big talk; mult 1.1 to 1.3).
static func lift(tier: Dictionary, mult: float) -> Dictionary:
	return tier if mult <= 1.0 else tier.merged({ "rarityMult": float(Js.nz(tier.get("rarityMult"), 1.0)) * mult }, true)


## What one furnishing gives (0 for an empty slot).
static func of_item(id: String) -> float:
	var f: Dictionary = Homestead.furnishing(id)
	if f.is_empty() or cfg().is_empty():
		return 0.0
	var opts: Array = Homestead.slot_def(f["slot"])["options"]
	for i: int in opts.size():
		if opts[i]["id"] == id:
			return float((kinds()[f["slot"]]["n"] as Array)[i])
	return 0.0


## The house a boost's place opens with.
static func house_for(slot: String) -> int:
	var d: Dictionary = Homestead.data()
	for r: Dictionary in d["rooms"]:
		if r["id"] == kinds()[slot].get("room"):
			return int(r["needsHouse"])
	for t: int in (d["slots"] as Array).size():
		for f: Dictionary in (d["furniture"] as Array).slice(0, int(d["slots"][t])):
			if f["slot"] == slot:
				return t
	return 0


## How many badges, pets or giants are in a room.
static func count(db: CaptainStore, uid: String, slot: String) -> int:
	var n: int = 0
	match slot:
		"gallery":
			n = (Homestead.of(db)["pinned"] as Array).size()
		"menagerie":
			n = Js.list(db.me(uid).get("unlocked_pets")).size()
		"trophy":
			n = Js.list(db.me(uid).get("ancient_catches")).size()
	return mini(n, (kinds()[slot]["n"] as Array).size() - 1)


## What a place gives now, by what stands in it (0: nothing there, or not built yet).
static func strength(db: CaptainStore, uid: String, slot: String) -> float:
	if cfg().is_empty() or not kinds().has(slot):
		return 0.0
	var h: Dictionary = Homestead.of(db)
	if kinds()[slot].has("room"):
		return float((kinds()[slot]["n"] as Array)[count(db, uid, slot)]) if Homestead.tier(h) >= house_for(slot) else 0.0
	if cfg().is_empty() or not Homestead.open_slots(h).has(slot):
		return 0.0
	return of_item(str(Homestead.in_slot(h, slot)["id"]))


static func minutes(house: int) -> int:
	var m: Array = cfg()["minutes"]
	return int(int(m[mini(house, m.size() - 1)]) * (1.0 + Js.num(HomeWorks.perk("boosts").get("n")) if house >= 5 else 1.0))


## The same for the home as it is now (the Castle's longer boosts open half way).
static func lasts(db: CaptainStore) -> int:
	return int(minutes(mini(Homestead.tier(Homestead.of(db)), 4)) * (1.0 + HomeWorks.amount(db, "boosts")))


## What is running: [{ side, slot, n, left (ms), total }], raid first.
static func active(db: CaptainStore, side: String = "") -> Array:
	var out: Array = []
	if cfg().is_empty():
		return out
	var all: Dictionary = Js.obj(Js.obj(db.save.get("homestead")).get("boosts"))
	for s: String in ["raid", "fishing"]:
		var b: Dictionary = Js.obj(all.get(s))
		var left: float = Js.num(b.get("until")) - now()
		if left > 0.0 and (side == "" or side == s) and kinds().has(b.get("slot")):
			out.append({ "side": s, "slot": str(b["slot"]), "n": float(b["n"]), "left": left, "total": float(b["total"]) })
	return out


## How strong this one is running now, 0 when it is not.
static func on(db: CaptainStore, slot: String) -> float:
	for b: Dictionary in active(db):
		if b["slot"] == slot:
			return b["n"]
	return 0.0


## A RAID OR A DIVE TAKES IT ABOARD: the raid boost running as it begins counts
## to its end, though the time runs out on the way.
static func aboard(db: CaptainStore, uid: String) -> void:
	if cfg().is_empty():
		return
	var a: Array = active(db, "raid")
	var was: Variant = db.me(uid).get("run_boost")
	if not a.is_empty() or was != null:
		db.update_profile(uid, { "run_boost": null if a.is_empty() else { "slot": a[0]["slot"], "n": a[0]["n"] } })


## 1.12 when the raid being sailed took this boost aboard, else 1.
static func run_mult(db: CaptainStore, uid: String, slot: String) -> float:
	var b: Dictionary = {} if cfg().is_empty() else Js.obj(db.me(uid).get("run_boost"))
	return 1.0 + float(b["n"]) if b.get("slot") == slot else 1.0


## Has this home ever set one going?
static func tried(db: CaptainStore) -> bool:
	return Js.obj(db.save.get("homestead")).has("boosts")


## How many fish one takes (fewer with the great hall's larder).
static func cost(db: CaptainStore) -> int:
	return maxi(1, int(cfg()["fish"]) - int(HomeWorks.amount(db, "larder")))


## The fish it would take, the plainest first: [{ fish_id, name, n }], or []
## when there are too few aboard.
static func fish_for(db: CaptainStore, uid: String) -> Array:
	var all: Array = []
	for st: Dictionary in db.hold_stacks(uid):
		for f: Dictionary in db.save["species"]:
			if float(f["id"]) == float(st["fish_id"]) and Js.num(f.get("sell_value")) > 0.0:
				all.append({ "fish_id": float(st["fish_id"]), "name": str(f["name"]), "n": int(st["quantity"]), "worth": Js.num(f["sell_value"]) })
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["worth"] < b["worth"])
	var want: int = cost(db)
	var out: Array = []
	for f: Dictionary in all:
		if want <= 0:
			break
		f["n"] = mini(f["n"], want)
		want -= f["n"]
		out.append(f)
	return out if want <= 0 else []


## Set one going (it takes the place of the other on its side; the same one
## again starts its time over).
static func light(db: CaptainStore, uid: String, slot: String) -> Dictionary:
	var n: float = strength(db, uid, slot)
	if n <= 0.0:
		return { "error": "There is nothing there to give a boost." }
	var fish: Array = fish_for(db, uid)
	if fish.is_empty():
		return { "error": "It takes %d fish from your hold." % cost(db) }
	for f: Dictionary in fish:
		db.take_from_hold(uid, f["fish_id"], float(f["n"]))
	var h: Dictionary = Homestead.of(db)
	var total: float = float(lasts(db)) * 60000.0
	var b: Dictionary = Js.obj(h.get("boosts")).duplicate(true)
	b[kinds()[slot]["side"]] = { "slot": slot, "n": n, "until": now() + total, "total": total }
	h["boosts"] = b
	h["boostSeen"] = now()
	db.save["homestead"] = h
	return { "ok": true, "slot": slot, "n": n, "total": total }


## The mark that the game is being played (solo, or the founder's game).
static func tick(home: Dictionary) -> void:
	skew = 0.0
	if not home.has("boosts"):
		return
	var t: float = Clock.now_ms()
	var gap: float = t - Js.num(home.get("boostSeen"))
	if home.has("boostSeen") and gap > GAP_MS:
		for b: Dictionary in (home["boosts"] as Dictionary).values():
			if float(b["until"]) > float(home["boostSeen"]):
				b["until"] = float(b["until"]) + gap
	home["boostSeen"] = t


## "12:34"
static func clock(ms: float) -> String:
	var s: int = int(ceil(maxf(0.0, ms) / 1000.0))
	return "%d:%02d" % [s / 60, s % 60]
