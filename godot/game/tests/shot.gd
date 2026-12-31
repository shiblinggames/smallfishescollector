extends SceneTree
## A LOOK AT THE SCREEN (Godot port): the real game, drawn, saved as a picture.
## Needs a window (not --headless). Plays on a scratch captain; no real save is
## touched.
##
##   godot --path godot/game -s tests/shot.gd -- <out.png> [night] [what]
##
## what: dial (a hot streak on the dial), card (a catch card), crate (a gold
## crate opening), golden (the golden choice), level (a level-up). Default dial.


## The scripted clock is let go before the engine shuts down: its lambda belongs
## to this script, and held past it, every photo ended in a crash (2026-12-28).
func _finalize() -> void:
	Clock.install(Callable())


func _init() -> void:
	# PAD=1: as a player with a controller in hand sees it.
	Pad.on = OS.get_environment("PAD") == "1"
	Captains.dir_override = "user://shot_captains" + OS.get_environment("SHOT_DIR")
	# SHOT_SAVE: play a real captain's save (a copy; the file is untouched),
	# e.g. a converted web captain, to see screens with a full game's data.
	if OS.get_environment("SHOT_SAVE") != "":
		Captains.dir_override = "user://shot_save_captains"
		DirAccess.make_dir_recursive_absolute(Captains.dir_override)
		for f0: String in DirAccess.get_files_at(Captains.dir_override):
			DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f0])
		DirAccess.copy_absolute(OS.get_environment("SHOT_SAVE"), Captains.dir_override + "/" + OS.get_environment("SHOT_SAVE").get_file())
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://shot.png"
	var night: bool = args.has("night")
	var what: String = "dial"
	for w: String in ["dial", "card", "crate", "golden", "level", "great", "greatfight", "greatland", "look", "loadout", "hold", "almanac", "giants", "boss", "slain", "finn", "rankup", "capstone", "dock", "ashore", "market", "tackle", "rods", "shelf", "buyer", "title", "crew", "purse", "crewchest", "vote", "shipyard", "yardport", "hotspot", "isle", "landed", "wanderers", "peddler", "runner", "regular", "talk", "crest", "portal", "portalsheet", "deadportal", "wake", "still", "waiting", "bloom", "front", "frontedge", "levels", "achievements", "clue", "arch", "anchorage", "worldchart", "crewhall", "crewroster", "crewhalltier", "crossing", "cloud", "digsite", "current", "kelp", "bottle", "chart", "chartzoom", "course", "wheel", "waitrest", "titlenew", "stow", "crates", "crateopen", "fight", "film", "boattab", "orders", "trawls", "voyages", "bounties", "forge", "homestead", "tavern", "baitpick", "angler", "journal", "chaptercard", "den", "parlor", "crewtrunk", "skinreveal", "finnmoment", "crewbunks", "chartroom", "battle", "coop", "ready", "campaign", "puzzle", "dive", "atrest", "castfilm", "log", "trailer", "ending", "levelwall", "beast", "sightings", "find", "stories", "harbor", "news", "hunt", "stuck", "practice"]:
		if args.has(w):
			what = w
	var cycle: float = SeaClock.CYCLE_MS
	var base: float = floor(Time.get_unix_time_from_system() * 1000.0 / cycle) * cycle
	var at: float = base + cycle * (0.5 if night else (0.30 if args.has("dusk") else 0.1))
	# SHOT_T: the moment in the sea's day (0 to 1; 0.667 is sunrise, 0 noon).
	if OS.get_environment("SHOT_T") != "":
		at = base + cycle * float(OS.get_environment("SHOT_T"))
	Clock.install(func() -> float: return at)
	if what == "harbor":
		await _harbor(out)
		return
	Main.straight_to_sea = what != "title" and what != "titlenew"
	var title_ch: Charter = null
	if what == "title" or what == "titlenew":
		Captains.dir_override = "user://shot_title_captains"
		Charter.dir_override = "user://shot_title/charters"
		# A film starts from empty folders (friends join while it rolls).
		if OS.get_environment("MOVIE_S") != "":
			Captains.dir_override = "user://film_title_captains"
			Charter.dir_override = "user://film_title/charters"
			for dd: String in [Captains.dir_override, Charter.dir_override]:
				if DirAccess.dir_exists_absolute(dd):
					for ff: String in DirAccess.get_files_at(dd):
						DirAccess.remove_absolute(dd + "/" + ff)
		if Captains.list().is_empty():
			Captains.make("Anna")
			var ben: Session = Captains.make("Ben_the_Bold")
			ben.profile()["fishing_xp"] = 52000.0
			ben.profile()["doubloons"] = 184200.0
			ben.profile()["character_color"] = "blue"
			ben.profile()["equipped_hat"] = "golden"
			ben.persist()
			title_ch = Charter.found("The Salt Ledger", OS.get_environment("MOVIE_S") == "", SteamLayer.player_key(), "Anna")
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	if what == "title" or what == "titlenew":
		# TITLE_PICK: a captain by place ("0"), "new", "found", "join", "ch"
		# (the first Charter) or "re" (one sailed in with a friend).
		var tt: Title = main._screen
		var tp: String = OS.get_environment("TITLE_PICK")
		if what == "titlenew":
			tp = "new"
		if tp != "":
			tt._color = "pink" if tp == "new" else "blue"
			tt._tab = "friends" if tp in ["found", "join", "ch", "re"] else "alone"
			if tp == "re":
				Charter.remember("shot-re", { "name": "The Long Way Home", "founder": "Cal", "captain": "Anna", "addr": "192.168.1.39", "waiting": true, "at": Time.get_unix_time_from_system() - 200000.0, "look": { "color": "ruby" } })
				tt._picks["friends"] = "re:shot-re"
			elif tp in ["new", "found", "join"]:
				tt._picks[tt._tab] = tp
			tt._hardcore = OS.get_environment("TITLE_HARD") != ""
			tt._asking = OS.get_environment("TITLE_ASK")
			tt._paint()
		# SETTINGS_TAB: the settings page open on that tab.
		if OS.get_environment("SETTINGS_TAB") != "":
			var ss: SettingsSheet = SettingsSheet.new()
			ss._tab = OS.get_environment("SETTINGS_TAB")
			main._screen.add_child(ss)
		for f: int in 40:
			await process_frame
		# A film: Ben, then Cal, sign on to the Charter on the title screen.
		if OS.get_environment("MOVIE_S") != "":
			print("MARK ", Engine.get_frames_drawn())
			TrailerShots.caption(self)
			var tt2: Title = main._screen
			for who: Array in [["ben-key", "Ben"], ["cal-key", "Cal"]]:
				await create_timer(1.1).timeout
				if title_ch != null:
					var ms: Session = title_ch.add_member(str(who[0]), str(who[1]))
					ms.profile()["character_color"] = "ruby" if who[1] == "Ben" else "forest"
					ms.profile()["equipped_hat"] = "golden" if who[1] == "Ben" else "green"
					title_ch.write()
					Sound.bell()
					tt2._founded = null
					tt2._tab = "friends"
					tt2._paint()
			await create_timer(maxf(0.5, float(OS.get_environment("MOVIE_S")) - 2.2)).timeout
			print("END ", Engine.get_frames_drawn())
			quit()
			return
		root.get_texture().get_image().save_png(out)
		print("  saved ", out)
		quit()
		return
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	# PAUSE=1: the Esc menu over the sea.
	if OS.get_environment("PAUSE") == "1":
		for f: int in 60:
			await process_frame
		var esc: InputEventAction = InputEventAction.new()
		esc.action = "fish_back"
		esc.pressed = true
		if OS.get_environment("PAUSE_NORTH") != "":
			sea._boat.position = Vector2(-120, -3000)
			current_scene = main
		main._unhandled_input(esc)
		var pmenu: PauseMenu = main._menu_layer.get_child(0)
		# PAUSE_ASK: a Charter's founder about to leave; SETTINGS_TAB: the
		# settings open over it, at SETTINGS_KEY.
		if OS.get_environment("PAUSE_ASK") != "":
			pmenu.captains_label = "Close the Charter"
			pmenu.leave_ask = "Ben and Cal go back to port."
			pmenu._captains()
		if OS.get_environment("SETTINGS_TAB") != "":
			pmenu._settings()
			var pset: SettingsSheet = pmenu.get_child(pmenu.get_child_count() - 1)
			pset._tab = OS.get_environment("SETTINGS_TAB")
			pset._paint()
			if OS.get_environment("SETTINGS_KEY") != "":
				pset._show(OS.get_environment("SETTINGS_KEY"))
		for f: int in 20:
			await process_frame
		root.get_texture().get_image().save_png(out)
		print("  saved ", out)
		quit()
		return
	sea._boat.position = Vector2(-120, 2300)
	var hud: FishingHud = sea._hud
	var p: Dictionary = sea.session.profile()
	if OS.get_environment("FRONT_KIND") != "" and what != "front" and what != "frontedge":
		_to_front(sea, OS.get_environment("FRONT_KIND"), 0.5)
	# CAPTAIN: the captain's name on their plate (a film's, not a test save's).
	if OS.get_environment("CAPTAIN") != "":
		p["username"] = OS.get_environment("CAPTAIN")
	# SHIP_SKIN: a Man-o-War in this skin (a film's variety).
	if OS.get_environment("SHIP_SKIN") != "":
		p["ship_tier"] = 6.0
		var owned_sk: Array = Js.list(p.get("owned_ship_skins")).duplicate()
		if not owned_sk.has(OS.get_environment("SHIP_SKIN")):
			owned_sk.append(OS.get_environment("SHIP_SKIN"))
		p["owned_ship_skins"] = owned_sk
		p["equipped_ship_skin"] = OS.get_environment("SHIP_SKIN")
	if OS.get_environment("SHOT_SAVE") == "":
		p["current_perfect_streak"] = 8.0
		p["fishing_xp"] = 2400.0
	if OS.get_environment("SHOT_XP") != "":
		p["fishing_xp"] = float(OS.get_environment("SHOT_XP"))
		sea.session.changed.emit()
	hud._level_seen = sea.session.level()
	hud.refresh()
	hud._shot = { "fishId": 1.0, "catchDifficulty": 2.0, "biteRarity": 1.0, "waitMs": 9000.0, "jackpotMult": 1.0 }
	hud._cast_zone = "shallows"
	hud._mods = hud._tackle()
	for f: int in 20:
		await process_frame
	if what in ["loadout", "hold", "wheel", "almanac", "giants", "boss", "slain", "finn", "rankup", "capstone"]:
		# A captain with something to show: catches, clothes, pets and giants.
		var save: Dictionary = sea.session.save
		for id: int in [1, 2, 3, 4, 5, 7, 9, 12, 16, 20]:
			save["collection"][str(id)] = { "catch_count": 3.0, "is_golden": id == 4 }
			save["lifetime"][str(id)] = { "n": 5.0 + id, "last": "2026-09-30T10:00:00.000Z", "first": "2026-09-29T10:00:00.000Z" }
			save["hold"][str(id)] = 2.0
		save["bests"]["4"] = { "len": 8.8, "at": "2026-09-30T10:00:00.000Z" }
		p["unlocked_hats"] = ["golden", "blue"]
		p["unlocked_boats"] = ["fire", "oak"]
		p["unlocked_pets"] = ["parrot_red", "crab_blue"]
		p["ancient_catches"] = [144.0, 145.0, 146.0, 147.0]
		p["ancient_vigil"] = { "144": { "rank": 3.0, "released": false }, "145": { "rank": 5.0, "released": false }, "146": { "rank": 1.0, "released": true } }
		save["clears"] = ["the_sunken_hand"]
		save["rodItems"] = { "galaxy": 1.0, "twinstrike": 1.0 }
		hud.refresh()
	if what in ["dock", "ashore", "market", "tackle", "rods", "shelf", "buyer", "shipyard", "yardport"]:
		var save: Dictionary = sea.session.save
		for id: int in [1, 2, 3, 4, 5, 7, 9, 12, 16, 20, 31, 40]:
			save["collection"][str(id)] = { "catch_count": 3.0, "is_golden": null }
		save["hold"] = { "1": 6.0, "4": 3.0, "9": 2.0, "20": 5.0, "31": 1.0 }
		p["doubloons"] = 48250.0
		p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[33])
		p["rod_tier"] = 3.0
		save["rodItems"] = { "driftwood": 1.0, "fiberglass": 1.0 }
		# A day of market so the board has history.
		save["market"] = Market.fresh(at - 30.0 * Market.HOUR)
		Market.current(save)
		sea._boat.position = Chart.HOME
		# HKEEP: the Storehouse at that level, and a bait kept.
		if OS.get_environment("HKEEP") != "":
			save["homestead"] = { "house": 3.0, "yards": { "storehouse": { "level": float(OS.get_environment("HKEEP")) } } }
			save["bait_keep"] = { "worm": 50.0 }
		hud.refresh()
	if OS.get_environment("BOOST") != "":
		sea.session.save["homestead"] = Js.obj(sea.session.save.get("homestead")).merged({ "house": 3.0 }, false)
		var bs_: Dictionary = {}
		for sl: String in OS.get_environment("BOOST").split(","):
			var kd: Dictionary = HomeBoosts.kinds()[sl]
			bs_[sl] = { "slot": sl, "n": float(kd["n"][-1]), "until": Clock.now_ms() + 1000.0 * float(OS.get_environment("BOOSTLEFT") if OS.get_environment("BOOSTLEFT") != "" else "1510"), "total": 2400000.0 }
		sea.session.save["homestead"]["boosts"] = bs_
	# HUD_CREW: the corner as it is in a Charter, the recall not ready yet.
	if OS.get_environment("HUD_CREW") != "":
		sea._hud._ledger_btn.visible = true
		sea._hud._chest_btn.visible = true
		sea._recall_t = -9999.0
		sea._hud.set_recall(720000.0)
	# HUD_TIP: the mouse on the recall, long enough for its words.
	if OS.get_environment("HUD_TIP") != "":
		for f: int in 60:
			await process_frame
		for k: int in 3:
			var mm: InputEventMouseMotion = InputEventMouseMotion.new()
			mm.position = root.get_final_transform() * (sea._hud._recall.get_global_rect().get_center() + Vector2(k, 0))
			mm.global_position = mm.position
			mm.relative = Vector2(1, 0)
			Input.warp_mouse(mm.position)
			root.push_input(mm)
			await process_frame
		for f: int in 60:
			await process_frame
	match what:
		"dock":
			pass
		"isle", "landed":
			var isle: Dictionary = (Rules.data()["isles"] as Array)[int(OS.get_environment("ISLE"))]
			sea._boat.position = Vector2(float(isle["x"]) - 120.0, float(isle["y"]) + float(isle["r"]) + 140.0)
			for f: int in 4:
				await process_frame
			if what == "landed":
				await sea._land(isle)
			# GATHER: seconds the button has been held off an isle been to.
			if OS.get_environment("GATHER") != "":
				(sea.session.save["discoveries"] as Array).append(isle["id"])
				for f: int in 3:
					await process_frame
				if float(OS.get_environment("GATHER")) > 0.0:
					Input.action_press("reach")
					sea._hud._press_reach()
					await create_timer(float(OS.get_environment("GATHER")), true, false, true).timeout
		"hotspot":
			# SPOT: which of the three (shoal, trench, flotsam); SPOT_TIER.
			var hs: Dictionary = Hotspots.at_time(at)[0]
			for h0: Dictionary in Hotspots.at_time(at):
				if h0["kind"] == OS.get_environment("SPOT"):
					hs = h0
			if OS.get_environment("SPOT_TIER") != "":
				hs["tier"] = int(OS.get_environment("SPOT_TIER"))
			sea._boat.position = Vector2(float(hs["x"]) - float(hs["r"]) * 0.5, float(hs["y"]))
			for f: int in 3:
				await process_frame
			sea._spot_t = 99.0
		"shipyard":
			p["hull_speed_tier"] = 2.0
			# YARD_TAB: rig; YARD_SLOT: its slot; YARD_ASK: a refit
			# (lantern, hold...) pressed once; YARD_BUY: one paid for.
			p["unlocked_hats"] = ["golden", "bandana_blue", "straw"]
			p["unlocked_boats"] = ["fire"]
			sea._enter_room("shipyard")
			for f: int in 20:
				await process_frame
			var yd: ShipyardRoom = sea._room_layer.get_child(0)
			if OS.get_environment("YARD_SLOT") != "":
				yd._slot = OS.get_environment("YARD_SLOT")
			if OS.get_environment("YARD_TAB") != "":
				yd._tab = OS.get_environment("YARD_TAB")
			yd._asking = OS.get_environment("YARD_ASK")
			yd._paint()
			if OS.get_environment("YARD_BUY") != "":
				await yd._fit_out(ShipyardRoom._ladder(OS.get_environment("YARD_BUY")))
			for f: int in 40:
				await process_frame
		"yardport":
			sea._boat.position = Vector2(900, -620)
		"purse", "crewchest":
			# PURSE_TAB: crew, derby, ledger, or items, rods, scrap, lately.
			var ptab: String = OS.get_environment("PURSE_TAB")
			var pnet: CrewNet = (main as Main).net
			var me_: String = sea.session.captain_name()
			pnet.key = "a"
			pnet.hosting = OS.get_environment("PURSE_CREW") == ""
			pnet.port = 24651
			pnet.last_roster = [{ "key": "a", "name": me_, "aboard": true, "founder": true, "look": Skipper.look_of(sea.session.profile()) },
				{ "key": "b", "name": "Ben_the_Bold", "aboard": true, "look": { "color": "blue", "hat": "golden", "boat": "golden" } }, { "key": "c", "name": "Cal", "look": { "color": "ruby" } }]
			pnet.doing = { "b": ["fishing", Vector2(0, 2600)] }
			# PURSE_WANT: Ben wants a War Drum, and the cottage stands.
			if OS.get_environment("PURSE_WANT") != "":
				(func() -> void:
					sea.session.save["homestead"] = { "house": 1.0 }
					var wv: Dictionary = Js.obj(sea.session.save.get("charter"))
					wv["me"] = "a"
					wv["members"] = [{ "key": "a", "name": me_ }, { "key": "b", "name": "Ben_the_Bold", "wants": ["item:war_drum"] }]
					sea.session.changed.emit()).call_deferred()
			var lg: Array = []
			for e: Array in [[me_, 100.0, "Brought 100 ⟡ aboard"], ["Ben_the_Bold", 100.0, "Brought 100 ⟡ aboard"], ["Ben_the_Bold", -100.0, "Bought 10× Worms"], [me_, 640.0, "Sold 17 fish (market)"], ["Cal", -2400.0, "Bought the Carbon Rod"], ["Ben_the_Bold", 1500.0, "Claimed the Shallows' completion reward"], [me_, 12840.0, "Raid: Captain Krust"]]:
				lg.append({ "by": e[0], "amount": e[1], "reason": e[2] })
			var view: Dictionary = { "name": "The Salt Ledger", "crew": [me_, "Ben_the_Bold", "Cal"], "ledger": lg, "founder": true,
				"members": [{ "key": "a", "name": me_, "founder": true }, { "key": "b", "name": "Ben_the_Bold" }, { "key": "c", "name": "Cal" }],
				"crewStreak": { "n": 14, "names": [me_, "Ben_the_Bold"] }, "derbies": [{ "kind": "biggest", "winner": "Cal", "label": "Tarpon, 74 in" }, { "kind": "species", "winner": "Ben_the_Bold", "label": "9 species" }],
				"chest": { "items": { "corsair_cannon": 3.0, "war_drum": 1.0, "captains_carapace": 1.0 }, "rods": { "carbon": 1.0 }, "scrap": 140.0,
					"log": [{ "by": "Ben_the_Bold", "verb": "put", "what": "Corsair Cannon x3" }, { "by": "Cal", "verb": "take", "what": "scrap x25" }, { "by": me_, "verb": "put", "what": "War Drum" }] } }
			if OS.get_environment("PURSE_HARD") != "":
				view.merge({ "lives": 1.0, "livesMax": 4.0 })
			sea.session.save["charter"] = view
			sea.session.profile()["raid_items"] = Js.list(sea.session.profile().get("raid_items")) + ["war_drum", "war_drum"]
			sea.session.profile()["forge_scrap"] = 385.0
			if OS.get_environment("PURSE_DERBY") != "":
				pnet.fishing.derby = { "kind": "biggest", "title": "biggest fish", "by": "Ben_the_Bold", "left": 341.0, "rows": [{ "key": "b", "name": "Ben_the_Bold", "label": "Tarpon, 74 in" }, { "key": "a", "name": me_, "label": "Red Drum, 31 in" }] }
				pnet.fishing.derby_got_ms = Time.get_ticks_msec()
			var pm_: SideMenu
			if what == "crewchest":
				pm_ = CrewChest.new()
				for o_: Array in [["CHEST_SIDE", "_side"], ["CHEST_SHOW", "_show"], ["CHEST_SORT", "_sort"]]:
					if OS.get_environment(o_[0]) != "":
						pm_.set(o_[1], OS.get_environment(o_[0]))
				if OS.get_environment("CHEST_FULL") != "":
					for it_: Dictionary in Rules.data()["raidItems"]:
						view["chest"]["items"][it_["id"]] = 1.0
			else:
				pm_ = CrewSheet.new()
				(pm_ as CrewSheet).net = pnet
			if ptab != "":
				pm_._tab = ptab
			if OS.get_environment("PURSE_PICK") != "":
				pm_._picks[pm_._tab] = OS.get_environment("PURSE_PICK")
			hud._crew_menu(pm_)
		"vote":
			sea.net = (main as Main).net
			sea._on_proposed(1, "Ben", "Ben proposes Prestige 2 in The Shallows. The crew's log there is wiped; goldens stay. In return, +20% XP on every catch there for the whole crew.")
		"crew":
			sea._boat.position = Vector2(-150, 2300)
			var m: Shipmate = sea._mate("local-ben")
			m.set_mate_name("Ben_the_Bold")
			m.set_look({ "color": "blue", "hat": "golden", "boat": "fire", "rodSlug": "rod_galaxy", "hook": "/hook_gold.png" })
			m.state({ "x": 180.0, "y": 2330.0, "vx": 0.0, "vy": 0.0, "pose": "wait", "facing": 1.0 })
			var far: Shipmate = sea._mate("local-cleo")
			far.set_mate_name("Cleo")
			far.set_look({ "color": "pink" })
			far.state({ "x": 2400.0, "y": 1800.0, "pose": "rest" })
			sea.net = (main as Main).net
			# CREW_ZOOM: how far back the view is drawn; Ben alongside, at work.
			if OS.get_environment("CREW_ZOOM") != "":
				sea._zoom_to = float(OS.get_environment("CREW_ZOOM"))
				for f: int in 120:
					m.state({ "x": 180.0, "y": 2330.0, "vx": 0.0, "vy": 0.0, "pose": "wait", "facing": 1.0, "do": "Fishing the Shallows" })
					await process_frame
		"ashore":
			sea._go_ashore()
		"market":
			Prefs.set_value("market_advanced", OS.get_environment("MARKET_ADV") != "")
			if OS.get_environment("MARKET_ADV") != "":
				sea.session.profile()["fishing_xp"] = 9000000.0
			if OS.get_environment("MARKET_EMPTY") != "":
				RulesApi.run(sea.session.store, sea.session.uid, "sellEntireHold", [])
			if OS.get_environment("HYARD") != "":
				sea.session.save["homestead"] = { "house": 3.0, "yards": { "smokehouse": { "level": float(OS.get_environment("HYARD")) } } }
				sea.session.profile()["kept_fish"] = [float(str((sea.session.save["hold"] as Dictionary).keys()[0]))]
			sea._enter_room("market")
			# MARKET_SELL: "tile" sells the first stack, "all" the lot (the
			# counter's animations), shot mid-way.
			var how: String = OS.get_environment("MARKET_SELL")
			if how != "":
				for f: int in 20:
					await process_frame
				var mr: MarketRoom = sea._room_layer.get_child(0)
				var stacks: Array = mr._entries().filter(func(e: Dictionary) -> bool: return e["qty"] > 0)
				if how == "tile":
					mr._sell_picked(stacks[0], float(stacks[0]["qty"]))
				else:
					mr._sell_lot(stacks)
				for f: int in int(OS.get_environment("SELL_F")) if OS.get_environment("SELL_F") != "" else 14:
					await process_frame
		"tackle", "rods", "shelf":
			sea._enter_room("tackle")
			await process_frame
			var room: TackleRoom = sea._room_layer.get_child(0)
			if what == "rods":
				room._open("rod")
			if what == "shelf":
				# WORMS=taken: after the day's free ones.
				if OS.get_environment("WORMS") == "taken":
					Harbour.claim_worms(room.session.store, room.session.uid)
				room._open("bait")
			if OS.get_environment("TACKLE") == "rod" and OS.get_environment("TACKLE_SHOW") == "":
				var ri: Dictionary = Js.obj(room.session.save.get("rodItems")).duplicate()
				for r: Dictionary in Rules.data()["rods"]:
					if Rules.rod_has_unique_effect(r) or float(r["tier"]) == 14.0:
						ri[str(r["id"])] = 1.0
				room.session.save["rodItems"] = ri
				p["completionist_effects"] = []
			if OS.get_environment("TACKLE") != "":
				p["unlocked_hats"] = ["brown", "gray"]
				p["has_auto_caster"] = true
				p["has_phantom_hook"] = true
				room._open(OS.get_environment("TACKLE"))
				# TACKLE_SHOW=unowned: a captain without the special rods, and what is not theirs.
				if OS.get_environment("TACKLE_SHOW") != "":
					room._ownership = OS.get_environment("TACKLE_SHOW")
				if OS.get_environment("TACKLE_FORGE") != "":
					room._forging = true
					room._comp_pick = [13.0, 10.0]
				if OS.get_environment("TACKLE_PICK") != "":
					var tk: String = OS.get_environment("TACKLE_PICK")
					room._picks[room.section] = (float(tk) if room.section == "rod" else int(tk)) if tk.is_valid_float() else tk
				room.rebuild()
		"buyer":
			var b: Buyer = sea._buyers[0]
			sea._boat.position = b.position + Vector2(-60, 200)
			for f: int in 3:
				await process_frame
			sea._hail(b)
		"wanderers", "peddler", "runner":
			# Someone near the Shallows' edge with a bait bundle, or (at night,
			# in the Ancient Deep) a blockade runner, hailed.
			var now: float = Clock.now_ms()
			var want: String = "wager" if what == "runner" else "bait"
			var step: float = SeaClock.CYCLE_MS if want == "wager" else 600000.0
			var t: Dictionary = {}
			for k: int in 400:
				for x: Dictionary in Traders.around(0, 6000 if want == "bait" else 18000, 9000 if want == "bait" else 6000, Traders.sea_day(now + k * step), now + k * step):
					if x["deal"] == want:
						t = x
						break
				if not t.is_empty():
					var then: float = now + k * step
					Clock.install(func() -> float: return then)
					sea._trader_cell = ""
					break
			if t.is_empty():
				# No trader with this deal in the 400 steps searched (the sea's
				# day decides who sails): nothing to show, said plainly.
				print("  no %s trader in reach today; nothing to shoot" % want)
				quit()
				return
			var dp: Dictionary = Folk.drift_pos(float(t["x"]), float(t["y"]), float(t["driftR"]), float(t["driftRate"]), float(t["driftPhase"]), Clock.now_ms() / 1000.0)
			sea._boat.position = Vector2(float(dp["x"]) - 120.0, float(dp["y"]) + 160.0)
			for f: int in 4:
				await process_frame
			if what != "wanderers":
				sea._hail_wanderer(sea._strangers[t["key"]])
		"regular", "talk", "crest":
			var meg: Wanderer = sea._regulars["folk:meg"]
			sea._boat.position = meg.position + Vector2(-60, 200)
			for f: int in 3:
				await process_frame
			if what != "regular":
				sea._hail_wanderer(meg)
				for f: int in 3:
					await process_frame
				var tp: TraderPanel = sea._hud_layer.get_child(sea._hud_layer.get_child_count() - 1)
				await tp._open_scene()
				var sc: FolkScene = tp.get_child(tp.get_child_count() - 1)
				if what == "crest":
					sc._raise_crest(4, "I don't say this. I am saying it now. You're all right.")
				else:
					sc.rap["points"] = 9.0
					sc._gain({ "points": 10.0, "tier": 1, "tierUp": null })
					sc._line.finish()
					# FT_WHO, FT_TIER, FT_LINE: one regular saying one line.
					var fw: String = OS.get_environment("FT_WHO")
					if fw != "":
						sc.queue_free()
						var fs: FolkScene = FolkScene.new()
						fs.session = sea.session
						fs.folk = Folk.by_id(fw)
						var ft: int = int(OS.get_environment("FT_TIER"))
						fs.rap = { "points": [0.0, 5.0, 16.0, 40.0, 80.0][ft], "tier": ft }
						sea._hold(fs, sea._hud_layer)
						await process_frame
						fs._line.finish()
						fs._say("So how have you been?", str(fs.folk["lines"][ft][int(OS.get_environment("FT_LINE"))]))
						fs._line.finish()
			else:
				sea._regulars["folk:meg"].done = false
				# REG_HAIL: a regular hailed, by id, as a true friend.
				var who_id: String = OS.get_environment("REG_HAIL")
				if who_id != "":
					sea._hail_wanderer(sea._regulars["folk:" + who_id])
					await process_frame
					await process_frame
					var rp: TraderPanel = sea._hud_layer.get_child(sea._hud_layer.get_child_count() - 1)
					rp._rap = { "tier": 4, "points": 99.0 }
					rp._draw_all()
		"portal", "portalsheet", "deadportal":
			if what != "deadportal":
				sea.session.save["discoveries"] = ["shallows-0", "open_waters-0", "deep-0"]
				p["portal_tier"] = 3.0
			else:
				sea.session.save["discoveries"] = []
				p["portal_tier"] = 1.0
			# PHOUSE: the house that opens it, with bays finished for the north.
			if OS.get_environment("PHOUSE") != "":
				p["portal_tier"] = 1.0
				p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[59])
				p["finn_quests_done"] = (Finn.chapter_quests("the_hand") + Finn.chapter_quests("the_deep")).map(func(q: Dictionary) -> String: return q["id"])
				p["raid_node_progress"] = { "cleared": ["chapter_1_class", "chapter_2_class"] }
				p["recall_from"] = { "x": 0.0, "y": 5350.0 }
				sea.session.save["homestead"] = { "house": float(OS.get_environment("PHOUSE")) }
			sea._portal_state()
			sea._boat.position = Vector2(float(Portal.AT["x"]) - 80.0, float(Portal.AT["y"]) + 60.0)
			for f: int in 3:
				await process_frame
			if what == "portalsheet":
				sea._open_portal()
				await process_frame
				var sh: PortalSheet = sea._hud_layer.get_child(sea._hud_layer.get_child_count() - 1)
				if OS.get_environment("PPICK") != "":
					sh._choose(OS.get_environment("PPICK"))
				elif OS.get_environment("PHOUSE") == "" or OS.get_environment("PTIER") != "":
					sh._choose(int(OS.get_environment("PTIER")) if OS.get_environment("PTIER") != "" else 4)
			# RIDE: seconds into the passage to Open Waters.
			if OS.get_environment("RIDE") != "":
				sea._warp(0.0, 5350.0, Color(str(Portal.tier_def(int(OS.get_environment("PTIER")) if OS.get_environment("PTIER") != "" else 2)["accent"])))
				await create_timer(float(OS.get_environment("RIDE"))).timeout
		"front", "frontedge":
			# A front of the kind FRONT_KIND (default tempest), the view at its
			# heart or (frontedge) on its leading edge.
			_to_front(sea, OS.get_environment("FRONT_KIND") if OS.get_environment("FRONT_KIND") != "" else "tempest", 0.5 if what == "front" else -1.0)
			for f: int in 160:
				await process_frame
		"current":
			var lane: Dictionary = (Rules.data()["flow"]["currents"] as Array)[0]
			var a0: Array = lane["pts"][12]
			var a1: Array = lane["pts"][22]
			sea._boat.position = Vector2(float(a0[0]), float(a0[1]))
			var dir: Vector2 = (Vector2(float(a1[0]), float(a1[1])) - sea._boat.position).normalized()
			sea._boat.heading = dir.angle()
			sea._boat.target = Vector2(float(a1[0]), float(a1[1]))
			for f: int in 240:
				await process_frame
		"chart", "chartzoom", "course":
			sea._boat.position = Vector2(-1500, 2600)
			# CHART_TOWER: the Watchtower's level. CHART_TO="x,y": bound for.
			if OS.get_environment("CHART_TOWER") != "":
				sea.session.save["homestead"] = { "house": 3.0, "yards": { "watchtower": { "level": float(OS.get_environment("CHART_TOWER")) } } }
				for ci: Dictionary in Rules.data()["isles"]:
					if ci["band"] != "ancient_deep":
						(sea.session.save["discoveries"] as Array).append(ci["id"])
				p["isle_timber"] = { str(Rules.data()["isles"][0]["id"]): float(SeaClock.month(Clock.now_ms())) }
				sea._fog.fill(255)
			var bound: Vector2 = Vector2(9000, 9000)
			if OS.get_environment("CHART_TO") != "":
				bound = Vector2(float(OS.get_environment("CHART_TO").get_slice(",", 0)), float(OS.get_environment("CHART_TO").get_slice(",", 1)))
			sea._course.set_to(bound, "Abyss edge", what == "course")
			print("course: %d s, %d s sooner" % [int(sea._course.eta()), int(sea._course.saved)])
			# CHART_HUNT: the Smithy at 3 and two things pinned.
			if OS.get_environment("CHART_HUNT") != "":
				sea.session.save["homestead"] = { "house": 3.0, "yards": { "smithy": { "level": 3.0 } } }
				p["wants"] = ["item:krusts_carapace", "item:war_drum"]
				var cd: Array = []
				for cn: Dictionary in Campaign.nodes():
					if cn["id"] == "cartographer":
						break
					cd.append(cn["id"])
					if cn.get("raidId") != null:
						sea.session.store.add_clear(sea.session.uid, str(cn["raidId"]), 400000.0)
				p["raid_node_progress"] = { "cleared": cd, "choices": {} }
				p["has_completed_practice_raid"] = true
				sea._campaign.refresh()
				sea._xfog.bits.fill(255)
			for f: int in 30:
				await process_frame
			if what != "course":
				sea._open_chart()
				await process_frame
				if what == "chart":
					sea._chart._scale_to = sea._chart._fit_scale() * 1.1
					sea._chart._center = Vector2(0, 9500)
				else:
					sea._chart._scale_to = 0.07
					sea._chart._center = Vector2(500, 1500)
				for f: int in 40:
					await process_frame
				if OS.get_environment("CHART_HOUSE") != "":
					sea.session.save["homestead"] = { "house": float(OS.get_environment("CHART_HOUSE")) }
				if what == "chartzoom":
					# CHART_MARK: which kind of mark is picked (a regular).
					var mk: String = OS.get_environment("CHART_MARK") if OS.get_environment("CHART_MARK") != "" else "regular"
					var marks: Array = sea._chart._all_marks().filter(func(m: Dictionary) -> bool: return m["kind"] == mk)
					# CHART_NAME: that one by name. CHART_AT="x,y,scale": the look.
					var nm: String = OS.get_environment("CHART_NAME")
					if nm != "":
						marks = marks.filter(func(m: Dictionary) -> bool: return m["name"] == nm)
					if not marks.is_empty():
						sea._chart._show(marks[0])
					var ca: PackedStringArray = OS.get_environment("CHART_AT").split(",", false)
					if ca.size() == 3:
						sea._chart._center_to = Vector2(float(ca[0]), float(ca[1]))
						sea._chart._scale_to = float(ca[2])
						await create_timer(1.2).timeout
			else:
				for f: int in 60:
					await process_frame
		"bottle":
			var bs: Array = Explore.bottles_around(0, 3000, 6000, Clock.now_ms())
			if not bs.is_empty():
				var bp: Dictionary = Explore.bottle_pos(bs[0], Clock.now_ms() / 1000.0)
				sea._boat.position = Vector2(float(bp["x"]) - 220.0, float(bp["y"]) + 40.0)
			sea._zoom_to = 1.5
			for f: int in 90:
				await process_frame
		"kelp":
			var bed: Dictionary = (Rules.data()["flow"]["kelp"] as Array)[3]
			sea._boat.position = Vector2(float(bed["x"]) - float(bed["r"]) * 0.3, float(bed["y"]))
			sea._zoom_to = 1.0
			for f: int in 60:
				await process_frame
		"cloud":
			sea._boat.position = Vector2(-1500, 2600)
			sea._sky._next = 0.0
			await process_frame
			await process_frame
			for c: Dictionary in sea._sky._clouds:
				if c["on"]:
					c["x"] = sea._boat.position.x - float(c["w"]) * 0.7
					c["y"] = sea._boat.position.y - 260.0
					c["age"] = 5.0
			for f: int in 20:
				await process_frame
		"digsite":
			var site: Dictionary = (Rules.data()["digSites"] as Array)[0]
			sea._boat.position = Vector2(float(site["x"]) + 160.0, float(site["y"]) + 60.0)
			for f: int in 90:
				await process_frame
		"bloom":
			p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[89])
			sea._boat.position = Vector2(300, 14100)
			sea._boat.heading = 0.0
			sea._boat.target = Vector2(1400, 14300)
			for f: int in 90:
				await process_frame
		"angler":
			# Finn (The Long Cast). FINN_STEP: "sea" (him on the water with his
			# mark, the story line), "talk" (the first meeting), "offer" (his
			# lines run through to the slip), "half" (a job half done, the line
			# under the level bar), "ready" (the job done: the slip and Hand it
			# over), "sealed" (the seal pressed).
			var step: String = OS.get_environment("FINN_STEP")
			var h: Dictionary = Finn.haunt(0, 1)
			sea._boat.position = Vector2(float(h["x"]) + 230.0, float(h["y"]) + 140.0)
			var sv: Dictionary = sea.session.save
			sv["profile"]["finn_encounters"] = 0
			sv["profile"]["finn_seen_beats"] = []
			sv["profile"]["finn_quest"] = null
			sv["profile"]["finn_quests_done"] = []
			sv["profile"]["finn_revealed"] = false
			if step in ["half", "ready", "sealed"]:
				Finn.speak(sea.session.store, sea.session.uid, 0.0)
				var sp: Dictionary = {}
				for f: Dictionary in sv["species"]:
					if f["habitat"] == "shallows":
						sp = f
						break
				var lt: Dictionary = sv["lifetime"]
				var k: String = Js.key(sp["id"])
				var n0: float = Js.num((lt.get(k, {}) as Dictionary).get("n"))
				lt[k] = { "n": n0 + (5.0 if step == "half" else 8.0), "last": "2026-10-01T00:00:00.000Z" }
			for f: int in 70:
				await process_frame
			if step == "catch":
				# Finn landing one: the shot mid-arc.
				sea._finn._next_catch = 0.0
				for f: int in int(OS.get_environment("CATCH_F")) if OS.get_environment("CATCH_F") != "" else 62:
					await process_frame
			if step in ["talk", "offer", "ready", "sealed"]:
				sea._open_finn()
				for f: int in 40:
					await process_frame
				var sc: FinnScene = null
				for c: Node in sea._hud_layer.get_children():
					if c is FinnScene:
						sc = c
				if step == "offer":
					for i: int in 12:
						sc._line.finish()
						await process_frame
						if not sc._queue.is_empty():
							sc._next_line()
						for f: int in 4:
							await process_frame
					for f: int in 40:
						await process_frame
				elif step == "sealed":
					for f: int in 30:
						await process_frame
					sc._turn_in()
					for f: int in 26:
						await process_frame
				else:
					for f: int in 160:
						await process_frame
		"journal", "chaptercard":
			# The Journal (JOURNAL_TAB story or people), or a chapter card
			# (CARD_CLOSING set for the closing one), on a captain partway in.
			var sv2: Dictionary = sea.session.save
			sv2["profile"]["finn_quests_done"] = Array(OS.get_environment("FINN_DONE").split(",")) if OS.get_environment("FINN_DONE") != "" else ["q1", "q2", "q3", "q21", "q22", "q23", "q4"]
			sv2["profile"]["finn_seen_beats"] = ["e1", "e2", "e3", "e4", "e5", "e6", "e7", "e8"]
			sv2["profile"]["finn_encounters"] = 14
			sv2["profile"]["finn_quest"] = null
			Finn.speak(sea.session.store, sea.session.uid, 14.0)
			for f: int in 30:
				await process_frame
			for f0: Dictionary in Folk.roster().slice(0, 4):
				Folk._ensure(sea.session.store, f0["id"])
				Folk._row(sea.session.store, f0["id"])["points"] = [40.0, 16.0, 6.0, 2.0][Folk.roster().find(f0)]
			if what == "journal":
				hud.open_journal(OS.get_environment("JOURNAL_TAB") if OS.get_environment("JOURNAL_TAB") != "" else "story")
			else:
				var cc: ChapterCard = ChapterCard.new()
				# CARD_CH: which chapter, 1 to 5.
				cc.chapter = Finn.chapters()[int(OS.get_environment("CARD_CH")) - 1 if OS.get_environment("CARD_CH") != "" else 1]
				cc.closing = OS.get_environment("CARD_CLOSING") != ""
				hud.add_child(cc)
			for f: int in int(OS.get_environment("SHOT_F")) if OS.get_environment("SHOT_F") != "" else 120:
				await process_frame
		"den":
			# The Den. DEN_GAME: slots, roulette or blackjack; DEN_PLAY: 1 plays
			# one round and shoots it mid-way (DEN_F frames in).
			var dp: Dictionary = sea.session.profile()
			dp["casino_chips"] = 2500.0
			dp["fishing_xp"] = float(Rules.data()["xpTable"][29])
			# DEN_CREW: 2 to 4, that many captains at one shared table, bets
			# down and ready but you.
			var crew: int = int(OS.get_environment("DEN_CREW"))
			if crew > 0:
				Charter.dir_override = "user://shot_charters"
				var ch: Charter = Charter.found("The Salt Hand", false, "b0", "Kong")
				var tb: DenTables = DenTables.live
				tb.charter = ch
				ch.tables = tb
				tb.get_parent().set("key", "b0")
				var mates: Array = [ch.session_for("b0")]
				for o: Array in [["b1", "Anna"], ["b2", "Ben"], ["b3", "Old Barnaby"]].slice(0, crew - 1):
					mates.append(ch.add_member(o[0], o[1]))
				var tg: String = OS.get_environment("DEN_GAME")
				for m: Session in mates:
					m.store.me(m.uid)["fishing_xp"] = float(Rules.data()["xpTable"][29])
					m.store.me(m.uid)["casino_chips"] = 2500.0
				for m: Session in mates.slice(1):
					await ch.run(m, "denTable", [tg, "sit"])
					if tg == "roulette":
						await ch.run(m, "denTable", [tg, "bets", { "bets": [{ "type": "color", "target": "red", "amount": 50.0 }], "ready": true }])
					else:
						await ch.run(m, "denTable", [tg, "ready", 50.0])
				var room: DenRoom = DenRoom.new()
				room.session = mates[0]
				room.game = tg
				sea._room_layer.add_child(room)
				for f: int in 200:
					await process_frame
				if OS.get_environment("DEN_PLAY") != "":
					room._table.get_child(room._table.get_child_count() - 1).call("play_for_shot")
				for f: int in int(OS.get_environment("DEN_F")):
					await process_frame
				root.get_texture().get_image().save_png(out)
				Clock.install(Callable())
				quit()
				return
			sea._enter_room("den")
			for f: int in 20:
				await process_frame
			var den: DenRoom = sea._room_layer.get_child(0)
			if OS.get_environment("DEN_GAME") != "":
				den._open(OS.get_environment("DEN_GAME"))
				for f: int in 10:
					await process_frame
			if OS.get_environment("DEN_FORCE") != "":
				dp["slots_force_next"] = OS.get_environment("DEN_FORCE")
			if OS.get_environment("DEN_PLAY") != "":
				var g: Node = den._table.get_child(den._table.get_child_count() - 1)
				g.call("play_for_shot")
			for f: int in int(OS.get_environment("DEN_F")) if OS.get_environment("DEN_F") != "" else 20:
				await process_frame
		"parlor":
			# The Parlor. PARLOR_TAB: board, king or capstan; PARLOR_PLAY: 1
			# turns the first card (or reveals the rung, or spins); PARLOR_F
			# frames after.
			var pp: Dictionary = sea.session.profile()
			pp["fishing_xp"] = float(Rules.data()["xpTable"][29])
			Parlor.board(sea.session.store, sea.session.uid)
			Parlor._p(sea.session.store, sea.session.uid)["dealt_at"] = Clock.now_ms() - 28800000.0 * 4.0
			# A new week's ladder, whatever the last photo did.
			Parlor._p(sea.session.store, sea.session.uid)["king"] = {}
			var pr: ParlorRoom = ParlorRoom.new()
			pr.session = sea.session
			pr.tab = OS.get_environment("PARLOR_TAB") if OS.get_environment("PARLOR_TAB") != "" else "board"
			sea._room_layer.add_child(pr)
			for f: int in 20:
				await process_frame
			if OS.get_environment("PARLOR_PLAY") != "":
				pr.play_for_shot()
				# PARLOR_PICK (board or king): right, wrong or 0-3, once the
				# question is on the slate.
				if OS.get_environment("PARLOR_PICK") != "":
					for f: int in 70:
						await process_frame
					pr.pick_for_shot(OS.get_environment("PARLOR_PICK"))
			for f: int in int(OS.get_environment("PARLOR_F")) if OS.get_environment("PARLOR_F") != "" else 30:
				await process_frame
		"crossing":
			# North over the seam and back (run with --write-movie): the
			# boat changes, the row changes, the name over the water.
			sea._boat.position = Vector2(North.GATE_X, Explore.NORTH_WALL + 520.0)
			sea._boat.heading = -PI / 2.0
			for f: int in 20:
				await process_frame
			sea._boat.target = Vector2(North.GATE_X, Explore.NORTH_WALL - 900.0)
			# CROSS_STOP=1: held as she is over it, her first time (2: on the way back).
			if OS.get_environment("CROSS_STOP") != "":
				sea.session.profile()["crossed_seam"] = null
				sea.session.profile()["crossed_back"] = null
				while not sea._boat.on_ship:
					await process_frame
				if OS.get_environment("CROSS_STOP") == "2":
					await create_timer(0.5).timeout
					sea._boat.target = Vector2(North.GATE_X, Explore.NORTH_WALL + 900.0)
					while sea._boat.on_ship:
						await process_frame
				await create_timer(2.2).timeout
			else:
				for f: int in 170:
					await process_frame
				sea._boat.target = Vector2(North.GATE_X, Explore.NORTH_WALL + 700.0)
				for f: int in 170:
					await process_frame
		"film":
			# One whole cast, for a film (run with --write-movie and --fixed-fps):
			# a moment still, the cast, a short wait, the bite, a perfect
			# strike, the fight and the card.
			sea._boat.position = Vector2(-1500, 2600)
			sea._zoom_to = 2.4
			sea._camera.zoom = Vector2(2.4, 2.4)
			hud._close_card()
			hud._set_phase("idle")
			# The rules keep real time; jump their clock past the wait, as
			# the smoke test does, so the film can cut the wait short.
			var ahead: Array = [0.0]
			Clock.install(func() -> float: return Time.get_unix_time_from_system() * 1000.0 + float(ahead[0]))
			for f: int in 30:
				await process_frame
			hud.cast()
			for f: int in 6:
				await process_frame
			ahead[0] = float(hud._shot["waitMs"]) + 1000.0
			hud._wait_left = 2.6
			var guard: int = 0
			while hud.phase != "hooked" and guard < 900:
				guard += 1
				await process_frame
			for f: int in 24:
				await process_frame
			guard = 0
			while hud._dial.zone_at(hud._dial.angle) != "perfect" and guard < 900:
				guard += 1
				await process_frame
			hud._dial.strike()
			for f: int in 100:
				await process_frame
		"fight":
			# Mid-fight: strike (FIGHT_R: perfect, catch, miss, penalty) and
			# shoot FIGHT_T seconds in.
			sea._boat.position = Vector2(-1500, 2600)
			sea._zoom_to = 2.0
			sea._camera.zoom = Vector2(2.0, 2.0)
			sea._boat.set_pose("wait")
			for f: int in 20:
				await process_frame
			var res: String = OS.get_environment("FIGHT_R") if OS.get_environment("FIGHT_R") != "" else "perfect"
			# FIGHT_FISH: this species on the line.
			if OS.get_environment("FIGHT_FISH") != "":
				for sp0: Dictionary in sea.session.save["species"]:
					if sp0["name"] == OS.get_environment("FIGHT_FISH"):
						hud._shot["fishId"] = sp0["id"]
			hud._on_struck(res, 0.0)
			await create_timer(float(OS.get_environment("FIGHT_T")) if OS.get_environment("FIGHT_T") != "" else 0.4).timeout
			# Held there while the picture is taken.
			Engine.time_scale = 0.001
		"waitrest":
			# The same boat, waiting then reeled in: does the hull move?
			sea._boat.position = Vector2(-1500, 2600)
			sea._zoom_to = 2.2
			sea._camera.zoom = Vector2(2.2, 2.2)
			sea._boat.set_pose("wait")
			for f: int in 30:
				await process_frame
			var im: Image = root.get_viewport().get_texture().get_image()
			im.save_png(OS.get_cmdline_user_args()[0].replace(".png", "_a.png"))
			sea._boat.set_pose("rest")
			for f: int in 2:
				await process_frame
		"waiting":
			sea._boat.position = Vector2(-1500, 2600)
			sea._zoom_to = 1.4
			sea._boat.set_pose("wait")
			for f: int in 40:
				await process_frame
		"wake", "still":
			sea._boat.position = Vector2(-1500, 2600)
			if what == "wake":
				sea._sky._next = 0.0
				sea._boat.heading = 0.3
				sea._boat.target = Vector2(2500, 3800)
				if OS.get_environment("ZOOM") != "":
					sea._zoom_to = float(OS.get_environment("ZOOM"))
				for f: int in 160:
					await process_frame
				# WTURN: then hard over, for this many frames.
				if OS.get_environment("WTURN") != "":
					sea._boat.target = sea._boat.position + Vector2(-900, 1500)
					for f: int in int(OS.get_environment("WTURN")):
						await process_frame
			else:
				sea._zoom_to = 1.6
				for f: int in 200:
					await process_frame
		"hunt":
			# The crew's great fish. HUNT: "near", "gather", "fight", "dark",
			# "pull", "chart"; "landed". SHOT_F frames more.
			var hn: String = OS.get_environment("HUNT") if OS.get_environment("HUNT") != "" else "fight"
			var net2: CrewNet = CrewNet.new()
			net2.key = "anna"
			root.add_child(net2)
			sea.net = net2
			for mk: Array in [["ben", "Ben_the_Bold", Vector2(620, -60), "ruby"], ["cal", "Cal", Vector2(-600, 90), "blue"]]:
				var hm: Shipmate = sea._mate(str(mk[0]))
				hm.set_mate_name(str(mk[1]))
				hm.set_look(Skipper.look_of(p).merged({ "color": mk[3] }, true))
				var hp: Vector2 = CrewHunt.spot() + (mk[2] as Vector2)
				hm.state({ "x": hp.x, "y": hp.y, "facing": 1.0 if mk[0] == "cal" else -1.0, "pose": "wait" })
			sea._boat.position = CrewHunt.spot() + Vector2(-40, 330)
			sea._landlord = GreatShadow.put(sea, CrewHunt.def())
			var hv: CrewHuntView = CrewHuntView.new()
			hv.sea = sea
			hv.hunt = net2.hunt
			hv.my_key = "anna"
			sea._hud_layer.add_child(hv)
			sea._hunt = hv
			for f: int in 120:
				await process_frame
			var hrows: Array = [{ "key": "anna", "name": "Anna", "dark": hn == "dark", "pulled": hn == "pull", "perfects": 6, "tries": 11 }, { "key": "ben", "name": "Ben_the_Bold", "dark": false, "pulled": false, "perfects": 8, "tries": 12 }, { "key": "cal", "name": "Cal", "dark": false, "pulled": hn == "pull", "perfects": 1, "tries": 9 }]
			var hst: Dictionary = { "phase": "fight", "why": "", "rows": hrows, "part": 1 if hn != "fight" else 0, "left": 52.0, "full": 90.0, "chain": 4, "pull": hn == "pull", "last": {}, "won": {}, "secs": 214.0, "pullSecs": 11.0 }
			if hn == "gather":
				hst["phase"] = "muster"
				hst["secs"] = 14.0
			elif hn == "landed":
				hst["phase"] = "won"
				hst["won"] = { "secs": 171.0, "best": true, "first": false, "was": 198.0, "pay": { "anna": { "xp": 876.0, "coin": 1500.0 } } }
				hv._landed(hst)
			elif hn == "chart":
				sea._open_chart()
				await create_timer(0.8).timeout
				sea._chart._show(sea._chart._all_marks().filter(func(m: Dictionary) -> bool: return m["kind"] == "great" and (m["data"] as Dictionary).has("long"))[0])
			if hn in ["fight", "dark", "pull", "gather"]:
				net2.hunt._state(hst)
				await create_timer(1.6).timeout
				if hn == "fight":
					net2.hunt._state(hst.merged({ "chain": 5, "last": { "n": 1, "key": "ben", "name": "Ben_the_Bold", "result": "perfect", "off": 6.0, "lit": "" } }, true))
			for f: int in int(OS.get_environment("SHOT_F")) if OS.get_environment("SHOT_F") != "" else 40:
				await process_frame
		"great", "greatfight", "greatland":
			# A great fish (GREAT_JOB: its job): on the water, on the dial
			# (GREAT_STAGE, SHOT_F frames in), or landed.
			p["finn_quest"] = { "id": OS.get_environment("GREAT_JOB") if OS.get_environment("GREAT_JOB") != "" else "q23" }
			var before: Array = []
			for fq: Dictionary in Finn.quests():
				if fq["id"] == p["finn_quest"]["id"]:
					break
				before.append(fq["id"])
			p["finn_quests_done"] = before
			var gd: Dictionary = GreatFish.asked(p)
			sea._boat.position = GreatFish.spot(gd) + Vector2(-60, 215)
			for f: int in 150:
				await process_frame
			if what == "greatfight":
				hud._cast_zone = gd["zone"]
				hud._shot = { "fishId": gd["speciesId"], "catchDifficulty": gd["difficulty"], "biteRarity": 5.0, "waitMs": 3000.0, "great": gd["id"] }
				hud._mods = hud._tackle()
				hud._bite()
				for f: int in maxi(0, int(OS.get_environment("GREAT_STAGE")) - 1):
					hud._loop._next_phase("catch")
					await create_timer(1.3).timeout
			elif what == "great" and OS.get_environment("GREAT_CHART") != "":
				sea._open_chart()
				for f: int in 20:
					await process_frame
				if OS.get_environment("GREAT_CHART") == "marks":
					for m: Dictionary in sea._chart._all_marks():
						print("MARK ", m["kind"], " ", m["name"], " ", m.get("at", m.get("pos")))
				sea._chart._show(sea._chart._all_marks().filter(func(m: Dictionary) -> bool: return m["kind"] == "great")[0])
			elif what == "greatland":
				# GREAT_SHOW=id|name|said|species: a painting whose fight is not built yet.
				var show: PackedStringArray = OS.get_environment("GREAT_SHOW").replace("_", " ").split("|")
				if show.size() == 4:
					gd = { "id": show[0].replace(" ", "_"), "name": show[1], "said": show[2], "speciesId": float(show[3]) }
				hud._loop._scene("great", gd.merged({ "perfect": true }))
			for f: int in int(OS.get_environment("SHOT_F")) if OS.get_environment("SHOT_F") != "" else 60:
				await process_frame
		"boss":
			sea._boat.position = Vector2(0, 19000)
			p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[89])
			hud._cast_zone = "ancient_deep"
			hud._shot = { "fishId": float(OS.get_environment("BOSS_ID")) if OS.get_environment("BOSS_ID") != "" else 147.0, "catchDifficulty": 5.0, "biteRarity": 5.0, "waitMs": 9000.0, "vigilRank": float(OS.get_environment("BOSS_RANK")) if OS.get_environment("BOSS_RANK") != "" else 3.0 }
			hud._mods = hud._tackle()
			hud._bite()
			# (Its zones, not a blackout, in the photo.)
			hud._dial.blackout_chance = 0.0
		"slain", "finn", "rankup", "capstone":
			var a: AncientScenes = AncientScenes.new()
			a.kind = { "slain": "slain", "finn": "finn", "rankup": "rank_up", "capstone": "capstone" }[what]
			a.data = { "id": 146.0, "name": "Mosasaurus", "count": 3, "total": 6, "beat": (Rules.data()["finnAncientBeats"] as Dictionary)["146"], "from": 2.0, "to": 3.0, "wall": ["", "Dunkleosteus", "Mosasaurus", "Basilosaurus", "", ""], "species": func(id: float) -> Variant: return sea.session.store.species(id) }
			# RANK: the rank it came up to; SHOT_F: frames in.
			if OS.get_environment("RANK") != "":
				a.data["to"] = float(OS.get_environment("RANK"))
			hud.add_child(a)
			# FINN_LINE: that line of his, all of it said.
			if OS.get_environment("FINN_LINE") != "":
				for f: int in 90:
					await process_frame
				a._start_line(int(OS.get_environment("FINN_LINE")))
				a._line_t = 60.0
				for f: int in 40:
					await process_frame
		"stuck":
			# STUCK: full (a full hold), gate (no crew at the Sea Gate), call
			# (the chart calls a new captain), chart (their first look at it).
			var sk: String = OS.get_environment("STUCK")
			sea._boat.position = Vector2(0, 2600)
			if sk == "full":
				sea.session.store.save["hold"] = { "1": 9999.0 }
				if OS.get_environment("HYARD") != "":
					sea.session.save["homestead"] = { "house": 3.0, "yards": { "storehouse": { "level": float(OS.get_environment("HYARD")) } } }
				hud.refresh()
			elif sk == "gate":
				sea.session.store.save["crew"] = []
				load("res://game/sea_ports.gd").open_sea_gate(sea)
				sea._boat.position = Vector2(0, North.SEA_GATE.y + 500.0)
				sea._boat.target = Vector2(0, North.SEA_GATE.y - 900.0)
				for i: int in 400:
					await process_frame
					if sea._gate_note_t > 0.0:
						break
				print("STUCK gate_open=%s note=%.1f" % [North.gate_open, sea._gate_note_t])
			else:
				p["fishing_xp"] = 0.0
				Prefs.set_value(FishingHud.chart_key(sea.session.uid), false)
				hud._call_t = FishingHud.CALL_AFTER
				if sk == "chart":
					sea._open_chart()
			await create_timer(1.6).timeout
		"levelwall":
			# The level wall: a low captain sailing out at the next water's rim
			# is held there (prints where she ended and where the wall is).
			var wl: Dictionary = Chart.level_wall(sea.session.level())
			var r0: float = float(wl["r"]) - 300.0
			sea._boat.position = Vector2(0, r0)
			sea._boat.heading = PI / 2.0
			sea._boat.target = Vector2(0, r0 + 3000.0)
			for f: int in 300:
				await process_frame
			print("LEVELWALL level=%d wall=%s at=%.0f line=%s" % [sea.session.level(), wl["r"], sea._boat.position.length(), wl["line"]])
		"loadout":
			# A captain with things to wear. LOCK_TAB, LOCK_SLOT, LOCK_PICK (what
			# is pressed there), LOCK_TRY (an option pointed at, by its place).
			p["unlocked_hats"] = ["golden", "cheetah", "fuego", "gray"]
			p["unlocked_boats"] = ["oak", "fire", "golden"]
			p["unlocked_pets"] = ["parrot_red", "seal_brown", "crab_blue"]
			p["crate_stash"] = { "gold": 2.0, "wooden": 3.0, "ancient": 1.0 }
			hud._open_loadout()
			await _locker_to(sea)
		"hold":
			if OS.get_environment("HYARD") != "":
				sea.session.save["homestead"] = { "house": 3.0, "yards": { "smokehouse": { "level": float(OS.get_environment("HYARD")) } } }
				sea.session.profile()["kept_fish"] = [float(str((sea.session.save["hold"] as Dictionary).keys()[0]))]
			hud._open_hold()
			for f: int in 70:
				await process_frame
		"wheel":
			sea._open_wheel()
			for f: int in 30:
				await process_frame
		"beast":
			# BEAST: which animal, BEAST_T: how many seconds into its passing.
			var bid: String = OS.get_environment("BEAST")
			var spots: Dictionary = { "shallows": 3200.0, "open_waters": 6000.0, "deep": 9800.0, "abyss": 14500.0, "ancient_deep": 21000.0 }
			var bd: Dictionary = Sightings.def(bid)
			var where: Vector2 = Vector2.from_angle(1.15) * float(spots[bd["waters"][0]])
			sea._boat.position = where
			var bt: float = float(OS.get_environment("BEAST_T")) if OS.get_environment("BEAST_T") != "" else 12.0
			var ticks: float = Time.get_ticks_msec()
			Clock.install(func() -> float: return at + Time.get_ticks_msec() - ticks)
			var be: Dictionary = { "key": "shot", "id": bid, "t0": at - bt * 1000.0, "dur": float(bd["dur"]), "at": Vector2.ZERO, "dir": 0.25, "ph": 0.4, "n": int(bd["n"][1]), "seed": 5 }
			be["at"] = where + (Vector2(60, 230) if bid != "shadow" else Vector2(120, 60)) - Sightings.pos(be, bt + 1.5)
			Sightings.forced = [be]
			if OS.get_environment("BEAST_SAIL") != "":
				sea._boat.velocity = Vector2(280, 0)
			await create_timer(2.6).timeout
			Engine.time_scale = 0.001
		"find":
			# FIND: which kind; FIND_OPEN: its panel up; FIND_PART: that part of it.
			var fid: String = OS.get_environment("FIND")
			var fw: String = Finds.def(fid)["waters"][-1 if fid == "wreck" else 0]
			var fspots: Dictionary = { "shallows": 3200.0, "open_waters": 6000.0, "deep": 9800.0, "abyss": 14500.0, "ancient_deep": 21000.0 }
			sea._boat.position = Vector2.from_angle(1.15) * float(fspots["deep" if fid == "wreck" else fw])
			Finds.forced = [{ "key": "shot", "id": fid, "at": sea._boat.position + Vector2(190, 120), "t0": at - 60000.0, "dur": 600.0, "seed": 7, "water": fw }]
			sea._story_t = 99.0
			await create_timer(2.0).timeout
			if OS.get_environment("FIND_OPEN") != "":
				sea._show_find(SeaFinds.story(sea._room_layer, fid, int(OS.get_environment("FIND_PART")), true))
				await create_timer(1.0).timeout
		"stories":
			var got: Dictionary = {}
			for d: Dictionary in Finds.list():
				var rd: Array = []
				for f: int in ({ "boat": 5, "raft": 8, "lantern": 3, "wreck": 2, "door": 1 } as Dictionary).get(d["id"], 0):
					rd.append(Js.iso(Clock.now_ms()))
				if not rd.is_empty():
					got[d["id"]] = { "read": rd, "last": "", "part": 0 }
			sea.session.profile()["finds"] = got
			sea.session.profile()["almanac_viewed_at"] = Js.iso(Clock.now_ms() + 1000.0)
			hud._open_log()
			for f: int in 10:
				await process_frame
			var stb: Almanac = sea._locker._almanac
			stb._tab = "stories"
			stb._paint()
			for f: int in 30:
				await process_frame
		"sightings":
			for sid: String in ["turtle", "dolphins", "humpback", "jellies", "shadow"]:
				sea.session.act("seeSighting", [sid])
			sea.session.profile()["almanac_viewed_at"] = Js.iso(Clock.now_ms() + 1000.0)
			hud._open_log()
			for f: int in 10:
				await process_frame
			var sb: Almanac = sea._locker._almanac
			sb._tab = "sightings"
			sb._paint()
			for f: int in 30:
				await process_frame
		"almanac":
			# A book half filled. BOOK_TAB, BOOK_VIEW, BOOK_PICK.
			var nth: int = 0
			for f2: Dictionary in sea.session.save["species"]:
				nth += 1
				if nth % 3 != 0 and f2["habitat"] in ["shallows", "open_waters", "deep"]:
					var fk: String = Js.key(f2["id"])
					sea.session.save["lifetime"][fk] = { "n": float(3 + nth * 7 % 90), "first": Js.iso(at - 9e8), "last": Js.iso(at - 9e6) }
					sea.session.save["collection"][fk] = { "catch_count": 4.0, "first_caught_at": Js.iso(at - 9e8), "last_caught_at": Js.iso(at - 9e6), "is_golden": nth % 11 == 0 }
					if f2.get("length_max_in") != null:
						sea.session.save["bests"][fk] = { "len": lerpf(Js.num(f2.get("length_min_in")), Js.num(f2["length_max_in"]), 0.3 + 0.068 * float(nth % 10)), "at": Js.iso(at - 9e6) }
			p["unlocked_pets"] = ["parrot_red", "seal_brown", "crab_blue"]
			p["ancient_catches"] = [143.0, 145.0]
			p["almanac_viewed_at"] = Js.iso(at)
			p["bait_used"] = { "worm": 412.0, "chum": 38.0, "minnow": 90.0 }
			p["crate_opens"] = { "wooden": 31.0, "metal": 12.0, "gold": 4.0 }
			for gi: int in 3:
				(sea.session.save["shinies"] as Array).append({ "id": "g%d" % gi, "fish_id": float([4, 9, 22][gi]), "size_in": 8.0 + gi * 5.0, "caught_at": Js.iso(at - 9e8), "status": "kept" })
			hud._open_log()
			for f: int in 10:
				await process_frame
			var ab: Almanac = sea._locker._almanac
			if OS.get_environment("BOOK_TAB") != "":
				ab._tab = OS.get_environment("BOOK_TAB")
			if OS.get_environment("BOOK_VIEW") != "":
				ab._view = OS.get_environment("BOOK_VIEW")
			if OS.get_environment("BOOK_PICK") != "":
				var bp: String = OS.get_environment("BOOK_PICK")
				ab._picks[ab._tab] = int(bp) if ab._tab == "giants" else bp
			ab._paint()
			for f: int in 40:
				await process_frame
		"giants":
			hud._open_log()
			for f: int in 10:
				await process_frame
			var a: Almanac = sea._locker._almanac
			a._tab = "giants"
			a._paint()
		"look":
			for k: String in ["character_color", "equipped_hat", "equipped_boat", "equipped_pet", "equipped_pet_bow"]:
				p[k] = { "character_color": "ruby", "equipped_hat": OS.get_environment("LOOK_HAT") if OS.get_environment("LOOK_HAT") != "" else "golden", "equipped_boat": "fire", "equipped_pet": "parrot_red", "equipped_pet_bow": "plesiosaur_baby" }[k]
			p["rod_tier"] = 18.0
			sea._boat.set_look(Skipper.look_of(p))
			sea._zoom_to = 2.2
			sea._camera.zoom = Vector2(2.2, 2.2)
		"dial":
			hud._bite()
		"card":
			var fish: Dictionary = sea.session.store.species(4.0)
			hud._set_phase("result")
			hud._fish_card({ "caught": true, "fish": fish, "isNewSpecies": true, "xpGained": 42.0, "xpCatch": 20.0, "perfectBonusXP": 8.0, "xpStreak": 14.0, "perfectStreak": 9.0, "sizeIn": 7.4, "sizeMin": 2.0, "sizeMax": 9.0, "sizeTier": "large", "isPB": true, "previousBest": 6.1, "catchQty": 3.0, "baitSaved": true, "wormhole": OS.get_environment("CARD_NOTE") == "" }, true)
			if OS.get_environment("CARD_NOTE") != "":
				# The everyday note, over her.
				await create_timer(1.6).timeout
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(OS.get_environment("CARD_NOTE"))
			if OS.get_environment("RUNNER") != "":
				# A blockade runner's cut, whoever is out tonight.
				var rn: TraderPanel = TraderPanel.new()
				rn.session = sea.session
				rn.trader = { "key": "x", "name": "Quiet Ketch", "deal": "wager", "kind": "runner", "line": "I do not sell it. I will cut you for it.", "rodTier": 18.0, "stake": 60000.0, "odds": 0.125, "look": { "characterColor": "gray", "boatId": "charcoal", "hatId": "black" } }
				hud.add_child(rn)
		"stow":
			sea._zoom_to = 1.6
			sea._camera.zoom = Vector2(1.6, 1.6)
			hud._shot["crateTier"] = "gold"
			hud._set_phase("result")
			hud._stow_card({ "stowed": "gold", "stash": { "gold": 2.0, "wooden": 1.0 } })
			for f: int in 45:
				await process_frame
		"news":
			# NEWS: "note" (three at once, one note), "fold" (going away),
			# "open" (the menu; NEWS_KIND the line picked).
			var nw: Array = [["finds", "Order done", "Land 5 Bluegill. Claim it under Orders.", ""], ["finds", "Wooden crate stowed", "3 in your Locker, under Crates.", "crateclosed.png"], ["crew", "Ben_the_Bold is on the water", "", ""], ["feats", "First Mate", "Recruit your first hand  ·  +5 points", ""], ["feats", "Deep Pockets", "Fill the hold  ·  +10 points", ""], ["feats", "Night Owl", "Land a fish after dark  ·  +5 points", ""]]
			hud._notes.told.clear()
			hud._notes._news_q.clear()
			for o_n: Array in nw if OS.get_environment("NEWS") == "open" else nw.slice(3):
				hud.news(o_n[0], o_n[1], o_n[2], Skipper.tex(o_n[3]) if o_n[3] != "" else null)
			if OS.get_environment("NEWS") == "open":
				hud.open_news()
				if OS.get_environment("NEWS_KIND") != "":
					hud._modal._picks[""] = OS.get_environment("NEWS_KIND")
					hud._modal._paint()
				await create_timer(0.8).timeout
			else:
				await create_timer(1.6).timeout
		"baitpick":
			hud._toggle_bait_picker()
			for f: int in 20:
				await process_frame
			# BAIT_AT: the one pointed at, by its place.
			if OS.get_environment("BAIT_AT") != "":
				var each: Array = hud._bait_picker._picker.find_children("*", "Button", true, false)
				(each[int(OS.get_environment("BAIT_AT"))] as Button).grab_focus()
				for f: int in 20:
					await process_frame
		"arch", "anchorage":
			if OS.get_environment("SHIP_TIER") != "":
				p["ship_tier"] = float(OS.get_environment("SHIP_TIER"))
			sea._boat.position = Vector2(North.GATE_X, Explore.NORTH_WALL + (float(OS.get_environment("SHOT_DY")) if OS.get_environment("SHOT_DY") != "" else 700.0)) if what == "arch" else Vector2(-500.0, -3700.0)
			sea._boat.heading = -PI / 2.0
			# ANCH_AT "x,y", ANCH_ZOOM, ANCH_SHUT=1 (no crew: the fog lies).
			# HALL="1": the hall, yard and stores at that size.
			if OS.get_environment("HALL") != "":
				for hk: String in ["crew_hall_tier", "crew_drill_level", "crew_stores_level"]:
					sea.session.profile()[hk] = float(OS.get_environment("HALL"))
				(load("res://game/sea_ports.gd") as GDScript).call("refresh_hall", sea)
			if OS.get_environment("ANCH_AT") != "":
				var aa: PackedStringArray = OS.get_environment("ANCH_AT").split(",")
				sea._boat.position = Vector2(float(aa[0]), float(aa[1]))
			North.gate_open = OS.get_environment("ANCH_SHUT") != "1"
			if OS.get_environment("ANCH_ZOOM") != "":
				var az: float = float(OS.get_environment("ANCH_ZOOM"))
				hud.visible = false
				sea._zoom_to = az
				sea._camera.zoom = Vector2.ONE * az
				await create_timer(3.4).timeout
				sea._camera.zoom = Vector2.ONE * az
			for f: int in 90:
				await process_frame
		"worldchart":
			sea._open_chart()
			await process_frame
			sea._chart._scale_to = sea._chart._fit_scale()
			sea._chart._scale = sea._chart._fit_scale()
			sea._chart._center = WorldMap.WORLD_CENTRE
			for f: int in 40:
				await process_frame
		"clue":
			p["clue_hunts"] = { "easy": Clues.make_hunt("easy", 777, sea.session.save), "hard": Clues.make_hunt("hard", 4242, sea.session.save) }
			hud.refresh()
			for f: int in 40:
				await process_frame
		"achievements":
			RulesApi.run(sea.session.store, sea.session.uid, "setSeaPos", [0, 2600])
			hud.refresh()
			hud.open_guide("achievements")
			for f: int in 40:
				await process_frame
		"battle":
			# A fight on the water: Pete's raid from the Gunwharf. BATTLE_STEP:
			# "enter" (the cut and the enemy sailing in), "aim" (Fire chosen,
			# the bar up), "round" (a round played out, SHOT_F frames in).
			var bdb: CaptainStore = sea.session.store
			var bu: String = sea.session.uid
			p["expedition_xp"] = 2000.0
			p["ship_tier"] = float(OS.get_environment("SHIP_TIER")) if OS.get_environment("SHIP_TIER") != "" else 4.0
			for d: int in 2:
				var st1: Dictionary = RulesApi.run(bdb, bu, "getCrewState", [])
				for c: Dictionary in st1["board"]:
					RulesApi.run(bdb, bu, "recruitCrew", [c["id"]])
				p["last_free_recruit_date"] = "old%d" % d
			var ids2: Array = (RulesApi.run(bdb, bu, "getCrewState", [])["roster"] as Array).map(func(m: Dictionary) -> float: return float(m["id"]))
			for k: int in mini(3, ids2.size()):
				RulesApi.run(bdb, bu, "assignToRaid", [ids2[k], float(k)])
			if sea._berths.has("gunwharf"):
				sea._boat.position = (sea._berths["gunwharf"] as Node2D).position + Vector2(-500, 200)
			for f: int in 60:
				await process_frame
			sea._launch(OS.get_environment("BATTLE_RAID") if OS.get_environment("BATTLE_RAID") != "" else "corsairs_reckoning", "")
			var bst: BattleStage = null
			for f: int in 10:
				await process_frame
			for n: Node in sea._hud_layer.get_children():
				if n is BattleStage:
					bst = n
			if OS.get_environment("NO_WORDS") != "":
				bst._spoke = true
			# BOOST_TIP: the mouse on the first boost in the bar, for its words.
			if OS.get_environment("BOOST_TIP") != "":
				for f: int in 60:
					await process_frame
				for k: int in 3:
					var tm: InputEventMouseMotion = InputEventMouseMotion.new()
					tm.position = root.get_final_transform() * ((bst._boost.get_child(int(OS.get_environment("BOOST_TIP"))) as Control).get_global_rect().get_center() + Vector2(k, 0))
					tm.global_position = tm.position
					tm.relative = Vector2(1, 0)
					Input.warp_mouse(tm.position)
					root.push_input(tm)
					await process_frame
				for f: int in 60:
					await process_frame
			var step: String = OS.get_environment("BATTLE_STEP")
			if step == "auto":
				bst.autoplay = true
			# BATTLE_SHOW stages one moment: flares, summon, wall, tide, aim.
			var show: String = OS.get_environment("BATTLE_SHOW")
			if show != "":
				for f: int in 170:
					await process_frame
				match show:
					"defeat":
						bst._defeat_sequence(bst._raid["defeatSequence"])
						for f: int in int(OS.get_environment("SHOT_F")) if OS.get_environment("SHOT_F") != "" else 200:
							await process_frame
						root.get_texture().get_image().save_png(out)
						print("  saved ", out)
						quit()
						return
					"bits":
						# BITS: symbols (every small symbol in a row), bolt, or a
						# dive's moment on the water: descent, homeward, drowned,
						# chart, gate, boom, trail, still. FX_S: how far in.
						var at0: Vector2 = (bst._seat_at(0) + bst._enemy_at) / 2.0
						var gm: GauntletMoments = bst._moments
						if gm == null:
							gm = GauntletMoments.new()
							gm.field = sea._field
							gm.fx = bst._fx
							gm.set_meta("fight", true)
							bst._fx.get_parent().add_child(gm)
						var bits: String = OS.get_environment("BITS")
						match bits:
							"symbols":
								var ks: Array = ["bubble", "hex", "plus", "cross", "chevron", "tick", "crack", "ice", "ward", "ring", "splash", "smoke"]
								for k: int in ks.size():
									bst._fx.paint(ks[k], BattleFx.up(at0) + Vector2(-420 + 150 * (k % 6), -60 + 170 * (k / 6)), Vector2.ZERO, 6.0, 90.0, 90.0, Color(0.75, 0.9, 1.0))
							"items":
								# ITEM: one trigger of an item or a power.
								var me0: Dictionary = { "t": "shot", "seat": 0, "action": "fire", "aim": "hit", "dmg": 9.0, "enemyHp": 11.0, "raw": 9.0 }
								var foe0: Dictionary = { "t": "eShot", "target": 0, "action": "fire", "crit": false, "dmg": 12.0, "hp": 60.0 }
								var evs: Dictionary = {
									"feint": me0.merged({ "pierced": true, "aim": "critical" }, true), "double": me0.merged({ "double": true }),
									"eparry": me0.merged({ "eParried": true, "dmg": 0.0 }, true), "armor": me0.merged({ "ironclad": true }),
									"parry": foe0.merged({ "parried": true, "dmg": 0.0 }, true), "dampen": foe0.merged({ "dampened": true, "shielded": 6.0 }),
									"cheat": { "t": "cheat", "seat": 0, "hp": 1.0, "anchor": true }, "coil": { "t": "coil", "seat": 0, "coils": 3.0, "of": 5.0 },
									"grip": { "t": "grip", "seat": 0, "crush": 14.0, "enemyHp": 6.0 }, "thermal": { "t": "thermal", "seat": 0, "dmg": 14.0, "enemyHp": 6.0 },
									"reload": { "t": "reload", "seat": 0, "extra": 1.0, "charges": 2.0 }, "steal": { "t": "steal", "seat": 0, "kept": true } }
								while bst._busy:
									await process_frame
								bst._one(evs[OS.get_environment("ITEM")])
							"title":
								var tc: TitleCard = TitleCard.new()
								tc.eyebrow = "Chapter II"
								tc.title = "The Gullet"
								tc.subtitle = "What this chapter is about, in a line long enough to run over onto a second row under the name."
								bst.add_child(tc)
							"dial":
								var ad: AimDial = AimDial.new()
								ad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
								bst.add_child(ad)
							"log":
								for ll: String in ["The first and oldest line, long enough to wrap over the end of the log and take a second row.", "A second line, also long enough to wrap over the end of the log and take a second row.", "The newest line, long as well, which must stand whole at the foot of the log."]:
									bst._log_line(ll)
							"bolt":
								bst._fx.lightning(bst._enemy_at, Color(0.6, 0.8, 1.0))
							"descent":
								gm.descent(at0, 3, Color(0.5, 0.7, 1.0))
							"homeward":
								gm.homeward(at0, [])
							"drowned":
								gm.drowned([bst._enemy])
							_:
								# (Where she lies on the screen now, so the piece is in view.)
								gm.enter(bits, bst._enemy, bst._enemy.position)
						await create_timer(float(OS.get_environment("FX_S")) if OS.get_environment("FX_S") != "" else 0.6).timeout
						root.get_texture().get_image().save_png(out)
						print("  saved ", out)
						quit()
						return
					"flares":
						bst.b["flares"] = { "name": "False Colors", "count": 9, "feint": 0.22, "cluster": 0.34, "fuse": 2.5, "per": 6.0 }
						bst._flares()
					"summon":
						bst._summon({ "kind": "leviathan", "name": "The Primeval Maw", "image": "/fish/megalodon.png", "color": "#f87171", "hits": [{ "seat": 0, "dmg": 41.0, "hp": 30.0 }], "enemyHp": 100.0 })
						for f: int in int(OS.get_environment("SHOT_F")):
							await process_frame
						root.get_texture().get_image().save_png(out)
						print("  saved ", out)
						quit()
						return
					"wall":
						var en: Dictionary = bst.b["enemy"]
						en["aegis"] = { "name": "The Last Wall", "left": 4.0, "of": 6.0 }
						en["burn"] = { "turns": 2.0, "dmg": 6.0 }
						en["ward"] = 2.0
						bst.b["seats"][0]["shield"] = 20.0
						bst.b["seats"][0]["freeze"] = 1.0
					"deckmenu":
						# The deck with a chooser open (MENU "", "fire" or "special").
						while bst._busy:
							await process_frame
						bst.b["seats"][0]["charges"] = 3.0
						bst.b["seats"][0]["hp"] = 50.0
						bst._menu = OS.get_environment("MENU")
						bst._paint_actions()
						for f: int in 20:
							await process_frame
						root.get_texture().get_image().save_png(out)
						print("  saved ", out)
						quit()
						return
					"cvsign", "fuse":
						# CV: a convergence's signature, or (fuse) its two halves
						# meeting; SUM_FILM the seconds to picture.
						while bst._busy:
							await process_frame
						await create_timer(1.6).timeout
						var cvid: String = OS.get_environment("CV")
						if OS.get_environment("BATTLE_SHOW") == "fuse":
							var fov: GauntletOverlay = GauntletOverlay.new()
							bst.add_child(fov)
							fov._fuse_play(cvid)
						else:
							bst._ctx(0)
							ConvergenceFx.play(bst, cvid, 0)
						var cs0: int = Time.get_ticks_msec()
						var cims: Array = []
						for cq: String in OS.get_environment("SUM_FILM").split(","):
							while Time.get_ticks_msec() - cs0 < int(float(cq) * 1000.0):
								await process_frame
							await RenderingServer.frame_post_draw
							cims.append(root.get_texture().get_image())
						for ci: int in cims.size():
							(cims[ci] as Image).save_png(out.replace(".png", "_%d.png" % ci))
						quit()
						return
					"crewsummon":
						# A crew summon (SUM_CLS, SUM_SKIN a skin's filename), captured FX_S in.
						while bst._busy:
							await process_frame
						var sc: Dictionary = bst.b["seats"][0]["crew"][0]
						if OS.get_environment("SUM_SKIN") != "":
							sc["filename"] = OS.get_environment("SUM_SKIN")
						var scls: String = OS.get_environment("SUM_CLS") if OS.get_environment("SUM_CLS") != "" else "blitz"
						var sev: Dictionary = { "t": "ability", "seat": 0, "crew": sc["id"], "cls": scls, "name": sc.get("name", ""), "target": 0, "heal": 12.0, "hits": [4.0, 5.0, 6.0], "dmg": 15.0, "charges": 2.0, "shield": 8.0 }
						bst._one(sev)
						# SUM_FILM: a picture at each of these seconds instead.
						if OS.get_environment("SUM_FILM") != "":
							var sf: PackedStringArray = OS.get_environment("SUM_FILM").split(",")
							var sims: Array = []
							var s0: int = Time.get_ticks_msec()
							for sv: String in sf:
								while Time.get_ticks_msec() - s0 < int(float(sv) * 1000.0):
									await process_frame
								await RenderingServer.frame_post_draw
								sims.append(root.get_texture().get_image())
							for si2: int in sims.size():
								(sims[si2] as Image).save_png(out.replace(".png", "_%d.png" % si2))
							quit()
							return
						await create_timer(float(OS.get_environment("FX_S")) if OS.get_environment("FX_S") != "" else 1.0).timeout
						root.get_texture().get_image().save_png(out)
						print("  saved ", out)
						quit()
						return
					"allev":
						# Every motion the stage has, played in turn (a runtime check).
						while bst._busy:
							await process_frame
						var evs: Array = [
							{ "t": "burn", "seat": 0, "dmg": 3.0, "hp": 70.0 }, { "t": "eBurn", "dmg": 3.0, "hp": 15.0 },
							{ "t": "frozen", "seat": 0 }, { "t": "eFrozen" }, { "t": "ablaze", "seat": 0 }, { "t": "iced", "seat": 0 },
							{ "t": "eAblaze", "seat": 0, "dmg": 2.0 }, { "t": "eIced", "seat": 0 }, { "t": "fumble", "seat": 0, "chip": 4.0, "hp": 66.0 },
							{ "t": "bite", "seat": 0, "charges": 1.0 }, { "t": "loaded", "seat": 0, "charges": 2.0 }, { "t": "strip", "seat": 0, "charges": 0.0 },
							{ "t": "leech", "seat": 0, "heal": 4.0, "hp": 70.0 }, { "t": "rack", "seat": 0, "landed": ["weaken"] }, { "t": "eHeal", "hp": 18.0, "heal": 2.0, "why": "Resilient" },
							{ "t": "refund", "seat": 0 }, { "t": "seize", "seat": 0 }, { "t": "steal", "seat": 0, "kept": true, "charges": 2.0, "eCharges": 0.0 },
							{ "t": "overkill", "seat": 0, "heal": 5.0, "hp": 72.0 }, { "t": "tithe", "seat": 0, "heal": 5.0 }, { "t": "coil", "seat": 0, "coils": 2.0, "of": 4.0 },
							{ "t": "streak", "seat": 0, "n": 3.0, "pct": 9.0 }, { "t": "streakBroken", "seat": 0 }, { "t": "eStatus", "seat": 0, "status": "corrode" },
							{ "t": "checkMet", "line": "Countered!" }, { "t": "checkFail", "line": "Too slow." }, { "t": "eSpecial", "name": "Hex", "line": "" },
							{ "t": "bond", "seat": 0, "to": 0, "text": "Echo  +1 ball" }, { "t": "bond", "seat": 0, "to": -1, "text": "Marked" }, { "t": "bond", "seat": 0, "to": 0, "text": "+6" },
							{ "t": "eBroadside", "action": "volley" }, { "t": "drum", "seat": 0, "name": "War Drum", "refreshed": "x" },
							{ "t": "comboNote", "foe": 0, "text": "War Drums  +1 ball" }, { "t": "comboBroken", "foe": 0, "name": "Hammer and Anvil" },
							{ "t": "execute", "seat": 0, "kind": "deathMark" },
							{ "t": "reaction", "id": "powder_keg", "name": "Powder Keg", "seat": 0, "foe": 0, "others": [], "enemyHp": 5.0, "dmg": 4.0, "new": [] },
						]
						for ev1: Dictionary in evs:
							await bst._one(ev1)
						print("  allev played ", evs.size())
					"wear":
						# What a ship wears (WEAR_SET a or b): statuses, coils, the co-op marks.
						var we: Dictionary = bst.b["enemy"]
						var me0: Dictionary = bst.b["seats"][0]
						if OS.get_environment("WEAR_SET") == "b":
							for st0: String in ["feeble", "enrage", "regen", "fortify"]:
								Battle.apply_status(we["statuses"], st0, 0.2, 9.0)
							we["fogged"] = 0.6
							we["burn"] = { "turns": 9.0, "dmg": 3.0 }
							Battle.apply_status(me0["statuses"], "blinded", 0.2, 9.0)
						else:
							for st1: String in ["marked", "corrode", "weaken", "silence", "slowed"]:
								Battle.apply_status(we["statuses"], st1, 0.2, 9.0)
							we["grip"] = { "0": 3.0 }
							we["spot"] = { "by": 1, "pct": 0.2 }
							we["boarded"] = true
							me0["freeze"] = 1.0
					"mega":
						var ms: Dictionary = bst.b["seats"][0]
						ms["mega"] = Armory.augment(OS.get_environment("MEGA") if OS.get_environment("MEGA") != "" else "railgun")
						ms["maxCharges"] = 4.0
						ms["charges"] = 4.0
						bst.b["enemy"]["pattern"] = ["reload"]
						while bst._busy:
							await process_frame
						bst._choose("mega")
						for f: int in 20:
							await process_frame
						for bar: Node in bst.find_children("", "AimBar", true, false):
							(bar as AimBar)._pos = (bar as AimBar)._zone
							(bar as AimBar).lock()
					"stamp":
						bst._stamp(OS.get_environment("TIER") if OS.get_environment("TIER") != "" else "coop", true)
						await create_timer(float(OS.get_environment("FX_S")) if OS.get_environment("FX_S") != "" else 0.6).timeout
						root.get_texture().get_image().save_png(out)
						print("  saved ", out)
						quit()
						return
					"fx":
						# One crafted event, captured FX_S seconds in: FX_EV fire,
						# volley, crit, edodge, ecrit, reload, railgun, barrage, nuke.
						while bst._busy:
							await process_frame
						var ev0: Dictionary = {}
						match OS.get_environment("FX_EV"):
							"fire":
								ev0 = { "t": "shot", "seat": 0, "action": "fire", "aim": "hit", "dmg": 9.0, "enemyHp": 11.0, "foe": 0 }
							"crit":
								ev0 = { "t": "shot", "seat": 0, "action": "fire", "aim": "critical", "dmg": 17.0, "enemyHp": 3.0, "foe": 0 }
							"volley":
								ev0 = { "t": "shot", "seat": 0, "action": "volley", "aim": "hit", "dmg": 16.0, "enemyHp": 4.0, "foe": 0 }
							"edodge":
								ev0 = { "t": "eShot", "target": 0, "action": "fire", "crit": false, "dodged": true, "dmg": 0.0, "hp": 77.0, "foe": 0 }
							"ecrit":
								ev0 = { "t": "eShot", "target": 0, "action": "volley", "crit": true, "dmg": 15.0, "hp": 62.0, "foe": 0 }
							"reload":
								ev0 = { "t": "reload", "seat": 0, "charges": 2.0 }
							_:
								ev0 = { "t": "shot", "seat": 0, "action": "mega", "mega": OS.get_environment("FX_EV"), "aim": "critical", "dmg": 48.0, "enemyHp": 1.0, "foe": 0 }
						bst._busy = true
						bst._one(ev0)
						await create_timer(float(OS.get_environment("FX_S")) if OS.get_environment("FX_S") != "" else 0.5).timeout
						root.get_texture().get_image().save_png(out)
						print("  saved ", out)
						quit()
						return
					"card":
						while bst._busy:
							await process_frame
						if OS.get_environment("CARD_BOSS") != "":
							var guard: int = 0
							while not bst.b["enemy"]["boss"] and guard < 20:
								guard += 1
								Battle.next_fight(bst.b)
							bst._portrait = Skipper.tex(str(bst.b["enemy"].get("portrait", "")).trim_prefix("/"))
							Battle.apply_status(bst.b["enemy"]["statuses"], "fortify", 0.3, 2.0)
							bst.b["enemy"]["burn"] = { "turns": 2.0, "dmg": 9.0 }
						# CARD_FULL=1: everything a captain or an elite can carry.
						if OS.get_environment("CARD_FULL") != "":
							var cs: Dictionary = bst.b["seats"][0]
							cs["statuses"] = { "weaken": { "mag": 0.2, "turns": 2.0 } }
							cs["afflict"] = { "kind": "decoys", "passes": 2.0 }
							cs["shield"] = 18.0
							cs["items"] = ["gunners_sight", "incendiary_cannonball", "corsair_cannon", "navigators_compass", "reinforced_hull"]
							cs["mega"] = Armory.augment("railgun")
							cs["used"] = [cs["crew"][0]["id"]]
							cs["classes"] = load("res://core/battle_seat.gd")._class_cards({ "1": "master_gunner", "2": "master_gunner_ii_a" })
							cs["tidesTaken"] = [{ "title": "A Drifting Wreck", "label": "Strip the hold", "description": "+10% crit chance all run. Enemies hit you 10% harder all run." }]
							var fe: Dictionary = bst.b["enemy"]
							fe["elite"] = true
							fe["affix"] = { "id": "vampiric", "name": "Vampiric", "description": "50% chance to repair 20% of the damage it deals you." }
							fe["dr"] = 0.3
							fe["fog"] = 0.5
							fe["fogName"] = "Sea Smoke"
							fe["bite"] = 0.3 if OS.get_environment("CARD_FULL") == "1" else 0.0
							fe["special"] = { "name": "Chain-Shot", "status": "weaken", "magnitude": 0.2, "turns": 2.0 }
							Battle.apply_status(fe["statuses"], "marked", 0.15, 2.0)
						if OS.get_environment("CARD_CAPTAIN") != "":
							bst._open_captain_card(0)
						else:
							bst._open_enemy_card()
						if OS.get_environment("CARD_SCROLL") != "":
							for f: int in 10:
								await process_frame
							for scn: Node in bst._card.find_children("", "ScrollContainer", true, false):
								(scn as ScrollContainer).scroll_vertical = int(OS.get_environment("CARD_SCROLL"))
					"flee":
						while bst._busy:
							await process_frame
						bst._flee()
					"crate":
						# The crate at the end of a raid won alone. CRATE_N: how many items.
						var cr: Control = (load("res://game/rewards.gd") as GDScript).Crate.new()
						cr.raid = str(bst._raid.get("raidTitle", ""))
						cr.coin = 1840.0
						cr.iron = 3.0
						var lt: Array = Js.list(bst._raid.get("loot")).filter(func(x: Dictionary) -> bool: return RaidRun.rollable(x, []))
						cr.items = lt.slice(0, int(OS.get_environment("CRATE_N")) if OS.get_environment("CRATE_N") != "" else 2).map(func(x: Dictionary) -> Dictionary: return RaidTable.spoils_item(x))
						bst.add_child(cr)
					"status":
						# What helps and what hurts, on both ships' plates.
						Battle.apply_status(bst.b["seats"][0]["statuses"], "weaken", 0.2, 2.0)
						Battle.apply_status(bst.b["enemy"]["statuses"], "enrage", 0.2, 2.0)
						Battle.apply_status(bst.b["enemy"]["statuses"], "corrode", 0.2, 2.0)
						Battle.apply_status(bst.b["enemy"]["statuses"], "regen", 5.0, 2.0)
						bst.b["seats"][0]["charges"] = 2.0
					"stamp":
						bst._stamp("coop", true, "You have not heard the last of me.")
					"tide":
						bst._tide(Rules.data()["tides"]["pool"][int(OS.get_environment("TIDE_I")) if OS.get_environment("TIDE_I") != "" else 0], "A tide turns")
					"aim":
						bst.b["seats"][0]["charges"] = 3.0
						var ak: String = OS.get_environment("AIM_KIND") if OS.get_environment("AIM_KIND") != "" else "decoys"
						if OS.get_environment("STREAK") != "":
							bst.b["seats"][0]["streak"] = float(OS.get_environment("STREAK"))
						if ak == "none":
							pass
						elif ak in ["blinded", "narrowed"]:
							Battle.apply_status(bst.b["seats"][0]["statuses"], ak, 0.12 if ak == "blinded" else 0.35, 2.0)
							bst.b["enemy"]["fog"] = 0.0
						else:
							bst.b["seats"][0]["afflict"] = { "kind": ak, "passes": 2.0 }
						if ak != "none":
							bst.b["enemy"]["fog"] = 0.5
							bst.b["enemy"]["critDrift"] = 0.5
						while bst._busy:
							await process_frame
						bst._choose("fire")
			for f: int in 150:
				await process_frame
			if step == "aim" or step == "round":
				# (A boss's entrance runs long: wait it out.)
				while bst._busy:
					await process_frame
				bst._choose("reload")
				for f: int in 260:
					await process_frame
				while bst._busy:
					await process_frame
				bst._choose("fire")
				for f: int in 40:
					await process_frame
				if step == "round":
					for bar: Node in bst.find_children("", "AimBar", true, false):
						(bar as AimBar).lock()
			for f: int in int(OS.get_environment("SHOT_F")) if OS.get_environment("SHOT_F") != "" else 10:
				await process_frame
			# RECAP=1: the combat log's recap opened over it.
			if OS.get_environment("RECAP") == "1":
				bst._clog._show_recap()
				for f: int in 12:
					await process_frame
		"ready":
			# The raid's entry screen. READY_MODE "solo" (alone at Pete) or
			# "line" (a Charter's line of three on Co-op, one not yet ready).
			var rdb: CaptainStore = sea.session.store
			var ru: String = sea.session.uid
			p["expedition_xp"] = 2000.0
			p["ship_tier"] = float(OS.get_environment("SHIP_TIER")) if OS.get_environment("SHIP_TIER") != "" else 4.0
			rdb.add_clear(ru, "corsairs_reckoning", 9000.0)
			rdb.add_clear(ru, "corsairs_reckoning@coop", 9000.0)
			for d: int in 2:
				var rst: Dictionary = RulesApi.run(rdb, ru, "getCrewState", [])
				for c: Dictionary in rst["board"]:
					RulesApi.run(rdb, ru, "recruitCrew", [c["id"]])
				p["last_free_recruit_date"] = "old%d" % d
			var rids: Array = (RulesApi.run(rdb, ru, "getCrewState", [])["roster"] as Array).map(func(m: Dictionary) -> float: return float(m["id"]))
			for k: int in mini(4, rids.size()):
				RulesApi.run(rdb, ru, "assignToRaid", [rids[k], float(k)])
			var rraid: String = OS.get_environment("READY_RAID") if OS.get_environment("READY_RAID") != "" else "corsairs_reckoning"
			var rs: ReadyScreen = ReadyScreen.new()
			rs.sea = sea
			if OS.get_environment("READY_MODE") == "line":
				var rt: RaidTable = RaidTable.new()
				root.add_child(rt)
				var card: Dictionary = RaidTable.card_of(sea.session, rraid)
				var card2: Dictionary = card.duplicate(true)
				card2["face"] = { "characterColor": "blue", "hat": null }
				card2["shipTier"] = 6.0
				var card3: Dictionary = card.duplicate(true)
				card3["face"] = { "characterColor": "pink", "hat": "golden" }
				card3["crew"] = []
				var mem: Array = [{ "key": "anna", "name": "Anna", "ready": true, "card": card }, { "key": "ben", "name": "Ben_the_Bold", "ready": true, "card": card2 }, { "key": "cal", "name": "Cal", "ready": false, "card": card3 }]
				var rst0: Dictionary = { "phase": "muster", "seq": 1, "raidId": rraid, "nodeId": "pete", "by": "anna", "tier": "coop", "members": mem, "tiers": RaidTable.tiers_open(mem) }
				# READY_COUNT=1 (STARTING TOGETHER): everyone ready and the
				# caller's Sail pressed: the 3, 2, 1 in the foot (SHOT_F ~70
				# catches the 2).
				if OS.get_environment("READY_COUNT") != "":
					for m0: Dictionary in mem:
						m0["ready"] = true
					rst0["count"] = { "n": 1.0, "secs": 3.0 }
					rst0["left"] = 3.0
				rt._state(rst0)
				rs.table = rt
				rs.my_key = "anna"
			elif OS.get_environment("READY_MODE") in ["dive", "divecrew"]:
				# The dive's muster in a Charter (STARTING TOGETHER): "dive",
				# Anna alone on Co-op (Dive disabled: "Needs a second
				# captain"); "divecrew", Ben's screen, ready, with Anna yet to
				# press Dive ("Waiting on Anna to dive"), his READY just stamped.
				var ge: GauntletEntry = GauntletEntry.new()
				var gtab: GauntletTable = GauntletTable.new()
				root.add_child(gtab)
				var gcard: Dictionary = RaidTable.card_of(sea.session, "")
				gcard["deepest"] = 23.0
				var gcard2: Dictionary = gcard.duplicate(true)
				gcard2["face"] = { "characterColor": "blue", "hat": null }
				var gmem: Array = [{ "key": "anna", "name": "Anna", "ready": true, "card": gcard }]
				var gcrew: Array = [{ "key": "ben", "name": "Ben_the_Bold", "can": "", "state": "coming" }, { "key": "cal", "name": "Cal", "can": "", "state": "" }]
				if OS.get_environment("READY_MODE") == "divecrew":
					gmem.append({ "key": "ben", "name": "Ben_the_Bold", "ready": false, "card": gcard2 })
					gcrew = [{ "key": "cal", "name": "Cal", "can": "", "state": "" }]
				gtab._state({ "phase": "muster", "seq": 1, "variant": "davy", "by": "anna", "mode": "coop", "resume": false, "members": gmem, "crew": gcrew, "held": {} })
				ge.sea = sea
				ge.table = gtab
				ge.my_key = "ben" if OS.get_environment("READY_MODE") == "divecrew" else "anna"
				if OS.get_environment("ENTRY_TAB") != "":
					ge._tab = OS.get_environment("ENTRY_TAB")
				ge._prize = OS.get_environment("PRIZE")
				sea._hud_layer.add_child(ge)
				if OS.get_environment("READY_MODE") == "divecrew":
					for f0: int in 20:
						await process_frame
					var gst2: Dictionary = gtab.state.duplicate(true)
					gst2["members"][1]["ready"] = true
					gst2["seq"] = 2.0
					gtab._state(gst2)
				for f1: int in int(OS.get_environment("SHOT_F")) if OS.get_environment("SHOT_F") != "" else 30:
					await process_frame
				root.get_texture().get_image().save_png(out)
				quit()
				return
			else:
				rs.raid_id = rraid
				rs.node_id = "pete"
			# PRIZE: a drop pressed, by its id.
			rs._prize = OS.get_environment("PRIZE")
			sea._hud_layer.add_child(rs)
			for f: int in int(OS.get_environment("SHOT_F")) if OS.get_environment("SHOT_F") != "" else 30:
				await process_frame
		"coop":
			# A Charter's raid together, as a crewmate's screen sees it: the
			# table's states fed by hand (two ships, Ben's hull a Shipmate),
			# COOP_STEP: "plan" (the deck, Ben still choosing), "wait" (orders
			# given), "round" (a round of both ships played), "target" (a
			# mender's order aimed at Ben).
			var kdb: CaptainStore = sea.session.store
			var ku: String = sea.session.uid
			p["expedition_xp"] = 2000.0
			p["ship_tier"] = float(OS.get_environment("SHIP_TIER")) if OS.get_environment("SHIP_TIER") != "" else 4.0
			for d: int in 2:
				var kst: Dictionary = RulesApi.run(kdb, ku, "getCrewState", [])
				for c: Dictionary in kst["board"]:
					RulesApi.run(kdb, ku, "recruitCrew", [c["id"]])
				p["last_free_recruit_date"] = "old%d" % d
			var kids: Array = (RulesApi.run(kdb, ku, "getCrewState", [])["roster"] as Array).map(func(m: Dictionary) -> float: return float(m["id"]))
			for k: int in mini(3, kids.size()):
				RulesApi.run(kdb, ku, "assignToRaid", [kids[k], float(k)])
			var tb: RaidTable = RaidTable.new()
			root.add_child(tb)
			var s0: Dictionary = Battle.seat_for(kdb, ku, "Anna")
			s0["key"] = "anna"
			var s1: Dictionary = Battle.seat_for(kdb, ku, "Ben")
			s1["key"] = "ben"
			if OS.get_environment("COOP_TIER") != "":
				Dice.install(Dice.Mulberry32.new(int(OS.get_environment("COOP_SEED")) if OS.get_environment("COOP_SEED") != "" else 5))
			# COOP_FULL: four in the line.
			var kseats: Array = [s0, s1]
			for extra_k: String in ["cal", "dee"] if OS.get_environment("COOP_FULL") != "" else []:
				var sx1: Dictionary = Battle.seat_for(kdb, ku, extra_k.capitalize())
				sx1["key"] = extra_k
				kseats.append(sx1)
			var kb: Dictionary = Battle.begin("corsairs_reckoning", kseats, OS.get_environment("COOP_TIER") if OS.get_environment("COOP_TIER") != "" else "normal")
			var mate: Shipmate = sea._mate("ben")
			mate.set_mate_name("Ben")
			mate.set_look(Skipper.look_of(p))
			var gate: Vector2 = North.SEA_GATE + Vector2(-300, -1300)
			var mp: Vector2 = gate + BattleStage._offset(1)
			mate.state({ "x": mp.x, "y": mp.y, "facing": 1.0 })
			for si9: int in range(2, kseats.size()):
				var m9: Shipmate = sea._mate(str(kseats[si9]["key"]))
				m9.set_look(Skipper.look_of(p))
				var p9: Vector2 = gate + BattleStage._offset(si9)
				m9.state({ "x": p9.x, "y": p9.y, "facing": 1.0 })
			sea._boat.position = gate + Vector2(-400, 200)
			var seq: Array = [1]
			var push: Callable = func(ph: String, ev: Array, extra: Dictionary) -> void:
				seq[0] += 1 if ph == "playing" else 0
				var st: Dictionary = { "phase": ph, "seq": seq[0], "b": kb.duplicate(true), "ev": ev, "after": "plan", "left": 30.0, "plans": {}, "raidId": "corsairs_reckoning", "nodeId": "", "members": [{ "key": "anna", "name": "Anna" }, { "key": "ben", "name": "Ben" }], "result": "" }
				st.merge(extra, true)
				tb._state(st)
			if OS.get_environment("COOP_STEP") == "muster":
				var mu: RaidMuster = RaidMuster.new()
				mu.sea = sea
				sea._hud_layer.add_child(mu)
				tb._state({ "phase": "muster", "seq": 1, "left": 18.0, "raidId": "corsairs_reckoning", "nodeId": "pete", "by": "ben", "members": [{ "key": "ben", "name": "Ben" }, { "key": "cal", "name": "Cal" }] })
				for f: int in 30:
					await process_frame
				root.get_texture().get_image().save_png(out)
				print("  saved ", out)
				quit()
				return
			push.call("playing", [{ "t": "begin" }], {})
			sea.open_coop_battle(tb.state, "anna")
			var kst2: BattleStage = null
			for f: int in 10:
				await process_frame
			for n2: Node in sea._hud_layer.get_children():
				if n2 is BattleStage:
					kst2 = n2
			for f: int in 240:
				await process_frame
			push.call("plan", [], {})
			for f: int in 30:
				await process_frame
			var cs: String = OS.get_environment("COOP_STEP")
			if cs == "xfilm":
				# A crossfire, played whole: a picture at each of XF_FILM's
				# seconds (out, with _0, _1 ... added).
				while kst2._pumping or kst2._foe_nodes.is_empty() or kst2._t < 6.0:
					await process_frame
				var xpl: Array = []
				for sx3: Dictionary in kb["seats"]:
					sx3["charges"] = 3.0
					xpl.append({ "action": "volley" if xpl.size() == 1 else "fire", "aim": "critical", "target": 0 })
				for fx3: Dictionary in Battle.foes(kb):
					fx3.erase("role")
					fx3["action"] = "reload"
					if OS.get_environment("XF_KILL") == "":
						fx3["hp"] = 400.0
						fx3["max"] = 400.0
						kst2._shown_hp["e%d" % Battle.foes(kb).find(fx3)] = 400.0
				push.call("playing", Battle.resolve(kb, xpl), {})
				var xt0: int = -1
				var xims: Array = []
				for xs3: String in OS.get_environment("XF_FILM").split(","):
					while xt0 < 0 or Time.get_ticks_msec() - xt0 < int(float(xs3) * 1000.0):
						await process_frame
						if xt0 < 0 and kst2._xfire_t > 0.0:
							xt0 = Time.get_ticks_msec()
					await RenderingServer.frame_post_draw
					xims.append(root.get_texture().get_image())
				for xi3: int in xims.size():
					(xims[xi3] as Image).save_png(out.replace(".png", "_%d.png" % xi3))
				quit()
				return
			if cs in ["reacthint", "react"]:
				# The opening first, to its end.
				while kst2._pumping or kst2._foe_nodes.is_empty() or kst2._t < 6.0:
					await process_frame
				# Ben's fire on the first enemy, a full rack aboard; then it goes off.
				var fr: Dictionary = Battle.foes(kb)[0]
				fr["burn"] = { "turns": 2.0, "dmg": 3.0, "by": 1.0 }
				kb["seats"][0]["charges"] = 3.0
				if cs == "react":
					push.call("playing", [{ "t": "reaction", "id": "powder_keg", "name": "Powder Keg", "seat": 0, "foe": 0, "others": [], "enemyHp": float(fr["hp"]) - 9.0, "dmg": 9.0, "new": ["anna"] }], {})
				else:
					push.call("plan", [], {})
				for f: int in int(OS.get_environment("SHOT_F")) if OS.get_environment("SHOT_F") != "" else 60:
					await process_frame
				root.get_texture().get_image().save_png(out)
				print("  saved ", out)
				quit()
				return
			if cs == "role":
				# A role's move on a field: ROLE shieldwright, sawbones, hexer, rallier, breakwater.
				var rr: String = OS.get_environment("ROLE")
				var rev: Dictionary = {}
				match rr:
					"shieldwright", "sawbones":
						rev = { "t": "role", "role": rr, "foe": 1, "to": 0, "amount": 9.0, "hp": 20.0, "shield": 9.0, "name": rr.capitalize() }
					"hexer":
						rev = { "t": "role", "role": "hexer", "foe": 1, "seat": 0, "status": "blinded", "name": "Hexer" }
					"rallier":
						rev = { "t": "role", "role": "rallier", "foe": 1, "all": [0, 1], "name": "Rallier" }
					_:
						rev = { "t": "intercept", "foe": 1, "from": 0, "seat": 0 }
				kst2._one(rev)
				await create_timer(float(OS.get_environment("FX_S")) if OS.get_environment("FX_S") != "" else 0.5).timeout
				root.get_texture().get_image().save_png(out)
				print("  saved ", out)
				quit()
				return
			if cs == "chips":
				for sx0: Dictionary in kb["seats"]:
					Battle.apply_status(sx0["statuses"], "marked", 0.2, 2.0)
				Battle.apply_status(kb["seats"][0]["statuses"], "fortify", 0.2, 2.0)
			if cs == "chips" or cs == "xfire":
				kb["seats"][0]["charges"] = 3.0
				kb["seats"][1]["charges"] = 3.0
				push.call("plan", [], { "plans": { "ben": { "action": "volley", "aim": "critical" } } })
				for f: int in 20:
					await process_frame
			if cs == "xfire":
				kst2._choose("fire")
				for f: int in 30:
					await process_frame
				var xev: Array = Battle.resolve(kb, [{ "action": "fire", "aim": "critical" }, { "action": "volley", "aim": "critical" }])
				push.call("playing", xev, {})
			if cs == "target":
				for c: Dictionary in kst2.b["seats"][0]["crew"]:
					kst2._plan["ability"] = { "crew": c["id"], "target": 1 }
					c["cls"] = "mender"
					break
				kst2._paint_actions()
			if cs == "wait" or cs == "round":
				kst2._choose("reload")
				for f: int in 20:
					await process_frame
				push.call("plan", [], { "plans": { "anna": { "action": "reload" } } })
			if cs == "round":
				for f: int in 40:
					await process_frame
				for sx: Dictionary in kb["seats"]:
					sx["charges"] = 3.0
				var ev: Array = Battle.resolve(kb, [{ "action": "fire", "aim": "critical", "target": 1 }, { "action": "volley", "aim": "critical", "target": 1 }])
				push.call("playing", ev, {})
			for f: int in int(OS.get_environment("SHOT_F")) if OS.get_environment("SHOT_F") != "" else 10:
				await process_frame
		"castfilm":
			# A cast, close up: a picture at each of CAST_FILM's seconds after the
			# pose is thrown (out, with _0, _1 ... added).
			sea._boat.position = Vector2(2300, 900)
			sea._zoom_to = float(OS.get_environment("REST_ZOOM")) if OS.get_environment("REST_ZOOM") != "" else 2.0
			hud.visible = false
			await create_timer(4.0).timeout
			var ct: PackedStringArray = OS.get_environment("CAST_FILM").split(",")
			var cims: Array = []
			var cat0: int = Time.get_ticks_msec()
			var landed: bool = false
			sea._boat.set_pose("cast")
			for cs0: String in ct:
				while Time.get_ticks_msec() - cat0 < int(float(cs0) * 1000.0):
					await process_frame
					if not landed and Time.get_ticks_msec() - cat0 >= int(1000.0 * float(OS.get_environment("CAST_LAND"))):
						landed = true
						sea._boat.set_pose("wait")
				await RenderingServer.frame_post_draw
				cims.append(root.get_texture().get_image())
			for ci0: int in cims.size():
				(cims[ci0] as Image).save_png(OS.get_cmdline_user_args()[0].replace(".png", "_%d.png" % ci0))
		"atrest":
			# The fishing boat lying still, close up: a picture every REST_GAP
			# seconds (out, with _0, _1 ... added). REST_ZOOM: how near;
			# REST_AT "x,y": where. A regular lies beside her.
			var ra: PackedStringArray = (OS.get_environment("REST_AT") if OS.get_environment("REST_AT") != "" else "2300,900").split(",")
			sea._boat.position = Vector2(float(ra[0]), float(ra[1]))
			sea._boat.velocity = Vector2.ZERO
			sea._zoom_to = float(OS.get_environment("REST_ZOOM")) if OS.get_environment("REST_ZOOM") != "" else 1.6
			hud.visible = false
			await create_timer(6.0).timeout
			var rims: Array = []
			for ri: int in 6:
				await create_timer(float(OS.get_environment("REST_GAP")) if OS.get_environment("REST_GAP") != "" else 0.8).timeout
				await RenderingServer.frame_post_draw
				rims.append(root.get_texture().get_image())
			for ri2: int in rims.size():
				(rims[ri2] as Image).save_png(OS.get_cmdline_user_args()[0].replace(".png", "_%d.png" % ri2))
		"dive":
			# A gauntlet: the whole map cleared, the boat at a maelstrom.
			# DIVE_V "davy"/"don"; DIVE_STEP: "water" (the maelstrom, near),
			# "entry" (the ready check), "fight" (down, the first depth),
			# "draft" / "party" (the draft table, alone / three at it),
			# "curse", "breather", "shrine", "haul", "dead". SHOT_F frames.
			var gdb: CaptainStore = sea.session.store
			var gu: String = sea.session.uid
			p["expedition_xp"] = 3000000.0
			p["ship_tier"] = 6.0
			p["gauntlet_fathoms"] = 140.0
			p["gauntlet_deepest"] = 23.0
			p["dons_gauntlet_deepest"] = 12.0
			p["gauntlet_upgrades"] = ["second_cast", "salt_ward", "sounding_line", "vigor"]
			var gst: Dictionary = RulesApi.run(gdb, gu, "getCrewState", [])
			for c: Dictionary in gst["board"]:
				RulesApi.run(gdb, gu, "recruitCrew", [c["id"]])
			var gids: Array = (RulesApi.run(gdb, gu, "getCrewState", [])["roster"] as Array).map(func(m: Dictionary) -> float: return float(m["id"]))
			for k: int in mini(3, gids.size()):
				RulesApi.run(gdb, gu, "assignToRaid", [gids[k], float(k)])
			var gcl: Array = []
			for n: Dictionary in Campaign.nodes():
				if n["type"] == "raid":
					gdb.add_clear(gu, str(n["raidId"]), 200000.0)
				elif n["type"] == "skirmish":
					p["has_completed_practice_raid"] = true
				else:
					gcl.append(n["id"])
			p["raid_node_progress"] = { "cleared": gcl, "choices": {} }
			sea._campaign.refresh()
			sea._open_sea_gate()
			var gv: String = OS.get_environment("DIVE_V") if OS.get_environment("DIVE_V") != "" else "davy"
			var gat: Vector2 = GauntletTable.maelstrom_of(gv)
			sea._boat.position = gat + Vector2(-1150, 950)
			if OS.get_environment("CAMP_ZOOM") != "":
				sea._camera.zoom = Vector2.ONE * float(OS.get_environment("CAMP_ZOOM"))
			for f: int in 40:
				await process_frame
			var gstep: String = OS.get_environment("DIVE_STEP") if OS.get_environment("DIVE_STEP") != "" else "water"
			# The screens off the entry: the Codex, the Records, a held dive.
			var conf_ids: Array = Js.list(Gauntlet.t()["confluences"]).map(func(c: Dictionary) -> String: return str(c["id"]))
			p["gauntlet_confluences_seen"] = conf_ids.slice(0, 7)
			if gstep == "heldentry":
				var snap: Dictionary = { "depth": 23.0, "boons": { "powder_and_shot": 3.0, "broadside_mastery": 2.0, "grapeshot": 1.0, "bilge_pump": 2.0 }, "taken": [conf_ids[0]], "takenCv": [],
					"marks": [], "curses": { "crushing_depth": 1.0 }, "stats": { "shots": 140.0, "crits": 41.0, "dmgDealt": 48210.0, "dmgTaken": 9120.0, "highestHit": 1420.0 },
					"crew": [], "mode": "solo", "banked": true, "pot": 9240.0, "at": "2026-10-03T21:00:00.000Z", "ms": 1694000.0 }
				p["gauntlet_solo_deepest"] = 23.0
				p["gauntlet_solo_best_depth_ms"] = 1694000.0
				p["gauntlet_solo_deepest_died"] = 27.0
				p["gauntlet_solo_runs_completed"] = 6.0
				p["gauntlet_solo_runs_sunk"] = 9.0
				p["gauntlet_solo_deepest_run"] = snap
				var snap2: Dictionary = snap.duplicate(true)
				snap2["depth"] = 17.0
				snap2["crew"] = ["Ben", "Cal"]
				snap2["banked"] = false
				snap2["mode"] = "coop"
				p["gauntlet_coop_deepest"] = 14.0
				p["gauntlet_coop_best_depth_ms"] = 1210000.0
				p["gauntlet_coop_runs_completed"] = 2.0
				p["gauntlet_coop_runs_sunk"] = 1.0
				p["gauntlet_coop_deepest_run"] = snap
				p["gauntlet_last_run"] = snap2
				p["gauntlet_fathoms_earned"] = 412.0
				p["gauntlet_max_hit"] = 1420.0
			if gstep == "heldentry":
				p["gauntlet_held"] = { gv: { "status": "held", "depth": 12.0, "pot": 4410.0, "mode": "solo", "keys": ["me"], "names": { "me": "You" }, "at": "2026-10-03T21:00:00.000Z" } }
			if gstep == "codex":
				var cx0: Control = GauntletCodex.new()
				cx0.set("variant", gv)
				cx0.set("profile", p)
				if OS.get_environment("CODEX_RUN") != "":
					cx0.set("run_cap", { "boons": { "powder_and_shot": 2.0, "broadside_mastery": 2.0, "grapeshot": 1.0, "bilge_pump": 1.0, "iron_hull": 1.0 }, "taken": [conf_ids[0]], "takenCv": [] })
				sea._hud_layer.add_child(cx0)
			elif gstep == "heldentry":
				sea.open_gauntlet(gv)
				for f: int in 6:
					await process_frame
				if OS.get_environment("ENTRY_TAB") != "":
					for n: Node in sea._hud_layer.get_children():
						if n is GauntletEntry:
							(n as GauntletEntry)._tab = OS.get_environment("ENTRY_TAB")
							# ENTRY_PICK: what is pressed on that tab.
							if OS.get_environment("ENTRY_PICK") != "":
								(n as GauntletEntry)._picks[OS.get_environment("ENTRY_TAB")] = OS.get_environment("ENTRY_PICK")
							(n as GauntletEntry)._paint()
			elif gstep != "water":
				Dice.install(Dice.Mulberry32.new(11))
				sea.open_gauntlet(gv)
				for f: int in 10:
					await process_frame
				var gt: GauntletTable = sea._solo_dive
				# DIVE_BOONS: a captain carrying a stack of powers into the dive.
				if OS.get_environment("DIVE_BOONS") != "" and gt._r.has("caps") and (gt._r["caps"] as Dictionary).has("me"):
					gt._r["caps"]["me"]["boons"] = { "broadside_mastery": 2.0, "powder_and_shot": 2.0, "wildfire": 2.0, "chainshot": 2.0, "executioner": 2.0, "giant_killer": 2.0, "dead_eye": 2.0, "rattling_shot": 1.0 }
				if gstep != "entry":
					gt.handle("me", sea.session, ["go"])
					if OS.get_environment("DIVE_BOONS") != "" and gt._r.has("caps") and (gt._r["caps"] as Dictionary).has("me"):
						gt._r["caps"]["me"]["boons"] = { "broadside_mastery": 2.0, "powder_and_shot": 2.0, "wildfire": 2.0, "chainshot": 2.0, "executioner": 2.0, "giant_killer": 2.0, "dead_eye": 2.0, "rattling_shot": 1.0 }
						gt._effects_onto(gt._r["b"]["seats"])
					for f: int in int(OS.get_environment("DIVE_WAIT")) if OS.get_environment("DIVE_WAIT") != "" else 150:
						await process_frame
					# CLEAR_FOES: the opening enemy gone (a between-fights shot, clean).
					if OS.get_environment("CLEAR_FOES") != "":
						for n9: Node in sea._hud_layer.get_children():
							if n9 is BattleStage:
								for fn: Variant in (n9 as BattleStage)._foe_nodes:
									if fn != null and is_instance_valid(fn):
										(fn as Node).queue_free()
					var gr: Dictionary = gt._r
					# DIVE_PARTY (haul, dead): a crew of three at the end (the shared
					# spoils sheet, ENDING TOGETHER).
					if gstep == "party" or OS.get_environment("DIVE_PARTY") != "":
						# Two more captains at the table (copies of this one).
						var ss: Array = gr["b"]["seats"]
						for nm: Array in [["ben", "Ben", "blue"], ["cal", "Cal", "pink"]]:
							var cp: Dictionary = (ss[0] as Dictionary).duplicate(true)
							cp["key"] = nm[0]
							cp["name"] = nm[1]
							cp["face"] = { "characterColor": nm[2], "hat": null }
							ss.append(cp)
							gr["caps"][nm[0]] = (gr["caps"]["me"] as Dictionary).duplicate(true)
						gr["run"]["drafts"] = 1.0
					match gstep:
						"draft", "party":
							gr["caps"]["me"]["boons"] = { "grapeshot": 1.0, "powder_and_shot": 2.0 }
							gt._open_draft("", 7)
							if gstep == "party" and OS.get_environment("DRAFT_SEQ") == "":
								gt.handle("ben", sea.session, ["pick", { "card": 1.0 }])
						"curse":
							gr["_x"] = 0
							gr["curse"] = { "offer": Gauntlet.draw_curse({}, 7, false, gv), "acks": {}, "rerolls": {} }
							gt._enter("curse")
						"breather":
							gr["run"]["pot"] = 4620.0
							gr["run"]["roll"] = { "cleared": 14.0, "prevWasBoss": false, "roundsSinceBoss": 2.0 }
							gr["run"]["curses"] = { "crushing_depth": 1.0, str(Gauntlet.t()["curses"][3]["id"]): 1.0 }
							if OS.get_environment("DIVE_BOONS") == "":
								gr["caps"]["me"]["boons"] = { "powder_and_shot": 2.0, "broadside_mastery": 1.0, "grapeshot": 1.0 }
							else:
								for q: int in [6, 9, 12]:
									gr["run"]["curses"][str(Gauntlet.t()["curses"][q]["id"])] = 1.0
							gr["caps"]["me"]["taken"] = [str(Gauntlet.confluences()[0]["id"])]
							gt._breather()
						"shrine":
							gr["shrine"] = { "picks": {}, "drafts": {} }
							gt._enter("shrine")
							# SHRINE_PICK: answer it after SHOT_F0 frames (coin, blood, walk).
							if OS.get_environment("SHRINE_PICK") != "":
								for f: int in int(OS.get_environment("SHOT_F0")) if OS.get_environment("SHOT_F0") != "" else 200:
									await process_frame
								gt.handle("me", sea.session, ["shrine", { "choice": OS.get_environment("SHRINE_PICK"), "stake": 5.0 }])
						"contract":
							var ck: String = str((Gauntlet.t()["contracts"] as Array)[0]["id"]) if Gauntlet.t()["contracts"] is Array else str((Gauntlet.t()["contracts"] as Dictionary).keys()[0])
							gr["job"] = { "kind": ck, "offers": [Gauntlet.build_contract(ck, 1, 8), Gauntlet.build_contract(ck, 2, 8), Gauntlet.build_contract(ck, 3, 8)], "votes": {} }
							gt._enter("contract")
						"jobresult":
							var jk: String = str((Gauntlet.t()["contracts"] as Dictionary).keys()[0])
							gr["jobResult"] = { "job": Gauntlet.build_contract(jk, 2, 8), "met": true }
							gt._enter("jobResult")
						"marks":
							var mids: Dictionary = { "shark": [{ "pct": 18, "cat": "damage" }, { "pct": 9, "cat": "crit" }], "whale": [{ "pct": 20, "cat": "hull" }, { "pct": 8, "cat": "heal" }] }
							gr["donFall"] = {}
							gr["marks"] = { "offers": { "me": mids }, "picks": {} }
							gt._enter("marks")
						"divecodex":
							gr["caps"]["me"]["boons"] = { "wildfire": 2.0, "permafrost": 1.0, "broadside_mastery": 1.0, "grapeshot": 1.0, "executioner": 1.0 }
							gr["caps"]["me"]["taken"] = ["thermal_shock"]
							gt._breather()
							for f9: int in 420:
								await process_frame
							for n9: Node in root.find_children("*", "GauntletOverlay", true, false):
								(n9 as GauntletOverlay)._codex()
						"fence":
							gr["fence"] = { "stalls": { "me": { "items": Gauntlet.fence_stock(false), "sold": [] } }, "done": {}, "drafts": {} }
							gt._enter("fence")
						"haul":
							gr["run"]["pot"] = 9240.0
							gr["run"]["roll"] = { "cleared": 19.0, "prevWasBoss": true, "roundsSinceBoss": 0.0 }
							gt._bank()
							if OS.get_environment("DIVE_PARTY") != "":
								# The others' pays (a solo table pays only "me"):
								# copies of hers, one towed along twice.
								for pk: String in ["ben", "cal"]:
									gr["pays"][pk] = (gr["pays"]["me"] as Dictionary).duplicate(true)
									gr["pays"][pk]["record"] = false
								gr["pays"]["ben"]["items"] = ["davys_hand_cannon"]
								gr["pays"]["ben"]["vouchers"] = ["captain"]
								gr["caps"]["ben"]["towed"] = 2.0
								preload("res://game/gauntlet_pay.gd").spoils(gt, "banked", 19)
								gt._enter("haul")
							# HAUL_LOOT: the chest's chase drops a film shows off.
							if OS.get_environment("HAUL_LOOT") != "":
								var py: Dictionary = gr["pays"]["me"]
								py["items"] = ["davys_hand_cannon", "captains_carapace"]
								py["vouchers"] = ["captain"]
								gt._enter("haul")
						"dead":
							gr["run"]["pot"] = 3100.0
							gt._dive_lost([])
							gt._advance()
							if OS.get_environment("DIVE_PARTY") != "":
								for pk2: String in ["ben", "cal"]:
									gr["pays"][pk2] = (gr["pays"]["me"] as Dictionary).duplicate(true)
									gr["caps"][pk2]["out"] = "sunk"
								preload("res://game/gauntlet_pay.gd").spoils(gt, "lost", int(Js.num(gr["pays"]["me"].get("depth"))))
								gt._enter("dead")
			for f: int in int(OS.get_environment("SHOT_F")) if OS.get_environment("SHOT_F") != "" else 60:
				await process_frame
			# ENTRY: replay the enemy's arrival as this boss (or "elite").
			if OS.get_environment("ENTRY") != "":
				for n: Node in sea._hud_layer.get_children():
					if n is BattleStage:
						var bs2: BattleStage = n
						var want: String = OS.get_environment("ENTRY")
						var en: Dictionary = Battle.foes(bs2.b)[0]
						en["boss"] = want != "elite"
						en["elite"] = want == "elite"
						for pool: String in ["davyBosses", "donBosses"]:
							for pr: Array in Gauntlet.t()["pools"][pool]:
								if str(pr[1]) == want:
									var hd: Dictionary = Gauntlet.hand(pr)
									en["image"] = hd.get("image")
									en["id"] = want
						if want == "don_finleone":
							var ap: Dictionary = Gauntlet.hand(Gauntlet.t()["pools"]["apex"])
							en["image"] = ap.get("image")
							en["id"] = want
						bs2._enemy_enters()
			# ORDER: give this crew order (its index) before the shot.
			if OS.get_environment("ORDER") != "":
				for n: Node in sea._hud_layer.get_children():
					if n is BattleStage:
						var bs3: BattleStage = n
						if OS.get_environment("CHARGES") != "":
							bs3.b["seats"][bs3.me]["charges"] = float(OS.get_environment("CHARGES"))
						bs3._toggle_order(bs3.b["seats"][bs3.me]["crew"][int(OS.get_environment("ORDER"))])
						if OS.get_environment("HOVER") != "":
							var cards: Array = bs3._crew_row.get_children().filter(func(n2: Node) -> bool: return not n2.is_queued_for_deletion())
							(cards[int(OS.get_environment("HOVER"))] as BattleLook.CrewCard).pin_caption = true
			# DIVE_DEPTH: the water as at this depth (the band's look).
			if OS.get_environment("DIVE_DEPTH") != "":
				for n: Node in sea._hud_layer.get_children():
					if n is BattleStage:
						sea.water_theme = (n as BattleStage)._water_theme({ "depth": float(OS.get_environment("DIVE_DEPTH")) })
			# DIVE_FILM ("0.1,0.6,..."): press Dive Deeper at the breather and keep a
			# picture at each of these seconds after it (out, with _0, _1 ... added).
			if OS.get_environment("DIVE_FILM") != "":
				var fgt: GauntletTable = sea._solo_dive
				Js.obj(fgt._r["run"].get("roll"))["cleared"] = float(Js.nz(fgt._r["run"]["roll"].get("cleared"), 14.0))
				await create_timer(2.5).timeout
				fgt.handle("me", sea.session, ["vote", "dive"])
				var fat: int = Time.get_ticks_msec()
				var fims: Array = []
				for fs: String in OS.get_environment("DIVE_FILM").split(","):
					while Time.get_ticks_msec() - fat < int(float(fs) * 1000.0):
						await process_frame
					await RenderingServer.frame_post_draw
					fims.append(root.get_texture().get_image())
				for fi: int in fims.size():
					(fims[fi] as Image).save_png(OS.get_cmdline_user_args()[0].replace(".png", "_%d.png" % fi))
			# SHOT_MS: wait this long in real time instead (a moment mid-play).
			if OS.get_environment("SHOT_MS") != "":
				await create_timer(float(OS.get_environment("SHOT_MS")) / 1000.0).timeout
			if OS.get_environment("DIVE_PROBE") != "":
				for n: Node in sea._hud_layer.get_children():
					if n is BattleStage:
						var bs: BattleStage = n
						print("PROBE cam ", sea._camera.get_screen_center_position(), " camzoom ", sea._camera.zoom, " offset ", sea._camera.offset, " anchor ", sea._camera.anchor_mode, " boat ", sea._boat.position, " at ", bs._at, " foe ", bs._foe_pos, " stage ", sea.stage, " vp ", sea.get_viewport_rect().size)
		"campaign":
			# The campaign's water. CAMP_UPTO: every stop up to this node cleared
			# (raids by their clears); CAMP_AT: the node to sit beside (its dock
			# or its island); CAMP_OPEN: press it (its scene or its sheet);
			# CAMP_ZOOM: the camera's zoom; SHOT_F frames after.
			var cdb: CaptainStore = sea.session.store
			var cu: String = sea.session.uid
			p["expedition_xp"] = 3000000.0
			p["doubloons"] = 60000.0
			p["ship_tier"] = float(OS.get_environment("SHIP_TIER")) if OS.get_environment("SHIP_TIER") != "" else (6.0 if OS.get_environment("SHIP_SKIN") != "" else 4.0)
			var st0: Dictionary = RulesApi.run(cdb, cu, "getCrewState", [])
			for c: Dictionary in st0["board"]:
				RulesApi.run(cdb, cu, "recruitCrew", [c["id"]])
			var ids3: Array = (RulesApi.run(cdb, cu, "getCrewState", [])["roster"] as Array).map(func(m: Dictionary) -> float: return float(m["id"]))
			for k: int in mini(3, ids3.size()):
				RulesApi.run(cdb, cu, "assignToRaid", [ids3[k], float(k)])
			# (The first seat last: two of one fish cannot both sit.)
			if not ids3.is_empty():
				RulesApi.run(cdb, cu, "assignToRaid", [ids3[int(OS.get_environment("CAPTAIN")) if OS.get_environment("CAPTAIN") != "" else 0], 0.0])
			var upto: String = OS.get_environment("CAMP_UPTO")
			if upto != "":
				var cl: Array = []
				for n: Dictionary in Campaign.nodes():
					if n["type"] == "raid":
						cdb.add_clear(cu, str(n["raidId"]), 200000.0)
					elif n["type"] == "skirmish":
						p["has_completed_practice_raid"] = true
					else:
						cl.append(n["id"])
					if n["id"] == upto:
						break
				p["raid_node_progress"] = { "cleared": cl, "choices": {} }
			sea._campaign.refresh()
			sea._open_sea_gate()
			var at_id: String = OS.get_environment("CAMP_AT") if OS.get_environment("CAMP_AT") != "" else "intro"
			var where: Vector2 = North.SEA_GATE + Vector2(0, -600)
			var shp: CampaignWater.Ship = sea._campaign.ship(at_id)
			if shp != null:
				where = shp.dock() + Vector2(-40, 30)
				# CAMP_FROM "x,y": lying that way off the ship instead.
				if OS.get_environment("CAMP_FROM") != "":
					var cf: PackedStringArray = OS.get_environment("CAMP_FROM").split(",")
					where = shp.position + Vector2(float(cf[0]), float(cf[1]))
			else:
				for isl: Dictionary in Campaign.water()["beats"] + Campaign.water()["caches"]:
					if isl["node"] == at_id:
						for i: Dictionary in Campaign.water()["isles"]:
							if i["id"] == isl["isle"]:
								where = Vector2(float(i["x"]), float(i["y"])) + Vector2(-float(i["r"]) - 120.0, 120.0)
			sea._boat.position = where
			# CAMP_CLEAR: no fog over it, to see the water and its islands.
			if OS.get_environment("CAMP_CLEAR") != "":
				process_frame.connect(func() -> void: sea._xfog.visible = false)
			# CAMP_SAIL: under way that way (x,y), to see her turned.
			if OS.get_environment("CAMP_SAIL") != "":
				var sl: PackedStringArray = OS.get_environment("CAMP_SAIL").split(",")
				sea._boat.target = where + Vector2(float(sl[0]), float(sl[1])).normalized() * 4000.0
			if OS.get_environment("CAMP_ZOOM") != "":
				sea._camera.zoom = Vector2.ONE * float(OS.get_environment("CAMP_ZOOM"))
			for f: int in 40:
				await process_frame
			if OS.get_environment("GW_TAB") != "":
				p["ship_tier"] = 6.0
				p["raid_items"] = ["corsair_cannon", "corsair_prime_cannon", "navigators_compass", "gunners_sight", "reinforced_hull", "war_drum", "krusts_carapace", "the_standing_wall", "bloodletter", "leviathans_cannon", "chain_shot", "incendiary_cannonball"]
				p["equipped_raid_items"] = ["the_standing_wall", "bloodletter", "gunners_sight"]
				p["owned_ship_skins"] = ["finndicate_hull", "galaxy_hull", "corsair_hull", "pitch_black_hull"]
				p["ship_name"] = "The Salt Widow"
				# GW_TIER: another ship. GW_FULL: every seat and mount there can
				# be, all taken; GW_EMPTY: none. GW_OPEN: a place pressed
				# ("crew=0", "item=1"), and GW_HOT the choice held over.
				if OS.get_environment("GW_TIER") != "":
					p["ship_tier"] = float(OS.get_environment("GW_TIER"))
					p["equipped_raid_items"] = p["equipped_raid_items"].slice(0, Armory.slots(p))
				if OS.get_environment("GW_FULL") != "":
					p["ship_classes"] = { "thread": "crew_quarters" }
					p["has_sixth_berth"] = true
					p["has_armory_expansion"] = true
					p["finn_spoil_free"] = "nav"
					p["raid_items"].append("borrowed_jaw")
					var cards: Array = Crew.cards()
					var crew: Array = cdb.save["crew"]
					while crew.size() < 8:
						var more: Dictionary = crew[0].duplicate(true)
						more["id"] = 9000.0 + crew.size()
						crew.append(more)
					for k: int in crew.size():
						crew[k]["card_id"] = float(cards[(k * 17 + 5) % cards.size()]["id"])
						crew[k]["rarity"] = 1.0 + k % 4
						crew[k]["raid_slot"] = float(k) if k < Crew.party_slots(p) else null
					p["equipped_raid_items"] = ["the_standing_wall", "bloodletter", "gunners_sight", "war_drum", "navigators_compass", "chain_shot"].slice(0, Armory.slots(p)) + ["borrowed_jaw"]
				if OS.get_environment("GW_EMPTY") != "":
					p["equipped_raid_items"] = []
					for c: Dictionary in cdb.save["crew"]:
						c["raid_slot"] = null
				# GW_NEW: items just come aboard. GW_SEA: from the Ship button (GW_SEA=an
				# item: with it in hand). GW_CALL: the callout on the water.
				if OS.get_environment("GW_NEW") != "":
					p["raid_items_seen"] = p["raid_items"].filter(func(x: Variant) -> bool: return not OS.get_environment("GW_NEW").split(",").has(str(x)))
				# GW_SETS: setups kept (1), one of them on (on), being named (new), or
				# another pointed at (over).
				var sets: String = OS.get_environment("GW_SETS")
				if sets != "":
					var st_db: CaptainStore = sea.session.store
					RaidSetups.keep(st_db, sea.session.uid, -1, "Bosses")
					var was_on: Array = p["equipped_raid_items"].duplicate()
					Armory.save_equipped(st_db, sea.session.uid, ["chain_shot", "war_drum", "krusts_carapace"])
					RaidSetups.keep(st_db, sea.session.uid, -1, "Long runs")
					Armory.save_equipped(st_db, sea.session.uid, was_on if sets != "1" else was_on.slice(0, 1))
				if OS.get_environment("GW_CALL") != "":
					hud._set_phase("idle")
					sea._fit_call._show(Array(OS.get_environment("GW_CALL").split(",")))
					hud.refresh()
					for f: int in 40:
						await process_frame
				elif OS.get_environment("GW_SEA") != "":
					sea.open_fit("" if OS.get_environment("GW_SEA") == "1" else OS.get_environment("GW_SEA"))
				else:
					sea._dock("gunwharf")
				for f: int in 5:
					await process_frame
				for n: Node in sea._room_layer.get_children():
					if n is GunwharfSheet:
						n._tab = OS.get_environment("GW_TAB")
						if OS.get_environment("GW_PICK") != "":
							n._picks[n._tab] = int(OS.get_environment("GW_PICK"))
						if OS.get_environment("GW_REWALK") != "":
							p["ship_classes"] = { "thread": "master_gunner", "sunken_hand": "master_gunner_ii", "the_coffers": "ironside" }
							if not Js.includes(n.session.store.save["clears"], "the_throne"):
								n.session.store.save["clears"].append("the_throne")
							n._rewalk = { "thread": "helmsman" }
						n._paint()
						if sets == "new":
							n._fit._set_naming("edit")
						elif sets == "over":
							for b: Node in n._fit._side.find_children("", "Button", true, false):
								if (b as Button).text == "Long runs":
									(b as Button).mouse_entered.emit()
						if OS.get_environment("GW_OPEN") != "":
							n._fit.show_place(OS.get_environment("GW_OPEN").replace("=", ":"))
							if OS.get_environment("GW_HOT") != "":
								await process_frame
								var tiles: Array = n._fit._tray.find_children("", "Button", true, false).filter(func(b: Node) -> bool: return b is Side.Row)
								tiles[int(OS.get_environment("GW_HOT"))].mouse_entered.emit()
						for f: int in 40:
							await process_frame
			if OS.get_environment("CAMP_CHART") != "":
				sea._open_chart()
				await process_frame
				sea._chart._scale_to = float(OS.get_environment("CAMP_CHART"))
				sea._chart._center = Vector2(0, -11000)
			# CAMP_FIGHT: the raid at CAMP_AT (its id), its boss's fight.
			if OS.get_environment("CAMP_FIGHT") != "":
				sea._launch(OS.get_environment("CAMP_FIGHT"), at_id)
				for f: int in 10:
					await process_frame
				for n: Node in sea._hud_layer.get_children():
					if n is BattleStage:
						var fst: BattleStage = n
						fst._spoke = true
						for f: int in 200:
							await process_frame
						var g2: int = 0
						while not fst.b["enemy"]["boss"] and g2 < 20:
							g2 += 1
							Battle.next_fight(fst.b)
						fst._enemy_enters()
						fst._frame()
			if OS.get_environment("CAMP_OPEN") != "":
				if OS.get_environment("CAMP_NOINTRO") != "":
					NodeSheet._intro_seen[OS.get_environment("CAMP_OPEN")] = true
				sea.open_node(OS.get_environment("CAMP_OPEN"))
				if OS.get_environment("PRIZE") != "":
					for f: int in 40:
						await process_frame
					for ns0: Node in sea.find_children("*", "", true, false):
						if ns0 is NodeSheet:
							(ns0 as NodeSheet)._prize = OS.get_environment("PRIZE")
							(ns0 as NodeSheet)._paint()
				# CAMP_PICK: the row chosen on the sheet, by its id.
				if OS.get_environment("CAMP_PICK") != "":
					for f: int in 40:
						await process_frame
					for ns: Node in sea.find_children("*", "", true, false):
						if ns is NodeSheet:
							(ns as NodeSheet)._choose(OS.get_environment("CAMP_PICK"))
				# CAMP_PRESS: the sheet's button that begins with these words.
				if OS.get_environment("CAMP_PRESS") != "":
					for f: int in 40:
						await process_frame
					for b: Node in sea._hud_layer.find_children("", "Button", true, false):
						if (b as Button).text.begins_with(OS.get_environment("CAMP_PRESS")):
							(b as Button).pressed.emit()
							break
			for f: int in int(OS.get_environment("SHOT_F")) if OS.get_environment("SHOT_F") != "" else 30:
				await process_frame
		"puzzle":
			# A campaign puzzle's board over the sea. PUZZLE_NODE: the node
			# (default smugglers_chart); PUZZLE_WIN: solve it on the spot (to
			# see the reveal); PUZZLE_FIRE: fire the mirror run's lantern;
			# SHOT_F frames after.
			var pid: String = OS.get_environment("PUZZLE_NODE") if OS.get_environment("PUZZLE_NODE") != "" else "smugglers_chart"
			var board: PuzzleBoard = PuzzleBoard.make(Campaign.node(pid)["puzzle"])
			board.session = sea.session
			sea._hud.hold_for(board)
			sea._hud_layer.add_child(board)
			if OS.get_environment("PUZZLE_WIN") != "":
				for f: int in 5:
					await process_frame
				board.win()
			if OS.get_environment("PUZZLE_FIRE") != "":
				for f: int in 5:
					await process_frame
				# PUZZLE_FIRE=sol: the mirrors turned to the known solve first.
				if OS.get_environment("PUZZLE_FIRE") == "sol":
					for mk: Array in [["3,0", "\\"], ["1,5", "/"], ["1,7", "\\"], ["6,5", "/"], ["6,1", "\\"]]:
						board.get("_orient")[mk[0]] = mk[1]
					board.call("_retrace")
				board.call("_fire")
			for f: int in int(OS.get_environment("SHOT_F")) if OS.get_environment("SHOT_F") != "" else 40:
				await process_frame
		"chartroom":
			# The Chart Room. CHART_TAB: match, minefield, rigging, hold, chart;
			# CHART_PTS: charting points to start with; SHOT_F frames after.
			p["fishing_xp"] = float(Rules.data()["xpTable"][40])
			p["puzzle_points"] = float(OS.get_environment("CHART_PTS")) if OS.get_environment("CHART_PTS") != "" else 130.0
			sea._enter_room("chart_room")
			for f: int in 20:
				await process_frame
			var cr: ChartStudy = sea._room_layer.get_child(0)
			if OS.get_environment("CHART_TAB") != "":
				cr.open(OS.get_environment("CHART_TAB"))
			# CHART_PLAY: a move on the open board once it has settled (any
			# value; the Minefield takes "flag", the Rigging "set");
			# CHART_SLOW: the game's clock slowed to this after SHOT_F frames,
			# so the shot lands mid-move.
			if OS.get_environment("CHART_PLAY") != "":
				for f: int in 40:
					await process_frame
				cr._view.call("play_for_shot", OS.get_environment("CHART_PLAY"))
			for f: int in int(OS.get_environment("SHOT_F")) if OS.get_environment("SHOT_F") != "" else 40:
				await process_frame
			if OS.get_environment("CHART_SLOW") != "":
				Engine.time_scale = float(OS.get_environment("CHART_SLOW"))
		"crewbunks":
			# The Bunks room: a full hall, hands asleep, one stint done, a draw
			# from the deep waiting. BUNK_SHOW: "wake" collects the done one,
			# "promo" shows a promotion card; SHOT_F frames after.
			var sdb: CaptainStore = sea.session.store
			var su: String = sea.session.uid
			p["expedition_xp"] = 50000000.0
			# The scratch captain is kept between runs: last run's bunks go, and
			# HTIER sets the hall.
			sdb.save["bunks"] = []
			sdb.save["bunk_line"] = []
			sdb.save["homestead"] = { "house": 3.0, "yards": { "bunkhouse": { "level": float(OS.get_environment("HYARD")) } } } if OS.get_environment("HYARD") != "" else {}
			for old: Dictionary in Crew.live(sdb):
				old["pending_trait"] = null
			p["crew_hall_tier"] = 1.0
			p["crew_drill_level"] = 1.0
			p["crew_stores_level"] = 1.0
			p["fishing_xp"] = float(Rules.data()["xpTable"][80])
			p["doubloons"] = 9000000.0
			for d: int in 4:
				var st0: Dictionary = RulesApi.run(sdb, su, "getCrewState", [])
				for c: Dictionary in st0["board"]:
					RulesApi.run(sdb, su, "recruitCrew", [c["id"]])
				p["last_free_recruit_date"] = "old%d" % d
			for k: int in (int(OS.get_environment("HTIER")) - 1 if OS.get_environment("HTIER") != "" else 5):
				RulesApi.run(sdb, su, "upgradeCrewHall", [])
			for k: int in 2:
				RulesApi.run(sdb, su, "buyHallUpgrade", ["drill"])
				RulesApi.run(sdb, su, "buyHallUpgrade", ["stores"])
			var ids: Array = (RulesApi.run(sdb, su, "getCrewState", [])["roster"] as Array).map(func(m: Dictionary) -> float: return float(m["id"]))
			RulesApi.run(sdb, su, "bunkCrew", [ids[0], 0.0, null])
			RulesApi.run(sdb, su, "bunkCrew", [ids[5], 5.0, 1.0])
			var t0: float = Clock.now_ms()
			Clock.install(func() -> float: return t0 + 3600000.0 * 1.2)
			RulesApi.run(sdb, su, "collectBunk", [ids[5]])
			RulesApi.run(sdb, su, "bunkCrew", [ids[1], 1.0, null])
			RulesApi.run(sdb, su, "bunkCrew", [ids[2], 2.0, null])
			# BUNK_H: hours on (6.4 finishes the first stint).
			var on: float = float(OS.get_environment("BUNK_H")) if OS.get_environment("BUNK_H") != "" else 3.05
			Clock.install(func() -> float: return t0 + 3600000.0 * on)
			RulesApi.run(sdb, su, "bunkCrew", [ids[3], 3.0, null])
			RulesApi.run(sdb, su, "checkPromotions", [])
			# BUNK_LINE: how many wait in line.
			for k: int in int(OS.get_environment("BUNK_LINE")):
				RulesApi.run(sdb, su, "lineUp", [ids[8 + k]])
			if OS.get_environment("BUNK_OFFER") != "":
				for c: Dictionary in Crew.live(sdb):
					if float(c["id"]) in [ids[6], ids[7]]:
						c["pending_trait"] = "s:2,-1,0"
			var ch: CrewHall = CrewHall.new()
			ch.session = sea.session
			ch.room = "bunks"
			ch.set_meta("promos", true)
			sea._room_layer.add_child(ch)
			for f: int in 30:
				await process_frame
			var show: String = OS.get_environment("BUNK_SHOW")
			if OS.get_environment("BUNK_LINE") != "" and show != "pick":
				ch._keep["bunks"] = 9999
				ch._scroll.scroll_vertical = 9999
			if show == "wake":
				var hb: HallBunks = ch.find_children("", "HallBunks", true, false)[0]
				for t: Dictionary in hb.bunks():
					if HallBunks.done(t):
						hb.collect(t)
						break
			elif show == "pick":
				(ch.find_children("", "HallBunks", true, false)[0] as HallBunks).pick_for(int(OS.get_environment("BUNK_SLOT")) if OS.get_environment("BUNK_SLOT") != "" else 5)
			elif show != "" and show != "promo":
				# "bunk:0", "ladder:drill": that one on the sea.
				ch._pick_kind = show.get_slice(":", 0)
				ch._pick = { "slot": int(show.get_slice(":", 1)) } if ch._pick_kind == "bunk" else { "id": ids[8 + int(show.get_slice(":", 1))] } if ch._pick_kind == "line" else { "kind": show.get_slice(":", 1) }
				ch._draw_room()
			elif show == "promo":
				var pc: PromotionCard = PromotionCard.new()
				var m0: Dictionary = (ch._state["roster"] as Array)[0]
				var cls: Dictionary = Crew.class_of(str(m0["slug"]))
				pc.promo = { "name": m0["name"], "art": "/card-arts/%s.webp" % str(m0["filename"]).get_basename(), "className": cls.get("name", ""), "color": cls.get("color", "#d9a83a"), "tier": "III", "level": 25.0, "from": cls["milestones"][1]["desc"], "to": cls["milestones"][2]["desc"] }
				ch.add_child(pc)
			for f: int in int(OS.get_environment("SHOT_F")) if OS.get_environment("SHOT_F") != "" else 30:
				await process_frame
		"finnmoment":
			# A chapter of the Long Cast closing on the water. FINN_CH: 1 to 5;
			# SHOT_F: frames in.
			for f: int in 30:
				await process_frame
			FinnMoment.play(sea._world, sea._boat.position, sea._field, int(OS.get_environment("FINN_CH")) if OS.get_environment("FINN_CH") != "" else 1, sea._boat.z_index + 1)
			for f: int in int(OS.get_environment("SHOT_F")) if OS.get_environment("SHOT_F") != "" else 40:
				await process_frame
		"crewtrunk", "skinreveal":
			# Hands aboard, then the Parlor's first ranks paid and opened.
			for d: int in 4:
				var st: Dictionary = RulesApi.run(sea.session.store, sea.session.uid, "getCrewState", [])
				for c: Dictionary in st["board"]:
					RulesApi.run(sea.session.store, sea.session.uid, "recruitCrew", [c["id"]])
				p["last_free_recruit_date"] = "old%d" % d
			Skins.grant(sea.session.store, sea.session.uid, "bosun", 5.0)
			var opened: Dictionary = {}
			for i: int in 4:
				opened = Skins.open(sea.session.store, sea.session.uid, "bosun")
			Skins.grant(sea.session.store, sea.session.uid, "captain", 1.0)
			var ch: CrewHall = CrewHall.new()
			ch.session = sea.session
			ch.room = "trunk"
			sea._room_layer.add_child(ch)
			for f: int in 20:
				await process_frame
			if what == "crewtrunk":
				ch._pick = Skins.by_id(OS.get_environment("SKIN_ID")) if OS.get_environment("SKIN_ID") != "" else opened.get("skin", {})
				if OS.get_environment("SKIN_ID") != "":
					(ch._skins["owned"] as Array).append(OS.get_environment("SKIN_ID"))
				ch._pick_kind = "skin"
				ch._draw_room()
				for f: int in 30:
					await process_frame
			else:
				var kind: String = OS.get_environment("SKIN_KIND") if OS.get_environment("SKIN_KIND") != "" else "captain"
				if OS.get_environment("SKIN_ID") != "":
					SkinReveal.play(ch, { "skin": Skins.by_id(OS.get_environment("SKIN_ID")), "tier": Skins.tier_of(Skins.by_id(OS.get_environment("SKIN_ID"))), "kind": kind })
				else:
					ch._open_voucher(kind)
				var frames: int = int(OS.get_environment("SHOT_F")) if OS.get_environment("SHOT_F") != "" else 200
				for f: int in frames:
					await process_frame
		"crewhall", "crewroster", "crewhalltier":
			# A few days of boards signed, so the roster has hands in it.
			for d: int in (6 if what != "crewhall" else 0):
				var st: Dictionary = RulesApi.run(sea.session.store, sea.session.uid, "getCrewState", [])
				for c: Dictionary in st["board"]:
					RulesApi.run(sea.session.store, sea.session.uid, "recruitCrew", [c["id"]])
				p["last_free_recruit_date"] = "old%d" % d
			p["crew_notices"] = { "harbor_bill": 2.0 }
			# CREW_NOTICES: the notices held, e.g. "harbor_bill:2,captains_proclamation:0".
			if OS.get_environment("CREW_NOTICES") != "":
				var held: Dictionary = {}
				for kv: String in OS.get_environment("CREW_NOTICES").split(","):
					held[kv.get_slice(":", 0)] = float(kv.get_slice(":", 1))
				p["crew_notices"] = held
			# CREW_SEEN=n: the book has met the first n crewmates (signed the
			# first n/2), for THE BOOK; CREW_ROOM=book opens it.
			if OS.get_environment("CREW_SEEN") != "":
				var met: Array = []
				for cd0: Dictionary in CrewHall.book_cards().slice(0, int(OS.get_environment("CREW_SEEN"))):
					met.append(float(cd0["id"]))
				p["crew_seen"] = met
				p["crew_signed"] = met.slice(0, met.size() / 2)
			var ch: CrewHall = CrewHall.new()
			ch.session = sea.session
			ch.room = { "crewhall": "recruit", "crewroster": "roster", "crewhalltier": "hall" }[what]
			if OS.get_environment("CREW_ROOM") != "":
				ch.room = OS.get_environment("CREW_ROOM")
			sea._room_layer.add_child(ch)
			for f: int in 20:
				await process_frame
			# CREW_POSTALL=1: Post all, as a press would; after CREW_F frames
			# press Next board and shoot SHOT_F frames on (mid-way).
			if what == "crewhall" and OS.get_environment("CREW_POSTALL") != "":
				ch._post_all()
				for f: int in (int(OS.get_environment("CREW_F")) if OS.get_environment("CREW_F") != "" else 200):
					await process_frame
				if OS.get_environment("CREW_NEXT") != "" and ch._next_btn != null:
					ch._next_btn.pressed.emit()
					for f: int in (int(OS.get_environment("SHOT_F")) if OS.get_environment("SHOT_F") != "" else 60):
						await process_frame
			# CREW_FULL=1: the roster filled to its capacity, then Sign on
			# pressed on the board's first card (the chooser of who to let go).
			# CREW_FULL=2: filled, the first card chosen and focused instead (the
			# side panel's and the card bar's "Roster full" words).
			if what == "crewhall" and OS.get_environment("CREW_FULL") != "":
				var stf: Dictionary = RulesApi.run(sea.session.store, sea.session.uid, "getCrewState", [])
				var capn: int = int(stf["capacity"])
				var pool: Array = Crew.cards().filter(func(cd1: Dictionary) -> bool: return Crew.group_for(str(cd1["slug"])) in [1, 2])
				var k2: int = 0
				while Crew.live(sea.session.store).size() < capn:
					var cd2: Dictionary = pool[k2 % pool.size()]
					(sea.session.save["crew"] as Array).append({ "id": sea.session.store.next_id(), "card_id": cd2["id"], "rarity": float(Crew.group_for(str(cd2["slug"]))), "power": 3.0 + k2 % 5, "dodge": 4.0 + k2 % 3, "fortune": 2.0 + k2 % 4, "effects": [], "pending_trait": null, "voyage_slot": null, "raid_slot": null, "xp": 400.0 * k2, "nickname": null, "recruited_at": "2026-10-01T00:00:00.000Z", "died_at": null })
					k2 += 1
				await ch._load()
				if OS.get_environment("CREW_FULL") == "2":
					ch._pick = Js.list(ch._state.get("board"))[0]
					ch._pick_kind = "board"
					ch._draw_room()
				else:
					ch._sign(Js.list(ch._state.get("board"))[0])
				for f: int in 30:
					await process_frame
			# CREW_HOVER=n: the pad's focus on board card n (its Sign on bar up);
			# with CREW_PICK=1 that card is also chosen (the side panel's
			# comparison against the hand put aboard, and its Sign on).
			if what == "crewhall" and OS.get_environment("CREW_HOVER") != "" and OS.get_environment("CREW_PULL") == "":
				# A hand of the same class aboard, to stack the card against.
				var hn: int = int(OS.get_environment("CREW_HOVER"))
				# Room on the roster (the shot's captain sails a full one).
				var crew9: Array = Js.list(sea.session.save.get("crew"))
				sea.session.save["crew"] = crew9.slice(0, mini(8, crew9.size()))
				var hc: Dictionary = Js.list(ch._state.get("board"))[hn]
				var want: Variant = Js.obj(Crew.t().get("classBySlug")).get(str(hc["slug"]))
				for cd3: Dictionary in Crew.cards():
					if Js.obj(Crew.t().get("classBySlug")).get(str(cd3["slug"]).to_lower()) == want:
						(sea.session.save["crew"] as Array).append({ "id": sea.session.store.next_id(), "card_id": cd3["id"], "rarity": float(Crew.group_for(str(cd3["slug"]))), "power": 4.0, "dodge": 5.0, "fortune": 3.0, "effects": [], "pending_trait": null, "voyage_slot": null, "raid_slot": null, "xp": 2600.0, "nickname": null, "recruited_at": "2026-10-01T00:00:00.000Z", "died_at": null })
						break
				await ch._load()
				if OS.get_environment("CREW_PICK") != "":
					ch._pick = Js.list(ch._state.get("board"))[hn]
					ch._pick_kind = "board"
					ch._draw_room()
				for f: int in 20:
					await process_frame
			# CREW_PULL=<notice id>: post it as a press would and shoot CREW_F
			# frames in (mid-reveal); CREW_LEGEND=1 makes the first face of the
			# pulled board a Legendary (the shot's own setup, set on the save;
			# the rules are untouched); CREW_SIGN=1 skips to the end and signs the
			# second card (its ABOARD stamp), shooting CREW_F frames after.
			if what == "crewhall" and OS.get_environment("CREW_PULL") != "":
				var hook: Callable = func() -> void:
					if OS.get_environment("CREW_LEGEND") == "":
						return
					var recs: Array = Js.list(sea.session.save.get("recruits"))
					for cc: Dictionary in Crew.cards():
						if str(cc.get("slug", "")).to_lower() == "catfish" and not recs.is_empty():
							recs[0]["card_id"] = cc["id"]
							recs[0]["rarity"] = 4.0
				ch._pull(OS.get_environment("CREW_PULL"), hook)
				var cf: int = int(OS.get_environment("CREW_F")) if OS.get_environment("CREW_F") != "" else 60
				if OS.get_environment("CREW_SIGN") != "":
					for f: int in 40:
						await process_frame
					ch._stage.skip()
					ch._settle()
					for f: int in 30:
						await process_frame
					# Room on the roster for one more.
					var crew0: Array = Js.list(sea.session.save.get("crew"))
					sea.session.save["crew"] = crew0.slice(0, mini(8, crew0.size()))
					# The hall reads the trimmed roster (else it asks who to let go).
					await ch._load()
					var bd: Array = Js.list(ch._state.get("board"))
					ch._pick = bd[1]
					ch._pick_kind = "board"
					ch._draw_room()
					ch._sign(bd[1])
				for f: int in cf:
					await process_frame
			var list: Array = Js.list(ch._state.get("board" if what == "crewhall" else "roster"))
			if OS.get_environment("CREW_PULL") != "":
				list = []
			if OS.get_environment("CREW_FULL") != "" or OS.get_environment("CREW_HOVER") != "" or OS.get_environment("CREW_POSTALL") != "" or OS.get_environment("CREW_ROOM") == "book":
				list = []
			if not list.is_empty() and what != "crewhalltier":
				ch._pick = list[0]
				ch._pick_kind = "board" if what == "crewhall" else "roster"
				ch._draw_room()
			# CREW_NOTICE=<id>: that notice on the sea.
			if OS.get_environment("CREW_NOTICE") != "":
				ch._pick = { "id": OS.get_environment("CREW_NOTICE") }
				ch._pick_kind = "notice"
				ch._draw_room()
			if OS.get_environment("CREW_ROOM") == "book" and OS.get_environment("CREW_PICK") != "":
				var bc: Array = CrewHall.book_cards()
				ch._pick = ch._book_entry(bc[int(OS.get_environment("CREW_PICK"))])
				ch._pick_kind = "book"
				ch._draw_room()
			for f: int in (30 if OS.get_environment("CREW_PULL") == "" else 0):
				await process_frame
		"levels":
			if OS.get_environment("GUIDE") == "renown":
				p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[99]) + 400000.0
				p["expedition_xp"] = float((Rules.data()["navXpTable"] as Array)[99]) + 60000.0
				p["fishing_renown_alloc"] = { "wisdom": 2.0, "providence": 1.0 }
				p["renown_respecs"] = 1.0
			hud.open_guide(OS.get_environment("GUIDE") if OS.get_environment("GUIDE") != "" else "levels")
			# GUIDE_ADD: points put in but not kept.
			if OS.get_environment("GUIDE_ADD") != "":
				for k: String in ["more/bounty", "more/bounty", "more/might"]:
					for b: Node in root.find_children("*", "Button", true, false):
						if b.get_meta("key", "") == k:
							(b as Button).pressed.emit()
			for f: int in 40:
				await process_frame
		"boattab":
			p["unlocked_boats"] = ["oak", "fire", "golden"]
			hud._open_loadout()
			for f: int in 30:
				await process_frame
			sea._locker._show_tab("boat")
			for f: int in 40:
				await process_frame
		"trailer":
			# A shot of the trailer (tests/trailer_shots.gd), CLIP its name.
			await TrailerFilm.new().run(self, sea, hud, p, OS.get_environment("CLIP"))
			quit()
			return
		"log":
			p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[41])
			p["expedition_xp"] = float((Rules.data()["navXpTable"] as Array)[17])
			p["highest_perfect_streak"] = 17.0
			p["total_perfects"] = 642.0
			p["fishing_casts"] = 3810.0
			p["fishing_crates_opened"] = 61.0
			p["fish_sold_doubloons"] = 184200.0
			p["lifetime_recruits"] = 14.0
			p["unlocked_badges"] = ["unbroken", "saltlung", "beginners_luck", "crate_digger", "sure_shot", "wet_behind_ears"]
			var ids: Array = (sea.session.save["species"] as Array).map(func(f: Dictionary) -> float: return float(f["id"]))
			for id: float in ids.slice(0, 70):
				sea.session.store.log_catch(sea.session.uid, id, null, "2026-10-01")
				sea.session.store.bump_lifetime(sea.session.uid, id, "2026-10-01")
			p["lifetime_species_count"] = 70.0
			var cl: Array = Campaign.nodes().slice(0, 7).map(func(n: Dictionary) -> String: return n["id"])
			p["raid_node_progress"] = { "cleared": cl }
			var cl0: CaptainsLog = hud.open_log(OS.get_environment("LOG") if OS.get_environment("LOG") != "" else "captain")
			# LOG_GROUP: a pursuit opened.
			cl0._group = OS.get_environment("LOG_GROUP")
			cl0._paint()
			for f: int in 40:
				await process_frame
		"tavern":
			for f0: Dictionary in Folk.roster().slice(0, 4):
				Folk._ensure(sea.session.store, f0["id"])
				Folk._row(sea.session.store, f0["id"])["points"] = [40.0, 16.0, 6.0, 2.0][Folk.roster().find(f0)]
			sea._enter_room("tavern")
			var tv: TavernRoom = sea._room_layer.get_child(sea._room_layer.get_child_count() - 1)
			if OS.get_environment("TV_CREW") != "":
				Charter.dir_override = "user://shot_charters"
				sea.session.charter = Charter.found("The Salt Hand", false, "b0", "Kong")
				# Three more captains in the Charter, ashore.
				for o: Array in [["b1", "Yoon", "sand", "black"], ["b2", "Matty", "pink", "blue"], ["b3", "Cass", "gray", "offwhite"]]:
					(sea.session.charter.data["berths"] as Array).append({ "key": o[0], "name": o[1], "look": { "color": o[2], "hat": o[3] } })
				tv._paint()
			# TV_LINES: which snatches the three tables have, "45,76,17".
			if OS.get_environment("TV_LINES") != "":
				(tv.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is TavernFloor)[0] as TavernFloor)._talk = Array(OS.get_environment("TV_LINES").split(",")).map(func(i: String) -> Dictionary:
					var o: Dictionary = (Tavern.data()["lines"][int(i)] as Dictionary).duplicate()
					o["faces"] = [Tavern.face(str(o["say"][0]), "a"), Tavern.face(str(o["say"][0]), "b")]
					return o)
			# TV_AT: "talk", "folk" or "crew"; TV_PICK: which one of them.
			if OS.get_environment("TV_AT") != "":
				var who: String = OS.get_environment("TV_PICK")
				tv.pick([OS.get_environment("TV_AT"), int(who) if OS.get_environment("TV_AT") == "talk" else who])
			for f: int in 200:
				await process_frame
			for f: int in 40:
				await process_frame
		"practice":
			# A practice fight off the home island (PFRAMES in).
			p["ship_tier"] = 6.0
			p["has_completed_practice_raid"] = true
			sea.session.save["homestead"] = { "house": 3.0 }
			sea.session.store.add_clear(sea.session.uid, "corsairs_reckoning", 400000.0)
			hud._set_phase("idle")
			hud._dial.visible = false
			sea.practise("corsairs_reckoning")
			for f: int in int(OS.get_environment("PFRAMES")) if OS.get_environment("PFRAMES") != "" else 420:
				await process_frame
		"homestead":
			var lit: Variant = Js.obj(sea.session.save.get("homestead")).get("boosts")
			sea.session.store.save["homestead"] = { "house": float(OS.get_environment("HTIER")) if OS.get_environment("HTIER") != "" else 3.0, "name": "Salt Hollow",
				"furniture": { "hearth": "hearth-copper", "floor": "floor-sail", "mount": "mount-catch", "cornerL": "cornerl-rods" },
				"owned": ["hearth-copper", "floor-sail", "mount-catch", "cornerl-rods"], "pinned": ["unbroken", "saltlung", "beginners_luck"] }
			p["unlocked_badges"] = ["unbroken", "saltlung", "beginners_luck", "crate_digger", "dead_eye"]
			if OS.get_environment("HFURN") != "":
				var fu: Dictionary = {}
				for pr: String in OS.get_environment("HFURN").split(","):
					fu[pr.get_slice("=", 0)] = pr.get_slice("=", 1)
				sea.session.store.save["homestead"]["furniture"] = fu
				sea.session.store.save["homestead"]["owned"] = fu.values()
			p["unlocked_pets"] = ["parrot_red", "seal_brown", "crab_blue"] if OS.get_environment("HALL") == "" else (Rules.data()["homeRooms"]["pets"] as Dictionary).keys()
			if OS.get_environment("HALL") != "":
				p["ancient_catches"] = [143.0, 144.0, 145.0, 146.0, 147.0, 148.0]
			if lit != null:
				sea.session.store.save["homestead"]["boosts"] = lit
			p["doubloons"] = 500000.0
			p["home_seen"] = OS.get_environment("HGUIDE") == ""
			if OS.get_environment("HRICH") != "":
				p["raid_items"] = ["war_drum", "war_drum", "gunners_sight", "chain_shot", "corsair_cannon"]
				p["equipped_raid_items"] = ["war_drum"]
				for hc: Dictionary in sea.session.store.save["crew"]:
					hc["raid_slot"] = null
					hc["voyage_slot"] = null
					hc["rarity"] = 4.0
				for hf: Dictionary in sea.session.store.save["species"]:
					if hf["habitat"] in ["deep", "abyss"] and int(hf["bite_rarity"]) >= 4:
						sea.session.store.save["hold"][Js.key(hf["id"])] = 2.0
			# HWORK: how much of the next house's goods a Charter has brought.
			sea.session.save.erase("charter")
			if OS.get_environment("HWORK") != "":
				_home_crew(sea, p, float(OS.get_environment("HWORK")))
				# HSOLO: the same, a captain alone.
				if OS.get_environment("HSOLO") != "":
					var hs: CaptainStore = sea.session.store
					hs.save.erase("charter")
					hs.save["homestead"]["works"]["size"] = 1.0
					for hg: String in hs.save["homestead"]["works"]["got"]:
						hs.save["homestead"]["works"]["got"][hg] = floor(HomeWorks.need(hs, hg) * float(OS.get_environment("HWORK")))
			# HYARD: the six buildings' levels ("3" for all, or "2,1,3,0,2,1");
			# HSITE: the one picked on the page.
			if OS.get_environment("HYARD") != "":
				var lvs: PackedStringArray = OS.get_environment("HYARD").split(",")
				var ys: Dictionary = {}
				for yi: int in HomeWorks.yards().size():
					var yd: Dictionary = HomeWorks.yards()[yi]
					ys[yd["id"]] = { "level": float(lvs[yi % lvs.size()]) }
				sea.session.store.save["homestead"]["yards"] = ys
				var yb: String = OS.get_environment("HSITE")
				if yb != "":
					var yg: Dictionary = {}
					for g2: String in Js.obj(HomeWorks.plan(sea.session.store, yb).get("goods")):
						if not g2.begins_with("hand:"):
							yg[g2] = floor(HomeWorks.need(sea.session.store, g2, yb) * 0.6)
					ys[yb]["works"] = { "size": 1.0, "got": yg, "by": { "a": yg } }
			# HBOOST: boosts won ("1"), and the rooms opened for them ("2", "3").
			if OS.get_environment("HBOOST") != "":
				for bq: String in ["corsairs_reckoning", "captain_krust", "the_blockade", "captain_krust_challenge", "captain_krust@coop"]:
					sea.session.store.add_clear(sea.session.uid, bq, 400000.0)
				p["boss_flags"] = 3.0
				p["dive_idols"] = 4.0
				sea.session.store.save["homestead"]["boosts"] = {}
				sea.session.store.save["homestead"]["boostSlots"] = { "raid": { "n": float(OS.get_environment("HBOOST")) - 1.0, "got": { "boss_flags": 1.0 } } }
				p["boost_pack"] = { "raid": ["tar", "harpoon", "trophy"], "fishing": ["lantern", "woodmap"] }
				if OS.get_environment("HBOOST") == "3":
					sea.session.store.save["homestead"]["boostSlots"]["fishing"] = { "n": 1.0 }
				p["pearls"] = 6.0
				sea.session.store.save["lifetime"]["88"] = { "n": 3.0 }
				sea.session.store.save["discoveries"] = ["a", "b", "c", "d", "e", "f"]
				p["boost_sets"] = [["hearth", "powder"], ["bell", "mount"]] if OS.get_environment("HBOOST") != "1" else []
				for bf: Dictionary in sea.session.store.save["species"]:
					if bf["habitat"] == "shallows" and Js.num(bf.get("sell_value")) > 0.0:
						sea.session.store.save["hold"][Js.key(bf["id"])] = 9.0
				if OS.get_environment("HBOOST") == "3":
					HomeBoosts.light_set(sea.session.store, sea.session.uid, "raid")
			# HSPARE: spare raid items; HWANT: pinned ones.
			if OS.get_environment("HSPARE") != "":
				p["raid_items"] = ["gunners_sight", "reinforced_hull", "reinforced_hull", "war_drum", "war_drum", "war_drum", "corsair_prime_cannon", "corsair_prime_cannon", "corsair_cannon", "corsair_cannon", "chain_shot", "chain_shot"]
				p["equipped_raid_items"] = ["corsair_prime_cannon"]
				p["kept_items"] = ["corsair_prime_cannon"]
				p["forge_scrap"] = 40.0
				if OS.get_environment("HSPARE") == "forge":
					p["gauntlet_upgrades"] = ["forge"]
			if OS.get_environment("HWANT") != "":
				p["wants"] = ["item:war_drum", "item:captains_carapace"]
				for rq: String in ["captain_krust", "the_quartermaster"]:
					sea.session.store.add_clear(sea.session.uid, rq, 400000.0)
			# HRACK: fish on the rack, one with a price, and one kept.
			if OS.get_environment("HRACK") != "":
				var rk: Dictionary = {}
				var rn: int = 0
				Market.current(sea.session.save)
				for rf: Dictionary in sea.session.store.save["species"]:
					if rf["habitat"] == "open_waters" and rk.size() < 4:
						rk[Js.key(rf["id"])] = { "n": 3.0 + rk.size() * 4.0, "ask": Rack.first_ask(sea.session.store, float(rf["id"])) if rk.size() > 1 else 0.0 }
					elif rf["habitat"] == "shallows" and rn < 4:
						sea.session.save["hold"][Js.key(rf["id"])] = 5.0
						rn += 1
				sea.session.save["rack"] = { "fish": rk, "seen": sea.session.save["market"]["lastTickAt"] }
				p["kept_fish"] = [float(str((sea.session.save["hold"] as Dictionary).keys()[0]))]
			hud._set_phase("idle")
			hud._dial.visible = false
			if OS.get_environment("HISLE") != "":
				var hp: Dictionary = Chart.port("home")
				sea._boat.position = Vector2(float(hp["x"]), float(hp["y"])) + Vector2(0, float(hp["r"]) * 1.15)
				sea.refresh_home()
				for f: int in 60:
					await process_frame
				# Held back, the whole island in the picture (HISLE=760: from the
				# same distance whatever its size, to compare one house with another).
				sea.set_process(false)
				sea._camera.position_smoothing_enabled = false
				sea._camera.global_position = Vector2(float(hp["x"]), float(hp["y"])) * Vector2(1, Chart.GROUND)
				sea._camera.zoom = Vector2.ONE * (900.0 / ((float(OS.get_environment("HISLE")) if float(OS.get_environment("HISLE")) > 1.0 else float(hp["r"])) * 2.0))
				hud.visible = false
			else:
				sea._dock("home")
			for f: int in 10:
				await process_frame
			for n: Node in sea._room_layer.get_children():
				if n is HomesteadRoom:
					n._raise.site = OS.get_environment("HSITE")
					n._raise.look = int(OS.get_environment("HLOOK"))
					# HFITS: outfits and a raid setup saved.
					if OS.get_environment("HFITS") != "":
						var ff: Dictionary = n.session.profile()
						ff["outfits"] = [{ "name": "Deep water", "rod": 5.0, "special": null, "eye": null, "bait": "worm", "boat": ff.get("equipped_boat"), "hat": ff.get("equipped_hat"), "pet": "parrot_red", "bow": null }, { "name": "Shallows", "rod": 1.0, "special": null, "eye": null, "bait": "worm", "boat": ff.get("equipped_boat"), "hat": null, "pet": null, "bow": null }]
						RulesApi.run(n.session.store, n.session.uid, "keepSetup", [-1.0, "Boss fights"])
					# HSAVE: hours a day's deposit has been in.
					if OS.get_environment("HSAVE") != "":
						n.session.profile()["doubloons"] = 400000.0
						RulesApi.run(n.session.store, n.session.uid, "savingsIn", [100000.0, float(OS.get_environment("HTERM"))])
						var sv: Dictionary = n.session.save["homestead"]["savings"]
						sv["from"] -= float(OS.get_environment("HSAVE")) * 3600000.0
						sv["until"] -= float(OS.get_environment("HSAVE")) * 3600000.0
					if OS.get_environment("HROOM") != "":
						n._tab = OS.get_environment("HROOM")
					if OS.get_environment("HPICK") != "":
						n._picks[n._tab] = int(OS.get_environment("HPICK")) if n._tab == "build" and OS.get_environment("HPICK").is_valid_int() else OS.get_environment("HPICK").replace("~", ":")
					n._paint()
			for f: int in 20:
				await process_frame
		"forge":
			p["gauntlet_upgrades"] = ["forge"]
			p["dons_gauntlet_upgrades"] = ["dg_abyssal_forge", "dg_abyssal_accel"]
			p["gauntlet_fathoms"] = 340.0
			p["forge_scrap"] = 60.0
			p["raid_items"] = ["gunners_sight", "reinforced_hull", "reinforced_hull", "war_drum", "war_drum", "corsair_prime_cannon", "corsair_prime_cannon", "corsair_prime_cannon", "captains_carapace", "davys_hand_cannon", "navigators_compass", "quartermasters_anchor", "incendiary_cannonball", "frozen_cannonball", "thunder_drum"]
			p["equipped_raid_items"] = ["corsair_prime_cannon", "gunners_sight"]
			p["raid_item_grades"] = { "corsair_prime_cannon": 1.0 }
			p["forge_recipes_learned"] = ["heavy_gunners_sight", "dreadnought_cannon", "marauders_cannon", "last_bastion"]
			p["forge_notes"] = { "emberfrost_cannonball": { "part": "incendiary_cannonball", "with": "frozen_cannonball" } }
			hud._set_phase("idle")
			hud._dial.visible = false
			sea._dock("forge_isle")
			for f: int in 10:
				await process_frame
			for n: Node in sea._room_layer.get_children():
				if n is ForgeBench:
					n._tab = OS.get_environment("FORGE_TAB") if OS.get_environment("FORGE_TAB") != "" else "anvil"
					if OS.get_environment("FORGE_PAIR") != "":
						var pr: PackedStringArray = OS.get_environment("FORGE_PAIR").split(",")
						n._slots = [pr[0], pr[1]]
						n._try()
					elif OS.get_environment("FORGE_PICK") != "":
						n._slots = [OS.get_environment("FORGE_PICK"), ""]
						n._picking = 1
						if OS.get_environment("FORGE_SPARE") != "":
							p["dons_gauntlet_upgrades"] = []
					n._paint()
					# FORGE_STRIKE=n: Forge it pressed, shot n frames on.
					if OS.get_environment("FORGE_STRIKE") != "":
						for f: int in 30:
							await process_frame
						Engine.time_scale = 0.3
						n._forge("forgeRaidItem", str(n._outcome["result"]), str(n._outcome["result"]))
						for f: int in int(OS.get_environment("FORGE_STRIKE")):
							await process_frame
			for f: int in 20:
				await process_frame
		"bounties":
			var bdb2: CaptainStore = sea.session.store
			for rr: String in ["captain_krust", "tollmasters_cut", "the_quartermaster", "the_throne"]:
				bdb2.add_clear(sea.session.uid, rr, 400000.0)
			p["bounty_points"] = 140.0
			p["bounty_milestones_claimed"] = 2.0
			p.erase("bounty_board")
			p["bounty_rung_seen"] = 4.0 if OS.get_environment("BNEWS") == "" else 0.0
			var bst: Dictionary = Bounties.state(bdb2, sea.session.uid)
			bdb2.add_clear(sea.session.uid, "captain_krust", 300000.0)
			Bounties.log_event(bdb2, sea.session.uid, "raid_hit", 320.0)
			hud._set_phase("idle")
			hud._dial.visible = false
			sea._dock("posting_house")
			for f: int in 30:
				await process_frame
			# BPICK: an order by where it stands, or "standing".
			for n: Node in sea._room_layer.get_children():
				if n is BountyBoard and OS.get_environment("BPICK") != "":
					var bk: String = OS.get_environment("BPICK")
					if bk == "standing":
						n._tab = "rank"
						n._paint()
					elif bk == "swap":
						Engine.time_scale = 0.25
						n._swap(str(n._st["bounties"][2]["id"]))
					else:
						Engine.time_scale = 0.25
						n._claim(str(n._st["bounties"][bk.to_int()]["id"]))
				# BCREW: a crew's order beside the rest.
				if n is BountyBoard and OS.get_environment("BCREW") != "":
					var co: Dictionary = Bounties.CREW_ORDERS[5]
					(n._st["bounties"] as Array).append({ "id": co["id"], "name": co["name"], "desc": co["desc"], "tier": "crew", "pay": 4000.0, "points": 3, "target": 5.0, "progress": 2.0, "claimed": false, "crew": true })
					(n._st["bounties"] as Array)[2]["name"] = "Beat the Cartographer on Challenge"
					(n._st["bounties"] as Array)[2]["desc"] = "Clear The Tollmaster's Cut on Challenge in under five and a quarter minutes."
					n._paint()
			for f: int in int(OS.get_environment("BWAIT")) - 20:
				await process_frame
			for f: int in 20:
				await process_frame
		"voyages":
			var vdb: CaptainStore = sea.session.store
			p["expedition_xp"] = float(Rules.data()["navXpTable"][31])
			p["ship_tier"] = 5.0
			var vc: Array = Crew.cards()
			var vids: Array = []
			for k: int in 6:
				var vid: float = vdb.next_id()
				vids.append(vid)
				(vdb.save["crew"] as Array).append({ "id": vid, "card_id": vc[k * 5 + 2]["id"], "rarity": 2.0, "power": 8.0 + k * 3.0, "dodge": 10.0, "fortune": 6.0 + k, "effects": [], "pending_trait": null, "voyage_slot": null, "raid_slot": null, "xp": 3000.0 * k, "nickname": null, "recruited_at": "2026-10-01T00:00:00.000Z", "died_at": null })
			for k: int in 3:
				Crew.assign(vdb, sea.session.uid, vids[k], "voyage", float(k))
			var vstep: String = OS.get_environment("VOY")
			vdb.save["voyages"] = []
			# VOY: a route by its key, or seat, out, home, haul, lost (one hand gone), past.
			if vstep in ["out", "home", "haul", "lost", "past"]:
				var sent: Dictionary = Voyages.send(vdb, sea.session.uid, "deep")
				if vstep == "lost":
					sent["voyage"]["crew_lost"] = [vids[2]]
					sent["voyage"]["events"][0]["baitDrop"] = "golden"
				if vstep != "out":
					sent["voyage"]["created_ms"] = Clock.now_ms() - float(sent["voyage"]["duration_ms"]) - 1000.0
				else:
					sent["voyage"]["created_ms"] = Clock.now_ms() - float(sent["voyage"]["duration_ms"]) * 0.4
			hud._set_phase("idle")
			hud._dial.visible = false
			sea._dock("charterhouse")
			for f: int in 10:
				await process_frame
			for n: Node in sea._room_layer.get_children():
				if n is VoyageBoard:
					if Voyages.ROUTES.has(vstep):
						n._choose(vstep)
					if vstep == "seat":
						n._seat = 1
						n._paint()
						await process_frame
						for t: Node in n.find_children("", "Button", true, false):
							if t.has_meta("hand") and float(t.get_meta("hand")) == float(vids[5]):
								(t as Control).mouse_entered.emit()
					if vstep == "sail":
						n._sail("deep")
						for f: int in int(OS.get_environment("VWAIT")):
							await process_frame
					if vstep in ["haul", "lost", "past"]:
						await n._hear(float(Voyages.out(vdb)["id"]))
						if vstep == "lost":
							n._haul["notices"] = { Crew.notice_defs().keys()[0]: 1.0 }
							n._paint()
						if vstep == "past":
							n._haul = {}
							n._tab = "past"
							n._paint()
			for f: int in 20:
				await process_frame
		"trawls":
			var tdb: CaptainStore = sea.session.store
			p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[59])
			p["expedition_xp"] = 1.0e9
			var tc: Array = Crew.cards()
			var tids: Array = []
			for k: int in 5:
				var tid: float = tdb.next_id()
				tids.append(tid)
				(tdb.save["crew"] as Array).append({ "id": tid, "card_id": tc[k * 7]["id"], "rarity": 2.0, "power": 10.0, "dodge": 12.0 + k * 6.0, "fortune": 30.0 - k * 4.0, "effects": [], "pending_trait": null, "voyage_slot": null, "raid_slot": null, "xp": 4000.0 * k, "nickname": null, "recruited_at": "2026-10-01T00:00:00.000Z", "died_at": null })
			p["finn_quests_done"] = (Finn.chapter_quests("the_hand") + Finn.chapter_quests("the_deep")).map(func(q: Dictionary) -> String: return q["id"])
			tdb.save["trawls"] = []
			Trawls.deploy(tdb, sea.session.uid, "shallows", tids[0])
			Trawls.deploy(tdb, sea.session.uid, "deep", tids[1])
			(tdb.save["trawls"] as Array)[0]["ends_ms"] = 0.0
			hud._set_phase("idle")
			hud._dial.visible = false
			# TBOAT: the Boathouse's level, on the great hall's island; TRIPS: the
			# Homestead's Trips page ("home") or the one from anywhere ("sea").
			if OS.get_environment("TBOAT") != "":
				tdb.save["homestead"] = { "house": 3.0, "yards": { "boathouse": { "level": float(OS.get_environment("TBOAT")) } } }
				p["home_seen"] = true
				Trips.note_trawl(tdb, "open_waters", tids[2])
				for tr: Dictionary in tdb.save["trawls"]:
					if float(OS.get_environment("TBOAT")) >= 3.0:
						tr["again"] = true
			sea._recall_t = 99.0
			if OS.get_environment("TRIPS") == "home":
				sea._dock("home")
				var hr: HomesteadRoom = sea._room_layer.get_child(sea._room_layer.get_child_count() - 1)
				hr._tab = "trips"
				if OS.get_environment("HPICK") != "":
					hr._picks["trips"] = OS.get_environment("HPICK")
				hr._paint()
			elif OS.get_environment("TRIPS") == "sea":
				await process_frame
				hud.trips_pressed.emit()
			elif OS.get_environment("TRIPS") != "hud":
				sea._dock("trawl_fleet")
			for f: int in 10:
				await process_frame
			if OS.get_environment("TRAWL_PICK") != "":
				for n: Node in sea._room_layer.get_children():
					if n is TrawlHarbor:
						n._picking = "open_waters"
						n._paint()
			if OS.get_environment("TRAWL_WATER") != "":
				for n: Node in sea._room_layer.get_children():
					if n is TrawlHarbor:
						n._choose(OS.get_environment("TRAWL_WATER"))
			if OS.get_environment("TRAWL_HAUL") != "":
				for n: Node in sea._room_layer.get_children():
					if n is TrawlHarbor:
						n._collect("shallows")
			for f: int in 20:
				await process_frame
		"orders":
			var st0: Dictionary = Orders.state(sea.session.store, sea.session.uid)
			var o0: Dictionary = Js.obj(p["orders"])
			o0["p"] = [float(st0["orders"][0]["target"]), float(st0["orders"][1]["target"]) * 0.4, 0.0]
			o0["claimed"] = [false, false, false]
			p["orders"] = o0
			hud._set_phase("idle")
			hud._dial.visible = false
			hud.refresh()
			hud._open_loadout()
			for f: int in 30:
				await process_frame
			sea._locker._show_tab("orders")
			for f: int in 30:
				await process_frame
		"crates", "crateopen":
			p["crate_stash"] = { "gold": 2.0, "wooden": 3.0, "ancient": 1.0 }
			p["unlocked_hats"] = ["gray", "spotted"]
			p["unlocked_pets"] = ["parrot_red", "seal_brown", "crab_blue"]
			hud._open_loadout()
			for f: int in 30:
				await process_frame
			sea._locker._show_tab("crates")
			for f: int in 30:
				await process_frame
			if what == "crateopen":
				sea._locker._open_crate("gold")
				# CRATE_LOOT: hat for a rare find, bait for the longest name.
				if OS.get_environment("CRATE_LOOT") != "":
					for cs: Node in sea._boat.get_parent().get_children():
						if cs is CrateSurface:
							(cs as CrateSurface).loot = { "type": "bait", "quantity": 30.0, "baitType": "chum", "baitName": "Angler's Formula" } if OS.get_environment("CRATE_LOOT") == "bait" else { "type": "hat", "hatName": "Golden Bandana", "hatImageUrl": Locker.LockerLoadout.options(sea.session, "hat")[1][2] }
				await create_timer(float(OS.get_environment("CRATE_T")) if OS.get_environment("CRATE_T") != "" else 2.6).timeout
		"ending":
			# ENDING TOGETHER (Kong, 2026-10-11). ENDING: "win" / "loss" (a
			# crew's raid: the shared spoils sheet on the sea), "dive" /
			# "divelost" (a dive's, as a follower sees it), "follow" (the follow
			# card while the crew fight on), "derby" (the derby's finish) or
			# "derbylive" (its live standings, your row marked). ENDING_PRESS:
			# Continue pressed (the sheet waits on the others).
			var en: String = OS.get_environment("ENDING") if OS.get_environment("ENDING") != "" else "win"
			var ert: RaidTable = RaidTable.new()
			root.add_child(ert)
			var faces: Array = [{ "characterColor": str(Js.nz(p.get("character_color"), "default")), "hat": p.get("equipped_hat") }, { "characterColor": "blue", "hat": "golden" }, { "characterColor": "pink", "hat": null }]
			var loot: Array = Js.list(Battle.raid_def("corsairs_reckoning").get("loot"))
			var row_of: Callable = func(id: String) -> Dictionary:
				for lr: Dictionary in loot:
					if lr["id"] == id:
						return RaidTable.spoils_item(lr)
				return {}
			var esp: Dictionary = {}
			match en:
				"win":
					esp = { "kind": "raid", "raid": "Barnacle Pete's Raid", "tier": "coop", "of": 5.0, "result": "won", "at": 5.0, "order": ["anna", "ben", "cal"], "seats": {
						"anna": { "name": "Anna", "face": faces[0], "coin": 2140.0, "xp": 1860.0, "items": [row_of.call("corsair_cannon")], "seal": { "tier": "coop", "first": true }, "out": "", "outAt": 0.0 },
						"ben": { "name": "Ben_the_Bold", "face": faces[1], "coin": 1975.0, "xp": 1860.0, "items": [row_of.call("corsair_prime_cannon"), row_of.call("finndicate_hull")], "seal": { "tier": "coop", "first": false }, "out": "", "outAt": 0.0 },
						"cal": { "name": "Cal", "face": faces[2], "coin": 420.0, "xp": 740.0, "items": [], "seal": {}, "out": "fled", "outAt": 2.0 } } }
				"loss":
					esp = { "kind": "raid", "raid": "Barnacle Pete's Raid", "tier": "coop", "of": 5.0, "result": "lost", "at": 3.0, "order": ["anna", "ben", "cal"], "seats": {
						"anna": { "name": "Anna", "face": faces[0], "coin": 640.0, "xp": 980.0, "items": [], "seal": {}, "out": "sank", "outAt": 3.0 },
						"ben": { "name": "Ben_the_Bold", "face": faces[1], "coin": 640.0, "xp": 980.0, "items": [], "seal": {}, "out": "sank", "outAt": 3.0 },
						"cal": { "name": "Cal", "face": faces[2], "coin": 310.0, "xp": 420.0, "items": [], "seal": {}, "out": "away", "outAt": 2.0 } } }
				"dive", "divelost":
					var lost: bool = en == "divelost"
					var hc: Dictionary = RaidTable.spoils_row("davys_hand_cannon", "Davy's Hand Cannon", "", null)
					var gh: Dictionary = RaidTable.spoils_row("galaxy_hull", "Galaxy Hull", "", null, "galaxy_hull")
					esp = { "kind": "dive", "variant": "davy", "result": "lost" if lost else "banked", "at": 14.0, "pot": 9240.0, "order": ["anna", "ben", "cal"], "seats": {
						"anna": { "name": "Anna", "face": faces[0], "coin": 0.0 if lost else 10164.0, "xp": 0.0 if lost else 3200.0, "fathoms": 46.0, "items": [] if lost else [hc], "depth": 14.0, "record": not lost, "out": "sank" if lost else "", "towed": 0.0 },
						"ben": { "name": "Ben_the_Bold", "face": faces[1], "coin": 0.0 if lost else 10164.0, "xp": 0.0 if lost else 3200.0, "fathoms": 46.0, "items": [] if lost else [gh, { "id": "voucher_captain", "name": "Captain's skin voucher", "rarity": "legendary", "image": "" }], "depth": 14.0, "record": false, "out": "sank" if lost else "towed", "towed": 2.0 },
						"cal": { "name": "Cal", "face": faces[2], "coin": 0.0 if lost else 10164.0, "xp": 0.0 if lost else 3200.0, "fathoms": 46.0, "items": [], "depth": 14.0, "record": false, "out": "sank" if lost else "", "towed": 0.0 } } }
			if not esp.is_empty():
				var est: Dictionary = { "phase": "done", "seq": 9, "rid": "shot-1", "result": esp["result"], "spoils": esp, "seen": {} }
				ert._state(est)
				var sh: Control = (load("res://game/crew_spoils.gd") as GDScript).new()
				sh.set("sea", sea)
				sh.set("table", ert)
				sh.set("op", "gauntletTable" if esp["kind"] == "dive" else "raidTable")
				sh.set("my_key", "anna")
				sh.set("st", est)
				sea._hud_layer.add_child(sh)
				if OS.get_environment("ENDING_PRESS") != "":
					for f: int in 30:
						await process_frame
					sh.set("sea", null)
					sh.call("_press")
			elif en == "follow":
				var s0f: Dictionary = Battle.seat_for(sea.session.store, sea.session.uid, "Anna")
				s0f["key"] = "anna"
				var fseats: Array = [s0f]
				for nm: Array in [["ben", "Ben_the_Bold"], ["cal", "Cal"]]:
					var cpf: Dictionary = s0f.duplicate(true)
					cpf["key"] = nm[0]
					cpf["name"] = nm[1]
					fseats.append(cpf)
				var fb: Dictionary = Battle.begin("corsairs_reckoning", fseats, "coop")
				fb["seats"][0]["fled"] = true
				fb["fight"] = 1.0
				var ce: Control = (load("res://game/crew_ending.gd") as GDScript).new()
				ce.set("sea", sea)
				ce.set("my_key", "anna")
				ce.set("tables", [[ert, "raidTable"]])
				sea._hud_layer.add_child(ce)
				await process_frame
				ert._state({ "phase": "plan", "seq": 4, "rid": "shot-2", "raidId": "corsairs_reckoning", "b": fb, "gone": { "anna": true }, "result": "",
					"members": [{ "key": "anna", "name": "Anna" }, { "key": "ben", "name": "Ben_the_Bold" }, { "key": "cal", "name": "Cal" }] })
			else:
				var cfx: CrewFishing = CrewFishing.new()
				root.add_child(cfx)
				for mk: Array in [["ben", "Ben_the_Bold", Vector2(520, -120)], ["cal", "Cal", Vector2(-560, 160)]]:
					var dm: Shipmate = sea._mate(str(mk[0]))
					dm.set_mate_name(str(mk[1]))
					dm.set_look(Skipper.look_of(p))
					var mp2: Vector2 = sea._boat.position + (mk[2] as Vector2)
					dm.state({ "x": mp2.x, "y": mp2.y, "facing": 1.0 })
				var cwv: CrewWatersView = CrewWatersView.new()
				cwv.sea = sea
				cwv.fishing = cfx
				cwv.my_key = "anna"
				sea._hud_layer.add_child(cwv)
				var drows: Array = [{ "key": "ben", "name": "Ben_the_Bold", "v": 61.0, "label": "Marlin, 61 in" }, { "key": "anna", "name": "Anna", "v": 44.0, "label": "Tuna, 44 in" }, { "key": "cal", "name": "Cal", "v": 22.0, "label": "Cod, 22 in" }]
				for f: int in 20:
					await process_frame
				cfx._derby_state({ "kind": "biggest", "title": "biggest fish", "by": "Ben_the_Bold", "rows": drows, "left": 0.0 if en == "derby" else 312.0, "final": en == "derby" })
				await create_timer(float(OS.get_environment("FX_S")) if OS.get_environment("FX_S") != "" else 0.9).timeout
		"golden":
			var g: GoldenChoice = GoldenChoice.new()
			g.session = sea.session
			g.golden = { "id": 1.0, "name": "Bluegill", "fishId": 1.0, "sizeIn": 8.0, "alreadyMounted": false }
			hud.add_child(g)
		"level":
			var lu: LevelUp = LevelUp.new()
			lu.claim = { "from": 4.0, "to": 6.0, "granted": [{ "level": 5.0, "reward": (Rules.data()["levelRewards"] as Dictionary)["5"] }, { "level": 6.0, "reward": (Rules.data()["levelRewards"] as Dictionary)["6"] }] }
			# LV_TO: one level, the one the film wants (its reward as the game grants it).
			if OS.get_environment("LV_TO") != "":
				var lt: int = int(OS.get_environment("LV_TO"))
				lu.claim = { "from": float(lt - 1), "to": float(lt), "granted": [{ "level": float(lt), "reward": (Rules.data()["levelRewards"] as Dictionary).get(str(lt), {}) }] }
			if OS.get_environment("LV_ONE") != "":
				lu.claim = { "from": 14.0, "to": 15.0, "granted": [{ "level": 15.0, "reward": (Rules.data()["levelRewards"] as Dictionary).get("15", {}) }] }
			hud._action.visible = false
			hud.add_child(lu)
			await create_timer(1.8).timeout
	if args.has("nosun") and main.get_child_count() > 0:
		var sx: Node = main.get_child(main.get_child_count() - 1)
		if sx is Sea:
			(sx as Sea)._sun.visible = false
	if args.has("noshore") and main.get_child_count() > 0:
		var sy: Node = main.get_child(main.get_child_count() - 1)
		if sy is Sea:
			(sy as Sea)._water.set_shader_parameter("u_shore_on", 0.0)
	# MOVIE_S (with --write-movie and --fixed-fps): from here the shot is
	# the clip; say where it starts (in movie frames) and run this long.
	if OS.get_environment("MOVIE_S") != "":
		print("MARK ", Engine.get_frames_drawn())
		TrailerShots.caption(self)
		_film_beats(sea)
		# HAUL_SHUT: the haul's page goes this many seconds in (a film's way out).
		var shut: float = float(OS.get_environment("HAUL_SHUT")) if OS.get_environment("HAUL_SHUT") != "" else 0.0
		if shut > 0.0:
			await create_timer(shut).timeout
			for hv: Node in root.find_children("*", "", true, false):
				if hv is GauntletOverlay:
					(hv as GauntletOverlay)._hide()
		await create_timer(float(OS.get_environment("MOVIE_S")) - shut).timeout
		print("END ", Engine.get_frames_drawn())
		quit()
		return
	var wait: int = 150 if what == "crate" else (160 if what in ["card", "finn", "rankup", "slain"] else 50)
	if what in ["rankup", "slain", "capstone"] and OS.get_environment("SHOT_F") != "":
		wait = int(OS.get_environment("SHOT_F"))
	for f: int in wait:
		await process_frame
	# LAYOUT=1: the screen as it stands checked for words that do not fit,
	# and for anything changing size while idle (tests/layout_audit.gd).
	if OS.get_environment("LAYOUT") != "":
		var la: GDScript = preload("res://tests/layout_audit.gd")
		var snap: Dictionary = la.snapshot(root)
		for f2: int in 90:
			await process_frame
		print("LAYOUT-RAN ", what)
		for line: String in la.audit(root, snap, what):
			print(line)
	# TIPS "words|words": the mouse on whatever says that on hover, and what comes up.
	for tw: String in OS.get_environment("TIPS").split("|", false):
		for tn: Node in root.find_children("*", "Control", true, false):
			var tc_: Control = tn
			if tc_.is_visible_in_tree() and tc_.tooltip_text.contains(tw):
				for k: int in 2:
					var te: InputEventMouseMotion = InputEventMouseMotion.new()
					te.position = root.get_final_transform() * (tc_.get_global_rect().get_center() + Vector2(k, 0))
					te.global_position = te.position
					te.relative = Vector2(1, 0)
					root.push_input(te)
					await process_frame
				var over: Control = root.gui_get_hovered_control()
				while over != null and over.tooltip_text == "" and over.get_parent() is Control and over.mouse_filter == Control.MOUSE_FILTER_PASS:
					over = over.get_parent()
				print("  TIP %s: %s" % [tw, "ok" if over != null and over.tooltip_text.contains(tw) else "MISSED (%s at %s, over %s)" % [tc_, tc_.get_global_rect(), over.get_parent().get_path() if over != null else ""]])
				break
	var img: Image = root.get_texture().get_image()
	img.save_png(out)
	print("  saved ", out)
	quit()


## Set the clock inside a front of this kind over (0, 2600): at u of its
## stay there (0.5 the middle), or (u < 0) just after its edge arrives.
func _to_front(sea: Sea, kind: String, u: float) -> void:
	var k0: int = int(floor(Clock.now_ms() / Weather.SLOT_MS))
	for k: int in 400:
		var fr: Dictionary = Weather.front(k0 + k)
		if not fr.is_empty() and fr["kind"] == kind:
			var spot: Vector2 = Vector2(0, 2600)
			var pass_t: Vector2 = Weather.passage(fr, spot)
			var tk: float = lerpf(pass_t.x, pass_t.y, u) if u >= 0.0 else pass_t.x + 2000.0
			Clock.install(func() -> float: return tk)
			sea._boat.position = spot
			return


## A film's beats after its MARK (tests and films only): DRAFT_SEQ plays the
## party's draft pick by pick; BOON_FX plays a fight's boons and bonds firing;
## READY_FLIP has the last captain at the ready check say Ready.
func _film_beats(sea: Sea) -> void:
	if OS.get_environment("DRAFT_SEQ") != "":
		var gt: GauntletTable = sea._solo_dive
		for k: int in 3:
			await create_timer(1.25).timeout
			var d: Dictionary = Js.obj(gt._r.get("draft"))
			if d.is_empty():
				break
			var order: Array = Js.list(d.get("order"))
			var who: String = str(order[int(Js.num(d.get("turn")))]) if int(Js.num(d.get("turn"))) < order.size() else ""
			var stamps: Dictionary = Js.obj(d.get("stamps"))
			var cards: Array = Js.list(d.get("cards"))
			var pick: int = -1
			for i: int in cards.size():
				if not stamps.has(str(i)) and str(cards[i].get("card", "")) != "crew":
					if pick == -1 or (who == "me" and str(cards[i].get("rarity", "")) == "legendary"):
						pick = i
			if who != "" and pick >= 0:
				gt.handle(who, sea.session, ["pick", { "card": float(pick) }])
				Sound.seal(true)
	# BOON_AUTO: the fight plays itself out (the stage's own autoplay).
	if OS.get_environment("BOON_AUTO") != "":
		for n: Node in sea._hud_layer.get_children():
			if n is BattleStage:
				(n as BattleStage).autoplay = true
				if not (n as BattleStage)._busy:
					(n as BattleStage)._await_plan()
	if OS.get_environment("BOON_FX") != "":
		var bs: BattleStage = null
		for n: Node in sea._hud_layer.get_children():
			if n is BattleStage:
				bs = n
		if bs != null:
			await create_timer(0.4).timeout
			bs._busy = true
			bs._clear_deck()
			for ev: Dictionary in [
				{ "t": "bond", "seat": 0, "to": 0, "text": "Echo  +1 ball" },
				{ "t": "streak", "seat": 0, "n": 3.0, "pct": 9.0 },
				{ "t": "reaction", "id": "powder_keg", "name": "Powder Keg", "seat": 0, "foe": 0, "others": [], "enemyHp": 5.0, "dmg": 24.0, "new": [] },
				{ "t": "comboNote", "foe": 0, "text": "War Drums  +1 ball" },
				{ "t": "execute", "seat": 0, "kind": "deathMark" },
			]:
				await bs._one(ev)
	# FINN_TURNIN: the job handed over to Finn and his seal pressed.
	if OS.get_environment("FINN_TURNIN") != "":
		await create_timer(1.0).timeout
		for c: Node in sea._hud_layer.get_children():
			if c is FinnScene:
				(c as FinnScene)._turn_in()
	if OS.get_environment("READY_FLIP") != "":
		await create_timer(1.3).timeout
		for n: Node in root.get_children():
			if n is RaidTable:
				var rt: RaidTable = n
				var st: Dictionary = rt.state.duplicate(true)
				for m: Dictionary in st.get("members", []):
					m["ready"] = true
				st["seq"] = int(Js.num(st.get("seq"))) + 1
				rt._state(st)
				Sound.bell()


## The Locker as a photo asks for it.
func _locker_to(sea: Sea) -> void:
	for f: int in 10:
		await process_frame
	var lk: Locker = sea._locker
	if OS.get_environment("LOCK_SLOT") != "":
		lk.slot = OS.get_environment("LOCK_SLOT")
	if OS.get_environment("LOCK_PICK") != "":
		lk._picks[OS.get_environment("LOCK_TAB")] = OS.get_environment("LOCK_PICK")
	lk._show_tab(OS.get_environment("LOCK_TAB") if OS.get_environment("LOCK_TAB") != "" else "loadout")
	if OS.get_environment("LOCK_TRY") != "":
		Locker.LockerLoadout.try_on(lk, Locker.LockerLoadout.options(sea.session, lk.slot)[int(OS.get_environment("LOCK_TRY"))])
	for f: int in 70:
		await process_frame


## A Charter's screens before and after the sea. HARB: host, crew, cast, look,
## hail, rejoin, closed, lost, handed or ending.
func _harbor(out: String) -> void:
	Charter.dir_override = "user://shot_harbor/charters"
	var kind: String = OS.get_environment("HARB")
	const CC = preload("res://game/charter_cards.gd")
	const CS = preload("res://game/charter_start.gd")
	var looks: Array = [{ "color": "default" }, { "color": "blue", "hat": "golden" }, { "color": "ruby" }, { "color": "pink" }]
	# HARB_BOATS: four boats by id, to see each at the water.
	var hulls: PackedStringArray = OS.get_environment("HARB_BOATS").split(",", false)
	for i: int in mini(4, hulls.size()):
		looks[i]["boat"] = hulls[i]
	var c: Control
	if kind in ["ask", "vote", "menu"]:
		Main.straight_to_sea = true
		var mn: Node = (load("res://main.tscn") as PackedScene).instantiate()
		root.add_child(mn)
		await create_timer(1.5).timeout
		var sea: Sea = mn.get_child(mn.get_child_count() - 1) as Sea
		if kind == "menu":
			var line: CrewNet = CrewNet.new()
			root.add_child(line)
			line.hosting = true
			line.port = 24651
			line.charter = Charter.found("The Salt Ledger", false, "a", "Anna")
			var pm: PauseMenu = PauseMenu.new()
			pm.session = sea.session
			pm.captains_label = "Close the Charter"
			pm.friends = line
			var over: CanvasLayer = CanvasLayer.new()
			over.layer = 90
			root.add_child(over)
			over.add_child(pm)
		else:
			var card: Control = CC.Asking.new()
			card.set("head", "Cal asks to join" if kind == "ask" else "Ben_the_Bold asks the crew")
			card.set("words", "They start as a new captain, share the crew's purse and Crew Hall, and keep their berth for good." if kind == "ask" else "Prestige the Shallows for the whole crew?")
			card.set("note", "Only say yes to somebody you know." if kind == "ask" else "It goes ahead only if everyone aboard agrees.")
			card.set("yes_word", "Welcome aboard" if kind == "ask" else "Agree")
			card.set("look", {} if kind == "ask" else looks[1])
			sea._hold(card, sea._room_layer)
		await create_timer(1.5).timeout
		root.get_texture().get_image().save_png(out)
		quit()
		return
	if kind == "asking":
		var hail: Control = CC.Hailing.new()
		root.add_child(hail)
		await process_frame
		hail.call("wait_for", "The Salt Ledger", "Anna")
		await create_timer(1.5).timeout
		root.get_texture().get_image().save_png(out)
		quit()
		return
	if kind == "endsea":
		Main.straight_to_sea = true
		var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
		root.add_child(main)
		await create_timer(1.0).timeout
		CC.sink_on_sea(main.get_child(main.get_child_count() - 1), { "name": "The Salt Ledger", "days": 3, "crew": [{ "name": "Anna", "look": looks[0], "level": 12, "raids": 1 }, { "name": "Ben", "look": looks[1], "level": 9 }], "log": [{ "by": "Ben", "what": "Sunk by Captain Krust", "left": 0 }] }, func() -> void: pass)
		await create_timer(5.5).timeout
		root.get_texture().get_image().save_png(out)
		quit()
		return
	Charter.remember("shot-ch", { "name": "The Salt Ledger", "founder": "Anna", "captain": "Ben", "look": looks[1], "addr": "192.168.1.39" })
	match kind:
		"look":
			c = CS.LookCard.new()
			for o: Array in [["charter_name", "The Salt Ledger"], ["founder", "Anna"], ["captain", "Ben"], ["_color", "blue"]]:
				c.set(o[0], o[1])
		"hail", "rejoin":
			c = CC.Hailing.new()
			c.set("address", "192.168.1.39:24651")
			if kind == "rejoin":
				for o: Array in [["charter_name", "The Salt Ledger"], ["founder", "Anna"], ["captain", "Ben"]]:
					c.set(o[0], o[1])
		"closed", "lost", "handed":
			c = CC.Parted.new()
			c.set("info", { "id": "shot-ch", "kind": kind, "charter": "The Salt Ledger", "founder": "Anna", "to": "Cal" })
			c.set("can_rejoin", kind != "handed")
		"ending":
			c = CC.Ending.new()
			c.set("standalone", true)
			var crew: Array = []
			for o: Array in [["Anna", 41, "Bluefin Tuna", 96.0, 12, 5], ["Ben_the_Bold", 38, "Swordfish", 121.0, 0, 4], ["Cal", 22, "Mahi-Mahi", 40.0, 7, 1], ["Dot", 9, "", 0.0, 0, 0]]:
				crew.append({ "name": o[0], "look": looks[crew.size()], "level": o[1], "big": o[2], "big_len": o[3], "deepest": o[4], "raids": o[5] })
			c.set("summary", { "name": "The Salt Ledger", "days": 12, "crew": crew, "log": [{ "by": "Cal", "what": "Sunk by Captain Krust", "left": 4 }, { "by": "Anna", "what": "Lost in Davy's gauntlet at depth 12", "left": 3 }, { "by": "Dot", "what": "Sunk by Gill Bates", "left": 2 }, { "by": "Cal", "what": "Sunk by Gill Bates", "left": 1 }, { "by": "Ben_the_Bold", "what": "Sunk by the Don", "left": 0 }] })
		_:
			var net: CrewNet = CrewNet.new()
			root.add_child(net)
			var lobby: HarbourLobby = HarbourLobby.new()
			lobby.net = net
			lobby.info = { "name": "The Salt Ledger", "hardcore": kind != "crew" }
			net.last_roster = [
				{ "key": "a", "name": "Anna", "aboard": true, "founder": true, "ready": true, "look": looks[0] },
				{ "key": "b", "name": "Ben_the_Bold", "aboard": true, "ready": true, "look": looks[1] },
				{ "key": "c", "name": "Cal", "aboard": kind != "host", "ready": false, "look": looks[2] }]
			net.key = "c" if kind == "crew" else "a"
			net.port = 24651
			net.hosting = kind != "crew"
			root.add_child(lobby)
			await process_frame
			lobby._shown_once = true
			lobby._show(net.last_roster)
			if kind == "cast":
				lobby._on_casting()
			c = lobby
	if c.get_parent() == null:
		root.add_child(c)
	var until: int = Time.get_ticks_msec() + 2300
	while Time.get_ticks_msec() < until:
		await process_frame
	root.get_texture().get_image().save_png(out)
	print("  saved ", out)
	quit()


## A Charter of three raising the Homestead, `part` of every good brought.
func _home_crew(sea: Sea, p: Dictionary, part: float) -> void:
	var db: CaptainStore = sea.session.store
	var me_: String = sea.session.captain_name()
	db.save["discoveries"] = ["shallows-0", "shallows-1"]
	p["timber"] = 14.0
	p["iron"] = 6.0
	p["wants"] = ["item:war_drum"]
	db.save["charter"] = { "me": "a", "name": "The Salt Ledger", "crew": [me_, "Ben_the_Bold", "Cal"], "cleared": ["corsairs_reckoning", "captain_krust"],
		"members": [{ "key": "a", "name": me_, "look": Skipper.look_of(p) }, { "key": "b", "name": "Ben_the_Bold", "look": { "color": "blue", "hat": "golden", "boat": "golden" }, "wants": ["item:corsair_cannon", "item:captains_carapace"] }, { "key": "c", "name": "Cal", "look": { "color": "ruby", "hat": "builder" } }] }
	var w: Dictionary = { "house": float(Homestead.tier(Homestead.of(db)) + 1), "size": 3.0, "got": {}, "by": { "a": {}, "b": {} } }
	for g: String in Js.obj(HomeWorks.plan(db).get("goods")):
		var n: float = floor(HomeWorks.need(db, g) * part)
		if g.begins_with("hand:"):
			w["hands"] = [{ "good": g, "key": "a", "crew": 1.0, "card": Crew.live(db)[0]["card_id"] if not Crew.live(db).is_empty() else 1.0, "name": "Bilge", "from": Clock.now_ms() - 3600000.0, "until": Clock.now_ms() + 4980000.0 }]
			continue
		w["got"][g] = n
		w["by"]["a"][g] = floor(n * 0.6)
		w["by"]["b"][g] = n - floor(n * 0.6)
	if part > 0.0:
		db.save["homestead"]["works"] = w
