class_name Wanderer
extends Node2D
## SOMEONE ON THE WATER (Godot port of the trader hulls in
## app/(app)/sea/SeaMap.tsx, the rest of the sea, stage 4): a hull with its
## skipper, working a beat round a mooring the way traderPos has it (a lap of
## legs with a long sit between them when the rate is positive, a slow circle
## otherwise), and a plate under it with their name and what they are.
##
## The wandering traders, the regulars, Yoon and the buyers are all one of
## these. `info` is the trader as Traders or the sea built it; the look comes
## in the web's keys (characterColor, boatId, hatId) and goes to the Skipper
## in its own.

var info: Dictionary = {}
## What stands under the name, and their colour (a regular's own accent; the
## shop amber for everyone who trades), kept for the talk.
var role: String = ""
var accent: Color = Color(1.0, 0.81, 0.54)
## Dealt with today: the name goes faint and says so.
var done: bool = false:
	set(v):
		done = v
		if _plate != null:
			_paint()
## Undoes the night's dimming on the plate (the sea sets it).
var lift: Color = Color.WHITE
## How dark it is (the sea sets it): their lantern comes up with it.
var night: float = 0.0
var _lamp: PointLight2D
var skipper: Skipper
const SeaName = preload("res://game/sea_name.gd")
var _plate: SeaName
var _facing: float = 1.0
## THE BOAT THEY ARE TALKING WITH (Sea.meet): they stop where they are and turn
## to her while it is set, then ease back to their beat.
var met: Node2D = null
var _astray: bool = false


func _ready() -> void:
	skipper = Skipper.new()
	skipper.water = true
	skipper.scale = Vector2(1.0, 1.0 / Chart.GROUND)
	add_child(skipper)
	var l: Dictionary = info.get("look", {})
	skipper.set_look({
		"color": l.get("characterColor", l.get("color", "default")),
		"boat": l.get("boatId", l.get("boat")),
		"hat": l.get("hatId", l.get("hat")),
		"rodSlug": l.get("rodSlug"), "hook": l.get("hook"),
	})
	var holder: Node2D = Node2D.new()
	holder.scale = Vector2(1.0, 1.0 / Chart.GROUND)
	holder.position = Vector2(-18.0, 62.0 / Chart.GROUND)
	holder.z_index = 5
	add_child(holder)
	_plate = SeaName.new(str(info["name"]), role)
	holder.add_child(_plate)
	_paint()
	_place(true)
	_lamp = PointLight2D.new()
	_lamp.texture = Glow.radial(128, Kit.LAMP, true)
	_lamp.texture_scale = 1.6
	_lamp.color = Kit.LAMP
	_lamp.energy = 0.0
	_lamp.position = Vector2(-20, -60)
	add_child(_lamp)


func _paint() -> void:
	_plate.faint = done
	_plate.say(str(info["name"]), "Traded today" if done else role)


## Their beat's next spot, or where they really are while they talk (false: they
## are not on their beat, and it is dealt with).
func _on_beat(next: Vector2) -> bool:
	if met != null and is_instance_valid(met):
		_astray = true
		if absf(met.position.x - position.x) > 8.0:
			_facing = 1.0 if met.position.x < position.x else -1.0
		skipper.scale.x = _facing
		return false
	if _astray:
		var was: float = position.x
		position = position.move_toward(next, 80.0 * get_process_delta_time())
		if absf(position.x - was) > 0.1:
			_facing = 1.0 if position.x < was else -1.0
		skipper.scale.x = _facing
		_astray = position.distance_to(next) > 1.0
		return false
	return true


func _place(first: bool = false) -> void:
	var at: Dictionary = Folk.drift_pos(float(info["x"]), float(info["y"]), float(info["driftR"]), float(info["driftRate"]), float(info["driftPhase"]), Clock.now_ms() / 1000.0)
	var next: Vector2 = Vector2(float(at["x"]), float(at["y"]))
	if not first and not _on_beat(next):
		return
	var vx: float = next.x - position.x
	# Facing follows the way they are going, and holds while they sit.
	if first:
		_facing = float(at["facing"])
	elif absf(vx) > 0.01:
		_facing = 1.0 if vx < 0.0 else -1.0
	position = next
	skipper.scale.x = _facing


func _process(delta: float) -> void:
	_place()
	_lamp.energy = night * 0.75
	skipper.sway(delta, 1.0 + clampf((position.length() - 1400.0) / 21200.0, 0.0, 1.0) * 1.4)
	_plate.hold(delta, lift)


func near(boat_at: Vector2) -> bool:
	return boat_at.distance_to(position) < Chart.HAIL_RANGE
