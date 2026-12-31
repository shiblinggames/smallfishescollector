extends SceneTree
## A GAME THAT DIES IN THE MIDDLE OF A CO-OP RAID (2026-12-31): two copies of
## the game, as tests/smoke_charter.gd has them, and one of them is killed
## outright (no goodbye). Whoever is left must be able to carry on.
##
##   ... -s tests/smoke_raid_drop.gd -- --role=host --as=anna --die=crew-plan --charter-port=24690
##   ... -s tests/smoke_raid_drop.gd -- --role=crew --as=ben  --die=crew-plan --charter-port=24690
##
## --die: crew-muster, crew-plan, crew-playing, host-plan, host-playing.

var bad: int = 0
var role: String = ""
var die: String = ""


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
	print("  [%s] %s %s" % [role, "ok  " if ok else "FAILED", what])


func until(cond: Callable, seconds: float) -> bool:
	var end: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while not cond.call():
		await process_frame
		if Time.get_ticks_msec() > end:
			return false
	return true


func _init() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--role="):
			role = a.trim_prefix("--role=")
		elif a.begins_with("--die="):
			die = a.trim_prefix("--die=")
	Captains.dir_override = "user://smoke_drop_%s_%s/captains" % [die, role]
	Charter.dir_override = "user://smoke_drop_%s_%s/charters" % [die, role]
	for d: String in [Captains.dir_override, Charter.dir_override]:
		if DirAccess.dir_exists_absolute(d):
			for f: String in DirAccess.get_files_at(d):
				DirAccess.remove_absolute("%s/%s" % [d, f])
	Main.straight_to_sea = false
	var main: Main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	if role == "host":
		await _host(main)
	else:
		await _crew(main)
	print("  [%s] drop smoke %s: %s" % [role, die, "ok" if bad == 0 else "%d failed" % bad])
	quit(0 if bad == 0 else 1)


func _ready_for_pete(s: Session) -> void:
	var p: Dictionary = s.store.me(s.uid)
	p["has_completed_practice_raid"] = true
	p["raid_node_progress"] = { "cleared": ["intro"], "choices": {} }
	p["ship_tier"] = 6.0
	p["expedition_xp"] = 4000000.0


func _stage(sea: Sea) -> BattleStage:
	var got: Array = sea.find_children("*", "BattleStage", true, false)
	return got[0] if not got.is_empty() else null


## This game is gone, as a crash or a power cut takes it.
func _die_at(phase: String) -> void:
	await until(func() -> bool: return RaidTable.live != null and str(RaidTable.live.state.get("phase", "")) == phase and (phase == "muster" or Js.num(Js.obj(RaidTable.live.state.get("b")).get("turn")) >= 2.0), 60.0)
	print("  [%s] dies in %s" % [role, phase])
	OS.kill(OS.get_process_id())


func _host(main: Main) -> void:
	var c: Charter = Charter.found("The Short Line", false, SteamLayer.player_key(), "Anna")
	main.host(c.id())
	var net: CrewNet = main.net
	c = net.charter
	check(await until(func() -> bool: return net.roster().any(func(m: Dictionary) -> bool: return m["aboard"] and not m["founder"] and m.get("ready", false)), 40.0), "the crewmate is aboard and ready")
	for k: String in c.sessions:
		_ready_for_pete(c.sessions[k])
	c._spread("")
	(main._screen as HarbourLobby)._sail.pressed.emit()
	check(await until(func() -> bool: return main._screen is Sea, 15.0), "out to sea")
	var sea: Sea = main._screen
	sea._campaign.refresh()
	var at: Vector2 = RaidTable.dock_of("pete")
	sea._boat.position = at
	await until(func() -> bool: return sea._mates.size() > 0, 20.0)
	var r: Variant = await sea.session.act("raidTable", ["call", { "raidId": "corsairs_reckoning", "nodeId": "pete", "x": at.x, "y": at.y }])
	check(r is Dictionary and not (r as Dictionary).has("error"), "the raid is called (%s)" % str(r))
	var t: RaidTable = RaidTable.live
	check(await until(func() -> bool: return Js.list(t.state.get("members")).size() == 2 and t.state["members"][1]["ready"], 30.0), "the crewmate is in the line")
	if die == "crew-muster":
		var t0: int = Time.get_ticks_msec()
		check(await until(func() -> bool: return Js.list(t.state.get("members")).size() == 1, 60.0), "the lost crewmate leaves the line")
		print("  [host] noticed after %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	await sea.session.act("raidTable", ["go", null])
	check(await until(func() -> bool: return _stage(sea) != null, 30.0), "the fight opens")
	var bs: BattleStage = _stage(sea)
	bs.autoplay = true
	if die.begins_with("host-"):
		await _die_at(die.trim_prefix("host-"))
		return
	var longest: float = 0.0
	var seq: int = -1
	var since: int = Time.get_ticks_msec()
	var end: int = since + 200000
	while str(t.state["phase"]) != "done" and Time.get_ticks_msec() < end:
		await process_frame
		if int(t.state["seq"]) != seq:
			seq = int(t.state["seq"])
			longest = maxf(longest, (Time.get_ticks_msec() - since) / 1000.0)
			since = Time.get_ticks_msec()
		if str(t.state["phase"]) == "tide":
			var picks: Array = Js.list(t.state.get("tide"))
			if not picks.is_empty():
				await sea.session.act("raidTable", ["tide", picks[0]["id"] if picks[0] is Dictionary else picks[0]])
	check(str(t.state["phase"]) == "done", "the raid goes on to its end without them (%s, %s)" % [t.state["phase"], t.state.get("result", "")])
	print("  [host] longest wait on anything: %.1f s; ended %s" % [longest, t.state.get("result", "")])
	check(await until(func() -> bool:
		for n: Node in sea.find_children("*", "Button", true, false):
			if (n as Button).is_visible_in_tree() and (n as Button).text in ["Close", "Done", "Sail on", "Back to sea", "Leave", "Onward"]:
				(n as Button).pressed.emit()
		return _stage(sea) == null, 40.0), "and the founder is back on the sea")
	# The crew's own business goes on.
	var b: Variant = await sea.session.act("buyBait", ["worm", 1.0])
	check(b is Dictionary and not (b as Dictionary).has("error"), "and can still trade (%s)" % str(b))
	check(Charter.open(c.id()) != null, "the Charter's file reads")


func _crew(main: Main) -> void:
	var net: CrewNet = main.net
	for attempt: int in 20:
		main.join("127.0.0.1", "Ben")
		if await until(func() -> bool: return main._screen.has_signal("chosen"), 3.0):
			break
		net.leave()
		await create_timer(0.5).timeout
	(main._screen.get("_name") as LineEdit).text = "Ben"
	main._screen.call("_go")
	net.harbour_ready(true)
	check(await until(func() -> bool: return main._screen is Sea, 40.0), "out to sea")
	var sea: Sea = main._screen
	var at: Vector2 = RaidTable.dock_of("pete")
	sea._boat.position = at + Vector2(150, 80)
	var t: RaidTable = RaidTable.live
	check(await until(func() -> bool: return str(t.state.get("phase", "")) == "muster", 40.0), "the call reaches the crewmate")
	await create_timer(0.5).timeout
	var r: Variant = await sea.session.act("raidTable", ["join", { "x": at.x, "y": at.y }])
	check(r is Dictionary and not (r as Dictionary).has("error"), "joins the line (%s)" % str(r))
	await sea.session.act("raidTable", ["ready", true])
	if die == "crew-muster":
		await _die_at("muster")
		return
	check(await until(func() -> bool: return _stage(sea) != null, 30.0), "the fight opens")
	_stage(sea).autoplay = true
	if die.begins_with("crew-"):
		await _die_at(die.trim_prefix("crew-"))
		return
	var lost: Array = [0]
	net.lost.connect(func(_w: String) -> void: lost[0] = Time.get_ticks_msec())
	await until(func() -> bool: return str(t.state.get("phase", "")) == die.trim_prefix("host-") and Js.num(Js.obj(t.state.get("b")).get("turn")) >= 2.0, 60.0)
	var t0: int = Time.get_ticks_msec()
	check(await until(func() -> bool: return not (main._screen is Sea), 90.0), "the founder's game going is noticed, and the sea is left")
	print("  [crew] noticed after %.1f s; now on %s" % [(Time.get_ticks_msec() - t0) / 1000.0, main._screen.get_script().get_global_name() if main._screen.get_script() != null else "?"])
	check(main._screen.get("info") is Dictionary and str((main._screen.get("info") as Dictionary).get("kind", "")) == "lost", "the card says the founder was lost")
	main._screen.emit_signal("back")
	await process_frame
	check(main._screen is Title, "back to port works")
