class_name Boat
extends Node2D
## THE CAPTAIN'S BOAT ON THE CHART (Godot port, stage 1).
##
## Lives in the World node, which squashes the plane by Chart.GROUND; the
## sprite is counter-squashed because a boat stands up out of the water. Sail
## by clicking where to go, or steer with the keys or a stick.
##
## SAILING IS THE WEB'S (SeaMap.tsx): the boat has a HEADING. The bow comes
## round toward where you point at the rudder's rate (faster from a standstill),
## she picks up along the heading at the rig's rate, sideways drift bleeds off
## (grip), and on a long straight run at speed she reaches full sail. The
## Shipyard's ladders (hull, rudder, rig) and the boat's trim set the numbers:
## top speed SPEED x hull x boat speed; turn TURN x rudder x boat agility;
## pick-up ACCEL x rig x boat agility.
##
## Her wake is laid by the sea's Wake layer (game/wake.gd) from `wake_contact`;
## the lantern is a 2D light that comes up with the dark.

const SPEED: float = 300.0
const ACCEL: float = 2.6
const TURN: float = 2.4
const GRIP: float = 6.0
const FULL_SAIL: float = 1.15
const FULL_SAIL_AFTER: float = 2.5
const ARRIVE: float = 26.0
const SLOW: float = 240.0
const SPRITE_W: float = 210.0
## The fastest any boat goes (the wake and spray scale against it).
const MAX_SPEED: float = SPEED * 1.75 * 1.15

## What she is fitted with (set_fit): hull, rudder and rig multipliers, and the
## boat's own speed and agility from its grade and trim.
var hull: float = 1.0
var rudder: float = 1.0
var rig: float = 1.0
var boat_speed: float = 1.0
var agility: float = 1.0
var lantern_glow: float = 0.34
var heading: float = PI / 2.0
var _straight_t: float = 0.0
var _full: bool = false
## The weather on her (core/weather.gd, set by the Sea each frame): her top
## speed and her turning as multipliers, and its cue in words.
var weather_speed: float = 1.0
var weather_turn: float = 1.0
var weather_cue: String = ""
var full_sail: float = FULL_SAIL
var _sail_mom: float = 1.0
var _last_heading: float = PI / 2.0
var _sway_heading: float = PI / 2.0
## How deep in a squall she is (the sea sets it): the swell takes her harder.
var storm: float = 0.0

var velocity: Vector2 = Vector2.ZERO
## THE WATER UNDER HER (lib/seaFlow, SeaMap.tsx): the lane she is riding,
## the kelp's hold on her, and what to tell the captain about it (the HUD's
## cue chips). hush: the rod is out or a panel is up, so none of it applies.
var hush: bool = false
var cue: Dictionary = { "current": "", "full": false, "kelp": false, "weather": "" }
signal cue_changed(cue: Dictionary)
## She caught a lane or her sails filled: a splash, a buzz.
signal surged
## At the Sea Gate, which holds her back until a raid party is seated at the
## Gunwharf.
signal held_at_gate
## Held on a shut bay's rim; the line says which, and what opens it.
signal held_at_bay(line: String)
## The level wall (Chart.level_wall, set by the sea): the fishing waters past
## r are above her Fishing level, so the hull stops at their rim, sliding
## along it. Only on the fishing side (south); a boat already past it (a level
## lost, an old save) sails free, so she can always come home.
var level_wall: Dictionary = { "r": INF, "line": "" }
var _lane: String = ""
## The turn she is carving (-1 to 1), for the spray off her bow.
var _carve: float = 0.0
var _flip_t: float = 0.0
var _in_lane: bool = false
var _kelp_keep: float = 1.0
var _cue_t: float = 0.0
## Godot: streaks of water rushing past her at full sail or riding a lane.
var _rush: GPUParticles2D
var target: Variant = null
var locked: bool = false
## A fight has her (game/battle_stage.gd): no helm, no shore, no wall.
var hold_still: bool = false
var skipper: Skipper
var _facing: float = -1.0
var lantern: PointLight2D
## The sea's disturbance (set by the sea): casts, bobbers and splashes ring it.
var field: SeaField
## The line went in here (the shoals scatter from it).
signal cast_landed(at: Vector2)
var _line_t: float = 0.0
## Seconds until a thrown hook lands (0: it is in, or was never thrown).
var _land_in: float = 0.0


func _ready() -> void:
	skipper = Skipper.new()
	skipper.water = true
	skipper.scale = Vector2(1.0, 1.0 / Chart.GROUND)
	_rush = GPUParticles2D.new()
	_rush.amount = 46
	_rush.lifetime = 0.55
	_rush.local_coords = false
	_rush.texture = SquallFx._streak()
	_rush.amount_ratio = 0.0
	_rush.z_index = -1
	var rm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	rm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	rm.emission_box_extents = Vector3(170, 120, 0)
	rm.gravity = Vector3.ZERO
	rm.spread = 4.0
	rm.initial_velocity_min = 320.0
	rm.initial_velocity_max = 460.0
	rm.particle_flag_align_y = true
	rm.scale_min = 0.5
	rm.scale_max = 1.0
	var rg: Gradient = Gradient.new()
	rg.set_color(0, Color(0.9, 0.97, 1.0, 0.0))
	rg.add_point(0.3, Color(0.9, 0.97, 1.0, 0.28))
	rg.set_color(rg.get_point_count() - 1, Color(0.9, 0.97, 1.0, 0.0))
	var rt: GradientTexture1D = GradientTexture1D.new()
	rt.gradient = rg
	rm.color_ramp = rt
	_rush.process_material = rm
	add_child(_rush)
	add_child(skipper)
	lantern = PointLight2D.new()
	# A beam, not a glow (Kong: "like a flashlight, pointing where you go").
	lantern.texture = Glow.beam()
	lantern.texture_scale = 2.2
	lantern.color = Color(1.0, 0.8, 0.55)
	lantern.energy = 0.0
	lantern.position = Vector2(0, -20)
	add_child(lantern)


## Under her, north of the seam: the expedition ship (North).
var on_ship: bool = false


## The ship (HullRig: the hull sunk at its waterline, the water it pushes
## aside, its reflection, and how it sits in the swell).
var _ship_rig: HullRig
var _ship_phase: float = randf() * 6.28
var _about_t: float = 0.0


## THE CHANGE OF BOAT (North): over the seam, the ship you own
## for expeditions; back through it, the fishing boat. Drawn as the web's
## Warship (SeaMap.tsx): the hull's sea art (lib/ships.ts seaImageUrl, or an
## equipped ship skin's hull) at her own size (HullViews). IN the water as the fishing boats are (Kong): the hull sinks below
## its waterline through the same waterline shader, the same collar of
## pushed-aside water rings it, and its reflection is the boats' own, a twin
## mirrored about the waterline through the hull-mirror shader, lying down and
## swaying. tex: her side-on picture; HullRig finds the other two.
## THE CROSSING (Kong: "very satisfying and seamless"): with `animate`, a
## pool of light blooms under her (gold going north, sea-blue coming home),
## the hull she leaves fades down into the water and the one she takes rises
## out of it, settling with a little overshoot.
var _swap_tw: Tween


## Whose picture stands over the expedition ship (CaptainFace.of), or "".
var raid_captain: String = ""


func lead(file: String, away: bool) -> void:
	raid_captain = file
	if _ship_rig != null:
		_ship_rig.captain_is(file)
		_ship_rig.captain_away(away)


func set_ship(on: bool, tex: Texture2D = null, animate: bool = false) -> void:
	on_ship = on
	if _swap_tw != null and _swap_tw.is_valid():
		_swap_tw.kill()
	var old_rig: Node2D = _ship_rig
	_ship_rig = null
	if animate:
		_bloom(Color(1.0, 0.8, 0.45) if on else Color(0.45, 0.82, 1.0))
		_spray(on)
		_swap_tw = create_tween().set_parallel()
	# What she leaves: faded down into the water.
	if on:
		if animate:
			_swap_tw.tween_property(skipper, "modulate:a", 0.0, 0.3)
			_swap_tw.chain().tween_callback(func() -> void:
				skipper.visible = false
				skipper.modulate.a = 1.0)
			_swap_tw.set_parallel()
		else:
			skipper.visible = false
	if old_rig != null:
		if animate:
			var fade: Tween = old_rig.create_tween()
			fade.tween_property(old_rig, "modulate:a", 0.0, 0.3)
			fade.tween_callback(old_rig.queue_free)
		else:
			old_rig.queue_free()
	_rush_size(1.0)
	# What she takes: risen out of it.
	if not on:
		skipper.visible = true
		if animate:
			skipper.modulate.a = 0.0
			_swap_tw.tween_property(skipper, "modulate:a", 1.0, 0.5).set_delay(0.18)
		return
	if tex == null:
		return
	var rig: HullRig = HullRig.new()
	rig.tex = tex
	rig.phase = _ship_phase
	rig.face = _facing
	rig.field = field
	add_child(rig)
	rig.captain_is(raid_captain)
	_ship_rig = rig
	_rush_size(rig.box / SPRITE_W)
	if animate:
		rig.rise = 30.0
		rig.modulate.a = 0.0
		_swap_tw.tween_property(rig, "modulate:a", 1.0, 0.5).set_delay(0.15)
		_swap_tw.tween_property(rig, "rise", 0.0, 0.7).set_delay(0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The streaks rushing past her, spread to the hull she is in.
func _rush_size(k: float) -> void:
	(_rush.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(170.0 * k, 120.0 * k, 0)


## A pool of light blooming under her and fading, for the crossing.
## The sea thrown up either side as one hull goes down and the other comes
## up: white water off the beam, arching and falling back.
func _spray(big: bool) -> void:
	for side: float in [-1.0, 1.0]:
		var p: CPUParticles2D = CPUParticles2D.new()
		p.one_shot = true
		p.emitting = false
		p.amount = 46 if big else 30
		p.lifetime = 0.95
		p.explosiveness = 0.85
		p.texture = Glow.radial(32, Color(1, 1, 1), false)
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		p.emission_rect_extents = Vector2(120.0 if big else 70.0, 6.0)
		p.position = Vector2(side * (60.0 if big else 30.0), -4.0)
		p.direction = Vector2(side * 0.55, -1.0).normalized()
		p.spread = 26.0
		p.initial_velocity_min = 260.0 if big else 190.0
		p.initial_velocity_max = 480.0 if big else 330.0
		p.gravity = Vector2(0, 1500.0)
		p.damping_min = 40.0
		p.damping_max = 90.0
		p.scale_amount_min = 0.35
		p.scale_amount_max = 0.95
		var ramp: Gradient = Gradient.new()
		ramp.set_color(0, Color(1, 1, 1, 0.85))
		ramp.set_color(1, Color(0.85, 0.95, 1.0, 0.0))
		p.color_ramp = ramp
		var sc: Curve = Curve.new()
		sc.add_point(Vector2(0, 0.6))
		sc.add_point(Vector2(0.3, 1.0))
		sc.add_point(Vector2(1, 0.4))
		p.scale_amount_curve = sc
		p.z_index = 2
		add_child(p)
		p.emitting = true
		p.finished.connect(p.queue_free)


func _bloom(col: Color) -> void:
	var l: PointLight2D = PointLight2D.new()
	l.texture = Glow.radial(256, col, true)
	l.texture_scale = 3.2
	l.color = col
	l.energy = 0.0
	l.position = Vector2(0, -10)
	add_child(l)
	var tw: Tween = l.create_tween()
	tw.tween_property(l, "energy", 1.5, 0.18).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "energy", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(l.queue_free)


## The Shipyard's refits and the boat's trim, from a profile.
## The Fair wind boost from home (core/home_boosts.gd), 1 without it.
var fair_wind: float = 1.0


func set_fit(p: Dictionary) -> void:
	# The Full Sail skill (port rules) lifts the long-run speed.
	full_sail = float(Rules.skill("full_sail").get("value", FULL_SAIL)) if Rules.has_skill(Js.num(p.get("fishing_xp")), "full_sail") else FULL_SAIL
	hull = Shipyard.effect("hull_speed_tier", Js.num(p.get("hull_speed_tier")))
	rudder = Shipyard.effect("hull_handling_tier", Js.num(p.get("hull_handling_tier")))
	rig = Shipyard.effect("hull_accel_tier", Js.num(p.get("hull_accel_tier")))
	lantern_glow = Shipyard.effect("lantern_tier", Js.num(p.get("lantern_tier")))
	var b: Dictionary = Skipper._find("boats", p.get("equipped_boat"))
	var grade: float = float(b.get("grade", 1.0))
	var trim: float = float(b.get("trim", 0.0))
	boat_speed = grade * (1.0 + trim) * fair_wind
	agility = grade * (1.0 - trim)


## How much room she needs off a shore: a ship is longer than the fishing boat.
func clear() -> float:
	return Chart.HULL if _ship_rig == null else Chart.HULL * 2.4


## EASED IN TO A SHORE: a short drift to `at`, slowing to nothing, then `then`.
## Steering lets her go again.
var _glide_to: Variant = null
var _glide_from: Vector2
var _glide_v: Vector2            # the way she had on, carried in
var _glide_t: float = 0.0
var _glide_s: float = 0.0
var _glide_then: Callable


func gliding() -> bool:
	return _glide_to != null


func glide_to(at: Vector2, then: Callable) -> void:
	if _glide_to != null:
		return
	target = null
	var d: float = position.distance_to(at)
	if d < 30.0:
		velocity = Vector2.ZERO
		then.call()
		return
	_glide_from = position
	_glide_to = at
	_glide_t = 0.0
	_glide_s = clampf(d / 420.0, 0.35, 0.95)
	# Under way already, she keeps her speed and loses it evenly to the stop. (She
	# used to stop dead, then set off again: Kong saw it pulling up to Finn.)
	var way: float = velocity.dot((at - position) / d)
	if way > 60.0:
		_glide_s = clampf(2.0 * d / way, 0.35, 1.5)
	_glide_v = velocity.limit_length(3.0 * d / _glide_s) if way > 0.0 else Vector2.ZERO
	_glide_then = then
	if absf(at.x - position.x) > 40.0:
		face_to(signf(at.x - position.x))


func _glide(delta: float) -> void:
	_glide_t = minf(1.0, _glide_t + delta / _glide_s)
	var k: float = _glide_t * _glide_t * (3.0 - 2.0 * _glide_t)
	var was: Vector2 = position
	position = _glide_from.lerp(_glide_to as Vector2, k) + _glide_v * _glide_s * _glide_t * (1.0 - _glide_t) * (1.0 - _glide_t)
	velocity = (position - was) / maxf(delta, 0.0001)
	skipper.sway(delta, 1.0, 0.0, 0.0)
	if _glide_t >= 1.0:
		_glide_to = null
		velocity = Vector2.ZERO
		if field != null:
			field.drop(position, 90.0 if on_ship else 64.0, 1.6, 0.7)
		_glide_then.call()


func steer(input: Vector2, delta: float) -> void:
	# In a fight (BattleStage) the stage moves her; nothing else does.
	if hold_still:
		velocity = Vector2.ZERO
		if _bow != null:
			_bow.emitting = false
		return
	if _glide_to != null:
		if input.length() > 0.1 or target != null:
			_glide_to = null
		else:
			_glide(delta)
			return
	var top: float = SPEED * hull * boat_speed * weather_speed
	# THE SHIP'S WEIGHT (Kong, 2026-10-09): a ship picks up slower, carries her
	# way longer, comes round wider and drifts more the bigger she is; her top
	# speed is the same. The fishing boat is untouched (heavy < 0).
	var heavy: float = _ship_rig.heft if _ship_rig != null else -1.0
	var acc_k: float = 1.0 if heavy < 0.0 else lerpf(0.8, 0.5, heavy)
	var coast_k: float = 1.0 if heavy < 0.0 else lerpf(0.7, 0.4, heavy)
	var turn_k: float = 1.0 if heavy < 0.0 else lerpf(0.85, 0.6, heavy)
	var grip_k: float = 1.0 if heavy < 0.0 else lerpf(0.8, 0.55, heavy)
	var pivot_k: float = 2.5 if heavy < 0.0 else lerpf(1.6, 0.9, heavy)
	var slow: float = SLOW if heavy < 0.0 else SLOW * lerpf(1.3, 2.0, heavy)
	var order: Variant = null
	var want: float = 0.0
	if not locked:
		if input.length() > 0.1:
			target = null
			order = input.angle()
			want = top * minf(1.0, input.length()) * _sail_mom * _kelp_keep
		elif target != null:
			var to: Vector2 = (target as Vector2) - position
			var d: float = to.length()
			if d < ARRIVE:
				target = null
			else:
				order = to.angle()
				var t: float = clampf((d - ARRIVE) / (slow - ARRIVE), 0.0, 1.0)
				want = top * t * t * (3.0 - 2.0 * t) * _sail_mom * _kelp_keep
	# The bow comes round toward the order, faster from a standstill.
	var spd: float = velocity.length()
	if order != null:
		var stopped: float = 1.0 - minf(1.0, spd / (SPEED * 0.35))
		var max_turn: float = TURN * rudder * agility * weather_turn * turn_k * (1.0 + stopped * pivot_k) * delta
		heading += clampf(wrapf(float(order) - heading, -PI, PI), -max_turn, max_turn)
	# Along the heading she picks up toward the speed she wants; across it the
	# drift bleeds off.
	var h: Vector2 = Vector2.from_angle(heading)
	var n: Vector2 = h.orthogonal()
	var fwd: float = velocity.dot(h)
	var lat: float = velocity.dot(n)
	var align: float = maxf(0.0, 0.5 + 0.5 * cos(heading - float(order))) if order != null else 0.0
	var goal: float = want * align
	var kf: float = 1.0 - exp(-ACCEL * rig * agility * (acc_k if goal > fwd else coast_k) * delta)
	fwd += (goal - fwd) * kf
	lat *= exp(-GRIP * grip_k * delta)
	velocity = h * fwd + n * lat
	var next: Vector2 = position + velocity * delta
	_flow(delta, top, input.length() > 0.1)
	next += _flow_push
	# A gauntlet's maelstrom carries her round and in (and throws her back
	# off the eye's lip).
	if not hush and position.y < -4000.0:
		var wh: Vector2 = CampaignWater.whirl(position)
		if wh != Vector2.ZERO:
			next += wh * delta
			heading += wh.length() * 0.0009 * delta * signf(wh.cross(Vector2.from_angle(heading)))
	# Every island's shore stops the hull.
	var off: Dictionary = Chart.off_shore(next, clear())
	if off["hit"]:
		_glance(next, off["at"], delta)
		next = off["at"]
	# The fog round the anchorage while she has no crew (North).
	var held: Dictionary = North.hold(position, next)
	if held["hit"]:
		_glance(next, held["at"], delta)
		next = held["at"]
		if held["why"] == "gate":
			held_at_gate.emit()
	# A shut bay of the campaign: back on its rim, sliding along it.
	var shut: Dictionary = CampaignWater.hold(next)
	if shut["hit"]:
		next = shut["at"]
		var inward: float = velocity.dot(-(shut["out"] as Vector2))
		if inward > 0.0:
			velocity += (shut["out"] as Vector2) * inward
		target = null
		held_at_bay.emit(str(shut["line"]))
	var wall_r: float = float(level_wall["r"])
	if next.length() >= wall_r and North.is_north(position) and not North.is_north(next):
		# (Coming down over the seam onto water past the wall: held on the seam.)
		next.y = North.seam_y(next.x) - 2.0
		velocity.y = minf(velocity.y, 0.0)
		target = null
		held_at_bay.emit(str(level_wall["line"]))
	elif position.length() < wall_r and next.length() >= wall_r and not North.is_north(next):
		var out: Vector2 = next.normalized()
		next = out * (wall_r - 2.0)
		var outward: float = velocity.dot(out)
		if outward > 0.0:
			velocity -= out * outward
		target = null
		held_at_bay.emit(str(level_wall["line"]))
	position = next
	var speed: float = velocity.length()
	# How she sits: rougher further out, heeling into a turn (away from its
	# centre), the bow lifting with way on.
	var band: float = clampf((position.length() - 1400.0) / 21200.0, 0.0, 1.0)
	var rough: float = 1.0 + band * 1.4 + storm * 1.8
	var turn_rate: float = wrapf(heading - _sway_heading, -PI, PI) / maxf(delta, 0.0001)
	_sway_heading = heading
	var way: float = clampf(speed / (SPEED * hull * boat_speed), 0.0, 1.0)
	var heel: float = clampf(turn_rate * way * 4.0, -7.0, 7.0) * signf(velocity.x if absf(velocity.x) > 1.0 else 1.0)
	var pitch: float = -signf(velocity.x) * way * 2.8 if absf(velocity.x) > 8.0 else 0.0
	skipper.sway(delta, rough, heel, pitch)
	# How hard she is turning at speed, eased so the spray swells and dies.
	_carve = lerpf(_carve, clampf(turn_rate * way * way / 1.3, -1.0, 1.0), 1.0 - exp(-delta * 7.0))
	var spray_k: float = maxf(smoothstep(0.35, 1.0, absf(_carve)) * 0.9, 0.22 * smoothstep(0.75, 1.0, way) + (0.12 if cue["full"] else 0.0))
	_flip_t += delta
	var side: float = -signf(_carve) if absf(_carve) > 0.2 else (1.0 if fmod(_flip_t, 0.24) < 0.12 else -1.0)
	_bow_spray(0.0 if hush or speed < 60.0 else spray_k, side)
	var rk: float = rush()
	_rush.amount_ratio = rk
	_rush.emitting = rk > 0.01
	if speed > 1.0:
		var back: Vector2 = -velocity.normalized()
		(_rush.process_material as ParticleProcessMaterial).direction = Vector3(back.x, back.y, 0)
	lantern.texture_scale = 2.4 + 4.0 * lantern_glow
	# Pointed the way the bow points.
	lantern.rotation = heading
	# A ship comes about only once she is plainly sailing the other way (no
	# flicking on a wobble); the fishing boat turns as it always has.
	var face_to_x: float = (1.0 if velocity.x > 0.0 else -1.0) if (speed > 20.0 and absf(velocity.x) > 8.0) else _facing
	if _ship_rig != null and face_to_x != _facing:
		_about_t = _about_t + delta if absf(velocity.x) > maxf(40.0, speed * 0.3) else 0.0
		if _about_t < 0.12:
			face_to_x = _facing
	else:
		_about_t = 0.0
	if face_to_x != _facing:
		_facing = face_to_x
		skipper.scale.x = -_facing
	if _ship_rig != null:
		# The ship sits in the swell as the fishing boat does (HullRig), the
		# heel and the bow's lift a little less the bigger she is, and comes
		# about through her beam when she turns.
		_ship_rig.turn(_facing)
		if speed > 26.0:
			_ship_rig.aim(Vector2(_facing * absf(velocity.x), velocity.y))
		_ship_rig.rough = rough
		_ship_rig.lean_deg = (heel + pitch) * lerpf(0.9, 0.6, _ship_rig.heft)


## ALONG A SHORE, NOT STUCK ON IT (Kong, 2026-12-28: sailing should feel
## smooth): only the way she has on into the rock is lost, with a little rub,
## so she slides along it. (She used to lose most of her speed every frame she
## touched.) want: where she was going; at: where the shore put her.
func _glance(want: Vector2, at: Vector2, delta: float) -> void:
	var out: Vector2 = (at - want).normalized()
	var spd: float = velocity.length()
	var inward: float = -velocity.dot(out)
	if inward > 0.0:
		velocity += out * inward
	# Met at a slant, the shore turns her: her bow comes round along it and
	# much of her way goes with it. Met head on, she stops.
	var along: Vector2 = out.orthogonal()
	if along.dot(Vector2.from_angle(heading)) < 0.0:
		along = -along
	var slant: float = along.dot(Vector2.from_angle(heading))
	if inward > 0.0 and velocity.dot(along) > 0.0:
		var kept: float = lerpf(velocity.length(), spd, slant * 0.75)
		# (Eased down over a few frames, never a jolt.)
		if slant > 0.35:
			kept = maxf(kept, spd - 1000.0 * delta)
		velocity = along * kept
	if Vector2.from_angle(heading).dot(out) < 0.0:
		heading += wrapf(along.angle() - heading, -PI, PI) * (1.0 - exp(-10.0 * slant * slant * delta))
	velocity *= exp(-0.4 * delta)


## WHITE WATER OFF THE BOW: a few flecks at a good pace, a sheet of them off
## the outside of a hard turn, thrown up and falling back. k: how much, 0 to 1.
var _bow: GPUParticles2D


func _bow_spray(k: float, side: float) -> void:
	if _bow == null:
		_bow = GPUParticles2D.new()
		_bow.amount = 54
		_bow.lifetime = 0.55
		_bow.local_coords = false
		_bow.texture = _fleck()
		_bow.z_index = 1
		var m: ParticleProcessMaterial = ParticleProcessMaterial.new()
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		m.emission_box_extents = Vector3(20, 8, 0)
		m.spread = 24.0
		m.gravity = Vector3(0, 900.0 / Chart.GROUND, 0)
		m.scale_min = 0.25
		m.scale_max = 0.8
		m.angle_max = 360.0
		var sc: Curve = Curve.new()
		sc.add_point(Vector2(0, 0.7))
		sc.add_point(Vector2(0.35, 1.0))
		sc.add_point(Vector2(1, 0.0))
		var st: CurveTexture = CurveTexture.new()
		st.curve = sc
		m.scale_curve = st
		m.color = Color(0.87, 0.95, 0.92, 0.85)
		_bow.process_material = m
		add_child(_bow)
	_bow.amount_ratio = clampf(k, 0.0, 1.0)
	_bow.emitting = k > 0.02
	if k <= 0.02:
		return
	var c: Dictionary = wake_contact()
	_bow.position = Vector2(float(c["x"]), float(c["y"])) - position
	var h: Vector2 = Vector2.from_angle(heading)
	var out: Vector2 = h.orthogonal() * side
	var big: float = 1.0 if _ship_rig == null else 1.5
	var throw: Vector2 = velocity * 0.45 + out * (110.0 + 130.0 * k) + Vector2(0.0, -(230.0 + 150.0 * k) / Chart.GROUND)
	var pm: ParticleProcessMaterial = _bow.process_material
	pm.direction = Vector3(throw.x, throw.y, 0)
	pm.initial_velocity_min = throw.length() * 0.55 * big
	pm.initial_velocity_max = throw.length() * big


static var _fleck_tex: ImageTexture


## A drop as a brush leaves it: flat, hard-edged, longer than it is wide.
static func _fleck() -> ImageTexture:
	if _fleck_tex == null:
		var im: Image = Image.create(20, 12, false, Image.FORMAT_RGBA8)
		for y: int in 12:
			for x: int in 20:
				var d: float = Vector2((x - 9.5) / 9.0, (y - 5.5) / 5.0).length()
				im.set_pixel(x, y, Color(1, 1, 1, clampf((1.0 - d) * 6.0, 0.0, 1.0)))
		_fleck_tex = ImageTexture.create_from_image(im)
	return _fleck_tex


## Where her wake starts (SeaMap.tsx): the cutwater, 40px toward the bow and
## 21px down the sprite, and under the keel (34px down) for the rings at rest.
## Force is the share of her speed, nothing under 26px/s.
const BOW_X: float = (0.308 - 0.5) * SPRITE_W
const BOW_DOWN: float = (0.599 - 0.5) * SPRITE_W
const KEEL_Y: float = 34.0
## Her outline on the water (RestRipple): its middle, down the sprite, and
## half her length and beam there.
const REST_DOWN: float = 17.0
const REST_LONG: float = 54.0
const REST_BEAM: float = 18.0


func wake_contact() -> Dictionary:
	var speed: float = velocity.length()
	if _ship_rig != null:
		var c: Dictionary = _ship_rig.wake_contact("me", position)
		c["ang"] = atan2(velocity.y, velocity.x) if speed > 1.0 else heading
		c["force"] = minf(1.0, speed / (SPEED * 0.9)) if speed > 26.0 else 0.0
		return c
	var web_facing: float = signf(skipper.scale.x)
	return {
		"id": "me", "x": position.x + web_facing * BOW_X - 1.0, "y": position.y + BOW_DOWN / Chart.GROUND,
		"cx": position.x - 1.0, "cy": position.y + KEEL_Y / Chart.GROUND,
		"ang": atan2(velocity.y, velocity.x) if speed > 1.0 else heading,
		"force": minf(1.0, speed / (SPEED * 0.9)) if speed > 26.0 else 0.0, "scale": 1.0,
		"hx": position.x, "hy": position.y + REST_DOWN / Chart.GROUND, "hl": REST_LONG, "hw": REST_BEAM,
	}


## The same for anyone else on the water, from where they are and which way
## they face; the wake reads their speed and heading off their movement.
static func contact_for(id: String, at: Vector2, sk: Skipper) -> Dictionary:
	var f: float = signf(sk.scale.x) if sk != null else 1.0
	return {
		"id": id, "x": at.x + f * BOW_X - 1.0, "y": at.y + BOW_DOWN / Chart.GROUND,
		"cx": at.x - 1.0, "cy": at.y + KEEL_Y / Chart.GROUND, "scale": 1.0,
		"hx": at.x, "hy": at.y + REST_DOWN / Chart.GROUND, "hl": REST_LONG, "hw": REST_BEAM,
	}


var _flow_push: Vector2 = Vector2.ZERO


## The current, the kelp and the sails (SeaMap.tsx's frame loop, as the web
## runs it): the lane carries her along it at up to 55% of base speed (and the
## spot she was told to sail to with her, when she is nearly there); the kelp
## holds her to 60%; a clean straight run at speed fills her sails to 1.15.
func _flow(delta: float, top: float, steering: bool) -> void:
	_flow_push = Vector2.ZERO
	var way: String = ""
	var full: bool = false
	if not hush:
		var cur: Dictionary = SeaFlow.current_at(position.x, position.y, _lane)
		_lane = cur["id"]
		var k: float = float(cur["k"])
		var u: Vector2 = cur["u"]
		if k > 0.0:
			var push: float = float(SeaFlow.flow()["push"]) * SPEED * k * delta
			_flow_push = u * push
			if not steering and target != null and ((target as Vector2) - position).length() < SLOW:
				target = (target as Vector2) + u * push
		var lane_now: bool = k > (0.25 if _in_lane else 0.35)
		if lane_now and not _in_lane:
			surged.emit()
		_in_lane = lane_now
		if lane_now:
			var sp: float = velocity.length()
			var dot: float = velocity.dot(u) / sp if sp > 20.0 else 1.0
			var prev: String = cue["current"]
			way = "with" if dot > (0.35 if prev == "with" else 0.55) else ("against" if dot < (-0.35 if prev == "against" else -0.55) else "across")
		var keep_to: float = 1.0 - (1.0 - float(SeaFlow.flow()["keep"])) * SeaFlow.kelp_at(position.x, position.y)
		_kelp_keep += (keep_to - _kelp_keep) * (1.0 - exp(-4.0 * delta))
		var turn: float = wrapf(heading - _last_heading, -PI, PI)
		_last_heading = heading
		var fast: bool = velocity.length() > top * 0.75 * _kelp_keep
		if fast and absf(turn) / maxf(delta, 0.0001) < 0.5:
			_straight_t += delta
		else:
			_straight_t = maxf(0.0, _straight_t - delta * 4.0)
		full = _straight_t > (FULL_SAIL_AFTER - 0.5 if _full else FULL_SAIL_AFTER)
		if full and not _full:
			surged.emit()
		_full = full
		_sail_mom += ((full_sail if full else 1.0) - _sail_mom) * (1.0 - exp(-3.0 * delta))
	else:
		_kelp_keep += (1.0 - _kelp_keep) * (1.0 - exp(-4.0 * delta))
		_sail_mom += (1.0 - _sail_mom) * (1.0 - exp(-3.0 * delta))
		_straight_t = 0.0
		_full = false
		_in_lane = false
		_lane = ""
	var kelp_now: bool = _kelp_keep < 0.9
	_cue_t += delta
	if (cue["current"] != way or cue["full"] != full or cue["kelp"] != kelp_now or cue.get("weather", "") != weather_cue) and _cue_t > 0.3:
		_cue_t = 0.0
		cue = { "current": way, "full": full, "kelp": kelp_now, "weather": weather_cue }
		cue_changed.emit(cue)


## How hard the water is rushing past her: full sail, riding a lane.
func rush() -> float:
	var riding: bool = cue["current"] == "with" and velocity.length() > SPEED * hull * boat_speed * 0.3
	return 1.0 if (cue["full"] and riding) else (0.6 if cue["full"] else (0.3 if riding else 0.0))


func facing() -> float:
	return _facing


func set_pose(pose: String) -> void:
	var was: String = skipper.frame
	skipper.set_frame(pose)
	if pose != "wait":
		_land_in = 0.0
	elif was == "cast":
		# Let go: it has its flight to make first.
		_land_in = Motion.CAST_FLY_S
	elif was != "wait":
		_line_landed()


## The line lands: a ring where it went in.
func _line_landed() -> void:
	if field == null:
		return
	field.drop(hook_at(), 52.0, 2.4)
	_line_t = 1.7
	cast_landed.emit(hook_at())


## Where the line meets the water while she waits (the sheet's painted ring:
## FishingLine.PTS, out past the rod's tip: a throw goes somewhere), on the plane.
## A nibble: the bobber dips, a small ring, a soft plip.
func nibble() -> void:
	skipper.line_dip_t = skipper.line_clock
	if field != null:
		field.drop(hook_at(), 26.0, 1.3, 0.8)
	Sound.plip()


func hook_at() -> Vector2:
	var x: float = -105.0 - 16.8 + FishingLine.PTS["wait"][1].x / 900.0 * 210.0 + skipper.pose_shift.x
	var y: float = -93.3 - 48.5 + FishingLine.PTS["wait"][1].y / 800.0 * 186.7 + skipper.pose_shift.y
	return position + Vector2(x * signf(skipper.scale.x), y / Chart.GROUND)


func _process(delta: float) -> void:
	# The line stays in the water where its rings are, whatever the swell does
	# to the hull.
	skipper.line_spot = (get_parent() as Node2D).to_global(hook_at()) if skipper.frame == "wait" and get_parent() is Node2D else null
	# The bobber, twitching now and then while she waits.
	# Where the line goes in: small rings, steadily, on the sea's own
	# perspective (the sheet's painted ripple is gone; it was flatter).
	if _land_in > 0.0:
		_land_in -= delta
		if _land_in > 0.0:
			return
		_line_landed()
	if field != null and skipper.frame == "wait":
		_line_t -= delta
		if _line_t <= 0.0:
			_line_t = randf_range(2.4, 4.2)
			field.drop(hook_at(), randf_range(18.0, 30.0), 2.6, 0.6)


func set_look(look: Dictionary) -> void:
	skipper.set_look(look)


## THE CATCH SPLASH in front of the bow (app/(app)/sea/seaSplash.ts): droplets
## thrown up and falling back, a ring spreading on the water; bigger, and
## part gold, on a perfect.
func splash(perfect: bool, world_at: Variant = null) -> void:
	var facing: float = _facing
	var at: Vector2 = Vector2(facing * 150.0, 70.0) if world_at == null else (world_at as Vector2) - position
	var p: GPUParticles2D = GPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 34 if perfect else 22
	p.lifetime = 0.78
	p.local_coords = false
	p.texture = Glow.radial(16, Color.WHITE)
	var m: ParticleProcessMaterial = ParticleProcessMaterial.new()
	m.direction = Vector3(0, -1, 0)
	m.spread = 55.0
	m.initial_velocity_min = 160.0 * (1.25 if perfect else 1.0)
	m.initial_velocity_max = 320.0 * (1.25 if perfect else 1.0)
	m.gravity = Vector3(0, 620.0 / Chart.GROUND, 0)
	m.scale_min = 0.25
	m.scale_max = 0.5
	m.lifetime_randomness = 0.45
	var g: Gradient = Gradient.new()
	g.set_color(0, Dial.GOLD if perfect else Color(0.9, 0.97, 1.0))
	g.set_color(1, Color(0.9, 0.97, 1.0, 0.0))
	var ramp: GradientTexture1D = GradientTexture1D.new()
	ramp.gradient = g
	m.color_ramp = ramp
	p.process_material = m
	p.position = at
	add_child(p)
	p.emitting = true
	if field != null:
		field.ring(position + at, 160.0 if perfect else 115.0, 1.7, 0.45)
		field.drop(position + at, 120.0 if perfect else 88.0, 1.7)
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)
	# Every splash is heard where it lands (the catch, the perfect's leap).
	Sound.splash()


## Turned to face one way and held there (a fight: the line faces the enemy).
func face_to(f: float) -> void:
	_facing = signf(f)
	skipper.scale.x = -_facing
	# The hull too, at once (Kong, 2026-10-05: in a fight she is held still,
	# and the hull is otherwise only turned while she sails, so a Man-o-War,
	# painted bow-left, went into a fight facing away from the enemy).
	if _ship_rig != null:
		_ship_rig.aim(Vector2(_facing, 0), true)



## In a fight: a blow, her guns' recoil or a swerve (HullRig.react).
func react(lean: float, shove: Vector2, tint: float = 0.0) -> void:
	if _ship_rig != null:
		_ship_rig.react(lean, shove, tint)


func flash_white() -> void:
	if _ship_rig != null:
		_ship_rig.flash_white()
