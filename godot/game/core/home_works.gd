class_name HomeWorks
extends RefCounted
## THE CREW'S HOMESTEAD (Kong, 2026-12-28: "make the whole homestead into like
## a group project thing in multiplayer"; port rules homeWorks). In a Charter
## the cottage and the longhouse are raised from GOODS the crew bring a little
## at a time: fish from a named water, timber, iron, doubloons in any amount, one feat, and for the bigger houses a
## HUNTING LIST: legendary fish, scrap, and a stint of work from
## one of the crew (Kong, 2026-12-29: "multiple people can go hunting for
## different things and all contribute"). A solo captain does just the same,
## a crew of one (Kong, 2026-12-29: "homestead should match with the
## multiplayer"). Whoever raises a house, everyone has what it gives.
##
## WHERE IT LIVES: timber and iron are each captain's own until they bring them
## (profile "timber", "iron"). What has been brought is the save's
## homestead.works { house, size, got { good: n }, hands [who is working, till
## when], by { captain key: { name, good: n } } }, which a Charter already shares. `size` is the crew when the
## first load came: a friend who joins later never makes a house dearer.
##
## FOUR MATERIALS, TWO A SIDE (Kong, 2026-12-31). Fishing gives timber (crates,
## going ashore; slowly, trawls) and the legendary fish. Raids give iron (the
## crate at the end; slowly, voyages; and dives) and scrap, off spare raid items.
## Scrap is the Forge's own (profile "forge_scrap"), but the Forge opens late, so
## a spare can be broken down here without it, for half the scrap (Forge.scrap_in).
##
## NOTHING OPENS EARLY: a perk (homeWorks.perks) belongs to a house and opens
## when that house stands (Kong, 2026-12-31: "only get all the benefits once you
## complete the build ... otherwise it's less incentive"). No upkeep, and nothing is lost by staying away.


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
static func plan(db: CaptainStore, b: String = "") -> Dictionary:
	if not on():
		return {}
	if b != "":
		return next_level(db, b)
	return Js.obj(Js.obj(cfg().get("houses")).get(str(Homestead.tier(Homestead.of(db)) + 1)))


## What any house asks for, the next or not: { good: how many }, for this crew.
static func asks(db: CaptainStore, house: int) -> Dictionary:
	var out: Dictionary = {}
	var goods: Dictionary = Js.obj(Js.obj(Js.obj(cfg().get("houses")).get(str(house))).get("goods"))
	for g: String in goods:
		out[g] = int(ceil(Js.num(goods[g]) * float((cfg()["crewScale"] as Array)[clampi(Js.list(view(db).get("crew")).size(), 1, 4) - 1]) - 0.001))
	return out


static func asks_feats(house: int) -> Array:
	var pl: Dictionary = Js.obj(Js.obj(cfg().get("houses")).get(str(house)))
	return Js.list(pl.get("feats")) if pl.has("feats") else ([pl["feat"]] if not Js.obj(pl.get("feat")).is_empty() else [])


## What has been brought to the house now being raised.
static func works(db: CaptainStore, b: String = "") -> Dictionary:
	if b != "":
		return _in_scrap(Js.obj(Js.obj(Js.obj(Js.obj(db.save.get("homestead")).get("yards")).get(b)).get("works")))
	var w: Dictionary = _in_scrap(Js.obj(Js.obj(db.save.get("homestead")).get("works")))
	return w if int(Js.num(w.get("house"))) == Homestead.tier(Homestead.of(db)) + 1 else {}


## Raid items went in whole before 2026-12-31: one already in counts as 15 scrap.
static func _in_scrap(w: Dictionary) -> Dictionary:
	for d: Dictionary in [Js.obj(w.get("got"))] + Js.obj(w.get("by")).values():
		if d.has("item:epic"):
			d["scrap"] = Js.num(d.get("scrap")) + 15.0 * Js.num(d["item:epic"])
			d.erase("item:epic")
	return w


## The crew it is measured for: as many as when it was begun, or fewer now.
static func size(db: CaptainStore, b: String = "") -> int:
	var now: int = clampi(Js.list(view(db).get("crew")).size(), 1, 4)
	var then: int = int(Js.num(works(db, b).get("size")))
	return mini(then, now) if then > 0 else now


static func scale(db: CaptainStore, b: String = "") -> float:
	return float((cfg()["crewScale"] as Array)[size(db, b) - 1])


static func need(db: CaptainStore, good: String, b: String = "") -> int:
	return int(ceil(Js.num(Js.obj(plan(db, b).get("goods")).get(good)) * scale(db, b) - 0.001))


## The doubloons in it.
static func cost(db: CaptainStore) -> float:
	return float(need(db, "coin"))


## Who is working on the house, or has: [{ good, key, crew, name, card, from, until }].
static func hands(db: CaptainStore, good: String = "", b: String = "") -> Array:
	return Js.list(works(db, b).get("hands")).filter(func(w: Dictionary) -> bool: return good == "" or w["good"] == good)


## How much of a good is in (a crewmate's work counts when their time is up).
static func got(db: CaptainStore, good: String, b: String = "") -> int:
	if good.begins_with("hand:"):
		return mini(hands(db, good, b).filter(func(w: Dictionary) -> bool: return Js.num(w["until"]) <= Clock.now_ms()).size(), need(db, good, b))
	return mini(int(Js.num(Js.obj(works(db, b).get("got")).get(good))), need(db, good, b))


## How far along one good is, 0 to 1 (work under way counts as it goes).
static func part(db: CaptainStore, good: String, b: String = "") -> float:
	var n: float = float(got(db, good, b))
	if good.begins_with("hand:"):
		n = 0.0
		for w: Dictionary in hands(db, good, b):
			n += clampf((Clock.now_ms() - Js.num(w["from"])) / maxf(1.0, Js.num(w["until"]) - Js.num(w["from"])), 0.0, 1.0)
	return minf(1.0, n / float(maxi(1, need(db, good, b))))


## How much is still to bring (no more hands than are wanted at once).
static func left(db: CaptainStore, good: String, b: String = "") -> int:
	return maxi(0, need(db, good, b) - (hands(db, good, b).size() if good.begins_with("hand:") else got(db, good, b)))


## How much of the goods is there, 0 to 1 (each good counts the same).
static func share(db: CaptainStore, b: String = "") -> float:
	var goods: Dictionary = Js.obj(plan(db, b).get("goods"))
	if goods.is_empty():
		return 0.0
	var s: float = 0.0
	for g: String in goods:
		s += part(db, g, b)
	return s / float(goods.size())


## The feats asked for: one for most houses, one from every part of the game
## for the Castle ("feats").
static func feat_defs(db: CaptainStore, b: String = "") -> Array:
	var pl: Dictionary = plan(db, b)
	return Js.list(pl.get("feats")) if pl.has("feats") else ([pl["feat"]] if not Js.obj(pl.get("feat")).is_empty() else [])


## How far the crew is with one of them: { text, now, of, tile?, not? }.
static func feat(db: CaptainStore, b: String = "", k: int = 0) -> Dictionary:
	var all: Array = feat_defs(db, b)
	if k >= all.size():
		return {}
	var f: Dictionary = all[k]
	var now: int = 0
	match str(f["kind"]):
		"isles":
			now = Js.list(db.save.get("discoveries")).size()
		"raid":
			# (Anyone's win, in a Charter.)
			now = 1 if Js.list(view(db).get("cleared")).has(f["raid"]) or (not crewed(db) and Js.includes(db.save["clears"], f["raid"])) else 0
		"yards":
			for y: Dictionary in yards():
				now += level(db, y["id"])
		"crew":
			var t: Dictionary = Js.obj(view(db).get("tally")) if crewed(db) else tally([db.save])
			now = int(Js.num(t.get(f["stat"])))
	var out: Dictionary = { "text": str(f["text"]), "now": mini(now, int(f["of"])), "of": int(f["of"]) }
	for w: String in ["tile", "not"]:
		if f.has(w):
			out[w] = f[w]
	return out


## What these captains have done between them: the deepest dive of any, and
## every bounty claimed and voyage brought home.
static func tally(saves: Array) -> Dictionary:
	var out: Dictionary = { "deepest": 0.0, "bounties": 0.0, "voyages": 0.0 }
	for sv: Dictionary in saves:
		var p: Dictionary = Js.obj(sv.get("profile"))
		out["deepest"] = maxf(out["deepest"], maxf(Js.num(p.get("gauntlet_deepest")), Js.num(p.get("dons_gauntlet_deepest"))))
		out["bounties"] += Js.num(p.get("bounties_claimed"))
		out["voyages"] += float(Js.list(sv.get("voyages")).filter(func(v: Dictionary) -> bool: return v.get("status") == "revealed").size())
	return out


## All that is still missing, "" when nothing is.
static func missing(db: CaptainStore, b: String = "") -> String:
	for g: String in Js.obj(plan(db, b).get("goods")):
		if got(db, g, b) < need(db, g, b) and left(db, g, b) <= 0:
			return "Someone's still working on it."
		if got(db, g, b) < need(db, g, b):
			return "The crew still has goods to bring." if crewed(db) else "There are still goods to bring."
	for k: int in feat_defs(db, b).size():
		var f: Dictionary = feat(db, b, k)
		if f["now"] < f["of"]:
			return "%s first." % f["text"]
	return ""


# ── The buildings round the house ─────────────────────────────────────────────
# SIX BUILDINGS, THREE LEVELS EACH (Kong, 2026-12-29: "more types of rooms with
# different types of benefits ... a true endgame flex"; port rules homeWorks
# .yards). Raised just as a house is, any of them in any order: level 1 wants the
# cottage up, level 2 the longhouse, level 3 the great hall. One benefit each,
# which grows with it; no damage, and nothing on the dial. They stand in
# homestead.yards { id: { level, works } }, which a Charter shares. Everywhere
# above, `b` is a building's id, or "" for the house itself.

static func yards() -> Array:
	return Js.list(cfg().get("yards"))


static func yard(b: String) -> Dictionary:
	for y: Dictionary in yards():
		if y["id"] == b:
			return y
	return {}


static func level(db: CaptainStore, b: String) -> int:
	return clampi(int(Js.num(Js.obj(Js.obj(Js.obj(db.save.get("homestead")).get("yards")).get(b)).get("level"))), 0, 3) if on() else 0


## The next level's own row, or {} when it is as grand as it gets.
static func next_level(db: CaptainStore, b: String) -> Dictionary:
	var l: Array = Js.list(yard(b).get("levels"))
	var at: int = level(db, b)
	return l[at] if at < l.size() else {}


## Why the next level can't be begun yet, "" when it can.
static func shut(db: CaptainStore, b: String) -> String:
	if b == "" or Homestead.tier(Homestead.of(db)) > level(db, b):
		return ""
	return ["Build the cottage first.", "Build the longhouse first.", "Build the great hall first."][mini(level(db, b), 2)]


## What a building gives as it stands now (0 when it isn't up).
static func gives(db: CaptainStore, b: String) -> float:
	var at: int = level(db, b)
	return Js.num(yard(b)["levels"][at - 1]["n"]) if at > 0 else 0.0


## The last press on a building that has everything.
static func raise(db: CaptainStore, uid: String, b: String) -> Dictionary:
	if plan(db, b).is_empty():
		return { "error": "There's nothing left to build there." }
	var why: String = shut(db, b) if shut(db, b) != "" else missing(db, b)
	if why != "":
		return { "error": why }
	var h: Dictionary = Homestead.of(db)
	var all: Dictionary = Js.obj(h.get("yards")).duplicate()
	all[b] = { "level": float(level(db, b) + 1) }
	h["yards"] = all
	Homestead._write(db, h)
	return { "ok": true, "built": yard(b)["name"], "level": all[b]["level"] }


# ── What a house gives ────────────────────────────────────────────────────────

static func perks(house: int) -> Array:
	return Js.list(cfg().get("perks")).filter(func(p: Dictionary) -> bool: return int(p["house"]) == house)


static func perk(id: String) -> Dictionary:
	for p: Dictionary in Js.list(cfg().get("perks")):
		if p["id"] == id:
			return p
	return {}


## Is this open here: its house stands.
static func has(db: CaptainStore, id: String) -> bool:
	if not on():
		return false
	var p: Dictionary = perk(id)
	if p.is_empty() or (p.get("crew") == true and not crewed(db)):
		return false
	return Homestead.tier(Homestead.of(db)) >= int(p["house"])


static func amount(db: CaptainStore, id: String) -> float:
	return Js.num(perk(id).get("n")) if has(db, id) else 0.0


## How many fish the hold takes: the captain's own, and the cottage's room.
static func hold(db: CaptainStore, p: Dictionary) -> int:
	return int(Rules.fish_hold(Js.num(p.get("fish_hold_tier")))["capacity"]) + int(amount(db, "hold")) + int(amount(db, "hold2")) + int(amount(db, "hold3")) + int(gives(db, "storehouse"))


# ── Coming by timber and iron ─────────────────────────────────────────────────

## Into this captain's own store, for the next house.
static func gain(db: CaptainStore, uid: String, good: String, n: float) -> float:
	if n <= 0.0 or not on():
		return 0.0
	# (The great hall's: a quarter more of both, never less than one.)
	if has(db, "woodpile"):
		n += maxf(1.0, float(Js.round(n * amount(db, "woodpile"))))
	db.bump_stat(uid, good, n)
	return n


static func timber_of(db: CaptainStore, uid: String, from: String, key: String) -> float:
	return gain(db, uid, "timber", Js.num(Js.obj(Js.obj(cfg().get("timber")).get(from)).get(key)))


## A voyage's, by its route.
static func voyage_iron(db: CaptainStore, uid: String, key: String) -> float:
	return gain(db, uid, "iron", Js.num(Js.obj(Js.obj(cfg().get("iron")).get("voyage")).get(key)))


## A dive's, for every depth cleared.
static func dive_iron(db: CaptainStore, uid: String, depths: float) -> float:
	return gain(db, uid, "iron", floor(Js.num(Js.obj(cfg().get("iron")).get("depth")) * depths))


## What a raid's crate holds: more for a longer raid. A raid that is lost pays none.
static func crate_iron(raid: Dictionary) -> float:
	var c: Dictionary = Js.obj(Js.obj(cfg().get("iron")).get("crate"))
	return maxf(Js.num(c.get("least")), Js.num(c.get("base")) + Js.num(c.get("ship")) * Js.list(raid.get("sequence")).size()) if on() else 0.0


## What washes up on an isle this sea month: more the further out it lies (Kong,
## 2026-12-31), somewhere in its water's range, and the same for every captain.
static func timber_isle(isle: Dictionary) -> float:
	var span: Array = Js.list(Js.obj(Js.obj(cfg().get("timber")).get("isle")).get(isle["band"]))
	if not on() or span.is_empty():
		return 0.0
	var roll: int = absi(("%s:%d" % [isle["id"], SeaClock.month(Clock.now_ms())]).hash())
	return float(int(span[0]) + roll % (int(span[1]) - int(span[0]) + 1))


## Whether an isle has timber washed up on it: once each sea month (profile "isle_timber").
static func grown(p: Dictionary, isle_id: String) -> bool:
	var last: Variant = Js.obj(p.get("isle_timber")).get(isle_id)
	return on() and (last == null or int(Js.num(last)) != SeaClock.month(Clock.now_ms()))


## What is still lying on an isle for this captain: the woodcutter's map and the
## great hall's woodpile counted in, less what they have taken this month
## (profile "isle_taken" { isle: [month, how many] }).
static func isle_left(db: CaptainStore, uid: String, isle: Dictionary) -> float:
	var id: String = str(isle["id"])
	if not grown(db.me(uid), id):
		return 0.0
	var n: float = ceil(timber_isle(isle) * (1.0 + HomeBoosts.on(db, "woodmap")))
	if has(db, "woodpile"):
		n += maxf(1.0, float(Js.round(n * amount(db, "woodpile"))))
	return maxf(0.0, n - _isle_taken(db.me(uid), id))


## THE WATCHTOWER KEEPS AN EYE ON THE ISLES (Kong, 2026-12-31): the chart marks
## the ones with timber lying on them (those been ashore on), and it is said when
## a new sea month has brought more to an isle this captain had taken from.
static func isles_marked(db: CaptainStore, uid: String) -> Dictionary:
	var out: Dictionary = {}
	if level(db, "watchtower") < 1:
		return out
	var been: Array = Js.list(db.save.get("discoveries"))
	for i: Dictionary in Rules.data()["isles"]:
		var n: float = isle_left(db, uid, i) if been.has(i["id"]) else 0.0
		if n > 0.0:
			out[i["id"]] = n
	return out


static func timber_back(db: CaptainStore, uid: String) -> bool:
	var month: int = SeaClock.month(Clock.now_ms())
	var p: Dictionary = db.me(uid)
	var told: int = int(Js.num(p.get("timber_told")))
	if told >= month or level(db, "watchtower") < 1:
		return false
	var cut: Dictionary = Js.obj(p.get("isle_timber"))
	var some: Dictionary = Js.obj(p.get("isle_taken"))
	return cut.values().any(func(m: Variant) -> bool: return int(Js.num(m)) >= told and int(Js.num(m)) < month) \
		or some.values().any(func(t: Variant) -> bool: return int(Js.num(Js.list(t)[0])) >= told and int(Js.num(Js.list(t)[0])) < month)


static func timber_told(db: CaptainStore, uid: String) -> Dictionary:
	db.update_profile(uid, { "timber_told": float(SeaClock.month(Clock.now_ms())) })
	return { "ok": true }


static func _isle_taken(p: Dictionary, id: String) -> float:
	var t: Array = Js.list(Js.obj(p.get("isle_taken")).get(id))
	return Js.num(t[1]) if t.size() == 2 and int(Js.num(t[0])) == SeaClock.month(Clock.now_ms()) else 0.0


## So many logs taken off it (no more than there are). The last of them closes
## the isle until the next month, so a map lit afterwards finds nothing there.
static func take_isle(db: CaptainStore, uid: String, isle: Dictionary, want: float) -> float:
	var id: String = str(isle["id"])
	var left: float = isle_left(db, uid, isle)
	var n: float = clampf(floor(want), 0.0, left)
	if n <= 0.0:
		return 0.0
	var month: float = float(SeaClock.month(Clock.now_ms()))
	var taken: Dictionary = Js.obj(db.me(uid).get("isle_taken")).duplicate()
	if n >= left:
		taken.erase(id)
		db.update_profile(uid, { "isle_timber": Js.obj(db.me(uid).get("isle_timber")).merged({ id: month }, true) })
	else:
		taken[id] = [month, _isle_taken(db.me(uid), id) + n]
	db.update_profile(uid, { "isle_taken": taken })
	db.bump_stat(uid, "timber", n)
	return n


# ── Bringing goods ────────────────────────────────────────────────────────────

static func water_of(good: String) -> String:
	return good.get_slice(":", 1) if good.begins_with("fish:") or good.begins_with("rare:") else ""


static func good_def(good: String) -> Dictionary:
	return Js.obj(Js.obj(cfg().get("goods")).get(good))


## The fish aboard that this good takes: [{ fish_id, name, n }], plainest first.
static func fish_for(db: CaptainStore, uid: String, good: String) -> Array:
	var out: Array = []
	for st: Dictionary in db.hold_stacks(uid):
		for f: Dictionary in db.save["species"]:
			if float(f["id"]) == float(st["fish_id"]) and str(f["habitat"]) == water_of(good) and (not good.begins_with("rare:") or int(Js.num(f.get("bite_rarity"))) >= 5):
				out.append({ "fish_id": float(st["fish_id"]), "name": str(f["name"]), "n": int(st["quantity"]), "rarity": int(Js.num(f.get("bite_rarity"))), "worth": Js.num(f.get("sell_value")) })
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["worth"] < b["worth"])
	return out


const RANKS: Dictionary = { "rare": 2, "epic": 3, "legendary": 4 }


## The raid items this captain could break down for scrap: never one that is
## mounted, nor the last of one they have tempered, nor an Abyssal one.
## [{ id, name, n, rank, worth }]
static func spare_items(db: CaptainStore, uid: String) -> Array:
	var p: Dictionary = db.me(uid)
	var held: Dictionary = Forge.counts(Js.list(p.get("raid_items")))
	var worn: Dictionary = Forge.counts(Js.list(p.get("equipped_raid_items")))
	var out: Array = []
	for id: String in held:
		var it: Dictionary = Armory.item(id)
		var rank: int = int(RANKS.get(str(it.get("rarity", "")), 0))
		var n: int = int(held[id]) - maxi(int(worn.get(id, 0)), 1 if Forge.grade_of(p, id) > 0 else 0)
		if n > 0 and rank > 0:
			out.append({ "id": id, "name": str(it.get("name", id)), "n": n, "rank": rank, "worth": Forge.scrap_in(p, id) })
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["rank"] < b["rank"] if a["rank"] != b["rank"] else a["name"] < b["name"])
	return out


## The crew who could work on the house: good enough, and with no other job.
static func free_hands(db: CaptainStore, uid: String, good: String) -> Array:
	var out: Array = Crew.live(db).filter(func(c: Dictionary) -> bool:
		return Js.num(c.get("rarity")) >= Js.num(good_def(good).get("rarity")) and c.get("raid_slot") == null and c.get("voyage_slot") == null \
			and c.get("pending_trait") == null and Crew._reassign_error(db, uid, c) == "")
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Js.num(a.get("xp")) < Js.num(b.get("xp")))
	return out


## Why this one of the crew is spoken for: they are building ("" when not).
static func hand_error(db: CaptainStore, crew_id: float) -> String:
	for w: Dictionary in Js.list(db.save.get("homeHands")):
		if float(w["crew"]) == crew_id and Js.num(w["until"]) > Clock.now_ms():
			return "This crew is working on your house. They're back in %s." % wait(Js.num(w["until"]) - Clock.now_ms())
	return ""


## "2h 10m"
static func wait(ms: float) -> String:
	var m: int = maxi(1, int(ceil(ms / 60000.0)))
	return "%dm" % m if m < 60 else ("%dh" % (m / 60) if m % 60 == 0 else "%dh %dm" % [m / 60, m % 60])


## How much of a good this captain has to hand.
static func mine(db: CaptainStore, uid: String, good: String) -> int:
	if good == "coin":
		return int(Js.num(db.me(uid).get("doubloons")))
	if good.begins_with("hand:"):
		return free_hands(db, uid, good).size()
	if good == "scrap":
		return spare_items(db, uid).reduce(func(a: int, o: Dictionary) -> int: return a + int(o["n"]) * int(o["worth"]), int(Js.num(db.me(uid).get("forge_scrap"))))
	if water_of(good) == "":
		return int(Js.num(db.me(uid).get(good)))
	var n: int = 0
	for f: Dictionary in fish_for(db, uid, good):
		n += f["n"]
	return n


## Bring some of a good (`which`: the fish, the item or the crewmate, by id): never more than is wanted or held.
## Each one pays the one who brought it a little XP.
static func bring(db: CaptainStore, uid: String, good: String, n: float, which: Variant = null, b: String = "") -> Dictionary:
	if not Js.obj(plan(db, b).get("goods")).has(good):
		return { "error": "The house doesn't need that." if b == "" else "It doesn't need that." }
	if shut(db, b) != "":
		return { "error": shut(db, b) }
	var wanting: int = left(db, good, b)
	if wanting <= 0:
		return { "error": "There is enough of that already." }
	if is_nan(n):
		return { "error": "You have none to bring." }
	var have: int = mine(db, uid, good)
	var hand: Dictionary = {}
	if good.begins_with("hand:"):
		have = 0
		for c: Dictionary in free_hands(db, uid, good):
			if float(c["id"]) == Js.num(which):
				hand = c
				have = 1
	# Scrap already made, or one spare item broken down for it (`which`).
	var broke: String = str(which) if good == "scrap" and which != null else ""
	if good == "scrap":
		have = int(Js.num(db.me(uid).get("forge_scrap"))) if broke == "" else 0
		for o: Dictionary in spare_items(db, uid) if broke != "" else []:
			if o["id"] == broke:
				have = int(o["worth"])
				n = float(have)
	if water_of(good) != "":
		have = 0
		for f: Dictionary in fish_for(db, uid, good):
			if f["fish_id"] == Js.num(which):
				have = f["n"]
	var give: int = mini(int(maxf(1.0, floor(n))), mini(wanting, have))
	if give <= 0:
		return { "error": "You have none to bring." }
	if good == "coin":
		if db.deduct_doubloons(uid, float(give)) == null:
			return { "error": "You have none to bring." }
		db.ledger(uid, -float(give), "Homestead: %s" % (yard(b)["name"] if b != "" else Homestead.next_build(Homestead.of(db))["name"]))
	elif good == "scrap":
		# (What the build doesn't need of it stays with the captain.)
		if broke != "":
			Forge._take(db, uid, broke)
			Forge._tidy(db, uid)
		Forge._scrap(db, uid, float((have if broke != "" else 0) - give))
	elif water_of(good) != "":
		if not db.take_from_hold(uid, Js.num(which), float(give)):
			return { "error": "You have none to bring." }
	elif hand.is_empty():
		db.bump_stat(uid, good, -float(give))
	var h: Dictionary = Homestead.of(db)
	var w: Dictionary = works(db, b).duplicate(true)
	if w.is_empty():
		w = { "house": float(Homestead.tier(h) + 1), "size": float(size(db, b)), "got": {}, "by": {} }
	var key: String = str(Js.nz(view(db).get("me"), uid))
	if hand.is_empty():
		w["got"][good] = Js.num(w["got"].get(good)) + give
	else:
		var now: float = Clock.now_ms()
		var job: Dictionary = { "good": good, "key": key, "crew": float(hand["id"]), "card": hand["card_id"], "name": Crew._member(hand)["name"],
			"from": now, "until": now + Js.num(good_def(good).get("days")) * SeaClock.CYCLE_MS }
		w["hands"] = Js.list(w.get("hands")) + [job]
		# (Their captain's own save knows they are busy.)
		db.save["homeHands"] = Js.list(db.save.get("homeHands")).filter(func(o: Dictionary) -> bool: return Js.num(o["until"]) > now) + [{ "crew": job["crew"], "until": job["until"] }]
	var row: Dictionary = Js.obj(w["by"].get(key)).duplicate()
	row["name"] = str(Js.nz(db.me(uid).get("username"), "A captain"))
	row[good] = Js.num(row.get(good)) + give
	w["by"][key] = row
	if b == "":
		h["works"] = w
	else:
		var all: Dictionary = Js.obj(h.get("yards")).duplicate()
		all[b] = { "level": float(level(db, b)), "works": w }
		h["yards"] = all
	db.save["homestead"] = h
	var def: Dictionary = good_def(good)
	var xp: float = float(give) * Js.num(def.get("xp"))
	if xp > 0.0:
		db.bump_stat(uid, "fishing_xp" if def.get("skill") == "fishing" else "expedition_xp", xp)
	var out: Dictionary = { "ok": true, "gave": float(give), "xp": xp, "skill": def.get("skill"), "for": "the house" if b == "" else str(yard(b)["name"]).replace("The ", "the ") }
	if good.begins_with("rare:"):
		var what: String = ""
		for f: Dictionary in db.save["species"]:
			if float(f["id"]) == Js.num(which):
				what = str(f["name"])
		out["rare"] = ("%d %s" % [give, what]) if give > 1 else "a %s" % what
	return out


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


## The Castle's recalls, for everyone aboard.
static func free_recalls(db: CaptainStore, uid: String) -> void:
	for m: Array in CrewRules.of(db, uid):
		(m[0] as CaptainStore).update_profile(str(m[1]), { "home_recall": true })


# ── The way home ──────────────────────────────────────────────────────────────

## This captain has something the house wants, and hasn't been home yet: the
## compass points there till they have (the first visit says what it is for).
static func beckons(db: CaptainStore, uid: String) -> bool:
	if not on() or db.me(uid).get("home_seen") == true or plan(db).is_empty():
		return false
	return Js.num(db.me(uid).get("timber")) + Js.num(db.me(uid).get("iron")) > 0.0 or mine(db, uid, "fish:shallows") >= 5


static func saw(db: CaptainStore, uid: String) -> Dictionary:
	db.update_profile(uid, { "home_seen": true })
	if has(db, "light"):
		db.update_profile(uid, { "home_light": true })
	if has(db, "recall"):
		db.update_profile(uid, { "home_recall": true })
	return { "ok": true }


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
	# The great hall's bigger garden.
	if has(db, "crawlers"):
		var c: Dictionary = perk("crawlers")
		db.add_bait(uid, str(c["bait"]), float(d) * float(c["n"]))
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


## A captain can pin what they are after: a crew from the cottage on, and anyone
## with the Smithy at level 3.
static func can_want(db: CaptainStore) -> bool:
	return has(db, "wanted") or level(db, "smithy") >= 3


## THE HUNT (the Smithy at level 3): the pinned items a raid's crate can hold,
## [] for none. The Challenge drops what the raid does.
static func hunts(db: CaptainStore, uid: String, raid: String) -> Array:
	if raid == "" or level(db, "smithy") < 3:
		return []
	var pool: Array = Js.list(Battle.raid_def(raid).get("loot")).map(func(o: Dictionary) -> String: return "item:%s" % o["id"])
	return Js.list(db.me(uid).get("wants")).filter(func(w: Variant) -> bool: return pool.has(w)).map(func(w: Variant) -> String: return str(w).get_slice(":", 1))


static func want(db: CaptainStore, uid: String, what: String) -> Dictionary:
	if not can_want(db):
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
