class_name Rounds
extends RefCounted
## DO THE ROUNDS (Kong, 2026-12-31: home "like a POH in RuneScape ... a super
## useful utility"; perk "rounds", the Estate): one press at home does every
## chore waiting there. The Castle's steward (perk "steward") does them each sea
## morning, all but the savings and the boosts, even for a morning the game was
## shut. Whatever a captain leaves out (profile rounds_skip) is left alone by both.
##
## TWO THINGS STAY THE CAPTAIN'S OWN: savings are brought in but never put back
## (Kong: "you have to go back, claim and redeposit it"), and a voyage's tale is
## heard in person, for that is where one of the crew may be lost.

const PARTS: Array = ["haul", "send", "garden", "bunks", "savings", "boosts"]
const STEWARD: Array = ["haul", "send", "garden", "bunks"]


static func on(db: CaptainStore) -> bool:
	return HomeWorks.has(db, "rounds")


static func skips(db: CaptainStore, uid: String) -> Array:
	return Js.list(db.me(uid).get("rounds_skip"))


## The waters with something to bring in, and how many hauls in all.
static func _hauls(db: CaptainStore) -> Array:
	var keys: Array = []
	var n: int = 0
	for t: Dictionary in Js.list(db.save.get("trawls")):
		var d: int = int(Trawls.due_of(db, t)["n"])
		if d > 0:
			keys.append(str(t["zone"]))
			n += d
	return [keys, n]


## Crew whose training is over (never the Leviathan's bunk: it wants an answer).
static func _trained(db: CaptainStore, uid: String) -> Array:
	var cap: float = Bunks.cap_hours(db.me(uid).get("crew_stores_level"))
	return Js.list(db.save.get("bunks")).filter(func(r: Dictionary) -> bool:
		return not Bunks.is_leviathan(r.get("slot")) and Bunks.stint_done(r["since"], Clock.now_ms(), Js.num(r["cap_hours"]) if r.get("cap_hours") != null else cap)).map(func(r: Dictionary) -> float: return float(r["crew_id"]))


## Trips that would go out again: those idle now, and those about to be brought in.
static func _idle(db: CaptainStore) -> int:
	if not Trips.again(db):
		return 0
	var n: int = 0
	for z: String in Js.obj(Js.obj(db.save.get("trips")).get("trawls")):
		var row: Dictionary = Trawls.row_of(db, z)
		var who: float = Trips.last_hand(db, z)
		if row.is_empty():
			n += 1 if Crew.live(db).any(func(c: Dictionary) -> bool: return float(c["id"]) == who and Bunks.bunk_of(db, who).is_empty() and c.get("raid_slot") == null and c.get("voyage_slot") == null and HomeWorks.hand_error(db, who) == "" and not Js.list(db.save.get("trawls")).any(func(t: Dictionary) -> bool: return float(t["crew_id"]) == who)) else 0
		elif row.get("again") != true and Trawls.due_of(db, row)["home"]:
			n += 1
	if Trips.last_route(db) != "" and Voyages.out(db).is_empty() and not Crew.live(db).filter(func(c: Dictionary) -> bool: return c.get("voyage_slot") != null).is_empty():
		n += 1
	return n


## The sides whose boosts go on again: the last set of each, when it has run out
## (none of a side a captain has never set going, and only with the fish for it).
static func _boosts(db: CaptainStore, uid: String) -> Array:
	return ["raid", "fishing"].filter(func(side: String) -> bool:
		var set_: Array = HomeBoosts.packed(db, uid, side)
		return not set_.is_empty() and not HomeBoosts._kept(db, side, true).is_empty() and not HomeBoosts._kept(db, side, true).any(func(b: Dictionary) -> bool: return Js.num(b.get("until")) > HomeBoosts.now()) and not HomeBoosts.fish_for(db, uid, set_.size()).is_empty())


## How much there is of each chore now.
static func waiting(db: CaptainStore, uid: String) -> Dictionary:
	return {
		"haul": int(_hauls(db)[1]), "send": _idle(db), "garden": HomeWorks.garden_days(db, uid),
		"bunks": _trained(db, uid).size(), "savings": 1 if Savings.done(db) else 0, "boosts": _boosts(db, uid).size(),
	}


static func due(db: CaptainStore, uid: String) -> bool:
	if not on(db):
		return false
	var w: Dictionary = waiting(db, uid)
	var no: Array = skips(db, uid)
	return PARTS.any(func(k: String) -> bool: return w[k] > 0 and not no.has(k))


static func skip(db: CaptainStore, uid: String, part: String) -> Dictionary:
	if not PARTS.has(part):
		return { "error": "There is no such chore." }
	var l: Array = skips(db, uid).duplicate()
	if l.has(part):
		l.erase(part)
	else:
		l.append(part)
	db.update_profile(uid, { "rounds_skip": l })
	return { "ok": true }


static func run(db: CaptainStore, uid: String) -> Dictionary:
	if not on(db):
		return { "error": "That needs the Estate." }
	var r: Dictionary = _do(db, uid, PARTS)
	return r if Js.num(r["did"]) > 0.0 else { "error": "It's all done already." }


## { did, coin, interest, xp, timber, hauls, sent, worms, crawlers, trained, boosts }
static func _do(db: CaptainStore, uid: String, parts: Array) -> Dictionary:
	var out: Dictionary = { "ok": true, "did": 0.0, "coin": 0.0, "interest": 0.0, "xp": 0.0, "timber": 0.0, "hauls": 0.0, "sent": 0.0, "worms": 0.0, "crawlers": 0.0, "trained": [], "boosts": [] }
	var no: Array = skips(db, uid)
	for k: String in parts:
		if no.has(k):
			continue
		var before: int = int(waiting(db, uid)[k])
		if before <= 0:
			continue
		match k:
			"haul":
				for z: String in _hauls(db)[0]:
					var h: Dictionary = Trawls.collect(db, uid, z)
					if h.has("error"):
						continue
					out["did"] += 1.0
					out["hauls"] += Js.num(Js.nz(h.get("hauls"), 1.0))
					out["coin"] += Js.num(h["doubloonsGained"])
					out["xp"] += Js.num(h["xpGained"])
					out["timber"] += Js.num(h.get("timber"))
			"send":
				var s: Dictionary = Trips.repeat(db, uid, "all")
				out["sent"] = Js.num(s.get("sent"))
				out["did"] += out["sent"]
			"garden":
				var g: Dictionary = HomeWorks.pick_garden(db, uid)
				if not g.has("error"):
					out["did"] += 1.0
					out["worms"] = Js.num(g["n"])
					out["crawlers"] = Js.num(HomeWorks.amount(db, "crawlers")) * float(before)
			"bunks":
				for id: float in _trained(db, uid):
					# Whoever is lined up gets the bunk; nobody is, and they go back in.
					var in_line: bool = Bunks.lines_up(db) and Bunks._first_ready(db) >= 0.0
					var c: Dictionary = Bunks.train_again(db, uid, id) if Bunks.again(db) and not in_line else Bunks.collect(db, uid, id)
					if c.has("error") or Js.list(c.get("freed")).is_empty():
						continue
					out["did"] += 1.0
					for got: Dictionary in c["grants"]:
						(out["trained"] as Array).append({ "name": got["name"], "level": got["newLevel"], "up": got["newLevel"] > got["oldLevel"] })
			"savings":
				var v: Dictionary = Savings.withdraw(db, uid)
				if not v.has("error"):
					out["did"] += 1.0
					out["coin"] += Js.num(v["got"])
					out["interest"] = Js.num(v["interest"])
			"boosts":
				for side: String in _boosts(db, uid):
					var lit: Dictionary = HomeBoosts.light_set(db, uid, side, true)
					if lit.has("ok"):
						out["did"] += 1.0
						(out["boosts"] as Array).append_array(lit["slots"])
	return out


# ── The steward ───────────────────────────────────────────────────────────────

static func steward_due(db: CaptainStore, uid: String) -> bool:
	return HomeWorks.has(db, "steward") and Js.num(db.me(uid).get("steward_day")) != HomeWorks._day()


## stewardRounds: this morning's, once.
static func steward(db: CaptainStore, uid: String) -> Dictionary:
	if not steward_due(db, uid):
		return { "error": "Not this morning." }
	db.update_profile(uid, { "steward_day": HomeWorks._day() })
	return _do(db, uid, STEWARD)
