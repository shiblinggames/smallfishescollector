extends SceneTree
## THE WHOLE GAME, START TO FINISH, BY THE RULES (2026-12-31, Kong's overnight
## playthrough). A brand new captain plays both campaigns in order through
## RulesApi, as a sensible player would: does Finn's jobs, sells, buys tackle
## when the coin is there, signs crew, fights every raid with the ship they
## really have, grinds when they must. The clock runs on by what each thing
## takes, so it says how long the game is and where it stalls, and it keeps the
## captain's save at every step (user://story_run/<name>/), which
## tests/story_play.gd then opens in the real game.
##
##   godot --headless --path godot/game -s tests/story_run.gd -- [--skill=0.5] [--seed=1] [--name=mid] [--hours=400]
##
## WHAT IT ASSUMES (change here): --skill is how often a hook is a PERFECT; of
## the rest, 7 in 10 are caught. A cast costs its own wait and 7 s of dial and
## card; a sale 60 s; a sail to a job 40 s; a round of a fight 11 s, a fight's
## start and end 14 s; a story stop 60 s. A raid shot is a critical, hit, graze or
## miss as raid_balance_sim's average captain.

const CAST_S: float = 7.0
const SELL_S: float = 60.0
const SAIL_S: float = 40.0
const ROUND_S: float = 11.0
const FIGHT_S: float = 14.0
const STOP_S: float = 60.0
const FLAGS: Dictionary = {
	"mender": ["heal"], "abyssal_tide": ["heal", "shield", "brace"], "snare": ["snare"], "anchor": ["brace"],
	"leviathan": ["burst", "snare"], "blitz": ["burst", "snare"], "foresight": ["brace", "shield", "snare", "heal", "burst"],
	"vengeance": ["brace", "shield"], "requiem": ["snare", "burst"],
}
const SUPPORT: Array = ["mender", "abyssal_tide", "anchor", "vengeance"]

var skill: float = 0.5
## --edge=4: hull and guns times this, to be carried through the story (snapshots,
## never timing).
var edge: float = 1.0
var who: String = "mid"
var cap_h: float = 400.0
var ms: float = 0.0
var t0: float = 0.0
var s: Session
var db: CaptainStore
var uid: String
var snaps: int = 0
var spots: Dictionary = {}
var spent: Dictionary = {}
var casts: int = 0
var rows: Array = []
var errs: Dictionary = {}
var tries: Dictionary = {}
var losses: Dictionary = {}
var fish_until: float = 0.0
var last_mark: float = 0.0
var job_since: float = 0.0
var job_id: String = ""
var broke_h: float = 0.0


func _init() -> void:
	var sd: int = 1
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--edge="):
			edge = float(a.trim_prefix("--edge="))
		if a.begins_with("--skill="):
			skill = float(a.trim_prefix("--skill="))
		elif a.begins_with("--seed="):
			sd = int(a.trim_prefix("--seed="))
		elif a.begins_with("--name="):
			who = a.trim_prefix("--name=")
		elif a.begins_with("--hours="):
			cap_h = float(a.trim_prefix("--hours="))
	seed(sd)
	Captains.dir_override = "user://story_run/%s" % who
	DirAccess.make_dir_recursive_absolute(Captains.dir_override)
	for f: String in DirAccess.get_files_at(Captains.dir_override):
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	t0 = Crew.port().get("boardOffsetMs", 0.0) + 610000.0 * SeaClock.CYCLE_MS
	Clock.install(func() -> float: return t0 + ms)
	s = Captains.make("Tester")
	db = s.store
	uid = s.uid
	Dice.install(Dice.Mulberry32.new(sd * 7919))
	_find_spots()
	snap("start")
	_play()
	report()
	Clock.install(Callable())
	quit()


# ── The clock and the book ───────────────────────────────────────────────────

func h() -> float:
	return ms / 3600000.0


func spend(secs: float, on: String) -> void:
	ms += secs * 1000.0
	spent[on] = float(spent.get(on, 0.0)) + secs / 3600.0


func p() -> Dictionary:
	return db.me(uid)


func coin() -> float:
	return Js.num(p().get("doubloons"))


func nav() -> int:
	return Loadout.nav_level_from_xp(Js.num(p().get("expedition_xp")))


## A rules call; a refusal is counted, so a silly one shows.
func act(op: String, a: Array = []) -> Variant:
	var r: Variant = RulesApi.run(db, uid, op, a)
	if r is Dictionary and (r as Dictionary).has("error"):
		var k: String = "%s: %s" % [op, r["error"]]
		errs[k] = int(errs.get(k, 0)) + 1
	return r


func mark(what: String) -> void:
	var line: String = "%7.1f h (+%5.1f)  %-44s fishing %3d  nav %2d  coin %9d  hull %d  (an hour: fishing %d, raids %d)" % [h(), h() - last_mark, what, s.level(), nav(), int(coin()), int(Js.nz(p().get("ship_tier"), 2.0)), int(rates.get("fish", 0.0)), int(rates.get("raid", 0.0))]
	rows.append([h() - last_mark, what])
	last_mark = h()
	print(line)


func snap(name: String) -> void:
	s.persist()
	var from: String = "%s/%s.json" % [Captains.dir_override, uid]
	var dir: String = Captains.dir_override + "/snaps"
	DirAccess.make_dir_recursive_absolute(dir)
	if snaps == 0:
		for f: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute("%s/%s" % [dir, f])
	DirAccess.copy_absolute(from, "%s/%03d_%s.json" % [dir, snaps, name])
	snaps += 1


func _find_spots() -> void:
	for y: int in range(300, 30000, 300):
		for x: int in range(-24000, 24001, 400):
			var w: Dictionary = Chart.water_at(Vector2(x, y))
			if not w.is_empty():
				if not spots.has(w["id"]):
					spots[w["id"]] = []
				(spots[w["id"]] as Array).append(Vector2(x, y))


# ── The day ──────────────────────────────────────────────────────────────────

func _play() -> void:
	while h() < cap_h:
		_chores()
		if Js.list(p().get("finn_quests_done")).size() >= Finn.quests().size() and _next_node().is_empty():
			mark("EVERYTHING DONE")
			snap("end")
			return
		if h() >= fish_until and _campaign():
			continue
		_fish()
	snap("stopped")
	mark("STOPPED: out of hours at job %s, stop %s" % [job_id, _next_node().get("node", {}).get("id", "?")])


## The next stop on the map that is not a challenge, whatever its state.
func _next_node() -> Dictionary:
	for v: Dictionary in Campaign.view(db, uid)["views"]:
		var n: Dictionary = v["node"]
		if v["status"] != "cleared" and n.get("sideBranch") == null and n.get("requiresClearedNode") == null:
			return v
	return {}


func _chores() -> void:
	act("claimFishingLevelRewards")
	act("levelFloors")
	if Harbour.worms_ready(p()):
		act("claimWorms")
	var o: Dictionary = act("ordersState")
	for i: int in 3:
		if o["claimed"][i] != true and float(o["progress"][i]) >= float(o["orders"][i]["target"]):
			act("claimOrder", [i])
	if act("ordersState")["sweepable"]:
		act("sweepOrders")
	for t: Variant in Js.obj(p().get("crates")).keys() if p().get("crates") is Dictionary else []:
		if Js.num(p()["crates"][t]) > 0.0:
			act("openCrate", [t])
	for z: String in ["shallows", "open_waters", "deep", "abyss"]:
		if p().get(Fishing.ZONE_REWARD_COL[z]) != true and p().has(Fishing.ZONE_REWARD_COL[z]):
			RulesApi.run(db, uid, "claimZoneReward", [z])
	if p().get("has_completed_practice_raid") == true:
		_bounties()
		_crew()
		_train()
		_voyage()
	_shop()


func _bounties() -> void:
	var b: Dictionary = act("bountyState")
	for x: Variant in Js.list(b.get("bounties")) + Js.list(b.get("board")):
		if x is Dictionary and (x as Dictionary).get("done") == true and (x as Dictionary).get("claimed") != true:
			act("claimBounty", [x["id"]])


func _shop() -> void:
	var lv: int = s.level()
	# The Crew Hall when it is a small part of the next ship: better hands every day.
	var h0: Dictionary = Crew.next_hall(p().get("crew_hall_tier"))
	var n0: Dictionary = Hulls.next_hull(p())
	if not h0.is_empty() and p().get("has_completed_practice_raid") == true and nav() >= int(h0["minNav"]) and coin() > float(h0["cost"]) + 500.0 and (n0.is_empty() or float(h0["cost"]) <= float(n0["cost"]) * 0.6):
		act("upgradeCrewHall")
		mark("hall %d" % int(h0["tier"]))
	# The ship first: it is what the north waits on.
	var nx: Dictionary = Hulls.next_hull(p())
	var saving: float = 0.0
	if not nx.is_empty() and nav() >= int(nx["navLevelReq"]):
		if coin() >= float(nx["cost"]) + 200.0:
			act("buyShip")
			mark("bought the %s" % nx["name"])
			snap("ship_%s" % str(nx["name"]).to_lower())
		else:
			saving = float(nx["cost"])
	var free: float = coin() - saving
	for g: Array in [["reel_tier", "reels", "buyReel"], ["hook_tier", "hooks", "buyHook"]]:
		var tiers: Array = Rules.data()[g[1]]
		var n: int = int(Js.num(p().get(g[0]))) + 1
		if n < tiers.size() and lv >= int(tiers[n]["levelReq"]) and coin() - saving > float(tiers[n]["cost"]) * 1.2 + 150.0:
			act(g[2])
	var ht: int = int(Js.num(p().get("fish_hold_tier"))) + 1
	var holds: Array = Rules.data()["fishHoldTiers"]
	if ht < holds.size() and Rules.gate_block("hold", str(ht), Js.num(p().get("fishing_xp"))) == "" and coin() - saving > float(holds[ht]["cost"]) * 2.0:
		act("upgradeFishHold")
	var best: Dictionary = {}
	for r: Dictionary in Rules.data()["rods"]:
		if float(r["cost"]) <= 0.0 or r.get("earnedOnly") == true or r.get("traderOnly") == true:
			continue
		var shop: Dictionary = Rules.data()["rodShop"][Js.key(float(r["tier"]))]
		if lv < int(shop["levelReq"]) or (shop["captainRod"] and not Rules.premium_active(p())):
			continue
		if coin() - saving > float(r["cost"]) * 1.4 and float(r["cost"]) > float(best.get("cost", 0.0)):
			best = r
	if not best.is_empty() and float(best["cost"]) > float(Js.nz(Rules.rod(Js.num(p().get("rod_tier"))).get("cost"), 0.0)):
		var got: Variant = act("purchaseRod", [best["tier"]])
		if not (got as Dictionary).has("error"):
			act("equipRod", [best["tier"]])
	var kit: Dictionary = RepairKits.next_kit(p())
	if not kit.is_empty() and p().get("has_completed_practice_raid") == true and nav() >= int(kit["navLevelReq"]) and coin() - saving > float(kit["cost"]) * 1.3:
		act("buyRepairKit")
	var hall: Dictionary = Crew.next_hall(p().get("crew_hall_tier"))
	if not hall.is_empty() and p().get("has_completed_practice_raid") == true and nav() >= int(hall["minNav"]) and coin() - saving > float(hall["cost"]) * 1.5:
		act("upgradeCrewHall")
	if free < 0.0:
		return
	var nd: Dictionary = _next_node()
	if not nd.is_empty() and nd["node"].get("id") != "sixth_berth" and Campaign.cleared_set(db, uid, p()).has("the_blockade") and p().get("has_sixth_berth") != true and coin() > 1200000.0:
		act("buySixthBerth")


func _worth(c: Dictionary) -> float:
	var st: Dictionary = Crew.leveled_stats(c)
	return float(st["power"]) + float(st["dodge"]) + 0.4 * float(st["fortune"]) + Crew.level(Js.num(c.get("xp"))) * 0.8


func _cls(c: Dictionary) -> String:
	return str(Js.nz(Js.obj(Crew.t().get("classBySlug")).get(str(Crew.card(float(c["card_id"])).get("slug", "")).to_lower()), ""))


func _crew() -> void:
	var st: Dictionary = act("getCrewState")
	for n: String in ["captains_proclamation", "harbor_bill"]:
		while Js.num(Js.obj(p().get("crew_notices")).get(n)) >= 1.0:
			_sign(act("getCrewState"))
			act("postNotice", [n])
	_sign(st)
	var slots: int = Crew.party_slots(p())
	var all: Array = Crew.live(db).filter(func(c: Dictionary) -> bool: return c.get("voyage_slot") == null and Bunks.hold_error(db, p(), float(c["id"])) == "")
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _worth(a) > _worth(b))
	var pick: Array = []
	var fish: Array = []
	# One who heals or shields first, then a class each, then whoever is strongest.
	for pass_n: int in 3:
		for c: Dictionary in all:
			if pick.size() >= slots or pick.has(c) or fish.has(c["card_id"]):
				continue
			var k: String = _cls(c)
			if (pass_n == 0 and (not SUPPORT.has(k) or not pick.is_empty())) or (pass_n == 1 and pick.any(func(x: Dictionary) -> bool: return _cls(x) == k)):
				continue
			pick.append(c)
			fish.append(c["card_id"])
	for i: int in pick.size():
		if pick[i].get("raid_slot") == null or int(pick[i]["raid_slot"]) != i:
			act("assignToRaid", [pick[i]["id"], float(i)])


func _sign(st: Dictionary) -> void:
	for r: Dictionary in Js.list(st.get("board")):
		if r.get("recruited") == true or Js.list(db.save.get("recruits")).all(func(x: Dictionary) -> bool: return x["id"] != r["id"] or x["recruited"] == true):
			continue
		var cap: int = Crew.capacity(Crew.nav_level(p()), p().get("crew_hall_tier"))
		var hands: Array = Crew.live(db)
		if hands.size() >= cap:
			var low: Array = hands.filter(func(c: Dictionary) -> bool: return c.get("raid_slot") == null and c.get("voyage_slot") == null and Bunks.hold_error(db, p(), float(c["id"])) == "")
			low.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _worth(a) < _worth(b))
			if low.is_empty() or float(low[0]["rarity"]) >= float(r["rarity"]):
				continue
			act("dismissCrew", [low[0]["id"]])
		act("recruitCrew", [r["id"]])


## The next best train in the bunks: up, out again at the stint's end.
func _train() -> void:
	for r: Dictionary in Js.list(db.save.get("bunks")).duplicate():
		if Bunks.stint_done(r["since"], ms, Js.num(r.get("cap_hours"))):
			RulesApi.run(db, uid, "collectBunk", [r["crew_id"]])
	var held: Array = Js.list(db.save.get("bunks"))
	for slot: Variant in Bunks.slots_of(db, p()):
		if Bunks.is_leviathan(float(slot)) or held.any(func(r: Dictionary) -> bool: return int(Js.num(r.get("slot"))) == int(slot)):
			continue
		var can: Array = Crew.live(db).filter(func(c: Dictionary) -> bool: return c.get("raid_slot") == null and c.get("voyage_slot") == null and Bunks.can_bunk(Js.num(c.get("xp")), float(slot)) and Bunks.hold_error(db, p(), float(c["id"])) == "")
		can.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["rarity"]) > float(b["rarity"]))
		if can.size() > 1:
			RulesApi.run(db, uid, "bunkCrew", [can[0]["id"], float(slot)])


## Whoever is not in the raid party sails, on the hardest route they are fit for.
func _voyage() -> void:
	var out: Dictionary = Voyages.out(db)
	if not out.is_empty():
		if not Voyages.back(out):
			return
		act("revealVoyage", [out["id"]])
	var idle: Array = Crew.live(db).filter(func(c: Dictionary) -> bool: return c.get("raid_slot") == null and Bunks.hold_error(db, p(), float(c["id"])) == "")
	idle.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _worth(a) > _worth(b))
	var fish: Array = []
	var n: int = 0
	for c: Dictionary in idle:
		if n >= Voyages.crew_cap(p()) or fish.has(c["card_id"]):
			continue
		fish.append(c["card_id"])
		act("assignToVoyage", [c["id"], float(n)])
		n += 1
	if n == 0:
		return
	var power: float = float(Voyages.totals(Voyages.party(db, uid).map(func(c: Dictionary) -> Dictionary: return Voyages.hand(c)))["power"])
	for k: String in ["shroud", "triangle", "deep", "open", "coastal"]:
		if power >= float(Voyages.payout(k)["difficulty"]) * 0.8 or k == "coastal":
			var r: Variant = RulesApi.run(db, uid, "sendVoyage", [k])
			if not (r as Dictionary).has("error"):
				spend(20.0, "menus")
				return


# ── Fishing ──────────────────────────────────────────────────────────────────

func _best_water() -> String:
	var out: String = "shallows"
	for z: String in ["open_waters", "deep", "abyss", "ancient_deep"]:
		if s.level() < int(Rules.data()["zones"]["minLevel"][z]) or Finn.water_lock(z, s.level(), Js.list(p().get("finn_quests_done")), p().get("waters_kept")) != "":
			continue
		if z == "ancient_deep" and not db.has_cleared(uid, "the_quartermaster"):
			continue
		out = z
	return out


## Finn's next word: a job handed in, or a new one taken.
func _finn() -> Dictionary:
	var f: Dictionary = act("finnState")
	if f["questReady"]:
		spend(SAIL_S, "sailing")
		act("turnInFinnQuest")
		mark("Finn's job %s: %s" % [f["quest"]["id"], f["quest"]["label"]])
		f = act("finnState")
		if f["quest"] != null:
			snap("job_%s" % f["quest"]["id"])
	if f["quest"] == null and not Finn.next_quest(Js.list(p().get("finn_quests_done")), s.level()).is_empty():
		spend(SAIL_S, "sailing")
		act("speakToFinn", [f["encounters"]])
		f = act("finnState")
		if f["quest"] != null:
			snap("job_%s" % f["quest"]["id"])
	if f["quest"] != null and str(f["quest"]["id"]) != job_id:
		job_id = str(f["quest"]["id"])
		job_since = h()
	return Finn.quest_by_id(f["quest"]["id"]) if f["quest"] != null else {}


## Where and when the job can be done: a wait costs its hours (fishing goes on
## elsewhere meanwhile, so only the soonest hour is looked for).
func _spot_for(q: Dictionary, zone: String) -> Variant:
	var list: Array = spots[zone]
	if q.get("type") == "catch_great":
		return GreatFish.spot(GreatFish.def(q["great"]))
	if q.get("type") == "catch_condition":
		for i: int in 40:
			var at: Vector2 = list[randi() % list.size()]
			if FishBias.conditions(at, Clock.now_ms()).has(q["cond"]):
				return at
		return null
	if q.get("type") == "catch_hotspot":
		for hs: Dictionary in Hotspots.at_time(Clock.now_ms()):
			if hs.get("kind") == q["spot"] and Chart.water_at(Vector2(float(hs["x"]), float(hs["y"]))).get("id") == zone:
				return Vector2(float(hs["x"]), float(hs["y"]))
		return null
	return list[randi() % list.size()]


func _bait() -> String:
	var want: String = "worm"
	for b: Dictionary in Rules.data()["baits"]:
		if float(b["shopCost"]) > 0.0 and Rules.gate_block("bait", b["type"], Js.num(p().get("fishing_xp"))) == "" and coin() > float(b["shopCost"]) * 300.0:
			want = b["type"]
	if Js.num(s.save["bait"].get(want)) < 1.0:
		var cost: float = 10.0
		for b2: Dictionary in Rules.data()["baits"]:
			if b2["type"] == want:
				cost = float(b2["shopCost"])
		var n: float = minf(100.0, floor(coin() / cost))
		if n >= 1.0:
			act("buyBait", [want, n])
			spend(SELL_S * 0.5, "selling")
	if Js.num(s.save["bait"].get(want)) >= 1.0:
		return want
	for k: Variant in s.save["bait"]:
		if Js.num(s.save["bait"][k]) >= 1.0:
			return str(k)
	return ""


## About twenty minutes of it.
func _fish() -> void:
	var until: float = ms + 20.0 * 60000.0
	var had: Array = [ms, _earned("fish")]
	_fish_on(until)
	_rate("fish", had)


## Doubloons an hour, fishing and raiding, by what the last goes brought in.
var rates: Dictionary = {}
var _got: Dictionary = {}


func _earned(_k: String) -> float:
	# (The ledger keeps only its last few hundred lines: the new ones are added up.)
	var rows_now: Array = Js.list(db.save.get("ledger"))
	for i: int in range(rows_now.size() - 1, -1, -1):
		if is_same(rows_now[i], _last_row):
			break
		_income += maxf(0.0, Js.num((rows_now[i] as Dictionary).get("amount")))
	if not rows_now.is_empty():
		_last_row = rows_now[-1]
	return _income


var _income: float = 0.0
var _last_row: Variant = null


func _rate(k: String, had: Array) -> void:
	var hrs: float = (ms - float(had[0])) / 3600000.0
	if hrs > 0.05:
		var now: float = maxf(0.0, _earned(k) - float(had[1])) / hrs
		rates[k] = lerpf(float(rates.get(k, now)), now, 0.3)


func _fish_on(until: float) -> void:
	var q: Dictionary = _finn()
	var zone: String = str(q.get("zone", "")) if q.get("zone") != null else ""
	if zone == "" or not spots.has(zone) or (zone == "ancient_deep" and not db.has_cleared(uid, "the_quartermaster")):
		q = {}
		zone = _best_water()
	var at: Variant = _spot_for(q, zone)
	if at == null:
		zone = _best_water()
		at = _spot_for({}, zone)
	spend(SAIL_S, "sailing")
	while ms < until:
		if db.hold_count(uid) >= float(HomeWorks.hold(db, p())):
			act("sellEntireHold")
			spend(SELL_S, "selling")
			_shop()
		var bait: String = _bait()
		if bait == "":
			# Out of bait and coin: sell what is aboard, or wait for the morning's worms.
			if db.hold_count(uid) > 0.0:
				act("sellEntireHold")
				spend(SELL_S, "selling")
				continue
			var w: float = maxf(60.0, Harbour.worms_in() / 1000.0)
			broke_h += w / 3600.0
			spend(w, "BROKE, waiting for worms")
			act("claimWorms")
			continue
		var shot: Dictionary = act("castLine", [bait, zone, { "x": (at as Vector2).x, "y": (at as Vector2).y }])
		if shot.has("error"):
			spend(5.0, "fishing")
			return
		casts += 1
		spend(float(shot.get("waitMs", 8000.0)) / 1000.0 + CAST_S, "fishing")
		if shot.get("crate") == true or float(Js.nz(shot.get("fishId"), 0.0)) == FishingRules.CRATE_FISH_ID:
			act("stowCrate", ["catch"])
			continue
		var stages: int = 1
		if shot.get("great") != null:
			stages = (GreatFish.def(shot["great"])["stages"] as Array).size()
			spend(5.0 * stages, "fishing")
		var res: String = ""
		for k: int in stages:
			var r: float = randf()
			res = "perfect" if r < skill else ("catch" if randf() < 0.7 else ("penalty" if randf() < 0.15 else "miss"))
			if res in ["miss", "penalty"]:
				break
		var out: Dictionary = act("reelIn", [float(Js.nz(shot.get("fishId"), 0.0)), res, bait])
		if out.get("shinyId") != null:
			act("sellGoldenTrophy", [out["shinyId"]])
		if casts % 6 == 0 or shot.get("great") != null:
			var f: Dictionary = act("finnState")
			if f["questReady"]:
				return
		if casts % 25 == 0:
			_chores()
	if db.hold_count(uid) > 0.0:
		act("sellEntireHold")
		spend(SELL_S, "selling")


# ── The expedition ───────────────────────────────────────────────────────────

## One stop. False when there is nothing to do up north for now.
func _campaign() -> bool:
	var v: Dictionary = _next_node()
	if v.is_empty():
		return false
	var n: Dictionary = v["node"]
	var id: String = str(n["id"])
	if v["status"] == "locked":
		var need: Variant = n.get("requiresNavLevel")
		if need != null and nav() < int(need):
			return _grind("nav %d for %s" % [int(need), id])
		fish_until = h() + 2.0
		return false
	if tries.get(id, 0) == 0:
		snap("node_%s" % id)
		tries[id] = 1
	var r: Variant = null
	match str(n["type"]):
		"story", "berth":
			r = act("claimScoutDebt", [id]) if n.get("payoff") is Dictionary else act("markStoryNodeRead", [id])
		"milestone":
			r = act("claimMilestoneNode", [id])
		"shop":
			var own: Array = Js.list(p().get("raid_items"))
			var it: Array = Js.list(n["choice"]["items"]).duplicate()
			it.sort_custom(func(x: String, _y: String) -> bool: return x == "reinforced_hull")
			r = act("claimQuartermasterChoice", [id, it[0] if not own.has(it[0]) else it[1]])
		"puzzle":
			spend(150.0, "story")
			r = act("solvePuzzleNode", [id])
		"event":
			r = act("pickRaidEventChoice", [id, n["event"]["choices"][0]["id"]])
			if (r as Dictionary).has("error"):
				r = act("pickRaidEventChoice", [id, n["event"]["choices"][-1]["id"]])
		"dice":
			r = act("rollDiceNode", [id, n["dice"]["options"][0]["id"]])
			if (r as Dictionary).has("error"):
				r = act("rollDiceNode", [id, n["dice"]["options"][-1]["id"]])
		"dps_check":
			r = act("resolveDpsCheck", [id, "fire"])
			if r.get("outcome") == "failed":
				r = act("resolveDpsCheck", [id, "pay"])
		"class_pick":
			var off: Array = CaptainClass.offered(p().get("ship_classes"))
			r = act("pickShipClass", [id, off[0]])
		"muster":
			r = act("standForMuster", [id])
			if (r as Dictionary).has("error"):
				_grind("Kat's muster (%s)" % str(r["error"]).left(90))
				return true
		"spoils":
			r = act("chooseSpoil", ["nav"])
		"raid", "skirmish":
			return _raid_stop(id, str(n["raidId"]))
		_:
			print("  NO WAY TO PLAY a stop of type %s (%s)" % [n["type"], id])
			fish_until = h() + 9999.0
			return false
	if r is Dictionary and (r as Dictionary).has("error"):
		tries[id] = int(tries[id]) + 1
		fish_until = h() + 1.0
		if int(tries[id]) == 40:
			print("  STUCK at %s: %s" % [id, r["error"]])
		return false
	spend(STOP_S, "story")
	mark("%s (%s)" % [str(n["label"]), n["type"]])
	return true


func _raid_stop(id: String, raid: String) -> bool:
	var odds: float = _odds(raid, 16)
	if odds < 0.35:
		return _grind("a stronger ship for %s (%d%%)" % [id, int(odds * 100.0)])
	var won: bool = _sail(raid)
	if won:
		mark("%s beaten (%d losses, odds %d%%)" % [str(Campaign.node(id)["label"]), int(losses.get(raid, 0)), int(odds * 100.0)])
		if id == "skirmish" or Campaign.node(id)["type"] == "raid":
			snap("after_%s" % id)
	else:
		losses[raid] = int(losses.get(raid, 0)) + 1
	return true


var _why: String = ""
var _since: float = 0.0


## Raid what is already beaten, for Navigation, crew levels, coin and gear;
## every third time go fishing instead for a while.
func _grind(why: String) -> bool:
	var key: String = why.get_slice("(", 0)
	if key != _why:
		if _why != "" and h() - _since > 1.0:
			print("            waited %.1f h for %s" % [h() - _since, _why])
		_why = key
		_since = h()
	var best: String = ""
	var rate: float = 0.0
	for r: Variant in db.cleared_raid_ids(uid):
		var id: String = str(r)
		if id.contains("@") or id == "the_sunken_hand":
			continue
		var raid: Dictionary = Battle.raid_def(id)
		var xp: float = RaidRun.completion_bonus(raid) * 5.0
		var w: float = _odds(id, 6)
		if w >= 0.5 and xp * w / ((raid["sequence"] as Array).size() + 1.0) > rate:
			rate = xp * w / ((raid["sequence"] as Array).size() + 1.0)
			best = id
	# Short only of coin for the next hull: whichever pays better, the lines or the guns.
	var nx: Dictionary = Hulls.next_hull(p())
	if not nx.is_empty() and nav() >= int(nx["navLevelReq"]) and coin() < float(nx["cost"]) and float(rates.get("fish", 0.0)) > float(rates.get("raid", 0.0)) and randf() < 0.9:
		fish_until = h() + 1.0
		return false
	if best == "":
		# Only the skirmish so far: it can be sailed again.
		best = "reef_skirmish" if p().get("has_completed_practice_raid") == true else ""
	if best == "":
		fish_until = h() + 1.0
		return false
	_sail(best)
	_chores()
	if randf() < 0.34:
		fish_until = h() + 1.0
	return true


## What to mount: tried one by one against the raid ahead, as a player who
## swaps until it goes better. Tried again when there is something new to mount.
var _fits: Dictionary = {}
var _best: Array = []
## Odds worked out lately: { raid: [hour, what she sailed with, odds] }.
var _lately: Dictionary = {}


func _equip(raid: String = "") -> void:
	var own: Array = []
	for id: Variant in Js.list(p().get("raid_items")):
		if not own.has(id):
			own.append(id)
	if own.is_empty():
		return
	var key: String = "%s %d %d" % [raid, own.size(), Armory.slots(p())]
	if raid != "":
		_best = _fits.get(key, [])
	if raid != "" and not _fits.has(key):
		_best = []
		for slot: int in Armory.slots(p()):
			var top: float = _score(raid, _best)
			var add: String = ""
			for id: Variant in own:
				if _best.has(id) or not Armory.conflicts(str(id), _best).is_empty():
					continue
				var sc: float = _score(raid, _best + [id])
				if sc > top:
					top = sc
					add = str(id)
			if add == "":
				break
			_best.append(add)
		_fits[key] = _best
	act("saveEquippedRaidItems", [_best])


## How far it gets on average: whole fights, and the hull left at the end.
func _score(raid: String, items: Array) -> float:
	act("saveEquippedRaidItems", [items])
	var sum: float = 0.0
	for i: int in 6:
		var b: Dictionary = _fight(raid)
		var me: Dictionary = b["seats"][0]
		# The hull taken off the one it stopped at counts, and so does being
		# quick: whole fights alone made most items look worth nothing.
		sum += float(b["fight"]) - float(b["rounds_played"]) / 100.0
		sum += 3.0 + float(me["hp"]) / float(me["max"]) if b["state"] == "done" else 1.0 - float(b["enemy"]["hp"]) / float(b["enemy"]["max"])
	return sum


func _odds(raid: String, n: int) -> float:
	var with: String = "%d %d %d" % [nav(), int(Js.nz(p().get("ship_tier"), 2.0)), Js.list(p().get("raid_items")).size()]
	var was: Array = _lately.get(raid, [])
	if not was.is_empty() and was[1] == with and h() - float(was[0]) < 3.0:
		return was[2]
	_equip(raid)
	var w: int = 0
	var keep: Dictionary = p().duplicate(true)
	for i: int in n:
		if _fight(raid)["state"] == "done":
			w += 1
	if keep.hash() != p().hash():
		print("  A FIGHT CHANGED THE SAVE: %s" % raid)
	_lately[raid] = [h(), with, float(w) / n]
	return float(w) / n


func _sail(raid: String) -> bool:
	var had: Array = [ms, _earned("raid")]
	spend(SAIL_S, "sailing")
	_equip(raid)
	var b: Dictionary = _fight(raid)
	spend(float(b["rounds_played"]) * ROUND_S + (float(b["fight"]) + 1.0) * FIGHT_S, "raiding")
	var def: Dictionary = Battle.raid_def(raid)
	for e: Array in b["paid"]:
		RaidRun.award_kill(db, uid, def, e[0], e[1])
	if b["state"] != "done":
		return false
	RaidRun.open_crate(db, uid, def, float(b["seats"][0]["fortune"]))
	RaidRun.record_clear(db, uid, raid, 600000.0)
	act("finnState")
	_rate("raid", had)
	return true


func _fight(raid: String) -> Dictionary:
	var seat: Dictionary = Battle.seat_for(db, uid)
	if edge != 1.0:
		seat["max"] = float(seat["max"]) * edge
		seat["hp"] = seat["max"]
		seat["dmgMult"] = float(seat["dmgMult"]) * edge
	var b: Dictionary = Battle.begin(raid, [seat], "normal")
	b["paid"] = []
	var n: int = 0
	while b["state"] != "lost" and b["state"] != "done" and n < ROUNDS_MAX:
		var before: int = int(b["fight"])
		var foe: String = str(b["enemy"]["id"])
		Battle.resolve(b, [_plan(b)])
		if b.has("flares"):
			Battle.flares_land(b, [{ "missed": float(Dice.next() < 0.5), "feints": 0.0 }])
		n += 1
		if b["state"] in ["won", "done"]:
			(b["paid"] as Array).append([foe, Battle.fight_at(Battle.raid_def(raid), before)["boss"]])
		if b["state"] == "won":
			for due: Dictionary in [Battle.tide_due(b), Battle.reprieve_due(b)]:
				if not due.is_empty():
					Battle.tide_pick(b, 0, due, str(due["choices"][0]["id"]))
			Battle.next_fight(b)
	b["rounds_played"] = n
	if n >= ROUNDS_MAX:
		dragged[raid] = int(dragged.get(raid, 0)) + 1
	return b


## Longer than anyone would sit through: counted as not won.
const ROUNDS_MAX: int = 250
var dragged: Dictionary = {}


const Hand = preload("res://tests/story_hand.gd")
var _hand: Hand = null


func _plan(b: Dictionary) -> Dictionary:
	if _hand == null:
		_hand = Hand.new()
		_hand.skill = 0 if skill < 0.4 else (2 if skill > 0.7 else 1)
	return _hand.plan(b, 0, [], [])


# ── The page ─────────────────────────────────────────────────────────────────

func report() -> void:
	print("\nTOTAL %.1f h, %d casts, broke for %.1f h; snapshots %d" % [h(), casts, broke_h, snaps])
	var ks: Array = spent.keys()
	ks.sort_custom(func(a: String, b: String) -> bool: return float(spent[a]) > float(spent[b]))
	print("  hours: " + ", ".join(PackedStringArray(ks.map(func(k: String) -> String: return "%s %.1f" % [k, float(spent[k])]))))
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	print("  the longest gaps between anything happening:")
	for r: Array in rows.slice(0, 12):
		print("    %5.1f h before %s" % [r[0], r[1]])
	print("  doubloons an hour at the end: %s" % str(rates))
	print("  given up for dragging on: ", dragged)
	print("  losses: %s" % str(losses))
	print("  refusals:")
	for k: String in errs:
		print("    %5d  %s" % [errs[k], k])
