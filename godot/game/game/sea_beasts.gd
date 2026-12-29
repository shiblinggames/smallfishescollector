class_name SeaBeasts
extends Node2D
## THE BIG ANIMALS, DRAWN (Kong, 2026-12-26). core/sightings.gd says what is
## passing and where; this puts it on the water, in the World, beside SeaLife.
##
##   FLAT      turtles, rays and whales, seen from above: the painting sunk in
##             the water's colour as far as the animal is down, and a real
##             shadow in the sea's under layer (bent by the swell).
##   WHALES    rise, blow twice, and go down again; the humpback shows its tail.
##   LEAPERS   dolphins and orcas: a shadow under the surface, then up through
##             it in an arc and back, a small splash each way. Dolphins come to
##             a hull under way and ride its bow until it slows.
##   JELLIES   hanging in the dark, each with its own light, parting for a hull.
##   THE SHADOW, in the Ancient Deep: enormous, never seen itself. The gulls
##             leave off while it passes, and the shoals bolt.
##
## Seen for a moment from near enough, it goes in the Log.

const GROUND_UP: float = 1.0 / Chart.GROUND
const NEAR: float = 1300.0
const WHALE_CYCLE: float = 26.0

var sea: Sea
var _live: Dictionary = {}
var _told: Dictionary = {}
var _look_t: float = 0.0
## 0 to 1: something is down there, and the gulls know.
var hush: float = 0.0


func step(delta: float, now: float, half: Vector2, cam: Vector2, mid: Color, lift: Color) -> void:
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.5
		for e: Dictionary in Sightings.near(cam, now):
			if not _live.has(e["key"]):
				var h: Herd = Herd.new()
				h.e = e
				h.d = Sightings.def(e["id"])
				h.beasts = self
				_live[e["key"]] = h
				add_child(h)
	var away: bool = sea.cine_dark >= 0.0 or sea.cine_clear
	var want: float = 0.0
	for k: String in _live.keys():
		var h: Herd = _live[k]
		var age: float = (now - float(h.e["t0"])) / 1000.0
		if age < 0.0 or age >= float(h.e["dur"]) or h.at.distance_to(cam) > 5200.0:
			h.queue_free()
			_live.erase(k)
			continue
		h.step(minf(delta, 0.05), age, mid, lift, modulate.a * (0.0 if away else 1.0))
		if h.e["id"] == "shadow":
			want = maxf(want, h.k * clampf(2.0 - h.at.distance_to(sea._boat.position) / 1100.0, 0.0, 1.0))
		# Near, up, on the screen, and nothing laid over it: seen.
		var on: Vector2 = (h.at - cam).abs()
		if h.k > 0.55 and h.shown and on.x < half.x * 0.9 and on.y < half.y * 0.9 and h.at.distance_to(sea._boat.position) < NEAR and not sea._hud.busy():
			h.looked += delta
			if h.looked > 1.2 and not _told.has(k):
				_told[k] = true
				_seen(str(h.e["id"]))
	hush = move_toward(hush, want, delta * 0.5)


func _seen(id: String) -> void:
	var r: Variant = await sea.session.act("seeSighting", [id])
	if not r is Dictionary or not (r as Dictionary).get("ok", false):
		return
	sea.session.persist()
	if r["first"] and is_instance_valid(sea) and sea.is_inside_tree():
		Sound.shimmer()
		sea._hud.news("finds", "First sighting: %s" % Sightings.def(id)["name"], "It is in your Log.", Skipper.tex(Sightings.def(id)["art"]))


## How loud something there is, from the boat.
func _gain(at: Vector2) -> float:
	return clampf(1.15 - at.distance_to(sea._boat.position) / 1500.0, 0.0, 1.0)


## Drops thrown up and falling back. big: 1 for a dolphin.
func spray(at: Vector2, big: float) -> void:
	_burst(at, int(9 + 9 * big), 0.7, 60.0, Vector2(70, 170) * sqrt(big), 520.0, Vector2(0.14, 0.34) * sqrt(big), 0.85)
	sea._field.ring(at, 62.0 * big, 1.2, 0.7)


## A whale's breath: a tall soft plume that hangs and drifts off.
func blow(at: Vector2, big: float) -> void:
	_burst(at, 70, 2.3, 8.0, Vector2(90, 270) * big, 70.0, Vector2(0.28, 0.85) * big, 0.42)
	sea._field.ring(at, 120.0 * big, 1.8, 0.8)
	var g: float = _gain(at)
	if g > 0.02:
		Sound.whale_breath(g)


func _burst(at: Vector2, n: int, life: float, spread: float, v: Vector2, fall: float, size: Vector2, alpha: float) -> void:
	var p: GPUParticles2D = GPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 0.86
	p.amount = n
	p.lifetime = life
	p.local_coords = false
	p.texture = Glow.radial(64 if spread < 20.0 else 16, Color.WHITE)
	var m: ParticleProcessMaterial = ParticleProcessMaterial.new()
	m.direction = Vector3(0, -1, 0)
	m.spread = spread
	m.initial_velocity_min = v.x * GROUND_UP
	m.initial_velocity_max = v.y * GROUND_UP
	if spread < 20.0:
		m.damping_min = 120.0
		m.damping_max = 190.0
	m.gravity = Vector3(14.0 if spread < 20.0 else 0.0, fall * GROUND_UP * (0.2 if spread < 20.0 else 1.0), 0)
	m.scale_min = size.x
	m.scale_max = size.y
	m.lifetime_randomness = 0.4
	var g: Gradient = Gradient.new()
	g.set_color(0, Color(0.92, 0.97, 1.0, alpha))
	g.set_color(1, Color(0.9, 0.97, 1.0, 0.0))
	var ramp: GradientTexture1D = GradientTexture1D.new()
	ramp.gradient = g
	m.color_ramp = ramp
	p.process_material = m
	p.position = at
	p.z_index = 1
	add_child(p)
	p.emitting = true
	get_tree().create_timer(life + 0.4).timeout.connect(p.queue_free)


## One passing: the animals of it, together.
class Herd:
	extends Node2D
	var e: Dictionary
	var d: Dictionary
	var beasts: SeaBeasts
	## Where the middle of it is, how far it has come up into sight (0 to 1),
	## whether it is showing itself, and how long it has been looked at.
	var at: Vector2
	var k: float = 0.0
	var shown: bool = false
	var looked: float = 0.0
	var _m: Array = []
	var _under: Node2D
	var _off: Vector2 = Vector2.ZERO
	var _join: float = 0.0
	var _ang: float = 0.0
	var _fluke: Sprite2D
	var _was: float = -1.0
	var _sung: bool = false
	var _bolt_t: float = 0.0
	var _dir_x: float = 1.0

	## How long each is on the water, in world pixels.
	const LONG: Dictionary = { "turtle": 92.0, "dolphins": 92.0, "rays": 104.0, "humpback": 430.0, "orcas": 156.0, "jellies": 54.0, "blue": 680.0, "shadow": 1350.0 }

	func _ready() -> void:
		z_index = -1
		at = Sightings.pos(e, 0.0)
		_under = Node2D.new()
		beasts.sea._field.under_world.add_child(_under)
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = int(e["seed"])
		var id: String = e["id"]
		var tex: Texture2D = Skipper.tex(d["art"])
		if id == "shadow" and rng.randf() < 0.5:
			tex = Skipper.tex("sea/life/shark.png")
		for i: int in int(e["n"]):
			var m: Dictionary = { "ph": rng.randf() * TAU, "size": rng.randf_range(0.86, 1.1), "off": Vector2.ZERO, "u": -1.0, "push": Vector2.ZERO, "beat": rng.randf_range(0.9, 1.12) }
			match id:
				"rays":
					# A loose arrowhead.
					var row: int = (i + 1) / 2
					m["off"] = Vector2(-row * 92.0 + rng.randf_range(-24, 24), (row * 74.0 + rng.randf_range(-16, 16)) * (1.0 if i % 2 == 0 else -1.0))
				"dolphins", "orcas":
					var gap: float = 78.0 if id == "dolphins" else 150.0
					m["off"] = Vector2(-i * gap * 0.62 + rng.randf_range(-20, 20), (float(i % 3) - 1.0) * gap + rng.randf_range(-18, 18))
					m["clock"] = i * (0.62 if id == "dolphins" else 1.5) + rng.randf() * 0.3
				"jellies":
					m["off"] = Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 330.0
					m["size"] = rng.randf_range(0.5, 1.15)
				"turtle", "humpback":
					# The second one is her calf (a turtle's friend is its own size).
					if i == 1:
						m["off"] = Vector2(-70, 120) if id == "humpback" else Vector2(-110, 70)
						m["size"] = 0.42 if id == "humpback" else 0.9
			m["w"] = float(LONG[id]) * float(m["size"])
			m["mat"] = _material(tex, m)
			if id != "jellies":
				m["shade"] = _sprite(_under, tex, m["mat"].duplicate())
				((m["shade"] as Sprite2D).material as ShaderMaterial).set_shader_parameter("soft", 0.012 if id != "shadow" else 0.02)
			else:
				var glow: Sprite2D = Sprite2D.new()
				glow.texture = Glow.radial(128, Color(0.3, 0.95, 0.9))
				var add: CanvasItemMaterial = CanvasItemMaterial.new()
				add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
				glow.material = add
				add_child(glow)
				m["glow"] = glow
			m["body"] = _sprite(self, tex, m["mat"])
			_m.append(m)
		if id == "humpback":
			_fluke = Sprite2D.new()
			_fluke.texture = Skipper.tex("sea/life/fluke.png")
			var fm: ShaderMaterial = ShaderMaterial.new()
			fm.shader = preload("res://game/fx/beast.gdshader")
			_fluke.material = fm
			_fluke.visible = false
			add_child(_fluke)

	func _material(tex: Texture2D, m: Dictionary) -> ShaderMaterial:
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = preload("res://game/fx/beast.gdshader")
		mat.set_shader_parameter("phase", m["ph"])
		match str(e["id"]):
			"shadow":
				mat.set_shader_parameter("bend", 0.07)
				mat.set_shader_parameter("beat", 1.1)
			"rays":
				mat.set_shader_parameter("flap", 0.4)
				mat.set_shader_parameter("beat", 2.6 * float(m["beat"]))
			"turtle":
				mat.set_shader_parameter("flap", 0.16)
				mat.set_shader_parameter("beat", 1.9)
			"humpback":
				mat.set_shader_parameter("flap", 0.1)
				mat.set_shader_parameter("beat", 0.8)
		return mat

	func _sprite(into: Node, tex: Texture2D, mat: Material) -> Sprite2D:
		var s: Sprite2D = Sprite2D.new()
		s.texture = tex
		s.material = mat
		s.visible = false
		into.add_child(s)
		return s

	func _exit_tree() -> void:
		if is_instance_valid(_under):
			_under.queue_free()

	func step(delta: float, age: float, mid: Color, lift: Color, seen: float) -> void:
		var boat: Boat = beasts.sea._boat
		var dur: float = float(e["dur"])
		var id: String = e["id"]
		k = smoothstep(0.0, 5.0, age) * (1.0 - smoothstep(dur - 5.0, dur, age)) * seen
		visible = k > 0.005
		_under.visible = visible
		var path: Vector2 = Sightings.pos(e, age)
		_ang = Sightings.heading(e, age)
		if id == "dolphins":
			_ride(delta, path, boat)
		at = path + _off
		_dir_x = -1.0 if cos(_ang) < -0.08 else (1.0 if cos(_ang) > 0.08 else _dir_x)
		match id:
			"dolphins", "orcas":
				_leapers(age, boat, mid)
			"jellies":
				_jellies(delta, age, boat, mid, lift)
			"shadow":
				_shadow(delta, mid)
			_:
				_flat(age, mid)
		if id in ["humpback", "blue"]:
			_whale(age, mid)
		if id in ["humpback", "blue", "shadow", "orcas"]:
			_bolt_t -= delta
			if _bolt_t <= 0.0 and k > 0.4:
				_bolt_t = 1.6
				beasts.sea._life.scatter(at + Vector2.from_angle(_ang) * float(LONG[id]) * 0.3)
		_was = age

	## To the bow of a hull under way, and with it until it slows.
	func _ride(delta: float, path: Vector2, boat: Boat) -> void:
		var v: Vector2 = boat.velocity
		var fast: float = v.length()
		var goal: Vector2 = boat.position + v.normalized() * 165.0
		var on: bool = fast > (120.0 if _join > 0.0 else 175.0) and goal.y > 700.0 and not Chart.off_shore(goal)["hit"]
		on = on and (_join > 0.0 or (path + _off).distance_to(boat.position) < 700.0)
		_join = move_toward(_join, 1.0 if on else 0.0, delta * 0.7)
		if on:
			_off = _off.move_toward(goal - path, (fast * 1.35 + 160.0) * delta)
		if _join > 0.0:
			_ang = lerp_angle(_ang, v.angle() if fast > 40.0 else _ang, _join)

	func _place(m: Dictionary) -> Vector2:
		var o: Vector2 = m["off"]
		if _join > 0.0:
			# Either side of the bow.
			var i: int = _m.find(m)
			o = o.lerp(Vector2(20.0 - (i / 2) * 74.0, (62.0 + (i / 2) * 34.0) * (1.0 if i % 2 == 0 else -1.0)), _join)
		return at + o.rotated(_ang)

	func _lay(s: Sprite2D, p: Vector2, ang: float, w: float, a: float) -> void:
		s.visible = a > 0.01
		s.position = p
		s.rotation = ang
		s.scale = Vector2.ONE * w / float(s.texture.get_width())
		s.modulate.a = a

	## How near the surface a flat one is, 0 to 1.
	func _up(m: Dictionary, age: float) -> float:
		match str(e["id"]):
			"humpback", "blue":
				var c: float = fmod(age, WHALE_CYCLE)
				return smoothstep(2.0, 8.0, c) * (1.0 - smoothstep(17.5, 20.5, c))
			"turtle":
				return 0.62 + 0.3 * sin(age * 0.35 + float(m["ph"]))
		return 0.5 + 0.2 * sin(age * 0.5 + float(m["ph"]))

	func _flat(age: float, mid: Color) -> void:
		shown = false
		for m: Dictionary in _m:
			var up: float = _up(m, age)
			shown = shown or up > 0.45
			var p: Vector2 = _place(m)
			var w: float = float(m["w"])
			var mat: ShaderMaterial = m["mat"]
			mat.set_shader_parameter("sink", 0.9 - (0.2 if e["id"] == "blue" else 0.42) * up)
			mat.set_shader_parameter("water", mid)
			_lay(m["body"], p, _ang, w * (0.94 + 0.06 * up), k * (0.14 + 0.6 * up))
			_lay(m["shade"], p + Vector2(10, 26) * (0.4 + w / 400.0), _ang, w * 1.02, k * 0.9)

	## The breath, twice, and the tail as it goes down.
	func _whale(age: float, mid: Color) -> void:
		var c: float = fmod(age, WHALE_CYCLE)
		var was: float = fmod(maxf(_was, 0.0), WHALE_CYCLE)
		var lead: Dictionary = _m[0]
		var nose: Vector2 = at + Vector2.from_angle(_ang) * float(lead["w"]) * 0.3
		for t: float in [8.6, 14.0]:
			if was < t and c >= t and k > 0.3:
				beasts.blow(nose, 1.0 if e["id"] == "humpback" else 1.4)
			if _m.size() > 1 and was < t + 1.1 and c >= t + 1.1 and k > 0.3:
				beasts.blow(_place(_m[1]) + Vector2.from_angle(_ang) * 55.0, 0.5)
		if _fluke == null:
			return
		var r: float = smoothstep(18.6, 20.2, c) * (1.0 - smoothstep(21.6, 23.2, c))
		_fluke.visible = r > 0.01 and k > 0.05
		if not _fluke.visible:
			return
		var p: Vector2 = at - Vector2.from_angle(_ang) * float(lead["w"]) * 0.12
		var w: float = float(lead["w"]) * 0.4
		var s: float = w / float(_fluke.texture.get_width())
		var tall: float = _fluke.texture.get_height() * s
		_fluke.scale = Vector2(s, s * GROUND_UP)
		_fluke.position = p + Vector2(0, tall * (0.5 - r) * GROUND_UP)
		_fluke.rotation = sin(c * 1.4) * 0.05
		_fluke.modulate.a = k * 0.92
		(_fluke.material as ShaderMaterial).set_shader_parameter("sink", 0.55)
		(_fluke.material as ShaderMaterial).set_shader_parameter("water", mid)
		(_fluke.material as ShaderMaterial).set_shader_parameter("line", (get_global_transform() * p).y)
		if was < 18.8 and c >= 18.8 or was < 22.4 and c >= 22.4:
			beasts.spray(p, 1.9)
			Sound.splash_at(beasts._gain(p) * 0.7)

	func _leapers(age: float, boat: Boat, mid: Color) -> void:
		var small: bool = e["id"] == "dolphins"
		var every: float = 3.3 if small else 6.4
		var air: float = 0.95 if small else 1.5
		var high: float = 62.0 if small else 74.0
		shown = true
		for m: Dictionary in _m:
			var p: Vector2 = _place(m)
			var t: float = fposmod(age + float(m["clock"]), every * float(m["beat"]))
			var u: float = t / air
			var w: float = float(m["w"])
			var body: Sprite2D = m["body"]
			var shade: Sprite2D = m["shade"]
			var flying: bool = u < 1.0 and k > 0.35
			_lay(shade, p + Vector2(6, 14), _ang, w, k * (0.55 if flying else 1.0))
			shade.scale.y *= 0.7
			body.visible = flying
			if not flying:
				m["u"] = -1.0
				continue
			# Up through the surface in an arc and down through it again.
			var s: float = w / float(body.texture.get_width())
			body.scale = Vector2(s * _dir_x, s * GROUND_UP)
			body.position = p + Vector2(0, (high * 0.55 - sin(u * PI) * high * 1.55) * GROUND_UP)
			body.rotation = lerpf(-0.62, 0.72, u) * _dir_x
			body.modulate.a = minf(1.0, k * 1.5)
			body.z_index = 2 if p.y > boat.position.y else 0
			var mat: ShaderMaterial = m["mat"]
			mat.set_shader_parameter("line", (get_global_transform() * p).y)
			mat.set_shader_parameter("water", mid)
			mat.set_shader_parameter("sink", 0.3)
			var was: float = float(m["u"])
			if was < 0.14 and u >= 0.14 and was >= 0.0 or was < 0.84 and u >= 0.84 and was >= 0.0:
				beasts.spray(p + Vector2(_dir_x * w * 0.2, 0), 1.0 if small else 1.7)
				if u > 0.5:
					Sound.splash_at(beasts._gain(p) * (0.28 if small else 0.55))
			m["u"] = u

	func _jellies(delta: float, age: float, boat: Boat, mid: Color, lift: Color) -> void:
		shown = true
		for m: Dictionary in _m:
			var ph: float = float(m["ph"])
			# The bell closes quickly and opens slowly; each closing lifts it.
			var b: float = fposmod(age * 0.42 * float(m["beat"]) + ph, 1.0)
			var shut: float = smoothstep(0.0, 0.22, b) * (1.0 - smoothstep(0.22, 1.0, b))
			var home: Vector2 = at + (m["off"] as Vector2) + Vector2(sin(age * 0.13 + ph) * 34.0, cos(age * 0.1 + ph * 2.0) * 24.0)
			var from: Vector2 = home + (m["push"] as Vector2) - boat.position
			var want: Vector2 = from.normalized() * maxf(0.0, 190.0 - from.length()) if from.length() > 1.0 else Vector2.ZERO
			m["push"] = ((m["push"] as Vector2) + want * delta * 2.4) * (1.0 - delta * 0.35)
			var p: Vector2 = home + (m["push"] as Vector2) - Vector2(0, shut * 9.0)
			var w: float = float(m["w"])
			var body: Sprite2D = m["body"]
			body.visible = true
			var s: float = w / float(body.texture.get_width())
			body.position = p
			body.rotation = sin(age * 0.5 + ph) * 0.14
			body.scale = Vector2(s * (1.0 - shut * 0.16), s * (1.0 + shut * 0.12) * GROUND_UP)
			body.modulate = Color(lift.r, lift.g, lift.b, k * 0.55)
			(m["mat"] as ShaderMaterial).set_shader_parameter("sink", 0.6)
			(m["mat"] as ShaderMaterial).set_shader_parameter("water", mid)
			var glow: Sprite2D = m["glow"]
			glow.position = p
			glow.scale = Vector2.ONE * w / 128.0 * 2.0
			glow.modulate = Color(lift.r, lift.g, lift.b, k * (0.1 + 0.14 * shut))

	func _shadow(delta: float, mid: Color) -> void:
		shown = true
		var m: Dictionary = _m[0]
		var w: float = float(m["w"])
		var body: Sprite2D = m["body"]
		_lay(body, at, _ang, w, k * 0.4)
		body.modulate.a = k
		(m["mat"] as ShaderMaterial).set_shader_parameter("rim", 0.85)
		(m["mat"] as ShaderMaterial).set_shader_parameter("soft", 0.02)
		_lay(m["shade"], at, _ang, w, k)
		if not _sung and k > 0.5 and at.distance_to(beasts.sea._boat.position) < 1000.0:
			_sung = true
			Sound.deep_groan(1.0)
			Rumble.tap(30)
