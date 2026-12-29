class_name PortalWell
extends Node2D
## THE HOMESTEAD PORTAL ON THE WATER (Godot port of the portal ring and
## PortalName in app/(app)/sea/SeaMap.tsx, the rest of the sea, stage 5): a
## well off the Homestead (WellPaint), the colour of the furthest water it
## reaches, that wakes when the boat sits in its mouth. Dead water (still,
## grey) until it can take you anywhere, and its board says what it wants.

var tier: int = 1
## Can it take you anywhere? (a stone opened, or a rung above the first)
var live: bool = false
## The boat is in the mouth: the water gathers.
var gather: bool = false
var lift: Color = Color.WHITE
var _water: WellPaint
var _board: Node2D
var _name: Label
var _line: Label
var _hint: Label


func _ready() -> void:
	position = Vector2(float(Portal.AT["x"]), float(Portal.AT["y"]))
	z_index = -1
	_water = WellPaint.new(float(Portal.AT["r"]), Chart.sea_at(position, 0.0)[1], _accent(), live)
	_water.add_to_group("wells")
	add_child(_water)
	_board = Node2D.new()
	_board.scale = Vector2(1.0, 1.0 / Chart.GROUND)
	_board.position = Vector2(0, float(Portal.AT["r"]) * 1.1)
	_board.z_index = 6
	add_child(_board)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	_board.add_child(v)
	_name = Kit.lift(Kit.text(v, "Home Portal", "title", Kit.SEA_INK))
	_line = Kit.lift(Kit.text(v, "", "body_strong", Kit.INK_2))
	_hint = Kit.lift(Kit.text(v, "There is one in the cache chest out in the Shallows.", "small", Color(0.77, 0.84, 0.89, 0.66)))
	for l: Label in [_name, _line, _hint]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.resized.connect(func() -> void: v.position = Vector2(-v.size.x / 2.0, 0))
	refresh()


func refresh() -> void:
	var t: Dictionary = Portal.tier_def(tier)
	_water.tint(_accent(), live)
	_name.modulate.a = 1.0 if live else 0.75
	_line.text = ("Reaches %s" % t.get("name", "the Shallows")) if live else "Still water. It wants a portal stone."
	_hint.visible = not live


func _accent() -> Color:
	return Color(str(Portal.tier_def(tier).get("accent", "#7fc8de")))


func _process(delta: float) -> void:
	_board.modulate = lift
	if live:
		_water.turn(delta, gather)
