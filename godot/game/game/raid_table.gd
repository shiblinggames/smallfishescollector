class_name RaidTable
extends "res://game/crew_table.gd"
## A CHARTER'S RAID TOGETHER (Kong, 2026-10-03: co-op raids; the settled shape
## in docs/systems/steam-port.md: the founder's game runs the fight, a shared
## planning phase, the boss's target hidden, joining only at a raid's start).
##
## Run on the founder's game like the Den's tables (a raid action is
## `raidTable`, caught by Charter.run); after every change the raid is sent to
## everyone aboard (changed), and every screen plays the same events.
##
##   THE READY CHECK (Kong, 2026-10-03: "like going into a group dungeon in
##   like Warcraft"): a captain calls a raid from its hull at anchor and the
##   entry screen opens (game/ready_screen.gd); everyone aboard hears it. Only
##   a captain whose map has reached that raid, and whose ship is at it
##   (within NEAR of its dock), may join, up to four. Each captain's card
##   (avatar, ship, hull, crew, the tiers beaten) is made here and sent with the
##   state. The caller picks the TIER (Normal; Co-op and Co-op Challenge need
##   two or more, Challenge once every captain has cleared the raid on Co-op;
##   a change of tier asks everyone again), every other captain says Ready,
##   and the caller sails. No clock: it waits for the crew.
##   A ROUND: each captain in the fight plans (an action, its aim judged on
##   their own bar, maybe a crew order, maybe aimed at a crewmate) and says
##   ready. NO CLOCK (Kong: the turn does not move until every captain has
##   committed): the founder's game resolves it (Battle.resolve) when all are
##   in. A tide waits the same way. A captain whose game drops leaves the
##   line (drop). A flee goes in as a plan.
##   PLAYING: every screen plays the round; each says when it is done (or
##   PLAY seconds pass) before the raid moves on, so nobody is left behind.
##   BETWEEN: a flare barrage, played by each captain on their own sky; a
##   tide, each captain choosing their own; the next fight.
##   PAY: every kill pays each captain still in the fight into their own save
##   (a captain sunk or fled is out of it); the boss's crate is each one's own,
##   and the clear is recorded for each.
##
## The plumbing it shares with GauntletTable (the wire, the invites, the AFK
## clock, welcome and drop) is in game/crew_table.gd, which it extends.

const GauntletDraft = preload("res://game/gauntlet_draft.gd")

## No clock on a plan (battle_stage reads PLAN only as a fallback).
const PLAN: float = 30.0
const FLARES: float = 25.0
## How near the raid's dock a ship must be to call or join it.
const NEAR: float = 1400.0

## Who in this game is listening (the battle stage, the muster call).
static var live: RaidTable = null


func _ready() -> void:
	name = "RaidTable"
	live = self


func _exit_tree() -> void:
	if live == self:
		live = null


## The Charter is left (CrewNet): the raid is gone with it (the feats too).
func reset() -> void:
	super()
	_feats = {}


# ── The founder's side ─────────────────────────────────────────────────────────

## One raid action from a captain: [action, payload].
func handle(key: String, s: Session, args: Array) -> Dictionary:
	var action: String = str(args[0]) if args.size() > 0 else ""
	var payload: Variant = args[1] if args.size() > 1 else null
	match action:
		"call":
			return _call(key, s, Js.obj(payload))
		"join":
			return _join(key, s, Js.obj(payload))
		"leave":
			return _leave(key)
		"go":
			return _go_counted(key)
		"ready":
			return _ready_up(key, payload == true)
		"tier":
			if _r["phase"] != "muster" or _r.get("by") != key:
				return { "error": "Only the captain who called it picks the tier." }
			if not ["normal", "coop", "coopc"].has(str(payload)):
				return { "error": "There is no such tier." }
			if str(Js.obj(_r.get("tiers")).get(str(payload), "")) != "":
				return { "error": str(_r["tiers"][str(payload)]) }
			_r["tier"] = str(payload)
			_count_off("The tier changed.")
			# A new tier: everyone is asked again.
			for m: Dictionary in _r["members"]:
				m["ready"] = false
			_push()
			return { "ok": true }
		"invite":
			return _invite(key, str(payload))
		"answer":
			return _answer(key, payload == true)
		"plan":
			return _plan(key, Js.obj(payload))
		"played":
			return _played(key, int(Js.num(payload)))
		"flares":
			return _flare_result(key, Js.obj(payload))
		"tide":
			return _tide_pick(key, str(payload))
		"drum":
			return _drum(key)
		"nudge":
			return _nudge(key)
		"out":
			return _out(key)
		"reading":
			return _reading(key, payload == true)
		"scene_open":
			return _scene_open(int(Js.num(payload)))
		"scene_press":
			return _scene_press(key, int(Js.num(payload)))
		"scene_skip":
			return _scene_skip(key)
		"seen":
			return _seen(key)
	return { "error": "There is no such order." }


## A captain's screen is reading the boss's words (the story over the water
## before its fight): the others see "Ben is reading", not "choosing" (the
## walkthrough, 2026-10-11). Only a flag for the screens; nothing waits on it.
func _reading(key: String, yes: bool) -> Dictionary:
	if ["idle", "muster", "done"].has(str(_r.get("phase", "idle"))) or _seat_of(key) < 0:
		return { "ok": true }
	if not _r.has("reading"):
		_r["reading"] = {}
	if yes:
		_r["reading"][key] = true
	elif not _r["reading"].has(key):
		return { "ok": true }
	else:
		_r["reading"].erase(key)
	_push()
	return { "ok": true }


## THE BOSS'S WORDS, READ TOGETHER (Kong, 2026-10-16: "do all parties watch
## the same scene together?" and the recommendation taken): one shared line
## for the whole line of captains. A line moves on once every captain in the
## fight has pressed, or SCENE_WAIT seconds after the first press, so nobody
## holds the crew; Esc is a vote to skip, and it skips once everyone votes.
## state.scene: { fight, n (the line shown), of (lines), ready {}, skip {},
## wait (seconds left after a first press, -1 none) }.
const SCENE_WAIT: float = 8.0


func _scene_open(of: int) -> Dictionary:
	var f: int = int(Js.num(Js.obj(_r.get("b")).get("fight")))
	var sc: Dictionary = Js.obj(_r.get("scene"))
	if not sc.is_empty() and int(Js.num(sc.get("fight"))) == f:
		return { "ok": true }
	_r["scene"] = { "fight": f, "n": 0, "of": of, "ready": {}, "skip": {}, "wait": -1.0 }
	_push()
	return { "ok": true }


## The captains a shared line waits on: in the fight and not dropped away.
func _scene_crew() -> Array:
	var away: Dictionary = Js.obj(_r.get("dropped"))
	var out: Array = []
	for s: Dictionary in Js.list(Js.obj(_r.get("b")).get("seats")):
		if not away.has(s.get("key")) and not s.get("fled", false):
			out.append(str(s.get("key")))
	return out


func _scene_press(key: String, n: int) -> Dictionary:
	var sc: Dictionary = Js.obj(_r.get("scene"))
	if sc.is_empty() or n != int(sc["n"]) or int(sc["n"]) >= int(sc["of"]):
		return { "ok": true }
	sc["ready"][key] = true
	if float(sc["wait"]) < 0.0:
		sc["wait"] = SCENE_WAIT
	if _scene_crew().all(func(k: String) -> bool: return sc["ready"].has(k)):
		_scene_next()
	_push()
	return { "ok": true }


func _scene_skip(key: String) -> Dictionary:
	var sc: Dictionary = Js.obj(_r.get("scene"))
	if sc.is_empty():
		return { "ok": true }
	sc["skip"][key] = true
	if _scene_crew().all(func(k: String) -> bool: return sc["skip"].has(k)):
		sc["n"] = sc["of"]
		sc["wait"] = -1.0
	_push()
	return { "ok": true }


func _scene_next() -> void:
	var sc: Dictionary = _r["scene"]
	sc["n"] = int(sc["n"]) + 1
	sc["ready"] = {}
	sc["wait"] = -1.0


func _process(delta: float) -> void:
	super(delta)
	if not hosting():
		return
	var sc: Dictionary = Js.obj(_r.get("scene"))
	if sc.is_empty() or float(sc.get("wait", -1.0)) < 0.0:
		return
	sc["wait"] = float(sc["wait"]) - delta
	if float(sc["wait"]) <= 0.0:
		_scene_next()
		_push()


## May this captain take on that raid? Their own map must have reached it.
static func eligible(s: Session, node_id: String) -> bool:
	if node_id == Practice.NODE:
		return Practice.open(s.store)
	var st: Dictionary = Campaign.statuses(Campaign.view(s.store, s.uid))
	return st.get(node_id, "locked") != "locked"


## The line is only practising: nothing is paid, kept or lost.
func _practice() -> bool:
	return str(_r.get("nodeId", "")) == Practice.NODE


func _call(key: String, s: Session, p: Dictionary) -> Dictionary:
	if _r["phase"] not in ["idle", "done"]:
		return { "error": "The crew are already at a raid." }
	var node_id: String = str(p.get("nodeId", ""))
	var raid_id: String = str(p.get("raidId", ""))
	if Battle.raid_def(raid_id).is_empty() or not eligible(s, node_id):
		return { "error": "Your map hasn't reached that raid." }
	if node_id == Practice.NODE and not Practice.raids(s.store).has(raid_id):
		return { "error": "Beat that boss first." }
	if not near(node_id, p):
		return { "error": "Sail to the raid to call the crew to it." }
	_r = { "phase": "muster", "seq": int(_r["seq"]) + 1, "left": -1.0, "raidId": raid_id, "nodeId": node_id, "by": key, "tier": "normal",
		"members": [{ "key": key, "name": s.captain_name(), "ready": true, "card": card_of(s, raid_id) }], "ev": [], "plans": {}, "acks": {}, "flareRes": {}, "tidePicks": {}, "gone": {}, "result": "", "invites": {} }
	_push()
	return { "ok": true }


## Is a ship (its position in the payload) at this raid?
static func near(node_id: String, p: Dictionary) -> bool:
	if not p.has("x"):
		return false
	var at: Vector2 = Vector2(Js.num(p["x"]), Js.num(p["y"]))
	return at.distance_to(dock_of(node_id)) <= NEAR


## Where a raid is fought from: its hull's dock on the campaign's water (or,
## for a raid with no hull there, the open water out of the Sea Gate).
static func dock_of(node_id: String) -> Vector2:
	if node_id == Practice.NODE:
		return BattleStage.practice_dock()
	for e: Dictionary in Js.list(Campaign.water().get("encounters")):
		if e["node"] == node_id:
			return Vector2(float(e["at"]["x"]), float(e["at"]["y"])) + CampaignWater.DOCK_OFF
	return North.SEA_GATE + Vector2(-300, -1300)


func _join(key: String, s: Session, p: Dictionary) -> Dictionary:
	if _r["phase"] != "muster":
		return { "error": "That raid has already sailed." }
	if _r.has("count"):
		return { "error": "The line is counting down to sail. Catch the next one." }
	var mem: Array = _r["members"]
	if mem.any(func(m: Dictionary) -> bool: return m["key"] == key):
		return { "ok": true }
	if mem.size() >= MAX_SEATS:
		return { "error": "The line is full." }
	if not eligible(s, str(_r["nodeId"])):
		return { "error": "Your map hasn't reached that raid yet." }
	var base: String = str(_r["raidId"]).trim_suffix("_challenge")
	if not _practice() and base != str(_r["raidId"]) and s.store.clear_count(s.uid, base) <= 0:
		return { "error": "Beat the raid itself before its Challenge." }
	if not near(str(_r["nodeId"]), p):
		return { "error": "Sail home to join in." if _practice() else "Sail to the raid to join it." }
	mem.append({ "key": key, "name": s.captain_name(), "ready": false, "card": card_of(s, str(_r["raidId"])) })
	if _r.has("invites"):
		_r["invites"].erase(key)
	_push()
	return { "ok": true }


## May the caller sail now? Only the caller, on an open tier, with every
## other captain ready.
func _go_why(key: String) -> String:
	if _r["phase"] != "muster" or _r.get("by") != key:
		return "Only the captain who called it can sail."
	if str(Js.obj(_r.get("tiers")).get(_r["tier"], "")) != "":
		return str(_r["tiers"][_r["tier"]])
	for m: Dictionary in _r["members"]:
		if m["key"] != key and not m.get("ready", false):
			return "Not everyone is ready."
	return ""


func _launch() -> String:
	_start()
	return ""


## The muster is over: every ship joins the line, the first fight begins.
func _start() -> void:
	var seats: Array = []
	for m: Dictionary in _r["members"]:
		var s: Session = _session(m["key"])
		if s == null:
			continue
		var at: Dictionary = { "friends": (_r["members"] as Array).size() > 1 }
		var seat: Dictionary = Battle.seat_for(s.store, s.uid, str(m["name"]), at)
		seat["key"] = m["key"]
		if _practice():
			seat["kitSpare"] = false
		else:
			HomeBoosts.aboard(s.store, s.uid, at)
		if seat.get("kitSpare", false):
			HomeWorks.use_spare_kit(s.store, s.uid)
		seats.append(seat)
	_r["b"] = Battle.begin(str(_r["raidId"]), seats, str(_r.get("tier", "normal")))
	_began_ms = Time.get_ticks_msec()
	_feats = {}
	if _practice():
		Battle.to_boss(_r["b"])
		_r.erase("spoils")
	else:
		_spoils_open()
	_step("plan", [{ "t": "begin" }])


func _everyone_played() -> bool:
	for m: Dictionary in _r["members"]:
		if not _r["acks"].has(m["key"]) and not Js.obj(_r.get("gone")).has(m["key"]):
			return false
	return true


## After a round has played on every screen: what comes next.
func _advance() -> void:
	var b: Dictionary = _r["b"]
	var after: String = str(_r.get("after", "plan"))
	match after:
		"plan":
			if b.has("flares") and b["state"] == "plan":
				_r["phase"] = "flares"
				_r["left"] = FLARES
				_r["flareRes"] = {}
				_push()
				return
			_open_plan()
		"won":
			if _practice():
				_next_fight()
				return
			# A tide, or the Throne's reprieve, then the next fight (or the end).
			var tide: Dictionary = Battle.tide_due(b)
			if tide.is_empty():
				tide = Battle.reprieve_due(b)
			if not tide.is_empty():
				_r["phase"] = "tide"
				_r["tide"] = tide
				_r["tidePicks"] = {}
				_r["left"] = -1.0
				_push()
				return
			_next_fight()
		"tided":
			_next_fight()
		_:
			_r["phase"] = "done"
			_push()


func _open_plan() -> void:
	_r["phase"] = "plan"
	_r["plans"] = {}
	_r["left"] = -1.0
	_push()


func _next_fight() -> void:
	var b: Dictionary = _r["b"]
	if _practice():
		_r["result"] = "won"
		_step("end", [])
		return
	var nx: Dictionary = Battle.next_fight(b)
	if nx["done"]:
		var ev: Array = _crates()
		_r["result"] = "won"
		_spoils_end("won")
		# The crew's bounty order: a co-op clear (2 on Co-op Challenge), a line.
		var rank: float = 2.0 if str(_r.get("tier", "")) == "coopc" else (1.0 if str(_r.get("tier", "")) == "coop" else 0.0)
		if rank > 0.0:
			_crew_moment("coop_raid", rank)
		_crew_moment("coop_line", float((_r["members"] as Array).size()))
		_step("end", ev)
		return
	_step("plan", [{ "t": "nextFight", "rest": nx.get("rest", false), "boss": nx.get("boss", false) }])


## Resolve the round on the founder's game (flees first), and pay any kill.
func _resolve() -> void:
	var b: Dictionary = _r["b"]
	var ev: Array = []
	var plans: Array = []
	for i: int in (b["seats"] as Array).size():
		var s: Dictionary = b["seats"][i]
		var p: Dictionary = Js.obj(_r["plans"].get(s["key"]))
		if p.is_empty():
			var lg: Dictionary = Battle.legal(b, s)
			p = { "action": "reload" if lg["reload"] else "dodge" }
		if str(p.get("action", "")) == "flee" and Battle.alive(b).has(s):
			ev += Battle.flee(b, i)
			p = { "action": "reload" }
		plans.append(p)
	if b["state"] == "plan":
		var rev: Array = Battle.resolve(b, plans)
		# Each captain's biggest hit counts toward their raid-damage bounties.
		for i: int in (b["seats"] as Array).size():
			var ss: Session = _session(str(b["seats"][i].get("key", "")))
			if ss != null and not _practice():
				Bounties.note_raid_hits(ss.store, ss.uid, rev, i)
				_feat(str(b["seats"][i].get("key", "")), rev, i, int(b["fight"]))
		for x: Dictionary in rev:
			if str(x.get("t", "")) == "crossfire" and not _practice():
				_crew_moment("crossfire", 1.0)
		GauntletDraft.reactions_found(self, rev)
		ev += rev
	match str(b["state"]):
		"won":
			ev += _pay_kill()
			_step("won", ev)
		"lost", "fled":
			_r["result"] = str(b["state"])
			if b["state"] == "lost":
				_lives_lost()
			_spoils_end(str(b["state"]))
			_step("end", ev)
		_:
			_step("plan", ev)


## A lost raid in a hardcore Charter: a life for every ship that went down.
func _lives_lost() -> void:
	if charter == null or _practice():
		return
	var title: String = str(Battle.raid_def(str(_r["raidId"])).get("raidTitle", "a raid"))
	for s: Dictionary in _r["b"]["seats"]:
		if s.get("sunk", false):
			charter.spend_life(str(s.get("key", "")), "Sunk at %s" % title)


## Each captain's feats over the raid (core/raid_feats.gd), by seat key.
var _feats: Dictionary = {}


func _feat(key: String, ev: Array, seat: int, fight: int) -> void:
	if not _feats.has(key):
		_feats[key] = RaidFeats.fresh()
	RaidFeats.feed(_feats[key], ev, seat, fight)


## A kill pays each captain still in the fight.
func _pay_kill() -> Array:
	if _practice():
		return []
	var b: Dictionary = _r["b"]
	var raid: Dictionary = Battle.raid_def(str(_r["raidId"]))
	var boss: bool = Battle.fight_at(raid, int(b["fight"]))["boss"]
	for k: Variant in _feats:
		RaidFeats.fight_won(_feats[k], boss)
	var tc: Dictionary = Battle.tier_cfg(b)
	var out: Array = []
	for s: Dictionary in Battle.alive(b):
		var ss: Session = _session(s["key"])
		if ss == null:
			continue
		# Through the Charter's book: the purse is the crew's, so the pay is
		# lent in, earned, taken back and noted under the captain's name.
		charter._lend(ss)
		var xp: float = 0.0
		var coin: float = 0.0
		for f: Dictionary in Battle.foes(b):
			var esc: bool = f.get("escort", false)
			var paid: Dictionary = RaidRun.award_kill(ss.store, ss.uid, raid, str(f["id"]), boss and not esc, tc, float(Js.nz(tc.get("escortPay"), 1.0)) if esc else 1.0)
			xp += float(paid["xp"])
			coin += float(paid["doubloons"])
		charter._take(ss)
		if coin > 0.0:
			charter._note(ss.captain_name(), coin, "%s: %s sunk" % [raid.get("raidTitle", "Raid"), b["foes"][0]["name"] if b.has("foes") else b["enemy"]["name"]])
		out.append({ "t": "pay", "key": s["key"], "xp": xp, "doubloons": coin })
		_spoils_add(str(s["key"]), coin, xp)
	_settle_saves()
	return out


## The raid is done: each captain still in it opens their own crate, and the
## clear is theirs.
func _crates() -> Array:
	var b: Dictionary = _r["b"]
	var raid: Dictionary = Battle.raid_def(str(_r["raidId"]))
	var out: Array = []
	var ms: float = float(Time.get_ticks_msec() - _began_ms)
	for s: Dictionary in Battle.alive(b):
		var ss: Session = _session(s["key"])
		if ss == null:
			continue
		charter._lend(ss)
		var tc2: Dictionary = Battle.tier_cfg(b)
		var r: Dictionary = RaidRun.open_crate(ss.store, ss.uid, raid, float(s["fortune"]), tc2)
		var first: bool = RaidRun.record_tier_clear(ss.store, ss.uid, str(_r["raidId"]), str(b.get("tier", "normal")), tc2, ms)
		var finds: Array = HomeBoosts.boss_spoils(ss.store, ss.uid, str(_r["raidId"]), str(b.get("tier", "normal")))
		RaidFeats.grant(ss.store, ss.uid, str(_r["raidId"]), Js.obj(_feats.get(s["key"])) if _feats.has(s["key"]) else RaidFeats.fresh())
		charter._take(ss)
		out.append({ "t": "tierClear", "key": s["key"], "tier": str(b.get("tier", "normal")), "first": first })
		_spoils_add(str(s["key"]), Js.num(r.get("coin")), 0.0, Js.list(r.get("items")), { "tier": str(b.get("tier", "normal")), "first": first })
		_spoils_iron(str(s["key"]), Js.num(r.get("iron")))
		(Js.obj(Js.obj(Js.obj(_r.get("spoils")).get("seats")).get(str(s["key"]), { "items": [] }))["items"] as Array).append_array(finds)
		charter.found_wanted(ss, Js.list(r.get("items")).map(func(x: Dictionary) -> String: return str(x["id"])))
		if Js.num(r.get("coin")) > 0.0:
			charter._note(ss.captain_name(), float(r["coin"]), "%s: the crate" % raid.get("raidTitle", "Raid"))
		out.append({ "t": "crate", "key": s["key"], "coin": r.get("coin", 0.0), "items": (Js.list(r.get("items"))).map(func(x: Dictionary) -> String: return str(x.get("label", x["id"]))) })
	_settle_saves()
	return out


func _flare_result(key: String, res: Dictionary) -> Dictionary:
	if _r["phase"] != "flares":
		return { "ok": true }
	_r["flareRes"][key] = res
	if _all_in("flareRes"):
		_land_flares()
	return { "ok": true }


func _all_in(field: String) -> bool:
	for s: Dictionary in Battle.alive(_r["b"]):
		if not _r[field].has(s["key"]):
			return false
	return true


func _land_flares() -> void:
	var b: Dictionary = _r["b"]
	var res: Array = []
	for s: Dictionary in b["seats"]:
		# A captain who never played their sky let every flare through.
		res.append(Js.obj(_r["flareRes"].get(s["key"], { "missed": float(Js.obj(b.get("flares")).get("count", 0)), "feints": 0.0 })))
	var ev: Array = Battle.flares_land(b, res)
	for i: int in (b["seats"] as Array).size():
		_feat(str(b["seats"][i].get("key", "")), ev, i, int(b["fight"]))
	if b["state"] == "lost":
		_r["result"] = "lost"
		_lives_lost()
		_spoils_end("lost")
	_step("end" if b["state"] == "lost" else "plan", ev)


func _tide_pick(key: String, choice: String) -> Dictionary:
	if _r["phase"] != "tide":
		return { "ok": true }
	var si: int = _seat_of(key)
	if si < 0 or _r["tidePicks"].has(key):
		return { "ok": true }
	var r: Dictionary = Battle.tide_pick(_r["b"], si, _r["tide"], choice)
	_r["tidePicks"][key] = r
	_push()
	if _all_in("tidePicks"):
		_step("tided", [{ "t": "tided", "picks": _r["tidePicks"] }])
	return { "ok": true }


## Only these two run on a clock: a plan and a tide wait for the crew (the
## AFK nudge moves those on).
func _timed_out() -> void:
	match str(_r["phase"]):
		"playing":
			_advance()
		"flares":
			_land_flares()
		"muster":
			_count_done()


## The muster's tiers go out with it (a shut tier falls back to Normal).
func _muster_extras() -> void:
	_r["tiers"] = tiers_open(Js.list(_r.get("members")))
	if str(_r["tiers"].get(_r.get("tier", "normal"), "")) != "":
		_r["tier"] = "normal"


func _under_way() -> String:
	return "The fight is on."


func _settle_saves() -> void:
	if charter == null:
		return
	charter._spread("")
	charter.write()


func _invite_refusal(s: Session) -> String:
	if not eligible(s, str(_r["nodeId"])):
		return "Their map hasn't reached this raid."
	var base: String = str(_r["raidId"]).trim_suffix("_challenge")
	if not _practice() and base != str(_r["raidId"]) and s.store.clear_count(s.uid, base) <= 0:
		return "They haven't beaten the raid itself yet."
	return ""


func _nudge(key: String) -> Dictionary:
	var si: int = _seat_of(key)
	if si < 0 or not Battle.alive(_r["b"]).has(_r["b"]["seats"][si]):
		return { "error": "You are out of this fight." }
	if not _waited():
		return { "error": "Give them a moment more." }
	# Who it skips, told on their own screens (_went_on).
	var field: String = { "plan": "plans", "flares": "flareRes", "tide": "tidePicks" }.get(str(_r["phase"]), "")
	if field != "":
		var idle: Array = []
		for s0: Dictionary in Battle.alive(_r["b"]):
			if not Js.obj(_r.get(field)).has(s0["key"]):
				idle.append(str(s0["key"]))
		_went_on(key, idle, str(_r["phase"]))
	match str(_r["phase"]):
		"plan":
			_resolve()
		"flares":
			_land_flares()
		"tide":
			for s: Dictionary in Battle.alive(_r["b"]):
				if str(_r["phase"]) == "tide" and not _r["tidePicks"].has(s["key"]):
					var ch: Array = Js.list(_r["tide"].get("choices"))
					_tide_pick(s["key"], str(ch[ch.size() - 1]["id"]) if not ch.is_empty() else "")
	return { "ok": true }


## A captain's game has dropped out of the line (drop, in the base: as one who
## got away, paid nothing more): nothing waits on them.
func _after_drop(_key: String) -> void:
	if _r.has("reading"):
		(_r["reading"] as Dictionary).erase(_key)
	var b: Dictionary = _r["b"]
	if Battle.alive(b).is_empty():
		b["state"] = "fled"
		_r["result"] = "fled"
		_spoils_end("fled")
		_r["phase"] = "done"
		_push()
		return
	match str(_r["phase"]):
		"plan":
			if _all_planned():
				_resolve()
		"playing":
			if _everyone_played():
				_advance()
		"flares":
			if _all_in("flareRes"):
				_land_flares()
		"tide":
			if _all_in("tidePicks"):
				_step("tided", [{ "t": "tided", "picks": _r["tidePicks"] }])


# ── THE SHARED SPOILS SHEET (ENDING TOGETHER, Kong, 2026-10-11) ───────────────
## At the end of a co-op raid, won or lost, every captain sees one sheet with a
## column per captain (game/crew_spoils.gd). Its numbers are kept HERE, on the
## founder's game, as the raid pays them, and go out in the state (`spoils`),
## so every screen shows the same sheet:
##   { kind: "raid", raid, tier, of (fights), result ("" until it ends; won,
##     lost, fled), at (the fight it ended on), seats: { key: { name, face,
##     coin, xp, items [{ id, name, rarity, image }], seal { tier, first },
##     out ("", fled, sank, away), outAt (the fight it happened at) } },
##     order [keys, the line's order] }

func _spoils_open() -> void:
	var raid: Dictionary = Battle.raid_def(str(_r["raidId"]))
	var seats: Dictionary = {}
	var order: Array = []
	for s: Dictionary in _r["b"]["seats"]:
		var k: String = str(s.get("key", ""))
		order.append(k)
		seats[k] = { "name": str(s.get("name", _name_of(k))), "face": Js.obj(s.get("face")), "coin": 0.0, "xp": 0.0, "items": [], "seal": {}, "out": "", "outAt": 0.0 }
	_r["spoils"] = { "kind": "raid", "raid": str(raid.get("raidTitle", "The raid")), "tier": str(_r.get("tier", "normal")),
		"of": float(Battle.fight_at(raid, 0)["of"]), "result": "", "at": 0.0, "seats": seats, "order": order }
	_r["seen"] = {}


## Pay into a captain's column: coin, XP, a crate's items (as the sheet
## draws them: name, rarity, art), the tier's seal.
func _spoils_add(key: String, coin: float, xp: float, items: Array = [], seal: Dictionary = {}) -> void:
	var sp: Dictionary = Js.obj(_r.get("spoils"))
	var c: Dictionary = Js.obj(Js.obj(sp.get("seats")).get(key))
	if c.is_empty():
		return
	c["coin"] = Js.num(c.get("coin")) + coin
	c["xp"] = Js.num(c.get("xp")) + xp
	for it: Variant in items:
		(c["items"] as Array).append(spoils_item(Js.obj(it)))
	if not seal.is_empty():
		c["seal"] = seal


## Iron for the crew's house, out of the crate.
func _spoils_iron(key: String, n: float) -> void:
	var c: Dictionary = Js.obj(Js.obj(Js.obj(_r.get("spoils")).get("seats")).get(key))
	if n <= 0.0 or c.is_empty():
		return
	for it: Dictionary in c["items"]:
		if it.get("id") == "iron":
			it["n"] = Js.num(it.get("n")) + n
			it["name"] = "%d iron" % int(it["n"])
			return
	(c["items"] as Array).append({ "id": "iron", "name": "%d iron" % int(n), "rarity": "", "image": "goods_iron.png", "n": n })


## A crate's loot row as the sheet shows it (game/crew_table.gd).
static func spoils_item(row: Dictionary) -> Dictionary:
	return spoils_row(str(row.get("id", "")), str(row.get("label", row.get("name", row.get("id", "")))), str(row.get("rarity", "")), row.get("image"), str(row.get("shipSkinId", "")) if row.get("shipSkinId") != null else "")


func _spoils_end(result: String) -> void:
	var sp: Dictionary = Js.obj(_r.get("spoils"))
	if sp.is_empty():
		return
	sp["result"] = result
	sp["at"] = float(int(Js.num(Js.obj(_r.get("b")).get("fight"))) + 1)
	_spoils_mark()


## Who is out of the line, and since which fight: read off the seats before
## every push (a sinking, a flight, a lost line; a captain back on the line is
## in again).
func _spoils_mark() -> void:
	var sp: Dictionary = Js.obj(_r.get("spoils"))
	if sp.is_empty() or not (_r.get("b") is Dictionary):
		return
	var dropped: Dictionary = Js.obj(_r.get("dropped"))
	var fight: float = float(int(Js.num(_r["b"].get("fight"))) + 1)
	for s: Dictionary in _r["b"]["seats"]:
		var c: Dictionary = Js.obj(Js.obj(sp["seats"]).get(str(s.get("key", ""))))
		if c.is_empty():
			continue
		var now: String = "away" if dropped.has(s.get("key")) else ("sank" if s.get("sunk", false) else ("fled" if s.get("fled", false) else ""))
		if now != str(c.get("out", "")):
			c["out"] = now
			c["outAt"] = fight if now != "" else 0.0


func _before_push() -> void:
	super()
	_spoils_mark()


## Why each tier is shut for this line ("" when open).
static func tiers_open(members: Array) -> Dictionary:
	var n: int = members.size()
	var coop: String = "" if n >= 2 else "Needs two or more captains."
	var coopc: String = coop
	if coopc == "" and not members.all(func(m: Dictionary) -> bool: return Js.obj(m.get("card")).get("coopClear", false) == true):
		coopc = "Each captain needs a Co-op clear."
	return { "normal": "", "coop": coop, "coopc": coopc }


## What the entry screen shows of a captain: their face, their ship, its hull
## and Navigation, the hands seated for raids, the tiers of this raid they have beaten, and whether
## they have cleared this raid on Co-op (for the Challenge).
static func card_of(s: Session, raid_id: String) -> Dictionary:
	var p: Dictionary = s.profile()
	var seat: Dictionary = Battle.seat_for(s.store, s.uid, s.captain_name())
	var crew: Array = []
	for c: Dictionary in Js.list(seat.get("crew")):
		var cd: Dictionary = Js.obj(Js.obj(Crew.t().get("classes")).get(c["cls"]))
		crew.append({ "name": c["name"], "filename": c.get("filename", ""), "color": cd.get("color", "#cccccc"), "cls": cd.get("name", "") })
	return {
		"face": seat.get("face"), "shipTier": seat.get("tier"), "shipSkin": seat.get("shipSkin"),
		"hull": seat.get("max"), "nav": Loadout.nav_level_from_xp(Js.num(p.get("expedition_xp"))), "fortune": seat.get("fortune"),
		"crew": crew, "clears": RaidRun.tier_clears(s.store, s.uid, raid_id),
		"coopClear": s.store.clear_count(s.uid, raid_id + "@coop") > 0,
		"ownedSkins": Rules.looks_owned(p),
	}
