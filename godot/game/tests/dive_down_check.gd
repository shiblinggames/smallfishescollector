extends SceneTree
## DIVE DEEPER, PRESSED (Godot port): the breather's sheet goes, the panels
## clear, the depth is called over open water, and the enemy brings the panels
## back; nothing of the sheet is left over any of it (Kong, 2026-12-29).
##
##   godot --headless --path godot/game -s tests/dive_down_check.gd

const Hud = preload("res://game/battle_stage_hud.gd")
var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


## Waits (by the clock) until `f` is true, or gives up.
func _until(f: Callable, secs: float) -> bool:
	var end: int = Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if f.call():
			return true
		await process_frame
	return false


func _init() -> void:
	Captains.dir_override = "user://dive_down_check"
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
	sea._boat.position = GauntletTable.maelstrom_of("davy") + Vector2(0, 300)
	sea.open_gauntlet("davy")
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
	check(bs._hush < 0.5 and bs._foe_nodes.size() > 0, "the first fight has its panels")

	gt._breather()
	check(await _until(func() -> bool: return bs._ov._sheet != null, 8.0), "the breather's sheet comes up")
	await create_timer(0.5).timeout
	var was: Array = bs._foe_nodes.duplicate()
	gt.handle("me", sea.session, ["vote", "dive"])
	check(await _until(func() -> bool: return bs._ov._sheet == null and bs._hush > 0.98, 1.5), "Dive Deeper clears the sheet and the panels")
	var calls: Callable = func() -> bool: return bs.get_children().any(func(c: Node) -> bool: return c is Hud.DepthCall)
	check(not calls.call() and bs._foe_nodes == was, "no depth called and nobody new before the water has them")
	await process_frame
	check(not bs._deck.visible, "and nothing on the deck can be pressed")
	check(await _until(calls, 5.0), "the depth is called")
	check(bs._ov._sheet == null and bs._hush > 0.98, "over open water")
	check(await _until(func() -> bool: return str(bs._latest.get("phase", "")) == "plan" and not bs._pumping, 12.0), "the next fight opens")
	check(await _until(func() -> bool: return bs._hush < 0.02, 1.0) and bs._deck.visible, "with its panels back")
	check(bs._ov._sheet == null and bs._foe_nodes != was, "and its own enemy")
	print("dive down ok" if bad == 0 else "dive down: %d FAILED" % bad)
	main.queue_free()
	await process_frame
	quit(0 if bad == 0 else 1)
