extends SceneTree
## THE SMITHY AT HOME (core/forge.gd, HomeWorks.hunts): the spares broken down
## in one press, what never goes, the Forge opened from home, and the raids that
## drop what is pinned.

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://smithy_check_captains"
	root.size = Vector2i(1600, 900)
	await process_frame
	var made: Dictionary = Captains.create(Captains.new_id())
	var s: Session = Session.new(made["save"], made["carried"])
	var db: CaptainStore = s.store
	var uid: String = s.uid
	var p: Dictionary = s.profile()
	p["home_seen"] = true
	var home: Callable = func(lv: float) -> void:
		db.save["homestead"] = { "house": 3.0, "yards": { "smithy": { "level": lv } } }
	var fill: Callable = func() -> void:
		p["raid_items"] = ["gunners_sight", "reinforced_hull", "reinforced_hull", "war_drum", "war_drum", "war_drum", "corsair_prime_cannon", "corsair_prime_cannon"]
		p["equipped_raid_items"] = ["war_drum", "war_drum"]
		p["raid_item_grades"] = { "corsair_prime_cannon": 1.0 }
		p["forge_scrap"] = 0.0
	var worth: Callable = func(id: String) -> float: return Forge.scrap_in(p, id)

	# ── Every spare at once ──
	fill.call()
	home.call(0.0)
	check(Forge.break_spares(db, uid).has("error") and Forge.keep_item(db, uid, "war_drum").has("error"), "not without the Smithy")
	home.call(1.0)
	var ids: Array = Forge.spares(db, uid).map(func(o: Dictionary) -> Array: return [o["id"], o["n"]])
	check(ids.size() == 3 and ids.has(["reinforced_hull", 1]) and ids.has(["war_drum", 1]) and ids.has(["corsair_prime_cannon", 1]), "one of each stays, and all that are mounted (%s)" % [ids])
	check(Forge.keep_item(db, uid, "corsair_prime_cannon").get("kept") == true, "kept")
	var r: Dictionary = Forge.break_spares(db, uid)
	var due: float = worth.call("reinforced_hull") + worth.call("war_drum")
	check(r.get("broke") == 2.0 and r.get("scrap") == due and Js.num(p["forge_scrap"]) == due, "two broken down, half the scrap without the Forge (%s)" % r)
	var held: Dictionary = Forge.counts(p["raid_items"])
	check(held == { "gunners_sight": 1, "reinforced_hull": 1, "war_drum": 2, "corsair_prime_cannon": 2 }, "nothing else goes (%s)" % held)
	check(p["equipped_raid_items"] == ["war_drum", "war_drum"] and Forge.grade_of(p, "corsair_prime_cannon") == 1, "the ship and the grades are as they were")
	check(Forge.break_spares(db, uid).has("error"), "then there is nothing spare")
	r = Forge.break_spares(db, uid, "corsair_prime_cannon")
	check(r.get("broke") == 1.0 and Forge.grade_of(p, "corsair_prime_cannon") == 1, "a kept one goes when it is picked by hand, and the best stays")
	fill.call()
	p["kept_items"] = []
	p["gauntlet_upgrades"] = ["forge"]
	r = Forge.break_spares(db, uid)
	check(r["scrap"] == Forge.SALVAGE["legendary"] + worth.call("reinforced_hull") + worth.call("war_drum") and r["scrap"] > due, "all the scrap once the Forge is theirs")

	# ── Pins ──
	home.call(2.0)
	check(HomeWorks.want(db, uid, "item:war_drum").has("error"), "no pins yet, sailing alone")
	home.call(3.0)
	check(HomeWorks.want(db, uid, "item:war_drum").get("ok") == true and HomeWorks.want(db, uid, "item:krusts_carapace").get("ok") == true, "pinned")
	check(HomeWorks.hunts(db, uid, "the_quartermaster") == ["war_drum"] and HomeWorks.hunts(db, uid, "captain_krust_challenge") == ["krusts_carapace"], "and the raids that drop them, the Challenge too")
	check(HomeWorks.hunts(db, uid, "the_throne").is_empty() and HomeWorks.hunts(db, uid, "").is_empty(), "no others")
	home.call(2.0)
	check(HomeWorks.hunts(db, uid, "the_quartermaster").is_empty(), "only with the Smithy at 3")

	# ── The page, and the Forge opened from it ──
	fill.call()
	var room: HomesteadRoom = HomesteadRoom.new()
	room.session = s
	root.add_child(room)
	for f: int in 6:
		await process_frame
	room._tab = "smithy"
	room._paint()
	await process_frame
	check(await _press(room, "Break down all 3"), "the button for the lot")
	check(Forge.spares(db, uid).size() == 3, "asked twice, since it is for good")
	check(await _press(room, "They're gone for good"), "asked")
	check(Forge.spares(db, uid).is_empty(), "and done")
	check(await _press(room, "Open the Forge"), "the Forge is there")
	var fb: ForgeBench = null
	for n: Node in root.get_children():
		if n is ForgeBench:
			fb = n
	check(fb != null and not room.visible, "opened over home")
	if fb != null:
		fb.close()
		check(room.visible, "and home is back when it closes")
	room.close()
	for f: int in 30:
		await process_frame
	print("smithy_check: %s" % ("ok" if bad == 0 else "%d wrong" % bad))
	quit(0 if bad == 0 else 1)


## The first button whose words begin so.
func _press(on: Node, t: String) -> bool:
	for n: Node in on.find_children("*", "Button", true, false):
		var b: Button = n
		if b.is_queued_for_deletion() or b.disabled:
			continue
		var said: String = b.text + " " + " ".join(PackedStringArray(b.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)))
		if b.get("words") is String:
			said += b.get("words")
		if said.strip_edges().begins_with(t):
			b.pressed.emit()
			for f: int in 6:
				await process_frame
			return true
	return false
