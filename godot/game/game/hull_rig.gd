class_name HullRig
extends Node2D
## A SHIP ON THE WATER that is not the captain's own boat: the battle's enemy
## hulls (and, in a Charter's raid, a crewmate's ship in the line). Built the
## way Boat.set_ship builds the expedition ship, so a hull in a fight sits in
## the same water as every other: the painting sunk at its waterline through
## the waterline shader, the collar of pushed-aside water round it, and its
## reflection, a twin lying down under it. Lives in the sea's World (squashed
## by Chart.GROUND), at the hull's keel.
##
##   face   the way her bow points on the screen: 1 right, -1 left
##   box    340 for a ship at her own size
##
## HOW A SHIP SITS IN THE SEA (Kong, 2026-10-09: the fishing boat "feels really
## tuned and locked in", the ships "a little off"): the fishing boat's own
## swell (Skipper.sway: two waves each for the bob and the roll, eased in,
## pivoted on the waterline), slower and steadier the bigger the hull (heft).
## Whoever sails her (Boat, Shipmate) sets rough and lean_deg each frame, the
## heel into a turn and the bow lifting under way. A TURN ABOUT (Kong: the
## squash through the beam "makes it feel like its 2d paper"): she heels hard
## into the turn and dips, and at the peak of it the picture turns, hidden in
## spray thrown off the bow and foam swirling at the stern (turn()).
## SHE POINTS WHERE SHE SAILS (Kong, 2026-12-28: "their angles don't work well
## with the sailing"): three pictures of every ship (HullViews: side on, coming
## toward us, going away), either way round, picked by aim(). The water meets
## each along its own foot. Sizes are the ship's own (tools/hulls.py), a step up
## with every tier; box / 340 scales them.
## The roll is a true rotation on the screen, not in the World's squashed plane.

var tex: Texture2D
var box: float = 340.0
var face: float = 1.0
var phase: float = randf() * 6.28
## A sinking hull: 0 afloat, 1 gone under.
var sink: float = 0.0
## A heel to one side (a hit, a dodge), in radians; it settles back.
var heel: float = 0.0
## Recoil along the beam (a broadside), in pixels; it settles back.
var kick: float = 0.0
## A shove off its berth (a recoil, a hit, a swerve), springing back.
var slide: Vector2 = Vector2.ZERO
var _slide_v: Vector2 = Vector2.ZERO
## A hit's tint, fading.
var flash: float = 0.0
## The white of a ball's contact (BattleStage's hold), gone in a blink.
var white: float = 0.0
var _heel_rate: float = 3.0
## How big a hull: 0 a Sloop, 1 a Man-o-War (from the rules' tier).
var heft: float = 0.5
## The swell's strength (deeper water, a squall), and the lean her sailor puts
## on her in degrees (a turn's heel, the bow lifting).
var rough: float = 0.8
var lean_deg: float = 0.0
## Lifted out of the water (a crossing's rise), in World pixels.
var rise: float = 0.0
## A turn about takes this long; she heels TURN_LEAN degrees and dips
## TURN_DIP screen pixels at its peak.
const TURN_S: float = 0.36
const TURN_LEAN: float = 7.0
const TURN_DIP: float = 6.0
## The sea, for the foam of a turn (set by whoever sails her).
var field: SeaField = null
var _drawn: float = 1.0
var _turn_u: float = 1.0
var _turn_dir: float = 0.0
var _bob: float = 0.0
var _rock: float = 0.0
var _pivot_y: float = 0.0
## Whose ship she is (their figure on the fishing boat): the captain stands at
## her stern in the same color and hat (game/helmsman.gd). None for an enemy's.
var captain: Skipper = null
var _worn: Dictionary = {}
var _helm: Helmsman = null
var _rig: Node2D
var _hull: Sprite2D
var _twin: Sprite2D
var _collar: Sprite2D
var _collar_at: Transform2D
## Which ship she is, how big against her own size, and how she is drawn: the
## view wanted (side, near, far) and the one on her now.
var _ship: String = ""
var _k: float = 1.0
var view: String = "side"
var _shown: String = "side"
var _bow_at: Vector2 = Vector2(120, 0)
var _stern_at: Vector2 = Vector2(-120, 0)
var _slope: float = 0.0
var _mirror: CanvasGroup
var _t: float = 0.0
var _cut: float = 0.9
## Her picture's size on the sea, how fast she goes (0 to 1), read off her own
## movement, and where she was.
var _pic: Vector2 = Vector2.ONE
var _way: float = 0.0
var _was: Vector2 = Vector2.INF


func _ready() -> void:
	if tex == null:
		return
	_ship = HullViews.ship_of(tex.resource_path)
	if _ship == "":
		push_warning("HullRig: %s is none of the ships" % tex.resource_path)
		_ship = "brigantine"
	heft = clampf(float(HullViews.SHIPS.keys().find(_ship)) / 4.0, 0.0, 1.0)
	_k = box / 340.0
	# From here on box is her own width on the sea, for whoever dresses her.
	box = HullViews.size(_ship).x * _k
	_drawn = face
	_hull = Sprite2D.new()
	_hull.centered = false
	_twin = Sprite2D.new()
	_twin.centered = false
	_mirror = CanvasGroup.new()
	_mirror.fit_margin = 12.0
	var mm: ShaderMaterial = ShaderMaterial.new()
	mm.shader = load("res://game/fx/hull_mirror.gdshader")
	_mirror.material = mm
	_mirror.add_child(_twin)
	add_child(_mirror)
	_rig = Node2D.new()
	add_child(_rig)
	_rig.add_child(_hull)
	if captain != null:
		_helm = Helmsman.new()
		_hull.add_child(_helm)
	_dress(view)


## Put on one of her views: the picture hung by the middle of its foot on the
## hull's place, the water along that foot, and her reflection leaning with it.
func _dress(v: String) -> void:
	_shown = v
	var ship: Dictionary = HullViews.SHIPS[_ship]
	var d: Dictionary = ship["views"][v]
	var t: Texture2D = HullViews.tex(tex, v)
	var sc: float = float(ship["k"]) * _k * float(d["w"]) / float(t.get_width())
	var g: float = Chart.GROUND
	var w: float = t.get_width() * sc
	var h: float = t.get_height() * sc / g
	var mid: float = (float(d["lo"]) + float(d["hi"])) * 0.5
	var foot: float = HullViews.foot_at(d, mid)
	var sink_px: float = float(ship["sink"]) * _k
	_hull.texture = t
	_hull.scale = Vector2(sc, sc / g)
	_hull.position = Vector2(-mid * w, -foot * h)
	_pivot_y = -sink_px / g
	_cut = sink_px / g / h
	_pic = Vector2(w, h)
	var m: ShaderMaterial = Skipper.afloat_mat("res://game/fx/waterline.gdshader", _hull, _cut, _cut, phase)
	m.set_shader_parameter("bowed", 1.0)
	m.set_shader_parameter("foot", HullViews.strip(_ship, v))
	m.set_shader_parameter("ends", Vector2(float(d["lo"]), float(d["hi"])))
	_hull.material = m
	if _collar != null:
		_collar.queue_free()
	_collar = Skipper.collar_of(_hull, _cut, _cut, phase)
	_collar.centered = false
	_collar.offset = -t.get_size() * 0.25
	_collar_at = _collar.transform
	var cm: ShaderMaterial = _collar.material as ShaderMaterial
	cm.set_shader_parameter("bowed", 1.0)
	cm.set_shader_parameter("foot", HullViews.strip(_ship, v))
	cm.set_shader_parameter("span", Vector2(float(d["lo"]), float(d["hi"])))
	# On the sea, not on her: it stays level while she rolls.
	add_child(_collar)
	move_child(_collar, _rig.get_index())
	# The bow and the stern where they meet the water, from her middle.
	_bow_at = Vector2((float(d["hi"]) - mid) * w, (HullViews.foot_at(d, float(d["hi"])) - foot) * h - sink_px / g)
	_stern_at = Vector2((float(d["lo"]) - mid) * w, (HullViews.foot_at(d, float(d["lo"])) - foot) * h - sink_px / g)
	# The reflection lies down under a foot that runs uphill or down.
	_slope = (_bow_at.y - _stern_at.y) / maxf(1.0, _bow_at.x - _stern_at.x)
	_twin.texture = t
	_twin.scale = _hull.scale
	_twin.position = _hull.position
	_man()


## Her captain at the stern, for the picture she wears now.
func _man() -> void:
	if _helm == null:
		return
	_worn = captain.look
	_helm.stand(_worn, _ship, _shown, _hull.texture.get_size(), _hull.scale.x / _k)


## Point her along v (the way she sails, on the sea): her bow left or right,
## and side on, toward us or away.
func aim(v: Vector2, instant: bool = false) -> void:
	if v.length() < 0.01:
		return
	var want: String = HullViews.view_for(v, view)
	if absf(v.x) > v.length() * 0.12:
		var f: float = signf(v.x)
		if f != face:
			view = want
			turn(f, instant)
	if want == view and not (instant and _shown != view):
		return
	view = want
	if _rig == null:
		return
	if instant:
		_dress(view)
	elif _turn_u >= 1.0:
		# Only coming round a little: a dip, no wash.
		_turn_u = 0.0
		_turn_dir = 0.0


## Turn her about (sailing the other way): over TURN_S she heels into it and
## dips, turning at the peak in spray and foam; or at once.
func turn(f: float, instant: bool = false) -> void:
	if f == 0.0 or signf(f) == face:
		if instant:
			_drawn = face
			_turn_u = 1.0
		return
	face = signf(f)
	if instant or _rig == null:
		_drawn = face
		_turn_u = 1.0
		if _rig != null and _shown != view:
			_dress(view)
		return
	_turn_u = 0.0
	# The way she is turning to, on the screen.
	_turn_dir = face


## The spray off the bow and the foam swirling at the stern as she comes round.
func _turn_wash() -> void:
	var bow: Vector2 = _bow_at * Vector2(_drawn, 1.0)
	var stern: Vector2 = _stern_at * Vector2(_drawn, 1.0)
	var p: GPUParticles2D = GPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = 26
	p.lifetime = 0.8
	p.local_coords = false
	p.texture = Glow.radial(16, Color.WHITE)
	var m: ParticleProcessMaterial = ParticleProcessMaterial.new()
	m.direction = Vector3(_turn_dir * 0.6, -1, 0)
	m.spread = 40.0
	m.initial_velocity_min = 180.0
	m.initial_velocity_max = 340.0
	m.gravity = Vector3(0, 620.0 / Chart.GROUND, 0)
	m.scale_min = 0.25
	m.scale_max = 0.55
	m.lifetime_randomness = 0.4
	var g: Gradient = Gradient.new()
	g.set_color(0, Color(0.92, 0.97, 1.0, 0.9))
	g.set_color(1, Color(0.92, 0.97, 1.0, 0.0))
	var ramp: GradientTexture1D = GradientTexture1D.new()
	ramp.gradient = g
	m.color_ramp = ramp
	p.process_material = m
	p.position = bow
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)
	if field != null and get_parent() is Node2D:
		var at: Vector2 = (get_parent() as Node2D).position + position
		field.ring(at + stern, 150.0, 1.6, 0.8)
		field.ring(at + bow, 110.0, 1.2, 0.6)


## How tall she stands over her keel, in the sea's units on the screen.
func tall() -> float:
	return HullViews.size(_ship).y * _k if _ship != "" else 250.0


## Where her wake starts, for the sea's Wake layer (Boat.wake_contact's shape):
## the cutwater a little in from the bow, on the waterline.
func wake_contact(id: String, at: Vector2) -> Dictionary:
	var bow: Vector2 = _bow_at.lerp(_stern_at, 0.06) * Vector2(_drawn, 1.0)
	var stern: Vector2 = _stern_at.lerp(_bow_at, 0.05) * Vector2(_drawn, 1.0)
	return {
		"sx": at.x + stern.x, "sy": at.y + stern.y,
		"id": id, "x": at.x + bow.x, "y": at.y + bow.y,
		"cx": at.x, "cy": at.y, "scale": HullViews.size(_ship).x * _k / 300.0,
	}


func _process(delta: float) -> void:
	if _rig == null:
		return
	_t += delta
	# A slow roll on the swell, the hit's heel and the broadside's kick
	# settling back.
	heel = lerpf(heel, 0.0, 1.0 - exp(-delta * _heel_rate))
	white = maxf(0.0, white - delta * 14.0)
	kick = lerpf(kick, 0.0, 1.0 - exp(-delta * 4.0))
	# The swell, as the fishing boat's: slower and steadier the bigger she is.
	var rate: float = lerpf(1.0, 0.68, heft)
	var bob: float = (sin(_t * 1.15 * rate + phase) * 2.6 + sin(_t * 0.67 * rate + phase * 1.7) * 1.8) * rough * lerpf(1.0, 1.25, heft)
	var roll: float = (sin(_t * 0.92 * rate + phase * 0.6) * 1.4 + sin(_t * 1.61 * rate + phase) * 0.6) * rough * lerpf(0.85, 0.6, heft)
	var k: float = 1.0 - exp(-delta * 3.0)
	_bob = lerpf(_bob, bob, k)
	_rock = lerpf(_rock, roll + lean_deg, k)
	# A turn about: heeling and dipping into it, the picture turning at the
	# peak, in the wash.
	var bump: float = 0.0
	if _turn_u < 1.0:
		_turn_u = minf(1.0, _turn_u + delta / TURN_S)
		bump = sin(PI * _turn_u)
		if _turn_u >= 0.5 and (_drawn != face or _shown != view):
			var about: bool = _drawn != face
			_drawn = face
			if _shown != view:
				_dress(view)
			if about:
				_turn_wash()
	var sx: float = _drawn
	# The shove springs back (a little overshoot, then settles).
	_slide_v += (-slide * 60.0 - _slide_v * 9.0) * delta
	slide += _slide_v * delta
	flash = maxf(0.0, flash - delta * 5.0)
	var rot: float = deg_to_rad(_rock + bump * TURN_LEAN * _turn_dir) + heel + sink * 0.25 * _drawn
	# Rolled on the screen, about the waterline (the World is squashed by
	# GROUND, so the turn is built through it, not inside it).
	var g: float = Chart.GROUND
	var c: float = cos(rot)
	var sn: float = sin(rot)
	var bx: Vector2 = Vector2(c, sn / g) * sx
	var by: Vector2 = Vector2(-g * sn, c)
	var pivot: Vector2 = Vector2(0, _pivot_y)
	# Going under she drops through the surface as the waterline climbs her, so
	# the water stays where it is.
	var under: float = (1.0 - _cut) * sink * _pic.y
	var at: Vector2 = Vector2(kick, (_bob + bump * TURN_DIP) / g + under - rise) + slide
	_rig.transform = Transform2D(bx, by, at + pivot - by * _pivot_y)
	# The sea stays level: the shader cuts her where the water is, not where the
	# picture was, so she rises and dips through it.
	var hm: ShaderMaterial = _hull.material as ShaderMaterial
	hm.set_shader_parameter("heave", clampf((at.y - under - slide.y) / _pic.y, -1.0, 1.0))
	hm.set_shader_parameter("lean", sx * sn / g * _pic.x / _pic.y)
	var now: Vector2 = global_position
	if _was != Vector2.INF:
		var v: float = ((now - _was) * Vector2(1.0, 1.0 / g)).length() / maxf(delta, 0.001)
		_way = lerpf(_way, clampf(v / 270.0, 0.0, 1.0) if v < 1500.0 else 0.0, 1.0 - exp(-delta * 4.0))
	_was = now
	var cm: ShaderMaterial = _collar.material as ShaderMaterial
	hm.set_shader_parameter("way", _way)
	cm.set_shader_parameter("way", _way)
	_collar.transform = Transform2D(Vector2(sx, 0.0), Vector2(0.0, 1.0), Vector2(kick, 0.0) + slide) * _collar_at
	_collar.modulate.a = (1.0 - smoothstep(0.6, 1.0, sink)) * (1.0 - clampf(rise / 30.0, 0.0, 1.0))
	_hull.self_modulate = Color.WHITE.lerp(Color(1.0, 0.55, 0.45), clampf(flash, 0.0, 1.0)).lerp(Color(2.2, 2.2, 2.2), clampf(white, 0.0, 1.0))
	if _helm != null:
		if is_instance_valid(captain) and not is_same(captain.look, _worn):
			_man()
		_helm.modulate = Color(_hull.self_modulate, 1.0 - smoothstep(0.25, 0.55, sink))
	# Going under: the waterline climbs the hull (the shader cuts there), the
	# bow lifting as she settles stern first.
	if sink > 0.0:
		(_hull.material as ShaderMaterial).set_shader_parameter("cut", lerpf(_cut, 1.0, sink))
	# Water flips a lean and keeps the picture mostly where it is; along a foot
	# that slopes, it lies down along the slope.
	var lie: float = Skipper.LIE
	var my: float = _pivot_y * (1.0 + lie) - _bob / g * 0.75 + rise * lie
	var r2: Transform2D = Transform2D(-rot * 0.5, Vector2(kick + slide.x, my))
	_mirror.transform = r2 * Transform2D(Vector2(sx, _slope * (1.0 + lie)), Vector2(0.0, -lie), Vector2.ZERO)
	# The reflection goes with the hull, not ahead of it.
	_mirror.modulate.a = 1.0 - smoothstep(0.35, 0.9, sink)
	_rig.modulate.a = 1.0 - smoothstep(0.6, 1.0, sink)



## A blow, a gun's recoil or a swerve: lean, a shove (it springs back), and
## a hit's tint.
func react(lean: float, shove: Vector2, tint: float = 0.0) -> void:
	# A heavy blow (a critical) rocks her and settles slower.
	_heel_rate = 2.0 if absf(lean) > 0.12 else 3.0
	heel += lean
	_slide_v += shove * 9.0
	flash = maxf(flash, tint)


## A ball's contact: the hull flashes white (BattleStagePlayback._strike).
func flash_white() -> void:
	white = 1.0
