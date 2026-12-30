extends SceneTree
## SYNERGY MOMENTS (Godot port): a synergy or convergence newly taken is fused
## on the screen once, and holds the dive until it is done; a dive picked up
## again replays nothing; a convergence shows itself once a fight, on its own
## cause, and again in the next fight.
##
##   godot --headless --path godot/game -s tests/synergy_moment_check.gd

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _until(f: Callable, secs: float) -> bool:
	var end: int = Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if f.call():
			return true
		await process_frame
	return false


func _init() -> void:
	Captains.dir_override = "user://synergy_moment_check"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	var p: Dictionary = sea.session.profile()
	p["expedition_xp"] = 3000000.0
	p["ship_tier"] = 6.0
	var cl: Array = []
	for n: Dictionary in Campaign.nodes():
		if n["type"] == "raid":
			sea.session.store.add_clear(sea.session.uid, str(n["raidId"]), 200000.0)
		elif n["type"] == "skirmish":
			p["has_completed_practice_raid"] = true
		else:
			cl.append(n["id"])
	p["raid_node_progress"] = { "cleared": cl, "choices": {} }
	sea._campaign.refresh()
	sea._boat.position = GauntletTable.maelstrom_of("don") + Vector2(0, 300)
	sea.open_gauntlet("don")
	for f2: int in 10:
		await process_frame
	var gt: GauntletTable = sea._solo_dive
	gt.handle("me", sea.session, ["go"])
	var found: Array = []
	check(await _until(func() -> bool:
		for n2: Node in sea._hud_layer.get_children():
			if n2 is BattleStage and str((n2 as BattleStage)._latest.get("phase", "")) == "plan" and not (n2 as BattleStage)._pumping:
				found.append(n2)
				return true
		return false, 25.0), "the first fight opens")
	if found.is_empty():
		quit(1)
		return
	var bs: BattleStage = found[0]
	var ov: GauntletOverlay = bs._ov
	check(ov._fuse == null, "nothing fuses at the start of a dive")

	# Every synergy and convergence has two halves and pictures to fuse.
	for d: Dictionary in Gauntlet.confluences() + Js.list(Gauntlet.t()["convergences"]):
		var hs: Array = GauntletCodex._halves(d)
		check(hs.size() == 2 and hs.all(func(h: Array) -> bool: return h[0] != "" and h[1] != null) and ov._tx(d.get("image")) != null, "%s has its three pictures" % d["id"])
	for d2: Dictionary in Js.list(Gauntlet.t()["convergences"]):
		check(ConvergenceFx.SIGNS.has(d2["id"]), "%s has a signature" % d2["id"])

	# The real pick: a convergence offered and taken at a draft.
	gt._r["caps"]["me"]["taken"] = ["coup_de_grace", "bullseye"]
	gt._push()
	check(await _until(func() -> bool: return ov._fuse != null, 1.0), "a synergy newly held fuses")
	check(await _until(func() -> bool: return ov._fuse == null, 4.0), "and it ends")
	gt._open_draft("", 7)
	check(await _until(func() -> bool: return ov._sheet != null, 8.0), "the draft comes up")
	var o: Dictionary = Gauntlet.convergence_def("the_reckoning").duplicate(true)
	o["isConvergence"] = true
	o["level"] = 1
	gt._r["draft"]["syn"]["me"] = o
	gt.handle("me", sea.session, ["pick", { "syn": true }])
	check(ov._fuse != null and ov._fuse.grand and ov._fuse.title == "The Reckoning", "a convergence taken fuses, the grand way")
	var t0: int = Time.get_ticks_msec()
	check(await _until(func() -> bool: return ov._fuse == null, 5.0), "and it ends too")
	print("  a convergence's fusing: %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	check(await _until(func() -> bool: return str(bs._latest.get("phase", "")) == "plan" or ov._sheet != null, 25.0), "the dive goes on after")
	gt._push()
	await process_frame
	check(ov._fuse == null, "the same state again fuses nothing")

	# In a fight: once, on its own cause.
	bs.b["seats"][0]["cv"] = ["the_reckoning", "bulwark_of_the_abyss"]
	bs._killing = false
	bs._signs.clear()
	var hit: Dictionary = { "t": "shot", "seat": 0, "aim": "hit", "action": "fire" }
	var crit: Dictionary = { "t": "shot", "seat": 0, "aim": "critical", "action": "fire" }
	await ConvergenceFx.after(bs, hit)
	check(bs._signs.is_empty(), "a plain hit does not wake The Reckoning")
	await ConvergenceFx.after(bs, crit)
	check(bs._signs.keys() == ["0:the_reckoning"], "a critical does")
	t0 = Time.get_ticks_msec()
	await ConvergenceFx.after(bs, crit)
	check(Time.get_ticks_msec() - t0 < 60, "the second critical is quiet")
	await ConvergenceFx.after(bs, { "t": "eShot", "target": 0, "crit": false })
	check(bs._signs.size() == 2, "a blow taken wakes the Bulwark")
	await ConvergenceFx.after(bs, { "t": "nextFight" })
	check(bs._signs.is_empty(), "the next fight starts them over")
	for id: String in ConvergenceFx.SIGNS:
		await ConvergenceFx.play(bs, id, 0)

	print("synergy_moment_check: %s" % ("ok" if bad == 0 else "%d wrong" % bad))
	quit(1 if bad > 0 else 0)
