extends "res://tests/raid_balance_sim.gd"
## THE CO-OP TUNER (Godot port, 2026-12-29): plays raids with the captains
## players really have when the story gets them there, and fits a co-op tier to
## each raid for each size of crew. The captains are real saves read by the
## game's own Battle.seat_for: the hull their Navigation can buy, the raid's own
## gates (Navigation; crew at 60 for the Blockade and 65 for the Throne), crew of
## the rarity and level that XP gives, the story's caches and a few drops, and
## each a different class. Aim is raid_balance_sim's average player.
##
##   godot --headless --path godot/game -s tests/raid_coop_tuner.gd -- <raid> <captains> <tier> show [hp dmg]
##   ... -- <raid> <captains> <coop|coopc> <win rate wanted>
##   --gear=-1 (story caches only, crew behind) or 1 (well farmed); 0 is typical.
## Too hard is eased by less enemy HP (a shorter raid), too easy is met with more
## enemy damage (never a longer one). Paste [hp, dmg] into port rules
## battle.tiers.<tier>.raids.<raid>.

## The Navigation captains have when they take each raid on, by the web game's
## players (well past the gate later on), and the items aboard: the story's
## caches only, typical, well farmed. Hull, crew and kit follow from Navigation.
const STORY: Dictionary = {
	"corsairs_reckoning": { "nav": 5, "items": [[], [], ["corsair_cannon"]] },
	"captain_krust": { "nav": 18, "items": [["quartermasters_anchor"], ["quartermasters_anchor", "corsair_cannon"], ["quartermasters_anchor", "corsair_prime_cannon"]] },
	"cartographer": { "nav": 32, "items": [["quartermasters_anchor", "reinforced_hull"], ["quartermasters_anchor", "reinforced_hull", "corsair_cannon"], ["reinforced_hull", "captains_carapace", "corsair_prime_cannon"]] },
	"tollmasters_cut": { "nav": 38, "items": [["quartermasters_anchor", "reinforced_hull", "incendiary_cannonball"], ["quartermasters_anchor", "reinforced_hull", "incendiary_cannonball", "krusts_carapace"], ["quartermasters_anchor", "reinforced_hull", "captains_carapace", "corsair_prime_cannon"]] },
	"coffers_fleet": { "nav": 55, "items": [["quartermasters_anchor", "reinforced_hull", "incendiary_cannonball", "crows_nest_rigging"], ["quartermasters_anchor", "reinforced_hull", "krusts_carapace", "corsair_cannon"], ["last_bastion", "captains_carapace", "corsair_prime_cannon", "spets_primer"]] },
	"the_quartermaster": { "nav": 70, "items": [["quartermasters_anchor", "reinforced_hull", "crows_nest_rigging", "corsair_cannon"], ["last_bastion", "krusts_carapace", "corsair_prime_cannon", "crows_nest_rigging"], ["last_bastion", "captains_carapace", "siege_cannon", "tollmasters_primer"]] },
	"the_quartermasters_ghost": { "nav": 74, "items": [["quartermasters_anchor", "reinforced_hull", "krusts_carapace", "corsair_cannon"], ["last_bastion", "captains_carapace", "corsair_prime_cannon", "crows_nest_rigging"], ["ironclad_bulwark", "deadmans_bearing", "siege_cannon", "tollmasters_primer"]] },
	"the_blockade": { "nav": 76, "items": [["last_bastion", "krusts_carapace", "corsair_cannon", "crows_nest_rigging"], ["last_bastion", "captains_carapace", "siege_cannon", "crows_nest_rigging"], ["ironclad_bulwark", "deadmans_bearing", "marauders_cannon", "tollmasters_primer"]] },
	"the_throne": { "nav": 79, "items": [["last_bastion", "captains_carapace", "corsair_prime_cannon", "crows_nest_rigging"], ["ironclad_bulwark", "deadmans_bearing", "siege_cannon", "crows_nest_rigging"], ["aegis_of_the_deep", "deadmans_bearing", "marauders_cannon", "bloodletter"]] },
	"the_sunken_hand": { "nav": 82, "items": [["last_bastion", "captains_carapace", "corsair_prime_cannon", "crows_nest_rigging"], ["ironclad_bulwark", "deadmans_bearing", "siege_cannon", "crows_nest_rigging"], ["aegis_of_the_deep", "the_standing_wall", "leviathans_cannon", "bloodletter"]] },
}
## Whose hands sail with whom: a healer and a guard first (every boss asks),
## then what each captain likes.
const HANDS: Array = [
	["mender", "anchor", "snare", "sharpshot", "sharpshot", "navigator"],
	["anchor", "mender", "sharpshot", "snare", "navigator", "anchor"],
	["mender", "anchor", "navigator", "snare", "sharpshot", "mender"],
	["anchor", "mender", "snare", "navigator", "sharpshot", "snare"],
]
const CLASSES: Array = ["master_gunner", "ironside", "surgeon", "helmsman"]
const CHAPTER: Dictionary = { "cartographer": 1, "tollmasters_cut": 1, "coffers_fleet": 2, "the_quartermaster": 2, "the_quartermasters_ghost": 3, "the_blockade": 3, "the_throne": 3, "the_sunken_hand": 3 }
const ATTACK: Array = ["sharpshot", "navigator", "leviathan", "blitz", "requiem", "snare"]

## How well they aim: critical, hit, graze (the rest miss). An average hand and
## a practised one (--skill=1).
const AIM: Array = [[0.10, 0.50, 0.25], [0.18, 0.54, 0.18], [0.35, 0.50, 0.12]]

## Crew aboard for the raids carry about a quarter of their captain's Navigation
## XP (the web game's players, 2026-12-29: 14% to 37%, about 25% once settled in).
const CREW_SHARE: float = 0.25
## Kat's musters: no hand under this level sails on.
const MUSTER: Dictionary = { "the_blockade": 60, "the_throne": 65, "the_sunken_hand": 65 }
## Players learn the enemies' patterns and remember them (Kong, 2026-12-29): how
## often they have it on first meeting an enemy, a tenth surer each round spent
## facing it, up to nearly always.
const READS: Array = [0.4, 0.5, 0.6]
const READ_MOST: float = 0.95

var seen: Dictionary = {}
## --green: a captain who has not learned the patterns and reads one in four.
var green: bool = false
var tried: String = "now"

## The captain's Navigation, when tried away from the raid's own.
var nav_at: int = 0
## What the save above leaves out (big guns, rare finds, a steadier hand): hull
## and damage times this, set so one alone wins Normal three times in four.
## Playing alone is the yardstick; co-op is fitted against the same captain.
var edge: float = 1.0
var gear: int = 0
var skill: int = 1
var first: int = 0


func _build(rid: String, i: int) -> Dictionary:
	var at: Dictionary = STORY[rid].duplicate()
	if nav_at > 0:
		at["nav"] = nav_at
	at["hull"] = 2
	for hl: Dictionary in Hulls.ladder():
		if int(at["nav"]) >= int(hl["navLevelReq"]):
			at["hull"] = maxi(int(at["hull"]), int(hl["tier"]))
	at["crew"] = maxi(int(MUSTER.get(rid, 1)), Crew.level(float(Rules.data()["navXpTable"][int(at["nav"]) - 1]) * CREW_SHARE))
	at["rarity"] = 1 if int(at["nav"]) < 20 else (2 if int(at["nav"]) < 45 else 3)
	var who: int = (first + i) % 4
	var save: Dictionary = (Rules.data()["starter"] as Dictionary).duplicate(true)
	save["uid"] = "c%d" % i
	var p: Dictionary = save["profile"]
	p["id"] = save["uid"]
	p["username"] = save["uid"]
	p["expedition_xp"] = float(Rules.data()["navXpTable"][int(at["nav"]) - 1])
	p["ship_tier"] = at["hull"]
	p["equipped_raid_items"] = (at["items"][gear + 1] as Array).duplicate()
	p["raid_items"] = p["equipped_raid_items"].duplicate()
	var picks: Dictionary = {}
	var ch: int = int(CHAPTER.get(rid, 0))
	if ch > 0:
		picks["thread"] = CLASSES[who]
	if ch > 1:
		picks["sunken_hand"] = CLASSES[who] + "_ii_a"
	if ch > 2:
		picks["the_coffers"] = CLASSES[who] + "_iii_a"
	p["ship_classes"] = picks
	# The best repair kit that Navigation sells (well within these purses).
	for kit: Dictionary in RepairKits.all():
		if int(kit["navLevelReq"]) <= int(at["nav"]):
			p["equipped_repair_kit"] = kit["id"]
	save["crew"] = []
	var seats: int = int(Rules.data()["shipCombat"][str(at["hull"])]["crewSlots"])
	for j: int in seats:
		var rarity: int = maxi(1, int(at["rarity"]) - (j % 2) + (1 if gear > 0 else 0) - (1 if gear < 0 else 0))
		var card: Dictionary = _card(HANDS[who][j], rarity)
		var st: Dictionary = Crew.roll_stats(mini(rarity, 3), { "power": card["power"], "dodge": card["dodge"], "fortune": card["fortune"] })
		# The later hands came aboard later, unless Kat's muster holds them all.
		var lv: int = int(at["crew"]) if int(at["crew"]) >= 60 else maxi(1, int(float(at["crew"]) * (1.0 - 0.08 * j) ))
		(save["crew"] as Array).append({ "id": float(i * 10 + j + 1), "card_id": float(card["id"]), "rarity": float(rarity), "power": float(st["power"]), "dodge": float(st["dodge"]), "fortune": float(st["fortune"]),
			"effects": [], "pending_trait": null, "voyage_slot": null, "raid_slot": float(j), "xp": float(Crew.t()["xpTable"][lv - 1]), "nickname": null, "died_at": null })
	var seat: Dictionary = Battle.seat_for(CaptainStore.new(save), save["uid"], save["uid"])
	seat["max"] = float(Js.round(float(seat["max"]) * edge))
	seat["hp"] = seat["max"]
	seat["dmgMult"] = float(seat["dmgMult"]) * edge
	return seat


func _card(cls: String, rarity: int) -> Dictionary:
	var best: Dictionary = {}
	for id: Variant in range(1, 200):
		var c: Dictionary = Crew.card(float(id))
		if c.is_empty() or Js.obj(Crew.t().get("classBySlug")).get(str(c["slug"]).to_lower()) != cls:
			continue
		if best.is_empty() or absi(int(c["tier"]) - rarity) < absi(int(best["tier"]) - rarity):
			best = c
	return best


## The class order and the guns' hands, saved for the boss.
func _plan(b: Dictionary, si: int, answered: Array, healed: Array) -> Dictionary:
	var plan: Dictionary = super(b, si, answered, healed)
	var s: Dictionary = b["seats"][si]
	var boss: bool = Js.obj(b["enemy"]).get("boss", false)
	var r: float = Dice.next()
	var c0: float = AIM[skill][0]
	var c1: float = c0 + float(AIM[skill][1])
	plan["aim"] = "critical" if r < c0 else ("hit" if r < c1 else ("graze" if r < c1 + float(AIM[skill][2]) else "miss"))
	var two: Array = _next(b, int(plan["target"]))
	var nxt: String = two[0]
	# No dodge twice running: a small shot is taken when a big one is next.
	var save_it: bool = nxt == "fire" and two[1] in ["volley", "ultimate"]
	var foe: Dictionary = Battle.foes(b)[int(plan["target"])]
	var known: String = "%s%d" % [foe["id"], int(foe["phase"])]
	seen[known] = float(seen.get(known, 0.0)) + 1.0 / (b["seats"] as Array).size()
	if Dice.next() < (0.25 if green else minf(READ_MOST, float(READS[skill]) + 0.1 * float(seen[known]))):
		var lg: Dictionary = Battle.legal(b, s)
		if nxt in ["fire", "volley", "ultimate"] and lg["dodge"] and not save_it:
			plan["action"] = "dodge"
		elif nxt == "dodge" and lg["reload"]:
			plan["action"] = "reload"
		elif lg["volley"]:
			plan["action"] = "volley"
		else:
			plan["action"] = "fire" if lg["fire"] else "reload"
	# The kit, once a fight: when the hull has room for most of it, in a lull.
	if Battle.legal(b, s)["repair"] and float(s["max"]) - float(s["hp"]) >= Battle.repair_range(s).y * 0.8 and (plan["action"] == "reload" or (plan["action"] == "fire" and nxt in ["reload", "dodge"] and float(foe["hp"]) < float(foe["max"]) * 0.35)):
		plan["action"] = "repair"
	# A raid whose boss asks for hands: they are kept for him once no rest is
	# left to bring them back (a boss's check costs up to three quarters of a hull).
	var asks: bool = JSON.stringify(Battle.raid_def(str(b["raidId"]))["enemies"]).contains("responses")
	var ck: bool = not Js.obj(b["enemy"].get("check")).is_empty()
	if asks and not ck and (b.get("rested", false) or boss or Js.list(Battle.raid_def(str(b["raidId"])).get("sequence")).size() < 4):
		plan.erase("ability")
	if not asks and not plan.has("ability") and boss and Js.obj(b["enemy"].get("check")).is_empty():
		for c: Dictionary in s["crew"]:
			if ATTACK.has(c["cls"]) and Battle.ability_ok(b, s, c["id"]) == "":
				plan["ability"] = { "crew": c["id"], "target": si }
				break
	if Battle.order_ok(s) == "" and Battle.alive(b).has(s):
		var o: String = str(s["cls"]["order"])
		if o == "field_surgery":
			for i: int in (b["seats"] as Array).size():
				var x: Dictionary = b["seats"][i]
				if Battle.alive(b).has(x) and float(x["hp"]) < float(x["max"]) * 0.45:
					return { "action": "order", "ally": i, "aim": "hit", "target": plan["target"] }.merged({ "ability": plan["ability"] } if plan.has("ability") else {})
		elif boss:
			return { "action": "order", "ally": si, "aim": "hit", "target": plan["target"] }.merged({ "ability": plan["ability"] } if plan.has("ability") else {})
	return plan


## What the target does this round and the next, as one who knows its pattern
## and counts its balls reads it: short of balls for the shot, it reloads first.
func _next(b: Dictionary, t: int) -> Array:
	var keep: Dictionary = b["enemy"]
	var e: Dictionary = Battle.foes(b)[t]
	b["enemy"] = e
	var pat: Array = Battle.predict(b, 4)
	b["enemy"] = keep
	var ch: float = float(e["charges"])
	var need: Dictionary = { "fire": 1.0, "volley": float(Battle.VOLLEY_COST), "ultimate": float(e["mag"]) }
	var out: Array = []
	var i: int = 0
	for k: int in 2:
		var a: String = pat[i]
		if need.has(a) and ch < float(need[a]):
			a = "reload"
		elif a == "reload" and ch >= float(e["mag"]):
			a = "fire"
			i += 1
		else:
			i += 1
		ch = ch + 1.0 if a == "reload" else ch - float(need.get(a, 0.0))
		out.append(a)
	return out


func measure(rid: String, n: int, tier: String, runs: int, seed0: int) -> Dictionary:
	var w: int = 0
	var rs: float = 0.0
	var sk: float = 0.0
	for j: int in runs:
		first = j
		seen = {}
		var r: Dictionary = run(rid, n, tier, seed0 + j)
		w += 1 if r["won"] else 0
		rs += float(r["rounds"])
		sk += float(r["sunk"])
	return { "w": float(w) / runs, "rounds": rs / runs, "sunk": sk / runs }


func _put(tier: String, rid: String, by: Array) -> void:
	var t: Dictionary = Battle.cfg()["tiers"][tier]
	if not t.has("raids"):
		t["raids"] = {}
	t["raids"][rid] = [by, by, by]


func _fit(tier: String, rid: String, d: float) -> Array:
	var by: Array = [1.0 + d, 1.0 + d * 0.4] if d < 0.0 else [1.0, 1.0 + d]
	_put(tier, rid, by)
	return by


func _init() -> void:
	var a: PackedStringArray = []
	for x: String in OS.get_cmdline_user_args():
		if x.begins_with("--gear="):
			gear = int(x.trim_prefix("--gear="))
		elif x.begins_with("--edge="):
			edge = float(x.trim_prefix("--edge="))
		elif x.begins_with("--try="):
			# A whole table of fits, { tier: { raid: [[hp, dmg] for 2, 3, 4] } }.
			var tb: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(x.trim_prefix("--try=")))
			for tn: String in tb:
				Battle.cfg()["tiers"][tn]["raids"] = tb[tn]
			tried = "after"
		elif x == "--green":
			green = true
		elif x.begins_with("--nav="):
			nav_at = int(x.trim_prefix("--nav="))
		elif x.begins_with("--skill="):
			skill = int(x.trim_prefix("--skill="))
		else:
			a.append(x)
	var rid: String = a[0]
	if a[1] == "seat":
		Dice.install(Dice.Mulberry32.new(7))
		var s: Dictionary = _build(rid, 0)
		var rg: Dictionary = Battle.shot_range(float(s["shipMin"]), float(s["power"]))
		print("C %-26s nav %d hull %d HP %d guns %s crew %s items %s cls %s" % [rid, STORY[rid]["nav"], s["tier"], s["max"], rg, (s["crew"] as Array).size(), s["items"], s["cls"].get("cls", "")])
		quit()
		return
	if a[1] == "ready":
		var lo: float = 0.6
		var hi: float = 2.4
		for it0: int in 7:
			edge = (lo + hi) / 2.0
			if float(measure(rid, 1, "normal", 60, 1000)["w"]) >= 0.75:
				hi = edge
			else:
				lo = edge
		edge = snappedf((lo + hi) / 2.0, 0.01)
		var m1: Dictionary = measure(rid, 1, "normal", 120, 50000)
		green = true
		print("R %s %.2f nav %d alone %.2f rounds %.0f green %.2f" % [rid, edge, STORY[rid]["nav"], m1["w"], m1["rounds"], measure(rid, 1, "normal", 120, 50000)["w"]])
		quit()
		return
	var n: int = int(a[1])
	var tier: String = a[2]
	if a[3] == "show":
		if a.size() > 5:
			_put(tier, rid, [float(a[4]), float(a[5])])
		var m: Dictionary = measure(rid, n, tier, 60, 90000)
		print("S %s %s %d %s nav %d gear %d %s win %.2f rounds %.0f sunk %.1f" % [tried, rid, n, tier, nav_at if nav_at > 0 else int(STORY[rid]["nav"]), gear, "green" if green else "learned", m["w"], m["rounds"], m["sunk"]])
		quit()
		return
	var l: float = -0.7
	var h: float = 2.5
	for it: int in 6:
		var d: float = (l + h) / 2.0
		_fit(tier, rid, d)
		if float(measure(rid, n, tier, 40, 1000)["w"]) > float(a[3]):
			l = d
		else:
			h = d
	_put(tier, rid, [1.0, 1.0])
	var was: Dictionary = measure(rid, n, tier, 80, 50000)
	var by: Array = _fit(tier, rid, snappedf((l + h) / 2.0, 0.02))
	var now: Dictionary = measure(rid, n, tier, 80, 50000)
	print("F %s %d %s want %s was %.2f/%.0f now %.2f/%.0f sunk %.1f fit [%.2f, %.2f]" % [rid, n, tier, a[3], was["w"], was["rounds"], now["w"], now["rounds"], now["sunk"], by[0], by[1]])
	quit()
