class_name RaidSetups
extends RefCounted
## SAVED RAID SETUPS, RULES (the port's own; Kong, 2026-12-29): a raid party
## and the items with it under one name, put back with one press. Kept in
## raid_setups on the profile, MOST at a time:
##   { name, crew: [{ id, name, seat }], items: [id] }
## raid_setup_on is the one last saved or used, so a change can be saved to it.
## A setup is only a list: using one goes through Crew.assign and
## Armory.save_equipped, so nothing rides that could not be put on by hand.

const MOST: int = 4
const LONG: int = 14


static func list(prof: Dictionary) -> Array:
	return Js.list(prof.get("raid_setups"))


static func last_used(prof: Dictionary) -> int:
	var i: int = int(Js.nz(prof.get("raid_setup_on"), -1.0))
	return i if i >= 0 and i < list(prof).size() else -1


## What is on the ship now, as a setup keeps it.
static func current(db: CaptainStore, uid: String) -> Dictionary:
	var crew: Array = []
	for c: Dictionary in Crew.live(db):
		if c.get("raid_slot") != null:
			crew.append({ "id": float(c["id"]), "name": str(Crew._member(c).get("name", "")), "seat": float(c["raid_slot"]) })
	crew.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["seat"] < b["seat"])
	return { "crew": crew, "items": Js.list(db.me(uid).get("equipped_raid_items")).duplicate() }


static func same(a: Dictionary, b: Dictionary) -> bool:
	var key: Callable = func(s: Dictionary) -> Array:
		var hands: Array = Js.list(s.get("crew")).map(func(c: Dictionary) -> String: return "%d:%d" % [int(c["seat"]), int(c["id"])])
		var items: Array = Js.list(s.get("items")).map(func(x: Variant) -> String: return str(x))
		hands.sort()
		items.sort()
		return [hands, items]
	return key.call(a) == key.call(b)


static func _clean(name: String, i: int) -> String:
	var t: String = name.strip_edges().left(LONG).strip_edges()
	return t if t != "" else "Setup %d" % (i + 1)


## What is on now, kept: over setup i, or as a new one (-1).
static func keep(db: CaptainStore, uid: String, i: int, name: String) -> Dictionary:
	var all: Array = list(db.me(uid)).duplicate(true)
	var now: Dictionary = current(db, uid)
	if now["crew"].is_empty() and now["items"].is_empty():
		return { "error": "There's nothing on your ship to save yet." }
	if i < 0:
		if all.size() >= MOST:
			return { "error": "You can keep %d setups. Remove one first." % MOST }
		i = all.size()
		now["name"] = _clean(name, i)
		all.append(now)
	elif i < all.size():
		now["name"] = all[i]["name"]
		all[i] = now
	else:
		return { "error": "That setup is gone." }
	db.update_profile(uid, { "raid_setups": all, "raid_setup_on": float(i) })
	return { "ok": true }


static func rename(db: CaptainStore, uid: String, i: int, name: String) -> Dictionary:
	var all: Array = list(db.me(uid)).duplicate(true)
	if i < 0 or i >= all.size():
		return { "error": "That setup is gone." }
	all[i]["name"] = _clean(name, i)
	db.update_profile(uid, { "raid_setups": all })
	return { "ok": true }


static func remove(db: CaptainStore, uid: String, i: int) -> Dictionary:
	var all: Array = list(db.me(uid)).duplicate(true)
	if i < 0 or i >= all.size():
		return { "error": "That setup is gone." }
	all.remove_at(i)
	db.update_profile(uid, { "raid_setups": all, "raid_setup_on": -1.0 })
	return { "ok": true }


## Setup i goes on. Whoever cannot come and whatever is no longer held is left
## out and said in `left`; the rest goes on all the same.
static func use(db: CaptainStore, uid: String, i: int) -> Dictionary:
	var all: Array = list(db.me(uid))
	if i < 0 or i >= all.size():
		return { "error": "That setup is gone." }
	var s: Dictionary = all[i]
	var left: Array = []
	var here: Dictionary = {}
	for c: Dictionary in Crew.live(db):
		here[float(c["id"])] = c
		if c.get("raid_slot") != null and Crew._reassign_error(db, uid, c) == "":
			c["raid_slot"] = null
	for w: Dictionary in Js.list(s.get("crew")):
		var c: Dictionary = Js.obj(here.get(float(w["id"])))
		if c.is_empty():
			left.append("%s isn't with you any more." % w["name"])
		elif c.get("raid_slot") != null and float(c["raid_slot"]) == float(w["seat"]):
			continue
		elif Crew.assign(db, uid, float(w["id"]), "raid", float(w["seat"])).has("error"):
			left.append("%s is busy elsewhere." % w["name"])
	var items: Array = Js.list(s.get("items"))
	var on: Array = Js.list(Armory.save_equipped(db, uid, items)["equipped"])
	for id: Variant in items:
		if not on.has(id):
			left.append("You don't have the %s any more." % str(Armory.item(str(id)).get("name", id)).trim_prefix("The "))
	db.update_profile(uid, { "raid_setup_on": float(i) })
	return { "ok": true, "left": left }
