extends SceneTree
## SAVED RAID SETUPS (core/raid_setups.gd and the row on Your ship): kept,
## put back with one press, changed, renamed, removed; and what happens when
## someone in one is away or gone, or an item is no longer held.
##
##   godot --headless --path godot/game -s tests/raid_setups_check.gd

var bad: int = 0
var sea: Sea


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _hand(id: float, seat: Variant) -> Dictionary:
	return { "id": id, "card_id": float(Crew.cards()[int(id) % 7]["id"]), "rarity": 2.0, "power": 5.0, "dodge": 5.0, "fortune": 5.0, "effects": [], "xp": 0.0, "voyage_slot": null, "raid_slot": seat, "nickname": "Hand %d" % int(id), "died_at": null, "pending_trait": null, "recruited_at": Js.iso(Clock.now_ms() - id) }


func _seats(db: CaptainStore) -> Dictionary:
	var out: Dictionary = {}
	for c: Dictionary in db.save["crew"]:
		if c.get("raid_slot") != null:
			out[int(c["raid_slot"])] = int(c["id"])
	return out


func _tick(n: int = 6) -> void:
	for i: int in n:
		await process_frame


func _fit() -> FitOut:
	for n: Node in sea._room_layer.get_children():
		if n is GunwharfSheet:
			return (n as GunwharfSheet)._fit
	return null


func _press(words: String) -> void:
	for n: Node in _fit()._side.find_children("", "Button", true, false):
		var t: String = (n as Button).text
		for l: Node in n.find_children("", "Label", true, false):
			t += (l as Label).text
		if t == words:
			(n as Button).pressed.emit()
			await _tick()
			return
	check(false, "there is a \"%s\" to press" % words)


func _init() -> void:
	Captains.dir_override = "user://raid_setups_check"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	sea = main.get_child(main.get_child_count() - 1)
	var s: Session = sea.session
	var db: CaptainStore = s.store
	var p: Dictionary = s.profile()
	p["ship_tier"] = 4.0
	p["equipped_raid_items"] = []
	db.save["crew"] = []
	check(RaidSetups.keep(db, s.uid, -1, "x").has("error"), "an empty ship is not kept")
	db.save["crew"] = [_hand(901.0, 0.0), _hand(902.0, 1.0), _hand(903.0, null), _hand(904.0, null)]
	p["raid_items"] = ["corsair_cannon", "navigators_compass", "krusts_carapace", "chain_shot"]
	p["equipped_raid_items"] = ["corsair_cannon", "navigators_compass"]
	s.act("seeRaidItems", [false])

	# On the ship's screen.
	sea.open_fit()
	await _tick(8)
	await _press("Save this setup")
	(_fit()._side.find_children("", "LineEdit", true, false)[0] as LineEdit).text = "Bosses"
	await _press("Save")
	check(RaidSetups.list(p).size() == 1 and RaidSetups.list(p)[0]["name"] == "Bosses", "the first is kept under its name")
	RulesApi.run(db, s.uid, "assignToRaid", [903.0, 0.0])
	RulesApi.run(db, s.uid, "saveEquippedRaidItems", [["krusts_carapace"]])
	_fit().sheet._paint()
	await _tick()
	await _press("Save as new")
	(_fit()._side.find_children("", "LineEdit", true, false)[0] as LineEdit).text = ""
	await _press("Save")
	check(RaidSetups.list(p).size() == 2 and RaidSetups.list(p)[1]["name"] == "Setup 2", "one with no name is numbered")
	await _press("Bosses")
	check(_seats(db) == { 0: 901, 1: 902 } and p["equipped_raid_items"] == ["corsair_cannon", "navigators_compass"], "one press puts crew and items back (%s %s)" % [_seats(db), p["equipped_raid_items"]])
	await _press("Setup 2")
	check(_seats(db) == { 0: 903, 1: 902 } and p["equipped_raid_items"] == ["krusts_carapace"], "and the other again")
	# Changed, and saved to it.
	RulesApi.run(db, s.uid, "saveEquippedRaidItems", [["krusts_carapace", "chain_shot"]])
	_fit().sheet._paint()
	await _tick()
	await _press("Save changes to Setup 2")
	check((RaidSetups.list(p)[1]["items"] as Array).size() == 2 and RaidSetups.list(p)[1]["name"] == "Setup 2", "a change is saved to it")
	await _press("Rename or remove")
	(_fit()._side.find_children("", "LineEdit", true, false)[0] as LineEdit).text = "Long runs and more"
	await _press("Rename")
	check(RaidSetups.list(p)[1]["name"] == "Long runs and", "renamed, no longer than it may be (%s)" % RaidSetups.list(p)[1]["name"])
	await _press("Rename or remove")
	check(_fit().step_back() and _fit()._naming == "", "Esc leaves the naming")
	# Pointing changes nothing.
	var was: String = JSON.stringify(db.save)
	for n: Node in _fit()._side.find_children("", "Button", true, false):
		if (n as Button).text == "Bosses":
			(n as Button).mouse_entered.emit()
	check(JSON.stringify(db.save) == was and _fit()._told.text.contains("Hand 901"), "pointing only says who comes (%s)" % _fit()._told.text)

	# Away, gone, forged away.
	db.save["trawls"] = [{ "crew_id": 902.0 }]
	for c: Dictionary in db.save["crew"]:
		if c["id"] == 902.0:
			c["raid_slot"] = null
	db.save["crew"] = (db.save["crew"] as Array).filter(func(c: Dictionary) -> bool: return c["id"] != 901.0)
	p["raid_items"] = ["corsair_cannon", "krusts_carapace", "chain_shot"]
	var r: Dictionary = RaidSetups.use(db, s.uid, 0)
	check(r.get("ok") == true and (r["left"] as Array).size() == 3, "three left out, each said (%s)" % str(r.get("left")))
	check(_seats(db) == {} and p["equipped_raid_items"] == ["corsair_cannon"], "the rest goes on")
	db.save["trawls"] = []
	# A right hand and a second hand changing places.
	db.save["crew"] = [_hand(901.0, 1.0), _hand(902.0, 0.0)]
	RaidSetups.use(db, s.uid, 0)
	check(_seats(db) == { 0: 901, 1: 902 }, "two who changed places change back (%s)" % str(_seats(db)))
	# No more than MOST; removed.
	RaidSetups.keep(db, s.uid, -1, "a")
	RaidSetups.keep(db, s.uid, -1, "b")
	check(RaidSetups.list(p).size() == RaidSetups.MOST and RaidSetups.keep(db, s.uid, -1, "c").has("error"), "four at most")
	RaidSetups.remove(db, s.uid, 0)
	check(RaidSetups.list(p).size() == 3 and RaidSetups.last_used(p) == -1, "one removed")
	check(RaidSetups.use(db, s.uid, 9).has("error"), "one that is gone says so")
	print("  raid setups check: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(0 if bad == 0 else 1)
