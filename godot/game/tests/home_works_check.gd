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
	check(Js.list(r.get("opened")) == ["wanted"], "a third opens the wanted list (%s)" % [r.get("opened")])
	check(HomeWorks.got(b.store, "fish:shallows") == 24, "Ben sees what Anna brought")
	check((await c.run(a, "homesteadBring", ["fish:shallows", 1.0, id])).has("error"), "enough is enough")

	# A friend who joins now makes it no dearer.
	var cal: Session = c.add_member("c", "Cal")
	check(HomeWorks.need(cal.store, "timber") == 18, "a third captain does not raise the need (%d)" % HomeWorks.need(cal.store, "timber"))

	# ── The wanted list ──
	for id2: String in ["war_drum", "corsair_cannon", "captains_carapace"]:
		check((await c.run(b, "wantItem", ["item:" + id2])).get("ok") == true, "Ben wants a %s" % id2)
	check((await c.run(b, "wantItem", ["item:krusts_carapace"])).has("error"), "three at most")
	check((await c.run(a, "wantItem", ["item:nonsense"])).has("error"), "nobody can want nonsense")
	check(HomeWorks.wanted_by(a.store, "item:war_drum") == ["Ben"], "Anna sees Ben wants it")
	check(HomeWorks.wanted_by(b.store, "item:war_drum").is_empty(), "his own want is not news to him")
	await c.run(b, "wantItem", ["item:war_drum"])
	check(HomeWorks.wanted_by(a.store, "item:war_drum").is_empty(), "and it comes down")

	# ── Timber and iron come from the sea ──
	c._lend(b)
	check(HomeWorks.timber_of(b.store, b.uid, "voyage", "open") == 7.0 and Js.num(b.profile()["timber"]) == 7.0, "a Crossing brings 7 timber")
	var raid: Dictionary = Battle.raid_def("corsairs_reckoning")
	check(RaidRun.award_kill(b.store, b.uid, raid, str(raid["sequence"][0]), false)["iron"] == 1.0, "a ship sunk gives iron")
	check(RaidRun.open_crate(b.store, b.uid, raid, 0.0)["iron"] == 4.0, "a crate gives four")
	check(HomeWorks.iron_of(b.store, b.uid, "depth", 7.0) == 3.0, "seven depths give three")
	b.profile()["timber"] = 30.0
	b.profile()["iron"] = 30.0
	c._take(b)
	check(not HomeWorks.has(a.store, "trawls"), "trawls wait for half")
	check(Battle.seat_for(a.store, a.uid).get("kitSpare") == null, "no spare kit yet")
	await c.run(b, "homesteadBring", ["timber", 10.0])
	check(HomeWorks.has(a.store, "trawls") and not HomeWorks.has(a.store, "repair"), "half opens fuller trawls")
	await c.run(b, "homesteadBring", ["timber", 50.0])
	r = await c.run(b, "homesteadBring", ["iron", 3.0])
	check(Js.list(r.get("opened")) == ["repair"], "three quarters opens the spare kit")
	var seat: Dictionary = Battle.seat_for(a.store, a.uid)
	check(seat.get("kitSpare") == true, "Anna carries a spare kit")
	HomeWorks.use_spare_kit(a.store, a.uid)
	check(not HomeWorks.spare_kit(a.store, a.uid), "once a day")
	clock[0] += 86400000.0
	check(HomeWorks.spare_kit(a.store, a.uid), "and again tomorrow")
	await c.run(b, "homesteadBring", ["iron", 50.0])
	check(HomeWorks.share(a.store) == 1.0 and HomeWorks.hold(a.store, a.profile()) == hold0, "all the goods, and the hold waits for the house")

	# ── The feat, the coin, the house ──
	c._shared()["profile"]["doubloons"] = 1000000.0
	c._spread("")
	check(str((await c.run(a, "homesteadBuild", [])).get("error")).begins_with("Land on 3 isles"), "the feat is wanted too")
	c._shared()["save"]["discoveries"] = [Rules.data()["isles"][0]["id"], Rules.data()["isles"][1]["id"], Rules.data()["isles"][2]["id"]]
	c._spread("")
	r = await c.run(a, "homesteadBuild", [])
	check(r.get("spent") == 18000.0, "the cottage is up for its crew price (%s)" % [r])
	check(Js.list(a.profile().get("unlocked_hats")).has("builder") and Js.list(b.profile().get("unlocked_hats")).has("builder"), "both who helped have the bandana")
	check(not Js.list(cal.profile().get("unlocked_hats")).has("builder"), "Cal, who brought nothing, has not")
	check(HomeWorks.hold(b.store, b.profile()) == hold0 + 15, "everyone's hold is bigger")
	check(HomeWorks.works(a.store).is_empty() and HomeWorks.need(a.store, "timber") == 64, "the longhouse starts from nothing, for three (%d)" % HomeWorks.need(a.store, "timber"))
	check((await c.run(cal, "buyHat", ["builder"])).has("error"), "the bandana is never sold")

	# ── The longhouse ──
	var id3: float = fish_of(cal, "open_waters", 60.0)
	check(HomeWorks.garden_days(cal.store, cal.uid) == 0, "no garden yet")
	await c.run(cal, "homesteadBring", ["fish:open_waters", 60.0, id3])
	check(HomeWorks.has(cal.store, "garden"), "a third opens the garden")
	var worms: float = Js.num(cal.store.save["bait"].get("worm"))
	check((await c.run(cal, "homesteadGarden", [])).get("n") == 10.0, "Cal picks ten")
	check((await c.run(cal, "homesteadGarden", [])).has("error"), "once a day")
	clock[0] += 86400000.0 * 9.0
	check((await c.run(cal, "homesteadGarden", [])).get("n") == 30.0, "nine days away, three days' worth waits")
	check(Js.num(cal.store.save["bait"]["worm"]) == worms + 40.0, "they are in his bait box")
	var slots0: int = Bunks.slots_of(a.store, a.profile()).size()
	cal.profile()["timber"] = 64.0
	await c.run(cal, "homesteadBring", ["timber", 64.0])
	check(Bunks.slots_of(a.store, a.profile()).size() == slots0 + 1 and not Bunks.is_leviathan(Bunks.HOME_SLOT), "half opens one more bunk, and it is not the Leviathan's")
	var slow: float = Voyages.duration_ms("open", 10, 5.0, a.profile())
	check(Voyages.sail_ms(a.store, "open", 10, 5.0, a.profile()) == slow, "voyages are no quicker yet")
	cal.profile()["iron"] = 40.0
	await c.run(cal, "homesteadBring", ["iron", 32.0])
	check(Voyages.sail_ms(a.store, "open", 10, 5.0, a.profile()) == float(Js.round(slow * 0.9)), "now a tenth quicker")
	check((await c.run(a, "homesteadBuild", [])).has("error"), "Krust still sails")
	b.store.add_clear(b.uid, "captain_krust", 1.0)
	c._spread("")
	b.profile()["crew_hall_tier"] = 3.0
	check(Js.num(a.profile().get("crew_hall_tier")) != 3.0, "each their own hall till then")
	check((await c.run(a, "homesteadBuild", [])).has("built"), "one of them sank him, and the longhouse is up")
	check(Js.num(a.profile().get("crew_hall_tier")) == 3.0 and Js.num(cal.profile().get("crew_hall_tier")) == 3.0, "Ben's hall is everyone's")
	check(Js.list(cal.profile().get("unlocked_hats")).has("hearth"), "Cal has his keepsake now")
	check(HomeWorks.plan(a.store).is_empty(), "the great hall is still bought with coin")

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
		for t: float in [0.0, 1.0]:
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
					for k: String in ["house", "feat", "home", "fish:shallows", "fish:open_waters", "timber", "iron", "perk:hold", "perk:hall"]:
						m._picks["build"] = k
						m._paint()
						await process_frame
			if s == b and t == 0.0:
				m._tab = "build"
				await m._raise._bring("timber", 5, 0.0)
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
	check(HomeWorks.timber_of(solo.store, solo.uid, "voyage", "open") > 0.0 and HomeWorks.iron_of(solo.store, solo.uid, "kill") > 0.0, "a captain alone comes by timber and iron")
	for house: Array in [[{ "fish:shallows": 16, "timber": 12, "iron": 4 }, 12000.0], [{ "fish:open_waters": 24, "timber": 32, "iron": 16 }, 60000.0]]:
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
			else:
				solo.profile()[g] = 60.0
			var got: Dictionary = await solo.act("homesteadBring", [g, 60.0, fid])
			check(got.get("gave") == float(house[0][g]), "he brings all the %s (%s)" % [g, got])
			check(not Js.list(got.get("opened")).has("wanted"), "no wanted list opens for one")
		check((await solo.act("homesteadBuild", [])).has("error"), "the feat is wanted of him too")
		solo.store.save["discoveries"] = [Rules.data()["isles"][0]["id"], Rules.data()["isles"][1]["id"], Rules.data()["isles"][2]["id"]]
		if house[1] == 60000.0:
			solo.store.add_clear(solo.uid, "captain_krust", 1.0)
		check((await solo.act("homesteadBuild", [])).get("spent") == house[1], "and it is up for its price")
	check(HomeWorks.has(solo.store, "hold") and HomeWorks.has(solo.store, "repair") and HomeWorks.has(solo.store, "garden"), "both give what they do")
	check(not HomeWorks.has(solo.store, "wanted") and not HomeWorks.has(solo.store, "hall"), "all but the crew's own")
	check(Js.list(solo.profile().get("unlocked_hats")).has("builder") and Js.list(solo.profile().get("unlocked_hats")).has("hearth"), "and both bandanas are his")
	Clock.install(Callable())
	print("home_works_check: %s" % ("ok" if bad == 0 else "%d wrong" % bad))
	quit(1 if bad > 0 else 0)
