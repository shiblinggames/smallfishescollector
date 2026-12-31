class_name Rack
extends RefCounted
## THE SMOKEHOUSE (Kong, 2026-12-31: "more quality of life features ... not just
## boring +x% stuff"; it used to add a few percent to every sale):
##   level 1  KEEP a kind of fish: nothing that takes fish in a batch touches it
##            (Sell everything, the buyers, Quick Sell, the traders, the boosts,
##            Drop off). Picking the fish itself still sells it or hands it over.
##   level 2  a RACK at home: fish hang there off your hands, and sell from there
##            at the Market's price of the day
##   level 3  a price of your own on each kind: the rack sells it by itself the
##            morning the Market pays that much. A bigger rack.
## Kept kinds are each captain's own (profile "kept_fish"), and so is their rack
## (save "rack" { fish: { id: { n, ask } }, seen }). seen is the market day it was
## last looked at: the mornings since are read off the market's own history, so a
## game left shut sells on the days it would have. ask is doubloons a fish.

## As far back as the market remembers (Market.tick).
const DAYS: int = 24


static func keeps(db: CaptainStore) -> bool:
	return HomeWorks.level(db, "smokehouse") >= 1


static func prices(db: CaptainStore) -> bool:
	return HomeWorks.level(db, "smokehouse") >= 3


## How many fish it takes (0: no rack yet).
static func room(db: CaptainStore) -> int:
	return int(HomeWorks.gives(db, "smokehouse"))


# ── Keeping fish ──────────────────────────────────────────────────────────────

static func kept(db: CaptainStore, uid: String, fish_id: float) -> bool:
	return keeps(db) and Js.includes(Js.list(db.me(uid).get("kept_fish")), fish_id)


static func keep(db: CaptainStore, uid: String, fish_id: float) -> Dictionary:
	if not keeps(db):
		return { "error": "Build the Smokehouse and you can keep fish." }
	if db.species(fish_id) == null:
		return { "error": "There is no such fish." }
	var l: Array = Js.list(db.me(uid).get("kept_fish")).duplicate()
	var on: bool = not Js.includes(l, fish_id)
	if on:
		l.append(fish_id)
	else:
		l = l.filter(func(x: Variant) -> bool: return float(x) != fish_id)
	db.update_profile(uid, { "kept_fish": l })
	return { "ok": true, "kept": on }


## The hold without what is kept: all that a batch may take.
static func loose(db: CaptainStore, uid: String) -> Array:
	return db.hold_stacks(uid).filter(func(s: Dictionary) -> bool: return not kept(db, uid, float(s["fish_id"])))


static func take_loose(db: CaptainStore, uid: String) -> Array:
	var rows: Array = loose(db, uid)
	for s: Dictionary in rows:
		db.empty_stack(uid, float(s["fish_id"]), float(s["quantity"]))
	return rows


## Why there is nothing to sell in a batch.
static func none(db: CaptainStore, uid: String) -> String:
	return "Your hold is empty." if db.hold_count(uid) <= 0.0 else "You're keeping everything in your hold."


# ── The rack ──────────────────────────────────────────────────────────────────

static func _of(db: CaptainStore) -> Dictionary:
	if not (db.save.get("rack") is Dictionary):
		db.save["rack"] = { "fish": {}, "seen": null }
	return db.save["rack"]


## What hangs there: [{ fish_id, n, ask }] (ask 0: no price set).
static func rows(db: CaptainStore) -> Array:
	var f: Dictionary = Js.obj(Js.obj(db.save.get("rack")).get("fish"))
	var out: Array = []
	for id: float in Js.ids(f):
		var r: Dictionary = f[Js.key(id)]
		out.append({ "fish_id": id, "n": int(Js.num(r.get("n"))), "ask": Js.num(r.get("ask")) if prices(db) else 0.0 })
	return out


static func row(db: CaptainStore, fish_id: float) -> Dictionary:
	for r: Dictionary in rows(db):
		if r["fish_id"] == fish_id:
			return r
	return {}


static func count(db: CaptainStore) -> int:
	var n: int = 0
	for r: Dictionary in rows(db):
		n += int(r["n"])
	return n


static func _put(db: CaptainStore, fish_id: float, n: float, ask: float) -> void:
	var f: Dictionary = _of(db)["fish"]
	if n <= 0.0:
		f.erase(Js.key(fish_id))
	else:
		f[Js.key(fish_id)] = { "n": n, "ask": ask }


static func _shut(db: CaptainStore) -> Dictionary:
	return {} if room(db) > 0 else { "error": "The rack comes with the Smokehouse at level 2." }


## Hang all of one kind that fits.
static func hang(db: CaptainStore, uid: String, fish_id: float) -> Dictionary:
	if not _shut(db).is_empty():
		return _shut(db)
	settle(db, uid)
	var have: float = Js.num(db.hold_qty(uid, fish_id))
	if have <= 0.0:
		return { "error": "You have none of those aboard." }
	var n: float = minf(have, float(room(db) - count(db)))
	if n <= 0.0:
		return { "error": "The rack is full." }
	if not db.take_from_hold(uid, fish_id, n):
		return { "error": "You have none of those aboard." }
	var r: Dictionary = row(db, fish_id)
	_put(db, fish_id, Js.num(r.get("n")) + n, Js.num(r.get("ask")))
	return { "ok": true, "hung": n }


## Everything that is not kept, the dearest first while there is room.
static func hang_all(db: CaptainStore, uid: String) -> Dictionary:
	if not _shut(db).is_empty():
		return _shut(db)
	var all: Array = loose(db, uid)
	if all.is_empty():
		return { "error": none(db, uid) }
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Js.num(db.species_value(a["fish_id"])) > Js.num(db.species_value(b["fish_id"])))
	var n: float = 0.0
	for s: Dictionary in all:
		var r: Dictionary = hang(db, uid, float(s["fish_id"]))
		if r.has("error"):
			break
		n += r["hung"]
	return { "ok": true, "hung": n } if n > 0.0 else { "error": "The rack is full." }


## Back aboard, as many as the hold has room for.
static func take(db: CaptainStore, uid: String, fish_id: float) -> Dictionary:
	settle(db, uid)
	var r: Dictionary = row(db, fish_id)
	if r.is_empty():
		return { "error": "There are none of those on the rack." }
	var n: float = minf(float(r["n"]), float(HomeWorks.hold(db, db.me(uid))) - db.hold_count(uid))
	if n <= 0.0:
		return { "error": "Your hold is full." }
	_put(db, fish_id, float(r["n"]) - n, r["ask"])
	db.add_to_hold(uid, fish_id, n, db.hold_qty(uid, fish_id))
	return { "ok": true, "taken": n }


## Sell one kind off the rack at today's price, or (fish_id < 0) all that is not
## waiting for a price of its own.
static func sell(db: CaptainStore, uid: String, fish_id: float = -1.0) -> Dictionary:
	settle(db, uid)
	var sold: float = 0.0
	var earned: float = 0.0
	for r: Dictionary in rows(db):
		if (fish_id < 0.0 and r["ask"] <= 0.0) or r["fish_id"] == fish_id:
			earned += today(db, r["fish_id"]) * float(r["n"])
			sold += float(r["n"])
			_put(db, r["fish_id"], 0.0, 0.0)
	if sold <= 0.0:
		return { "error": "There's nothing there to sell." }
	return _paid(db, uid, sold, earned)


static func _paid(db: CaptainStore, uid: String, sold: float, earned: float) -> Dictionary:
	var now: float = db.grant(uid, "doubloons", earned)
	db.ledger(uid, earned, "Sold %d fish (rack)" % int(sold))
	db.bump_stat(uid, "fish_sold_doubloons", earned)
	return { "ok": true, "fishSold": sold, "earned": earned, "doubloons": now }


# ── A price of your own ───────────────────────────────────────────────────────

static func _at(db: CaptainStore, fish_id: float, m: float) -> float:
	return Market.price_each(Js.num(db.species_value(fish_id)), m)


## The Market's price now, off the market as it is stored (nothing is rolled).
static func today(db: CaptainStore, fish_id: float) -> float:
	return _at(db, fish_id, Market.read_multiplier(db.save, fish_id))


## The lowest and highest it has paid lately, today with them.
static func lately(db: CaptainStore, fish_id: float) -> Array:
	var out: Array = [today(db, fish_id), today(db, fish_id)]
	for m: Variant in _history(db, fish_id):
		out = [minf(out[0], _at(db, fish_id, float(m))), maxf(out[1], _at(db, fish_id, float(m)))]
	return out


static func _history(db: CaptainStore, fish_id: float) -> Array:
	return Js.list(Js.obj(Js.obj(Market.read(db.save).get("fish")).get(Js.key(fish_id))).get("history"))


## How far one press moves a price: a twentieth of what the fish is worth.
static func step(db: CaptainStore, fish_id: float) -> float:
	return maxf(1.0, Js.round(Js.num(db.species_value(fish_id)) * 0.05))


## The prices that can be asked: more than today's, and no more than the Market
## ever pays. [lowest, highest]; the first is above the second when it can't go up.
static func bounds(db: CaptainStore, fish_id: float) -> Array:
	return [today(db, fish_id) + 1.0, _at(db, fish_id, 2.5)]


## The first price to offer: a good day for a fish this rare (the rarer, the more
## its price swings: 8% over the usual for a common one, 40% for a Legendary), or
## a step over today's.
static func first_ask(db: CaptainStore, fish_id: float) -> float:
	var b: Array = bounds(db, fish_id)
	return clampf(maxf(_at(db, fish_id, 1.0 + 2.0 * Market.rarity_volatility(Js.num((db.species(fish_id) as Dictionary).get("bite_rarity")))), b[0] - 1.0 + step(db, fish_id)), b[0], maxf(b[0], b[1]))


## each: doubloons a fish, 0 to have it wait for you.
static func ask(db: CaptainStore, uid: String, fish_id: float, each: float) -> Dictionary:
	if not prices(db):
		return { "error": "Set your own price with the Smokehouse at level 3." }
	settle(db, uid)
	var r: Dictionary = row(db, fish_id)
	if r.is_empty():
		return { "error": "There are none of those on the rack." }
	var b: Array = bounds(db, fish_id)
	if is_nan(each) or each < 0.0:
		return { "error": "That isn't a price." }
	if each > 0.0 and b[0] > b[1]:
		return { "error": "The Market never pays more than it does today. Sell them now!" }
	_put(db, fish_id, float(r["n"]), 0.0 if each == 0.0 else clampf(floor(each), b[0], b[1]))
	return { "ok": true, "ask": row(db, fish_id)["ask"] }


## Is there a morning the rack has not looked at yet, and a price to look for?
static func due(db: CaptainStore) -> bool:
	if not prices(db) or not (db.save.get("rack") is Dictionary) or db.save["rack"].get("seen") == null:
		return false
	return Clock.now_ms() >= Market.next_tick_after(Js.num(db.save["rack"]["seen"])) and rows(db).any(func(r: Dictionary) -> bool: return r["ask"] > 0.0)


## Every morning since it was last looked at, in order: what the Market paid
## the asked price for is sold, at what it paid that day.
static func settle(db: CaptainStore, uid: String) -> Dictionary:
	var k: Dictionary = _of(db)
	var last: float = float(Market.current(db.save)["lastTickAt"])
	var days: int = 0 if k.get("seen") == null else clampi(int(round((last - Js.num(k["seen"])) / Market.tick_ms())), 0, DAYS)
	k["seen"] = last
	var sold: float = 0.0
	var earned: float = 0.0
	var what: Array = []
	for r: Dictionary in rows(db) if days > 0 else []:
		if r["ask"] <= 0.0:
			continue
		var id: float = r["fish_id"]
		var seen: Array = _history(db, id) + [Market.read_multiplier(db.save, id)]
		for m: Variant in seen.slice(maxi(0, seen.size() - days)):
			if _at(db, id, float(m)) >= r["ask"]:
				earned += _at(db, id, float(m)) * float(r["n"])
				sold += float(r["n"])
				what.append({ "id": id, "n": r["n"], "each": _at(db, id, float(m)) })
				_put(db, id, 0.0, 0.0)
				break
	if sold <= 0.0:
		return { "ok": true, "fishSold": 0.0 }
	var out: Dictionary = _paid(db, uid, sold, earned)
	out["what"] = what
	return out
