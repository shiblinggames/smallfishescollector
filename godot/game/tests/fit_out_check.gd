extends SceneTree
## YOUR SHIP, ANYWHERE AT SEA (Godot port): what each raid item is for, one on
## for another in words, the new ones marked and called, the Ship button's
## screen without the yard, a new item to an empty mount or in hand.
##
##   godot --headless --path godot/game -s tests/fit_out_check.gd

var bad: int = 0
var sea: Sea


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _tick(n: int = 4) -> void:
	for i: int in n:
		await process_frame


func _sheet() -> GunwharfSheet:
	for n: Node in sea._room_layer.get_children():
		if n is GunwharfSheet and not n.is_queued_for_deletion() and not Motion.closing(n):
			return n
	return null


func _shut() -> void:
	var g: GunwharfSheet = _sheet()
	if g != null:
		g.close()
	await create_timer(0.6).timeout


func _init() -> void:
	Captains.dir_override = "user://fit_out_check"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	# The rules.
	for it: Dictionary in Rules.data()["raidItems"]:
		if it["id"] == "borrowed_jaw":
			continue
		check(not Armory.kinds(it["id"]).is_empty(), "%s is for something" % it["id"])
		check(not Forge.brief(it["id"]).is_empty(), "%s says what it does" % it["id"])
		var same: Array = Forge.swap([it["id"]], it["id"], {})
		check(same[0].filter(func(t: String) -> bool: return not t.contains("order")).is_empty(), "%s for itself gains nothing (%s)" % [it["id"], same])
	var d: Array = Forge.swap(["corsair_cannon"], "corsair_prime_cannon", {})
	check(d[0].size() == 1 and str(d[0][0]).contains("was +10%") and d[1].is_empty(), "the better cannon says both numbers (%s)" % str(d))
	d = Forge.swap(["corsair_prime_cannon"], "krusts_carapace", {})
	check(d[0].size() == 1 and d[1].size() == 1, "one gained, one lost (%s)" % str(d))
	# On the sea.
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	sea = main.get_child(main.get_child_count() - 1)
	var p: Dictionary = sea.session.profile()
	check(p.get("raid_items_seen") != null and Armory.unseen(p).is_empty(), "what a save already holds is not news")
	p["ship_tier"] = 4.0
	var n: int = Armory.slots(p)
	p["raid_items"] = ["corsair_cannon"]
	p["equipped_raid_items"] = []
	sea.session.act("seeRaidItems", [false])
	sea._fit_call._count = 1
	p["raid_items"] = ["corsair_cannon", "krusts_carapace"]
	check(Armory.unseen(p) == ["krusts_carapace"], "a new one is new")
	sea._hud.refresh()
	check(sea._hud._ship_dot.get_meta("on") == true, "the Ship button has its dot")
	for i: int in 200:
		await process_frame
		if sea._fit_call.holder != null:
			break
	if sea._fit_call._free_now():
		check(sea._fit_call.holder != null, "and it is called on the water")
	else:
		print("  (the sea was busy: phase %s)" % sea._hud.phase)
		check(false, "the sea free to call")
	sea._fit_call.away()
	sea.open_fit("krusts_carapace")
	await _tick(8)
	var g: GunwharfSheet = _sheet()
	check(g != null and g._fit != null and g._tabs().is_empty(), "the Ship button's screen, no yard")
	check(g._fit.open == "item:0", "straight to the empty mount (%s)" % g._fit.open)
	check(g._fit._in_hold()[0] == "krusts_carapace", "the new one first")
	g._fit._do("saveEquippedRaidItems", [g._fit._with("krusts_carapace")[0]], Sound.clunk)
	await _tick()
	check(p["equipped_raid_items"] == ["krusts_carapace"], "it goes on (%s)" % str(p["equipped_raid_items"]))
	await _shut()
	check(Armory.unseen(p).is_empty(), "looked at, not new")
	# Every mount taken: in hand.
	var full: Array = ["krusts_carapace", "corsair_cannon", "navigators_compass", "war_drum", "gunners_sight", "chain_shot"].slice(0, n)
	p["raid_items"] = full + ["incendiary_cannonball"]
	p["equipped_raid_items"] = full.duplicate()
	sea.open_fit("incendiary_cannonball")
	await _tick(8)
	g = _sheet()
	check(g._fit.hand == "incendiary_cannonball" and g._fit.open == "", "all mounts taken: in hand (%s)" % g._fit.open)
	(g._fit._spots["item:0"] as Button).mouse_entered.emit()
	check(g._fit._told.text.contains("comes off") and g._fit._told.text.contains("gain"), "over a mount it says what changes (%s)" % g._fit._told.text)
	(g._fit._spots["item:0"] as Button).pressed.emit()
	await _tick()
	check(p["equipped_raid_items"].has("incendiary_cannonball") and not p["equipped_raid_items"].has("krusts_carapace") and p["equipped_raid_items"].size() == n, "pressed, it swaps (%s)" % str(p["equipped_raid_items"]))
	check(g._fit.hand == "", "and the hand is empty")
	await _shut()
	# A rod come by out here is offered, and goes in hand.
	p["rod_tier"] = 0.0
	sea.session.store.rod_give(sea.session.uid, "reefguard")
	for i: int in 200:
		await process_frame
		if sea._fit_call.holder != null:
			break
	check(sea._fit_call.holder != null, "a new rod is called")
	if sea._fit_call.holder != null:
		for b: Node in sea._fit_call.holder.find_children("", "Button", true, false):
			if (b as Button).text == "Use it" or b.find_children("", "Label", true, false).any(func(l: Node) -> bool: return (l as Label).text == "Use it"):
				(b as Button).pressed.emit()
				break
	await _tick()
	check(Js.num(p.get("rod_tier")) == 3.0, "and used at a press")
	print("  fit out check: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(0 if bad == 0 else 1)
