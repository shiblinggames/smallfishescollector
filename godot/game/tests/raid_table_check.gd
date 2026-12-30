extends SceneTree
## A CHARTER'S RAID TOGETHER, in one process (Godot port): a Charter of three
## captains. Two whose maps have reached Pete muster for his raid; the third,
## whose map has not, is turned away. The raid is played to its end through the
## same path a crewmate's action takes (Charter.run with "raidTable"): each
## round both plan and say ready, every round is "played" before it moves on,
## the flares and the tides are each captain's own. Checks: the muster, the
## refusals, that each kill pays both captains into their own saves, that a
## captain who flees is paid no more, the crates and the clears for those who
## finished, and that every state sent out is one the rules made.
##
##   godot --headless --path godot/game -s tests/raid_table_check.gd

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _ready_for_pete(s: Session) -> void:
	var p: Dictionary = s.store.me(s.uid)
	p["has_completed_practice_raid"] = true
	p["raid_node_progress"] = { "cleared": ["intro"], "choices": {} }
	p["ship_tier"] = 6.0
	p["expedition_xp"] = 4000000.0
	p["raid_items"] = ["the_standing_wall", "bloodletter", "warden_of_the_deep", "leviathans_cannon"]
	p["equipped_raid_items"] = ["the_standing_wall", "bloodletter", "warden_of_the_deep", "leviathans_cannon"]


func _init() -> void:
	Captains.dir_override = "user://raid_table_captains"
	Charter.dir_override = "user://raid_table_charters"
	for d: String in [Captains.dir_override, Charter.dir_override]:
		if DirAccess.dir_exists_absolute(d):
			for f: String in DirAccess.get_files_at(d):
				DirAccess.remove_absolute("%s/%s" % [d, f])
	await process_frame
	Dice.install(Dice.Mulberry32.new(41))
	var c: Charter = Charter.found("The Raid Test", false, "anna-key", "Anna")
	var a: Session = c.session_for("anna-key")
	var b: Session = c.add_member("ben-key", "Ben")
	var x: Session = c.add_member("cal-key", "Cal")
	_ready_for_pete(a)
	_ready_for_pete(b)
	var t: RaidTable = RaidTable.new()
	root.add_child(t)
	t.charter = c
	c.raids = t
	var sent: Array = [0]
	t.changed.connect(func(_st: Dictionary) -> void: sent[0] += 1)

	var at: Dictionary = { "x": RaidTable.dock_of("pete").x, "y": RaidTable.dock_of("pete").y }
	var far: Dictionary = { "x": float(at["x"]) + 5000.0, "y": at["y"] }
	var pete: Dictionary = { "raidId": "corsairs_reckoning", "nodeId": "pete" }
	# ── The muster ──
	check((await c.run(x, "raidTable", ["call", pete.merged(at)])).has("error"), "Cal's map has not reached Pete")
	check((await c.run(a, "raidTable", ["call", pete.merged(far)])).has("error"), "Anna must be at the raid to call it")
	check(not (await c.run(a, "raidTable", ["call", pete.merged(at)])).has("error"), "Anna calls Pete's raid")
	check((await c.run(a, "raidTable", ["call", pete.merged(at)])).has("error"), "one raid at a time")
	check((await c.run(x, "raidTable", ["join", at])).has("error"), "Cal cannot join it")
	# Invites (Kong, 2026-10-06): a captain in the line asks a crewmate aboard.
	t.aboard = func() -> Array: return [{ "key": "anna-key", "name": "Anna" }, { "key": "ben-key", "name": "Ben" }, { "key": "cal-key", "name": "Cal" }]
	t._push()
	var crew: Array = Js.list(t.state.get("crew"))
	check(crew.size() == 2, "the crew not in the line are listed (%d)" % crew.size())
	check(crew.any(func(cw: Dictionary) -> bool: return cw["key"] == "cal-key" and str(cw["can"]) != ""), "Cal is marked as not able to come")
	check((await c.run(a, "raidTable", ["invite", "cal-key"])).has("error"), "Cal cannot be asked")
	check((await c.run(b, "raidTable", ["invite", "cal-key"])).has("error"), "only a captain in the line asks")
	check(not (await c.run(a, "raidTable", ["invite", "ben-key"])).has("error") and Js.obj(t.state.get("invites")).get("ben-key") == "asked", "Anna asks Ben")
	await c.run(b, "raidTable", ["answer", true])
	check(Js.obj(t.state.get("invites")).get("ben-key") == "coming", "Ben is on his way")
	check((await c.run(b, "raidTable", ["join", far])).has("error"), "Ben must sail to it first")
	check(not (await c.run(b, "raidTable", ["join", at])).has("error"), "Ben joins")
	check(not Js.obj(t.state.get("invites")).has("ben-key"), "joining clears his invite")
	check((await c.run(b, "raidTable", ["go"])).has("error"), "only the caller sails")
	check((await c.run(a, "raidTable", ["go"])).has("error"), "not until Ben is ready")
	check((await c.run(b, "raidTable", ["tier", "coop"])).has("error"), "only the caller picks the tier")
	check((await c.run(a, "raidTable", ["tier", "coopc"])).has("error"), "Co-op Challenge is shut until both have cleared it on Co-op")
	check(not (await c.run(a, "raidTable", ["tier", "coop"])).has("error") and t.state["tier"] == "coop", "Co-op opens with two")
	await c.run(b, "raidTable", ["ready", true])
	await c.run(a, "raidTable", ["tier", "normal"])
	check(t.state["members"][1]["ready"] == false, "a new tier asks everyone again")
	check(t.state["members"][1].get("card", {}).get("hull", 0.0) > 0.0, "each captain's card goes out with the state")
	await c.run(b, "raidTable", ["ready", true])
	var a_coin: float = Js.num(a.profile().get("doubloons"))
	var b_coin: float = Js.num(b.profile().get("doubloons"))
	# THE COUNT (STARTING TOGETHER, 2026-10-11): Sail starts a 3, 2, 1 in the
	# state with Leave still open; a change of tier stops it; nobody joins
	# meanwhile; when it runs out the fight opens for all.
	check(not (await c.run(a, "raidTable", ["go"])).has("error"), "Anna presses Sail")
	var cnt: Dictionary = Js.obj(t.state.get("count"))
	check(t.state["phase"] == "muster" and Js.num(cnt.get("secs")) == RaidTable.COUNT and Js.num(t.state.get("left")) == RaidTable.COUNT, "the count goes out in the state (%s)" % str(cnt))
	check(str((await c.run(x, "raidTable", ["join", at])).get("error", "")).contains("counting down"), "nobody joins during the count")
	await c.run(a, "raidTable", ["tier", "coop"])
	check(Js.obj(t.state.get("count")).is_empty() and str(Js.obj(t.state.get("countOff")).get("why", "")) != "", "a change of tier stops the count")
	await c.run(a, "raidTable", ["tier", "normal"])
	await c.run(b, "raidTable", ["ready", true])
	await c.run(a, "raidTable", ["go"])
	await c.run(b, "raidTable", ["leave"])
	check(Js.obj(t.state.get("count")).is_empty() and str(Js.obj(t.state.get("countOff")).get("why", "")).contains("Ben"), "Ben leaving the line stops it, and says who")
	check(not (await c.run(b, "raidTable", ["join", at])).has("error"), "Ben comes back")
	await c.run(b, "raidTable", ["ready", true])
	await c.run(a, "raidTable", ["go"])
	t._process(1.0)
	check(t.state["phase"] == "muster" and not Js.obj(t.state.get("count")).is_empty(), "a second in, still counting")
	t._process(RaidTable.COUNT)
	check(t.state["phase"] == "playing" and (t.state["b"]["seats"] as Array).size() == 2 and not t.state.has("count"), "the line forms with two ships when it runs out")
	# THE BOSS'S WORDS READ TOGETHER (2026-10-16): one shared line; it moves
	# when both have pressed, or SCENE_WAIT after the first press; Esc is a
	# vote, and it skips once both vote.
	await c.run(a, "raidTable", ["scene_open", 3])
	check(Js.num(Js.obj(t.state.get("scene")).get("n")) == 0.0, "the shared scene opens on its first line")
	await c.run(a, "raidTable", ["scene_press", 0])
	check(Js.num(Js.obj(t.state.get("scene")).get("n")) == 0.0 and Js.obj(Js.obj(t.state.get("scene")).get("ready")).has("anna-key"), "one press marks Anna ready and waits for Ben")
	await c.run(b, "raidTable", ["scene_press", 0])
	check(Js.num(Js.obj(t.state.get("scene")).get("n")) == 1.0, "both pressed: the next line, for everyone")
	await c.run(a, "raidTable", ["scene_press", 1])
	t._r["scene"]["wait"] = 0.01
	t._process(0.02)
	check(Js.num(Js.obj(t.state.get("scene")).get("n")) == 2.0, "nobody holds the crew: the line moves on after the wait")
	await c.run(b, "raidTable", ["scene_open", 3])
	check(Js.num(Js.obj(t.state.get("scene")).get("n")) == 2.0, "opening it again does not start it over")
	await c.run(a, "raidTable", ["scene_skip", true])
	check(Js.num(Js.obj(t.state.get("scene")).get("n")) == 2.0, "one vote does not skip")
	await c.run(b, "raidTable", ["scene_skip", true])
	check(Js.num(Js.obj(t.state.get("scene")).get("n")) == 3.0, "both vote: the scene is skipped for everyone")
	# The rest of the checks sail at once.
	t.count_secs = 0.0

	# ── Played to the end ──
	var rounds: int = 0
	var pays: Dictionary = { "anna-key": 0, "ben-key": 0 }
	# What the events paid each captain, to hold the spoils sheet against.
	var paid: Dictionary = { "anna-key": [0.0, 0.0], "ben-key": [0.0, 0.0] }
	var tides: int = 0
	var flares: int = 0
	var seen_seq: int = -1
	while t.state["phase"] != "done" and rounds < 400:
		var st: Dictionary = t.state
		match str(st["phase"]):
			"playing":
				if int(st["seq"]) != seen_seq:
					seen_seq = int(st["seq"])
					for e: Dictionary in st["ev"]:
						if e["t"] == "pay":
							pays[e["key"]] = int(pays[e["key"]]) + 1
							paid[e["key"]][0] += Js.num(e.get("doubloons"))
							paid[e["key"]][1] += Js.num(e.get("xp"))
						elif e["t"] == "crate":
							paid[e["key"]][0] += Js.num(e.get("coin"))
				# Both screens say they have played it.
				await c.run(a, "raidTable", ["played", st["seq"]])
				await c.run(b, "raidTable", ["played", st["seq"]])
			"plan":
				rounds += 1
				for s: Session in [a, b]:
					var key: String = c.key_of(s)
					var si: int = -1
					for i: int in (st["b"]["seats"] as Array).size():
						if st["b"]["seats"][i]["key"] == key:
							si = i
					var seat: Dictionary = t._r["b"]["seats"][si]
					if not Battle.alive(t._r["b"]).has(seat):
						continue
					var lg: Dictionary = Battle.legal(t._r["b"], seat)
					var act: String = "volley" if lg["volley"] else ("fire" if lg["fire"] else "reload")
					await c.run(s, "raidTable", ["plan", { "action": act, "aim": "hit" if Dice.next() < 0.7 else "critical" }])
			"flares":
				flares += 1
				await c.run(a, "raidTable", ["flares", { "missed": 1.0, "feints": 0.0 }])
				await c.run(b, "raidTable", ["flares", { "missed": 0.0, "feints": 0.0 }])
			"tide":
				tides += 1
				var ch: Array = st["tide"]["choices"]
				await c.run(a, "raidTable", ["tide", ch[0]["id"]])
				await c.run(b, "raidTable", ["tide", ch[ch.size() - 1]["id"]])
	check(t.state["phase"] == "done", "the raid ends (%s after %d rounds)" % [t.state["phase"], rounds])
	print("  co-op Pete: %s in %d rounds; kills paid Anna %d, Ben %d" % [t.state.get("result", ""), rounds, pays["anna-key"], pays["ben-key"]])
	check(int(pays["anna-key"]) > 0 and int(pays["ben-key"]) > 0, "both captains are paid for the kills")
	# The Charter's purse is the crew's: both captains' pay went into it.
	check(Js.num(a.profile().get("doubloons")) > a_coin and Js.num(a.profile().get("expedition_xp")) > 4000000.0 and Js.num(b.profile().get("expedition_xp")) > 4000000.0, "into the crew's purse, and each captain's own XP")
	if t.state.get("result") == "won":
		check(a.store.clear_count(a.uid, "corsairs_reckoning") == 1 and b.store.clear_count(b.uid, "corsairs_reckoning") == 1, "the clear is each captain's")
		check(x.store.clear_count(x.uid, "corsairs_reckoning") == 0, "and not Cal's")
	# THE SHARED SPOILS SHEET (ENDING TOGETHER, 2026-10-11): every captain's
	# column in the state that went out, the same numbers the events paid.
	var sp: Dictionary = Js.obj(t.state.get("spoils"))
	check(sp.get("kind") == "raid" and str(sp.get("result", "")) == str(t.state.get("result", "")), "the spoils go out with the result (%s)" % sp.get("result", "none"))
	check(Js.obj(sp.get("seats")).size() == 2 and Js.list(sp.get("order")) == ["anna-key", "ben-key"], "a column for each captain, in the line's order")
	check(str(t.state.get("rid", "")) != "", "the run carries its id")
	for k: String in ["anna-key", "ben-key"]:
		var col: Dictionary = Js.obj(sp["seats"].get(k))
		check(absf(Js.num(col.get("coin")) - float(paid[k][0])) < 0.5 and absf(Js.num(col.get("xp")) - float(paid[k][1])) < 0.5, "%s's column is what they were paid (%s / %s)" % [k, col.get("coin"), paid[k][0]])
		check(str(col.get("name", "")) != "" and col.has("face"), "%s's column has a name and a face" % k)
		if sp.get("result") == "won":
			check(Js.obj(col.get("seal")).get("tier") == "normal", "%s's seal is the tier" % k)
			for it: Variant in Js.list(col.get("items")):
				check(str(Js.obj(it).get("name", "")) != "" and (str(Js.obj(it).get("rarity", "")) != "" or Js.obj(it).get("id") == "iron"), "an item names its rarity")
		else:
			check(int(Js.num(sp.get("at"))) >= 1, "a loss says the fight it broke at")
	# Continue: each captain's press is marked for every sheet's "Waiting on".
	await c.run(a, "raidTable", ["seen"])
	check(Js.obj(t.state.get("seen")).has("anna-key") and not Js.obj(t.state.get("seen")).has("ben-key"), "Anna's Continue is marked; Ben is still waited on")
	await c.run(x, "raidTable", ["seen"])
	check(not Js.obj(t.state.get("seen")).has("cal-key"), "a captain not in the raid marks nothing")

	# ── A flee: Ben gets away, and is paid no more ──
	await c.run(a, "raidTable", ["call", pete.merged(at)])
	await c.run(b, "raidTable", ["join", at])
	await c.run(b, "raidTable", ["ready", true])
	await c.run(a, "raidTable", ["go"])
	var fled: bool = false
	var after_flee_pay: int = 0
	var guard: int = 0
	seen_seq = -1
	while t.state["phase"] != "done" and guard < 600:
		guard += 1
		var st2: Dictionary = t.state
		match str(st2["phase"]):
			"playing":
				if int(st2["seq"]) != seen_seq:
					seen_seq = int(st2["seq"])
					for e: Dictionary in st2["ev"]:
						if e["t"] == "flee" and e["success"]:
							fled = true
						elif e["t"] == "pay" and e["key"] == "ben-key" and fled:
							after_flee_pay += 1
				await c.run(a, "raidTable", ["played", st2["seq"]])
				await c.run(b, "raidTable", ["played", st2["seq"]])
			"plan":
				var bs: Dictionary = t._r["b"]["seats"][1]
				if Battle.alive(t._r["b"]).has(bs):
					await c.run(b, "raidTable", ["plan", { "action": "flee" }])
				var as2: Dictionary = t._r["b"]["seats"][0]
				if Battle.alive(t._r["b"]).has(as2) and t.state["phase"] == "plan":
					var lg2: Dictionary = Battle.legal(t._r["b"], as2)
					await c.run(a, "raidTable", ["plan", { "action": "volley" if lg2["volley"] else ("fire" if lg2["fire"] else "reload"), "aim": "hit" }])
			"flares":
				await c.run(a, "raidTable", ["flares", { "missed": 0.0, "feints": 0.0 }])
				await c.run(b, "raidTable", ["flares", { "missed": 0.0, "feints": 0.0 }])
			"tide":
				var ch2: Array = st2["tide"]["choices"]
				await c.run(a, "raidTable", ["tide", ch2[0]["id"]])
				await c.run(b, "raidTable", ["tide", ch2[0]["id"]])
	check(fled, "Ben got away at last")
	var sp2: Dictionary = Js.obj(Js.obj(t.state.get("spoils")).get("seats"))
	check(str(Js.obj(sp2.get("ben-key")).get("out", "")) == "fled" and int(Js.num(Js.obj(sp2.get("ben-key")).get("outAt"))) >= 1, "Ben's column says he fled, and at which fight")
	check(str(Js.obj(sp2.get("anna-key")).get("out", "")) != "fled", "Anna's does not")

	# ── Co-op: a field of enemies, paid for every one, the tier's clear ──
	var a_xp: float = Js.num(a.profile().get("expedition_xp"))
	await c.run(a, "raidTable", ["call", pete.merged(at)])
	await c.run(b, "raidTable", ["join", at])
	await c.run(a, "raidTable", ["tier", "coop"])
	await c.run(b, "raidTable", ["ready", true])
	await c.run(a, "raidTable", ["go"])
	check(t.state["b"]["tier"] == "coop", "the raid sails on Co-op")
	var fields: int = 0
	var guard2: int = 0
	seen_seq = -1
	while t.state["phase"] != "done" and guard2 < 800:
		guard2 += 1
		var st3: Dictionary = t.state
		match str(st3["phase"]):
			"playing":
				await c.run(a, "raidTable", ["played", st3["seq"]])
				await c.run(b, "raidTable", ["played", st3["seq"]])
			"plan":
				fields = maxi(fields, Battle.foes(t._r["b"]).size())
				for s3: Session in [a, b]:
					var si3: int = t._seat_of(c.key_of(s3))
					var seat3: Dictionary = t._r["b"]["seats"][si3]
					if not Battle.alive(t._r["b"]).has(seat3) or t.state["phase"] != "plan":
						continue
					# Anna's shots burn and Ben's freeze: together, a reaction.
					if not (seat3.get("fx") is Dictionary):
						seat3["fx"] = {}
					seat3["fx"]["burn" if si3 == 0 else "freeze"] = 0.15
					for f3: Dictionary in Battle.foes(t._r["b"]):
						f3["max"] = maxf(float(f3["max"]), 3000.0) if int(Js.num(t._r["b"]["fight"])) <= 1 and Js.list(a.profile().get("gauntlet_reactions_seen")).is_empty() else float(f3["max"])
						if float(f3["hp"]) > 0.0 and float(f3["max"]) == 3000.0:
							f3["hp"] = maxf(float(f3["hp"]), 1500.0) if Js.list(a.profile().get("gauntlet_reactions_seen")).is_empty() else minf(float(f3["hp"]), 50.0)
					var lg3: Dictionary = Battle.legal(t._r["b"], seat3)
					await c.run(s3, "raidTable", ["plan", { "action": "volley" if lg3["volley"] else ("fire" if lg3["fire"] else "reload"), "aim": "critical", "target": Battle.first_foe(t._r["b"]) }])
			"flares":
				await c.run(a, "raidTable", ["flares", { "missed": 0.0, "feints": 0.0 }])
				await c.run(b, "raidTable", ["flares", { "missed": 0.0, "feints": 0.0 }])
			"tide":
				var ch3: Array = st3["tide"]["choices"]
				await c.run(a, "raidTable", ["tide", ch3[0]["id"]])
				await c.run(b, "raidTable", ["tide", ch3[0]["id"]])
	print("  co-op Pete: %s, up to %d enemies at once" % [t.state.get("result", ""), fields])
	check(fields >= 2, "a co-op fight fields more than one enemy")
	for who: Session in [a, b]:
		check(not Js.list(who.profile().get("gauntlet_reactions_seen")).is_empty(), "fire and ice from two captains reacted, and %s has it in the Codex" % who.captain_name())
	check(Js.num(a.profile().get("expedition_xp")) > a_xp, "co-op kills pay")
	if t.state.get("result") == "won":
		check(a.store.clear_count(a.uid, "corsairs_reckoning@coop") == 1, "the Co-op clear is recorded")
		await c.run(a, "raidTable", ["call", pete.merged(at)])
		await c.run(b, "raidTable", ["join", at])
		check(not (await c.run(a, "raidTable", ["tier", "coopc"])).has("error"), "and now the Challenge opens")
		await c.run(a, "raidTable", ["leave"])
	check(after_flee_pay == 0, "and was paid nothing after (%d)" % after_flee_pay)
	check(int(sent[0]) > 20, "every change went out (%d)" % sent[0])
	print("  raid table check: %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(0 if bad == 0 else 1)
