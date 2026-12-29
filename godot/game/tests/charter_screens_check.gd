extends SceneTree
## A CHARTER'S SCREENS OFF THE SEA, PRESSED (Godot port): the harbor filling,
## readying and casting off, a new crewmate's name and color, hailing, the
## founder gone, and the hardcore end. Nothing goes over a line (the two-copy
## smoke does that); its Charters are its own.
##
##   godot --headless --path godot/game -s tests/charter_screens_check.gd

const Cards = preload("res://game/charter_cards.gd")
const Start = preload("res://game/charter_start.gd")

var bad: int = 0
var got: Array = []


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://charter_screens_check/captains"
	Charter.dir_override = "user://charter_screens_check/charters"
	InputMap.add_action("fish_back")
	await process_frame
	await _harbor(true)
	await _harbor(false)
	await _look()
	await _cards()
	await _asks()
	_locks()
	print("charter screens ok" if bad == 0 else "charter screens: %d wrong" % bad)
	quit(0 if bad == 0 else 1)


func _member(key: String, who: String, more: Dictionary = {}) -> Dictionary:
	var m: Dictionary = { "key": key, "name": who, "aboard": true, "look": { "color": "blue" } }
	m.merge(more, true)
	return m


func _harbor(founder: bool) -> void:
	var net: CrewNet = CrewNet.new()
	root.add_child(net)
	net.key = "a" if founder else "b"
	net.hosting = founder
	net.port = 24651
	var h: HarbourLobby = HarbourLobby.new()
	h.net = net
	h.info = { "name": "The Salt Ledger", "hardcore": true }
	got = []
	h.set_sail.connect(func() -> void: got.append("sail"))
	h.leave.connect(func() -> void: got.append("leave"))
	root.add_child(h)
	await _wait()
	var anna: Dictionary = _member("a", "Anna", { "founder": true, "ready": true })
	net.last_roster = [anna]
	h._show(net.last_roster)
	check(_says(h, "The Salt Ledger") and _says(h, "Hardcore") and _count(h, "Open") == 3, "one captain and three open berths")
	if founder:
		check(h._sail.disabled and _says(h, ":24651"), "nobody sails alone, and the address is shown")
	net.last_roster = [anna, _member("b", "Ben"), _member("c", "Cal", { "fresh": true })]
	h._show(net.last_roster)
	await _wait()
	check(_count(h, "Open") == 1 and _says(h, "Choosing a look"), "the crew fill the berths")
	if founder:
		check(h._sail.text == "Set Sail (1 of 3 ready)" and not h._sail.disabled, "Set Sail counts who is ready")
		h._sail.pressed.emit()
		check(got == ["sail"], "and sails")
	else:
		check(h._sail == null and h._ready_btn != null and h._ready_btn.text == "Ready up", "a crewmate has their own Ready")
	net.last_roster = [anna, _member("b", "Ben", { "ready": true })]
	h._show(net.last_roster)
	await _wait()
	if founder:
		check((h._stamps[1] as Start.Stamp).visible and (h._stamps[1] as Start.Stamp).word == "Ready", "a Ready stands on their boat")
	else:
		check(h._ready_btn.text == "Ready!", "and it says when it is given")
	got = []
	_esc(h)
	check(got.is_empty() and h._out.text == "Leave the harbor?", "Escape asks")
	_esc(h)
	check(got == ["leave"], "and then leaves")
	h._on_casting()
	h._process(2.9)
	check(h._stamps.map(func(s: Start.Stamp) -> String: return s.word) == ["Sails", "Sails", "Closed", "Closed"], "casting off seals every berth")
	h.free()
	net.free()


func _look() -> void:
	var c: Start.LookCard = Start.LookCard.new()
	c.charter_name = "The Salt Ledger"
	c.founder = "Anna"
	got = []
	c.chosen.connect(func(n: String, color: String) -> void: got = [n, color])
	c.leave.connect(func() -> void: got = ["leave"])
	root.add_child(c)
	await _wait()
	_press(c, "Come aboard")
	check(got.is_empty() and _says(c, "Name your captain first."), "a blank name is refused")
	c._name.text = "Ben"
	for f: Node in c._faces.get_children():
		if str(f.get_meta("key")) == "pink":
			(f as Button).pressed.emit()
			break
	await _wait()
	check(c.current() == ["Ben", "pink"], "a color keeps the name")
	_press(c, "Come aboard")
	check(got == ["Ben", "pink"], "and both come aboard")
	got = []
	_esc(c)
	check(got.is_empty(), "Escape asks")
	_esc(c)
	check(got == ["leave"], "and then leaves")
	c.free()


func _cards() -> void:
	var h: Cards.Hailing = Cards.Hailing.new()
	h.address = "10.0.0.7"
	h.cancelled.connect(func() -> void: got = ["cancel"])
	root.add_child(h)
	await _wait()
	check(_says(h, "Hailing 10.0.0.7"), "who is being hailed")
	_press(h, "Cancel")
	check(got == ["cancel"], "and it can be called off")
	h.free()
	for kind: String in ["closed", "lost", "handed"]:
		var p: Cards.Parted = Cards.Parted.new()
		p.info = { "kind": kind, "charter": "The Salt Ledger", "founder": "Anna", "to": "Cal" }
		p.can_rejoin = kind != "handed"
		p.rejoin.connect(func() -> void: got = ["rejoin"])
		p.back.connect(func() -> void: got = ["back"])
		root.add_child(p)
		await _wait()
		check(_says(p, "Anna") and _says(p, "safe aboard"), "%s says who, and that your captain is safe" % kind)
		if p.can_rejoin:
			_press(p, "Rejoin")
			check(got == ["rejoin"], "%s can be rejoined" % kind)
		else:
			check(_says(p, "Steam friends list"), "with no address, how to come back")
		_press(p, "Back to port")
		check(got == ["back"], "or left")
		p.free()
	var e: Cards.Ending = Cards.Ending.new()
	e.standalone = true
	e.summary = { "name": "The Salt Ledger", "days": 3.0, "crew": [{ "name": "Anna", "look": {}, "level": 12.0, "big": "Tuna", "big_len": 40.0, "deepest": 4.0, "raids": 1.0 }], "log": [{ "by": "Anna", "what": "Sunk by Captain Krust", "left": 0.0 }] }
	e.back.connect(func() -> void: got = ["home"])
	root.add_child(e)
	await _wait()
	check(_says(e, "is lost") and _says(e, "Anna. Sunk by Captain Krust. The last life.") and _says(e, "1 raid, dived to 4"), "the end tells it all")
	_press(e, "Back to port")
	check(got == ["home"], "and goes home")
	e.free()


## Joining at sea: a normal Charter keeps its berths open, a hardcore one
## locks, and the card answers once.
func _locks() -> void:
	for hard: bool in [false, true]:
		var c: Charter = Charter.found("Lock check", hard, "a", "Anna")
		c.add_member("b", "Ben")
		c.set_sail()
		check(c.locked() == hard and (c.refusal("c") != "") == hard, "%s: a stranger is %s once sailed" % ["hardcore" if hard else "normal", "turned away" if hard else "heard"])
		if not hard:
			var purse: float = Js.num(c.session_for("a").profile().get("doubloons"))
			var cal: Session = c.add_member("c", "Cal")
			check(Js.num(cal.profile().get("doubloons")) == purse and Js.num(c.session_for("a").profile().get("doubloons")) == purse, "taken on at sea, they share the purse and add nothing")
			c.add_member("d", "Dot")
			check(c.refusal("e").contains("taken") and c.refusal("c") == "", "a full crew takes nobody, and a berth stays theirs")
			c.release("d")
			check(c.refusal("e") == "" and c.refusal("d") != "", "a released berth can be filled again")
		var id: String = c.id()
		c.close()
		DirAccess.remove_absolute(Charter._path(id))


func _asks() -> void:
	for esc: bool in [false, true]:
		var a: Cards.Asking = Cards.Asking.new()
		a.head = "Cal asks to join"
		a.yes_word = "Welcome aboard"
		got = []
		a.answered.connect(func(yes: bool) -> void: got.append(yes))
		root.add_child(a)
		await _wait()
		if esc:
			_esc(a)
		else:
			_press(a, "Welcome aboard")
		a.done(true)
		check(got == [not esc], "asked, it answers once")
		await create_timer(0.8).timeout
		check(not is_instance_valid(a), "and goes")
	var h: Cards.Hailing = Cards.Hailing.new()
	h.address = "10.0.0.7"
	root.add_child(h)
	h.wait_for("The Salt Ledger", "Anna")
	await _wait()
	check(_says(h, "Asking to join The Salt Ledger") and _says(h, "Waiting for Anna"), "the one who asks is told who they wait for")
	h.free()


func _wait() -> void:
	for f: int in 3:
		await process_frame


func _esc(c: Control) -> void:
	var esc: InputEventAction = InputEventAction.new()
	esc.action = "fish_back"
	esc.pressed = true
	c._unhandled_input(esc)


func _all(n: Node, out: Array = []) -> Array:
	out.append(n)
	for c: Node in n.get_children():
		_all(c, out)
	return out


func _says(t: Node, words: String) -> bool:
	return _all(t).any(func(n: Node) -> bool: return n is Label and (n as Label).text.contains(words))


func _count(t: Node, words: String) -> int:
	return _all(t).filter(func(n: Node) -> bool: return n is Label and (n as Label).text == words).size()


func _press(t: Node, what: String) -> void:
	for n: Node in _all(t):
		if n is Button and (n as Button).text == what:
			check(not (n as Button).disabled, "%s can be pressed" % what)
			(n as Button).pressed.emit()
			return
	check(false, "%s is there" % what)
