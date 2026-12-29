class_name TavernRoom
extends SideMenu
## THE TAVERN (Godot port of /tavern, the social room; core/tavern.gd), the
## room with other captains in it, and it is a room (game/tavern_floor.gd):
##   THE TABLES  three snatches of the room's talk, turning over on the hour
##               (how the game teaches itself: nobody is talking to you)
##   THE BAR     the nine regulars and where you stand with them, read only:
##               rapport moves by pulling alongside them
##   YOUR TABLE  the Charter's captains, who is aboard now, and their papers
## The web's daily tot and races are gone with the port's cuts.

## The talk already heard, by its first line (said line by line only once).
var heard: Dictionary = {}
## Who is being listened to: ["talk", 0], ["folk", id] or ["crew", key].
var at: Array = ["talk", 0]
var _floor: TavernFloor = null


func _init() -> void:
	heading = "The Tavern"


func _paint() -> void:
	if _field == null or not is_inside_tree() or Motion.closing(self):
		return
	_field.visible = false
	for c: Node in _right.get_children():
		_right.remove_child(c)
		c.queue_free()
	if _floor != null:
		_floor.queue_free()
	_floor = TavernFloor.new(self)
	add_child(_floor)
	move_child(_floor, _right.get_index())
	_top_bar()
	_floor.show_pick(at)


func pick(key: Array) -> void:
	at = key
	_floor.show_pick(at)


## Who sits at your table, { key, name, face, here }: the Charter's captains,
## or only you.
func crew() -> Array:
	var ch: Charter = session.charter
	var berths: Array = Js.list(ch.data.get("berths")) if ch != null else []
	if berths.size() <= 1:
		return [{ "key": "you", "name": "Just you", "face": _look(Skipper.look_of(session.profile())), "here": true }]
	return berths.map(func(b: Dictionary) -> Dictionary:
		return { "key": str(b["key"]), "name": str(b.get("name", "?")), "face": _look(Js.obj(b.get("look"))), "here": ch.sessions.has(b["key"]) })


## One of two at a table, turned to the other.
static func _turned(face: Dictionary, side: int) -> Dictionary:
	return face.merged({ "mirrored": side == 0 }, true)


static func _water(zone: String) -> String:
	return str(Finn.WATER_NAMES.get(zone, "Open water")).replace("The ", "the ")


static func _look(l: Dictionary) -> Dictionary:
	return { "characterColor": str(Js.nz(l.get("color"), "default")), "hat": l.get("hat") }


func _papers(ch: Charter, key: String) -> void:
	var log: CaptainsLog = CaptainsLog.for_berth(ch, key)
	if log != null:
		add_child(log)
