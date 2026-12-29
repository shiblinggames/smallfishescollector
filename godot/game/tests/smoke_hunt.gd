extends SceneTree
## THE CREW'S GREAT FISH OVER A REAL LINE (game/crew_hunt.gd): two copies of
## the game, as tests/smoke_charter.gd has them. The founder calls the crew,
## the crewmate joins, both fight it on their own dials to the landing, and
## the crewmate's own copy has the pay. Run both at once, the host first:
##
##   godot --headless --path godot/game -s tests/smoke_hunt.gd -- --role=host --as=anna
##   godot --headless --path godot/game -s tests/smoke_hunt.gd -- --role=crew --as=ben

var bad: int = 0
var role: String = ""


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
	Captains.dir_override = "user://smoke_hunt_%s/captains" % role
	Charter.dir_override = "user://smoke_hunt_%s/charters" % role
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
	print("  [%s] hunt smoke: %s" % [role, "ok" if bad == 0 else "%d failed" % bad])
	quit(0 if bad == 0 else 1)


func _host(main: Main) -> void:
	var c: Charter = Charter.found("The Long Line", false, SteamLayer.player_key(), "Anna")
	main.host(c.id())
	var net: CrewNet = main.net
	c = net.charter
	check(await until(func() -> bool: return net.roster().any(func(m: Dictionary) -> bool: return m["aboard"] and not m["founder"] and m.get("ready", false)), 40.0), "the crewmate is aboard and ready")
	for k: String in c.sessions:
		var s: Session = c.sessions[k]
		var p: Dictionary = s.store.me(s.uid)
		p["fishing_xp"] = float(Rules.data()["xpTable"][19])
		p["finn_quests_done"] = Finn.quests().map(func(q: Dictionary) -> String: return q["id"])
		s.store.set_bait_count(s.uid, "worm", 5.0)
	c._spread("")
	(main._screen as HarbourLobby)._sail.pressed.emit()
	check(await until(func() -> bool: return main._screen is Sea, 15.0), "out to sea")
	var sea: Sea = main._screen
	sea._boat.position = CrewHunt.spot() + Vector2(-150, 200)
	check(await until(func() -> bool: return sea._mates.values().any(func(m: Shipmate) -> bool: return CrewHunt.near(m.position)), 30.0), "the crewmate sails in")
	# (Put there, not sailed: the crew line hears where in its own time.)
	await create_timer(0.5).timeout
	var act: Array = sea._hunt.reach(sea._boat.position)
	check(act.size() == 2 and str(act[0]).begins_with("Call the crew"), "the founder can call the crew")
	await (act[1] as Callable).call()
	await until(func() -> bool: return net.hunt.phase() != "", 2.0)
	if net.hunt.phase() == "":
		check(false, "the call goes through (%s)" % str(await sea.session.act("crewHunt", ["call", sea._hud._bait])))
		return
	await _fight(sea, true)
	await create_timer(4.0).timeout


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
	sea._boat.position = CrewHunt.spot() + Vector2(180, 180)
	await create_timer(0.5).timeout
	check(await until(func() -> bool: return net.hunt.phase() == "muster", 30.0), "the founder's call reaches the crewmate")
	var act: Array = sea._hunt.reach(sea._boat.position)
	if act.is_empty():
		check(false, "the crewmate can join")
		return
	check(act.size() == 2 and str(act[0]).begins_with("Join the crew"), "the crewmate can join")
	var xp: float = Js.num(sea.session.profile()["fishing_xp"])
	await (act[1] as Callable).call()
	await _fight(sea, false)
	check(await until(func() -> bool: return Js.num(sea.session.profile()["fishing_xp"]) > xp, 5.0), "the crewmate's own copy has the pay (%s XP)" % (Js.num(sea.session.profile()["fishing_xp"]) - xp))
	check(Js.num(Js.obj(Js.obj(sea.session.save.get("charter")).get("crewFish")).get("landed")) == 1.0, "and the crew's record")


func _fight(sea: Sea, host: bool) -> void:
	var h: CrewHunt = sea.net.hunt
	check(await until(func() -> bool: return sea._hunt._fight != null, 30.0), "the fight opens")
	if sea._hunt._fight == null:
		return
	var f: Variant = sea._hunt._fight
	var saw: Dictionary = {}
	var thin: int = -1
	var end: int = Time.get_ticks_msec() + 70000
	while h.phase() == "fight" and Time.get_ticks_msec() < end:
		await process_frame
		saw[int(h.st["part"])] = true
		# (Two struck perfects and a part is worn thin: this checks the line, not the length.)
		if host and not h._f.is_empty() and thin != int(h._f["part"]) and int(h._f["n"]) > 1 + 3 * int(h._f["part"]):
			thin = int(h._f["part"])
			h._f["left"] = minf(1.0, float(h._f["left"]))
		if is_instance_valid(f) and f.dial.spinning and f.dial.zone_at(f.dial.angle) == "perfect":
			f.dial.strike()
	check(saw.size() == CrewHunt.PARTS and h.phase() == "won", "all three parts, and landed (%s, %s)" % [saw.keys(), h.phase()])
	check(await until(func() -> bool: return sea._hud._modal is AncientScenes, 6.0), "it comes up out of the water")
	check(await until(func() -> bool: return not (sea._hud._modal is AncientScenes), 12.0), "and goes back down")
	check(await until(func() -> bool: return sea._hud.modulate.a > 0.95, 3.0), "the sea's own words come back")
