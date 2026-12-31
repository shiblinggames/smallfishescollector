class_name Trips
extends RefCounted
## THE CREW'S TRIPS FROM HOME (Kong, 2026-12-31: "more quality of life features
## ... not just boring +x% stuff"). Trawls and voyages without the sailing:
##   the cottage      sends them and brings them in from home (perk "trips")
##   the Boathouse 1  "Send them again": the last trip once more, in one press
##                 2  all of it from anywhere at sea
##                 3  boats go straight back out by themselves, and what they
##                    catch waits: never more than WAITS trips of it. A voyage
##                    only does it when nobody aboard can be lost.
## A boat going by itself stores nothing as it goes: its row says `again`, and
## what it has brought home is worked out from the clock (due), so a game left
## shut, or a crewmate's copy of it, always agrees.

const WAITS: int = 3


static func from_home(db: CaptainStore) -> bool:
	return HomeWorks.has(db, "trips")


static func again(db: CaptainStore) -> bool:
	return HomeWorks.level(db, "boathouse") >= 1


static func anywhere(db: CaptainStore) -> bool:
	return from_home(db) and HomeWorks.level(db, "boathouse") >= 2


static func alone(db: CaptainStore) -> bool:
	return HomeWorks.level(db, "boathouse") >= 3


## What a trip has brought home by now: { n, home, ends }. n trips wait to be
## brought in; home: they are in, and stay in till they are; ends: when the one
## they are on is over. row: { again, done, cap }.
static func due(row: Dictionary, ends: float, run: float) -> Dictionary:
	var now: float = Clock.now_ms()
	var done: int = int(Js.num(row.get("done")))
	if ends > now:
		return { "n": done, "home": false, "ends": ends }
	if row.get("again") != true or run <= 0.0:
		return { "n": done + 1, "home": true, "ends": ends }
	var cap: int = int(Js.num(Js.nz(row.get("cap"), float(WAITS))))
	var k: int = 1 + int(floor((now - ends) / run))
	if done + k >= cap:
		return { "n": cap, "home": true, "ends": ends }
	return { "n": done + k, "home": false, "ends": ends + run * k }


# ── The last trip, remembered ─────────────────────────────────────────────────

static func _kept(db: CaptainStore) -> Dictionary:
	if not (db.save.get("trips") is Dictionary):
		db.save["trips"] = {}
	return db.save["trips"]


static func note_trawl(db: CaptainStore, zone: String, crew_id: float) -> void:
	if HomeWorks.on():
		var t: Dictionary = Js.obj(_kept(db).get("trawls")).duplicate()
		t[zone] = crew_id
		_kept(db)["trawls"] = t


static func note_voyage(db: CaptainStore, route: String) -> void:
	if HomeWorks.on():
		_kept(db)["voyage"] = route


## Who fished this water last (-1 for nobody).
static func last_hand(db: CaptainStore, zone: String) -> float:
	return Js.num(Js.nz(Js.obj(Js.obj(db.save.get("trips")).get("trawls")).get(zone), -1.0))


static func last_route(db: CaptainStore) -> String:
	return str(Js.nz(Js.obj(db.save.get("trips")).get("voyage"), ""))


# ── Send them again ───────────────────────────────────────────────────────────

## kind: "trawl" (key: the water), "voyage", or "all" that are not out now.
static func repeat(db: CaptainStore, uid: String, kind: String, key: String = "") -> Dictionary:
	if not again(db):
		return { "error": "Build the Boathouse and one press sends them again." }
	match kind:
		"trawl":
			var who: float = last_hand(db, key)
			if who < 0.0:
				return { "error": "Nobody has fished there yet." }
			var r: Dictionary = Trawls.deploy(db, uid, key, who)
			return r if r.has("error") else { "ok": true, "sent": 1.0 }
		"voyage":
			if last_route(db) == "":
				return { "error": "Nobody has sailed a voyage yet." }
			var v: Dictionary = Voyages.send(db, uid, last_route(db))
			return v if v.has("error") else { "ok": true, "sent": 1.0 }
	var sent: float = 0.0
	var why: String = "Nobody to send."
	for z: String in Js.obj(Js.obj(db.save.get("trips")).get("trawls")):
		if not Trawls.row_of(db, z).is_empty():
			continue
		var t: Dictionary = repeat(db, uid, "trawl", z)
		sent += Js.num(t.get("sent"))
		why = str(t.get("error", why))
	if last_route(db) != "" and Voyages.out(db).is_empty():
		var o: Dictionary = repeat(db, uid, "voyage")
		sent += Js.num(o.get("sent"))
		why = str(o.get("error", why))
	return { "ok": true, "sent": sent } if sent > 0.0 else { "error": why }


## Do they go straight back out, or stop after this one? Stopped, what is home
## already is kept, and the trip they are on is their last.
static func keep(db: CaptainStore, uid: String, kind: String, key: String, on: bool) -> Dictionary:
	if not alone(db):
		return { "error": "The Boathouse at level 3 does that." }
	var row: Dictionary = Trawls.row_of(db, key) if kind == "trawl" else Voyages.out(db)
	if row.is_empty():
		return { "error": "Nobody is out." }
	if on and kind == "voyage" and Voyages.risk(db, db.me(uid), str(row["route"])) > 0.0:
		return { "error": "Not while a hand could be lost out there." }
	var d: Dictionary = Trawls.due_of(db, row) if kind == "trawl" else Voyages.due_of(row)
	row["done"] = float(int(d["n"]) - (1 if d["home"] else 0))
	if kind == "trawl":
		row["ends_ms"] = d["ends"]
	else:
		row["created_ms"] = float(d["ends"]) - float(row["duration_ms"])
	row["again"] = on
	return { "ok": true, "again": on }
