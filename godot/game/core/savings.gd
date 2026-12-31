class_name Savings
extends RefCounted
## SAVINGS AT HOME (Kong, 2026-12-31: "store cash that earns interest if you
## keep it in ... like a certificate of deposit", "capped"; port rules
## homeWorks.savings and the "savings" perks). From the longhouse on: one
## deposit at a time, for a sea week or a sea month (7 or 30 sea days: 5h 36m
## or 24 real hours, game open or not). What comes back is set as it goes in. Taken out early, all of it comes
## back and none of the interest; left past its end, it waits and earns nothing
## more.
##
## WHERE IT LIVES: the save's homestead.savings { n, back, from, until, term },
## which a Charter shares, as it does the purse: one deposit for the crew.

static func terms() -> Array:
	return Js.list(Js.obj(HomeWorks.cfg().get("savings")).get("terms")) if HomeWorks.on() else []


## The most that can go in: the best of the houses built (0: no savings yet).
static func cap(db: CaptainStore) -> float:
	var most: float = 0.0
	for id: String in ["savings", "savings2", "savings3", "savings4"]:
		if HomeWorks.has(db, id):
			most = maxf(most, Js.num(HomeWorks.perk(id).get("n")))
	return most


static func of(db: CaptainStore) -> Dictionary:
	return Js.obj(Js.obj(db.save.get("homestead")).get("savings")) if HomeWorks.on() else {}


static func length(term: int) -> float:
	return Js.num(terms()[term]["days"]) * SeaClock.CYCLE_MS


static func interest(n: float, term: int) -> float:
	return floor(n * float(terms()[term]["rate"]) + 0.001)


static func left(db: CaptainStore) -> float:
	var s: Dictionary = of(db)
	return maxf(0.0, Js.num(s.get("until")) - HomeBoosts.now()) if not s.is_empty() else 0.0


static func done(db: CaptainStore) -> bool:
	return not of(db).is_empty() and left(db) <= 0.0


static func _put(db: CaptainStore, s: Dictionary) -> void:
	var h: Dictionary = Homestead.of(db)
	if s.is_empty():
		h.erase("savings")
	else:
		h["savings"] = s
	Homestead._write(db, h)


## savingsIn: n doubloons for terms()[term].
static func deposit(db: CaptainStore, uid: String, n: float, term: int) -> Dictionary:
	var most: float = cap(db)
	if most <= 0.0:
		return { "error": "Savings open with the longhouse." }
	if not of(db).is_empty():
		return { "error": "There's money in there already." }
	if term < 0 or term >= terms().size() or is_nan(n) or n != floor(n) or n <= 0.0:
		return { "error": "Invalid quantity" }
	if n > most:
		return { "error": "%s ⟡ is the most you can put in." % Js.thousands(most) }
	if interest(n, term) < 1.0:
		return { "error": "That's too little to earn anything." }
	if db.spend(uid, "doubloons", n) == null:
		return { "error": "Need %s ⟡" % Js.thousands(n) }
	db.ledger(uid, -n, "Put into savings")
	var t: float = HomeBoosts.now()
	_put(db, { "n": n, "back": n + interest(n, term), "from": t, "until": t + length(term), "term": float(term) })
	return { "ok": true, "back": n + interest(n, term) }


## savingsOut: all of it back, with the interest once its time is up. again:
## the same amount straight back in for as long.
static func withdraw(db: CaptainStore, uid: String, again: bool = false) -> Dictionary:
	var s: Dictionary = of(db)
	if s.is_empty():
		return { "error": "There's nothing in savings." }
	var up: bool = done(db)
	if again and not up:
		return { "error": "It isn't done yet." }
	var got: float = float(s["back"] if up else s["n"])
	_put(db, {})
	db.grant(uid, "doubloons", got)
	db.ledger(uid, got, "Out of savings, with interest" if up else "Out of savings early")
	var out: Dictionary = { "ok": true, "got": got, "interest": got - float(s["n"]) }
	if again:
		var r: Dictionary = deposit(db, uid, float(s["n"]), int(s["term"]))
		out["again"] = not r.has("error")
	return out
