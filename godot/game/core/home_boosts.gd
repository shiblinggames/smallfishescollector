class_name HomeBoosts
extends RefCounted
## BOOSTS FROM HOME (Kong, 2026-12-28: "how in world of Warcraft you get global
## buffs", "you have to go to the home and activate it and it lasts for a
## certain amount of time"; port rules homeBoosts). Each furniture slot gives
## one: the better the piece in it, the stronger; the bigger the house, the
## longer. Set going at the Homestead for a few fish. Nothing here touches the
## dial.
##
## A SET, NOT ONE (Kong, 2026-12-31: "more specific like coop boosts or boosts to
## ultimate damage", "x amount of boosts active at one time", "it's strategic what
## temp boosts you take out with you"). Every boost has a group (attack, survive,
## crew, reward; catch, sail) and ONLY ONE OF A GROUP RUNS AT A TIME, so nothing
## stacks on itself. A side starts with room for one; more room comes with a
## bigger house and what is won out there (slots, slot_goods). Some boosts are not
## furniture but WON: `from` says where (a raid, a tier of raid, a dive's depth),
## `wins` how many times for each strength, counted off the captain's own record,
## so nothing is rolled for and nothing can be missed.
##
## IN A CREW (Kong, 2026-12-31: "group stuff can only be used once it doesn't
## stack. But individual boosts can be on for multiple individuals"): every
## captain runs their own set and it helps their own ship alone. A CREW boost
## (group crew) helps everyone, and the whole crew has one of them at a time,
## whoever set it going; to the others it takes none of their own room.
##
## WHERE IT LIVES: the save's homestead.boosts { <captain>/<boost>, or the bare
## <boost> for a crew's: { slot, n, until, total, by } }, which a Charter shares
## (older saves have no `by`, and those count for everyone until they end); and
## homestead.boostSlots { <side>: { n: rooms opened, got: { good: n } } }. What a
## captain last chose is their own: profile boost_pack { side: [boosts] }, and
## the sets they saved boost_sets [[boosts]]. THE CLOCK STOPS WHILE NOBODY PLAYS: tick() leaves its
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
	if slot == "match":
		return str(kinds()[slot]["flat"])
	return str(kinds()[slot]["flat"]) % int(n) if n >= 1.0 and kinds()[slot].has("flat") else str(kinds()[slot]["effect"]) % int(round(n * 100.0))


## Why a raid boost does nothing where it is taken, "" when it counts. at: dive,
## practice, friends (more than one captain) and the ship's seat. The boss
## hunter is not in it: it waits for the boss (BoostRow dims it until then).
static func idle(slot: String, at: Dictionary) -> String:
	var seat: Dictionary = Js.obj(at.get("seat"))
	if slot == "lantern" and not dark():
		return "Only at night"
	if slot == "bell" and at.get("dive") != true:
		return "Only in dives"
	if group(slot) == "crew" and at.get("friends") != true:
		return "Only with friends"
	if group(slot) == "reward" and at.get("practice") == true:
		return "Not in practice"
	if slot == "powder" and Js.obj(seat.get("mega")).is_empty():
		return "You have no ultimate"
	if slot == "tar" and str(Js.nz(seat.get("repairKit"), "")) == "":
		return "You have no repair kit"
	return ""


## The night lantern's hours: the same dark that brings the night fish.
static func dark() -> bool:
	return float(SeaClock.at(Clock.now_ms())["darkness"]) >= 0.5


## What a catch's Fishing XP is multiplied by, here and now.
static func catch_mult(db: CaptainStore) -> float:
	return 1.0 + on(db, "floor") + (on(db, "lantern") if dark() else 0.0)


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
	if won(slot):
		return 0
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
	if won(slot):
		var lv: int = level(slot, tally(db, uid, slot))
		return float(kinds()[slot]["n"][lv - 1]) if lv > 0 else 0.0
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
	for s: String in ["raid", "fishing"]:
		for b: Dictionary in _kept(db, s):
			var left: float = Js.num(b.get("until")) - now()
			if left > 0.0 and (side == "" or side == s):
				out.append({ "side": s, "slot": str(b["slot"]), "n": float(b["n"]), "left": left, "total": float(b["total"]) })
	return out


## A side's boosts that count for this captain, run out or not, in the order set
## going. own: only what they set going themselves.
static func _kept(db: CaptainStore, side: String, own: bool = false) -> Array:
	return Js.obj(Js.obj(db.save.get("homestead")).get("boosts")).values().filter(func(b: Variant) -> bool:
		return kinds().has(Js.obj(b).get("slot")) and kinds()[b["slot"]]["side"] == side and (mine(db, b) or not own and group(b["slot"]) == "crew"))


static func mine(db: CaptainStore, b: Dictionary) -> bool:
	return b.get("by") == null or str(b["by"]) == str(db.save["uid"])


## A crew boost a crewmate has running, or {}.
static func crewmates(db: CaptainStore) -> Dictionary:
	for b: Dictionary in _kept(db, "raid"):
		if not mine(db, b) and Js.num(b.get("until")) > now():
			return b
	return {}


## Everything running but this captain's own on a side, and with a crew boost
## coming, the crew's old one: what a new set is laid beside.
static func _beside(db: CaptainStore, side: String, want: Array) -> Dictionary:
	var all: Dictionary = Js.obj(Js.obj(db.save.get("homestead")).get("boosts"))
	var out: Dictionary = {}
	var crew: bool = want.any(func(w: String) -> bool: return group(w) == "crew")
	for k: String in all:
		var b: Dictionary = Js.obj(all[k])
		if not kinds().has(b.get("slot")) or kinds()[b["slot"]]["side"] == side and mine(db, b) or crew and group(b["slot"]) == "crew":
			continue
		out[k] = b
	return out


static func _key(db: CaptainStore, slot: String) -> String:
	return slot if group(slot) == "crew" else "%s/%s" % [db.save["uid"], slot]


## How strong this one is running now, 0 when it is not.
static func on(db: CaptainStore, slot: String) -> float:
	for b: Dictionary in active(db):
		if b["slot"] == slot:
			return b["n"]
	return 0.0


## A RAID OR A DIVE TAKES IT ABOARD: the raid boost running as it begins counts
## to its end, though the time runs out on the way.
static func aboard(db: CaptainStore, uid: String, at: Dictionary = {}) -> void:
	if cfg().is_empty():
		return
	var a: Array = together(active(db, "raid"), at).map(func(b: Dictionary) -> Dictionary: return { "slot": b["slot"], "n": b["n"] })
	if not a.is_empty() or db.me(uid).get("run_boost") != null:
		db.update_profile(uid, { "run_boost": null if a.is_empty() else a })


## 1.12 when the raid being sailed took this boost aboard, else 1.
static func run_mult(db: CaptainStore, uid: String, slot: String) -> float:
	var kept: Variant = null if cfg().is_empty() else db.me(uid).get("run_boost")
	# (A save from before the sets has one, not a list.)
	for b: Dictionary in [kept] if kept is Dictionary else Js.list(kept):
		if b.get("slot") == slot:
			return 1.0 + float(b["n"])
	return 1.0


## FIGHT BOOSTS ARE WEAKER TOGETHER (Kong, 2026-12-31: "turn it down a little"):
## every attack, survive and crew boost that counts where it is taken runs at a
## share of its strength, by how many there are (port rules `together`). Rewards,
## plain numbers and whatever does nothing there are left alone. at: dive,
## friends. A crewmate's crew boost counts among them.
static func together(all: Array, at: Dictionary) -> Array:
	var fight: Array = all.filter(func(b: Dictionary) -> bool: return _fights(b["slot"], at))
	var part: float = share(fight.size())
	return all.map(func(b: Dictionary) -> Dictionary:
		var plain: bool = kinds()[b["slot"]].has("flat") and float(b["n"]) >= 1.0
		return b.merged({ "n": float(b["n"]) * part }, true) if _fights(b["slot"], at) and not plain else b)


static func _fights(slot: String, at: Dictionary) -> bool:
	return group(slot) in ["attack", "survive"] and (slot != "bell" or at.get("dive") == true) or group(slot) == "crew" and at.get("friends") == true


static func share(n: int) -> float:
	var s: Array = cfg()["together"]
	return float(s[clampi(n, 1, s.size()) - 1])


## Has this home ever set one going?
static func tried(db: CaptainStore) -> bool:
	return Js.obj(db.save.get("homestead")).has("boosts")


## How many fish one takes (fewer with the great hall's larder).
static func cost(db: CaptainStore) -> int:
	return maxi(1, int(cfg()["fish"]) - int(HomeWorks.amount(db, "larder")))


## The fish it would take, the plainest first: [{ fish_id, name, n }], or []
## when there are too few aboard. of: for how many boosts.
static func fish_for(db: CaptainStore, uid: String, of: int = 1) -> Array:
	var all: Array = []
	for st: Dictionary in Rack.loose(db, uid):
		for f: Dictionary in db.save["species"]:
			if float(f["id"]) == float(st["fish_id"]) and Js.num(f.get("sell_value")) > 0.0:
				all.append({ "fish_id": float(st["fish_id"]), "name": str(f["name"]), "n": int(st["quantity"]), "worth": Js.num(f["sell_value"]) })
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["worth"] < b["worth"])
	var want: int = cost(db) * of
	var out: Array = []
	for f: Dictionary in all:
		if want <= 0:
			break
		f["n"] = mini(f["n"], want)
		want -= f["n"]
		out.append(f)
	return out if want <= 0 else []


# ── Won, not bought ───────────────────────────────────────────────────────────

static func won(slot: String) -> bool:
	return Js.obj(kinds().get(slot)).has("from")


static func group(slot: String) -> String:
	return str(kinds()[slot]["group"])


## How often this captain has won it, or how deep they have banked.
static func tally(db: CaptainStore, uid: String, slot: String) -> int:
	var f: Dictionary = Js.obj(kinds()[slot].get("from"))
	if f.has("dive"):
		return int(maxf(Js.num(db.me(uid).get("gauntlet_deepest")), Js.num(db.me(uid).get("dons_gauntlet_deepest"))))
	if f.has("feeds"):
		# By the lifetime log, which a new cycle leaves alone.
		var n: float = 0.0
		for s: Dictionary in db.save["species"]:
			if _feeds(f, s):
				n += Js.num(Js.obj(Js.obj(db.save.get("lifetime")).get(Js.key(s["id"]))).get("n"))
		return int(n)
	if f.has("isles"):
		return Js.list(db.save.get("discoveries")).size()
	if f.has("raid"):
		return db.clear_count(uid, str(f["raid"])) + db.clear_count(uid, "%s_challenge" % f["raid"])
	db.me(uid)
	return Js.list(db.save.get("raidClears")).filter(func(c: Dictionary) -> bool: return str(c["raid_id"]).ends_with(str(f["mode"]))).size()


## Its strength's place in the list, from 1 (0: not won yet).
static func level(slot: String, n: int) -> int:
	return Js.list(kinds()[slot]["wins"]).filter(func(w: Variant) -> bool: return n >= int(w)).size()


## How many more for the next strength, 0 when it is as strong as it gets.
static func more(db: CaptainStore, uid: String, slot: String) -> int:
	var n: int = tally(db, uid, slot)
	for w: Variant in kinds()[slot]["wins"]:
		if n < int(w):
			return int(w) - n
	return 0


## What a raid's boss leaves for home, once its clear is written down: a flag,
## and a boost won or made stronger by it. Rows for the crate, as items are.
static func boss_spoils(db: CaptainStore, uid: String, raid_id: String, tier: String) -> Array:
	if cfg().is_empty() or raid_id == "reef_skirmish":
		return []
	var out: Array = [_good_row(db, uid, "black_flags" if raid_id.ends_with("_challenge") or tier == "coopc" else "boss_flags", 1)]
	for slot: String in kinds():
		var f: Dictionary = Js.obj(kinds()[slot].get("from"))
		if f.get("raid") == raid_id.trim_suffix("_challenge") or (f.has("mode") and (raid_id.ends_with(str(f["mode"])) or ("@" + tier) == f["mode"])):
			out.append_array(_won_row(slot, tally(db, uid, slot) - 1, tally(db, uid, slot)))
	return out


## The same for a dive banked: deepest before it, and the depths sunk in it.
static func dive_spoils(db: CaptainStore, uid: String, was: int, cleared: int) -> Array:
	if cfg().is_empty():
		return []
	var n: int = cleared / int(cfg()["goods"]["dive_idols"]["every"])
	return ([_good_row(db, uid, "dive_idols", n)] if n > 0 else []) + _won_row("bell", was, tally(db, uid, "bell"))


static func _feeds(f: Dictionary, fish: Dictionary) -> bool:
	return Js.num(fish.get("bite_rarity")) >= float(f["rarity"]) and Js.list(FishBias.cfg().get(f["feeds"])).has(str(fish.get("name")))


## What a fish landed leaves for home, once it is in the log.
static func fish_spoils(db: CaptainStore, uid: String, fish: Dictionary) -> Array:
	if cfg().is_empty():
		return []
	var out: Array = []
	if Js.num(fish.get("bite_rarity")) >= float(cfg()["goods"]["pearls"]["rarity"]) and wanted(db, uid, "pearls"):
		out.append(_good_row(db, uid, "pearls", 1))
	if _feeds(kinds()["lantern"]["from"], fish):
		var n: int = tally(db, uid, "lantern")
		out.append_array(_won_row("lantern", n - 1, n))
	return out


## A treasure hunt finished.
static func hunt_spoils(db: CaptainStore, uid: String) -> Array:
	return [_good_row(db, uid, "casket_keys", 1)] if not cfg().is_empty() and wanted(db, uid, "casket_keys") else []


## A first time ashore, once it is written down.
static func isle_spoils(db: CaptainStore, uid: String) -> Array:
	var n: int = 0 if cfg().is_empty() else tally(db, uid, "woodmap")
	return [] if cfg().is_empty() else _won_row("woodmap", n - 1, n)


## Fishing's goods come often, so only while there is room left to open with them
## and this captain has too few.
static func wanted(db: CaptainStore, uid: String, good: String) -> bool:
	var s: Dictionary = next_slot(db, "fishing")
	return not s.is_empty() and Js.num(db.me(uid).get(good)) < Js.num(s["goods"].get(good)) - Js.num(s["got"].get(good))


static func _won_row(slot: String, was: int, n: int) -> Array:
	var lv: int = level(slot, n)
	if lv <= level(slot, was):
		return []
	var k: Dictionary = kinds()[slot]
	return [{ "id": "boost:" + slot, "name": "%s, a new boost for home" % k["name"] if level(slot, was) == 0 else "%s, now %s" % [k["name"], words(slot, float(k["n"][lv - 1]))], "rarity": "rare", "image": k["image"] }]


static func _good_row(db: CaptainStore, uid: String, good: String, n: int) -> Dictionary:
	db.bump_stat(uid, good, float(n))
	var g: Dictionary = cfg()["goods"][good]
	return { "id": good, "name": str(g["one"]) if n == 1 else "%d %s" % [n, str(g["name"]).to_lower()], "rarity": "common", "image": g["image"] }


# ── Room for more of them ─────────────────────────────────────────────────────

## How many of a side run at once.
static func slots(db: CaptainStore, side: String) -> int:
	return 1 + int(Js.num(Js.obj(Js.obj(Js.obj(db.save.get("homestead")).get("boostSlots")).get(side)).get("n")))


## The room to be opened next: { house, goods, got }, or {} when all are.
static func next_slot(db: CaptainStore, side: String) -> Dictionary:
	var all: Array = Js.list(Js.obj(cfg().get("slots")).get(side))
	var n: int = slots(db, side)
	if n >= all.size():
		return {}
	return (all[n] as Dictionary).merged({ "got": Js.obj(Js.obj(Js.obj(Homestead.of(db).get("boostSlots")).get(side)).get("got")) })


## homeBoostSlot: hand over what this captain has of it; the last of it opens it.
static func open_slot(db: CaptainStore, uid: String, side: String) -> Dictionary:
	var s: Dictionary = next_slot(db, side)
	if s.is_empty():
		return { "error": "There's no more room to open." }
	var h: Dictionary = Homestead.of(db)
	if Homestead.tier(h) < int(s["house"]):
		return { "error": "That needs a bigger house." }
	var got: Dictionary = (s["got"] as Dictionary).duplicate()
	var gave: float = 0.0
	var whole: bool = true
	for g: String in s["goods"]:
		var n: float = minf(float(s["goods"][g]) - Js.num(got.get(g)), floor(Js.num(db.me(uid).get(g))))
		if n > 0.0:
			db.bump_stat(uid, g, -n)
			got[g] = Js.num(got.get(g)) + n
			gave += n
		whole = whole and Js.num(got.get(g)) >= float(s["goods"][g])
	if gave <= 0.0:
		return { "error": "You have none of that to bring." }
	var all: Dictionary = Js.obj(h.get("boostSlots")).duplicate()
	all[side] = { "n": float(slots(db, side)) if whole else float(slots(db, side) - 1), "got": {} if whole else got }
	h["boostSlots"] = all
	db.save["homestead"] = h
	return { "ok": true, "gave": gave, "opened": whole, "side": side }


# ── The set ───────────────────────────────────────────────────────────────────

## Only what can stand together: one of each group, no more than there is room
## for, the latest named kept, none this captain hasn't got.
static func fit(db: CaptainStore, uid: String, side: String, want: Array) -> Array:
	var out: Array = []
	for slot_: Variant in want:
		var slot: String = str(slot_)
		if not kinds().has(slot) or kinds()[slot]["side"] != side or strength(db, uid, slot) <= 0.0:
			continue
		out = out.filter(func(o: String) -> bool: return group(o) != group(slot))
		out.append(slot)
	return out.slice(maxi(0, out.size() - slots(db, side)))


## What this captain has chosen for a side: their own pick, or what last ran.
static func packed(db: CaptainStore, uid: String, side: String) -> Array:
	var p: Variant = Js.obj(db.me(uid).get("boost_pack")).get(side)
	return fit(db, uid, side, p if p is Array else _kept(db, side, true).map(func(b: Dictionary) -> String: return str(b["slot"])))


## homeBoostPack
static func pack(db: CaptainStore, uid: String, side: String, want: Array) -> Dictionary:
	if not Js.obj(cfg().get("slots")).has(side):
		return { "error": "There is no such set." }
	var all: Dictionary = Js.obj(db.me(uid).get("boost_pack")).duplicate()
	all[side] = fit(db, uid, side, want)
	db.update_profile(uid, { "boost_pack": all })
	return { "ok": true }


## homeBoostSet: everything chosen for a side, all from now. It takes the place
## of what this captain had running there, and a crew boost of the crew's last.
## chore: started by the rounds, which leave a friend's crew boost be.
static func light_set(db: CaptainStore, uid: String, side: String, chore: bool = false) -> Dictionary:
	var want: Array = packed(db, uid, side)
	if chore and not crewmates(db).is_empty():
		want = want.filter(func(w: String) -> bool: return group(w) != "crew")
	if want.is_empty():
		return { "error": "Pick a boost first." }
	var fish: Array = fish_for(db, uid, want.size())
	if fish.is_empty():
		return { "error": "It takes %d fish from your hold." % (cost(db) * want.size()) }
	for f: Dictionary in fish:
		db.take_from_hold(uid, f["fish_id"], float(f["n"]))
	var h: Dictionary = Homestead.of(db)
	var total: float = float(lasts(db)) * 60000.0
	var b: Dictionary = _beside(db, side, want)
	var says: Array = []
	for slot: String in want:
		b[_key(db, slot)] = { "slot": slot, "n": strength(db, uid, slot), "until": now() + total, "total": total, "by": uid }
		says.append(words(slot, float(b[_key(db, slot)]["n"])))
	h["boosts"] = b
	h["boostSeen"] = now()
	db.save["homestead"] = h
	return { "ok": true, "slots": want, "says": says, "total": total }


const SETS: int = 4


static func sets(prof: Dictionary) -> Array:
	return Js.list(prof.get("boost_sets"))


static func same_set(a: Array, b: Array) -> bool:
	return a.size() == b.size() and a.all(func(x: Variant) -> bool: return b.has(x))


## keepBoostSet: the raid set as it is chosen now, to choose again in one press.
static func keep_set(db: CaptainStore, uid: String) -> Dictionary:
	var now_: Array = packed(db, uid, "raid")
	var all: Array = sets(db.me(uid)).duplicate(true)
	if now_.is_empty():
		return { "error": "Pick a boost first." }
	if all.any(func(s: Array) -> bool: return same_set(s, now_)):
		return { "error": "You have that one saved." }
	if all.size() >= SETS:
		return { "error": "You can keep %d sets. Remove one first." % SETS }
	all.append(now_)
	db.update_profile(uid, { "boost_sets": all })
	return { "ok": true }


static func drop_set(db: CaptainStore, uid: String, i: int) -> Dictionary:
	var all: Array = sets(db.me(uid)).duplicate(true)
	if i < 0 or i >= all.size():
		return { "error": "That set is gone." }
	all.remove_at(i)
	db.update_profile(uid, { "boost_sets": all })
	return { "ok": true }


## Set one going by itself. It takes the place of the one in its group, or of
## the oldest when there is no room; the same one again starts its time over.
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
	var side: String = kinds()[slot]["side"]
	var b: Dictionary = _beside(db, side, [slot])
	var stay: Array = _kept(db, side, true).filter(func(o: Dictionary) -> bool: return Js.num(o.get("until")) > now() and group(o["slot"]) != group(slot))
	stay = stay.slice(maxi(0, stay.size() + 1 - slots(db, side)))
	for o: Dictionary in stay:
		b[_key(db, o["slot"])] = o
	pack(db, uid, side, stay.map(func(o: Dictionary) -> String: return str(o["slot"])) + [slot])
	b[_key(db, slot)] = { "slot": slot, "n": n, "until": now() + total, "total": total, "by": uid }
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
