class_name GreatFish
extends RefCounted
## THE GREAT FISH (Kong, 2026-12-29: "a special fighting fish at the end of
## each of fishing chapters I to IV"). Each is the last job of its chapter:
## one known fish that keeps to one patch of its water while Finn's job for it
## is open. A line put in there always finds it (no luck in it), and it fights
## in stages on the dial (port_rules greatFish: stages, each a dial trick or
## several joined by "+"). Miss and it slips off; cast again. Landed, it goes
## back in the water: never in the hold, the Log, a size record or a golden,
## only a catch's own XP. Finn's job counts it (Finn.on_catch, "great:id").


static func all() -> Dictionary:
	return Js.obj(Rules.data().get("greatFish"))


static func def(id: Variant) -> Dictionary:
	var d: Dictionary = Js.obj(all().get(str(id)))
	return d.merged({ "id": str(id) }) if not d.is_empty() else {}


## The one Finn is waiting on, with its id, or {}: his open job, not yet done.
static func asked(profile: Dictionary) -> Dictionary:
	var open: Variant = profile.get("finn_quest")
	if Rules.web_only or not open is Dictionary:
		return {}
	var q: Dictionary = Finn.quest_by_id((open as Dictionary).get("id"))
	if q.get("type") != "catch_great":
		return {}
	var have: float = Js.num(Js.obj(profile.get("finn_tally")).get(Finn.tally_key(q))) - Js.num((open as Dictionary).get("tally0"))
	if have >= float(q["target"]):
		return {}
	var d: Dictionary = def(q["great"])
	return d.merged({ "id": q["great"] }) if not d.is_empty() else {}


static func spot(d: Dictionary) -> Vector2:
	return Vector2(float(d["x"]), float(d["y"]))


## The one under a line put in here, or {}.
static func under(profile: Dictionary, habitat: String, at: Variant) -> Dictionary:
	if not at is Dictionary:
		return {}
	var d: Dictionary = asked(profile)
	if d.is_empty() or d["zone"] != habitat:
		return {}
	return d if spot(d).distance_to(Vector2(Js.num((at as Dictionary).get("x")), Js.num((at as Dictionary).get("y")))) <= float(d["r"]) else {}


## The cast's roll, made this fish's bite.
static func hook(roll: Dictionary, d: Dictionary, bait_type: String) -> Dictionary:
	var shot: Dictionary = { "fishId": float(d["speciesId"]), "catchDifficulty": float(d["difficulty"]), "biteRarity": 5.0, "waitMs": float(d["waitMs"]), "great": d["id"] }
	var token: Dictionary = { "fishId": shot["fishId"], "habitat": d["zone"], "baitType": bait_type, "jackpotMult": 1.0, "doubleCatch": false, "castAt": (roll["token"] as Dictionary)["castAt"], "shot": shot }
	return { "crate": false, "shot": shot, "token": token }


## Landed: the XP and the streak of any catch, and nothing kept.
static func land(db: CaptainStore, uid: String, id: String, profile: Dictionary, fish: Dictionary, result: String, bait_type: String, rod: Dictionary, eye: Dictionary, renown_xp_mult: float) -> Dictionary:
	var d: Dictionary = def(id)
	var him: Dictionary = fish.duplicate()
	him["name"] = d["name"]
	# (Worth nothing, so never a golden; no room asked for, so none is kept.)
	him["sell_value"] = 0.0
	var p: Dictionary = profile.duplicate()
	p["force_shiny_next_perfect"] = false
	p["force_shiny_always"] = false
	var l: Dictionary = FishingRules.land_fish({
		"profile": p, "fish": him, "result": result, "baitType": bait_type, "rod": rod, "eye": eye, "renownXpMult": renown_xp_mult,
		"doubleCatch": false, "jackpotMult": 1.0, "lockedCatchQty": 1.0, "holdCount": 0.0, "holdCapacity": 0.0,
	})
	db.update_profile(uid, l["updates"])
	for b: Variant in l["badges"]:
		db.grant_badge(uid, b)
	for c: Variant in Rules.fishing_colors_to_grant(int((l["levels"] as Dictionary)["to"]), Js.list(profile.get("unlocked_character_colors"))):
		db.add_to_list(uid, "unlocked_character_colors", c)
	if l["baitSaved"]:
		db.add_bait(uid, bait_type, 1.0)
	return {
		"caught": true, "great": id, "fish": him, "baitSaved": l["baitSaved"], "isNewSpecies": false, "isPB": false, "previousBest": null, "isShiny": false,
		"xpGained": l["xpGained"], "newXP": l["newXP"], "xpCatch": l["xpCatch"], "xpStreak": l["xpStreak"], "streakBonusXP": l["streakBonusXP"],
		"perfectStreak": l["perfectStreak"], "dailyProgress": [], "sizeIn": 0.0, "sigilBonus": 0.0, "wormhole": false, "catchQty": 0.0,
	}
