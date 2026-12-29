class_name FlareBarrage
extends Control
## THE FLARE BARRAGE (the web's FlareBarrage, redone for Godot): the enemy
## looses a spread of signal flares. Each climbs out of its rail on a smoking
## trail and hangs over the water burning, its fuse a ring of light running
## down; swat it (press it) before the ring closes or it drops burning onto
## your deck. At the third tier some are live shells: dark iron with a
## sizzling fuse, and pressing one sets it off. finished(missed, feints).
## The schedule is the web's: fuses tighten as it goes, clusters and lulls.

signal finished(missed: float, feints: float)

var count: int = 5
var feint_chance: float = 0.0
var cluster: float = 0.2
var fuse_scale: float = 1.0
var title: String = "Flare Barrage"
## Where the flares come from and fall to, on screen.
var source: Vector2 = Vector2(1200, 420)
var target: Vector2 = Vector2(500, 520)

var _flares: Array = []
var _pops: Array = []
var _t: float = 0.0
var _missed: float = 0.0
var _feints: float = 0.0
var _resolved: int = 0
var _done: bool = false
var _dim: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var t: float = 0.9
	var placed: Array = []
	for k: int in count:
		var fuse: float = (maxf(560.0, 960.0 - k * 34.0) + randf() * 150.0) * fuse_scale / 1000.0
		var best: Vector2 = Vector2(0.12 + randf() * 0.76, 0.24 + randf() * 0.5)
		var best_d: float = -1.0
		for attempt: int in 28:
			var c: Vector2 = Vector2(0.12 + randf() * 0.76, 0.24 + randf() * 0.5)
			var md: float = INF
			for p: Dictionary in placed:
				if float(p["end"]) > t:
					md = minf(md, Vector2((c.x - float(p["x"])) / 0.07, (c.y - float(p["y"])) / 0.11).length())
			if md >= 1.0:
				best = c
				break
			if md > best_d:
				best_d = md
				best = c
		placed.append({ "x": best.x, "y": best.y, "end": t + fuse })
		_flares.append({ "id": k, "at": best, "appear": t, "fuse": fuse, "feint": k > 0 and randf() < feint_chance, "state": "wait" })
		var r: float = randf()
		t += (0.205 + randf() * 0.11) if r < cluster else ((0.77 + randf() * 0.28) if r < cluster + 0.26 else (0.38 + randf() * 0.23))
	Sound.horn()


func _process(delta: float) -> void:
	_t += delta
	_dim = minf(1.0, _dim + delta * 3.0)
	for f: Dictionary in _flares:
		var st: String = f["state"]
		if st == "wait" and _t >= float(f["appear"]):
			f["state"] = "climb"
			Sound.flare()
		elif st == "climb" and _t >= float(f["appear"]) + 0.28:
			f["state"] = "lit"
		elif st == "lit" and _t >= float(f["appear"]) + 0.28 + float(f["fuse"]):
			_resolve(f, false)
		elif st == "drop" and _t >= float(f["dropAt"]) + 0.35:
			f["state"] = "gone"
	for p: Dictionary in _pops:
		p["t"] = float(p["t"]) + delta
	_pops = _pops.filter(func(p: Dictionary) -> bool: return float(p["t"]) < 0.7)
	queue_redraw()


func _pos(f: Dictionary) -> Vector2:
	return Vector2(size.x * (f["at"] as Vector2).x, size.y * (f["at"] as Vector2).y)


func _resolve(f: Dictionary, tapped: bool) -> void:
	if f["state"] in ["done", "drop", "gone"]:
		return
	var bad: bool = (tapped if f["feint"] else not tapped)
	if bad:
		if f["feint"]:
			_feints += 1.0
			Rumble.buzz([0, 55, 35, 75])
			Sound.impact(true)
		else:
			_missed += 1.0
			Rumble.tap(10)
	elif tapped:
		Rumble.tap(8)
		Sound.plip()
	_pops.append({ "p": _pos(f), "t": 0.0, "bad": bad, "feint": f["feint"] })
	if not tapped and not f["feint"]:
		f["state"] = "drop"
		f["dropAt"] = _t
	else:
		f["state"] = "done"
	_resolved += 1
	if _resolved >= count and not _done:
		_done = true
		await get_tree().create_timer(0.6).timeout
		var tw: Tween = create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.3)
		await tw.finished
		finished.emit(_missed, _feints)
		queue_free()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		var at: Vector2 = (e as InputEventMouseButton).position
		var best: Dictionary = {}
		var bd: float = 64.0
		for f: Dictionary in _flares:
			if f["state"] != "lit":
				continue
			var d: float = _pos(f).distance_to(at)
			if d < bd:
				bd = d
				best = f
		if not best.is_empty():
			_resolve(best, true)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.07, 0.35 * _dim))
	BattleLook.say(self, Kit.font("cinzel", 800), size.x / 2.0, 138.0, title, 48, Color(BattleLook.CREAM, _dim), 9)
	var sub: String = "Swat every flare before its ring runs out" + (". Leave the iron shells alone." if feint_chance > 0.0 else "")
	BattleLook.say(self, Kit.font("karla", 700), size.x / 2.0, 176.0, sub, 26, Color(BattleLook.CREAM, 0.95 * _dim), 7)
	var g: Texture2D = FxSheet.glow()
	for f: Dictionary in _flares:
		var st: String = f["state"]
		var p: Vector2 = _pos(f)
		if st == "climb":
			var u: float = clampf((_t - float(f["appear"])) / 0.28, 0.0, 1.0)
			var q: Vector2 = source.lerp(p, u) + Vector2(0, -sin(u * PI) * 80.0)
			var u0: float = maxf(0.0, u - 0.3)
			FxSheet.stroke(self, q, source.lerp(p, u0) + Vector2(0, -sin(u0 * PI) * 80.0), 9.0, Color(1.0, 0.8, 0.5, 0.7))
			draw_texture_rect(g, Rect2(q - Vector2(18, 18), Vector2(36, 36)), false, Color(1.0, 0.85, 0.5))
		elif st == "lit":
			var life: float = clampf((_t - float(f["appear"]) - 0.28) / float(f["fuse"]), 0.0, 1.0)
			if f["feint"]:
				# A live shell: dark iron, a fuse sizzling.
				BattleLook.ball(self, p, 24.0, true, 1.0, 0.0)
				FxSheet.stroke(self, p + Vector2(12, -18), p + Vector2(20, -34), 7.0, Color(0.62, 0.5, 0.36))
				for k: int in 4:
					FxSheet.stroke(self, p + Vector2(19, -30), p + Vector2(19, -30) + Vector2.from_angle(randf() * TAU) * randf_range(8, 16), 4.0, Color(1.0, 0.8, 0.3, randf()))
				_fuse(p, 38.0, 1.0 - life, Color(1.0, 0.42, 0.32, 0.9))
			else:
				var fl: float = 0.85 + 0.15 * sin(_t * 30.0 + float(f["id"]))
				for lay: Array in [[58.0, Color(1.0, 0.45, 0.18, 0.75)], [36.0, Color(1.0, 0.75, 0.3, 0.95)], [18.0, Color(1.0, 0.98, 0.85)]]:
					var lr: float = float(lay[0]) * fl
					draw_texture_rect(g, Rect2(p - Vector2(lr, lr), Vector2(lr, lr) * 2.0), false, lay[1])
				_fuse(p, 44.0, 1.0 - life, Color(1.0, 0.88, 0.55))
		elif st == "drop":
			var u2: float = clampf((_t - float(f["dropAt"])) / 0.35, 0.0, 1.0)
			var q2: Vector2 = p.lerp(target, u2 * u2)
			FxSheet.stroke(self, q2, p.lerp(target, maxf(0.0, u2 * u2 - 0.25)), 12.0, Color(1.0, 0.5, 0.25, 0.8))
			draw_texture_rect(g, Rect2(q2 - Vector2(22, 22), Vector2(44, 44)), false, Color(1.0, 0.7, 0.35))
	for pp: Dictionary in _pops:
		var u3: float = float(pp["t"]) / 0.7
		var c: Color = Color(1.0, 0.35, 0.2) if pp["bad"] else Color(1.0, 0.95, 0.8)
		FxSheet.brush_ring(self, pp["p"], 20.0 + 50.0 * u3, 9.0, Color(c, 1.0 - u3), 4.0)
		for k: int in 8:
			var a: float = k * TAU / 8.0
			FxSheet.stroke(self, pp["p"] + Vector2.from_angle(a) * (26.0 + 62.0 * u3), pp["p"] + Vector2.from_angle(a) * (10.0 + 40.0 * u3), 5.0, Color(c, 1.0 - u3))
	var left: int = count - _resolved
	var lt: String = "%d left" % left
	BattleLook.say(self, Kit.font("karla", 800), size.x / 2.0, 212.0, lt, 26, Color(BattleLook.GOLD, _dim), 7)


## A flare's fuse: a brushed ring running down from the top.
func _fuse(p: Vector2, r: float, left: float, c: Color) -> void:
	if left <= 0.01:
		return
	var pts: PackedVector2Array = PackedVector2Array()
	var ws: PackedFloat32Array = PackedFloat32Array()
	var n: int = maxi(4, int(36.0 * left))
	for k: int in n + 1:
		var f: float = float(k) / n
		pts.append(p + Vector2.from_angle(-PI / 2.0 + TAU * left * f) * r)
		ws.append(8.0 * minf(1.0, (1.0 - f) * 6.0 + 0.15))
	FxSheet.ribbon(self, pts, ws, c)
