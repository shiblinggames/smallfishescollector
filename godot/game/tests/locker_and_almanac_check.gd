extends SceneTree
## THE LOCKER AND THE ALMANAC, PRESSED (Godot port): every tab and page on a
## captain with things to wear, fish aboard, crates, orders and a book half
## filled. It presses what a captain presses and checks what came of it; the
## rules themselves are other files'.
##
##   godot --headless --path godot/game -s tests/locker_and_almanac_check.gd

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://locker_and_almanac_check"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	var s: Session = sea.session
	var p: Dictionary = s.profile()
	var now: float = Clock.now_ms()
	p["doubloons"] = 1000.0
	p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[90])
	p["unlocked_hats"] = ["golden"]
	p["unlocked_boats"] = ["oak"]
	p["unlocked_pets"] = ["parrot_red"]
	p["crate_stash"] = { "wooden": 1.0 }
	s.save["bait"]["chum"] = 5.0
	var shallow: Array = (s.save["species"] as Array).filter(func(f: Dictionary) -> bool: return f["habitat"] == "shallows")
	for f: Dictionary in shallow:
		s.save["lifetime"][Js.key(f["id"])] = { "n": 2.0, "first": Js.iso(now), "last": Js.iso(now) }
		s.save["collection"][Js.key(f["id"])] = { "catch_count": 2.0, "first_caught_at": Js.iso(now), "last_caught_at": Js.iso(now) }
	s.save["hold"] = { Js.key(shallow[0]["id"]): 3.0 }

	# ── Every boat can be had: from a crate that really gives it, or earned ──
	var given: Dictionary = {}
	for i: int in 40000:
		var got: Dictionary = CrateLoot.roll(["wooden", "metal", "gold", "diamond", "ancient"][i % 5], { "skins": [], "boats": [], "hats": [] })["outcome"]
		if got["kind"] == "cosmetic" and got["entry"]["kind"] == "boat":
			given[got["entry"]["id"]] = true
			check(Skipper.tex(got["entry"]["imageUrl"]) != null, "%s has its picture" % got["entry"]["name"])
	for b: Dictionary in Rules.data()["boats"]:
		check(given.has(b["id"]) != (b.get("gate") != null), "the %s boat can be had, one way" % b["name"])
		check(b.get("gemPrice") == null, "the %s boat has no gem price" % b["name"])

	# ── The Locker ──
	sea._open_locker("loadout", "")
	await _wait()
	var lk: Locker = sea._locker
	# The whole rig is on the page, each piece saying what it does.
	p["hook_tier"] = 1.0
	p["reel_tier"] = 1.0
	s.store.rod_give(s.uid, "driftwood")
	lk._show_tab("loadout")
	await _wait()
	for w: String in ["Hook", "Reel", "Line", "Special", "Bronze Hook", "Spinning Reel", "+3° catch zone", "6% slower needle"]:
		check(_says(lk, w), "the rig says \"%s\"" % w)
	check(_says(lk, "+8° catch zone"), "a rod says what it does on its tile")
	var drift: Array = Locker.LockerLoadout.options(s, "rod").filter(func(o: Array) -> bool: return o[0] == 1.0)[0]
	Locker.LockerLoadout.try_on(lk, drift)
	check(_says(lk, "now none"), "and what it changes against yours")
	# What is still to find is there, counted, unnamed, and never worn.
	check(_says(lk, "Your rods  2 of %d" % (Rules.data()["rods"] as Array).size()) and _says(lk, "???"), "the rods still to find are counted and hidden")
	check(not _says(lk, "Galaxy Rod"), "and not named")
	for sl: String in ["rod", "skin", "hat", "boat", "pet", "special"]:
		var gone: Array = Locker.LockerLoadout.missing(s, sl)
		check(not gone.is_empty(), "there are more to find for %s" % sl)
		for o: Array in gone:
			check(o[1] == "???" and str(o[5]) != "" and Locker.LockerLoadout.art_of(s, o) != null, "%s %s is hidden, drawn and says how it comes" % [sl, o[0]])
	check(not Locker.LockerLoadout.missing(s, "special").any(func(o: Array) -> bool: return o[0] == "anglers_patience"), "the Eye is not given away")
	await _press(lk, "???")
	check(Js.num(p.get("rod_tier")) == 0.0 and _says(lk, "Tackle Shop sells this one"), "pressed, it only says how it comes")
	await _press(lk, "Driftwood Staff")
	check(Js.num(p.get("rod_tier")) == 1.0, "a rod goes in hand")
	Locker.LockerLoadout.try_on(lk, Locker.LockerLoadout.options(s, "rod")[0])
	check(_says(lk, "None") and _says(lk, "now +8°"), "a worse one says what is lost")
	for r: Array in [["Hook", str(Rules.data()["hooks"][2]["name"])], ["Reel", str(Rules.data()["reels"][2]["name"])], ["Line", str(Rules.data()["lines"][1]["name"])]]:
		await _press(lk, r[0])
		check(_says(lk, r[1]), "the next %s is named" % r[0])
		await _press(lk, r[1])
	await _press(lk, "Special")
	check(_says(lk, "No special"), "nothing in the special's slot")
	await _press(lk, "Looks")
	await _press(lk, "Hat")
	await _press(lk, "Golden")
	check(p.get("equipped_hat") == "golden", "a hat is worn")
	await _press(lk, "No hat")
	check(p.get("equipped_hat") == null and _says(lk, "No hat"), "and taken off")
	await _press(lk, "Pet")
	await _press(lk, str(Skipper._find("pets", "parrot_red")["name"]))
	check(p.get("equipped_pet") == "parrot_red", "a pet comes aboard")
	await _press(lk, "Your rig")
	check(lk.slot == "rod", "back to the rig, back to the rod")
	await _press(lk, "Bait")
	await _press(lk, str(Rules.bait("chum")["name"]))
	check(sea._hud._bait == "chum" and _says(lk, "faster bites"), "a bait goes on, and what it does is said")
	await _press(lk, "Boat")
	await _press(lk, str(Skipper._find("boats", "oak")["name"]))
	check(p.get("equipped_boat") == "oak", "a hull is worn")
	check(_says(lk, "Boats  "), "the boats are counted")
	check(await _wears_ice(s, p), "a hull earned by level can be worn once it is earned")
	await _press(lk, "Lantern")
	check(_says(lk, "The Shipyard fits the next"), "a fitting says how the next one comes")
	await _press(lk, "Hold")
	check(_says(lk, "3 of "), "the hold is counted")
	await _press(lk, str(shallow[0]["name"]))
	check(_says(lk, "for all of them"), "a fish says what it fetches")
	await _press(lk, "The whole hold")
	if _has(lk, "Quick sell"):
		await _press(lk, "Quick sell")
		check((s.save["hold"] as Dictionary).is_empty() and Js.num(p["doubloons"]) > 1000.0 and _says(lk, "Empty"), "the hold is sold from here")
	await _press(lk, "Crates")
	check(_says(lk, "Wooden Crate") and _says(lk, "bring a pet too"), "a crate says its odds")
	await _press(lk, "Open one")
	check(lk._opening and Js.num(Js.obj(p["crate_stash"]).get("wooden")) == 0.0, "a crate is opened")
	var cs: Array = sea._boat.get_parent().get_children().filter(func(n: Node) -> bool: return n is CrateSurface)
	await create_timer(1.5).timeout
	check(cs.size() == 1 and is_instance_valid(cs[0]) and (cs[0] as CanvasItem).modulate.a > 0.9, "and it can be seen on the water")
	# A rare one waits for its button.
	await _until(func() -> bool:
		for ok: Node in get_nodes_in_group("crate_ok"):
			(ok as BaseButton).pressed.emit()
		return not lk._opening, 30000)
	await _wait()
	check(not lk._opening and _says(lk, "None stowed"), "and when it is done the page is back")
	s.act("ordersState", [])
	var o: Dictionary = Orders.state(s.store, s.uid)
	var od: Dictionary = p["orders"]
	od["p"] = (o["orders"] as Array).map(func(x: Dictionary) -> float: return float(x["target"]))
	await _press(lk, "Orders")
	for i: int in 3:
		await _press(lk, "Claim it")
	check(((p["orders"] as Dictionary)["claimed"] as Array) == [true, true, true], "three orders are claimed, one after the other")
	await _press(lk, "Sweep it")
	check(int(Orders.state(s.store, s.uid)["board"]) == int(o["board"]) + 1 and _says(lk, "stowed with your crates"), "the board is swept for a crate")

	# ── The Almanac ──
	await _press(lk, "Log")
	var al: Almanac = lk._almanac
	check(al != null and not lk._field.visible, "the Log is the Almanac, on a page of its own")
	await _press(al, "The Shallows")
	await _press(al, "Claim ")
	check(p.get("zone_shallows_rewarded") == true, "a charted water pays")
	await _press(al, "Prestige 1")
	check(Js.num(Js.obj(p.get("prestige_levels")).get("shallows")) == 0.0, "prestige only asks")
	await _press(al, "Not yet")
	await _press(al, "Prestige 1")
	await _press(al, "Yes, wipe it")
	check(Js.num(Js.obj(p.get("prestige_levels")).get("shallows")) == 1.0, "and is done when it is meant")
	for vw: Array in Almanac.VIEWS:
		await _press(al, vw[1])
	check(al._view == "date", "every order of the book opens")
	# The Long Vigil: one giant landed, the finale cleared.
	p["ancient_catches"] = [143.0]
	await _press(al, "Giants")
	al._d["ancientCatches"] = [143.0]
	al._paint()
	check(not _says(al, str(s.store.species(144.0)["name"])), "a giant not landed is not named")
	s.act("seeSighting", ["turtle"])
	await _press(al, "Sightings")
	check(_says(al, "Sea Turtle") and _bar(al, "Seen") == [1.0, float(Sightings.LIST.size())], "an animal seen is in the book")
	p["finds"] = { str(Finds.list()[0]["id"]): { "read": [Js.iso(now)], "last": "", "part": 0 } }
	await _press(al, "Stories")
	await _press(al, str(Finds.list()[0]["parts"][0]["title"]))
	check(al.get_child_count() > 3, "a part of a story is read again")
	for n: Node in al.get_children():
		if n.has_method("close") and n != al:
			n.call("close")
	await _press(al, "Pets")
	check(_says(al, "of the pets that turn up"), "a pet says how often it turns up")
	await _press(al, "Stats")
	for t: String in ["The ledger", "Most caught", "Crates opened", "Bait used", "The career"]:
		await _press(al, t)
	check(_says(al, "kinds of fish charted"), "the record is there")
	await _press(al, "The Locker")
	check(lk.tab == "loadout" and lk._almanac == null and lk._field.visible, "back to the Locker")
	check(p.get("almanac_viewed_at") != null, "the book is stamped read")
	var lk_id: int = lk.get_instance_id()
	lk.close()
	await _until(func() -> bool: return not is_instance_id_valid(lk_id))
	check(not is_instance_id_valid(lk_id) and sea._locker == null and sea.stage == null, "the Locker closes and the sea is as it was")
	print("locker and almanac ok" if bad == 0 else "locker and almanac: %d FAILED" % bad)
	main.queue_free()
	await _wait(3)
	quit(1 if bad > 0 else 0)


## The Ice hull comes at Fishing 75, and nothing else ever hands it over.
func _wears_ice(s: Session, p: Dictionary) -> bool:
	var there: bool = Locker.LockerLoadout.options(s, "boat").any(func(o: Array) -> bool: return o[0] == "ice")
	var r: Dictionary = await Locker.LockerLoadout.equip(s, "boat", "ice")
	return there and not r.has("error") and p.get("equipped_boat") == "ice"


## Until this is so, or ten seconds have gone.
func _until(done: Callable, ms: int = 10000) -> void:
	var end: int = Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end and not done.call():
		await process_frame


func _has(menu: Node, words: String) -> bool:
	return menu.find_children("", "Button", true, false).any(func(b: Node) -> bool: return (b as Button).text.begins_with(words))


## A bar of this (Side.Climb draws its own words): how far along, or null.
func _bar(menu: Node, what: String) -> Variant:
	for n: Node in menu.find_children("", "Control", true, false):
		if n is Side.Climb and (n as Side.Climb).what == what:
			return [(n as Side.Climb).have, (n as Side.Climb).want]
	return null


func _wait(n: int = 4) -> void:
	for f: int in n:
		await process_frame


## Press the first button that says this (its own words, or a label on it);
## the words must start with it.
func _press(menu: Node, words: String) -> void:
	for n: Node in menu.find_children("", "Button", true, false):
		var b: Button = n
		var hit: bool = b.text.begins_with(words)
		for l: Node in b.find_children("", "Label", true, false):
			hit = hit or (l as Label).text.begins_with(words)
		if hit:
			check(not b.disabled, "\"%s\" can be pressed" % words)
			b.pressed.emit()
			await _wait()
			return
	check(false, "there is a \"%s\" to press" % words)


func _says(menu: Node, words: String) -> bool:
	for l: Node in menu.find_children("", "Label", true, false):
		if (l as Label).text.contains(words):
			return true
	return menu.find_children("", "Button", true, false).any(func(b: Node) -> bool: return (b as Button).text.contains(words))
