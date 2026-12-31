class_name HomeSavings
extends RefCounted
## THE SAVINGS PAGE of the Homestead (core/savings.gd). Nothing in: how long at
## the left, and how much on the sea with exactly what comes back. Something
## in: how long is left, and the way to take it out.

## What the amounts offer, as shares of the most that can go in.
const SHARES: Array[float] = [0.1, 0.25, 0.5, 1.0]

var room: SideMenu
var _n: float = -1.0
## Taking it out early is asked twice.
var _sure: bool = false


func _db() -> CaptainStore:
	return room.session.store


static func _long(term: int) -> String:
	return str(Savings.terms()[term]["name"])


## "6d 4h", then hours and minutes.
static func _to_go(ms: float) -> String:
	var hrs: int = int(ceil(ms / 3600000.0))
	return "%dd %dh" % [hrs / 24, hrs % 24] if hrs > 24 else VoyageBoard._left(ms)


static func _rate(term: int) -> String:
	return "+%s%%" % Js.text(round(float(Savings.terms()[term]["rate"]) * 1000.0) / 10.0)


func fill(box: VBoxContainer, v: VBoxContainer) -> void:
	room._picture(v, Skipper.tex("home_coin.png"), 0.32)
	if Savings.of(_db()).is_empty():
		_sure = false
		_open(box, v)
	else:
		_running(box, v)


func _open(box: VBoxContainer, v: VBoxContainer) -> void:
	var db: CaptainStore = _db()
	var most: float = Savings.cap(db)
	var purse: float = Js.num(room.session.profile().get("doubloons"))
	var pick: int = int(room._picked(range(Savings.terms().size()), 0))
	room._head(box, "How long?")
	for t: int in Savings.terms().size():
		room._line(box, 88.0, t == pick, Skipper.tex("boost_purse.png"), _long(t), str(Savings.terms()[t]["real"]), _rate(t), func() -> void: room._choose(t))
	room._field.gap(10, box)
	room._says(box, "It keeps counting while the game is closed, then waits here for you to claim it. Take it out early and you get all your money back, just none of the interest.")
	if HomeWorks.crewed(db):
		room._says(box, "Your whole crew shares this one.")
	room._title(v, "Put some money away")
	var able: float = minf(most, purse)
	var n: float = able if _n < 0.0 else minf(_n, able)
	if Savings.interest(n, pick) < 1.0:
		room._words(v, "You can put in up to %s ⟡. Come back when you've got some to spare." % Js.thousands(most), 26)
		return
	Side.numbers(v, [["%s ⟡" % Js.thousands(n), "goes in"], ["%s ⟡" % Js.thousands(n + Savings.interest(n, pick)), "comes back"]], 46)
	room._field.gap(8, v)
	var row: HBoxContainer = room._row(v, 8)
	for k: float in SHARES:
		var a: float = floor(most * k)
		var b: Side.Tag = Side.Tag.new(Js.thousands(a), true, true, a != n)
		b.disabled = a > purse
		b.pressed.connect(func() -> void: _much(a))
		row.add_child(b)
	var by: HBoxContainer = room._row(v, 12)
	var field: LineEdit = Side.write(9, "Or type an amount")
	by.add_child(field)
	field.text_submitted.connect(func(x: String) -> void: _much(floor(maxf(0.0, x.replace(",", "").to_float()))))
	room._words(v, "Up to %s ⟡." % Js.thousands(most), 24)
	room._field.gap(6, v)
	room._button(v, "Put in %s ⟡" % Js.thousands(n), func() -> void: _put_in(n, pick))


func _much(n: float) -> void:
	# (Nothing typed is as much as they can.)
	_n = n if n >= 1.0 else -1.0
	Sound.plip()
	room._paint()


func _put_in(n: float, term: int) -> void:
	await room.call("_act", "savingsIn", [n, float(term)], true)


func _running(box: VBoxContainer, v: VBoxContainer) -> void:
	var db: CaptainStore = _db()
	var s: Dictionary = Savings.of(db)
	var up: bool = Savings.done(db)
	var gain: float = float(s["back"]) - float(s["n"])
	room._head(box, "In savings")
	room._line(box, 88.0, true, Skipper.tex("boost_purse.png"), "%s ⟡" % Js.thousands(float(s["n"])), "For %s" % _long(int(s["term"])), "Done" if up else _to_go(Savings.left(db)), func() -> void: pass)
	room._field.gap(10, box)
	if not up:
		room._says(box, "It keeps counting while the game is closed.")
	room._title(v, "Your savings are done!" if up else "Growing nicely")
	Side.numbers(v, [["%s ⟡" % Js.thousands(float(s["n"])), "you put in"], ["+%s ⟡" % Js.thousands(gain), "interest"]], 46)
	room._field.gap(8, v)
	if up:
		room._button(v, "Take out %s ⟡" % Js.thousands(float(s["back"])), func() -> void: _out(false))
		if float(s["n"]) <= Savings.cap(db):
			room._button(v, "Keep the interest, put %s ⟡ back in" % Js.thousands(float(s["n"])), func() -> void: _out(true), false, true)
		return
	Side.Level.on(v, 1.0 - Savings.left(db) / maxf(1.0, float(s["until"]) - float(s["from"])))
	room._field.gap(8, v)
	room._words(v, "%s to go" % _to_go(Savings.left(db)), 28)
	room._button(v, "Lose the interest? Press again" if _sure else "Take it out early", func() -> void:
		if not _sure:
			_sure = true
			Sound.slack()
			room._paint()
			return
		_out(false), false, true)
	# The time on the page keeps up, and it turns over as it ends.
	var tick: Timer = Timer.new()
	tick.wait_time = clampf(Savings.left(db) / 1000.0 + 0.2, 0.5, 20.0)
	tick.one_shot = true
	tick.autostart = true
	tick.timeout.connect(func() -> void: room.call("_again"))
	v.add_child(tick)


func _out(again: bool) -> void:
	_sure = false
	var r: Variant = await room.call("_act", "savingsOut", [again], true)
	if not is_instance_valid(room) or not room.is_inside_tree() or not (r is Dictionary) or not (r as Dictionary).has("ok"):
		return
	room._say("%s ⟡ back in your purse%s." % [Js.thousands(float(r["got"])), ", %s of it interest" % Js.thousands(float(r["interest"])) if r["interest"] > 0.0 else ""] if r.get("again") != true else "%s ⟡ interest, and the rest is back in." % Js.thousands(float(r["interest"])), SideMenu.GOOD)
