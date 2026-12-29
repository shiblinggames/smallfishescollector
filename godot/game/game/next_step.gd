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
			"line": "You need a crew to go through the Sea Gate. Hire someone at the Crew Hall, then seat them at the Gunwharf." }
	for c: Dictionary in crew:
		if c.get("raid_slot") != null and float(c["raid_slot"]) == 0.0:
			return {}
	if crew.any(func(c2: Dictionary) -> bool: return c2.get("raid_slot") != null):
		return { "port": "gunwharf", "sub": "seat your crew",
			"line": "Your right hand's seat is empty, so the Sea Gate stays shut. Fill it at the Gunwharf." }
	if crew.all(func(c3: Dictionary) -> bool: return Crew._reassign_error(store, uid, c3) != ""):
		return { "port": "crew_hall", "sub": "hire a crew",
			"line": "All your crew are away or in a bunk, so the Sea Gate stays shut. Wait for one, or hire another at the Crew Hall." }
	return { "port": "gunwharf", "sub": "seat your crew",
		"line": "Nobody's in your raid party, so the Sea Gate stays shut. Seat your crew at the Gunwharf." }
