class_name HomeWorks
extends RefCounted
## THE CREW'S HOMESTEAD (Kong, 2026-12-28: "make the whole homestead into like
## a group project thing in multiplayer"; port rules homeWorks). In a Charter
## the cottage and the longhouse are raised from GOODS the crew bring a little
## at a time: fish from a named water, timber (voyages and trawls), iron (raids
## and dives), one feat, and half the coin. A solo captain does just the same,
## a crew of one (Kong, 2026-12-29: "homestead should match with the
## multiplayer"). Whoever raises a house, everyone has what it gives.
##
## WHERE IT LIVES: timber and iron are each captain's own until they bring them
## (profile "timber", "iron"). What has been brought is the save's
## homestead.works { house, size, got { good: n }, by { captain key: { name,
## good: n } } }, which a Charter already shares. `size` is the crew when the
## first load came: a friend who joins later never makes a house dearer.
##
## PARTS OPEN EARLY: a perk (homeWorks.perks) belongs to a house and has an
## `at`: the share of the goods brought at which it opens, 1 when the house
## stands. No upkeep, and nothing is lost by staying away.


static func cfg() -> Dictionary:
	return Js.obj(Rules.data().get("homeWorks"))


## The perks count here (never under the web's parity run).
static func on() -> bool:
	return not Rules.web_only and not cfg().is_empty()


static func crewed(db: CaptainStore) -> bool:
	return on() and db.save.get("charter") is Dictionary


static func view(db: CaptainStore) -> Dictionary:
	return Js.obj(db.save.get("charter"))


## The next house's own needs, or {} when it is bought with coin (a house
## that has no goods yet).
static func plan(db: CaptainStore) -> Dictionary:
	if not on():
		return {}
	return Js.obj(Js.obj(cfg().get("houses")).get(str(Homestead.tier(Homestead.of(db)) + 1)))


## What has been brought to the house now being raised.
static func works(db: CaptainStore) -> Dictionary:
	var w: Dictionary = Js.obj(Js.obj(db.save.get("homestead")).get("works"))
	return w if int(Js.num(w.get("house"))) == Homestead.tier(Homestead.of(db)) + 1 else {}


## The crew it is measured for: as many as when it was begun, or fewer now.
static func size(db: CaptainStore) -> int:
	var now: int = clampi(Js.list(view(db).get("crew")).size(), 1, 4)
	var then: int = int(Js.num(works(db).get("size")))
	return mini(then, now) if then > 0 else now


static func scale(db: CaptainStore) -> float:
	return float((cfg()["crewScale"] as Array)[size(db) - 1])


static func need(db: CaptainStore, good: String) -> int:
	return int(ceil(Js.num(Js.obj(plan(db).get("goods")).get(good)) * scale(db)))


static func cost(db: CaptainStore) -> float:
	return float(Js.round(Js.num(plan(db).get("cost")) * scale(db)))


static func got(db: CaptainStore, good: String) -> int:
	return mini(int(Js.num(Js.obj(works(db).get("got")).get(good))), need(db, good))


## How much of the goods is there, 0 to 1 (each good counts the same).
static func share(db: CaptainStore) -> float:
	var goods: Dictionary = Js.obj(plan(db).get("goods"))
	if goods.is_empty():
		return 0.0
	var s: float = 0.0
	for g: String in goods:
		s += float(got(db, g)) / float(maxi(1, need(db, g)))
	return s / float(goods.size())


## The crew's feat for this house: { text, now, of }.
static func feat(db: CaptainStore) -> Dictionary:
	var f: Dictionary = Js.obj(plan(db).get("feat"))
	if f.is_empty():
		return {}
	var now: int = 0
	if f["kind"] == "isles":
		now = Js.list(db.save.get("discoveries")).size()
	elif f["kind"] == "raid":
		# (Anyone's win, in a Charter.)
		now = 1 if Js.list(view(db).get("cleared")).has(f["raid"]) or (not crewed(db) and Js.includes(db.save["clears"], f["raid"])) else 0
	return { "text": str(f["text"]), "now": mini(now, int(f["of"])), "of": int(f["of"]) }


## All that is still missing before the coin, "" when nothing is.
static func missing(db: CaptainStore) -> String:
	for g: String in Js.obj(plan(db).get("goods")):
		if got(db, g) < need(db, g):
			return "The crew still has goods to bring." if crewed(db) else "There are still goods to bring."
	var f: Dictionary = feat(db)
	if not f.is_empty() and f["now"] < f["of"]:
		return "%s first." % f["text"]
	return ""


# ── What a house gives ────────────────────────────────────────────────────────

static func perks(house: int) -> Array:
	return Js.list(cfg().get("perks")).filter(func(p: Dictionary) -> bool: return int(p["house"]) == house)


static func perk(id: String) -> Dictionary:
	for p: Dictionary in Js.list(cfg().get("perks")):
		if p["id"] == id:
			return p
	return {}


## Is this open here: its house stands, or enough has been brought to it.
static func has(db: CaptainStore, id: String) -> bool:
	if not on():
		return false
	var p: Dictionary = perk(id)
	if p.is_empty() or (p.get("crew") == true and not crewed(db)):
		return false
	var t: int = Homestead.tier(Homestead.of(db))
	if t >= int(p["house"]):
		return true
	return t + 1 == int(p["house"]) and float(p["at"]) < 1.0 and not plan(db).is_empty() and share(db) >= float(p["at"])


static func amount(db: CaptainStore, id: String) -> float:
	return Js.num(perk(id).get("n")) if has(db, id) else 0.0


## How many fish the hold takes: the captain's own, and the cottage's room.
static func hold(db: CaptainStore, p: Dictionary) -> int:
	return int(Rules.fish_hold(Js.num(p.get("fish_hold_tier")))["capacity"]) + int(amount(db, "hold"))


# ── Coming by timber and iron ─────────────────────────────────────────────────

## Into this captain's own store, for the next house.
static func gain(db: CaptainStore, uid: String, good: String, n: float) -> float:
	if n <= 0.0 or not on():
		return 0.0
	db.bump_stat(uid, good, n)
	return n


static func timber_of(db: CaptainStore, uid: String, from: String, key: String) -> float:
	return gain(db, uid, "timber", Js.num(Js.obj(Js.obj(cfg().get("timber")).get(from)).get(key)))


static func iron_of(db: CaptainStore, uid: String, from: String, n: float = 1.0) -> float:
	return gain(db, uid, "iron", floor(Js.num(Js.obj(cfg().get("iron")).get(from)) * n))


# ── Bringing goods ────────────────────────────────────────────────────────────

static func water_of(good: String) -> String:
	return good.trim_prefix("fish:") if good.begins_with("fish:") else ""


static func good_def(good: String) -> Dictionary:
	return Js.obj(Js.obj(cfg().get("goods")).get(good))


## The fish aboard that this good takes: [{ fish_id, name, n }], plainest first.
static func fish_for(db: CaptainStore, uid: String, good: String) -> Array:
	var out: Array = []
	for st: Dictionary in db.hold_stacks(uid):
		for f: Dictionary in db.save["species"]:
			if float(f["id"]) == float(st["fish_id"]) and str(f["habitat"]) == water_of(good):
				out.append({ "fish_id": float(st["fish_id"]), "name": str(f["name"]), "n": int(st["quantity"]), "worth": Js.num(f.get("sell_value")) })
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["worth"] < b["worth"])
	return out


## How much of a good this captain has to hand.
static func mine(db: CaptainStore, uid: String, good: String) -> int:
	if water_of(good) == "":
		return int(Js.num(db.me(uid).get(good)))
	var n: int = 0
	for f: Dictionary in fish_for(db, uid, good):
		n += f["n"]
	return n


## Bring some of a good (a fish by its id): never more than is wanted or held.
## Each one pays the one who brought it a little XP.
static func bring(db: CaptainStore, uid: String, good: String, n: float, fish_id: float = 0.0) -> Dictionary:
	if not Js.obj(plan(db).get("goods")).has(good):
		return { "error": "The house doesn't need that." }
	var left: int = need(db, good) - got(db, good)
	if left <= 0:
		return { "error": "There is enough of that already." }
	var have: int = mine(db, uid, good)
	if water_of(good) != "":
		have = 0
		for f: Dictionary in fish_for(db, uid, good):
			if f["fish_id"] == fish_id:
				have = f["n"]
	var give: int = mini(int(maxf(1.0, floor(n))), mini(left, have))
	if give <= 0:
		return { "error": "You have none to bring." }
	if water_of(good) != "":
		if not db.take_from_hold(uid, fish_id, float(give)):
			return { "error": "You have none to bring." }
	else:
		db.bump_stat(uid, good, -float(give))
	var h: Dictionary = Homestead.of(db)
	var w: Dictionary = works(db).duplicate(true)
	if w.is_empty():
		w = { "house": float(Homestead.tier(h) + 1), "size": float(size(db)), "got": {}, "by": {} }
	w["got"][good] = Js.num(w["got"].get(good)) + give
	var key: String = str(Js.nz(view(db).get("me"), uid))
	var row: Dictionary = Js.obj(w["by"].get(key)).duplicate()
	row["name"] = str(Js.nz(db.me(uid).get("username"), "A captain"))
	row[good] = Js.num(row.get(good)) + give
	w["by"][key] = row
	var before: float = share(db)
	h["works"] = w
	db.save["homestead"] = h
	var def: Dictionary = good_def(good)
	var xp: float = float(give) * Js.num(def.get("xp"))
	db.bump_stat(uid, "fishing_xp" if def.get("skill") == "fishing" else "expedition_xp", xp)
	# The parts this load opened.
	var opened: Array = []
	for p: Dictionary in perks(int(Js.num(w["house"]))):
		if before < float(p["at"]) and float(p["at"]) < 1.0 and has(db, str(p["id"])):
			opened.append(p["id"])
	return { "ok": true, "gave": float(give), "xp": xp, "skill": def.get("skill"), "opened": opened }


## The house is up: everyone who brought anything has a keepsake for it.
static func keepsakes(db: CaptainStore, uid: String, w: Dictionary) -> void:
	var hat: Variant = Js.obj(Js.obj(cfg().get("houses")).get(str(int(Js.num(w.get("house")))))).get("keepsake")
	if hat == null:
		return
	for m: Array in CrewRules.of(db, uid):
		var cdb: CaptainStore = m[0]
		var key: String = str(Js.nz(view(cdb).get("me"), str(m[1])))
		if Js.obj(w.get("by")).has(key):
			cdb.add_to_list(str(m[1]), "unlocked_hats", hat)


# ── The garden ────────────────────────────────────────────────────────────────

static func _day() -> float:
	return float(SeaClock.day(Clock.now_ms()))


## Days of bait waiting for this captain in the garden (three at most, one the
## day it opens for them).
static func garden_days(db: CaptainStore, uid: String) -> int:
	if not has(db, "garden"):
		return 0
	var last: Variant = db.me(uid).get("garden_day")
	return 1 if last == null else clampi(int(_day() - Js.num(last)), 0, int(Js.num(perk("garden").get("keep"))))


static func pick_garden(db: CaptainStore, uid: String) -> Dictionary:
	var d: int = garden_days(db, uid)
	if not has(db, "garden"):
		return { "error": "There is no garden yet." }
	if d <= 0:
		return { "error": "Nothing's ready yet. There's more at sunrise." }
	db.update_profile(uid, { "garden_day": _day() })
	var g: Dictionary = perk("garden")
	db.add_bait(uid, str(g["bait"]), float(d) * float(g["n"]))
	return { "ok": true, "bait": g["bait"], "n": float(d) * float(g["n"]) }


# ── The spare repair kit ──────────────────────────────────────────────────────

## A second repair kit waits for the first fight of each day.
static func spare_kit(db: CaptainStore, uid: String) -> bool:
	return has(db, "repair") and Js.num(db.me(uid).get("spare_kit_day")) != _day()


static func use_spare_kit(db: CaptainStore, uid: String) -> void:
	db.update_profile(uid, { "spare_kit_day": _day() })


# ── The wanted list ───────────────────────────────────────────────────────────

const WANTS: int = 3


## Everyone else's wants for a thing ("item:war_drum"): their names.
static func wanted_by(db: CaptainStore, what: String) -> Array:
	var out: Array = []
	if not has(db, "wanted"):
		return out
	for m: Dictionary in Js.list(view(db).get("members")):
		if m.get("key") != view(db).get("me") and Js.list(m.get("wants")).has(what):
			out.append(str(m["name"]))
	return out


static func want(db: CaptainStore, uid: String, what: String) -> Dictionary:
	if not has(db, "wanted"):
		return { "error": "There is no wall for a wanted list yet." }
	var l: Array = Js.list(db.me(uid).get("wants")).duplicate()
	if l.has(what):
		l.erase(what)
	else:
		var kind: String = what.get_slice(":", 0)
		var id: String = what.get_slice(":", 1)
		if (kind == "item" and Armory.item(id).is_empty()) or (kind == "rod" and Rules.rod_by_id(id).is_empty()) or not kind in ["item", "rod"]:
			return { "error": "There is no such thing." }
		if l.size() >= WANTS:
			return { "error": "You can want three things at once. Take one down first." }
		l.append(what)
	db.update_profile(uid, { "wants": l })
	return { "ok": true, "wants": l }
