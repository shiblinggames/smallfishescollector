extends SceneTree
## THE REWARD CARDS (game/rewards.gd): every stop of a dive drawn from a real
## table and answered by its own button; the breather's kinds each on their own
## colour; every tide's choices split into what helps and what costs; the crate
## of a raid won alone; a promotion.
##   godot --headless --path game -s tests/cards_check.gd

const Rewards = preload("res://game/rewards.gd")

var bad: int = 0
var gt: GauntletTable
var ov: GauntletOverlay


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _wait(n: int = 4) -> void:
	for f: int in n:
		await process_frame


func _says(n: Node, t: String) -> bool:
	return n.find_children("", "Label", true, false).any(func(l: Node) -> bool: return (l as Label).text.contains(t))


func _press(n: Node, t: String) -> bool:
	for b: Node in n.find_children("", "Button", true, false):
		if (b as Button).text.begins_with(t) and not (b as Button).disabled:
			(b as Button).pressed.emit()
			return true
	return false


func _picks(n: Node) -> Array:
	return n.find_children("", "Button", true, false).filter(func(c: Node) -> bool: return c is Rewards.Pick)


func _slips(n: Node, kind: Color) -> int:
	return n.find_children("", "Control", true, false).filter(func(c: Node) -> bool: return (c is Rewards.Carried or c is Rewards.Strip) and c.get("tint") == kind).size()


## The overlay once the phase is up and its buttons take presses.
func _up(phase: String) -> bool:
	for f: int in 900:
		await process_frame
		# (A synergy newly taken is fused first; the sheet waits for it.)
		if ov != null and is_instance_valid(ov) and ov._phase_shown == phase and ov._fuse == null:
			await _wait(60)
			return true
	check(false, "%s never came up (%s)" % [phase, gt._r.get("phase")])
	return false


func _init() -> void:
	Captains.dir_override = "user://cards_check"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait()
	var sea: Sea = main.get_child(main.get_child_count() - 1)

	# Every tide: as many lines as it does things, each on its colour.
	for td: Dictionary in Rules.data()["tides"]["pool"]:
		var card: TideCard = TideCard.new()
		card.tide = td
		sea._hud_layer.add_child(card)
		await _wait(2)
		for c: Dictionary in Js.list(td.get("choices")):
			for fx: Variant in Js.list(c.get("effects")):
				check(TideCard.tone_of(fx) in ["good", "bad"], "%s: an effect with no colour" % td.get("title"))
		var want: int = 0
		for c: Dictionary in Js.list(td.get("choices")):
			want += Js.list(c.get("effects")).size()
		var got: int = _slips(card, Side.HELPS) + _slips(card, Side.HURTS)
		check(got == want, "%s: %d lines on a colour, %d things done" % [td.get("title"), got, want])
		card.queue_free()

	# The crate, taken aboard.
	var cr: Rewards.Crate = Rewards.Crate.new()
	cr.raid = "A raid"
	cr.coin = 1840.0
	cr.iron = 3.0
	sea._hud_layer.add_child(cr)
	var shut: Array = [false]
	cr.done.connect(func() -> void: shut[0] = true)
	await _wait(5)
	check(_says(cr, "iron"), "the crate says its iron")
	check(_press(cr, "Take it aboard"), "the crate has its button")
	await _wait(60)
	check(shut[0], "the crate closes")

	# The dive's stops.
	var p: Dictionary = sea.session.profile()
	p["ship_tier"] = 6.0
	p["expedition_xp"] = 3000000.0
	p["has_completed_practice_raid"] = true
	p["raid_node_progress"] = { "cleared": ["intro", Gauntlet.UNLOCK_NODE], "choices": {} }
	p["gauntlet_deepest"] = 20.0
	Dice.install(Dice.Mulberry32.new(11))
	sea.open_gauntlet("davy")
	await _wait(10)
	gt = sea._solo_dive
	gt.handle("me", sea.session, ["go"])
	for f: int in 400:
		await process_frame
		for n: Node in root.find_children("*", "GauntletOverlay", true, false):
			ov = n as GauntletOverlay
		if ov != null:
			break
	check(ov != null, "the dive has its overlay")
	if ov == null:
		quit(1)
		return
	var r: Dictionary = gt._r
	var sent: Array = []
	ov.acted.connect(func(a: Array) -> void: sent.append(a))

	r["curse"] = { "offer": Gauntlet.draw_curse({}, 7, false, "davy"), "acks": {}, "rerolls": {} }
	gt._enter("curse")
	if await _up("curse"):
		check(_press(ov._body, "Bear it") and sent.back()[0] == "bear", "a curse is borne")

	gt._open_draft("", 7)
	if await _up("draft"):
		var ps: Array = _picks(ov._body)
		check(ps.size() >= 3, "a draft lays out its powers")
		check(not _press(ov._body, "Bear it"), "the curse's button is gone")

	r["shrine"] = { "picks": {}, "drafts": {} }
	gt._enter("shrine")
	if await _up("shrine"):
		check(_press(ov._body, "Walk on") or _says(ov._body, "Walk on"), "the shrine can be left")

	var ck: String = str((Gauntlet.t()["contracts"] as Dictionary).keys()[0])
	r["job"] = { "kind": ck, "offers": [Gauntlet.build_contract(ck, 1, 8), Gauntlet.build_contract(ck, 2, 8), Gauntlet.build_contract(ck, 3, 8)], "votes": {} }
	gt._enter("contract")
	if await _up("contract"):
		check(_slips(ov._body, Side.HELPS) == 3 and _slips(ov._body, Side.HURTS) == 3, "each job says what it pays and what it costs")
		check(_press(ov._body, "Walk away") and sent.back()[0] == "contract", "a job is walked away from")

	r["jobResult"] = { "job": Gauntlet.build_contract(ck, 2, 8), "met": false }
	gt._enter("jobResult")
	if await _up("jobResult"):
		check(_press(ov._body, "Onward"), "a job's end is put away")

	r["fence"] = { "stalls": { "me": { "items": Gauntlet.fence_stock(false), "sold": [] } }, "done": {}, "drafts": {} }
	gt._enter("fence")
	if await _up("fence"):
		check(_picks(ov._body).size() == 3, "the Fence shows three goods")
		check(_press(ov._body, "Leave the Fence"), "the Fence is left")

	r["run"]["pot"] = 4620.0
	r["run"]["roll"] = { "cleared": 14.0, "prevWasBoss": false, "roundsSinceBoss": 2.0 }
	r["run"]["curses"] = { "crushing_depth": 1.0 }
	r["caps"]["me"]["boons"] = { "powder_and_shot": 2.0, "grapeshot": 1.0 }
	r["caps"]["me"]["taken"] = [str(Gauntlet.confluences()[0]["id"])]
	gt._breather()
	if await _up("breather"):
		check(_slips(ov._body, Side.HELPS) == 2, "powers stand on blue")
		check(_slips(ov._body, Side.HURTS) == 1, "curses stand on red")
		check(_slips(ov._body, Side.TOGETHER) == 1, "synergies stand on gold")
		check(_press(ov._body, "Bank it") and sent.back() == ["vote", "bank"], "the pot is banked")
	if await _up("haul"):
		check(_says(ov._body, "Banked at depth"), "the haul says how deep")
		check(_press(ov._body, "Back to the sea"), "and lets you go")
	print("  cards check: ok" if bad == 0 else "  cards check: %d FAILED" % bad)
	quit(0 if bad == 0 else 1)
