class_name HomeTrips
extends RefCounted
## THE CREW'S TRIPS ON ONE PAGE (core/trips.gd): the voyage and every water, who
## is out, what is home, and one press to bring it in or send them again. In the
## Homestead (its Trips page), and from anywhere at sea with the Boathouse
## (TripsMenu). Choosing who goes is still the Trawl Harbor's and the voyage
## board's own page, opened over this one.

var room: SideMenu
var _busy: bool = false


func _db() -> CaptainStore:
	return room.session.store


## How many trips have something to bring in.
func ready() -> int:
	return _rows().filter(func(r: Dictionary) -> bool: return r["ready"]).size()


## Each as { id, kind, name, tex, ready, home, out, n, ends, again, sub, right, can }.
func _rows() -> Array:
	var db: CaptainStore = _db()
	var uid: String = room.session.uid
	var out: Array = []
	var last: String = Trips.last_route(db)
	var v: Dictionary = Voyages.out(db)
	var d: Dictionary = Voyages.due_of(v) if not v.is_empty() else {}
	var on: String = str(v["route"]) if not v.is_empty() else (last if last != "" else "coastal")
	out.append(_row("voyage", "voyage", "Voyage", VoyageBoard._mark(on), d, v.get("again") == true, float(v.get("duration_ms", 0.0)),
		str(Voyages.route(on)["name"]) if not v.is_empty() else "Nobody out", v.is_empty() and last != ""))
	var st: Dictionary = Trawls.state(db, uid)
	for z: Dictionary in st["zones"]:
		if not z["unlocked"] or int(st["unlockedSlots"]) == 0:
			continue
		var t: Dictionary = Js.obj(z["trawl"])
		var who: float = Trips.last_hand(db, str(z["key"]))
		var td: Dictionary = { "n": t["hauls"], "home": t["home"], "ends": t["endsMs"] } if not t.is_empty() else {}
		out.append(_row(str(z["key"]), "trawl", str(z["label"]), TrawlHarbor._isle(str(z["key"])), td, t.get("again") == true, float(t.get("runMs", 0.0)),
			str(t["crew"]["name"]) if not t.is_empty() else "Nobody out",
			t.is_empty() and Js.list(st["freeCrew"]).any(func(c: Dictionary) -> bool: return float(c["id"]) == who)))
	return out


func _row(id: String, kind: String, name: String, tex: Texture2D, d: Dictionary, again: bool, run: float, sub: String, can: bool) -> Dictionary:
	var n: int = int(d.get("n", 0))
	var right: String = ""
	if n > 0:
		right = "Bring in" if n == 1 else "Bring in %d" % n
	elif not d.is_empty():
		right = VoyageBoard._left(float(d["ends"]) - Clock.now_ms())
	return { "id": id, "kind": kind, "name": name, "tex": tex, "ready": n > 0, "home": d.get("home", false), "out": not d.is_empty(), "n": n, "ends": float(d.get("ends", 0.0)), "run": run, "again": again, "sub": sub, "right": right, "can": can }


func fill(box: VBoxContainer, v: VBoxContainer) -> void:
	var rows: Array = _rows()
	var first: String = "voyage"
	for r: Dictionary in rows:
		if r["ready"]:
			first = r["id"]
			break
	var pick: String = str(room._picked(rows.map(func(r: Dictionary) -> String: return r["id"]), first))
	for r: Dictionary in rows:
		var id: String = r["id"]
		room._line(box, 92.0, id == pick, r["tex"], r["name"], r["sub"], r["right"], func() -> void: room._choose(id))
		if id == pick:
			_one(v, r)
	if rows.size() == 1:
		room._field.gap(10, box)
		room._says(box, "Trawls start at Fishing %d." % Trawls.UNLOCK_LEVEL)
	# Everything at once.
	var home: int = rows.filter(func(r: Dictionary) -> bool: return r["ready"] and r["kind"] == "trawl").size()
	var idle: int = rows.filter(func(r: Dictionary) -> bool: return r["can"]).size()
	var foot: HBoxContainer = room._row(room._field.pad(18, box))
	foot.alignment = BoxContainer.ALIGNMENT_BEGIN
	if home > 1:
		room._button(foot, "Bring in every trawl", func() -> void: _bring_all(rows))
	if idle > 1 and Trips.again(_db()):
		room._button(foot, "Send everyone again", func() -> void: _again("all", ""))


func _one(v: VBoxContainer, r: Dictionary) -> void:
	# (The picture keeps its place, whatever is said under it.)
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	room._field.gap(40, v)
	room._picture(v, r["tex"], 0.32)
	room._title(v, r["name"])
	var voyage: bool = r["kind"] == "voyage"
	if r["out"]:
		if r["ready"] and voyage:
			room._words(v, "Your crew is home with a tale for you." if r["home"] else "They have a tale for you, and they're already back out.", 26)
		elif r["ready"]:
			room._words(v, "%s is back with the nets full." % r["sub"] if r["home"] else "%s dropped off a haul and went back out." % r["sub"], 26)
		else:
			room._words(v, "%s is out there." % r["sub"] if not voyage else "Your crew sailed %s." % r["sub"], 26)
		if not r["home"]:
			var left: float = r["ends"] - Clock.now_ms()
			Side.Level.on(v, 1.0 - left / maxf(1.0, r["run"]))
			room._words(v, VoyageBoard._back(left), 26)
		room._field.gap(12, v)
		if r["ready"]:
			if voyage:
				room._button(v, "Hear their tale", func() -> void: _over(VoyageBoard.new(), ""))
			else:
				room._button(v, "Bring in the haul" if r["n"] == 1 else "Bring in %d hauls" % r["n"], func() -> void: _bring_all([r]))
		if Trips.alone(_db()):
			room._keep_going(v, r["kind"], "" if voyage else r["id"], r["again"])
		return
	room._words(v, "Nobody is out there.", 26)
	room._field.gap(12, v)
	if Trips.again(_db()) and r["can"]:
		room._button(v, "Send them again", func() -> void: _again(r["kind"], "" if voyage else r["id"]))
	room._button(v, "Choose who goes", func() -> void: _over(VoyageBoard.new() if voyage else TrawlHarbor.new(), "" if voyage else r["id"]), false, Trips.again(_db()) and r["can"])


## The harbour's or the board's own page over this one, on that water.
func _over(m: SideMenu, key: String) -> void:
	m.session = room.session
	if key != "":
		m._picks[m._tab] = key
	m.out_word = "Back"
	m.closed.connect(func() -> void:
		if is_instance_valid(room) and room.is_inside_tree():
			room.visible = true
			room.set_process_unhandled_input(true)
			room._paint())
	room.visible = false
	room.set_process_unhandled_input(false)
	room.get_parent().add_child(m)


func _again(kind: String, key: String) -> void:
	if _busy:
		return
	_busy = true
	var r: Variant = await room.session.act("tripAgain", [kind, key])
	_busy = false
	room.session.persist()
	if not room.is_inside_tree():
		return
	if room._refused(r):
		Sound.slack()
	else:
		Sound.horn()
		room._say("Off they go!" if Js.num(r.get("sent")) < 2.0 else "Off they go, all %d trips!" % int(r["sent"]), SideMenu.GOOD)
	room._paint()


func _bring_all(rows: Array) -> void:
	if _busy:
		return
	_busy = true
	var got: Dictionary = { "xp": 0.0, "coin": 0.0, "timber": 0.0 }
	var bad: Variant = null
	for r: Dictionary in rows:
		if not r["ready"] or r["kind"] != "trawl":
			continue
		var h: Variant = await room.session.act("collectTrawl", [r["id"]])
		if not (h is Dictionary) or h.has("error"):
			bad = h
			continue
		got["xp"] += Js.num(h["xpGained"])
		got["coin"] += Js.num(h["doubloonsGained"])
		got["timber"] += Js.num(h.get("timber"))
	_busy = false
	room.session.persist()
	if not room.is_inside_tree():
		return
	if got["xp"] + got["coin"] <= 0.0 and bad != null:
		room._refused(bad)
		Sound.slack()
	else:
		Sound.chest(true)
		room._say("+%s ⟡, %s Fishing XP%s" % [Js.thousands(got["coin"]), Js.thousands(got["xp"]), " and %d timber" % int(got["timber"]) if got["timber"] > 0.0 else ""], SideMenu.GOOD)
	room._paint()
