class_name DropRipple
extends MultiMeshInstance2D
## WHAT A SMALL THING DOES TO THE WATER (Kong, 2026-12-30: the hook's ripple
## "doesn't fit", an old effect): rings from the one point where a line, a
## nibble or a caught fish broke the surface, painted as the water round a hull
## at rest is (RestRipple), and standing up off it: swells with a height, seen
## from the boat's low angle, lit behind and shaded before (fx/drop_ripple.gdshader).
## One layer for the whole sea, under the boats; SeaField.drop() adds to it.

const CAP: int = 64

## Each: at, how far it runs (world px), its life, its strength, its age, own.
var _live: Array = []


func _ready() -> void:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(1, 1)
	mm.mesh = q
	mm.instance_count = CAP
	mm.visible_instance_count = 0
	multimesh = mm
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = preload("res://game/fx/drop_ripple.gdshader")
	material = m


func add(at: Vector2, grow: float, life: float, strength: float) -> void:
	if _live.size() >= CAP:
		_live.pop_front()
	_live.append({ "at": at, "grow": grow, "life": life, "k": strength, "t": 0.0, "own": randf() })


func step(delta: float) -> void:
	for r: Dictionary in _live:
		r["t"] = float(r["t"]) + delta
	_live = _live.filter(func(r: Dictionary) -> bool: return float(r["t"]) < float(r["life"]))
	for i: int in _live.size():
		var r: Dictionary = _live[i]
		var side: float = float(r["grow"]) * 2.3
		multimesh.set_instance_transform_2d(i, Transform2D(0.0, Vector2(side, side), 0.0, r["at"]))
		multimesh.set_instance_color(i, Color(float(r["own"]), 0.0, 0.0, clampf(float(r["k"]), 0.0, 1.0)))
		multimesh.set_instance_custom_data(i, Color(float(r["grow"]), float(r["t"]) / float(r["life"]), 0.0, 0.0))
	multimesh.visible_instance_count = _live.size()
