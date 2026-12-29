class_name AimMark
extends RefCounted
## THE MARK ON THE AIM BAR (Kong, 2026-12-29: "Instead of changing the skin for
## each boss, change the aim target shape and style instead but maintain that
## green is a hit zone and yellow is the crit zone"). The bar is the same in
## every fight; the green mark is whoever you're shooting at:
##   roundel  anyone at all       arrows  the corsairs
##   shell    Captain Krust       star    the Cartographer's compass
##   jaws     the Gullet          coins   the Coffers
##   tally    the Quartermaster   chain   the Blockade
##   crown    the Don             eye     Davy's deep
## HONEST: every shape's outermost point is exactly the hit zone's edge, and the
## gold's widest point the critical's. The graze is the faint green round it.

const CUT: float = 2.0


static func _oval(c: Vector2, rx: float, ry: float, n: int = 36) -> PackedVector2Array:
	var p: PackedVector2Array = PackedVector2Array()
	for k: int in n:
		p.append(c + Vector2(cos(TAU * k / n) * rx, sin(TAU * k / n) * ry))
	return p


## A shape as [solid pieces, dark cuts drawn in it, thick rings], round (0, 0).
static func parts(kind: String, w: float, h: float) -> Array:
	var solid: Array = []
	var cuts: Array = []
	var rings: Array = []
	match kind:
		"arrows":
			# Two arrowheads a side, pointing in at the gold.
			for s: float in [-1.0, 1.0]:
				for k: int in 2:
					var o: float = w * (1.0 - 0.44 * k)
					var i: float = o - w * 0.3
					var tip: float = w * 0.26
					solid.append(PackedVector2Array([Vector2(s * o, -h), Vector2(s * i, -h), Vector2(s * (i - tip), 0), Vector2(s * i, h), Vector2(s * o, h), Vector2(s * (o - tip), 0)]))
		"shell":
			# A scallop: a fan on a narrow foot, five lobes to its rim.
			var p: PackedVector2Array = PackedVector2Array([Vector2(-w * 0.2, h), Vector2(-w, -h * 0.1)])
			for k: int in range(1, 50):
				var u: float = k / 50.0
				var lobe: float = 0.84 + 0.16 * absf(sin(u * PI * 5.0))
				p.append(Vector2(-cos(PI * u) * w * lobe, -h * 0.1 - sin(PI * u) * h * 0.9 * lobe))
			p.append(Vector2(w, -h * 0.1))
			p.append(Vector2(w * 0.2, h))
			solid.append(p)
			for k: int in [1, 2, 3, 4]:
				var a2: float = PI * k / 5.0
				cuts.append(PackedVector2Array([Vector2(-cos(a2) * w * 0.2, h * 0.72), Vector2(-cos(a2) * w * 0.8, -h * 0.1 - sin(a2) * h * 0.7)]))
		"star":
			# A compass rose: four long points, four short.
			var p2: PackedVector2Array = PackedVector2Array()
			for k: int in 16:
				var a3: float = TAU * k / 16.0
				var r: float = 1.0 if k % 4 == 0 else (0.72 if k % 4 == 2 else 0.46)
				p2.append(Vector2(cos(a3) * w * r, sin(a3) * h * r))
			solid.append(p2)
		"jaws":
			# Teeth from above and below, longest at the corners.
			for s2: float in [-1.0, 1.0]:
				solid.append(PackedVector2Array([Vector2(-w, s2 * h), Vector2(w, s2 * h), Vector2(w, s2 * h * 0.82), Vector2(-w, s2 * h * 0.82)]))
				for k: int in 4:
					var x0: float = -w + w * k / 2.0
					solid.append(PackedVector2Array([Vector2(x0, s2 * h * 0.84), Vector2(x0 + w / 2.0, s2 * h * 0.84), Vector2(x0 + w / 4.0, s2 * h * [0.14, 0.34, 0.34, 0.14][k])]))
		"coins":
			var r2: float = minf(h, w * 0.5)
			for c: float in [-1.0, 1.0, 0.0]:
				solid.append(_oval(Vector2(c * (w - r2), 0), r2, r2))
				var edge: PackedVector2Array = _oval(Vector2(c * (w - r2), 0), r2 * 0.68, r2 * 0.68)
				edge.append(edge[0])
				cuts.append(edge)
		"tally":
			# Four strokes and the one across them.
			for k: int in 4:
				var x: float = -w * 0.9 + w * 1.8 * k / 3.0
				solid.append(PackedVector2Array([Vector2(x - w * 0.1, -h), Vector2(x + w * 0.1, -h), Vector2(x + w * 0.1, h), Vector2(x - w * 0.1, h)]))
			solid.append(PackedVector2Array([Vector2(-w, h * 0.42), Vector2(w, -h * 0.72), Vector2(w, -h * 0.32), Vector2(-w, h * 0.82)]))
		"chain":
			# Three links: two standing open, the middle one edge on through them.
			for c2: float in [-1.0, 1.0]:
				var rx: float = w * 0.36
				rings.append(_oval(Vector2(c2 * (w - rx), 0), rx - 2.5, h * 0.88 - 2.5))
			solid.append(_oval(Vector2.ZERO, w * 0.62, h * 0.26))
		"crown":
			solid.append(PackedVector2Array([Vector2(-w, -h * 0.72), Vector2(-w * 0.5, h * 0.02), Vector2(0, -h), Vector2(w * 0.5, h * 0.02), Vector2(w, -h * 0.72), Vector2(w * 0.8, h), Vector2(-w * 0.8, h)]))
			cuts.append(PackedVector2Array([Vector2(-w * 0.86, h * 0.52), Vector2(w * 0.86, h * 0.52)]))
		"eye":
			var p3: PackedVector2Array = PackedVector2Array()
			for k: int in 40:
				var u3: float = k / 20.0
				var x3: float = -1.0 + 2.0 * (u3 if u3 <= 1.0 else 2.0 - u3)
				p3.append(Vector2(x3 * w, (-1.0 if u3 <= 1.0 else 1.0) * h * pow(cos(x3 * PI / 2.0), 0.8)))
			solid.append(p3)
			var iris: PackedVector2Array = _oval(Vector2.ZERO, h * 0.66, h * 0.66)
			iris.append(iris[0])
			cuts.append(iris)
		_:
			# A roundel: a target, plainly.
			solid.append(_oval(Vector2.ZERO, w, h))
			var in1: PackedVector2Array = _oval(Vector2.ZERO, w * 0.64, h * 0.62)
			in1.append(in1[0])
			cuts.append(in1)
	return [solid, cuts, rings]


## The mark itself; `under` is the track it is cut back to.
static func draw(ci: CanvasItem, kind: String, at: Vector2, w: float, h: float, col: Color, under: Color) -> void:
	var p: Array = parts(kind, w, h)
	ci.draw_set_transform(at, 0.0, Vector2.ONE)
	for r: PackedVector2Array in p[2]:
		var loop: PackedVector2Array = r.duplicate()
		loop.append(r[0])
		ci.draw_polyline(loop, col, 5.0, true)
	for k: int in (p[0] as Array).size():
		_fill(ci, p[0][k], col)
		# (Coins lie on each other: each one's rim cut before the next.)
		if kind == "coins":
			ci.draw_polyline(p[1][k], under, CUT, true)
	if kind != "coins":
		for c: PackedVector2Array in p[1]:
			ci.draw_polyline(c, under, CUT, true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A long lozenge: the graze (faint, blunt) and the critical (gold, sharp).
static func lozenge(ci: CanvasItem, at: Vector2, w: float, h: float, blunt: float, col: Color) -> void:
	ci.draw_set_transform(at, 0.0, Vector2.ONE)
	if blunt > 0.0:
		_fill(ci, PackedVector2Array([Vector2(-w, 0), Vector2(-w * blunt, -h), Vector2(w * blunt, -h), Vector2(w, 0), Vector2(w * blunt, h), Vector2(-w * blunt, h)]), col)
	else:
		_fill(ci, PackedVector2Array([Vector2(-w, 0), Vector2(0, -h), Vector2(w, 0), Vector2(0, h)]), col)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _fill(ci: CanvasItem, p: PackedVector2Array, col: Color) -> void:
	ci.draw_colored_polygon(p, col)
	# (Its edge smoothed; solid colors only, or the overlap would show.)
	if col.a > 0.99:
		var loop: PackedVector2Array = p.duplicate()
		loop.append(p[0])
		ci.draw_polyline(loop, col, 1.0, true)
