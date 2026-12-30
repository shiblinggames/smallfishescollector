class_name NextStep
extends RefCounted
## WHAT TO DO ABOUT IT (Kong, 2026-12-29: "Are there helpful tips when you get
## stuck?"). One plain line for each thing that stops a captain: what is wrong,
## then where to go. Said only when they are stopped, never before. The rules'
## own refusals (core/) stay as they are; the fuller words are here.

## A refusal too short to act on, and what is said instead.
const FULLER: Dictionary = {
	"Not enough doubloons": SHORT,
	"Insufficient doubloons": SHORT,
	"You haven't got the coin": SHORT,
	"Not enough Fathoms": "Not enough Fathoms. You earn them by diving the gauntlets.",
	"The Forge is locked": "The Forge is locked. Unlock it in the Davy Jones Gauntlet's Locker.",
	"No free trawl slot": "Every hand you can send is out. Collect a trawl that's back, or wait for one.",
	"You need at least one crew member aboard": "Nobody's sailing yet. Press the captain's seat to fill it.",
}
const SHORT: String = "Not enough doubloons. The market on The Mainland pays the most for fish."


static func fuller(t: String) -> String:
	return str(FULLER.get(t.trim_suffix("."), t))


## A full hold in the water `zone`: who buys there, and who pays more.
static func full_hold(zone: String) -> String:
	for r: Dictionary in Chart.residents():
		if r["zoneId"] == zone:
			return "Your hold is full. %s buys fish out here (see the compass). The market on The Mainland pays more." % r["name"]
	return "Your hold is full. Sell your fish at the market on The Mainland."


static func no_bait(prof: Dictionary) -> String:
	if Harbour.worms_ready(prof):
		return "You're out of bait. The Tackle Shop on The Mainland has %d free worms for you today." % int(Harbour.FREE_WORMS)
	return "You're out of bait. The Tackle Shop on The Mainland sells it, and so do the peddlers out here."


## What keeps the Sea Gate shut: { line, port, sub } (the port that puts it
## right, and what the compass says under its name), or {} when it is open.
static func gate(store: CaptainStore, uid: String) -> Dictionary:
	var crew: Array = Crew.live(store)
	if crew.is_empty():
		return { "port": "crew_hall", "sub": "hire a crew",
			"line": "The fog's too thick to sail without a crew. Hire someone at the Crew Hall, then seat them at the Gunwharf." }
	for c: Dictionary in crew:
		if c.get("raid_slot") != null and float(c["raid_slot"]) == 0.0:
			return {}
	if crew.any(func(c2: Dictionary) -> bool: return c2.get("raid_slot") != null):
		return { "port": "gunwharf", "sub": "seat your crew",
			"line": "Your right hand's seat is empty, and nobody sails that fog alone. Fill it at the Gunwharf." }
	if crew.all(func(c3: Dictionary) -> bool: return Crew._reassign_error(store, uid, c3) != ""):
		return { "port": "crew_hall", "sub": "hire a crew",
			"line": "All your crew are away or in a bunk, and nobody sails that fog alone. Wait for one, or hire another at the Crew Hall." }
	return { "port": "gunwharf", "sub": "seat your crew",
		"line": "Nobody's in your raid party, and nobody sails that fog alone. Seat your crew at the Gunwharf." }


# ── A stronger ship ───────────────────────────────────────────────────────────

static func _idle(store: CaptainStore, uid: String) -> Array:
	return Crew.live(store).filter(func(c: Dictionary) -> bool: return c.get("raid_slot") == null and Crew._reassign_error(store, uid, c) == "")


## A seat in the raid party empty, and somebody ashore to fill it (never a
## second of the same fish: a party takes one of each).
static func _seat_free(store: CaptainStore, uid: String) -> bool:
	var seated: Array = Crew.live(store).filter(func(c: Dictionary) -> bool: return c.get("raid_slot") != null)
	var fish: Array = seated.map(func(c: Dictionary) -> Variant: return c.get("card_id"))
	return seated.size() < Crew.party_slots(store.me(uid)) and _idle(store, uid).any(func(c: Dictionary) -> bool: return not fish.has(c.get("card_id")))


## A mount empty, and an item aboard that could go on it.
static func _mount_free(store: CaptainStore, uid: String) -> bool:
	var p: Dictionary = store.me(uid)
	var on: Array = Armory.live_items(p).map(func(id: Variant) -> String: return str(id).split("#")[0]).filter(func(id: String) -> bool: return Armory.item(id).get("finaleSlotOnly") != true)
	if on.size() >= Armory.slots(p):
		return false
	return Js.list(p.get("raid_items")).any(func(id: Variant) -> bool:
		return not on.has(str(id)) and not Armory.item(str(id)).is_empty() and Armory.item(str(id)).get("finaleSlotOnly") != true and Armory.conflicts(str(id), on).is_empty())


## Something at the Gunwharf waits on the player: it opens on Your ship.
static func to_fit(store: CaptainStore, uid: String) -> bool:
	return _seat_free(store, uid) or _mount_free(store, uid)


static var _last_tip: String = ""


## AFTER A LOSS (Kong, 2026-12-29: "very light tips ... for beefing up your
## build"): one line, one thing this captain can do right now, the cheapest
## first. Never about the enemy. Not the same line twice running if there is
## another to give.
static func stronger(store: CaptainStore, uid: String) -> String:
	var p: Dictionary = store.me(uid)
	var purse: float = Js.num(p.get("doubloons"))
	var nav: int = Loadout.nav_level_from_xp(Js.num(p.get("expedition_xp")))
	var out: Array = []
	if _seat_free(store, uid):
		out.append("There's an empty seat in your raid party. More crew means more orders in a fight.")
	elif Crew.live(store).filter(func(c: Dictionary) -> bool: return c.get("raid_slot") != null).size() < Crew.party_slots(p) and _idle(store, uid).is_empty():
		out.append("You've got room for more crew. There's always someone looking for a ship at the Crew Hall.")
	if _mount_free(store, uid):
		out.append("You've got a raid item that isn't mounted. Fit it at the Gunwharf.")
	var kit: Dictionary = RepairKits.next_kit(p)
	if not kit.is_empty() and purse >= Js.num(kit.get("cost")) and nav >= int(Js.num(kit.get("navLevelReq"))):
		out.append("You can afford the %s. It patches your hull once a fight." % kit["name"])
	var hull: Dictionary = Hulls.next_hull(p)
	if not hull.is_empty() and purse >= Js.num(hull.get("cost")) and nav >= int(Js.num(hull.get("navLevelReq"))):
		out.append("You can afford a %s. A bigger ship takes more hits." % hull["name"])
	if Crew.live(store).any(func(c: Dictionary) -> bool: return Crew.level(Js.num(c.get("xp"))) < 100):
		out.append("Crew get stronger as they level. A bunk at the Crew Hall trains them while you fish.")
	if out.size() > 1:
		out.erase(_last_tip)
	_last_tip = "" if out.is_empty() else str(out[0])
	return _last_tip
