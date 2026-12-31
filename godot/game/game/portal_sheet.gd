class_name PortalSheet
extends SideMenu
## WHERE TO? (redone 2026-12-28 on the open side): opened by stepping through
## the Home Portal. Everywhere it goes down the side, each a well in its own
## colour; the one picked turns large on the sea, with one button. The house
## opens them (core/portal.gd, 2026-12-31): the five waters, back to where the
## last recall took you from, and later the northern harbour and the bays you
## have finished.

## Sail there: the sea takes the passage.
signal sail(x: float, y: float, accent: Color)

const NORTH: Color = Color("#8fa9c4")
## Where the northern harbour's well opens: the quay the ships tie up at.
var harbor: Vector2 = Vector2.INF
var _busy: bool = false


func _init() -> void:
	heading = "Where to?"
	night = false


func reached(n: int) -> bool:
	return Portal.reaches(session.store, session.uid, n)


## What this water still wants, "" when the way is open.
func wants(t: Dictionary) -> String:
	return "" if reached(int(t["tier"])) else Portal.wants(session.store, session.uid, int(t["tier"]))


## Kinds of fish landed there, of all there are: "12/40".
func _kinds(band: String) -> String:
	var all: Array = Js.list(session.store.save["species"]).filter(func(f: Dictionary) -> bool: return f["habitat"] == band)
	var got: int = all.filter(func(f: Dictionary) -> bool: return session.store.collection_row(session.uid, float(f["id"])) != null).size()
	return "%d/%d" % [got, all.size()]


## Everywhere, as { id, name, accent, to, sub, wants }.
func places() -> Array:
	var out: Array = []
	var db: CaptainStore = session.store
	var house: int = Homestead.tier(Homestead.of(db))
	var at: Dictionary = Portal.back_to(db, session.uid)
	if not at.is_empty():
		out.append({ "id": "back", "name": "Back where you were", "accent": Color(str(Portal.HOME_TO["accent"])), "to": Vector2(float(at["x"]), float(at["y"])), "sub": _where(Vector2(float(at["x"]), float(at["y"]))), "wants": "" })
	for t: Dictionary in Portal.tiers():
		out.append({ "id": int(t["tier"]), "name": str(t["name"]), "accent": Color(str(t["accent"])), "to": Vector2(float(t["to"]["x"]), float(t["to"]["y"])), "sub": "The way is open", "wants": wants(t), "tier": t })
	if not HomeWorks.on():
		return out
	if harbor != Vector2.INF:
		out.append({ "id": "harbor", "name": "The northern harbor", "accent": NORTH, "to": harbor, "sub": "The way is open", "wants": "" if house >= 3 else "Opens with %s" % Portal.house_name(3) })
	for b: Dictionary in Portal.bays(db, session.uid):
		var no: String = "" if house >= 4 else "Opens with %s" % Portal.house_name(4)
		if no == "" and not North.gate_open:
			no = "Seat a raid party first"
		out.append({ "id": str(b["id"]), "name": str(b["name"]), "accent": Color(str(b["sea"][2])), "to": Portal.bay_mouth(b), "sub": "The way is open", "wants": no })
	return out


## The story's own line is long: the list says it short, the sea in full.
static func _short(why: String) -> String:
	return why if why.length() < 34 else "Further into Finn's story"


static func _where(at: Vector2) -> String:
	if North.is_north(at):
		return "Up north"
	return str(Chart.water_at(at).get("name", "Near home"))


func _rest() -> Array:
	return [352, 330]


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	var all: Array = places()
	# Back where they were, else the furthest water it reaches.
	var first: Variant = 1
	for p: Dictionary in all:
		if p["id"] is String and p["id"] == "back":
			first = "back"
			break
		if p.has("tier") and p["wants"] == "":
			first = p["id"]
	var pick: Variant = _picked(all.map(func(p: Dictionary) -> Variant: return p["id"]), first)
	for p: Dictionary in all:
		var id: Variant = p["id"]
		var there: bool = p["wants"] == ""
		var r: Side.Row = _line(box, 104.0, str(pick) == str(id), WellPaint.flat(), str(p["name"]), str(p["sub"]) if there else _short(str(p["wants"])), "", func() -> void: _choose(id))
		WellPaint.on_picture(r.get_meta("pic") as Control, p["accent"], there)
		if str(pick) == str(id):
			_one(v, p)


func _one(v: VBoxContainer, p: Dictionary) -> void:
	var there: bool = p["wants"] == ""
	var pic: TextureRect = Side.picture(v, WellPaint.flat(), get_viewport_rect().size.y * 0.38, get_viewport_rect().size.x - wide - 90.0)
	WellPaint.on_picture(pic, p["accent"], there)
	_title(v, str(p["name"]))
	if there:
		if p.has("tier"):
			Side.numbers(v, [[_kinds(str(p["tier"]["band"])), "Kinds of fish landed"], ["Free", "To sail there"]], 46)
		else:
			_words(v, "Right where you left off." if str(p["id"]) == "back" else "It's free, as often as you like.", 26)
		_field.gap(12, v)
		_button(v, "Sail there", func() -> void: _go(p), _busy)
		return
	_field.gap(10, v)
	if not p.has("tier"):
		_words(v, str(p["wants"]) + ".", 26)
		return
	# All it takes, and what is done of it.
	var n: int = int(p["tier"]["tier"])
	var db: CaptainStore = session.store
	var need: int = Portal.house_for(n)
	var stone: bool = Portal.has_stone_for(n, Js.list(db.save.get("discoveries")))
	if need > 0:
		var up: bool = Homestead.tier(Homestead.of(db)) >= need
		var nm: String = Portal.house_name(need)
		Side.want(v, Skipper.tex(str(Homestead.data()["house"][need]["seaArt"])), "", ("%s is up" if up else "Build %s") % ((nm.substr(0, 1).to_upper() + nm.substr(1)) if up else nm), up, 84.0)
	Side.want(v, Skipper.tex("sea/isle-chest-open.png" if stone else "sea/isle-chest.png"), "", "Its portal stone is found" if stone else "Its portal stone is on an isle there", stone, 84.0)
	var lvl: int = int(Js.num((Rules.data()["zones"]["minLevel"] as Dictionary).get(p["tier"]["band"])))
	if session.level() < lvl:
		Side.climb(v, "Fishing", session.level(), lvl)
	elif not str(p["wants"]).begins_with("Opens with") and not str(p["wants"]).begins_with("Needs"):
		_words(v, str(p["wants"]) + ".", 25)


## p: a place of places(), or a rung of Portal.tiers().
func _go(p: Dictionary) -> void:
	if _busy:
		return
	var to: Vector2 = p["to"] if p["to"] is Vector2 else Vector2(float(p["to"]["x"]), float(p["to"]["y"]))
	if str(p.get("id", "")) == "back":
		_busy = true
		var r: Variant = await session.act("goBack", [])
		_busy = false
		if not is_inside_tree() or _refused(r):
			_paint()
			return
		session.persist()
	sail.emit(to.x, to.y, p["accent"] if p["accent"] is Color else Color(str(p["accent"])))
	close()
