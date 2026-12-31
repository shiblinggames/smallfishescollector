class_name Outfits
extends RefCounted
## THE OUTFITTING ROOM, RULES (Kong, 2026-12-31; perk "outfits", the longhouse):
## everything a captain fishes with, under one name, put back on in one press at
## home. Kept in outfits on the profile, MOST at a time (one for each water):
##   { name, rod, special, eye, bait, boat, hat, pet, bow }
## It is only a list: using one goes through Loadout's own equips, so nothing
## goes on that could not be put on by hand. A raid party has its own setups
## (core/raid_setups.gd); home's page shows both.

const MOST: int = 5
const LONG: int = 14


static func list(prof: Dictionary) -> Array:
	return Js.list(prof.get("outfits"))


static func current(prof: Dictionary) -> Dictionary:
	return {
		"rod": Js.num(prof.get("rod_tier")), "special": prof.get("equipped_special"), "eye": prof.get("equipped_special_2"),
		"bait": str(Js.nz(prof.get("last_used_bait"), "worm")), "boat": prof.get("equipped_boat"), "hat": prof.get("equipped_hat"),
		"pet": prof.get("equipped_pet"), "bow": prof.get("equipped_pet_bow"),
	}


static func same(a: Dictionary, b: Dictionary) -> bool:
	return ["rod", "special", "eye", "bait", "boat", "hat", "pet", "bow"].all(func(k: String) -> bool: return str(a.get(k)) == str(b.get(k)))


static func _clean(name: String, i: int) -> String:
	var t: String = name.strip_edges().left(LONG).strip_edges()
	return t if t != "" else "Outfit %d" % (i + 1)


## What is on now, kept: over outfit i, or as a new one (-1).
static func keep(db: CaptainStore, uid: String, i: int, name: String) -> Dictionary:
	if not HomeWorks.has(db, "outfits"):
		return { "error": "That needs the longhouse." }
	var all: Array = list(db.me(uid)).duplicate(true)
	var now: Dictionary = current(db.me(uid))
	if i < 0:
		if all.size() >= MOST:
			return { "error": "You can keep %d outfits. Remove one first." % MOST }
		i = all.size()
		now["name"] = _clean(name, i)
		all.append(now)
	elif i < all.size():
		now["name"] = all[i]["name"]
		all[i] = now
	else:
		return { "error": "That outfit is gone." }
	db.update_profile(uid, { "outfits": all })
	return { "ok": true, "at": float(i) }


static func rename(db: CaptainStore, uid: String, i: int, name: String) -> Dictionary:
	var all: Array = list(db.me(uid)).duplicate(true)
	if i < 0 or i >= all.size():
		return { "error": "That outfit is gone." }
	all[i]["name"] = _clean(name, i)
	db.update_profile(uid, { "outfits": all })
	return { "ok": true }


static func remove(db: CaptainStore, uid: String, i: int) -> Dictionary:
	var all: Array = list(db.me(uid)).duplicate(true)
	if i < 0 or i >= all.size():
		return { "error": "That outfit is gone." }
	all.remove_at(i)
	db.update_profile(uid, { "outfits": all })
	return { "ok": true }


## Outfit i goes on. What is no longer owned is left out and said in `left`.
static func use(db: CaptainStore, uid: String, i: int) -> Dictionary:
	var all: Array = list(db.me(uid))
	if not HomeWorks.has(db, "outfits"):
		return { "error": "That needs the longhouse." }
	if i < 0 or i >= all.size():
		return { "error": "That outfit is gone." }
	var o: Dictionary = all[i]
	var left: Array = []
	if Loadout.equip_tackle_rod(db, uid, Js.num(o.get("rod"))).has("error"):
		left.append("You don't have that rod any more.")
	for r: Dictionary in [Loadout.equip_special_item(db, uid, o.get("special")), Loadout.equip_boat(db, uid, o.get("boat")), Loadout.equip_hat(db, uid, o.get("hat")), Loadout.equip_pet(db, uid, o.get("pet"), "stern"), Loadout.equip_pet(db, uid, o.get("bow"), "bow")]:
		if r.has("error"):
			left.append("Something in it isn't yours any more.")
	# (Refused only to a captain without that second slot, whose outfit has none.)
	Loadout.equip_second_special(db, uid, o.get("eye"))
	var bait: String = str(o.get("bait", "worm"))
	if Js.num(db.bait_count(uid, bait)) > 0.0:
		db.update_profile(uid, { "last_used_bait": bait })
	else:
		left.append("You're out of %s." % str(Js.nz(Rules.bait(bait).get("name"), "that bait")))
	return { "ok": true, "left": left }


## pickBait: what is on the line now, before it is cast.
static func pick_bait(db: CaptainStore, uid: String, bait: String) -> Dictionary:
	if Rules.bait(bait).get("type") != bait:
		return { "error": "There is no such bait." }
	db.update_profile(uid, { "last_used_bait": bait })
	return { "ok": true }
