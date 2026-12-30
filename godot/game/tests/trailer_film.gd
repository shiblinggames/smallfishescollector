class_name TrailerFilm
extends TrailerShots
## THE SECOND TRAILER'S SHOTS (Kong, 2026-12-30: "we can make a much much
## better trailer now"): things happening, not menus. Same rig as TrailerShots
## (a MARK where the shot starts, MOVIE_S long); words are laid on in the cut.

## The film's own clock: runs on the movie's frames, not the wall's, from the
## moment SHOT_T gave. ahead: jumped forward past a wait. rate: how fast.
var _base: float = 0.0
var _f0: int = 0
var _ahead: float = 0.0


func run(t: SceneTree, s: Sea, h: FishingHud, prof: Dictionary, clip: String) -> void:
	tree = t
	sea = s
	hud = h
	p = prof
	_f0 = Engine.get_process_frames()
	_base = Clock.now_ms()
	match clip:
		"open": await _open()
		"cast1": await _angle({ "at": Vector2(-1900, 2050), "zoom": 2.1, "fish": 12.0, "whole": true })
		"q_storm": await _angle({ "at": Vector2.from_angle(1.15) * 6000.0, "zoom": 1.9, "fish": 67.0, "front": "storm" })
		"q_deep": await _angle({ "at": Vector2.from_angle(1.15) * 9800.0, "zoom": 1.9, "fish": 40.0 })
		"q_abyss": await _angle({ "at": Vector2.from_angle(1.15) * 14500.0, "zoom": 1.9, "fish": 41.0 })
		"mates": await _arrive()
		"sunset": await _sunset()
		"landlord": await _landlord()
		"landed": await _landed()
		"home": await _home()
		"forge2": await _forge2()
		"dusk": await _dusk()
		"line": await _line("round")
		"xfire": await _line("xfire")
		"chase": await _chase()
		"fuse": await _fuse()
		"dive2": await _dive2()
		_: await super.run(t, s, h, prof, clip)


func _secs() -> float:
	return float(OS.get_environment("MOVIE_S")) if OS.get_environment("MOVIE_S") != "" else 6.0


func _roll() -> void:
	Clock.install(func() -> float: return _base + (Engine.get_process_frames() - _f0) * 1000.0 / 60.0 + _ahead)


## Every water open, a good rod: so any sea can be fished.
func _seasoned() -> void:
	p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[80]) + 40.0
	p["claimed_fishing_levels"] = 200.0
	p["finn_quests_done"] = Finn.quests().map(func(q: Dictionary) -> String: return str(q["id"]))
	p["finn_quest"] = null
	p["rod_tier"] = 5.0
	p["hook_tier"] = 4.0
	p["line_tier"] = 3.0
	p["reel_tier"] = 3.0
	hud._level_seen = sea.session.level()
	sea.session.changed.emit()
	hud.refresh()


## Friends in ships and boats of their own, not copies of yours.
const LOOKS: Array = [
	{ "color": "ruby", "hat": "golden", "boat": "fire", "pet": "parrot_red" },
	{ "color": "sky", "hat": "sky", "boat": "ice", "pet": "seal_gray" },
	{ "color": "lavender", "hat": "purple", "boat": "celestial", "pet": "monkey_golden" },
]


func _friends(names: Array) -> void:
	for i: int in names.size():
		var m: Shipmate = sea._mate(str(names[i]).to_lower())
		m.set_mate_name(str(names[i]))
		m.set_look(Skipper.look_of(p).merged(LOOKS[i % LOOKS.size()], true))
		_mates.append(m)


func _wait_s(s: float) -> void:
	for f: int in int(round(s * 60.0)):
		await tree.process_frame


# ── The sea ───────────────────────────────────────────────────────────────────

## THE OPEN: full sail on a bright morning, dolphins up through the bow wave.
func _open() -> void:
	_roll()
	_clean()
	var b: Boat = sea._boat
	b.position = Vector2(-3600, 4500)
	b.heading = 0.05
	b.target = b.position + Vector2(9000, 300)
	sea._zoom_to = 2.15
	sea._camera.zoom = Vector2.ONE * 2.15
	await _wait_s(2.0)
	var bd: Dictionary = Sightings.def("dolphins")
	var be: Dictionary = { "key": "film", "id": "dolphins", "t0": Clock.now_ms() - 12000.0, "dur": float(bd["dur"]), "at": Vector2.ZERO, "dir": 0.03, "ph": 0.4, "n": 6, "seed": 5 }
	be["at"] = b.position + Vector2(480, 60) - Sightings.pos(be, 12.0)
	Sightings.forced = [be]
	await _wait_s(1.0)
	var zt: Tween = sea.create_tween()
	zt.tween_property(sea, "_zoom_to", 1.7, _secs()).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_mark()
	for f: int in int(_secs() * 60.0):
		if f % 6 == 0 and OS.get_environment("PODS") != "":
			for h2: Node in sea._beasts._live.values():
				print("POD ", f, " ", h2.k, " ", h2.at - b.position, " ", h2.visible, " ", h2._join, " ", b.velocity.length())
		await tree.process_frame
	print("END ", Engine.get_frames_drawn())


## A CATCH: the cast (whole), or only the dial, the perfect and the fish.
func _angle(o: Dictionary) -> void:
	_seasoned()
	var b: Boat = sea._boat
	b.position = o["at"]
	if o.has("front"):
		for k: int in 900:
			var fr: Dictionary = Weather.front(int(floor(Clock.now_ms() / Weather.SLOT_MS)) + k)
			if fr.is_empty() or fr["kind"] != o["front"]:
				continue
			var pt: Vector2 = Weather.passage(fr, b.position)
			var tm: float = lerpf(pt.x, pt.y, 0.45)
			var day: float = fposmod(tm / SeaClock.CYCLE_MS, 1.0)
			if day < 0.22 or day > 0.75:
				_base = tm
				break
	_roll()
	sea._zoom_to = o["zoom"]
	sea._camera.zoom = Vector2.ONE * float(o["zoom"])
	_clean(["_dial", "_card", "_status"])
	await _wait_s(5.0 if o.has("front") else 1.0)
	if o.get("whole", false):
		_mark()
		await _wait_s(0.3)
	await hud.cast()
	hud._shot["fishId"] = o["fish"]
	hud._shot["catchDifficulty"] = 3.0
	hud._shot["biteRarity"] = 4.0
	if Js.obj(p.get("pending_cast")).size() > 0:
		p["pending_cast"]["fishId"] = o["fish"]
	await _wait_s(1.5)
	_ahead += float(hud._shot.get("waitMs", 5000.0)) + 1000.0
	hud._wait_left = 0.35
	var guard: int = 0
	while hud.phase != "hooked" and guard < 900:
		guard += 1
		await tree.process_frame
	if not o.get("whole", false):
		await _wait_s(0.15)
		_mark()
	await _wait_s(0.5)
	await _strike_true()
	print("STRUCK ", Engine.get_frames_drawn())
	await _hold()


## FRIENDS SAIL IN: two boats come up beside you, and the lines go out.
func _arrive() -> void:
	_seasoned()
	_roll()
	_clean()
	for k: Variant in sea._spots:
		var sp: Variant = sea._spots[k]
		if sp is CanvasItem and is_instance_valid(sp):
			(sp as CanvasItem).visible = false
	sea._spot_t = -1.0e9
	var b: Boat = sea._boat
	b.position = Vector2(-1900, 2050)
	sea._zoom_to = 1.4
	sea._camera.zoom = Vector2.ONE * 1.4
	_friends(["Ben", "Cal", "Dot"])
	var ends: Array = [Vector2(-360, -170), Vector2(370, -140), Vector2(300, 210)]
	var starts: Array = [Vector2(-1500, -420), Vector2(1550, -330), Vector2(1400, 620)]
	hud.cast()
	hud._wait_left = 60.0
	var n: int = int(_secs() * 60.0)
	for f: int in range(-50, n):
		if f == 0:
			_mark()
		for i: int in 3:
			var u: float = clampf((f + 50 - i * 12) / 170.0, 0.0, 1.0)
			var e: float = 1.0 - pow(1.0 - u, 2.6)
			var at: Vector2 = b.position + (starts[i] as Vector2).lerp(ends[i], e)
			var v: Vector2 = ((ends[i] as Vector2) - starts[i]) * (2.6 * pow(1.0 - u, 1.6)) / 170.0 * 60.0
			var pose: String = "rest" if u < 1.0 else ("cast" if f + 50 - i * 12 < 200 else "wait")
			(_mates[i] as Shipmate).state({ "x": at.x, "y": at.y, "vx": v.x, "vy": v.y, "facing": 1.0 if i == 0 else -1.0, "pose": pose })
		await tree.process_frame
	print("END ", Engine.get_frames_drawn())


## THE LAST SHOT: the crew back at their lines as the sun goes, the view
## drawing slowly away.
func _sunset() -> void:
	_roll()
	_clean()
	sea._spot_t = -1.0e9
	var b: Boat = sea._boat
	b.position = Vector2(-1900, 2050)
	sea._zoom_to = 2.0
	sea._camera.zoom = Vector2.ONE * 2.0
	_friends(["Ben", "Cal", "Dot"])
	var at: Array = [Vector2(-300, -120), Vector2(320, -110), Vector2(230, 170)]
	hud.cast()
	hud._wait_left = 60.0
	var n: int = int(_secs() * 60.0)
	for f: int in range(-100, n):
		if f == 0:
			_mark()
			var zt: Tween = sea.create_tween()
			zt.tween_property(sea, "_zoom_to", 1.35, _secs()).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		for i: int in 3:
			var q: Vector2 = b.position + (at[i] as Vector2)
			(_mates[i] as Shipmate).state({ "x": q.x, "y": q.y, "vx": 0.0, "vy": 0.0, "facing": 1.0 if i == 0 else -1.0, "pose": "wait" })
		await tree.process_frame
	print("END ", Engine.get_frames_drawn())


## NIGHT COMING ON: the crew under sail, the light going, lanterns lit.
func _dusk() -> void:
	_clean()
	var b: Boat = sea._boat
	b.position = Vector2(-3600, 4500)
	b.heading = 0.05
	b.target = b.position + Vector2(9000, 300)
	sea._zoom_to = 1.4
	sea._camera.zoom = Vector2.ONE * 1.4
	_friends(["Ben", "Cal", "Dot"])
	_offsets = [Vector2(-300, -190), Vector2(-330, 200), Vector2(280, 210)]
	var t0: float = _base
	var n: int = int(_secs() * 60.0)
	var now: Array = [t0]
	Clock.install(func() -> float: return now[0])
	for f: int in 90:
		_keep()
		await tree.process_frame
	_mark()
	for f: int in n:
		now[0] = t0 + SeaClock.CYCLE_MS * 0.2 * smoothstep(0.0, 1.0, f / float(n))
		_keep()
		await tree.process_frame
	print("END ", Engine.get_frames_drawn())


# ── Fishing together ──────────────────────────────────────────────────────────

var _net: CrewNet
var _hst: Dictionary


func _patch() -> void:
	_seasoned()
	_roll()
	_net = CrewNet.new()
	_net.key = "anna"
	tree.root.add_child(_net)
	sea.net = _net
	_friends(["Ben", "Cal", "Dot"])
	var at: Array = [Vector2(620, -60), Vector2(-600, 90), Vector2(560, 380)]
	for i: int in 3:
		var hp: Vector2 = CrewHunt.spot() + (at[i] as Vector2)
		(_mates[i] as Shipmate).state({ "x": hp.x, "y": hp.y, "facing": -1.0 if i != 1 else 1.0, "pose": "wait" })
	sea._boat.position = CrewHunt.spot() + Vector2(-40, 330)
	sea._landlord = GreatShadow.put(sea, CrewHunt.def())
	var hv: CrewHuntView = CrewHuntView.new()
	hv.sea = sea
	hv.hunt = _net.hunt
	hv.my_key = "anna"
	sea._hud_layer.add_child(hv)
	sea._hunt = hv
	var rows: Array = []
	for r: Array in [["anna", "Anna", 6, 9], ["ben", "Ben", 8, 11], ["cal", "Cal", 5, 9], ["dot", "Dot", 7, 10]]:
		rows.append({ "key": r[0], "name": r[1], "dark": false, "pulled": false, "perfects": r[2], "tries": r[3] })
	_hst = { "phase": "fight", "why": "", "rows": rows, "part": 0, "left": 60.0, "full": 120.0, "chain": 3, "pull": false, "last": {}, "won": {}, "secs": 214.0, "pullSecs": 11.0 }
	await _wait_s(1.0)


func _blow(i: int, n: int, hit: float) -> void:
	_hst["chain"] = int(_hst["chain"]) + 1
	_hst["left"] = maxf(0.0, float(_hst["left"]) - hit)
	_hst["rows"][i]["perfects"] = int(_hst["rows"][i]["perfects"]) + 1
	_hst["last"] = { "n": n, "key": _hst["rows"][i]["key"], "name": _hst["rows"][i]["name"], "result": "perfect", "off": hit, "lit": "" }
	_net.hunt._state(_hst.duplicate(true))


## THE LANDLORD: perfects passed round the crew, then all of them at once.
func _landlord() -> void:
	await _patch()
	_net.hunt._state(_hst.duplicate(true))
	await _wait_s(1.4)
	var fight: CrewHuntView.Fight = sea._hunt._fight
	var guard: int = 0
	while not fight.dial.spinning and guard < 200:
		guard += 1
		await tree.process_frame
	_mark()
	await _wait_s(0.35)
	_blow(1, 1, 9.0)
	await _wait_s(0.45)
	_blow(2, 2, 11.0)
	guard = 0
	while fight.dial.zone_at(fight.dial.angle) != "perfect" and guard < 400:
		guard += 1
		await tree.process_frame
	fight.dial.strike()
	print("STRUCK ", Engine.get_frames_drawn())
	_blow(0, 3, 13.0)
	await _wait_s(0.6)
	_blow(3, 4, 15.0)
	await _wait_s(0.7)
	_hst["pull"] = true
	_hst["left"] = 0.0
	_net.hunt._state(_hst.duplicate(true))
	for i: int in [1, 3, 2]:
		await _wait_s(0.42)
		_hst["rows"][i]["pulled"] = true
		_blow(i, 5 + i, 0.0)
	guard = 0
	while not fight.dial.spinning and guard < 200:
		guard += 1
		await tree.process_frame
	guard = 0
	while fight.dial.zone_at(fight.dial.angle) != "perfect" and guard < 400:
		guard += 1
		await tree.process_frame
	fight.dial.strike()
	print("STRUCK2 ", Engine.get_frames_drawn())
	_hst["rows"][0]["pulled"] = true
	_blow(0, 9, 0.0)
	await _hold()


func _landed() -> void:
	await _patch()
	_hst["phase"] = "won"
	_hst["won"] = { "secs": 171.0, "best": true, "first": false, "was": 198.0, "pay": { "anna": { "xp": 876.0, "coin": 1500.0 } } }
	_mark()
	sea._hunt._landed(_hst)
	await _hold()


# ── The Homestead, raised in one shot ─────────────────────────────────────────

## Holds the view where a shot wants it, after the sea has set its own.
class Cam:
	extends Node
	var sea: Sea
	var at: Vector2
	var zoom: float = 1.0

	func _init() -> void:
		process_priority = 1000

	func _process(_d: float) -> void:
		sea._camera.zoom = Vector2.ONE * zoom
		sea._camera.position = Vector2(at.x, at.y * Chart.GROUND)


## A puff of dust off fresh ground, thrown up as a building lands.
class Dust:
	extends Node2D
	var t: float = 0.0
	var wide: float = 200.0
	var bits: Array = []

	func _ready() -> void:
		z_index = 6
		for k: int in 26:
			bits.append([Vector2(randf_range(-0.5, 0.5) * wide, randf_range(-10, 8)), Vector2(randf_range(-60, 60), randf_range(-60, -14)), randf_range(0.2, 0.36) * wide * 0.5, randf_range(0.7, 1.15)])

	func _process(d: float) -> void:
		t += d
		queue_redraw()
		if t > 1.3:
			queue_free()

	func _draw() -> void:
		for b: Array in bits:
			var u: float = t / float(b[3])
			if u >= 1.0:
				continue
			var r: float = float(b[2]) * (0.5 + 0.9 * sqrt(u))
			var c: Vector2 = (b[0] as Vector2) + (b[1] as Vector2) * t * (1.6 - 0.6 * u)
			draw_texture_rect(FxSheet.glow(), Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(0.93, 0.87, 0.74, 0.5 * (1.0 - u) * (1.0 - u)))


func _house(tier: int, share: float, yard: Array) -> void:
	var hs: Dictionary = { "house": float(tier), "name": "Salt Hollow", "furniture": {}, "owned": [], "pinned": [] }
	var ys: Dictionary = {}
	var defs: Array = HomeWorks.yards()
	for i: int in mini(yard.size(), defs.size()):
		if int(yard[i]) > 0:
			ys[defs[i]["id"]] = { "level": float(yard[i]) }
	hs["yards"] = ys
	sea.session.store.save["homestead"] = hs
	if share > 0.0:
		hs["works"] = { "house": float(tier + 1), "size": 1.0, "got": {}, "by": { "a": {} } }
		for g: String in Js.obj(HomeWorks.plan(sea.session.store).get("goods")):
			hs["works"]["got"][g] = ceil(HomeWorks.need(sea.session.store, g) * share)
	sea.refresh_home()


func _home() -> void:
	_clean()
	sea._portal.visible = false
	sea.session.save.erase("charter")
	_house(0, 0.0, [])
	var port: Dictionary = Chart.port("home")
	sea._boat.position = Vector2(float(port["x"]) - 2600.0, float(port["y"]) + 1900.0)
	var cam: Cam = Cam.new()
	cam.sea = sea
	cam.at = Vector2(float(port["x"]), float(port["y"]) + 30.0)
	cam.zoom = 0.98
	tree.root.add_child(cam)
	# The whole build in a day: morning at the shack, lamplight at the Castle.
	var t0: float = _base
	var now: Array = [t0]
	Clock.install(func() -> float: return now[0])
	await _wait_s(1.5)
	# [beat, tier, how far the next is along, the yard's levels]
	const BEAT: float = 60.0 / 86.0
	var steps: Array = [
		[1.0, 0, 0.5, []], [2.0, 1, 0.0, [1]],
		[3.0, 1, 0.9, [1, 1]], [4.0, 2, 0.0, [1, 1, 1]],
		[5.0, 2, 0.9, [2, 1, 1, 1]], [6.0, 3, 0.0, [2, 2, 1, 1, 1]],
		[7.0, 3, 0.9, [2, 2, 2, 2, 1, 1]], [8.0, 4, 0.0, [3, 2, 2, 2, 2, 2]],
		[9.0, 4, 0.5, [3, 3, 3, 2, 2, 2]], [9.5, 4, 0.99, [3, 3, 3, 3, 3, 3]], [10.0, 5, 0.0, [3, 3, 3, 3, 3, 3]],
	]
	_mark()
	var k: int = 0
	var n: int = int(_secs() * 60.0)
	var land: Array = Js.list(Rules.data().get("homeLand"))
	var want_at: Vector2 = cam.at
	var want_z: float = cam.zoom
	for f: int in n:
		var s: float = f / 60.0
		now[0] = t0 + SeaClock.CYCLE_MS * 0.52 * smoothstep(0.0, 1.0, clampf(s / (10.6 * BEAT), 0.0, 1.0))
		if k < steps.size() and s >= float(steps[k][0]) * BEAT:
			var st: Array = steps[k]
			k += 1
			_house(int(st[1]), float(st[2]), st[3])
			var row: Array = land[mini(int(st[1]), land.size() - 1)]
			want_at = Vector2(float(row[0]), float(row[1]) - 10.0)
			want_z = 0.98 * pow(460.0 / float(row[2]), 0.82)
			if int(st[1]) == 5:
				want_z *= 0.86
				want_at.y -= 90.0
			var hs: Sprite2D = sea._home_house if float(st[2]) == 0.0 else sea._home_site
			if hs != null and is_instance_valid(hs):
				var full: Vector2 = hs.scale
				var tw: Tween = hs.create_tween()
				tw.tween_property(hs, "scale", full, 0.34).from(full * Vector2(0.97, 0.72)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				var du: Dust = Dust.new()
				du.wide = hs.texture.get_width() * full.x * 0.8
				# At its foot, whatever its picture hangs from.
				var box: Rect2 = hs.get_rect()
				du.position = hs.position + Vector2(box.get_center().x * full.x, (box.end.y - box.size.y * 0.1) * full.y)
				hs.get_parent().add_child(du)
			if float(st[2]) == 0.0:
				if int(st[1]) == 5:
					Sound.boom()
					Sound.bell()
				else:
					Sound.anvil(true)
			else:
				Sound.anvil(false)
		cam.at = cam.at.lerp(want_at, 1.0 - exp(-1.0 / 60.0 * 4.5))
		cam.zoom = lerpf(cam.zoom, want_z, 1.0 - exp(-1.0 / 60.0 * 4.5))
		await tree.process_frame
	print("END ", Engine.get_frames_drawn())


# ── The Forge ─────────────────────────────────────────────────────────────────

func _forge2() -> void:
	_items_owned()
	p["gauntlet_upgrades"] = ["forge"]
	p["dons_gauntlet_upgrades"] = ["dg_abyssal_forge", "dg_abyssal_accel"]
	p["gauntlet_fathoms"] = 340.0
	p["forge_scrap"] = 60.0
	p["forge_recipes_learned"] = ["heavy_gunners_sight", "dreadnought_cannon", "marauders_cannon", "last_bastion", "emberfrost_cannonball"]
	hud._set_phase("idle")
	hud._dial.visible = false
	sea._dock("forge_isle")
	await _wait_s(0.3)
	var fb: ForgeBench = null
	for n: Node in sea._room_layer.get_children():
		if n is ForgeBench:
			fb = n
	fb._tab = "anvil"
	fb._slots = ["incendiary_cannonball", ""]
	fb._paint()
	await _wait_s(0.9)
	_mark()
	await _wait_s(0.5)
	fb._press("frozen_cannonball")
	await _wait_s(1.1)
	fb._forge("forgeRaidItem", "emberfrost_cannonball", "emberfrost_cannonball")
	await _hold()


# ── Raids ─────────────────────────────────────────────────────────────────────

const HULLS: Array = ["golden_gauntlet_hull", "bad_blood_hull", "galaxy_hull", "dons_ghost_hull"]


## FOUR SHIPS IN A LINE: "round" (both sides trading fire) or "xfire" (every
## captain's shot landing as one).
func _line(kind: String) -> void:
	var db: CaptainStore = sea.session.store
	var u: String = sea.session.uid
	p["expedition_xp"] = 2000.0
	p["ship_tier"] = 6.0
	for d: int in 2:
		for c: Dictionary in RulesApi.run(db, u, "getCrewState", [])["board"]:
			RulesApi.run(db, u, "recruitCrew", [c["id"]])
		p["last_free_recruit_date"] = "old%d" % d
	var ids: Array = (RulesApi.run(db, u, "getCrewState", [])["roster"] as Array).map(func(m: Dictionary) -> float: return float(m["id"]))
	for k: int in mini(3, ids.size()):
		RulesApi.run(db, u, "assignToRaid", [ids[k], float(k)])
	var tb: RaidTable = RaidTable.new()
	tree.root.add_child(tb)
	var seats: Array = []
	for nm: String in ["Anna", "Ben", "Cal", "Dot"]:
		var st0: Dictionary = Battle.seat_for(db, u, nm)
		st0["key"] = nm.to_lower()
		if seats.size() > 0:
			var lk: Dictionary = LOOKS[seats.size() - 1]
			st0["face"] = { "characterColor": lk["color"], "hat": lk["hat"] }
		seats.append(st0)
	Dice.install(Dice.Mulberry32.new(7))
	var raid: String = OS.get_environment("RAID") if OS.get_environment("RAID") != "" else "captain_krust"
	var kb: Dictionary = Battle.begin(raid, seats, "coop")
	if OS.get_environment("FIGHT") != "":
		Battle.start_fight(kb, int(OS.get_environment("FIGHT")))
	for fo0: Dictionary in Battle.foes(kb):
		fo0.erase("role")
		# Shots land in a film: no armour, no sidestepping.
		fo0["speed"] = -20.0
		fo0["dr"] = 0.0
		fo0["acc"] = -40.0
		if kind == "round":
			fo0["pattern"] = ["fire"]
		fo0["affix"] = {}
		fo0["max"] = 900.0
		fo0["hp"] = 900.0 if kind == "round" or fo0 != Battle.foes(kb)[0] else 330.0
	var gate: Vector2 = North.SEA_GATE + Vector2(-300, -1300)
	for i: int in range(1, 4):
		var m: Shipmate = sea._mate(str(seats[i]["key"]))
		m.set_mate_name(str(seats[i]["name"]) if seats[i].has("name") else str(seats[i]["key"]).capitalize())
		m.set_look(Skipper.look_of(p).merged(LOOKS[i - 1], true).merged({ "shipTier": 6.0, "shipSkin": HULLS[i] }, true))
		var mp: Vector2 = gate + BattleStage._offset(i)
		m.state({ "x": mp.x, "y": mp.y, "facing": 1.0 })
	sea._boat.position = gate + Vector2(-400, 200)
	var seq: Array = [1]
	var push: Callable = func(ph: String, ev: Array) -> void:
		seq[0] += 1 if ph == "playing" else 0
		tb._state({ "phase": ph, "seq": seq[0], "b": kb.duplicate(true), "ev": ev, "after": "plan", "left": 30.0, "plans": {}, "raidId": raid, "nodeId": "", "members": seats.map(func(s: Dictionary) -> Dictionary: return { "key": s["key"], "name": str(s["key"]).capitalize() }), "result": "" })
	push.call("playing", [{ "t": "begin" }])
	sea.open_coop_battle(tb.state, "anna")
	await _wait_s(0.2)
	var bs: BattleStage = _stage()
	bs._spoke = true
	_near_fight(1.12)
	await _wait_s(4.0)
	push.call("plan", [])
	var guard: int = 0
	while (bs._pumping or bs._foe_nodes.is_empty() or bs._t < 6.0) and guard < 900:
		guard += 1
		await tree.process_frame
	var plans: Array = []
	for s: Dictionary in kb["seats"]:
		s["charges"] = 3.0
		var i2: int = plans.size()
		if kind == "round":
			plans.append({ "action": "fire" if i2 % 2 == 0 else "volley", "aim": "critical" if i2 < 3 else "hit", "target": i2 % maxi(1, Battle.foes(kb).size()) })
		else:
			plans.append({ "action": "volley" if i2 == 1 else "fire", "aim": "critical", "target": 0 })
	for fo: Dictionary in Battle.foes(kb):
		fo.erase("role")
		var j: int = Battle.foes(kb).find(fo)
		if kind == "round":
			fo["action"] = "fire"
			fo["charges"] = 3.0
		else:
			fo["action"] = "reload"
		bs._shown_hp["e%d" % j] = float(fo["hp"])
	_mark()
	await _wait_s(0.25)
	push.call("playing", Battle.resolve(kb, plans))
	var ga: int = 0
	while kind == "xfire" and bs._xfire_t <= 0.0 and ga < 600:
		ga += 1
		await tree.process_frame
	if kind == "xfire":
		print("STRUCK ", Engine.get_frames_drawn())
	await _hold()


## The fight from nearer: the ships large, the fog off the edges.
func _near_fight(z: float) -> void:
	sea.fight_zoom = z
	sea._xfog.visible = false


## A CHASE SKIN'S ABILITY, staged by the game as it is in a fight (SKIN, CLS).
func _chase() -> void:
	_near_fight(1.3)
	var bs: BattleStage = await _into_raid("cartographer")
	for fo: Dictionary in Battle.foes(bs.b):
		fo["hp"] = 700.0
		fo["max"] = 900.0
		bs._shown_hp["e%d" % Battle.foes(bs.b).find(fo)] = 900.0
	await _wait_s(0.8)
	var sc: Dictionary = bs.b["seats"][0]["crew"][0]
	sc["filename"] = OS.get_environment("SKIN")
	var nm: String = OS.get_environment("SKIN").get_slice("_", 0)
	sc["name"] = nm
	bs._busy = true
	bs._clear_deck()
	_mark()
	bs._one({ "t": "ability", "seat": 0, "crew": sc["id"], "cls": OS.get_environment("CLS"), "name": nm, "target": 0, "hits": [64.0, 71.0, 88.0], "dmg": 223.0, "charges": 2.0 })
	await _hold()


# ── The gauntlet ──────────────────────────────────────────────────────────────

func _down(variant: String) -> GauntletTable:
	_campaign_open()
	for c: Dictionary in RulesApi.run(sea.session.store, sea.session.uid, "getCrewState", [])["board"]:
		RulesApi.run(sea.session.store, sea.session.uid, "recruitCrew", [c["id"]])
	var ids: Array = (RulesApi.run(sea.session.store, sea.session.uid, "getCrewState", [])["roster"] as Array).map(func(m: Dictionary) -> float: return float(m["id"]))
	for k: int in mini(3, ids.size()):
		RulesApi.run(sea.session.store, sea.session.uid, "assignToRaid", [ids[k], float(k)])
	sea._boat.position = GauntletTable.maelstrom_of(variant) + Vector2(-1150, 950)
	await _wait_s(0.6)
	Dice.install(Dice.Mulberry32.new(11))
	sea.open_gauntlet(variant)
	await _wait_s(0.2)
	var gt: GauntletTable = sea._solo_dive
	gt.handle("me", sea.session, ["go"])
	_near_fight(1.3)
	await _wait_s(7.0)
	return gt


## TWO SYNERGIES BECOMING ONE, then the convergence showing itself on the water.
func _fuse() -> void:
	var cv: String = OS.get_environment("CV")
	await _down("don")
	var bs: BattleStage = _stage()
	bs._spoke = true
	bs._busy = true
	bs._clear_deck()
	var ov: GauntletOverlay = GauntletOverlay.new()
	bs.add_child(ov)
	await _wait_s(0.3)
	_mark()
	ov._fuse_play(cv)
	await ov._fuse.done
	print("FUSED ", Engine.get_frames_drawn())
	bs._ctx(0)
	ConvergenceFx.play(bs, cv, 0)
	await _hold()


## THE DIVE: the breather's vote, the water taking her down, the next thing in.
func _dive2() -> void:
	var gt: GauntletTable = await _down("davy")
	Js.obj(gt._r["run"].get("roll"))["cleared"] = 14.0
	gt._r["run"]["pot"] = 5200.0
	gt._breather()
	await _wait_s(2.2)
	_mark()
	await _wait_s(0.35)
	gt.handle("me", sea.session, ["vote", "dive"])
	await _hold()
