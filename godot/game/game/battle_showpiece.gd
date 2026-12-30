class_name BattleShowpiece
extends RefCounted
## A CHASE SKIN'S STRIKE, STAGED (Kong, 2026-12-29: their "ability animations
## aren't as cool as they used to be"; filmed, the strike was a small dim
## scribble under a full screen of panels, after a big loud portrait). Now the
## panels clear, the sea goes dark round the ship it is for and the view closes
## in on her; the strike (BattleFx.chase_strike) builds, lands and leaves
## something behind; the panels come back with the numbers. A chase skin's
## alone: a plain order stays quick.

const Dive = preload("res://game/battle_stage_dive.gd")

## The colour a skin's fire is, where its card's own colour is duller.
const LIGHTS: Dictionary = { "coelacanth_fossil": Color("#ff7a2e"), "moorish_idol_idol": Color("#ffb23e") }


static func light_of(id: String, col: Color) -> Color:
	return LIGHTS.get(id, col)


## The dark laid on the water (never on the ships), lit in the skin's colour
## round the one it is for.
class Shade:
	extends Node2D
	var at: Vector2
	var col: Color
	var k: float = 0.0

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var far: float = 5200.0
		draw_rect(Rect2(at - Vector2(far, far), Vector2(far, far) * 2.0), Color(0.004, 0.008, 0.02, 0.58 * k))
		var r: Vector2 = Vector2(620, 620.0 * 0.62)
		draw_texture_rect(FxSheet.glow(), Rect2(at - r, r * 2.0), false, Color(col, 0.34 * k))


static func begin(bs: BattleStage, at: Vector2, col: Color, near: float) -> Shade:
	Dive._hush(bs, true)
	bs._fx.blaze(true)
	var sh: Shade = Shade.new()
	sh.at = at
	sh.col = col
	sh.z_index = -1
	sh.set_meta("fight", true)
	bs.sea._world.add_child(sh)
	sh.create_tween().tween_property(sh, "k", 1.0, 0.3)
	var st: Dictionary = Js.obj(bs.sea.stage)
	if not st.is_empty():
		var z: float = float(st["zoom"]) * near
		var mid: Vector2 = at - bs.sea._boat.position
		bs.sea.stage = { "zoom": z, "shift": Vector2(mid.x, mid.y * Chart.GROUND - 90.0) * z, "foe": st.get("foe", bs._enemy_at) }
	return sh


## The panels back, for the numbers.
static func panels(bs: BattleStage) -> void:
	Dive._hush(bs, false)


static func end(bs: BattleStage, sh: Shade) -> void:
	panels(bs)
	bs._frame()
	if is_instance_valid(sh):
		var tw: Tween = sh.create_tween()
		tw.tween_property(sh, "k", 0.0, 0.5)
		tw.tween_callback(sh.queue_free)
		tw.tween_callback(func() -> void:
			if is_instance_valid(bs) and bs._fx != null:
				bs._fx.blaze(false))
