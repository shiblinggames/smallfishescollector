class_name FxSheet
extends RefCounted
## THE BATTLE'S PARTICLES (Godot port, 2026-10-04). Every effect a fight draws
## (BattleFx) and everything a ship wears (HullAura) is built from these
## particle shapes, drawn in code: soft glows, embers, four-point sparks,
## smoke and mist puffs, ice slivers, droplets, rings. NO painted art: Kong
## turned down painted effect sprites and object art on the ships ("a lot of
## things can just be particle effects").

## What is light (drawn added, on a light layer).
const LIGHT: Array = ["flame", "ember", "spark", "flash", "fireball", "ward", "plus", "chevron", "ring", "bubble", "crack", "tick", "hex", "cross"]

## Each status's colour and shape: the same colour as its chip on the unit
## frame, a shape that says what it is (a crosshair for Marked, chevrons down
## for Weakened, cracks for Feeble, bubbles for Corroded, a slow ripple for
## Slowed, crossed-out guns for Silenced, chevrons up for Enraged, plus signs
## for Mending, hex glints for Fortified, an ink swirl for Blinded, a closing
## ring for Narrowed).
const STATUS: Dictionary = {
	"marked": [Color(1.0, 0.27, 0.25), "tick"],
	"weaken": [Color(0.72, 0.62, 0.95), "chevron"],
	"feeble": [Color(1.0, 0.62, 0.3), "crack"],
	"corrode": [Color(0.78, 1.0, 0.22), "bubble"],
	"slowed": [Color(0.45, 0.68, 1.0), "ring"],
	"silence": [Color(0.78, 0.45, 1.0), "cross"],
	"enrage": [Color(1.0, 0.45, 0.15), "chevron"],
	"regen": [Color(0.4, 1.0, 0.62), "plus"],
	"fortify": [Color(0.75, 0.9, 1.0), "hex"],
	"blinded": [Color(0.62, 0.52, 0.85), "ember"],
	"narrowed": [Color(0.62, 0.52, 0.85), "ring"],
}


static func status_color(id: String) -> Color:
	return STATUS[id][0] if STATUS.has(id) else Color(1.0, 0.6, 0.5)

static var _glow: Texture2D


static func glow() -> Texture2D:
	if _glow == null:
		_glow = Glow.radial(128, Color.WHITE)
	return _glow


## THE BRUSH (2026-12-29; Kong: "make sure ... all the visuals match"): every
## line in a fight is one stroke of it, soft at its edges and running out to
## nothing at its ends, as the painted water's own strokes do. Never a bare
## draw_arc or draw_line: a compass-drawn circle sat on the sea like a diagram.
static func ribbon(on: CanvasItem, pts: PackedVector2Array, w: PackedFloat32Array, col: Color) -> void:
	var n: int = pts.size()
	if n < 2 or col.a <= 0.003:
		return
	var vs: PackedVector2Array = PackedVector2Array()
	var cs: PackedColorArray = PackedColorArray()
	var ix: PackedInt32Array = PackedInt32Array()
	var clear: Color = Color(col, 0.0)
	for i: int in n:
		var t: Vector2 = pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
		var nn: Vector2 = t.orthogonal().normalized() * w[i] * 0.5
		var soft: Vector2 = nn + nn.normalized() * 1.2
		vs.append_array([pts[i] - soft, pts[i] - nn * 0.55, pts[i] + nn * 0.55, pts[i] + soft])
		cs.append_array([clear, col, col, clear])
		if i > 0:
			var b: int = i * 4
			for r: int in 3:
				ix.append_array([b - 4 + r, b - 3 + r, b + r, b - 3 + r, b + 1 + r, b + r])
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), ix, vs, cs)


## A straight stroke, thick at `a` and gone at `b` (a spark, a drop, a shard's
## streak); `both` tapers it at each end.
static func stroke(on: CanvasItem, a: Vector2, b: Vector2, w: float, col: Color, both: bool = false) -> void:
	if both:
		ribbon(on, PackedVector2Array([a, a.lerp(b, 0.3), a.lerp(b, 0.7), b]), PackedFloat32Array([0.0, w, w, 0.0]), col)
	else:
		ribbon(on, PackedVector2Array([a, a.lerp(b, 0.12), b]), PackedFloat32Array([w * 0.5, w, 0.0]), col)


## Part of a ring, one stroke from a0 to a1, thin at each end.
static func arc(on: CanvasItem, c: Vector2, r: float, a0: float, a1: float, w: float, col: Color) -> void:
	var n: int = clampi(int(absf(a1 - a0) * r / 14.0), 6, 48)
	var pts: PackedVector2Array = PackedVector2Array()
	var ws: PackedFloat32Array = PackedFloat32Array()
	for j: int in n + 1:
		var f: float = float(j) / n
		pts.append(c + Vector2.from_angle(lerpf(a0, a1, f)) * r)
		ws.append(w * minf(1.0, sin(f * PI) * 2.2))
	ribbon(on, pts, ws, col)


static func _h(n: float) -> float:
	return fposmod(sin(n * 127.1 + 11.7) * 43758.5453, 1.0)


## A ring brushed round in a few strokes, each its own length and weight, with
## gaps between them. `seed` keeps its strokes the same from frame to frame.
static func brush_ring(on: CanvasItem, c: Vector2, r: float, w: float, col: Color, seed: float = 0.0, turn: float = 0.0) -> void:
	if r < 1.0 or col.a <= 0.003:
		return
	var n: int = 5 if r < 40.0 else 7
	for k: int in n:
		var h: float = _h(seed + k * 3.17)
		var h2: float = _h(seed + k * 5.91 + 40.0)
		var a0: float = turn + TAU * (k + h * 0.35) / n
		var span: float = TAU / n * lerpf(0.72, 1.12, h2)
		var rr: float = r * lerpf(0.965, 1.035, h)
		var ww: float = w * lerpf(0.55, 1.35, h2)
		var pts: PackedVector2Array = PackedVector2Array()
		var ws: PackedFloat32Array = PackedFloat32Array()
		for j: int in 11:
			var f: float = j / 10.0
			pts.append(c + Vector2.from_angle(a0 + span * f) * rr * (1.0 + 0.012 * sin(f * 5.0 + h * 9.0)))
			ws.append(ww * pow(sin(f * PI), 0.6))
		ribbon(on, pts, ws, Color(col, col.a * lerpf(0.65, 1.0, h)))


## SMOKE as the clouds and the islands are painted: a billow of round lobes, lit
## from above, its shade a second flat tone, its edge a brush's and not a blur.
## Three of them, made once in code.
static var _puffs: Array = []


static func puff(k: int) -> Texture2D:
	if _puffs.is_empty():
		for v: int in 3:
			_puffs.append(_billow(v))
	return _puffs[posmod(k, 3)]


static func _billow(v: int) -> Texture2D:
	const N: int = 72
	var lobes: Array = [[Vector2.ZERO, 0.56]]
	for j: int in 8:
		var h: float = _h(v * 17.0 + j)
		lobes.append([Vector2.from_angle(TAU * (j + h * 0.5) / 8.0) * lerpf(0.42, 0.56, h), lerpf(0.24, 0.4, _h(v * 31.0 + j * 2.0))])
	var im: Image = Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y: int in N:
		for x: int in N:
			var p: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.5)) / N * 2.0 - Vector2.ONE
			var d: float = -1.0
			var lit: float = -1.0
			for l: Array in lobes:
				var r: float = l[1]
				d = maxf(d, r - p.distance_to(l[0]))
				lit = maxf(lit, r - p.distance_to((l[0] as Vector2) + Vector2(-0.1, -0.2)))
			var tone: float = lerpf(0.7, 1.0, smoothstep(-0.02, 0.1, lit))
			im.set_pixel(x, y, Color(tone, tone, tone * 1.02, smoothstep(0.0, 0.13, d)))
	# (Drawn far smaller than it is made: without its smaller copies it breaks
	# up into crumbs.)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


## One particle, `w` px across, centred at `at` in a standing space (y
## un-squashed by 1/ground; 1.0 for a plain canvas), turned `rot`, coloured
## `c`. Leaves the canvas transform as `rest`.
static func draw(on: CanvasItem, k: String, at: Vector2, w: float, rot: float, c: Color, ground: float, rest: Transform2D, _flip: bool = false) -> void:
	if c.a <= 0.003 or w <= 0.5:
		return
	var m: Transform2D = Transform2D(0.0, Vector2(1.0, 1.0 / ground), 0.0, Vector2.ZERO) * Transform2D(rot, Vector2.ONE, 0.0, at)
	on.draw_set_transform_matrix(m)
	var g: Texture2D = glow()
	var h: float = w / 2.0
	match k:
		"flame":
			# A tongue of fire: a tall soft glow, a hotter core low in it.
			on.draw_texture_rect(g, Rect2(-h * 0.55, -h * 1.1, w * 0.55, w * 1.1), false, c)
			on.draw_texture_rect(g, Rect2(-h * 0.25, -h * 0.35, w * 0.25, w * 0.5), false, Color(1.0, 0.95, 0.8, c.a))
		"ember":
			on.draw_texture_rect(g, Rect2(-h, -h, w, w), false, Color(c, c.a * 0.7))
			on.draw_circle(Vector2.ZERO, maxf(1.0, w * 0.1), Color(c.lightened(0.5), c.a))
		"spark":
			on.draw_texture_rect(g, Rect2(-h * 0.6, -h * 0.6, w * 0.6, w * 0.6), false, Color(c, c.a * 0.6))
			var l: float = h * 0.8
			stroke(on, Vector2(-l, 0), Vector2(l, 0), maxf(2.0, w * 0.1), c, true)
			stroke(on, Vector2(0, -l), Vector2(0, l), maxf(2.0, w * 0.1), c, true)
		"flash", "fireball":
			on.draw_texture_rect(g, Rect2(-h, -h, w, w), false, c)
			on.draw_texture_rect(g, Rect2(-h * 0.28, -h * 0.28, w * 0.28, w * 0.28), false, Color(1, 1, 1, c.a * 0.85))
		"ward":
			brush_ring(on, Vector2.ZERO, h * 0.9, maxf(3.0, w * 0.04), c, 7.0)
		"ice":
			# A sliver: a long thin diamond, a bright edge.
			var pts: PackedVector2Array = PackedVector2Array([Vector2(0, -h), Vector2(h * 0.22, 0), Vector2(0, h * 0.4), Vector2(-h * 0.22, 0)])
			on.draw_colored_polygon(pts, c)
			stroke(on, Vector2(0, h * 0.4), Vector2(0, -h), maxf(1.5, w * 0.08), Color(1, 1, 1, c.a * 0.7))
		"plus":
			on.draw_texture_rect(g, Rect2(-h * 0.7, -h * 0.7, w * 0.7, w * 0.7), false, Color(c, c.a * 0.35))
			# (Blunt, so it reads as a plus and not a star.)
			var pw: float = maxf(3.0, w * 0.18)
			var both: PackedFloat32Array = PackedFloat32Array([pw * 0.8, pw])
			ribbon(on, PackedVector2Array([Vector2(-h * 0.55, 0), Vector2(h * 0.55, 0)]), both, c)
			ribbon(on, PackedVector2Array([Vector2(0, -h * 0.55), Vector2(0, h * 0.55)]), both, c)
		"chevron":
			# Pointing down (turn it PI to point up).
			stroke(on, Vector2(0, h * 0.35), Vector2(-h * 0.75, -h * 0.3), maxf(3.0, w * 0.2), c)
			stroke(on, Vector2(0, h * 0.35), Vector2(h * 0.75, -h * 0.3), maxf(3.0, w * 0.2), c)
		"ring":
			brush_ring(on, Vector2.ZERO, h * 0.85, clampf(w * 0.09, 3.0, 9.0), c, 3.0)
		"bubble":
			on.draw_circle(Vector2.ZERO, h * 0.8, Color(c, c.a * 0.18))
			# Lit along one side, not ringed.
			arc(on, Vector2.ZERO, h * 0.7, PI * 0.95, PI * 1.75, maxf(2.0, w * 0.13), Color(c.lightened(0.4), c.a))
			arc(on, Vector2.ZERO, h * 0.7, PI * 0.15, PI * 0.6, maxf(1.5, w * 0.08), Color(c, c.a * 0.7))
		"crack":
			# A jagged split (its zigzag set by where it is).
			var pts2: PackedVector2Array = PackedVector2Array()
			for j2: int in 6:
				var f: float = j2 / 5.0
				pts2.append(Vector2(-h + f * w, (h * 0.35) * (1.0 if j2 % 2 == 0 else -1.0) * (0.5 + 0.5 * absf(sin(at.x * 0.37 + j2)))))
			var lw: float = maxf(2.0, w * 0.1)
			ribbon(on, pts2, PackedFloat32Array([0.0, lw, lw * 0.7, lw, lw * 0.5, 0.0]), c)
		"tick":
			stroke(on, Vector2(0, h * 0.6), Vector2(0, -h * 0.6), maxf(3.0, w * 0.24), c, true)
		"hex":
			var hx: PackedVector2Array = PackedVector2Array()
			for j3: int in 6:
				hx.append(Vector2.from_angle(TAU * j3 / 6.0 + PI / 6.0) * h * 0.72)
			# A flat scale of the shield, lit along its head.
			on.draw_colored_polygon(hx, Color(c, c.a * 0.45))
			stroke(on, hx[3], hx[4], maxf(2.0, w * 0.12), Color(c.lightened(0.45), c.a), true)
			stroke(on, hx[4], hx[5], maxf(2.0, w * 0.12), Color(c.lightened(0.45), c.a), true)
		"cross":
			stroke(on, Vector2(-h, -h) * 0.65, Vector2(h, h) * 0.65, maxf(3.0, w * 0.2), c, true)
			stroke(on, Vector2(h, -h) * 0.65, Vector2(-h, h) * 0.65, maxf(3.0, w * 0.2), c, true)
		"splash":
			# Spray thrown up in a fan, each drop a flick of the brush.
			for j: int in 5:
				var a: float = -PI / 2.0 + (j - 2) * 0.35
				stroke(on, Vector2.from_angle(a) * h * 0.85, Vector2.from_angle(a) * h * 0.3, maxf(2.0, w * 0.1), c)
		"smoke":
			on.draw_texture_rect(puff(int(absf(at.x))), Rect2(-h * 0.85, -h * 0.85, w * 0.85, w * 0.85), false, Color(c, c.a * 0.8))
		_:
			# Smoke, mist, frost: a soft puff.
			on.draw_texture_rect(g, Rect2(-h, -h, w, w), false, c)
	on.draw_set_transform_matrix(rest)
