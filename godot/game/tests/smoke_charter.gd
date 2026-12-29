extends SceneTree
## A SMOKE RUN OF A CHARTER (Godot port): two copies of the game on this
## machine, over the local network (no Steam), each on its own scratch folder.
##
##   godot --headless --path godot/game -s tests/smoke_charter.gd -- --role=host --as=anna
##   godot --headless --path godot/game -s tests/smoke_charter.gd -- --role=crew --as=ben
##
##   ... -- --role=late --as=cal   (joins once the others have sailed)
##
## (Run them all at once, the host first.) The founder founds a Charter
## and hosts it; the crewmate joins, picks their captain's look (the look
## card, STARTING TOGETHER) and readies up in the harbour; the founder's Set
## Sail casts off on both harbour cards, then both sail. On the sea the crewmate casts and reels for real (the
## founder's game rolls every die and keeps the time), and buys bait. The
## crewmate's copy must show the catch and the bait; the founder's Charter file
## must hold them; each must see the other's ship, named. Then the crewmate
## leaves and the founder sees them go.

## Written by the founder once they have sailed (the late one waits for it).
const SAILED: String = "user://smoke_charter_sailed"
## Written by the late one when they are gone for good: a captain who leaves
## during a vote counts as a no, so the crewmate proposes after that.
const GONE: String = "user://smoke_charter_gone"
var bad: int = 0
var role: String = ""


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
	print("  [%s] %s %s" % [role, "ok  " if ok else "FAILED", what])


func until(cond: Callable, seconds: float) -> bool:
	var t: float = 0.0
	while not cond.call():
		await process_frame
		t += 1.0 / 60.0
		await create_timer(1.0 / 60.0).timeout
		if t > seconds:
			return false
	return true


func _init() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--role="):
			role = a.trim_prefix("--role=")
	Captains.dir_override = "user://smoke_charter_%s/captains" % role
	Charter.dir_override = "user://smoke_charter_%s/charters" % role
	for d: String in [Captains.dir_override, Charter.dir_override]:
		if DirAccess.dir_exists_absolute(d):
			for f: String in DirAccess.get_files_at(d):
				DirAccess.remove_absolute("%s/%s" % [d, f])
	if role == "host" and FileAccess.file_exists(SAILED):
		DirAccess.remove_absolute(SAILED)
	if role == "host" and FileAccess.file_exists(GONE):
		DirAccess.remove_absolute(GONE)
	Main.straight_to_sea = false
	var main: Main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	if role == "host":
		await _host(main)
	elif role == "late":
		await _late(main)
	else:
		await _crew(main)
	print("  [%s] charter smoke: %s" % [role, "ok" if bad == 0 else "%d failed" % bad])
	quit(0 if bad == 0 else 1)


func _host(main: Main) -> void:
	var c: Charter = Charter.found("The Salt Ledger", false, SteamLayer.player_key(), "Anna")
	main.host(c.id())
	check(main._screen is HarbourLobby, "the founder waits in the harbor")
	var net: CrewNet = main.net
	c = net.charter
	check(await until(func() -> bool:
		var aboard: int = 0
		for m: Dictionary in net.roster():
			if m["aboard"]:
				aboard += 1
		return aboard >= 2, 40.0), "a crewmate comes aboard")
	var ben: String = ""
	for m: Dictionary in net.roster():
		if not m["founder"]:
			ben = m["key"]
	# STARTING TOGETHER: the crewmate's look arrives, then their Ready.
	check(await until(func() -> bool:
		for m2: Dictionary in net.roster():
			if m2["key"] == ben:
				return not m2.get("fresh", true) and str(Js.obj(m2.get("look")).get("color", "")) == "blue"
		return false, 30.0), "the crewmate's chosen look reaches the founder's harbour")
	check(str(c.session_for(ben).profile().get("character_color")) == "blue" and c.session_for(ben).captain_name() == "Ben", "and is written into their Charter captain")
	check(await until(func() -> bool:
		for m3: Dictionary in net.roster():
			if m3["key"] == ben:
				return m3.get("ready", false) == true
		return false, 30.0), "the crewmate's Ready reaches the founder's harbour")
	var lobby: HarbourLobby = main._screen
	check(lobby._sail != null and lobby._sail.text.contains("2 of 2 ready"), "Set Sail counts who is ready (%s)" % (lobby._sail.text if lobby._sail != null else "none"))
	lobby._sail.pressed.emit()
	await process_frame
	check(net.casting and main._screen is HarbourLobby, "Set Sail casts off first, in the harbour")
	check(await until(func() -> bool: return main._screen is Sea, CrewNet.CAST_OFF + 5.0), "then takes the founder to the sea")
	check(main._screen.has_node("SetsSail"), "where the Charter's name rises on the water")
	check(c.sailed() and c.refusal("local-somebody-else") == "", "a normal Charter can still take a friend on")
	var sea: Sea = main._screen
	check(await until(func() -> bool: return sea._mates.has(ben) and (sea._mates[ben] as Shipmate).mate_name == "Ben", 20.0), "the crewmate's ship is on the founder's sea, named")
	check(await until(func() -> bool: return (sea._mates[ben] as Shipmate).status != "", 10.0), "the crewmate's ship says what they are doing")
	# A ping (game/crew_pings.gd): it reaches the crewmate's water.
	main.net.send_ping("hotspot", sea._boat.position + Vector2(300, 0))
	check(sea._pings != null and sea._pings.pings.any(func(p: Dictionary) -> bool: return p["kind"] == "hotspot"), "the founder's own ping shows on the founder's water")
	# JOINING AT SEA: Cal asks; not now the first time, welcome the second.
	FileAccess.open(SAILED, FileAccess.WRITE).store_string("1")
	var link: Variant = sea.get_node("CrewLink")
	for yes: bool in [false, true]:
		check(await until(func() -> bool: return is_instance_valid(link._ask) and not Motion.closing(link._ask), 60.0), "a friend's asking comes up on the founder's sea")
		check(c.data["berths"].size() == 2 and link._ask.head == "Cal asks to join", "and nobody is aboard before the answer")
		link._ask.done(yes)
		await create_timer(0.3).timeout
	check(await until(func() -> bool: return sea._mates.values().any(func(m4: Shipmate) -> bool: return m4.mate_name == "Cal"), 40.0), "welcomed, their ship is on the founder's sea")
	check(c.data["berths"].size() == 3 and str(c.berth_of("local-cal").get("name")) == "Cal", "and the berth is theirs")
	var their: Session = c.session_for(ben)
	check(await until(func() -> bool: return their.store.hold_count(their.uid) > 0.0 and (their.save["ledger"] as Array).any(func(l: Dictionary) -> bool: return str(l["reason"]).begins_with("Bought 10× Worms")), 90.0), "the crewmate's catch and bait are in their captain, on the founder's game")
	# THE SHARED RULES. One purse: both captains hold the same doubloons, and
	# the crew ledger names who spent what.
	var mine: Session = c.session_for(net.key)
	check(Js.num(mine.profile().get("doubloons")) == Js.num(their.profile().get("doubloons")), "one purse: the founder and the crewmate hold the same doubloons")
	var crew_ledger: Array = c.data["shared"]["ledger"]
	check(crew_ledger.any(func(l: Dictionary) -> bool: return l["by"] == "Ben" and str(l["reason"]).begins_with("Bought 10× Worms")), "the crew ledger names the crewmate's purchase")
	# One book: the crewmate's catch is in the founder's log too.
	var logged: bool = false
	for k: Variant in their.save["collection"]:
		if (mine.save["collection"] as Dictionary).has(k):
			logged = true
	check(logged, "one book: the crewmate's catch is in the founder's log")
	# The crew votes: the crewmate proposes twice; the founder agrees, then not.
	var asked: Array = [0]
	net.proposed.connect(func(n: int, _by: String, _text: String) -> void:
		asked[0] += 1
		net.vote(n, asked[0] == 1))
	check(await until(func() -> bool: return asked[0] >= 2, 90.0), "the founder is asked to vote, twice")
	await create_timer(1.0).timeout
	# The founder spends; the crewmate's game must see the purse move.
	var r: Variant = await mine.act("buyBait", ["worm", 10.0])
	check(r is Dictionary and not (r as Dictionary).has("error"), "the founder buys from the shared purse (%s)" % str(r))
	check(await until(func() -> bool: return not sea._mates.has(ben), 60.0), "the founder sees the crewmate leave")
	var again: Charter = Charter.open(c.id())
	var s2: Session = again.session_for(ben)
	check(s2 != null and s2.store.hold_count(s2.uid) > 0.0, "the Charter file on disk holds the crewmate's catch")


func _crew(main: Main) -> void:
	var net: CrewNet = main.net
	var joined: bool = false
	for attempt: int in 20:
		main.join("127.0.0.1", "Ben")
		joined = await until(func() -> bool: return main._screen is HarbourLobby or main._screen is Sea or main._screen.has_signal("chosen"), 3.0)
		if joined:
			break
		net.leave()
		await create_timer(0.5).timeout
	check(joined, "the crewmate is answered by the founder")
	# STARTING TOGETHER: a new berth picks its look first, then the harbour.
	check(main._screen.has_signal("chosen"), "a new crewmate's first step is their look")
	var card: Control = main._screen
	(card.get("_name") as LineEdit).text = ""
	card.call("_go")
	check(main._screen == card, "a blank name is refused")
	(card.get("_name") as LineEdit).text = "Ben"
	card.set("_color", "blue")
	card.call("_go")
	check(main._screen is HarbourLobby, "Come aboard opens the harbour")
	check(await until(func() -> bool: return net.last_roster.any(func(m: Dictionary) -> bool: return m["key"] == net.key and str(Js.obj(m.get("look")).get("color", "")) == "blue"), 20.0), "the harbour shows the chosen look")
	net.harbour_ready(true)
	check(await until(func() -> bool: return main._screen is HarbourLobby and (main._screen as HarbourLobby)._cast_t >= 0.0, 40.0), "the founder's Set Sail casts off on the crewmate's harbour too")
	check(await until(func() -> bool: return main._screen is Sea, 10.0), "then takes the crewmate to the sea")
	check(main._screen.has_node("SetsSail"), "where the Charter's name rises on the water")
	var sea: Sea = main._screen
	var s: Session = sea.session
	check(s.remote != null, "the crewmate's captain is remote (the founder runs the rules)")
	check(await until(func() -> bool:
		for k: String in sea._mates:
			if (sea._mates[k] as Shipmate).mate_name == "Anna":
				return true
		return false, 20.0), "the founder's ship is on the crewmate's sea, named")
	check(await until(func() -> bool: return sea._pings != null and sea._pings.pings.any(func(p: Dictionary) -> bool: return p["name"] == "Anna" and p["kind"] == "hotspot"), 20.0), "the founder's ping reaches the crewmate's water")
	check(await until(func() -> bool:
		for k2: String in sea._mates:
			if (sea._mates[k2] as Shipmate).mate_name == "Anna" and (sea._mates[k2] as Shipmate).status != "":
				return true
		return false, 10.0), "the founder's ship says what they are doing")
	# Fish in the Shallows for real: the founder's clock decides when a bite is due.
	sea._boat.position = Vector2(0, 2600)
	var hud: FishingHud = sea._hud
	await until(func() -> bool: return not hud.water.is_empty(), 5.0)
	var landed: bool = false
	for cast: int in 6:
		await until(func() -> bool: return hud._modal == null and (hud.phase == "idle" or hud.phase == "result"), 15.0)
		hud._close_card()
		await hud.cast()
		if hud.phase != "waiting":
			print("  [crew] the cast did not go out: %s" % hud._action.text)
			continue
		await until(func() -> bool: return hud.phase == "hooked", 40.0)
		await until(func() -> bool: return hud._dial.zone_at(hud._dial.angle) in ["catch", "perfect"], 10.0)
		hud._dial.strike()
		await until(func() -> bool: return hud.phase == "result", 20.0)
		if s.store.hold_count(s.uid) > 0.0:
			landed = true
			break
	check(landed, "a fish reeled on the crewmate's game lands in their copy of the hold")
	var worms: float = Js.num((s.save["bait"] as Dictionary).get("worm"))
	var r: Variant = await s.act("buyBait", ["worm", 10.0])
	check(r is Dictionary and not (r as Dictionary).has("error") and Js.num((s.save["bait"] as Dictionary).get("worm")) == worms + 10.0, "buying bait goes through the founder and comes back (%s)" % str(r))
	var nope: Variant = await s.act("buyBait", ["nonsense", 1.0])
	check(nope is Dictionary and (nope as Dictionary).has("error"), "a refusal comes back as a refusal")
	check(s.save.has("charter") and Js.list((s.save["charter"] as Dictionary).get("crew")).size() == 3, "the crewmate's save carries the crew")
	# A prestige is put to the crew: agreed the first time (the rules then
	# decide), refused the second.
	check(await until(func() -> bool: return FileAccess.file_exists(GONE) and not sea._mates.values().any(func(m: Shipmate) -> bool: return m.mate_name == "Cal"), 60.0), "Cal has come and gone")
	var first: Variant = await s.act("prestigeZone", ["shallows"])
	check(not (first is Dictionary and str((first as Dictionary).get("error", "")) == "The crew said not yet."), "an agreed vote goes ahead to the rules (%s)" % str(first))
	var second: Variant = await s.act("prestigeZone", ["shallows"])
	check(second is Dictionary and str((second as Dictionary).get("error", "")) == "The crew said not yet.", "a refused vote stops it (%s)" % str(second))
	# The founder spends next; this copy must see the shared purse move
	# without doing anything itself.
	var purse: float = Js.num(s.profile().get("doubloons"))
	check(await until(func() -> bool: return Js.num(s.profile().get("doubloons")) == purse - 100.0, 30.0), "the founder's spending reaches the crewmate's purse")
	await create_timer(1.0).timeout
	sea.left.emit()
	await process_frame
	check(main._screen is Title, "leaving the Charter goes to the title")


## Cal, who asks to join once the others are at sea: refused, asks again, taken
## on, picks a look, and is out with the crew; then leaves and comes straight
## back to the same berth, unasked.
func _late(main: Main) -> void:
	var net: CrewNet = main.net
	check(await until(func() -> bool: return FileAccess.file_exists(SAILED), 90.0), "the others have sailed")
	main.join("127.0.0.1", "Cal")
	check(await until(func() -> bool: return main._screen is Title, 40.0) and (main._screen as Title)._form_note.contains("not now"), "a no comes back with its reason")
	main.join("127.0.0.1", "Cal")
	check(await until(func() -> bool: return main._screen.has_signal("chosen"), 40.0), "a yes opens the look first")
	var card: Control = main._screen
	card.set("_color", "pink")
	card.call("_go")
	check(main._screen is Sea, "then straight out to sea")
	check(await until(func() -> bool: return (main._screen as Sea)._mates.size() >= 2, 20.0), "with both of the crew on the water")
	check(str((main._screen as Sea).session.profile().get("character_color")) == "pink", "in the color they picked")
	(main._screen as Sea).left.emit()
	await create_timer(1.5).timeout
	main.join("127.0.0.1", "Cal")
	check(await until(func() -> bool: return main._screen is Sea, 20.0), "back later, nobody is asked again")
	await create_timer(1.0).timeout
	(main._screen as Sea).left.emit()
	await process_frame
	await create_timer(1.0).timeout
	FileAccess.open(GONE, FileAccess.WRITE).store_string("1")
