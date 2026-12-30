class_name SeamLights
extends Node2D
## THE LIGHTS ON THE SEAM (Kong, 2026-12-30: "I don't think we need the arch.
## Maybe like lights or something to separate?"): small lantern buoys riding the
## line where the two seas meet (North.buoys), so it is seen from far off and
## glows at night. A hull shoulders them gently aside; and as she crosses, the
## nearest flare up and it runs out along the line. Nothing to steer round.

const WARM: Color = Color(1.0, 0.70, 0.34)
const TALL: float = 104.0
## Shares of the picture's height: where the water meets it, and its lantern.
const CUT: float = 0.80
const LAMP_AT: float = 0.23

## { at, node, bob (what rides the swell), lamp, pool, off (pushed aside), ph }
var _all: Array = []
var _t: float = 0.0
var _flare_t: float = 99.0
var _flare_at: Vector2 = Vector2.ZERO


## On the world itself, one by one, so each sorts with the boats round it.
func build(world: Node2D) -> void:
	var tex: Texture2D = Skipper.tex("sea/seam-buoy.png")
	if tex == null:
		return
	var add: CanvasItemMaterial = CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	var k: float = TALL / float(tex.get_height())
	for at: Vector2 in North.buoys():
		var h: Node2D = Node2D.new()
		h.position = at
		world.add_child(h)
		var pool: Sprite2D = _glow(Vector2.ZERO, 300.0, add)
		h.add_child(pool)
		var up: Node2D = Node2D.new()
		up.scale = Vector2(1.0, 1.0 / Chart.GROUND)
		h.add_child(up)
		var s: Sprite2D = Sprite2D.new()
		s.texture = tex
		s.scale = Vector2(k, k)
		s.position = Vector2(0, TALL * (0.5 - CUT))
		var ph: float = fposmod(at.x * 0.0137, 6.28)
		s.material = Skipper.afloat_mat("res://game/fx/waterline.gdshader", s, CUT, 0.19, ph)
		up.add_child(Skipper.collar_of(s, CUT, 0.19, ph))
		up.add_child(s)
		var lamp: Sprite2D = _glow(Vector2(0, TALL * (LAMP_AT - CUT)), 86.0, add)
		up.add_child(lamp)
		_all.append({ "at": at, "node": h, "bob": up, "lamp": lamp, "pool": pool, "off": Vector2.ZERO, "ph": ph })


func _glow(at: Vector2, wide: float, mat: Material) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.texture = Glow.radial(64, Color.WHITE)
	s.scale = Vector2.ONE * wide / 64.0
	s.position = at
	s.material = mat
	return s


## She has crossed here: the lights answer, nearest first.
func flare(at: Vector2) -> void:
	_flare_t = 0.0
	_flare_at = at


## cam and half: what is on the screen. Each lamp breathes by itself.
func step(delta: float, cam: Vector2, half: Vector2, boat: Vector2, room: float, dark: float) -> void:
	_t += delta
	_flare_t += delta
	for b: Dictionary in _all:
		var at: Vector2 = b["at"]
		var n: Node2D = b["node"]
		n.visible = absf(at.x - cam.x) < half.x + 260.0 and absf(at.y - cam.y) < half.y + 360.0
		if not n.visible:
			continue
		var ph: float = b["ph"]
		var away: Vector2 = at - boat
		var push: Vector2 = Vector2.ZERO
		if away.length() < room:
			push = (away.normalized() if away.length() > 1.0 else Vector2.RIGHT) * (room - away.length())
		b["off"] = (b["off"] as Vector2).lerp(push, 1.0 - exp(-delta * (7.0 if push != Vector2.ZERO else 1.1)))
		n.position = at + b["off"] + Vector2(sin(_t * 0.23 + ph) * 9.0, 0.0)
		var up: Node2D = b["bob"]
		up.position.y = sin(_t * 1.1 + ph) * 2.6
		up.rotation = sin(_t * 0.8 + ph * 1.7) * 0.055 + clampf((b["off"] as Vector2).x * 0.0022, -0.2, 0.2)
		var since: float = _flare_t - at.distance_to(_flare_at) / 2600.0
		var burst: float = smoothstep(0.0, 0.18, since) * exp(-maxf(since, 0.0) * 1.6)
		var lit: float = (0.90 + 0.07 * sin(_t * 2.3 + ph) + 0.03 * sin(_t * 7.1 + ph * 3.0))
		(b["lamp"] as Sprite2D).modulate = Color(WARM, minf(1.0, (0.22 + 0.48 * dark) * lit + burst * 0.8))
		(b["lamp"] as Sprite2D).scale = Vector2.ONE * (86.0 + 50.0 * dark + 90.0 * burst) / 64.0
		(b["pool"] as Sprite2D).modulate = Color(WARM, minf(0.6, 0.22 * dark * lit + burst * 0.34))


## Where the lamps stand on the water now, for its own reflections (night).
func on_water() -> Array:
	return _all.filter(func(b: Dictionary) -> bool: return (b["node"] as Node2D).visible).map(func(b: Dictionary) -> Vector2: return (b["node"] as Node2D).position)
