class_name HomeRounds
extends RefCounted
## THE ROUNDS PAGE of the Homestead (core/rounds.gd): what is waiting at home, a
## line for each chore (a press leaves one out, or takes it back in), and the one
## button that does the lot, with what came of it.

const CHORES: Array = [
	["haul", "Trawls", "perk_net.png", "Brings in what they caught"],
	["send", "Crew with nothing to do", "refit_speed.png", "Sends them on the same trip again"],
	["garden", "The garden", "home_garden.png", "Picks your bait"],
	["bunks", "Training", "crew/bunk-3.png", "Wakes whoever has finished"],
	["savings", "Savings", "home_coin.png", "Takes them out when they're done"],
	["boosts", "Boosts", "boost_stew.png", "Sets your last ones going again"],
]

var room: HomesteadRoom
## What the last one came to: [picture, words].
var _told: Array = []


static func _there(k: String, n: int) -> String:
	if n <= 0:
		return "Nothing now"
	match k:
		"haul": return "%d to bring in" % n
		"send": return "%d to send" % n
		"garden": return "Bait's ready"
		"bunks": return "%d finished" % n
		"savings": return "Ready"
	return "%d to start" % n


func fill(box: VBoxContainer, v: VBoxContainer) -> void:
	var db: CaptainStore = room.session.store
	var uid: String = room.session.uid
	var w: Dictionary = Rounds.waiting(db, uid)
	var no: Array = Rounds.skips(db, uid)
	room._head(box, "Waiting at home")
	for o: Array in CHORES:
		var k: String = o[0]
		var out: bool = no.has(k)
		var r: Side.Row = room._line(box, 88.0, false, Skipper.tex(o[2]), o[1], o[3], "Left out" if out else _there(k, int(w[k])), func() -> void: room._act("skipRound", [k]))
		r.tooltip_text = "Press to put it back in." if out else "Press to leave this one out."
		if out:
			r.modulate.a = 0.5
	room._field.gap(8, box)
	room._says(box, "Press one to leave it out. Voyages wait for you, so you can hear how they went, and savings only go back in when you say so.")
	if HomeWorks.has(db, "steward"):
		room._says(box, "Your steward does all of this every sunrise, apart from the savings and the boosts.")
	room._picture(v, Skipper.tex("set_bell.png"), 0.26)
	room._title(v, "Do the rounds")
	if Rounds.due(db, uid):
		var n: int = CHORES.filter(func(o: Array) -> bool: return int(w[o[0]]) > 0 and not no.has(o[0])).size()
		room._words(v, "One thing's waiting for you." if n == 1 else "%d things are waiting for you." % n, 28)
		room._field.gap(8, v)
		room._button(v, "Do it all", _go)
	elif _told.is_empty():
		room._words(v, "It's all done. Nice and quiet around here.", 28)
	if not _told.is_empty():
		room._field.gap(10, v)
		for t: Array in _told:
			var row: HBoxContainer = room._row(v, 12)
			Side.picture(row, Skipper.tex(t[0]), 46.0, 56.0)
			Side.word(row, t[1], 27, Side.ink(true), true).size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _go() -> void:
	var r: Variant = await room._act("doRounds", [], true)
	if r is Dictionary and (r as Dictionary).has("ok") and room.is_inside_tree():
		_told = told(r)
		room._paint()


## What a round came to, a line for each kind of thing.
static func told(r: Dictionary) -> Array:
	var out: Array = []
	var coin: float = Js.num(r["coin"])
	if coin > 0.0:
		out.append(["home_coin.png", "+%s ⟡%s" % [Js.thousands(coin), ", %s of it interest" % Js.thousands(Js.num(r["interest"])) if Js.num(r["interest"]) > 0.0 else ""]])
	if Js.num(r["xp"]) > 0.0:
		out.append(["perk_net.png", "+%s Fishing XP" % Js.thousands(Js.num(r["xp"]))])
	if Js.num(r["timber"]) > 0.0:
		out.append(["goods_timber.png", "+%d timber" % int(r["timber"])])
	if Js.num(r["worms"]) > 0.0:
		out.append(["home_garden.png", "+%d worms%s" % [int(r["worms"]), " and %d Night Crawlers" % int(r["crawlers"]) if Js.num(r["crawlers"]) > 0.0 else ""]])
	var up: Array = Js.list(r["trained"])
	if up.size() == 1:
		out.append(["crew/bunk-3.png", "%s finished training%s" % [up[0]["name"], ", now level %d" % int(up[0]["level"]) if up[0]["up"] else ""]])
	elif not up.is_empty():
		out.append(["crew/bunk-3.png", "%d of your crew finished training" % up.size()])
	if Js.num(r["sent"]) > 0.0:
		out.append(["refit_speed.png", "1 trip is out again" if int(r["sent"]) == 1 else "%d trips are out again" % int(r["sent"])])
	if not Js.list(r["boosts"]).is_empty():
		out.append(["boost_stew.png", " and ".join(PackedStringArray(Js.list(r["boosts"]).map(func(s: String) -> String: return str(HomeBoosts.kinds()[s]["name"])))) + (" is on" if Js.list(r["boosts"]).size() == 1 else " are on")])
	return out
