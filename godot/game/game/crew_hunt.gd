class_name CrewHunt
extends Node
## THE CREW'S GREAT FISH (Kong, 2026-12-29: "a separate thing, like a challenge
## mode ... a 'world boss' in an mmo", where captains "depend on each other to
## hit perfects"). The Landlord keeps to one patch of the Open Waters for every
## Charter, always there. Two captains or more sail in, one calls it, the rest
## join, and all of them fight the one fish at once, each on their own dial.
## Run on the founder's game (a child of CrewNet, like CrewFishing).
##
##   ONE STRENGTH, in three parts, as long as the crew is big.
##   PERFECTS PASSED ALONG: a perfect right after a CREWMATE'S perfect grows
##     the chain, and the chain is how hard every perfect hits. One captain
##     alone never grows it; anyone's miss or snag breaks it.
##   THE DARK: from the second part it puts out one captain's dial at a time.
##     Only a crewmate's perfect lights it again.
##   ALL TOGETHER: each part ends on every captain landing a perfect within
##     PULL_S. One short, and the fish takes some of the part back.
##   It gets away when the clock runs out or the crew falls under two. That
##   costs the bait. Landed it pays every captain in it the same: Fishing XP
##   by the deepest water they fish, and doubloons; the crew's best time kept.

signal changed(st: Dictionary)

const LEAST: int = 2
const MUSTER_S: float = 25.0
const CLOCK_S: float = 360.0
const PARTS: int = 3
## A part's strength for each captain in it.
const STRONG: float = 30.0
const HIT: Dictionary = { "perfect": 3.0, "catch": 1.0 }
const CHAIN_STEP: float = 0.25
const CHAIN_MAX: int = 6
const PULL_S: float = 16.0
const TAKEN_BACK: float = 0.3
const DARK_EVERY: Array = [0.0, 11.0, 8.0]
const XP_CATCHES: float = 12.0
const COIN: float = 1500.0

var charter: Charter = null
## The fight on the founder's game, {} when none.
var _f: Dictionary = {}
var _muster_end: int = 0
var _clock_end: int = 0
var _pull_end: int = 0
var _dark_at: int = 0
var _began: int = 0
## As this game last heard it, and when (msec).
var st: Dictionary = {}
var got_ms: int = 0


static func def() -> Dictionary:
	return Js.obj(Rules.data().get("crewFish"))


static func spot() -> Vector2:
	return Vector2(float(def()["x"]), float(def()["y"]))


static func near(at: Vector2, slack: float = 1.0) -> bool:
	return at.distance_to(spot()) <= float(def()["r"]) * slack


func _net() -> CrewNet:
	return get_parent() as CrewNet


func hosting() -> bool:
	return charter != null and is_multiplayer_authority()


func reset() -> void:
	charter = null
	_f = {}
	st = {}
	changed.emit(st)


## (ahead: a test's clock run on.)
var ahead: int = 0


func now() -> int:
	return Time.get_ticks_msec() + ahead


func _send(method: String, args: Array) -> void:
	if multiplayer.multiplayer_peer != null and not multiplayer.get_peers().is_empty():
		callv("rpc", [method] + args)
	else:
		callv(method, args)


# ── The founder's side ────────────────────────────────────────────────────────

## From Charter.run "crewHunt": ["call" or "join", the bait on the hook], ["leave"].
func handle(key: String, args: Array) -> Dictionary:
	var verb: String = str(args[0]) if args.size() > 0 else ""
	if verb == "leave":
		drop(key)
		return { "ok": true }
	if verb != "call" and verb != "join":
		return { "error": "That isn't an order for this fish." }
	var s: Session = charter.session_for(key)
	var bait: String = str(args[1]) if args.size() > 1 else ""
	var lock: String = Finn.water_lock(str(def()["zone"]), int(Rules.level_from_xp(Js.num(s.profile().get("fishing_xp")))), Js.list(s.profile().get("finn_quests_done")), s.profile().get("waters_kept"))
	if lock != "":
		return { "error": lock }
	if Js.num(s.store.bait_count(s.uid, bait)) < 1.0:
		return { "error": "You need bait on the hook for this one." }
	if not here(key):
		return { "error": "Sail in closer to %s." % def()["name"] }
	if str(_f.get("phase", "")) == "fight":
		return { "error": "The crew is already on the line with it. Wait for this one to end." }
	if _f.is_empty():
		if verb == "join":
			return { "error": "Nobody is calling the crew here now." }
		var others: Array = charter.fishing._pos.keys().filter(func(k: String) -> bool: return k != key and here(k)) if charter.fishing != null else []
		if others.is_empty():
			return { "error": "%s takes two captains or more. Bring a crewmate here." % def()["name"] }
		_f = { "phase": "muster", "in": {}, "order": [], "part": 0, "n": 0 }
		_muster_end = now() + int(MUSTER_S * 1000.0)
	if not (_f["in"] as Dictionary).has(key):
		_f["in"][key] = { "name": s.captain_name(), "bait": bait, "dark": false, "pulled": false, "perfects": 0, "tries": 0 }
		(_f["order"] as Array).append(key)
		if verb == "call" and charter.fishing != null:
			charter.fishing.say("%s is calling the crew to %s" % [s.captain_name(), def()["name"]])
	# Everyone on the patch has said yes: no need to wait out the count.
	if (_f["order"] as Array).size() >= LEAST and _here_now().all(func(k: String) -> bool: return (_f["in"] as Dictionary).has(k)):
		_muster_end = mini(_muster_end, now() + 3000)
	_push()
	return { "ok": true }


func here(key: String) -> bool:
	if charter == null or charter.fishing == null or not charter.fishing._pos.has(key):
		return false
	var p: Array = charter.fishing._pos[key]
	return Time.get_ticks_msec() - int(p[1]) <= CrewFishing.FRESH_MS and near(p[0], 1.15)


func _here_now() -> Array:
	return charter.fishing._pos.keys().filter(here)


func _start() -> void:
	for k: String in (_f["order"] as Array).duplicate():
		if not here(k):
			_out(k)
	if (_f["order"] as Array).size() < LEAST:
		_end("lost", "Only one captain was left on the patch.")
		return
	for k: String in _f["order"]:
		var s: Session = charter.session_for(k)
		s.store.add_bait(s.uid, str(_f["in"][k]["bait"]), -1.0)
		charter.write(k)
	charter._spread("")
	_f["phase"] = "fight"
	_f["size"] = (_f["order"] as Array).size()
	_f["chain"] = 0
	_f["by"] = ""
	_began = now()
	_clock_end = _began + int(CLOCK_S * 1000.0)
	_part(0)


func _part(i: int) -> void:
	_f["part"] = i
	_f["full"] = STRONG * (_f["order"] as Array).size()
	_f["left"] = _f["full"]
	_f["pull"] = false
	_dark_at = now() + int(float(DARK_EVERY[i]) * 1000.0)
	_push()


## What a captain's dial landed on.
func struck(key: String, result: String) -> void:
	if str(_f.get("phase", "")) != "fight" or not (_f["in"] as Dictionary).has(key) or not result in ["perfect", "catch", "miss", "penalty"]:
		return
	var me: Dictionary = _f["in"][key]
	me["tries"] = int(me["tries"]) + 1
	var last: Dictionary = { "key": key, "name": me["name"], "result": result, "off": 0.0, "lit": "" }
	if result == "perfect":
		me["perfects"] = int(me["perfects"]) + 1
		if _f["by"] != key:
			_f["chain"] = int(_f["chain"]) + 1
		_f["by"] = key
		last["lit"] = _light(key)
	elif result != "catch":
		_f["chain"] = 0
		_f["by"] = ""
	_f["n"] = int(_f["n"]) + 1
	last["n"] = _f["n"]
	if _f["pull"]:
		if result == "perfect":
			me["pulled"] = true
		_f["last"] = last
		if (_f["order"] as Array).all(func(k: String) -> bool: return _f["in"][k]["pulled"]):
			_heaved()
		else:
			_push()
		return
	last["off"] = float(HIT.get(result, 0.0)) * (power(int(_f["chain"])) if result == "perfect" else 1.0)
	_f["left"] = maxf(0.0, float(_f["left"]) - float(last["off"]))
	_f["last"] = last
	if float(_f["left"]) <= 0.0:
		_f["pull"] = true
		_pull_end = now() + int(PULL_S * 1000.0)
		for k: String in _f["order"]:
			_f["in"][k]["pulled"] = false
			_f["in"][k]["dark"] = false
	_push()


## How hard a perfect hits at this chain: the first stands alone.
static func power(chain: int) -> float:
	return 1.0 + CHAIN_STEP * clampi(chain - 1, 0, CHAIN_MAX)


## A perfect lights a crewmate's dial, never the captain's own.
func _light(by: String) -> String:
	for k: String in _f["order"]:
		if k != by and _f["in"][k]["dark"]:
			_f["in"][k]["dark"] = false
			return k
	return ""


func _heaved() -> void:
	if int(_f["part"]) + 1 < PARTS:
		_part(int(_f["part"]) + 1)
	else:
		_land()


func _land() -> void:
	var secs: float = float(now() - _began) / 1000.0
	var names: Array = (_f["order"] as Array).map(func(k: String) -> String: return str(_f["in"][k]["name"]))
	var rec: Dictionary = Js.obj(charter.data.get("crewFish"))
	var was: float = Js.num(Js.obj(rec.get("best")).get("secs"))
	var best: bool = was <= 0.0 or secs < was
	charter.data["crewFish"] = { "landed": Js.num(rec.get("landed")) + 1.0, "best": { "secs": secs, "names": names, "at": Js.iso(Clock.now_ms()) } if best else rec["best"] }
	var pay: Dictionary = {}
	for k: String in _f["order"]:
		var s: Session = charter.session_for(k)
		charter._lend(s)
		var xp: float = _xp(s)
		s.store.bump_stat(s.uid, "fishing_xp", xp)
		s.store.bump_stat(s.uid, "doubloons", COIN)
		s.store.ledger(s.uid, COIN, "%s, with the crew" % def()["name"])
		charter._take(s)
		charter._note(s.captain_name(), COIN, "%s, with the crew" % def()["name"])
		pay[k] = { "xp": xp, "coin": COIN }
	charter._spread("")
	charter.write()
	if charter.fishing != null:
		charter.fishing.say("%s landed %s" % [_and(names), def()["name"]])
	_f["won"] = { "secs": secs, "best": best, "first": was <= 0.0, "was": was, "pay": pay }
	_end("won", "")


## A dozen good catches in the deepest water this captain fishes.
static func _xp(s: Session) -> float:
	var level: float = float(Rules.level_from_xp(Js.num(s.profile().get("fishing_xp"))))
	var zone: String = str(def()["zone"])
	for z: String in ["open_waters", "deep", "abyss", "ancient_deep"]:
		if level >= float(Rules.data()["zones"]["minLevel"][z]):
			zone = z
	return round(Rules.catch_xp(3.0, zone, true) * XP_CATCHES)


static func _and(names: Array) -> String:
	if names.size() < 2:
		return "".join(PackedStringArray(names))
	return "%s and %s" % [", ".join(PackedStringArray(names.slice(0, -1))), names.back()]


func _end(how: String, why: String) -> void:
	_f["phase"] = how
	_f["why"] = why
	_push()
	_f = {}


func _out(key: String) -> void:
	(_f["order"] as Array).erase(key)
	(_f["in"] as Dictionary).erase(key)


## Gone from the game, or let go of the line: the rest fight on, and the fish
## is only as strong as who is left.
func drop(key: String) -> void:
	if _f.is_empty() or not (_f["in"] as Dictionary).has(key):
		return
	var n: int = (_f["order"] as Array).size()
	var who: String = str(_f["in"][key]["name"])
	_out(key)
	if _f["phase"] == "muster":
		if n <= 1:
			_end("off", "")
		else:
			_push()
		return
	if n - 1 < LEAST:
		_end("lost", "%s let go, and it takes two to hold it." % who)
		return
	for c: String in ["left", "full"]:
		_f[c] = float(_f[c]) * float(n - 1) / n
	if _f["pull"] and (_f["order"] as Array).all(func(k: String) -> bool: return _f["in"][k]["pulled"]):
		_heaved()
	else:
		_push()


func _process(_delta: float) -> void:
	if not _f.is_empty() and hosting():
		tick()


func tick() -> void:
	var t: int = now()
	if _f["phase"] == "muster":
		if t >= _muster_end:
			_start()
		return
	if t >= _clock_end:
		_end("lost", "It wore the crew out.")
	elif _f["pull"]:
		if t >= _pull_end:
			_f["pull"] = false
			_f["left"] = float(_f["full"]) * TAKEN_BACK
			_f["chain"] = 0
			_f["by"] = ""
			_f["last"] = { "n": int(_f["n"]) + 1, "result": "slack", "key": "", "name": "", "off": 0.0, "lit": "" }
			_f["n"] = int(_f["n"]) + 1
			_push()
	elif float(DARK_EVERY[int(_f["part"])]) > 0.0 and t >= _dark_at:
		_dark_at = t + int(float(DARK_EVERY[int(_f["part"])]) * 1000.0)
		# One captain at least can always see to help the rest.
		var lit: Array = (_f["order"] as Array).filter(func(k: String) -> bool: return not _f["in"][k]["dark"])
		if lit.size() >= 2:
			_f["in"][lit[randi() % lit.size()]]["dark"] = true
			_push()


## What every captain's screen needs, the times as seconds left.
func _view() -> Dictionary:
	if _f.is_empty():
		return {}
	var rows: Array = []
	for k: String in _f["order"]:
		var c: Dictionary = _f["in"][k]
		rows.append({ "key": k, "name": c["name"], "dark": c["dark"], "pulled": c["pulled"], "perfects": c["perfects"], "tries": c["tries"] })
	var t: int = now()
	return {
		"phase": _f["phase"], "why": _f.get("why", ""), "rows": rows, "part": _f["part"], "left": _f.get("left", 0.0), "full": _f.get("full", 1.0),
		"chain": _f.get("chain", 0), "pull": _f.get("pull", false), "last": _f.get("last", {}), "won": _f.get("won", {}),
		"secs": maxf(0.0, float((_muster_end if _f["phase"] == "muster" else _clock_end) - t) / 1000.0), "pullSecs": maxf(0.0, float(_pull_end - t) / 1000.0),
	}


func _push() -> void:
	_send("_state", [_view()])


## Someone coming aboard mid-way hears how it stands.
func welcome(id: int) -> void:
	if multiplayer.multiplayer_peer != null and not _f.is_empty():
		_state.rpc_id(id, _view())


# ── Every game's side ─────────────────────────────────────────────────────────

## This captain's strike. Straight down the line, not as an action: nothing is
## saved until the end, so no save need come back with each one.
func strike(result: String) -> void:
	if hosting():
		struck(_net().key, result)
	elif multiplayer.multiplayer_peer != null:
		_strike.rpc_id(1, result)


@rpc("any_peer", "reliable")
func _strike(result: String) -> void:
	if not hosting():
		return
	var k: Variant = _net()._members.get(multiplayer.get_remote_sender_id())
	if k != null:
		struck(str(k), result)


@rpc("authority", "call_local", "reliable")
func _state(v: Dictionary) -> void:
	st = v
	got_ms = now()
	changed.emit(st)


func phase() -> String:
	return str(st.get("phase", ""))


func has(key: String) -> bool:
	return Js.list(st.get("rows")).any(func(r: Dictionary) -> bool: return r["key"] == key)


func left(what: String = "secs") -> float:
	return maxf(0.0, Js.num(st.get(what)) - float(now() - got_ms) / 1000.0)


static func clock(secs: float) -> String:
	return "%d:%02d" % [int(secs) / 60, int(secs) % 60]
