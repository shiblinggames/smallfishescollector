extends SceneTree
## THE HELM COMES BACK AFTER A FIGHT (2026-12-29, Kong: "after beating Reef
## Raider it froze and I cannot sail anywhere"). A new captain takes the Reef
## Skirmish from its mark and wins; the wheel must be theirs again and the ship
## must sail. Then the same after a win away from any mark, a fight lost, and a
## new fight begun while she is still easing home from the last (the old one
## must not hand the wheel back in the middle of it).
##
##   godot --headless --path godot/game -s tests/fight_helm_check.gd

const SKIRMISH: String = "reef_skirmish"

var bad: int = 0
var sea: Sea = null


func check(ok: bool, what: String) -> void:
	print("  %s: %s" % ["ok" if ok else "FAILED", what])
	if not ok:
		bad += 1


func _stage() -> BattleStage:
	for c: Node in sea._hud_layer.get_children():
		if c is BattleStage and not c.is_queued_for_deletion():
			return c
	return null


func _until(ok: Callable, secs: float) -> bool:
	var t0: float = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		if ok.call():
			return true
		await process_frame
	return ok.call()


## A fight opened and brought to its end; `won` as the fight itself would.
func _fight(node: String, won: bool) -> void:
	sea._launch(SKIRMISH, node)
	check(await _until(func() -> bool: return _stage() != null and not _stage().b.is_empty() and not _stage()._busy, 20.0), "the fight opens and waits for an order")
	var bs: BattleStage = _stage()
	check(sea._boat.hold_still, "the ship is the fight's while it lasts")
	if won:
		bs.b["state"] = "won"
		await bs._won()
	else:
		await bs._lost()
	check(await _until(func() -> bool: return _stage() == null, 12.0), "the fight's screen closes")


func _sails(after: String) -> void:
	check(await _until(func() -> bool: return not sea._boat.hold_still, 5.0), "the helm is back %s" % after)
	check(await _until(func() -> bool: return sea.stage == null and not sea._hud.busy(), 15.0), "nothing is left over the sea %s" % after)
	var from: Vector2 = sea._boat.position
	sea._boat.target = from + Vector2(-900, 500)
	await _until(func() -> bool: return sea._boat.position.distance_to(from) > 120.0, 5.0)
	check(sea._boat.position.distance_to(from) > 120.0, "and she sails %s" % after)
	sea._boat.target = null


func _init() -> void:
	Captains.dir_override = "user://helm_check_captains"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	sea = main.get_child(main.get_child_count() - 1)
	var p: Dictionary = sea.session.profile()
	p["ship_tier"] = 2.0
	p["raid_node_progress"] = { "cleared": ["intro"] }
	sea._campaign.refresh()
	Engine.max_fps = 60
	var node: String = ""
	for id: String in sea._campaign.status:
		if str(Campaign.node(id).get("raidId", "")) == SKIRMISH:
			node = id
	check(node != "" and sea._campaign.ship(node) != null, "the Reef Skirmish has its mark (%s)" % node)
	sea._boat.position = BattleStage.line_from(sea._campaign.ship(node).position)

	await _fight(node, true)
	check(p.get("has_completed_practice_raid") == true, "the win is kept")
	await _sails("after the Reef Raider")
	await _fight("", true)
	await _sails("after a win on open water")
	await _fight(node, false)
	await _sails("after a ship lost")

	# A gauntlet dive comes home by its own way out.
	sea._launch(SKIRMISH, "")
	check(await _until(func() -> bool: return _stage() != null and not _stage()._busy and not _stage().b.is_empty(), 20.0), "a fight opens for the dive")
	_stage().gauntlet = "davy"
	await _stage()._end(true)
	await _until(func() -> bool: return _stage() == null, 12.0)
	await _sails("after a dive")

	# A second fight taken on before she is home from the first.
	await _fight("", true)
	sea._launch(SKIRMISH, "")
	await _until(func() -> bool: return _stage() != null, 5.0)
	await _until(func() -> bool: return false, 3.0)
	check(_stage() != null and sea._boat.hold_still, "a fight begun at once keeps the ship")
	print("fight helm check: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(1 if bad > 0 else 0)
