extends SceneTree
## WHAT TO DO ABOUT IT (game/next_step.gd): in the real sea, a full hold names
## the buyer of that water and puts them first on the compass; an empty bait
## tin says where bait is sold; and the shut Sea Gate says the next thing to
## do in each of its cases, on the water and from the chart.
##   godot --headless --path godot/game -s tests/next_step_check.gd

const SeaPorts = preload("res://game/sea_ports.gd")

var bad: int = 0
var sea: Sea = null


func check(ok: bool, what: String) -> void:
	print("  %s: %s" % ["ok" if ok else "FAILED", what])
	if not ok:
		bad += 1


func _hand(id: float, seat: Variant) -> Dictionary:
	return { "id": id, "card_id": Rules.data()["crewCards"][int(id)]["id"] if Rules.data().has("crewCards") else id, "rarity": 2.0, "power": 10.0, "dodge": 40.0, "fortune": 30.0, "effects": [],
		"pending_trait": null, "voyage_slot": null, "raid_slot": seat, "xp": 0.0, "nickname": null, "recruited_at": "2026-10-01T00:00:00.000Z", "died_at": null }


func _at_gate(crew: Array, port: String, words: Array, what: String) -> void:
	sea.session.store.save["crew"] = crew
	SeaPorts.open_sea_gate(sea)
	var g: Dictionary = NextStep.gate(sea.session.store, sea.session.uid)
	check(North.gate_open == (port == ""), "%s: the gate is %s" % [what, "open" if port == "" else "shut"])
	check(str(g.get("port", "")) == port, "%s: sent to %s" % [what, port])
	for w: String in words:
		check(w in str(g.get("line", "")), "%s: says %s" % [what, w])


func _init() -> void:
	Captains.dir_override = "user://next_step_captains"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	sea = main.get_child(main.get_child_count() - 1)
	var hud: FishingHud = sea._hud
	var save: Dictionary = sea.session.store.save
	var p: Dictionary = sea.session.profile()
	# The first crossing each way says why the boat changed; no later one does.
	sea._boat.position = Vector2(North.GATE_X, North.seam_y(North.GATE_X) + 600.0)
	for i: int in 4:
		await process_frame
	for go: int in 2:
		for y: float in [-600.0, 600.0]:
			sea._boat.position = Vector2(North.GATE_X, North.seam_y(North.GATE_X) + y)
			for i: int in 4:
				await process_frame
			var said: String = "northern seas need" if y < 0.0 else "southern seas need"
			var told: bool = hud._side_banner.get_children().any(func(c: Node) -> bool: return c is Label and said in (c as Label).text)
			check(sea._boat.on_ship == (y < 0.0) and told == (go == 0), "crossing %d %s: %s" % [go + 1, "north" if y < 0.0 else "south", "says why" if go == 0 else "says no more"])
	# Every water has a buyer to name.
	for w: Dictionary in Chart.WATERS:
		check(" buys fish out here" in NextStep.full_hold(str(w["id"])), "%s has a buyer to name" % w["id"])
	# The cast button: no bait, then a full hold.
	sea._boat.position = Vector2(0, 2600)
	for i: int in 5:
		await process_frame
	check(hud.water.get("id", "") == "shallows", "she lies in the shallows")
	save["bait"] = {}
	save["hold"] = {}
	hud._update_action()
	check(hud._action.text == "No bait" and "Tackle Shop" in hud._blocked.text, "no bait: %s" % hud._blocked.text)
	# The day's free worms: the tip points at them, once a sunrise.
	p["doubloons"] = 0.0
	p["last_worm_claim"] = null
	hud._update_action()
	check("20 free worms" in hud._blocked.text, "stranded: %s" % hud._blocked.text)
	var got: Dictionary = await sea.session.act("claimWorms", [])
	check(not got.has("error") and Js.num(save["bait"].get("worm")) == 20.0 and p["doubloons"] == 0.0, "twenty worms, and nothing paid")
	got = await sea.session.act("claimWorms", [])
	check(got.has("error") and Js.num(save["bait"].get("worm")) == 20.0, "not twice in one day")
	var rise: float = Clock.now_ms() + Harbour.worms_in()
	check(SeaClock.time_label(rise + 1000.0).begins_with("6:0"), "the next are out at sunrise (%s)" % SeaClock.time_label(rise + 1000.0))
	Clock.install(func() -> float: return rise - 1000.0)
	check(not Harbour.worms_ready(p), "not a moment before")
	Clock.install(func() -> float: return rise + 1000.0)
	check(Harbour.worms_ready(p) and not (await sea.session.act("claimWorms", [])).has("error"), "and then they are")
	save["bait"] = { "worm": 5.0 }
	save["hold"] = { "1": 9999.0 }
	hud._update_action()
	check(hud._action.text == "Hold full" and "Sandy Sole" in hud._blocked.text and "The Mainland" in hud._blocked.text, "full: %s" % hud._blocked.text)
	var m: Array = sea._compass._gather()
	check(m.any(func(x: Dictionary) -> bool: return x["id"] == "buyer:shallows"), "and the buyer is on the compass")
	save["hold"] = {}
	hud._update_action()
	check(hud._blocked.text == "", "an empty hold says nothing")
	# The gate.
	_at_gate([], "crew_hall", ["Crew Hall", "Gunwharf"], "no crew")
	sea._boat.position = Vector2(0, North.SEA_GATE.y + 700.0)
	m = sea._compass._gather()
	check(m.any(func(x: Dictionary) -> bool: return x["id"] == "port:crew_hall" and x["sub"] == "hire a crew"), "the compass marks the Crew Hall")
	sea._gate_note_t = -99.0
	SeaPorts.held_at_gate(sea)
	# (The first crossing's tip, above, still has the sky: it makes way.)
	var by: int = Time.get_ticks_msec() + 6000
	while not "Crew Hall" in hud._notes._toast.text and Time.get_ticks_msec() < by:
		await process_frame
	check(hud._notes._toast != null and "Crew Hall" in hud._notes._toast.text, "held at the gate, she hears it")
	p["fishing_xp"] = 5.0e7
	check("Crew Hall" in sea._course._no_way(Vector2(0, North.SEA_GATE.y - 3000.0)), "and from the chart too")
	_at_gate([_hand(1.0, null)], "gunwharf", ["raid party", "Gunwharf"], "crew, none seated")
	_at_gate([_hand(1.0, 1.0)], "gunwharf", ["right hand"], "the first seat empty")
	save["trawls"] = [{ "crew_id": 1.0 }]
	_at_gate([_hand(1.0, null)], "crew_hall", ["away"], "all of them away")
	save["trawls"] = []
	_at_gate([_hand(1.0, 0.0)], "", [], "seated")
	# The chart calls a new captain until it is opened, and never again.
	p["fishing_xp"] = 0.0
	sea._boat.position = Vector2(0, 2600)
	hud._call_t = 0.0
	Prefs.set_value(FishingHud.chart_key(sea.session.uid), false)
	hud._chart_step(1.0)
	check(not hud._chart_call.visible, "the chart does not call at once")
	hud._chart_step(FishingHud.CALL_AFTER)
	check(hud._chart_call.visible and hud._chart_btn.gold > 0.0, "it calls a new captain")
	sea._open_chart()
	check(sea._chart != null and sea._chart._first, "the first opening draws back to the whole sea")
	hud._chart_step(0.1)
	check(not hud._chart_call.visible and hud._chart_btn.gold == 0.0, "opened, it stops")
	sea._chart.closed.emit()
	await process_frame
	sea._open_chart()
	check(not sea._chart._first, "and the second opening is the usual one")
	Prefs.set_value(FishingHud.chart_key(sea.session.uid), false)
	hud._call_t = 0.0
	p["fishing_xp"] = 5.0e7
	hud._chart_step(FishingHud.CALL_AFTER + 1.0)
	check(not hud._chart_call.visible, "a seasoned captain is never called")
	# The short refusals say more; anything else is left as it is.
	check("market" in NextStep.fuller("Not enough doubloons") and NextStep.fuller("Not enough doubloons.") == NextStep.fuller("Not enough doubloons"), "short of coin says where coin is")
	check(NextStep.fuller("The tide took it.") == "The tide took it.", "other words are left alone")
	Clock.install(Callable())
	print("NEXT STEP: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(0 if bad == 0 else 1)
