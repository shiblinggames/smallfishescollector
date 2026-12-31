class_name Practice
extends RefCounted
## THE PRACTICE YARD, RULES (Kong, 2026-12-31; perk "practice", the great hall;
## the goal: "you need to learn the pattern to win the harder fights"). The boss
## of any raid beaten already, alone, as often as anyone likes. It is the real
## fight (Battle.begin, boss only) with nothing riding on it: no pay, no crate, no
## clear, no feat, no bounty, no crew XP, no life in a hardcore Charter, and the
## day's spare kit stays unused.

## The place a crew's practice is called from (RaidTable's nodeId): home.
const NODE: String = "practice"


static func open(db: CaptainStore) -> bool:
	return HomeWorks.has(db, "practice")


## The raids whose boss can be fought here, in the story's order, each followed
## by its Challenge. In a crew, anyone's win counts for the raid itself.
static func raids(db: CaptainStore) -> Array:
	var mine: Array = Js.list(db.save.get("clears")) + Js.list(HomeWorks.view(db).get("cleared"))
	var out: Array = []
	for raid: String in Rules.data()["raids"].keys() if Rules.data()["raids"] is Dictionary else (Rules.data()["raids"] as Array).map(func(r: Dictionary) -> String: return str(r["raidId"])):
		if raid.ends_with("_challenge"):
			continue
		for id: String in [raid, raid + "_challenge"]:
			var d: Dictionary = Battle.raid_def(id)
			if not d.is_empty() and d.get("skirmish", false) != true and mine.has(id):
				out.append(id)
	return out


static func boss(raid_id: String) -> Dictionary:
	var d: Dictionary = Battle.raid_def(raid_id)
	return Js.obj(Js.obj(d.get("enemies")).get(d.get("bossId")))
