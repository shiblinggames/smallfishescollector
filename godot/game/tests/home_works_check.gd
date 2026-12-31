extends SceneTree
## THE CREW'S HOMESTEAD (core/home_works.gd; Kong, 2026-12-28), in one process:
## a Charter of three brings a cottage and a longhouse's goods a load at a
## time, each part opens at its share, the last press takes the coin and hands
## out keepsakes, and what each house gives is really given; then a solo
## captain doing the same as a crew of one; and every page pressed through.
##
##   godot --headless --path godot/game -s tests/home_works_check.gd

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func fish_of(s: Session, water: String, n: float) -> float:
	for f: Dictionary in s.store.save["species"]:
		if f["habitat"] == water and Js.num(f.get("sell_value")) > 0.0:
			s.store.save["hold"][Js.key(f["id"])] = n
			return float(f["id"])
	return 0.0


func rare_of(s: Session, water: String, n: float) -> float:
	for f: Dictionary in s.store.save["species"]:
		if f["habitat"] == water and Js.num(f.get("bite_rarity")) >= 5.0:
			s.store.save["hold"][Js.key(f["id"])] = n
			return float(f["id"])
	return 0.0


func hand(id: float, rarity: float) -> Dictionary:
	return { "id": id, "card_id": float(Crew.cards()[int(id) % 7]["id"]), "rarity": rarity, "power": 5.0, "dodge": 5.0, "fortune": 5.0, "effects": [], "xp": 0.0, "voyage_slot": null, "raid_slot": null, "nickname": null, "died_at": null, "pending_trait": null }


## Everything the next house still wants, from two captains.
func fill_all(c: Charter, a: Session, b: Session) -> void:
	var clock_ms: float = Clock.now_ms()
	var n: int = 0
	for good: String in Js.obj(HomeWorks.plan(a.store)["goods"]):
		while HomeWorks.left(a.store, good) > 0 and n < 60:
			n += 1
			var which: Variant = null
			if good.begins_with("fish:"):
				which = fish_of(a, HomeWorks.water_of(good), 200.0)
			elif good.begins_with("rare:"):
				which = rare_of(a, HomeWorks.water_of(good), 9.0)
			elif good == "scrap":
				a.profile()["forge_scrap"] = 999.0
			elif good.begins_with("hand:"):
				which = 1000.0 + n
				b.store.save["crew"] = Js.list(b.store.save.get("crew")) + [hand(which, 4.0)]
			elif good != "coin":
				a.profile()[good] = 999.0
			var r: Dictionary = await c.run(b if good.begins_with("hand:") else a, "homesteadBring", [good, 9999999.0, which])
			check(r.has("ok"), "%s goes in (%s)" % [good, r])
	Clock.install(func() -> float: return clock_ms + SeaClock.CYCLE_MS * 4.0)


func _init() -> void:
	Captains.dir_override = "user://home_check_captains"
	Charter.dir_override = "user://home_check_charters"
	for d: String in [Captains.dir_override, Charter.dir_override]:
		if DirAccess.dir_exists_absolute(d):
			for f: String in DirAccess.get_files_at(d):
				DirAccess.remove_absolute("%s/%s" % [d, f])
	await process_frame
	var clock: Array = [1.8e12]
	Clock.install(func() -> float: return clock[0])
	var c: Charter = Charter.found("The House Test", false, "a", "Anna")
	var a: Session = c.session_for("a")
	var b: Session = c.add_member("b", "Ben")
	c.set_sail()

	# ── What it needs ──
	check(HomeWorks.need(a.store, "timber") == 18 and HomeWorks.cost(a.store) == 18000.0, "a crew of two needs six tenths")
	check((await c.run(a, "homesteadBuild", [])).has("error"), "nothing brought, no cottage")
	check((await c.run(a, "homesteadBring", ["timber", 5.0])).has("error"), "she has no timber")
	check((await c.run(a, "homesteadBring", ["fish:deep", 5.0, 1.0])).has("error"), "a cottage takes no Deep fish")
	var hold0: int = HomeWorks.hold(a.store, a.profile())
	var id: float = fish_of(a, "shallows", 40.0)
	var wrong: float = fish_of(a, "deep", 5.0)
	check((await c.run(a, "homesteadBring", ["fish:shallows", 5.0, wrong])).has("error"), "a Deep fish is not a Shallows fish")
	var xp0: float = Js.num(a.profile().get("fishing_xp"))
	var r: Dictionary = await c.run(a, "homesteadBring", ["fish:shallows", 99.0, id])
	check(r.get("gave") == 24.0 and Js.num(a.store.save["hold"][Js.key(id)]) == 16.0, "only what is needed leaves the hold (%s)" % r.get("gave"))
	check(Js.num(a.profile().get("fishing_xp")) == xp0 + 24.0 * 25.0, "each fish pays Fishing XP")
	check(not HomeWorks.has(a.store, "wanted"), "nothing opens before the house stands")
	c._shared()["profile"]["doubloons"] = 9000.0
	c._spread("")
	check((await c.run(a, "homesteadBring", ["coin", NAN])).has("error"), "no nonsense coin")
	r = await c.run(a, "homesteadBring", ["coin", 99999.0])
	check(r.get("gave") == 9000.0 and Js.num(b.profile()["doubloons"]) == 0.0 and HomeWorks.got(b.store, "coin") == 9000, "any amount goes in, and never more than there is (%s)" % [r])
	check((await c.run(a, "homesteadBring", ["coin", 1.0])).has("error"), "an empty purse gives nothing")
	check(HomeWorks.got(b.store, "fish:shallows") == 24, "Ben sees what Anna brought")
	check((await c.run(a, "homesteadBring", ["fish:shallows", 1.0, id])).has("error"), "enough is enough")

	# A friend who joins now makes it no dearer.
	var cal: Session = c.add_member("c", "Cal")
	check(HomeWorks.need(cal.store, "timber") == 18, "a third captain does not raise the need (%d)" % HomeWorks.need(cal.store, "timber"))

	# ── Timber and iron come from the sea ──
	c._lend(b)
	check(HomeWorks.voyage_iron(b.store, b.uid, "open") == 4.0 and Js.num(b.profile()["iron"]) == 4.0, "a Crossing brings 4 iron")
	b.profile()["crate_stash"] = { "gold": 1.0 }
	check(Fishing.open_crate(b.store, b.uid, "gold").get("timber") == 9.0 and Js.num(b.profile()["timber"]) == 9.0, "a gold crate holds 9 timber")
	var rock: Dictionary = Rules.data()["isles"][0]
	b.profile()["sea_x"] = float(rock["x"])
	b.profile()["sea_y"] = float(rock["y"])
	b.profile()["isle_timber"] = {}
	var had: float = Js.num(b.profile().get("timber"))
	check(Explore.gather(b.store, b.uid, rock["id"], 1.0).has("error"), "ashore first")
	check(not Explore.go_ashore(b.store, b.uid, rock["id"]).has("timber"), "going ashore takes no timber")
	var pile: float = HomeWorks.isle_left(b.store, b.uid, rock)
	check(pile in [2.0, 3.0], "an isle in the Shallows holds 2 or 3 (%s)" % pile)
	r = Explore.gather(b.store, b.uid, rock["id"], 1.0)
	check(r.get("timber") == 1.0 and r.get("left") == pile - 1.0, "one log, and the rest stays (%s)" % [r])
	r = Explore.gather(b.store, b.uid, rock["id"], 99.0)
	check(r.get("timber") == pile - 1.0 and r.get("left") == 0.0 and Js.num(b.profile()["timber"]) == had + pile, "no more than there is (%s)" % [r])
	check(Explore.gather(b.store, b.uid, rock["id"], 1.0).has("error") and not HomeWorks.grown(b.profile(), rock["id"]), "once a month")
	clock[0] += SeaClock.CYCLE_MS * 30.0
	check(HomeWorks.isle_left(b.store, b.uid, rock) in [2.0, 3.0], "and again a sea month on")
	# The Watchtower marks it, and says once when a new month brings more.
	check(HomeWorks.isles_marked(b.store, b.uid).is_empty() and not HomeWorks.timber_back(b.store, b.uid), "nothing marked without the tower")
	var home_was: Variant = b.store.save.get("homestead")
	var towered: Dictionary = Js.obj(home_was).duplicate(true)
	towered["yards"] = { "watchtower": { "level": 1.0 } }
	b.store.save["homestead"] = towered
	check(HomeWorks.isles_marked(b.store, b.uid).has(rock["id"]) and not HomeWorks.isles_marked(b.store, b.uid).has("nowhere"), "the tower marks an isle with timber")
	check(HomeWorks.timber_back(b.store, b.uid), "and tells of last month's come back")
	HomeWorks.timber_told(b.store, b.uid)
	check(not HomeWorks.timber_back(b.store, b.uid), "once")
	clock[0] += SeaClock.CYCLE_MS * 30.0
	check(not HomeWorks.timber_back(b.store, b.uid), "not when none was taken")
	Explore.gather(b.store, b.uid, rock["id"], 99.0)
	check(not HomeWorks.isles_marked(b.store, b.uid).has(rock["id"]) and not HomeWorks.timber_back(b.store, b.uid), "emptied, the mark goes")
	clock[0] += SeaClock.CYCLE_MS * 30.0
	check(HomeWorks.timber_back(b.store, b.uid), "and the month after it is back")
	b.store.save["homestead"] = home_was
	var mean: Dictionary = {}
	for far: Dictionary in Rules.data()["isles"]:
		var sum: float = 0.0
		for mo: int in 40:
			clock[0] += SeaClock.CYCLE_MS * 30.0
			sum += HomeWorks.timber_isle(far)
		clock[0] -= SeaClock.CYCLE_MS * 30.0 * 40.0
		mean[far["band"]] = maxf(float(mean.get(far["band"], 0.0)), sum / 40.0)
	check(mean["shallows"] < mean["open_waters"] and mean["open_waters"] < mean["deep"] and mean["deep"] < mean["abyss"] and mean["abyss"] < mean["ancient_deep"], "further out holds more (%s)" % [mean])
	var raid: Dictionary = Battle.raid_def("corsairs_reckoning")
	check(RaidRun.award_kill(b.store, b.uid, raid, str(raid["sequence"][0]), false).has("iron") == false, "a ship sunk gives none by itself")
	check(RaidRun.open_crate(b.store, b.uid, raid, 0.0)["iron"] == 10.0 and HomeWorks.crate_iron(Battle.raid_def("cartographer")) == 13.0, "the crate gives it, more for a longer raid")
	check(HomeWorks.dive_iron(b.store, b.uid, 7.0) == 3.0, "seven depths give three")
	b.profile()["timber"] = 30.0
	b.profile()["iron"] = 30.0
	c._take(b)
	check(Battle.seat_for(a.store, a.uid).get("kitSpare") == null, "no spare kit yet")
	await c.run(b, "homesteadBring", ["timber", 10.0])
	await c.run(b, "homesteadBring", ["timber", 50.0])
	r = await c.run(b, "homesteadBring", ["iron", 3.0])
	await c.run(b, "homesteadBring", ["iron", 50.0])
	c._shared()["profile"]["doubloons"] = 1000000.0
	c._spread("")
	r = await c.run(b, "homesteadBring", ["coin", 50000.0])
	check(r.get("gave") == 9000.0 and Js.num(a.profile()["doubloons"]) == 991000.0, "only what is still wanted leaves the purse")
	check(not ["wanted", "trips", "portal2", "repair", "hold"].any(func(k: String) -> bool: return HomeWorks.has(a.store, k)), "every good is in, and still nothing is open till it is raised")
	check(HomeWorks.share(a.store) == 1.0 and HomeWorks.hold(a.store, a.profile()) == hold0, "all the goods, and the hold waits for the house")

	# ── The feat, the coin, the house ──
	check(str((await c.run(a, "homesteadBuild", [])).get("error")).begins_with("Land on 3 isles"), "the feat is wanted too")
	c._shared()["save"]["discoveries"] = [Rules.data()["isles"][0]["id"], Rules.data()["isles"][1]["id"], Rules.data()["isles"][2]["id"]]
	c._spread("")
	r = await c.run(a, "homesteadBuild", [])
	check(r.get("spent") == 0.0 and Js.num(a.profile()["doubloons"]) == 991000.0, "the cottage is up, and nothing more to pay (%s)" % [r])
	check(Js.list(a.profile().get("unlocked_hats")).has("builder") and Js.list(b.profile().get("unlocked_hats")).has("builder"), "both who helped have the bandana")
	check(not Js.list(cal.profile().get("unlocked_hats")).has("builder"), "Cal, who brought nothing, has not")
	check(HomeWorks.hold(b.store, b.profile()) == hold0 + 15, "everyone's hold is bigger")
	check(HomeWorks.works(a.store).is_empty() and HomeWorks.need(a.store, "timber") == 64, "the longhouse starts from nothing, for three (%d)" % HomeWorks.need(a.store, "timber"))
	check(["wanted", "trips", "portal2", "repair", "hold"].all(func(k: String) -> bool: return HomeWorks.has(a.store, k)), "the cottage gives all it has at once")
	var seat: Dictionary = Battle.seat_for(a.store, a.uid)
	check(seat.get("kitSpare") == true, "Anna carries a spare kit")
	HomeWorks.use_spare_kit(a.store, a.uid)
	check(not HomeWorks.spare_kit(a.store, a.uid), "once a day")
	clock[0] += 86400000.0
	check(HomeWorks.spare_kit(a.store, a.uid), "and again tomorrow")
	# ── The wanted list ──
	for id2: String in ["war_drum", "corsair_cannon", "captains_carapace"]:
		check((await c.run(b, "wantItem", ["item:" + id2])).get("ok") == true, "Ben wants a %s" % id2)
	check((await c.run(b, "wantItem", ["item:krusts_carapace"])).has("error"), "three at most")
	check((await c.run(a, "wantItem", ["item:nonsense"])).has("error"), "nobody can want nonsense")
	check(HomeWorks.wanted_by(a.store, "item:war_drum") == ["Ben"], "Anna sees Ben wants it")
	check(HomeWorks.wanted_by(b.store, "item:war_drum").is_empty(), "his own want is not news to him")
	await c.run(b, "wantItem", ["item:war_drum"])
	check(HomeWorks.wanted_by(a.store, "item:war_drum").is_empty(), "and it comes down")

	check((await c.run(cal, "buyHat", ["builder"])).has("error"), "the bandana is never sold")

	# ── The longhouse ──
	var id3: float = fish_of(cal, "open_waters", 60.0)
	check(HomeWorks.garden_days(cal.store, cal.uid) == 0, "no garden yet")
	await c.run(cal, "homesteadBring", ["fish:open_waters", 60.0, id3])
	check((await c.run(cal, "homesteadBring", ["rare:open_waters", 1.0, id3])).has("error"), "a plain fish is no legendary one")
	var id4: float = rare_of(cal, "open_waters", 5.0)
	r = await c.run(cal, "homesteadBring", ["rare:open_waters", 5.0, id4])
	check(r.get("gave") == 2.0 and r.has("rare"), "two legendary fish, and the crew hears of it (%s)" % [r])
	check(not Bunks.slots_of(a.store, a.profile()).has(Bunks.HOME_SLOT), "no bunk at home yet")
	await c.run(a, "homesteadBring", ["coin", 60000.0])
	cal.profile()["timber"] = 64.0
	await c.run(cal, "homesteadBring", ["timber", 64.0])
	var slow: float = Voyages.duration_ms("open", 10, 5.0, a.profile())
	cal.profile()["iron"] = 40.0
	await c.run(cal, "homesteadBring", ["iron", 32.0])
	await c.run(a, "homesteadBring", ["coin", 60000.0])
	check((await c.run(a, "homesteadBuild", [])).has("error"), "Krust still sails")
	b.store.add_clear(b.uid, "captain_krust", 1.0)
	c._spread("")
	b.profile()["crew_hall_tier"] = 3.0
	check(Js.num(a.profile().get("crew_hall_tier")) != 3.0, "each their own hall till then")
	check((await c.run(a, "homesteadBuild", [])).has("built"), "one of them sank him, and the longhouse is up")
	check(Js.num(a.profile().get("crew_hall_tier")) == 3.0 and Js.num(cal.profile().get("crew_hall_tier")) == 3.0, "Ben's hall is everyone's")
	check(Bunks.slots_of(a.store, a.profile()).size() == int(Crew.hall_def(3.0)["bunks"]) + 1 and Bunks.slots_of(a.store, a.profile()).has(Bunks.HOME_SLOT) and not Bunks.is_leviathan(Bunks.HOME_SLOT), "it opens one more bunk, and it is not the Leviathan's")
	var worms: float = Js.num(cal.store.save["bait"].get("worm"))
	check((await c.run(cal, "homesteadGarden", [])).get("n") == 10.0, "Cal picks ten")
	check((await c.run(cal, "homesteadGarden", [])).has("error"), "once a day")
	clock[0] += 86400000.0 * 9.0
	check((await c.run(cal, "homesteadGarden", [])).get("n") == 30.0, "nine days away, three days' worth waits")
	check(Js.num(cal.store.save["bait"]["worm"]) == worms + 40.0, "they are in his bait box")
	check(Js.list(cal.profile().get("unlocked_hats")).has("hearth"), "Cal has his keepsake now")

	# ── The great hall's hunting list ──
	check(Js.obj(HomeWorks.plan(a.store)["goods"]).size() == 7, "seven things for the great hall")
	c._lend(a)
	a.profile()["raid_items"] = ["war_drum", "gunners_sight", "gunners_sight", "chain_shot"]
	a.profile()["equipped_raid_items"] = ["war_drum", "gunners_sight"]
	a.profile()["raid_item_grades"] = { "chain_shot": 1.0 }
	check(HomeWorks.spare_items(a.store, a.uid).map(func(o: Dictionary) -> Array: return [o["id"], o["n"]]) == [["gunners_sight", 1]], "only a true spare can go (%s)" % [HomeWorks.spare_items(a.store, a.uid)])
	var worth: float = float(HomeWorks.spare_items(a.store, a.uid)[0]["worth"])
	check(not Forge.has_forge(a.profile()) and worth == 5.0, "no Forge yet: half the scrap in an Epic (%s)" % worth)
	a.profile()["gauntlet_upgrades"] = ["forge"]
	check(HomeWorks.spare_items(a.store, a.uid)[0]["worth"] == 10.0, "all of it with the Forge")
	a.profile()["gauntlet_upgrades"] = []
	check((await c.run(a, "homesteadBring", ["scrap", 1.0, "war_drum"])).has("error"), "the one on the ship stays there")
	r = await c.run(a, "homesteadBring", ["scrap", 1.0, "gunners_sight"])
	check(r.get("gave") == worth and HomeWorks.got(b.store, "scrap") == int(worth) and Js.list(a.profile()["raid_items"]).count("gunners_sight") == 1 and Js.list(a.profile()["equipped_raid_items"]).has("gunners_sight"), "the spare goes, the mounted one stays (%s)" % [r])
	# What the build has no need of stays with the captain, and scrap already made will do.
	var over: float = float(HomeWorks.left(a.store, "scrap"))
	a.profile()["forge_scrap"] = over - 2.0
	check((await c.run(a, "homesteadBring", ["scrap", 999.0])).get("gave") == over - 2.0 and Js.num(a.profile()["forge_scrap"]) == 0.0, "scrap from the Forge goes in")
	a.profile()["raid_items"] = ["war_drum", "gunners_sight", "gunners_sight", "chain_shot"]
	r = await c.run(a, "homesteadBring", ["scrap", 1.0, "gunners_sight"])
	check(r.get("gave") == 2.0 and Js.num(a.profile()["forge_scrap"]) == worth - 2.0, "two were wanted, the rest is kept (%s)" % [r])
	# A build begun when items went in whole.
	check(HomeWorks._in_scrap({ "got": { "item:epic": 2.0 }, "by": { "a": { "item:epic": 2.0 } } }) == { "got": { "scrap": 30.0 }, "by": { "a": { "scrap": 30.0 } } }, "an item given before counts as 15 scrap")
	a.store.save["crew"] = [hand(901.0, 4.0), hand(902.0, 2.0), hand(903.0, 3.0)]
	a.store.save["crew"][2]["raid_slot"] = 0.0
	check(HomeWorks.free_hands(a.store, a.uid, "hand:3").size() == 1, "Epic or better, with no seat")
	check((await c.run(a, "homesteadBring", ["hand:3", 1.0, 902.0])).has("error"), "a Rare won't do")
	r = await c.run(a, "homesteadBring", ["hand:3", 1.0, 901.0])
	check(r.has("ok") and HomeWorks.got(a.store, "hand:3") == 0 and HomeWorks.left(b.store, "hand:3") == 1, "they are at work, not done (%s)" % [r])
	check((await c.run(a, "homesteadBring", ["hand:3", 1.0, 901.0])).has("error"), "nobody works twice at once")
	check(Crew.assign(a.store, a.uid, 901.0, "raid", 0.0).has("error") and Bunks.bunk(a.store, a.uid, 901.0, 0.0, null).has("error"), "and they can't take a seat or a bunk")
	var part0: float = HomeWorks.share(b.store)
	clock[0] += SeaClock.CYCLE_MS * 1.5
	check(HomeWorks.share(b.store) > part0 and HomeWorks.got(b.store, "hand:3") == 0, "the bar moves while they work")
	clock[0] += SeaClock.CYCLE_MS * 1.6
	check(HomeWorks.got(b.store, "hand:3") == 1 and not Crew.assign(a.store, a.uid, 901.0, "raid", 0.0).has("error"), "three days on it is done, and they are free")
	c._shared()["profile"]["doubloons"] = 9000000.0
	c._spread("")
	for t: float in [3.0, 4.0]:
		await fill_all(c, a, b)
		check(HomeWorks.share(a.store) == 1.0, "everything for house %d (%s)" % [t, HomeWorks.missing(a.store)])
		check((await c.run(b, "homesteadBuild", [])).has("error"), "its captain still sails")
		b.store.add_clear(b.uid, "cartographer" if t == 3.0 else "the_quartermaster", 1.0)
		c._spread("")
		check((await c.run(b, "homesteadBuild", [])).has("built"), "house %d is up" % t)
	check(HomeBoosts.cost(a.store) == int(HomeBoosts.cfg()["fish"]) - 2 and HomeWorks.hold(b.store, b.profile()) == hold0 + 40, "cheaper boosts, a bigger hold")
	check(HomeWorks.timber_of(b.store, b.uid, "crate", "gold") == 11.0, "a quarter more timber")
	check(Bunks.slots_of(a.store, a.profile()).has(Bunks.HOME_SLOT_2), "the second bunk at home")
	c._lend(cal)
	check(cal.profile().get("home_light") == true and Portal.recall_plan(cal.profile())["n"] == Portal.recall_plan({ "fishing_xp": cal.profile()["fishing_xp"] })["n"] + 1, "one more recall for everyone")
	check(Js.list(a.profile().get("unlocked_hats")).has("estate") and not HomeWorks.plan(a.store).is_empty(), "the Estate stands, and the Castle is next")

	# ── THE CASTLE: goods from every water, and five feats between them ──
	c._shared()["profile"]["doubloons"] = 9000000.0
	c._spread("")
	await fill_all(c, a, b)
	check(HomeWorks.share(a.store) == 1.0, "everything for the Castle (%s)" % [HomeWorks.missing(a.store)])
	check(not HomeWorks.has(a.store, "recall"), "no free recalls till it stands")
	check((await c.run(a, "homesteadBuild", [])).get("error") == "Raise all six buildings to level 3 first.", "but not without the feats")
	var yards: Dictionary = {}
	for y: Dictionary in HomeWorks.yards():
		yards[y["id"]] = { "level": 3.0 }
	c._shared()["save"]["homestead"]["yards"] = yards
	b.store.add_clear(b.uid, "the_sunken_hand", 1.0)
	a.profile()["gauntlet_deepest"] = 12.0
	b.profile()["dons_gauntlet_deepest"] = 31.0
	a.profile()["bounties_claimed"] = 18.0
	b.profile()["bounties_claimed"] = 11.0
	a.store.save["voyages"] = range(14).map(func(_i: int) -> Dictionary: return { "status": "revealed" })
	b.store.save["voyages"] = range(12).map(func(i: int) -> Dictionary: return { "status": "revealed" if i > 0 else "sailing" })
	c._spread("")
	check(HomeWorks.feat(a.store, "", 2)["now"] == 30 and HomeWorks.feat(a.store, "", 3)["now"] == 29 and HomeWorks.feat(b.store, "", 4)["now"] == 25, "depths by the deepest, bounties and voyages added up")
	check((await c.run(a, "homesteadBuild", [])).get("error") == "Claim 30 bounties first.", "one bounty short")
	b.profile()["bounties_claimed"] = 12.0
	c._spread("")
	check((await c.run(a, "homesteadBuild", [])).has("built") and Homestead.tier(Homestead.of(b.store)) == 5, "the Castle stands")
	check(HomeWorks.has(a.store, "recall") and HomeWorks.has(a.store, "lights"), "recalls and lights together")
	check(Portal.recall_plan(a.profile())["n"] == 99 and Portal.recall_plan(b.profile())["n"] == 99, "home as often as they like, both of them")
	check(HomeBoosts.lasts(a.store) == 90, "an hour and a half of boosts (%d)" % HomeBoosts.lasts(a.store))
	check(HomeWorks.hold(b.store, b.profile()) == hold0 + 140, "50 more in the hold, and the Storehouse's 50")
	check(not (Rules.data()["hats"] as Array).any(func(h: Dictionary) -> bool: return h["id"] == "crown"), "no crown to wear")
	check(HomeWorks.has(a.store, "lights") and HomeWorks.plan(a.store).is_empty() and Homestead.next_build(Homestead.of(a.store)).is_empty(), "lit at night, and nothing is left to raise")
	c._shared()["save"]["homestead"].erase("yards")
	c._shared()["save"]["homestead"]["house"] = 2.0
	c._spread("")

	# ── Kept in the file, and read back ──
	c.write()
	c.flush()
	var again: Charter = Charter.open(c.id())
	check(Homestead.tier(Homestead.of(again.session_for("b").store)) == 2 and again.data.get("hall") == 3.0, "the file remembers the house and the hall")
	again.close()

	# ── Every page pressed through ──
	c._shared()["save"]["homestead"] = { "house": 0.0 }
	c._spread("")
	b.profile()["timber"] = 9.0
	for s: Session in [a, b]:
		for t: float in [0.0, 1.0, 2.0, 3.0]:
			c._shared()["save"]["homestead"]["house"] = t
			c._spread("")
			var m: HomesteadRoom = HomesteadRoom.new()
			m.session = s
			root.add_child(m)
			await process_frame
			for tab: String in ["build", "wanted", "garden", "main"]:
				m._tab = tab
				m._paint()
				if tab == "build":
					for k: String in ["house", "feat", "home", "coin", "fish:shallows", "rare:open_waters", "timber", "iron", "scrap", "hand:3", "hand:4", "perk:hold", "perk:hall", "perk:larder", "perk:light"]:
						m._picks["build"] = k
						m._paint()
						await process_frame
			if s == b and t == 0.0:
				m._tab = "build"
				await m._raise._bring("timber", 5, null)
				check(HomeWorks.got(b.store, "timber") == 5, "the page's button brings timber")
			m.queue_free()
			await process_frame
	c.close()

	# ── Alone, the same work for a crew of one ──
	var made: Dictionary = Captains.create(Captains.new_id())
	var solo: Session = Session.new(made["save"], made["carried"])
	solo.profile()["doubloons"] = 400000.0
	check(HomeWorks.cost(solo.store) == 12000.0 and HomeWorks.need(solo.store, "timber") == 12 and HomeWorks.need(solo.store, "iron") == 4 and HomeWorks.need(solo.store, "fish:shallows") == 16, "four tenths for one")
	check((await solo.act("homesteadBuild", [])).has("error"), "coin alone builds nothing")
	check(HomeWorks.timber_of(solo.store, solo.uid, "trawl", "shallows") > 0.0 and HomeWorks.voyage_iron(solo.store, solo.uid, "coastal") > 0.0, "a captain alone comes by timber and iron")
	for house: Array in [[{ "fish:shallows": 16, "timber": 12, "iron": 4, "coin": 12000 }, 12000.0], [{ "fish:open_waters": 24, "timber": 32, "iron": 16, "coin": 60000, "rare:open_waters": 1 }, 60000.0]]:
		for t: String in ["house", "feat", "fish:shallows", "timber", "perk:hold", "perk:wanted"]:
			var m2: HomesteadRoom = HomesteadRoom.new()
			m2.session = solo
			root.add_child(m2)
			m2._tab = "build"
			m2._picks["build"] = t
			m2._paint()
			await process_frame
			m2.queue_free()
			await process_frame
		for g: String in house[0]:
			var fid: float = 0.0
			if g.begins_with("fish:"):
				fid = fish_of(solo, HomeWorks.water_of(g), 60.0)
			elif g.begins_with("rare:"):
				fid = rare_of(solo, HomeWorks.water_of(g), 60.0)
			elif g != "coin":
				solo.profile()[g] = 60.0
			var got: Dictionary = await solo.act("homesteadBring", [g, 99999.0, fid])
			check(got.get("gave") == float(house[0][g]), "he brings all the %s (%s)" % [g, got])
			check(not Js.list(got.get("opened")).has("wanted"), "no wanted list opens for one")
		check((await solo.act("homesteadBuild", [])).has("error"), "the feat is wanted of him too")
		solo.store.save["discoveries"] = [Rules.data()["isles"][0]["id"], Rules.data()["isles"][1]["id"], Rules.data()["isles"][2]["id"]]
		if house[1] == 60000.0:
			solo.store.add_clear(solo.uid, "captain_krust", 1.0)
		check((await solo.act("homesteadBuild", [])).get("spent") == 0.0, "and it is up")
	check(HomeWorks.has(solo.store, "hold") and HomeWorks.has(solo.store, "repair") and HomeWorks.has(solo.store, "garden"), "both give what they do")
	check(not HomeWorks.has(solo.store, "wanted") and not HomeWorks.has(solo.store, "hall"), "all but the crew's own")
	check(Js.list(solo.profile().get("unlocked_hats")).has("builder") and Js.list(solo.profile().get("unlocked_hats")).has("hearth"), "and both bandanas are his")
	check(Js.num(solo.profile()["doubloons"]) == 400000.0 - 72000.0, "and he paid what the bars said")
	# The nudge home, until he has been.
	check(HomeWorks.beckons(solo.store, solo.uid) == false or solo.profile().get("home_seen") != true, "it calls only who has not been")
	solo.profile()["timber"] = 3.0
	solo.profile()["home_seen"] = null
	check(HomeWorks.beckons(solo.store, solo.uid), "timber aboard, never been home: it calls")
	await solo.act("homesteadSeen", [])
	check(not HomeWorks.beckons(solo.store, solo.uid), "and then it stops")
	Clock.install(Callable())
	print("home_works_check: %s" % ("ok" if bad == 0 else "%d wrong" % bad))
	quit(1 if bad > 0 else 0)
