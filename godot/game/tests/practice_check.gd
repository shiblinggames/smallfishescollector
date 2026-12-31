extends SceneTree
## THE PRACTICE YARD (core/practice.gd). `-- alone`: from the Homestead's page to
## the boss and home again, won and lost, with the save the same before and
## after. Otherwise a Charter's, through the shared table.
##
##   godot --headless --path godot/game -s tests/practice_check.gd [-- alone]

const RAID: String = "corsairs_reckoning"

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _wipe() -> void:
	Captains.dir_override = "user://practice_captains"
	Charter.dir_override = "user://practice_charters"
	for d: String in [Captains.dir_override, Charter.dir_override]:
		if DirAccess.dir_exists_absolute(d):
			for f: String in DirAccess.get_files_at(d):
				DirAccess.remove_absolute("%s/%s" % [d, f])


func _strong(s: Session) -> void:
	var p: Dictionary = s.store.me(s.uid)
	p["has_completed_practice_raid"] = true
	p["raid_node_progress"] = { "cleared": ["intro", "pete"], "choices": {} }
	p["ship_tier"] = 6.0
	p["expedition_xp"] = 4000000.0
	p["raid_items"] = ["the_standing_wall", "bloodletter", "warden_of_the_deep", "leviathans_cannon"]
	p["equipped_raid_items"] = p["raid_items"].duplicate()
	s.store.add_clear(s.uid, RAID, 400000.0)


## Everything a fight could pay, cost or count.
func _kept(s: Session) -> String:
	var p: Dictionary = s.profile()
	var out: Dictionary = {}
	for k: String in p:
		if not k.begins_with("last_") and not k.begins_with("sea_") and not ["outfits", "gauntlet_reactions_seen"].has(k):
			out[k] = p[k]
	for k: String in ["clears", "crew", "homestead", "bounties", "raid_feats", "hold"]:
		out["save " + k] = s.store.save.get(k)
	return JSON.stringify(out, "", true)


func _diff(a: String, b: String) -> String:
	var x: Dictionary = JSON.parse_string(a)
	var y: Dictionary = JSON.parse_string(b)
	var out: Array = []
	for k: String in y:
		if JSON.stringify(x.get(k)) != JSON.stringify(y[k]):
			out.append("%s: %s -> %s" % [k, str(x.get(k)).left(80), str(y[k]).left(80)])
	return "; ".join(PackedStringArray(out))


func _init() -> void:
	_wipe()
	await process_frame
	if OS.get_cmdline_user_args().has("alone"):
		await _alone()
	else:
		await _crew()
	print("practice check: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(1 if bad > 0 else 0)


# ── A Charter's ──────────────────────────────────────────────────────────────

func _crew() -> void:
	Dice.install(Dice.Mulberry32.new(41))
	var c: Charter = Charter.found("The Practice Test", false, "anna-key", "Anna")
	var a: Session = c.session_for("anna-key")
	var b: Session = c.add_member("ben-key", "Ben")
	_strong(a)
	_strong(b)
	var t: RaidTable = RaidTable.new()
	root.add_child(t)
	t.charter = c
	c.raids = t
	t.count_secs = 0.0
	var dock: Vector2 = RaidTable.dock_of(Practice.NODE)
	var at: Dictionary = { "x": dock.x, "y": dock.y }
	var call_it: Dictionary = { "raidId": RAID, "nodeId": Practice.NODE }
	check(dock.y > Explore.NORTH_WALL, "it is in fishing water (%s)" % dock)
	check((await c.run(a, "raidTable", ["call", call_it.merged(at)])).has("error"), "not before the great hall")
	var save: Dictionary = c._shared()["save"]
	save["homestead"] = { "house": 3.0 }
	c._spread("")
	check(Practice.open(a.store) and Practice.raids(a.store).has(RAID), "the yard is open")
	check((await c.run(a, "raidTable", ["call", { "raidId": "the_quartermaster", "nodeId": Practice.NODE }.merged(at)])).has("error"), "not a boss nobody has beaten")
	check((await c.run(a, "raidTable", ["call", call_it.merged({ "x": 90000.0, "y": 90000.0 })])).has("error"), "not from across the sea")
	for lose: bool in [false, true]:
		for s: Session in [a, b] if lose else []:
			s.profile()["equipped_raid_items"] = []
			s.profile()["ship_tier"] = 1.0
		var was: Array = [_kept(a), _kept(b)]
		var r: Variant = await c.run(a, "raidTable", ["call", call_it.merged(at)])
		check(not r.has("error"), "Anna calls it (%s)" % r)
		r = await c.run(b, "raidTable", ["join", at])
		check(not r.has("error"), "Ben joins (%s)" % r)
		await c.run(b, "raidTable", ["ready", true])
		r = await c.run(a, "raidTable", ["go"])
		check(not r.has("error"), "they sail (%s)" % r)
		t._process(1.0)
		check(t._r.has("b") and str(t._r["b"]["enemy"].get("id", "")) == str(Battle.raid_def(RAID)["bossId"]), "it is the boss straight away")
		if lose:
			for seat: Dictionary in t._r["b"]["seats"]:
				seat["hp"] = 1.0
			t._r["b"]["enemy"]["hp"] = 1.0e9
		await _play(c, t, [a, b], lose)
		check(t.state["phase"] == "done", "it ends (%s)" % t.state["phase"])
		check(str(t.state.get("result", "")) == ("lost" if lose else "won"), "%s (%s)" % ["lost" if lose else "won", t.state.get("result")])
		check(Js.obj(t.state.get("spoils")).is_empty(), "no spoils")
		check(_kept(a) == was[0], "Anna has what she had: %s" % _diff(was[0], _kept(a)))
		check(_kept(b) == was[1], "Ben too: %s" % _diff(was[1], _kept(b)))
		for s: Session in [a, b]:
			await c.run(s, "raidTable", ["leave"])
		t._process(60.0)


func _play(c: Charter, t: RaidTable, both: Array, lose: bool) -> void:
	var n: int = 0
	while t.state["phase"] != "done" and n < 1500:
		n += 1
		var st: Dictionary = t.state
		match str(st["phase"]):
			"playing":
				for s: Session in both:
					await c.run(s, "raidTable", ["played", st["seq"]])
			"plan":
				for seat: Dictionary in t._r["b"]["seats"] if lose else []:
					seat["hp"] = minf(1.0, seat["hp"])
				for s: Session in both:
					for seat: Dictionary in Battle.alive(t._r["b"]):
						if seat["key"] == c.key_of(s) and t.state["phase"] == "plan":
							var lg: Dictionary = Battle.legal(t._r["b"], seat)
							await c.run(s, "raidTable", ["plan", { "action": "reload" if lose else "volley" if lg["volley"] else ("fire" if lg["fire"] else "reload"), "aim": "critical" if Dice.next() < 0.6 else "hit" }])
			"flares":
				for s: Session in both:
					await c.run(s, "raidTable", ["flares", { "missed": 0.0, "feints": 0.0 }])
			_:
				t._process(1.0)


# ── Alone ────────────────────────────────────────────────────────────────────

func _until(ok: Callable, secs: float) -> bool:
	var t0: float = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		if ok.call():
			return true
		await process_frame
	return ok.call()


func _alone() -> void:
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	_strong(sea.session)
	sea.session.save["homestead"] = { "house": 3.0 }
	sea._campaign.refresh()
	Engine.max_fps = 60
	var home: Dictionary = Chart.port("home")
	sea._boat.position = Vector2(float(home["x"]), float(home["y"]) + float(home["r"]) + 120.0)
	var from: Vector2 = sea._boat.position
	# (The water it is fought in is charted already, as it would be by then.)
	sea._boat.position = BattleStage.practice_dock()
	await _until(func() -> bool: return false, 2.5)
	sea._boat.position = from
	await _until(func() -> bool: return false, 2.5)
	var stage: Callable = func() -> BattleStage:
		for n: Node in sea._hud_layer.get_children():
			if n is BattleStage and not n.is_queued_for_deletion():
				return n
		return null
	var spots: Array = []
	for won: bool in [true, false]:
		var was: String = _kept(sea.session)
		sea.SeaBattles.raid_stage(sea, RAID, Practice.NODE, false, "")
		check(await _until(func() -> bool: return stage.call() != null and not stage.call().b.is_empty() and not stage.call()._busy, 25.0), "the fight opens")
		var bs: BattleStage = stage.call()
		if bs == null:
			return
		check(bs.practice and str(bs.b["enemy"].get("id", "")) == str(Battle.raid_def(RAID)["bossId"]), "at the boss")
		check(sea._boat.on_ship, "in the ship")
		check(BattleStage.room_at(bs.dock) >= 150.0, "with room for it (%d at %s)" % [int(BattleStage.room_at(bs.dock)), bs.dock])
		check(sea.practising, "and the sea knows")
		if won:
			bs.b["state"] = "won"
			await bs._won()
		else:
			await bs._lost()
		check(await _until(func() -> bool: return stage.call() == null, 12.0), "it closes")
		check(await _until(func() -> bool: return not sea._boat.hold_still, 6.0), "the helm is back")
		check(not sea.practising, "and it is over")
		await _until(func() -> bool: return false, 1.5)
		check(sea._boat.position.distance_to(from) < 700.0, "home again (%d off)" % int(sea._boat.position.distance_to(from)))
		check(not sea._boat.on_ship, "in the fishing boat")
		var now: String = _kept(sea.session)
		check(now == was, "nothing kept: %s" % _diff(was, now))
		spots.append(sea._hud.busy())
	check(not spots.has(true), "nothing left over the sea")
