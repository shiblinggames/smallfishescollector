extends SceneTree
## A SMOKE RUN OF DOCKING (Godot port): the real game on a fresh captain in a
## scratch folder. It opens at HOME, inside the Mainland's berth, so the dock
## prompt must be up; E goes ashore; the Market sells a stack, part of a
## stack through the trade sheet and then the whole hold (asked twice), with
## Advanced on and off; the Tackle Shop opens every section and buys bait, a
## rod (equipped), sells one back (asked twice), buys a reel and a hook; then
## the boat sails to the Shallows' buyer, hails them and sells the hold. It
## checks the screens never break and the purse and hold move as they should;
## the rules themselves are held by tests/parity.gd.
##
##   godot --headless --path godot/game -s tests/smoke_docking.gd

const SeaPortal: GDScript = preload("res://game/sea_portal.gd")
var bad: int = 0


## No berth or isle here, nor close by all round: she eases in to a stranger,
## and one just clear of an isle was within reach of it by then (2026-12-31).
func _open_water(at: Vector2) -> bool:
	for i: int in 9:
		var p: Vector2 = at + (Vector2.ZERO if i == 8 else Vector2.from_angle(TAU * i / 8.0) * 400.0)
		if not Chart.berth_at(p).is_empty() or not Explore.isle_near(p.x, p.y).is_empty():
			return false
	return true


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://smoke_captains"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	var hud: FishingHud = sea._hud
	var s: Session = sea.session
	var p: Dictionary = s.profile()
	p["doubloons"] = 60000.0
	p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[29])
	s.save["hold"] = { "1": 6.0, "2": 4.0, "7": 3.0, "12": 2.0 }
	for id: int in [1, 2, 7, 12, 20]:
		s.save["collection"][str(id)] = { "catch_count": 1.0, "is_golden": null }
	hud.refresh()
	for f: int in 5:
		await process_frame

	# The berth and the prompt.
	check(Chart.in_berth(sea._boat.position), "a fresh captain opens inside the berth")
	check(hud._reach_btn.visible and hud._reach_text == "Go ashore at The Mainland", "the dock prompt is up (%s)" % hud._reach_text)
	for f: int in 30:
		await process_frame
	check((sea._berths["mainland"] as Berth).lit > 0.5, "the berth lights up")

	# Ashore, then the Market.
	hud._press_reach()
	# (She drifts in to the shore first.)
	for f: int in 240:
		await process_frame
		if _find(sea, Ashore) != null:
			break
	var ashore: Ashore = _find(sea, Ashore)
	check(ashore != null, "going ashore opens the picker")
	check(hud.busy(), "the HUD holds still while ashore")
	ashore.chose.emit("market")
	ashore.close()
	await process_frame
	var market: MarketRoom = _find(sea, MarketRoom)
	check(market != null, "the Market opens")
	var purse: float = Js.num(p.get("doubloons"))
	await market._sell(1.0, 6.0)
	await process_frame
	check(Js.num(p.get("doubloons")) > purse, "selling a stack pays")
	check(s.store.hold_qty(s.uid, 1.0) == null or float(s.store.hold_qty(s.uid, 1.0)) == 0.0, "the stack is gone")
	market._advanced = true
	market.rebuild()
	await process_frame
	market._mode = "movement"
	market._sort = "change"
	market.rebuild()
	await process_frame
	var e: Dictionary = {}
	for x: Dictionary in market._entries():
		if x["id"] == 2.0:
			e = x
	market._pick = float(e["id"])
	market.rebuild()
	market._qty = 2.0
	market.rebuild()
	await process_frame
	check(market._pick == 2.0 and market._qty == 2.0, "part of a stack can be picked")
	await market._sell_picked(e, 2.0)
	await process_frame
	check(float(s.store.hold_qty(s.uid, 2.0)) == 2.0, "part of a stack sells")
	await market._sell_all()
	await process_frame
	check(s.store.hold_count(s.uid) == 0.0, "Sell all empties the hold")
	market.rebuild()
	await process_frame
	market._back()
	await process_frame
	check(not hud.busy(), "leaving the Market frees the HUD")

	# The Tackle Shop.
	sea._enter_room("tackle")
	await process_frame
	var shop: TackleRoom = _find(sea, TackleRoom)
	check(shop != null, "the Tackle Shop opens")
	for sec: String in ["bait", "hook", "reel", "line", "hat", "special", "rod"]:
		shop._open(sec)
		await process_frame
		check(shop.section == sec, "the %s section opens" % sec)
	shop._open("bait")
	var worms: float = Js.num((s.save["bait"] as Dictionary).get("worm"))
	await shop._do("b", "buyBait", ["worm", 25.0])
	check(Js.num((s.save["bait"] as Dictionary).get("worm")) == worms + 25.0, "bait is bought")
	shop._open("rod")
	var shelf: Array = shop._shop_rods().map(func(r: Dictionary) -> float: return float(r["tier"]))
	check(shelf.size() == (Rules.data()["rods"] as Array).size() - 1, "every rod is on the shelf (and the Completionist after them)")
	for far: float in [15.0, 18.0, 19.0, 20.0]:
		shop._picks["rod"] = far
		shop.rebuild()
		var said: String = " ".join(shop.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
		check(said.contains("Not sold here") and said.contains(TackleRoom._whereabouts(Rules.rod(far))), "rod %d says it is not sold here, and where to look" % int(far))
		check(not shop.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text.begins_with("Buy")), "and has no button to buy it")
	check(not LevelUp.gains(70, 80).any(func(u: Array) -> bool: return str(u[1]).contains("Rod")), "no level promises a rod the shop does not sell")
	shop._picks.erase("rod")
	await shop._do("r", "purchaseRod", [1.0], ["equipTackleRod", [1.0]])
	check(Js.num(p.get("rod_tier")) == 1.0, "a bought rod is in hand (%s)" % shop._error)
	shop._sell_confirm = 1.0
	await shop._do("r", "sellRod", [1.0])
	check(not Js.includes(s.store.held_rod_tiers(s.uid), 1.0), "a rod sells back (%s)" % shop._error)
	shop._open("reel")
	var reel: float = Js.num(p.get("reel_tier"))
	await shop._do("tier", "buyReel", [])
	check(Js.num(p.get("reel_tier")) == reel + 1.0, "the next reel is bought (%s)" % shop._error)
	shop._open("hook")
	await shop._do("tier", "buyHook", [])
	shop._comp_pick = []
	shop._forging = true
	shop.rebuild()
	await process_frame
	shop._back()
	await process_frame
	check(not shop._forging and not shop.is_queued_for_deletion(), "back from the forge returns to the shelf")
	shop.rebuild()
	await process_frame
	shop._back()
	await process_frame
	check(not hud.busy(), "leaving the shop frees the HUD")

	# The Shipyard: a refit, the hold, and the boat's fit follows.
	sea._enter_room("shipyard")
	await process_frame
	var yard: ShipyardRoom = _find(sea, ShipyardRoom)
	check(yard != null, "the Shipyard opens")
	var hull_was: float = sea._boat.hull
	await yard._fit_out(ShipyardRoom.LADDERS[0])
	check(Js.num(p.get("hull_speed_tier")) == 1.0, "a hull refit is fitted (%s)" % yard._error)
	await yard._fit_out(ShipyardRoom.LADDERS[3])
	check(Js.num(p.get("fish_hold_tier")) == 1.0, "the hold is upgraded (%s)" % yard._error)
	yard._tab = "rig"
	yard._paint()
	await process_frame
	yard.close()
	await process_frame
	check(sea._boat.hull > hull_was, "the boat sails on her new hull")

	# The Shallows' buyer.
	var buyer: Buyer = sea._buyers[0]
	sea._boat.position = buyer.position + Vector2(0, 120)
	s.save["hold"] = { "3": 5.0, "4": 2.0 }
	await process_frame
	await process_frame
	check(hud._reach_text.begins_with("Hail "), "a buyer in range can be hailed (%s)" % hud._reach_text)
	hud._press_reach()
	# (She eases in to them first: SeaFolk.meet.)
	for w: int in 200:
		if hud.busy():
			break
		await process_frame
	await process_frame
	var panel: BuyerPanel = _find(sea, BuyerPanel)
	check(panel != null, "hailing opens the buyer's panel")
	purse = Js.num(p.get("doubloons"))
	await panel._do_sell()
	check(Js.num(p.get("doubloons")) > purse and s.store.hold_count(s.uid) == 0.0, "the buyer takes the hold")
	panel.close()
	await process_frame
	await process_frame
	# (The view settles on her again first.)
	for w2: int in 200:
		if hud._reach_text.begins_with("Speak to"):
			break
		await process_frame
	check(hud._reach_text.begins_with("Speak to "), "after dealing it is Speak to (%s)" % hud._reach_text)

	# Exploring: an isle, a dig, a bottle.
	var isle: Dictionary = (Rules.data()["isles"] as Array)[0]
	sea._boat.position = Vector2(float(isle["x"]), float(isle["y"]) + float(isle["r"]) + 120.0)
	var purse0: float = Js.num(p.get("doubloons"))
	await sea._land(isle)
	check(Js.includes(s.save["discoveries"], isle["id"]) and Js.num(p.get("doubloons")) > purse0, "landing on an isle pays and is remembered")
	for c: Node in sea._room_layer.get_children():
		c.queue_free()
	await process_frame
	var site: Dictionary = (Rules.data()["digSites"] as Array)[0]
	sea._boat.position = Vector2(float(site["x"]), float(site["y"]))
	if Clues.on():
		# A site is dug only as a hunt's last step (port rules): a hunt on it.
		var hunt: Dictionary = Clues.make_hunt("easy", 31, sea.session.save)
		hunt["steps"] = [{ "kind": "dig", "site": site["id"], "x": float(site["x"]), "y": float(site["y"]), "text": "X marks it." }]
		p["clue_hunts"] = { "easy": hunt }
		var before: float = Js.num(p.get("clues_done"))
		await sea._clue_search("easy")
		check(Js.num(p.get("clues_done")) == before + 1.0, "a hunt's dig is dug and its casket opened")
	else:
		await sea._dig(site)
		check(sea._dug(site["id"]), "a dig is dug")
	for c: Node in sea._room_layer.get_children():
		c.queue_free()
	await process_frame
	var bottles: Array = Explore.bottles_around(0, 3000, 6000, Clock.now_ms())
	if not bottles.is_empty():
		var at: Dictionary = Explore.bottle_pos(bottles[0], Clock.now_ms() / 1000.0)
		sea._boat.position = Vector2(float(at["x"]), float(at["y"]))
		await sea._bottle(bottles[0])
		check(sea._taken.has(bottles[0]["key"]), "a bottle is fished out")
	check(Explore.fog_progress(Explore.fog_decode(p.get("sea_explored"))) > 0.0, "the fog is lifting where the boat has been")

	# A regular: hailed, spoken to (the day's word, then asked what they are
	# after), and the panel closed.
	for c: Node in sea._room_layer.get_children():
		c.queue_free()
	var meg: Wanderer = sea._regulars["folk:meg"]
	# A drifting bottle beside her would take the prompt: count them fished.
	for b: Dictionary in Explore.bottles_around(meg.position.x, meg.position.y, 3000.0, Clock.now_ms()):
		sea._taken[b["key"]] = true
	sea._boat.position = meg.position + Vector2(0, 100)
	await process_frame
	await process_frame
	check(hud._reach_text == "Hail %s" % meg.info["name"], "a regular in range can be hailed (%s)" % hud._reach_text)
	hud._press_reach()
	# (She eases in to them first: SeaFolk.meet.)
	for w: int in 200:
		if hud.busy():
			break
		await process_frame
	for f: int in 4:
		await process_frame
	var tp: TraderPanel = _find(sea, TraderPanel)
	check(tp != null, "hailing a regular opens the trader panel")
	await tp._open_scene()
	await process_frame
	var scene: FolkScene = _find(tp, FolkScene)
	check(scene != null, "Speak to opens the conversation")
	scene._line.finish()
	await scene._chat()
	check(scene.rap.get("chattedToday", false) and Js.num(scene.rap.get("points")) == 1.0, "the day's word moves the rapport")
	scene._line.finish()
	await scene._ask()
	check(scene.rap.get("want") != null, "asking names a fish (%s)" % str(scene.rap.get("want")))
	scene.close()
	tp.close()
	await process_frame

	# Strangers: a bundle of bait bought under the shop, and a salter taking
	# the hold.
	var now: float = Clock.now_ms()
	var day: int = Traders.sea_day(now)
	for deal: String in ["bait", "buy"]:
		var t: Dictionary = {}
		for x: Dictionary in Traders.around(0, 6000, 14000, day, now):
			# One drifting clear of every berth and isle: near one, its landing
			# rightly comes first (today's sea once put a salter at Wreckwood).
			var xa: Dictionary = Folk.drift_pos(float(x["x"]), float(x["y"]), float(x["driftR"]), float(x["driftRate"]), float(x["driftPhase"]), now / 1000.0)
			if x["deal"] == deal and _open_water(Vector2(float(xa["x"]), float(xa["y"]) + 80.0)):
				t = x
				break
		if t.is_empty():
			print("  (no %s out today to try)" % deal)
			continue
		var at: Dictionary = Folk.drift_pos(float(t["x"]), float(t["y"]), float(t["driftR"]), float(t["driftRate"]), float(t["driftPhase"]), Clock.now_ms() / 1000.0)
		sea._boat.position = Vector2(float(at["x"]), float(at["y"]) + 80.0)
		s.save["hold"] = { "3": 5.0, "4": 2.0 }
		await process_frame
		await process_frame
		check(sea._strangers.has(t["key"]), "the %s is on the water near the boat" % t["kind"])
		check(hud._reach_text == "Hail %s" % t["name"], "a stranger in range can be hailed (%s)" % hud._reach_text)
		hud._press_reach()
		# (She eases in to them first: SeaFolk.meet.)
		for w: int in 200:
			if hud.busy():
				break
			await process_frame
		await process_frame
		tp = _find(sea, TraderPanel)
		check(tp != null, "hailing a stranger opens the trader panel")
		var bait0: float = Js.num((s.save["bait"] as Dictionary).get(t.get("baitType", "")))
		await tp._strike()
		if deal == "bait":
			check(Js.num((s.save["bait"] as Dictionary).get(t["baitType"])) == bait0 + float(t["qty"]), "the bait is aboard (%s)" % tp._note.text)
		else:
			check(s.store.hold_count(s.uid) == 0.0, "the salter takes the hold (%s)" % tp._note.text)
		check(sea._dealt_keys.has(t["key"]) and (sea._strangers[t["key"]] as Wanderer).done, "the deal is counted and the plate greys")
		tp.close()
		await process_frame
		await process_frame
		# (The view settles on her again first.)
		for w2: int in 200:
			if hud._reach_text.begins_with("Speak to"):
				break
			await process_frame
		check(hud._reach_text == "Speak to %s" % t["name"], "after a deal it is Speak to (%s)" % hud._reach_text)

	# The portal: stepped into, a rung built, sailed through; then the recall
	# home, and refused the second time.
	p["doubloons"] = 60000.0
	s.save["discoveries"] = ["shallows-0", "open_waters-0"]
	# Open Waters needs Chapter I behind you (Finn.water_lock).
	p["finn_quests_done"] = Finn.chapter_quests(str(Finn.chapters()[0]["id"])).map(func(q: Dictionary) -> Variant: return q["id"])
	sea._boat.position = Vector2(float(Portal.AT["x"]), float(Portal.AT["y"]))
	sea._recall_t = 99.0
	for f: int in 3:
		await process_frame
	check(hud._reach_text == "Step through the portal", "the portal offers itself (%s)" % hud._reach_text)
	check(sea._portal.live, "a stone wakes the portal")
	hud._press_reach()
	await process_frame
	var ps: PortalSheet = _find(sea, PortalSheet)
	check(ps != null, "stepping through opens Where to?")
	check(ps.reached(1) and not ps.reached(2) and ps.wants(Portal.tier_def(2)) == "Opens with the cottage", "Open Waters waits for the cottage (%s)" % ps.wants(Portal.tier_def(2)))
	check(ps.wants(Portal.tier_def(5)) == "Opens with the Estate", "the Ancient Deep for the Estate (%s)" % ps.wants(Portal.tier_def(5)))
	s.save["homestead"] = { "house": 2.0 }
	ps._paint()
	check(ps.reached(2) and Js.num(p.get("doubloons")) == 60000.0, "the house opens it, and nothing is paid")
	ps._go(Portal.tier_def(2))
	while sea._warping:
		await process_frame
	check(sea._boat.visible and not sea._boat.hold_still and sea._boat.scale == Vector2.ONE and sea._boat.modulate == Color.WHITE, "she comes out whole, with her helm")
	check(sea.punch == 0.0 and get_nodes_in_group("wells").size() >= 1, "the view is let go")
	# (Open Waters' arrival sits in the ring current, which carries her a little.)
	check(sea._boat.position.distance_to(Vector2(0, 5350)) < 300.0 and not sea._warping, "the portal sails her to Open Waters (%s)" % str(sea._boat.position))
	await sea._press_recall()
	while sea._warping:
		await process_frame
	check(sea._boat.position.distance_to(Vector2(float(Portal.HOME_TO["x"]), float(Portal.HOME_TO["y"]))) < 5.0, "the recall takes her home")
	# Back where she was (the longhouse), by the same button.
	SeaPortal.show_recall(sea)
	check(hud._recall.glyph == "back", "the button goes back now")
	await sea._press_recall()
	while sea._warping:
		await process_frame
	check(sea._boat.position.distance_to(Vector2(0, 5350)) < 320.0, "and she is back where she was (%s)" % str(sea._boat.position))
	check(Portal.back_to(s.store, s.uid).is_empty(), "once")
	# From anywhere (the Castle): open water, a shore pushed off, a wall held.
	check(SeaPortal.no_way(sea, Vector2(0, 15000)) != "", "no portal past the level wall")
	SeaPortal.open_at(sea, Vector2(300, 3000))
	while sea._warping:
		await process_frame
	check(sea._boat.position.distance_to(Vector2(300, 3000)) < 700.0, "off the chart, to a spot (%s)" % str(sea._boat.position))
	var isle0: Dictionary = Rules.data()["isles"][0]
	check(not Chart.off_shore(SeaPortal.clear_spot(sea, Vector2(float(isle0["x"]), float(isle0["y"]))), sea._boat.clear())["hit"], "never aground")
	for by: Dictionary in Campaign.water()["bays"]:
		var mouth: Vector2 = SeaPortal.clear_spot(sea, Portal.bay_mouth(by))
		check(North.is_north(mouth) and not Chart.off_shore(mouth, sea._boat.clear())["hit"] and mouth.distance_to(Portal.bay_mouth(by)) < 1500.0, "open water in %s" % by["name"])
	await sea._press_recall()
	check(hud._toast.text.begins_with("Recall ready in"), "a second recall waits (%s)" % hud._toast.text)

	print("  docking smoke: %s" % ("ok" if bad == 0 else "%d failed" % bad))
	quit(0 if bad == 0 else 1)


func _find(n: Node, type: Variant) -> Variant:
	for c: Node in n.get_children():
		if is_instance_of(c, type) and not Motion.closing(c):
			return c
		var deeper: Variant = _find(c, type)
		if deeper != null:
			return deeper
	return null
