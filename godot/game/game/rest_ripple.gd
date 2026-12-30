class_name RestRipple
extends MultiMeshInstance2D
## THE WATER ROUND A HULL LYING STILL (Kong, 2026-12-29: the idle ripple had
## "no depth ... matching the boat"): ripples that leave her own outline on the
## water and spread from it (fx/rest_ripple.gdshader). One quad a hull, under
## the boats, fading in as she comes to rest and out as she gets under way.
## The outline comes with her wake contact: hx, hy the middle of her at the
## water, hl half her length there, hw half her beam, ha the way she points.

const CAP: int = 96
const OUT: float = 74.0

## id -> { k (0 under way .. 1 at rest), own }
var _by: Dictionary = {}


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
	m.shader = preload("res://game/fx/rest_ripple.gdshader")
	material = m


## Every hull on the water this frame; still: id -> true for those at rest.
func lay(contacts: Array, still: Dictionary, delta: float) -> void:
	var n: int = 0
	var here: Dictionary = {}
	for c: Dictionary in contacts:
		if not c.has("hl"):
			continue
		var id: String = str(c["id"])
		here[id] = true
		if not _by.has(id):
			_by[id] = { "k": 0.0, "own": randf() }
		var r: Dictionary = _by[id]
		var on: bool = still.has(id)
		r["k"] = move_toward(float(r["k"]), 1.0 if on else 0.0, delta * (0.7 if on else 2.2))
		if float(r["k"]) <= 0.0 or n >= CAP:
			continue
		var hl: float = float(c["hl"])
		var hw: float = float(c["hw"])
		# (A bigger hull sends them farther.)
		var out: float = OUT * maxf(1.0, sqrt(hl / 54.0))
		var ang: float = float(c.get("ha", 0.0))
		multimesh.set_instance_transform_2d(n, Transform2D(ang, Vector2((hl + out) * 2.0, (hw + out) * 2.0), 0.0, Vector2(float(c["hx"]), float(c["hy"]))))
		multimesh.set_instance_color(n, Color(float(r["own"]), 0.0, 0.0, float(r["k"])))
		multimesh.set_instance_custom_data(n, Color(hl, hw, ang, out))
		n += 1
	multimesh.visible_instance_count = n
	for id2: String in _by.keys():
		if not here.has(id2):
			_by.erase(id2)
