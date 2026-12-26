extends SceneTree
## THE SOAK: does the game keep growing the longer it is played?
##
## The real game on a scratch captain goes round the same chores again and
## again (sail, fish, every room and menu, a raid, a Charter opened and left)
## and counts what is alive before and after each one, always from the same
## quiet spot. The first rounds fill the caches and are not judged. After
## them a count that climbs and never comes back down is a leak, and the
## chore it climbs in is named.
##
##   godot --headless --fixed-fps 30 --path godot/game -s tests/soak.gd
##
## --fixed-fps 30 runs game time as fast as the machine can go. Options go
## after a bare `--`:
##   --rounds=N    judged rounds (12)
##   --warmup=N    rounds before judging (4)
##   --only=a,b    just these chores: sail, fish, rooms, menus, fight, charter
##   --plant       leak on purpose, one of each kind a round: the soak MUST fail
##   --say         each chore as it is done, and how long it took
##
## MEMORY IS JUDGED ONLY IN A WINDOW (WINDOW=1 tools/soak.sh). Headless, Godot's
## stand-in renderer keeps about 26 bytes for every Control ever made and never
## lets go (a bare Control in an empty tree does it; the real renderer, given
## three million, does not), and it holds no textures. So a headless run shows
## memory but judges only what is counted in things.
##
## tools/soak.sh runs it, and fails on a SCRIPT ERROR as well.

const CHORES: Array[String] = ["sail", "fish", "rooms", "menus", "fight", "charter"]
const DOORS: Array[String] = ["market", "tackle", "shipyard", "den", "parlor", "chart_room", "tavern"]
const PORTS: Array[String] = ["home", "crew_hall", "forge_isle", "posting_house", "charterhouse", "trawl_fleet", "gunwharf"]
const TABS: Array[String] = ["loadout", "boat", "hold", "crates", "orders", "log"]
const RAID: String = "corsairs_reckoning"

## What is counted: [name, the least growth a round that matters, unit size].
## Things are whole (one kept a round is a leak); memory wobbles, so it needs
## a real climb.
const COUNTS: Array = [
	["orphans", 0.5, 1.0],
	["nodes", 0.5, 1.0],
	["objects", 0.9, 1.0],
	["resources", 0.5, 1.0],
	["memory KB", 48.0, 1024.0],
	["textures KB", 64.0, 1024.0],
]

var main: Main
var cid: String = ""
var charter_id: String = ""
var bad: int = 0
var plant: bool = false
var say: bool = false
## Game seconds played, and seconds the clock was pushed on (bites).
var played: float = 0.0
var ahead: float = 0.0
var _kept: Array = []
var _statics: Array = []


## A plain object that holds itself, as two that hold each other do: nothing
## ever frees it (--plant).
class Knot:
	extends RefCounted
	var me: Knot


func _process(delta: float) -> bool:
	played += delta
	# The hit-stop holds the fight for a moment of REAL time; with game time
	# run faster than that its release never comes, so it is let go here. And
	# the settings' frame cap would only slow the soak.
	Engine.time_scale = 1.0
	Engine.max_fps = 0
	return false


func _init() -> void:
	var rounds: int = 12
	var warmup: int = 4
	var chores: Array[String] = CHORES.duplicate()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--rounds="):
			rounds = maxi(4, int(a.trim_prefix("--rounds=")))
		elif a.begins_with("--warmup="):
			warmup = maxi(1, int(a.trim_prefix("--warmup=")))
		elif a.begins_with("--only="):
			chores.assign(Array(a.trim_prefix("--only=").split(",")))
			for c: String in chores:
				if not c in CHORES:
					print("  no such chore: %s (there are %s)" % [c, ", ".join(PackedStringArray(CHORES))])
					quit(2)
					return
		elif a == "--plant":
			plant = true
		elif a == "--say":
			say = true
	Captains.dir_override = "user://soak/captains"
	Charter.dir_override = "user://soak/charters"
	for d: String in [Captains.dir_override, Charter.dir_override]:
		DirAccess.make_dir_recursive_absolute(d)
		for f: String in DirAccess.get_files_at(d):
			DirAccess.remove_absolute("%s/%s" % [d, f])
	seed(7)
	# The rules' clock keeps step with the game time played, however fast.
	var began: float = Time.get_unix_time_from_system() * 1000.0
	Clock.install(func() -> float: return began + (played + ahead) * 1000.0)
	Main.straight_to_sea = true
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _pass(0.5)
	cid = _sea().session.uid
	_provision()
	_find_caches()

	# grew[chore][count] = the growth over each judged round.
	var grew: Dictionary = {}
	for c: String in chores:
		grew[c] = []
	var ends: Array = []
	var census0: Dictionary = {}
	var caches0: Dictionary = {}
	print("  the soak: %s; %d rounds to warm up, %d judged" % [", ".join(PackedStringArray(chores)), warmup, rounds])
	for r: int in warmup + rounds:
		var before: Array = await _count()
		if r == warmup:
			ends.append(before)
			census0 = _census()
			caches0 = _caches()
		for c: String in chores:
			var at: float = played
			var ms: int = Time.get_ticks_msec()
			await call("_do_" + c)
			if say:
				print("    %-8s %6.1f s of game time in %5.1f s" % [c, played - at, (Time.get_ticks_msec() - ms) / 1000.0])
			var after: Array = await _count()
			if r >= warmup:
				(grew[c] as Array).append(_less(after, before))
			before = after
		if plant:
			_plant()
			before = await _count()
		if r >= warmup:
			ends.append(before)
		print("  round %2d%s  %5.1f min played  %s" % [r + 1, " (warming up)" if r < warmup else "", played / 60.0, _line(before)])
	_verdict(ends, grew, census0)
	var caches: Dictionary = _caches()
	for k: String in caches:
		if int(caches[k]) > int(caches0[k]):
			print("  (cache %s filled from %d to %d)" % [k, caches0[k], caches[k]])
	Clock.install(Callable())
	print("  soak: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(0 if bad == 0 else 1)


# ── Counting ──────────────────────────────────────────────────────────────────

## Everything put away, the boat back in the same quiet spot, her things let
## fade; then the least of a second's counts (a gull or a splash comes and goes).
func _count() -> Array:
	await _tidy()
	var sea: Sea = _sea()
	sea._boat.target = null
	sea._boat.position = Vector2(float(Portal.HOME_TO["x"]), float(Portal.HOME_TO["y"]))
	await _pass(6.0)
	await _tidy()
	var low: Array = []
	for i: int in 12:
		await _pass(0.1)
		var now: Array = [
			Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.OBJECT_COUNT) - _cached(),
			Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
			Performance.get_monitor(Performance.MEMORY_STATIC),
			Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
		]
		if low.is_empty():
			low = now
		for k: int in now.size():
			low[k] = minf(low[k], now[k])
	return low


func _less(a: Array, b: Array) -> Array:
	var out: Array = []
	for k: int in a.size():
		out.append(float(a[k]) - float(b[k]))
	return out


func _line(c: Array) -> String:
	var out: PackedStringArray = []
	for k: int in COUNTS.size():
		out.append("%s %d" % [COUNTS[k][0], int(float(c[k]) / float(COUNTS[k][2]))])
	return "  ".join(out)


## A leak climbs and never comes back: every one of the last third of the
## counts is over every one of the first third, AND the usual round climbs by
## enough. The first test passes over a sea merely busier one day than the
## next; the second, a cache that fills in a step or two and then holds.
func _verdict(ends: Array, grew: Dictionary, census0: Dictionary) -> void:
	var third: int = maxi(2, ends.size() / 3)
	print("\n  over %d rounds:" % (ends.size() - 1))
	for k: int in COUNTS.size():
		var vals: Array = ends.map(func(e: Array) -> float: return float(e[k]) / float(COUNTS[k][2]))
		var per: float = _usual(vals)
		var climbs: bool = float(vals.slice(-third).min()) > float(vals.slice(0, third).max())
		var judged: bool = DisplayServer.get_name() != "headless" or not str(COUNTS[k][0]).ends_with("KB")
		var leak: bool = judged and climbs and per >= float(COUNTS[k][1])
		print("  %-7s %-12s %10d -> %-10d %+8.1f a round" % ["GROWS" if leak else ("steady" if judged else "(shown)"), COUNTS[k][0], int(vals[0]), int(vals.back()), per])
		if not leak:
			continue
		bad += 1
		for c: String in grew:
			var by: Array = (grew[c] as Array).map(func(g: Array) -> float: return float(g[k]) / float(COUNTS[k][2]))
			by.sort()
			# The middle round's growth: one odd round does not blame a chore.
			var mid: float = by[by.size() / 2]
			if mid >= float(COUNTS[k][1]):
				print("            %s: %+.1f each time" % [c, mid])
	if bad == 0:
		return
	var now: Dictionary = _census()
	var kinds: Array = now.keys().filter(func(n: String) -> bool: return int(now[n]) - int(census0.get(n, 0)) >= maxi(2, (ends.size() - 1) / 2))
	kinds.sort_custom(func(a: String, b: String) -> bool: return int(now[a]) - int(census0.get(a, 0)) > int(now[b]) - int(census0.get(b, 0)))
	if not kinds.is_empty():
		print("\n  nodes there are more of now:")
	for n: String in kinds.slice(0, 15):
		print("    %+5d  %s" % [int(now[n]) - int(census0.get(n, 0)), n])


## The usual climb a round: the middle one of every climb over two rounds,
## halved (two, so one odd round's rise and fall cancel out).
func _usual(v: Array) -> float:
	var climbs: Array = []
	for i: int in range(2, v.size()):
		climbs.append((float(v[i]) - float(v[i - 2])) / 2.0)
	climbs.sort()
	return climbs[climbs.size() / 2]


## Every node alive by kind and whose child it is; the ones in no tree apart.
func _census() -> Dictionary:
	var out: Dictionary = {}
	var walk: Array[Node] = [root]
	while not walk.is_empty():
		var n: Node = walk.pop_back()
		for c: Node in n.get_children(true):
			walk.append(c)
			var k: String = "%s in %s" % [_kind(c), _kind(n)]
			out[k] = int(out.get(k, 0)) + 1
	for id: int in Node.get_orphan_node_ids():
		var o: Node = instance_from_id(id) as Node
		if o != null:
			var k2: String = "%s in no tree" % _kind(o)
			out[k2] = int(out.get(k2, 0)) + 1
	return out


func _kind(n: Node) -> String:
	var s: Script = n.get_script()
	if s == null:
		return n.get_class()
	if s.get_global_name() != &"":
		return s.get_global_name()
	return s.resource_path.get_file() if s.resource_path != "" else "%s (inner class)" % n.get_class()


## Every script's static dictionaries and lists (the caches), found once:
## [name, script, variable].
func _find_caches() -> void:
	for c: Dictionary in ProjectSettings.get_global_class_list():
		var s: Script = load(c["path"])
		for line: String in s.source_code.split("\n"):
			if not line.begins_with("static var "):
				continue
			var v: String = line.trim_prefix("static var ").get_slice(":", 0).get_slice("=", 0).strip_edges()
			var held: Variant = s.get(v)
			if held is Dictionary or held is Array:
				_statics.append(["%s.%s" % [c["class"], v], s, v])


## How many entries each cache holds now.
func _caches() -> Dictionary:
	var out: Dictionary = {}
	for c: Array in _statics:
		out[c[0]] = (c[1] as Script).get(c[2]).size()
	return out


## Objects the caches hold on purpose (pictures, boxes, sounds): told apart
## from the rest, or a cache still filling reads as a leak. What each cache
## grew by is printed at the end instead, so a runaway one still shows.
func _cached() -> int:
	var n: int = 0
	for c: Array in _statics:
		var held: Variant = (c[1] as Script).get(c[2])
		for x: Variant in ((held as Dictionary).values() if held is Dictionary else held):
			if x is Object:
				n += 1
	return n


func _plant() -> void:
	_sea().add_child(Node.new())
	_kept.append(Node.new().get_instance_id())
	var k: Knot = Knot.new()
	k.me = k


# ── The chores ────────────────────────────────────────────────────────────────

func _do_sail() -> void:
	var sea: Sea = _sea()
	# Out through the Shallows and the Open Waters, so the water's own things
	# (strangers, isles, bottles, weather) come and go.
	for leg: Vector2 in [Vector2(0, 2600), Vector2(2600, 5200), Vector2(-2600, 5200), Vector2(0, 2600)]:
		sea._boat.target = leg
		await _pass(12.0)
	_must(sea._boat.position.distance_to(Vector2(float(Portal.HOME_TO["x"]), float(Portal.HOME_TO["y"]))) > 300.0, "she sailed")


func _do_fish() -> void:
	var sea: Sea = _sea()
	var hud: FishingHud = sea._hud
	sea._boat.target = null
	sea._boat.position = Vector2(0, 2600)
	await _pass(0.2)
	hud.refresh()
	var landed: int = 0
	for i: int in 8:
		await _tidy()
		hud.cast()
		if hud.phase != "waiting":
			_must(false, "cast %d goes out (phase %s)" % [i, hud.phase])
			break
		hud._wait_left = 0.0
		ahead += float(hud._shot["waitMs"]) / 1000.0 + 1.0
		await _until(func() -> bool: return hud.phase != "waiting", 5.0)
		if i % 3 != 2:
			await _until(func() -> bool: return hud._dial.zone_at(hud._dial.angle) in ["catch", "perfect"], 30.0)
		hud._dial.strike()
		await _until(func() -> bool: return hud.phase != "reeling" and hud.phase != "hooked", 15.0)
		if hud.phase == "result":
			landed += 1
		await _pass(1.5)
	_must(landed > 0, "the casts end in a result")


func _do_rooms() -> void:
	var sea: Sea = _sea()
	for d: String in DOORS:
		sea._enter_room(d)
		await _look_in(sea._room_layer, d)
	for p: String in PORTS:
		sea._dock(p)
		await _look_in(sea._room_layer, p)
	for e: String in ["crew", "recruit", "ship"]:
		sea._open_expedition(e)
		await _look_in(sea._room_layer, e)
	sea._go_ashore()
	await _look_in(sea._hud_layer, "ashore", Ashore)


func _do_menus() -> void:
	var sea: Sea = _sea()
	for t: String in TABS:
		sea._open_locker(t, "")
		await _pass(0.8)
		_must(sea._locker != null, "the Locker opens on %s" % t)
		if sea._locker != null:
			sea._locker.close()
		await _pass(0.8)
	sea._open_chart()
	await _pass(1.0)
	_must(sea._chart != null, "the chart opens")
	if sea._chart != null:
		sea._chart.close()
	await _pass(0.8)
	sea.menu_wanted.emit()
	await _pass(0.8)
	var pm: PauseMenu = null
	for c: Node in main._menu_layer.get_children() if main._menu_layer != null else []:
		if c is PauseMenu:
			pm = c
	_must(pm != null, "the Esc menu opens")
	if pm != null:
		pm._resume()
	await _pass(0.8)


func _do_fight() -> void:
	var sea: Sea = _sea()
	sea._launch(RAID, "")
	await _pass(0.5)
	var bs: BattleStage = _stage()
	_must(bs != null, "the raid opens its fight")
	if bs == null:
		return
	bs.autoplay = true
	if not bs._busy:
		bs._await_plan()
	_must(await _until(func() -> bool: return _stage() == null, 900.0), "the raid is fought to its end")
	# The sea catches up: spoils, the next heading, the chapter's title.
	await _pass(5.0)


## Out to the title, a Charter opened and sailed, back to the title, and home
## as the solo captain: every screen the game has is built and torn down.
func _do_charter() -> void:
	_sea().left.emit()
	await _pass(1.0)
	_must(main._screen is Title, "leaving the sea shows the title")
	if charter_id == "":
		var c: Charter = Charter.found("The Salt Ledger", false, SteamLayer.player_key(), "Anna")
		charter_id = c.id()
		c.close()
	_must(main.host(charter_id), "the Charter opens")
	await _pass(1.0)
	if main._screen is HarbourLobby:
		main.net.cast_off()
	_must(await _until(func() -> bool: return main._screen is Sea, 15.0), "the Charter sails")
	if main._screen is Sea:
		await _pass(2.0)
		var sea: Sea = _sea()
		sea._boat.target = sea._boat.position + Vector2(0, 900)
		await _pass(4.0)
		sea._open_locker("loadout", "")
		await _pass(0.8)
		await _tidy()
		await _pass(0.8)
		sea._hold(Menus.purse_sheet(sea.session), sea._hud_layer)
		await _look_in(sea._hud_layer, "the Charter's purse", Sheet)
		sea.left.emit()
		await _pass(1.0)
	_must(main._screen is Title, "leaving the Charter shows the title")
	(main._screen as Title).play.emit(cid)
	await _pass(1.0)
	_must(main._screen is Sea and _sea().session.uid == cid, "the solo captain sails again")
	_provision()


# ── Playing ───────────────────────────────────────────────────────────────────

func _sea() -> Sea:
	return main._screen as Sea


func _stage() -> BattleStage:
	for n: Node in _sea()._hud_layer.get_children():
		if n is BattleStage and not n.is_queued_for_deletion():
			return n
	return null


## The same captain every round: levelled, provisioned, her hold empty.
func _provision() -> void:
	var sea: Sea = _sea()
	var p: Dictionary = sea.session.profile()
	p["doubloons"] = 60000.0
	p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[29])
	p["expedition_xp"] = 2000.0
	sea.session.save["bait"]["worm"] = 200.0
	sea._hud._level_seen = sea.session.level()
	sea._hud.refresh()


## A room looked at and left; it must have opened, or nothing was tested.
func _look_in(layer: CanvasLayer, what: String, type: Variant = null) -> void:
	await _pass(1.0)
	var open: Control = null
	for c: Node in layer.get_children():
		if c is Control and c.has_method("close") and not c.is_queued_for_deletion() and (type == null or is_instance_of(c, type)):
			open = c
	_must(open != null, "%s opens" % what)
	if open != null:
		open.call("close")
	await _pass(0.8)


## Whatever is up over the sea is answered and closed, as a player would.
func _tidy() -> void:
	var sea: Sea = _sea()
	var hud: FishingHud = sea._hud
	sea.session.save["hold"] = {}
	for guard: int in 40:
		if sea._locker != null:
			sea._locker.close()
		if sea._chart != null:
			sea._chart.close()
		if not hud.busy():
			return
		var m: Control = hud._modal
		if m is GoldenChoice:
			(m as GoldenChoice)._answer("sell")
		elif m is LevelUp:
			(m as LevelUp)._close()
		elif m.has_method("close"):
			m.call("close")
		await _pass(0.5)
	_must(false, "the sea is clear again (still up: %s)" % (_kind(hud._modal) if hud._modal != null else "?"))


## Game time passing.
func _pass(secs: float) -> void:
	var until: float = played + secs
	while played < until:
		await process_frame


func _until(cond: Callable, secs: float) -> bool:
	var stop: float = played + secs
	while not cond.call():
		if played > stop:
			return false
		await process_frame
	return true


func _must(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)
