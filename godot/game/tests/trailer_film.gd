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
		"first": await _angle({ "at": Vector2(400, 2750), "zoom": 1.6, "fish": 12.0, "whole": true, "level": 14, "sail": true })
		"cast1": await _angle({ "at": Vector2(-1900, 2050), "zoom": 2.1, "fish": 12.0, "whole": true, "level": 14 })
		"q_storm": await _angle({ "at": Vector2.from_angle(0.75) * 6000.0, "zoom": 1.9, "fish": 67.0, "front": "storm", "level": 29 })
		"q_deep": await _angle({ "at": Vector2.from_angle(1.9) * 9300.0, "zoom": 1.9, "fish": 40.0 })
		"q_abyss": await _angle({ "at": Vector2.from_angle(1.15) * 14500.0, "zoom": 1.9, "fish": 41.0, "level": 52, "far": 0.5, "log": true, "finn": true })
		"lvup": await _lvup()
		"ladder": await _ladder()
		"mates": await _arrive()
		"sunset": await _sunset()
		"north2": await _north2()
		"camp": await _camp()
		"bay_green": await _bay("thread-wax")
		"bay_jade": await _bay("hand-heading")
		"bay_gold": await _bay("cof-tally")
		"bay_dark": await _bay("fath-court")
		"finn": await _finn_job(false)
		"finn_done": await _finn_job(true)
		"chapter": await _chapter_card()
		"marlin": await _marlin()
		"world": await _world()
		"story": await _bay("thread-wax", true)
		"krust": await _krust()
		"fit": await _fit()
		"landlord": await _landlord()
		"landed": await _landed()
		"home": await _home()
		"hearth": await _hearth()
		"hearth90": await _hearth(true)
		"forge2": await _forge2()
		"dusk": await _dusk()
		"muster": await _muster()
		"line": await _line("round")
		"duel": await _line("duel")
		"xfire": await _line("xfire")
		"chase": await _chase()
		"fuse": await _fuse()
		"dive2": await _dive2()
		"g_run": await _g_run()
		"g_deep": await _g_deep()
		"whirl": await _whirl()
		"raise": await _raise()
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


## FILM_TIER: which ship is yours in this shot (2 Sloop to 6 Man-o-War).
func _tier() -> float:
	return float(OS.get_environment("FILM_TIER")) if OS.get_environment("FILM_TIER") != "" else 6.0


func _wait_s(s: float) -> void:
	for f: int in int(round(s * 60.0)):
		await tree.process_frame


# ── The sea ───────────────────────────────────────────────────────────────────

## THE OPEN (no dolphins, Kong): under full sail in the bright morning, the view
## drawing back until the Mainland stands over her.
func _open() -> void:
	_roll()
	_clean()
	var b: Boat = sea._boat
	b.position = _at_env(Vector2(-1750, 760))
	b.heading = 0.05
	b.target = b.position + Vector2(9000, 60)
	sea._zoom_to = 2.3
	sea._camera.zoom = Vector2.ONE * 2.3
	await _wait_s(2.2)
	var zt: Tween = sea.create_tween()
	zt.tween_property(sea, "_zoom_to", 1.0, _secs() * 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_mark()
	await _wait_s(_secs())
	print("END ", Engine.get_frames_drawn())


## AT=x,y: where a sailing shot starts.
func _at_env(or_at: Vector2) -> Vector2:
	var l: PackedStringArray = OS.get_environment("AT").split(",", false)
	return Vector2(float(l[0]), float(l[1])) if l.size() == 2 else or_at


## INTO THE NORTH: the little boat goes in under the arch and a ship comes out.
func _north2() -> void:
	p["ship_tier"] = _tier()
	p["expedition_xp"] = 3000000.0
	_roll()
	_clean()
	sea._boat.position = Vector2(North.GATE_X, Explore.NORTH_WALL + 430.0)
	sea._boat.heading = -PI / 2.0
	sea._zoom_to = 1.15
	sea._camera.zoom = Vector2.ONE * 1.15
	sea._boat.target = Vector2(North.GATE_X, Explore.NORTH_WALL - 2400.0)
	await _wait_s(0.4)
	var zt: Tween = sea.create_tween()
	zt.tween_property(sea, "_zoom_to", 0.8, _secs()).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_mark()
	await _hold()


## THE CAMPAIGN'S WATER, sailed: past a raider at anchor (CAMP_AT).
func _camp() -> void:
	_campaign_open()
	var keep: Array = Js.list(Js.obj(p["raid_node_progress"])["cleared"])
	p["raid_node_progress"] = { "cleared": keep.slice(0, 4), "choices": {} }
	sea._campaign.refresh()
	_roll()
	_clean()
	var shp: CampaignWater.Ship = sea._campaign.ship(OS.get_environment("CAMP_AT"))
	var at: Vector2 = shp.dock() if shp != null else North.SEA_GATE + Vector2(0, -900)
	sea._boat.position = at + Vector2(-950, 520)
	sea._boat.heading = -0.35
	sea._boat.target = at + Vector2(3800, -900)
	sea._zoom_to = 0.8
	sea._camera.zoom = Vector2.ONE * 0.8
	await _wait_s(1.6)
	_mark()
	await _hold()


## THE NORTH'S OWN WATERS (Kong: "it looks different up north with different themed
## waters, with your captain image"): the ship under sail with who leads her raid
## party over her, past one island of the bay. Every one of these is framed and
## sailed the same, so where one dissolves into the next only the sea changes. No
## enemy ships, no names, and never Finn's water.
func _bay(isle_id: String, told: bool = false, only: bool = false) -> void:
	_campaign_open()
	p["ship_tier"] = _tier()
	var at: Vector2 = Vector2.ZERO
	for i: Dictionary in Campaign.water()["isles"]:
		if str(i["id"]) == isle_id:
			at = Vector2(float(i["x"]), float(i["y"]))
	var db: CaptainStore = sea.session.store
	for c0: Dictionary in db.save["crew"]:
		c0["raid_slot"] = null
	for c: Dictionary in Crew.cards():
		if str(c.get("slug", "")).to_lower() == "mako":
			var id: float = db.next_id()
			(db.save["crew"] as Array).append({ "id": id, "card_id": c["id"], "rarity": float(c.get("rarity", 3.0)), "power": 24.0, "dodge": 18.0, "fortune": 14.0, "effects": [], "pending_trait": null, "voyage_slot": null, "raid_slot": null, "xp": 90000.0, "nickname": null, "recruited_at": "2026-10-02T17:36:00.000Z", "died_at": null, "died_on_voyage_id": null, "died_hardcore_depth": null })
			Crew.assign(db, sea.session.uid, id, "raid", 0.0)
	_roll()
	_clean()
	for nid: String in sea._campaign._ships:
		(sea._campaign._ships[nid] as Node2D).visible = false
		(sea._campaign._ships[nid] as Node2D).modulate.a = 0.0
	# The island passes below her, clear of who stands over her; its tick and
	# its name put away.
	sea._boat.position = at + Vector2(-2080, -580)
	sea._boat.heading = -0.06
	sea._boat.target = at + Vector2(4420, -970)
	tree.process_frame.connect(func() -> void:
		for k: String in sea._campaign._isles:
			var il: CampaignWater.Isle = sea._campaign._isles[k]
			for w: CanvasItem in [il._glyph, il._name, il._label]:
				if w != null:
					w.self_modulate.a = 0.0
					w.visible = false)
	sea._zoom_to = 0.92
	sea._camera.zoom = Vector2.ONE * 0.92
	# (Charted already: no pale fog at the edges, and nothing paid for it.)
	var seen: PackedByteArray = sea._xfog.bits
	seen.fill(255)
	sea._xfog.bits = seen
	sea._xfog.visible = false
	sea._chart_fx.visible = false
	if only:
		return
	if told:
		await _story()
		return
	await _wait_s(2.6)                # (under way, and the bay's own air come in)
	_mark()
	print("AT ", sea._boat.position - at, " leads ", CaptainFace.of(sea.session))
	await _hold()


# ── The two campaigns, and the whole world (Kong, 2026-12-30) ─────────────────

## FINN AND HIS JOBS: he says who he is, the slip slides up and is stamped
## TAKEN. done: a job handed back, the seal pressed and its XP poured in.
func _finn_job(done: bool) -> void:
	var sv: Dictionary = sea.session.save
	_finn_fresh()
	var h: Dictionary = Finn.haunt(0, 1)
	sea._boat.position = Vector2(float(h["x"]) - 215.0, float(h["y"]) + 24.0)
	if done:
		Finn.speak(sea.session.store, sea.session.uid, 0.0)
		for f: Dictionary in sv["species"]:
			if f["habitat"] == "shallows":
				var k2: String = Js.key(f["id"])
				var had: float = Js.num((sv["lifetime"].get(k2, {}) as Dictionary).get("n"))
				sv["lifetime"][k2] = { "n": had + 8.0, "last": "2026-10-01T00:00:00.000Z" }
				break
	if done:
		sea._zoom_to = 1.6
		sea._camera.zoom = Vector2.ONE * 1.6
	await _wait_s(1.0)
	if not done:
		# Up in front of him first (Kong: never past him), and the talk opens on screen.
		_clean()
		var by: Vector2 = Vector2(float(h["x"]), float(h["y"]))
		sea._boat.position = by + Vector2(-900.0, 44.0)
		sea._boat.heading = 0.0
		sea._boat.target = by + Vector2(-300.0, 24.0)
		sea._zoom_to = 1.35
		sea._camera.zoom = Vector2.ONE * 1.35
		await _wait_s(0.5)
		_only_finn()
		_mark()
		await _wait_s(0.35)
		await _finn_talk()
	else:
		sea.meet(sea._finn, sea._open_finn)
		await _frames(4)
		var sc: FinnScene = _finn_scene()
		await _wait_s(1.6)
		_mark()
		await _wait_s(0.5)
		sc._turn_in()
		await _wait_s(3.25)
		sc.close()                       # back to the water, for the next shot
		_clean()
	await _hold()


func _finn_fresh() -> void:
	for k: String in ["finn_quests_done", "finn_seen_beats"]:
		p[k] = []
	p["finn_encounters"] = 0
	p["finn_quest"] = null
	p["finn_revealed"] = false


## (Nobody else in the picture.)
func _only_finn() -> void:
	tree.process_frame.connect(func() -> void:
		for w: Node in sea._world.find_children("*", "Wanderer", true, false):
			if w != sea._finn:
				(w as CanvasItem).visible = false
				w.process_mode = Node.PROCESS_MODE_DISABLED      # her wake too
				(w as Node2D).position = Vector2(0, 60000))


func _finn_scene() -> FinnScene:
	for c: Node in sea._hud_layer.get_children():
		if c is FinnScene:
			return c
	return null


## Up to him, and what he says.
func _finn_talk() -> void:
	sea.meet(sea._finn, sea._open_finn)
	var g: int = 0
	while not hud.busy() and g < 120:
		g += 1
		await tree.process_frame
	await _frames(1)
	var sc: FinnScene = _finn_scene()
	sc._line.finish()
	print("TALK ", Engine.get_frames_drawn())
	# He talks (Kong: more of what he says), each line typed out and left a breath.
	# The chapter's card is kept out: his last line has none waiting on it.
	sc._then = Callable()
	while not sc._queue.is_empty():
		sc._next_line()
		while sc._line.typing:
			await tree.process_frame
		print("SAID ", Engine.get_frames_drawn(), " ", sc._line.text)
		await _wait_s(0.55)


## A CHAPTER OF HIS OPENS: the band, its water brushed in.
func _chapter_card() -> void:
	await _wait_s(0.5)
	var cc: ChapterCard = ChapterCard.new()
	cc.chapter = Finn.chapters()[2]
	hud.add_child(cc)
	_mark()
	await _hold()


## A CHAPTER CLOSES ON THE WATER: a marlin clears the boat in one leap.
func _marlin() -> void:
	_seasoned()
	_roll()
	_clean()
	sea._boat.position = Vector2.from_angle(1.9) * 6500.0
	sea._zoom_to = 1.7
	sea._camera.zoom = Vector2.ONE * 1.7
	await _wait_s(1.2)
	_mark()
	await _wait_s(0.3)
	FinnMoment.play(sea._world, sea._boat.position, sea._field, 3, sea._boat.z_index + 1)
	await _hold()


## THE WHOLE WORLD: the view goes up and up from one small boat, over the real
## sea, islands and all (no chart: Kong). WZ: how far up it ends.
func _world() -> void:
	_campaign_open()
	p["ship_tier"] = 0.0
	# Nothing under cloud, no names over the boats, and no dolphins (Kong).
	sea._beasts.visible = false
	tree.process_frame.connect(func() -> void:
		sea._xfog.visible = false
		for l: Node in sea._world.find_children("", "Label", true, false):
			(l as Label).visible = false)
	_roll()
	_clean()
	sea._boat.position = _at_env(Vector2(-3000, 1550))
	sea._boat.heading = 0.05
	sea._boat.target = sea._boat.position + Vector2(9000, 200)
	sea._zoom_to = 1.8
	sea._camera.zoom = Vector2.ONE * 1.8
	await _wait_s(1.5)
	_mark()
	var to: float = float(OS.get_environment("WZ")) if OS.get_environment("WZ") != "" else 0.07
	sea.create_tween().tween_method(func(v: float) -> void: sea._zoom_to = exp(v), log(1.8), log(to), _secs() * 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _hold()


## THE NORTH'S STORY, a scene of it: two of its own lines, Doby's and Pete's.
func _story() -> void:
	# The first of the north's waters lies under the scene, and she sails out of it
	# as the scene goes: held till then, so she is where "bay_green" has her.
	var from: Vector2 = sea._boat.position
	var held: Array = [true]
	tree.process_frame.connect(func() -> void:
		if held[0]:
			sea._boat.position = from)
	await _wait_s(0.5)
	var n: Dictionary = Campaign.node("intro").duplicate(true)
	var all: Array = n["scene"]
	n["scene"] = [all[0], all[4], all[5]]
	var sc: StoryScene = StoryScene.new()
	sc.node = n
	sea._hud_layer.add_child(sc)
	await _wait_s(1.0)
	sc._press()
	await _frames(3)
	sc._press()
	await _frames(3)
	_mark()
	await _wait_s(2.6)
	held[0] = false
	sc._press()
	await _wait_s(1.95)
	sc._end(false)
	await _hold()


## CAPTAIN KRUST, ON THE LIVE SEA: his ship out of the mist, and she comes about.
func _krust() -> void:
	_campaign_open()
	p["ship_tier"] = _tier()
	_roll()
	_clean()
	sea._boat.position = North.SEA_GATE + Vector2(-600, -1500)
	await _wait_s(1.0)
	var n: Dictionary = Campaign.node("krust_reveal").duplicate(true)
	var all: Array = n["scene"]
	n["scene"] = all.filter(func(l: Dictionary) -> bool: return str(l.get("cue", "")) != "")
	var st: StoryStage = StoryStage.new()
	st.sea = sea
	st.kind = "krust"
	var sc: StoryScene = StoryScene.new()
	sc.node = n
	sc.stage_mode = true
	sea._world.add_child(st)
	sc.line_shown.connect(func(i: int, l: Dictionary) -> void:
		st.under = sc.under
		st.over = sc.over
		st.cue_line(i, l)
		if st._rig != null:
			st._rig.turn(-1.0, true))
	_mark()
	sea._hud_layer.add_child(sc)
	await _wait_s(3.1)
	sc._press()
	await _wait_s(2.2)
	sc._end(false)
	await _hold()


## YOUR SHIP, FITTED OUT: an empty rack, then one item after another aboard, the
## one just forged first, and a Legendary called to the last seat.
func _fit() -> void:
	_items_owned()
	p["equipped_raid_items"] = []
	(p["raid_items"] as Array).append("emberfrost_cannonball")
	p["raid_items_seen"] = p["raid_items"]
	var n: int = Crew.party_slots(p)
	var last: float = _crew_up(n)
	preload("res://game/sea_ports.gd").open_fit(sea)
	await _wait_s(1.0)
	var gw: GunwharfSheet = null
	for c2: Node in tree.root.find_children("*", "", true, false):
		if c2 is GunwharfSheet:
			gw = c2
	_mark()
	await _fit_out(gw, last, n, 0.698)
	await _hold()


## A strong crew at every place aboard but the last; returns the last one's id.
func _crew_up(n: int) -> float:
	var db: CaptainStore = sea.session.store
	var u: String = sea.session.uid
	var k: int = 0
	var last: float = -1.0
	var used: Array = []
	for slug: String in ["mako", "orca", "jellyfish", "giant_squid", "great_white_shark", "doby_mick", "dole"]:
		for c: Dictionary in Crew.cards():
			if str(c.get("slug", "")).to_lower() == slug and k < n and not used.has(slug):
				used.append(slug)
				var id: float = db.next_id()
				(db.save["crew"] as Array).append({ "id": id, "card_id": c["id"], "rarity": float(c.get("rarity", 3.0)), "power": 24.0, "dodge": 18.0, "fortune": 14.0, "effects": [], "pending_trait": null, "voyage_slot": null, "raid_slot": null, "xp": 90000.0, "nickname": null, "recruited_at": "2026-10-02T17:36:00.000Z", "died_at": null, "died_on_voyage_id": null, "died_hardcore_depth": null })
				if k < n - 1:
					Crew.assign(db, u, id, "raid", float(k))
				else:
					last = id
				k += 1
	return last


## The items go in one after another, then the last of the crew.
func _fit_out(gw: GunwharfSheet, last: float, n: int, gap: float) -> void:
	await _wait_s(gap * 0.5)
	gw._fit.show_place("item:0")
	for it: String in ["emberfrost_cannonball", "corsair_prime_cannon", "gunners_sight", "captains_carapace"]:
		if not gw._fit.open.begins_with("item:"):
			break
		await _wait_s(gap)
		gw._fit._do("saveEquippedRaidItems", [gw._fit._with(it)[0]], Sound.clunk)
	await _wait_s(gap)
	gw._fit.show_place("crew:%d" % (n - 1))
	await _wait_s(gap)
	gw._fit._do("assignToRaid", [last, float(n - 1)], Sound.clunk)
	await _wait_s(gap * 0.5)
	gw._fit.show_place("")


## READY FOR A FIGHT, ONE TAKE (Kong: the joins between menus were rough): the crew
## sail along, the Crew Hall comes up over them and goes, the Forge, the ship fitted
## out, and there they are still, sailing on into the night.
func _muster() -> void:
	var rooms: Script = preload("res://game/sea_ports.gd")
	var db: CaptainStore = sea.session.store
	await _bay("thread-wax", false, true)
	_items_owned()
	p["equipped_raid_items"] = []
	p["raid_items_seen"] = p["raid_items"]
	p["crew_notices"] = { "harbor_bill": 3.0 }
	p["crew_hall_tier"] = 6.0
	p["gauntlet_upgrades"] = ["forge"]
	p["dons_gauntlet_upgrades"] = ["dg_abyssal_forge", "dg_abyssal_accel"]
	p["gauntlet_fathoms"] = 340.0
	p["forge_scrap"] = 60.0
	p["forge_recipes_learned"] = ["heavy_gunners_sight", "dreadnought_cannon", "marauders_cannon", "last_bastion", "emberfrost_cannonball"]
	db.save["crew"] = []
	var n: int = Crew.party_slots(p)
	var last: float = _crew_up(n)
	# (Her ship's own water, up north, under every menu.)
	var b: Boat = sea._boat
	b.position.x -= 1000.0
	b.target = b.position + Vector2(20000, 0)
	var moored: Array = [false]       # (she waits while the menus are up: open water left)
	tree.process_frame.connect(func() -> void:
		b.target = b.position + (Vector2.ZERO if moored[0] else Vector2(5000, -300)))
	# The hall is open already, out of sight, its notice's first cards turning.
	var ch: CrewHall = CrewHall.new()
	ch.session = sea.session
	ch.room = "recruit"
	ch.modulate.a = 0.0
	sea._room_layer.add_child(ch)
	tree.process_frame.connect(func() -> void:
		if is_instance_valid(ch) and is_instance_valid(ch._stage):
			ch._stage._title_l.visible = false)
	await _wait_s(2.6)
	# ONE DARK WATER UNDER ALL THREE (Kong: they "don't transition well"): each menu
	# used to snap away to the bright sea and the next snap in. Now the water stays
	# as it is and only what is on it changes.
	moored[0] = true
	var bed: Control = Control.new()
	bed.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sea._room_layer.add_child(bed)
	sea._room_layer.move_child(bed, 0)
	Side.sea(bed)
	(ch.get_child(0) as CanvasItem).visible = false
	var reel: Faces = Faces.new()
	sea._room_layer.add_child(reel)
	await _wait_s(0.3)
	_mark()
	var m0: int = Engine.get_frames_drawn()
	ch._pull("harbor_bill", func() -> void:
		var recs: Array = Js.list(sea.session.save.get("recruits"))
		# (The three who are in none of the faces that follow, but Kat, who changes clothes.)
		var first: Array = [["pufferfish", 1.0], ["catfish", 4.0], ["swordfish", 2.0]]
		for c: Dictionary in Crew.cards():
			for n0: int in mini(3, recs.size()):
				if str(c.get("slug", "")).to_lower() == first[n0][0]:
					recs[n0]["card_id"] = c["id"]
					recs[n0]["rarity"] = first[n0][1])
	# (The cards come up one by one on the bare water, sealed, and are turned.)
	while not is_instance_valid(ch._stage):
		await tree.process_frame
	print("CARDS ", Engine.get_frames_drawn())
	ch.modulate.a = 1.0
	# (Turned quicker than the game does it: the faces after them do the showing.)
	await _beat(m0, 1.3)
	var cs: Array = ch._stage.cards
	ch._stage._tw.kill()
	for cd: Control in cs:
		cd.modulate.a = 1.0
		cd.speak = false
	cs[0].flip(true)
	cs[1].tell_to(1.0, 0.4)
	await _beat(m0, 1.6)
	cs[2].flip(true)
	await _beat(m0, 2.0)
	cs[1].flip(false, true)
	print("TURNED ", Engine.get_frames_drawn())
	await _beat(m0, 3.5)
	await reel.play(self, m0, cs, ch)
	print("FORGE ", Engine.get_frames_drawn())
	_show(ch, false)
	await _wait_s(0.1)
	var fb: ForgeBench = ForgeBench.new()
	fb._tab = "anvil"
	fb._slots = ["incendiary_cannonball", ""]
	fb.modulate.a = 0.0
	rooms.open_room(sea, fb, func() -> void: pass)
	(fb.get_child(0) as CanvasItem).visible = false
	_show(fb, true)
	await _wait_s(0.75)
	fb._press("frozen_cannonball")
	await _wait_s(0.85)
	fb._forge("forgeRaidItem", "emberfrost_cannonball", "emberfrost_cannonball")
	await _wait_s(1.65)
	print("FIT ", Engine.get_frames_drawn())
	_show(fb, false)
	await _wait_s(0.1)
	p["raid_items_seen"] = p["raid_items"]
	var gw: GunwharfSheet = GunwharfSheet.new()
	gw.session = sea.session
	gw.at_sea = true
	gw._tab = "ship"
	gw.heading = "Your ship"
	gw.out_word = "Back"
	gw.modulate.a = 0.0
	sea._hold(gw, sea._room_layer)
	(gw.get_child(0) as CanvasItem).visible = false
	_show(gw, true)
	await _wait_s(0.35)
	await _fit_out(gw, last, n, 0.42)
	await _wait_s(0.6)
	# (And off the dark water into the next scene, by the edit's own dissolve.)
	print("OUT ", Engine.get_frames_drawn())
	_show(gw, false)
	print("SAIL ", Engine.get_frames_drawn())
	await _wait_s(1.6)
	print("END ", Engine.get_frames_drawn())


## Until this many beats of the trailer's music (86 to the minute) into the shot, as
## the edit starts it (0.2 s after the mark).
func _beat(m0: int, b: float) -> void:
	var to: int = m0 + roundi((0.2 + b * 60.0 / 86.0) * 60.0)
	while Engine.get_frames_drawn() < to:
		await tree.process_frame


## EVERYONE THERE IS TO SIGN, AND WHAT THEY CAN WEAR (Kong: the Locker's fast montage,
## for the crew). The three cards' own places keep their places and only who stands in
## them changes; then the middle one steps forward and changes clothes. In place, never
## sliding or spinning (Kong: nauseating). Left out: Dole, Laz and Mira (the story's to
## give away), the lava looks, and Mako's Tempest (the raid's own moment).
class Faces:
	extends Control
	const CREW: Array = [
		["bass", "flounder", "goldfish"], ["krill", "clownfish", "tuna"],
		["eel", "koi", "piranha"], ["salmon", "sardine", "red_snapper"],
		["minnow", "blobfish", "beluga_whale"], ["anglerfish", "blue_marlin", "lionfish"],
		["nurse_shark", "oarfish", "sailfish"], ["hammerhead_shark", "manta_ray", "whale_shark"],
		["goblin_shark", "giant_squid", "tiger_shark"], ["blue_whale", "angelfish", "orca"],
		["humpback_whale", "jellyfish", "great_white_shark"], ["doby_mick", "catfish", "mako"],
	]
	const WORN: Array = ["catfish_ancient", "catfish_cursed", "catfish_prismatic",
		"swordfish_punkrock", "great_white_shark_iceborn", "blobfish_partyblob", "goblin_shark_eldritch",
		"angelfish_archangel", "sailfish_overdrive", "doby_spectral", "jellyfish_arcanist", "catfish_galaxy"]
	var faces: Array = []
	var tints: Array = [Color.WHITE, Color.WHITE, Color.WHITE]
	var art: Dictionary = {}

	func _init() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _ready() -> void:
		var fade: Shader = Shader.new()
		# (Painted to the waist: the foot goes into the dark, not off a ruled edge.)
		fade.code = "shader_type canvas_item; uniform float foot = 0.0; void fragment() { COLOR.a *= mix(1.0, smoothstep(1.0, 0.84, UV.y), foot); }"
		for i: int in 3:
			var t: TextureRect = TextureRect.new()
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			t.material = ShaderMaterial.new()
			(t.material as ShaderMaterial).shader = fade
			add_child(t)
			faces.append(t)
		for row: Array in CREW:
			for slug: String in row:
				for cd: Dictionary in Crew.cards():
					if str(cd.get("slug", "")).to_lower() == slug and not art.has(slug):
						art[slug] = Skipper.tex("card-arts/%s.webp" % str(cd["filename"]).get_basename())
				if art.get(slug) == null:
					print("NO ART ", slug)
		for id: String in WORN:
			art[id] = Skipper.tex("card-arts/%s.webp" % str(Skins.by_id(id)["filename"]).get_basename())
			if art[id] == null:
				print("NO ART ", id)

	func _draw() -> void:
		for i: int in 3:
			var f: TextureRect = faces[i]
			if f.visible:
				var r: Rect2 = Rect2(f.position, f.size)
				draw_texture_rect(FxSheet.glow(), r.grow_individual(r.size.x * 0.2, r.size.y * 0.1, r.size.x * 0.2, r.size.y * 0.1), false, Color(tints[i], 0.26))

	func _wear(i: int, id: String, rar: int) -> void:
		var f: TextureRect = faces[i]
		f.texture = art[id]
		(f.material as ShaderMaterial).set_shader_parameter("foot", 0.0 if id.begins_with("catfish") else 1.0)
		tints[i] = CrewHall.rarity_color(rar)
		queue_redraw()

	func play(film: Object, m0: int, cards: Array, hall: Control) -> void:
		for i: int in 3:
			var at: float = (cards[i].pic as Control).get_global_rect().get_center().x
			faces[i].size = Vector2(590, 476)
			faces[i].position = Vector2(size.x / 2.0 + (at - size.x / 2.0) * 1.3 - 295.0, 300)
		var b: float = 3.5
		for n: int in CREW.size():
			await film._beat(m0, b)
			for i: int in 3:
				_wear(i, CREW[n][i], Crew.group_for(CREW[n][i]))
			visible = true
			hall.visible = false
			b += 0.5 if n < 2 else 0.25
		await film._beat(m0, b)
		print("SKINS ", Engine.get_frames_drawn())
		faces[0].visible = false
		faces[2].visible = false
		var big: Vector2 = Vector2(860, 694)
		faces[1].position = Vector2((size.x - big.x) / 2.0, 250)
		faces[1].size = big
		for id: String in WORN:
			await film._beat(m0, b)
			var k: Dictionary = Skins.by_id(id)
			_wear(1, id, Crew.group_for(str(k["slug"])))
			b += 0.5 if id == WORN[0] else 0.25
		print("LAST ", Engine.get_frames_drawn())
		ChaseFx.over(faces[1], Skins.by_id(WORN.back()), true)
		await film._beat(m0, 11.4)
		var tw: Tween = create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.25)
		tw.tween_callback(queue_free)


## A menu eased in or out over whatever is under it.
func _show(c: Control, on: bool) -> void:
	var tw: Tween = c.create_tween()
	tw.tween_property(c, "modulate:a", 1.0 if on else 0.0, 0.3 if on else 0.25).set_trans(Tween.TRANS_SINE)
	if not on:
		tw.tween_callback(c.call.bind("close"))


## A CATCH: the cast (whole), or only the dial, the perfect and the fish.
func _angle(o: Dictionary) -> void:
	_seasoned()
	if o.has("level"):                    # a breath short of the next level
		var tab: Array = Rules.data()["xpTable"]
		p["fishing_xp"] = float(tab[int(o["level"])]) - 9.0
		if o.has("far"):                  # or part of the way through it
			p["fishing_xp"] = lerpf(float(tab[int(o["level"]) - 1]), float(tab[int(o["level"])]), float(o["far"]))
		p["claimed_fishing_levels"] = float(o["level"])
		hud._level_seen = sea.session.level()
		hud.refresh()
		print("LEVEL ", sea.session.level())
	if o.get("log", false):
		_fill_log()
		tree.root.content_scale_factor = 1.3    # near, till the book opens
		p["almanac_viewed_at"] = Js.iso(Clock.now_ms())
	# Not landed before: the note says so.
	for k0: String in ["collection", "lifetime"]:
		(sea.session.save[k0] as Dictionary).erase(str(int(o["fish"])))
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
	_clean(["_dial", "_card", "_xp"])
	if o.get("sail", false):
		# Across open water under sail, no isle in the picture (Kong), and the
		# line goes out where she stops: one take. (The screen drawn larger, so the dial and the catch
		# read in a small frame.)
		tree.root.content_scale_factor = 1.25
		b.position = _at_env(o["at"])
		# Nobody else on it, and no patch of wreckage or shoal.
		tree.process_frame.connect(func() -> void:
			for d: Dictionary in [sea._regulars, sea._strangers, sea._spots]:
				for k: Variant in d:
					if is_instance_valid(d[k]):
						(d[k] as CanvasItem).visible = false
						if d[k] is Wanderer:                # her wake too
							(d[k] as Node).process_mode = Node.PROCESS_MODE_DISABLED
							(d[k] as Node2D).position = Vector2(0, 60000))
		b.heading = 0.05
		b.target = b.position + Vector2(5000, 60)
		sea._zoom_to = 0.95
		sea._camera.zoom = Vector2.ONE * 0.95
		await _wait_s(1.6)
		_mark()
		await _wait_s(0.9)
		b.target = b.position + Vector2(330, 10)
		sea.create_tween().tween_property(sea, "_zoom_to", o["zoom"], 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await _wait_s(1.15)
		while Chart.water_at(b.position).is_empty():    # on, till a line may go in
			b.target = b.position + Vector2(330, 10)
			await tree.process_frame
		print("CAST ", Engine.get_frames_drawn(), " ", b.position)
	else:
		await _wait_s(5.0 if o.has("front") else 1.0)
	if o.get("whole", false) and not o.get("sail", false):
		_mark()
		await _wait_s(0.3)
	await hud.cast()
	print("PHASE ", hud.phase, " ", b.position.length())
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
	# From here what the catch brings is shown (the fish and its name, the XP
	# into the bar, a level): only what stood on the screen before stays hidden.
	for n: Node in tree.root.get_children():
		if n is Clean:
			n.queue_free()
	_hide_now([hud._dial, hud._xp])
	if o.get("log", false):
		_into_log.call_deferred(float(o["fish"]), o.get("finn", false))
	if o.get("sail", false):
		_shut_level()
	await _hold()


## The level's card goes, and she is on the water again, before the film moves on
## (a page of words never fades into another).
func _shut_level() -> void:
	while tree != null:
		await tree.process_frame
		if hud._modal is LevelUp:
			break
	await _wait_s(2.55)
	print("SHUT ", Engine.get_frames_drawn())
	(hud._modal as LevelUp)._close()
	_clean()


## STRAIGHT FROM THE CATCH TO ITS PAGE (Kong): the fish in the note over her goes
## across to its place in the Almanac, opened on it, its tile painting in.
func _into_log(id: float, on_to_finn: bool = false) -> void:
	var fish: Dictionary = sea.session.store.species(id)
	var small: Texture2D = Skipper.fish_thumb(str(fish["name"]))
	var pic: TextureRect = null
	var guard: int = 0
	while pic == null and guard < 600:
		guard += 1
		await tree.process_frame
		for t: Node in hud.find_children("", "TextureRect", true, false):
			if (t as TextureRect).texture == small and (t as TextureRect).is_visible_in_tree() and t.get_parent() is HBoxContainer:
				pic = t
	await _wait_s(1.5)
	var from: Rect2 = pic.get_global_rect()
	from = Rect2(from.position * tree.root.content_scale_factor, from.size * tree.root.content_scale_factor)
	tree.root.content_scale_factor = 1.0
	print("LOG ", Engine.get_frames_drawn())
	hud._set_phase("idle")
	hud._open_log()
	var bk: Almanac = null
	for t2: Node in tree.root.find_children("*", "Almanac", true, false):
		bk = t2
	bk._picks["fish"] = "f:%d" % int(id)
	bk._paint()
	await tree.process_frame
	await tree.process_frame
	var big: TextureRect = null
	for t3: Node in bk.find_children("", "TextureRect", true, false):
		var tr: TextureRect = t3
		if tr.texture != null and tr.texture.resource_path.get_file().get_basename() == small.resource_path.get_file().get_basename():
			if big == null or tr.size.x * tr.size.y > big.size.x * big.size.y:
				big = tr
	# Its tile in view, a little down the page.
	for r: Node in bk.find_children("", "TextureRect", true, false):
		if r != big and (r as TextureRect).texture == small:
			bk._scroll.scroll_vertical = maxi(0, int((r as Control).global_position.y - bk._scroll.global_position.y) + bk._scroll.scroll_vertical - 330)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 60
	tree.root.add_child(layer)
	var fly: TextureRect = TextureRect.new()
	fly.texture = big.texture
	fly.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fly.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	layer.add_child(fly)
	fly.position = from.position
	fly.size = from.size
	big.self_modulate.a = 0.0
	var to: Rect2 = big.get_global_rect()
	var tw: Tween = fly.create_tween().set_parallel()
	tw.tween_property(fly, "position", to.position, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(fly, "size", to.size, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if is_instance_valid(big):
		big.self_modulate.a = 1.0
	layer.queue_free()
	# And shut again, back on the water: the cut to the next shot is sea to sea.
	await _wait_s(0.9)
	if on_to_finn:
		_to_finn()
	await _leaf_back(bk, 3.2, 7)
	await _wait_s(0.55)
	print("SHUT ", Engine.get_frames_drawn())
	var by: Vector2 = sea._boat.position + Vector2(900.0, -44.0)
	if on_to_finn:
		sea._boat.target = by + Vector2(-300.0, 24.0)
		await _wait_s(0.12)
	sea._locker.close()
	_clean()
	if on_to_finn:
		await _wait_s(0.5)
		await _finn_talk()


## Behind the book: by day, off Finn's water, so it shuts on her sailing up to
## him and never on the night she caught it in (Kong: it went back for no reason).
func _to_finn() -> void:
	_finn_fresh()
	var day: float = SeaClock.CYCLE_MS
	_ahead += fposmod(0.9 - fposmod(Clock.now_ms(), day) / day, 1.0) * day
	var h: Dictionary = Finn.haunt(0, 1)
	sea._boat.position = Vector2(float(h["x"]) - 900.0, float(h["y"]) + 44.0)
	sea._boat.heading = 0.0
	sea._boat.set_pose("rest")
	sea._zoom_to = 1.35
	sea._camera.zoom = Vector2.ONE * 1.35
	_only_finn()


## BACK UP THROUGH THE BOOK (Kong: show there are a lot of fish to collect): the
## shelves run by from the Abyss to the Shallows, and fish on the way are opened.
## Up only: the giants are below, and stay unseen.
func _leaf_back(bk: Almanac, secs: float, opened: int) -> void:
	var by_thumb: Dictionary = {}
	for e: Dictionary in bk._entries(func(x: Dictionary) -> bool: return x["everCaught"] and not x["everGolden"] and x["habitat"] != "ancient_deep"):
		by_thumb[Skipper.fish_thumb(str(e["name"]))] = int(e["id"])
	var from: float = bk._scroll.scroll_vertical
	var n: int = int(secs * 60.0)
	var done: int = 0
	for f: int in n:
		var t: float = float(f) / float(n - 1)
		var y: int = int(lerpf(from, 0.0, t * t * (3.0 - 2.0 * t)))
		bk._scroll.scroll_vertical = y
		if t >= float(done + 1) / float(opened):
			# The one nearest the middle of the page, a column over each time.
			var best: float = 1e9
			var id: int = -1
			for r: Node in bk._scroll.find_children("", "TextureRect", true, false):
				var tr: TextureRect = r
				if by_thumb.has(tr.texture):
					var c: Vector2 = tr.get_global_rect().get_center()
					var d: float = absf(c.y - 480.0) + 0.6 * absf(c.x - (195.0 + 195.0 * float((done * 3 + 1) % 4)))
					if d < best:
						best = d
						id = by_thumb[tr.texture]
			done += 1
			if id >= 0:
				bk._picks["fish"] = "f:%d" % id
				bk._paint()
				bk._scroll.scroll_vertical = y
		await tree.process_frame


## What stands on the HUD now stays hidden, but for keep; what comes later shows.
func _hide_now(keep: Array) -> void:
	var gone: Array = []
	for c: Node in hud.get_children():
		if c is CanvasItem and not keep.any(func(k: Variant) -> bool: return k != null and is_instance_valid(k) and (k == c or c.is_ancestor_of(k))):
			gone.append(weakref(c))
	tree.process_frame.connect(func() -> void:
		for w: WeakRef in gone:
			if w.get_ref() != null:
				(w.get_ref() as CanvasItem).visible = false)


## A LEVEL AND WHAT IT OPENS (LV), as the game says it.
func _lvup() -> void:
	var n: int = int(OS.get_environment("LV"))
	sea._boat.position = Vector2(-2600, 2900)
	_hide_now([])
	await _wait_s(1.0)
	var lu: LevelUp = LevelUp.new()
	lu.claim = { "from": float(n - 1), "to": float(n), "granted": [{ "level": float(n), "reward": (Rules.data()["levelRewards"] as Dictionary).get(str(n), {}) }] }
	_mark()
	hud.add_child(lu)
	await _hold()


## EVERY LEVEL AND WHAT IT BRINGS: the Fishing guide, read down.
func _ladder() -> void:
	p["fishing_xp"] = float((Rules.data()["xpTable"] as Array)[14]) + 40.0
	var ls: LevelsSheet = hud.open_guide("levels")
	await _wait_s(0.6)
	_mark()
	var sc: ScrollContainer = null
	for c: Node in ls.find_children("", "ScrollContainer", true, false):
		if sc == null or (c as ScrollContainer).get_v_scroll_bar().max_value > sc.get_v_scroll_bar().max_value:
			sc = c
	if sc != null:
		var from: int = sc.scroll_vertical
		sc.create_tween().tween_property(sc, "scroll_vertical", from + 1500, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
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
	## On the boat, by the Locker's framing, once it is open.
	var boat: bool = false
	## Nearer than the Locker stands (0: as it does).
	var near: float = 0.0

	func _init() -> void:
		process_priority = 1000

	func _process(_d: float) -> void:
		for k: String in sea._strangers.keys():      # no trader rowing through
			(sea._strangers[k] as Node).queue_free()
			sea._strangers.erase(k)
		if boat and sea.stage != null:
			var z: float = near if near > 0.0 else float(sea.stage["zoom"])
			var sh: Vector2 = sea.stage["shift"]
			zoom = lerpf(zoom, z, 0.14)
			at = at.lerp(sea._boat.position + Vector2(sh.x / z, sh.y / z / Chart.GROUND), 0.14)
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
	# (Quick, Kong: a house every half beat, then the Castle on its own.)
	var steps: Array = [
		[1.0, 1, 0.0, [1, 1]], [1.5, 2, 0.0, [1, 1, 1]], [2.0, 3, 0.0, [2, 2, 1, 1, 1]],
		[2.5, 4, 0.0, [3, 2, 2, 2, 2, 2]], [3.5, 5, 0.0, [3, 3, 3, 3, 3, 3]],
	]
	_mark()
	var k: int = 0
	var n: int = int(_secs() * 60.0)
	var land: Array = Js.list(Rules.data().get("homeLand"))
	var want_at: Vector2 = cam.at
	var want_z: float = cam.zoom
	for f: int in n:
		var s: float = f / 60.0
		now[0] = t0 + SeaClock.CYCLE_MS * 0.52 * smoothstep(0.0, 1.0, clampf(s / (4.2 * BEAT), 0.0, 1.0))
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
				tw.tween_property(hs, "scale", full, 0.26).from(full * Vector2(0.97, 0.72)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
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
		cam.at = cam.at.lerp(want_at, 1.0 - exp(-1.0 / 60.0 * 8.0))
		cam.zoom = lerpf(cam.zoom, want_z, 1.0 - exp(-1.0 / 60.0 * 8.0))
		await tree.process_frame
	print("END ", Engine.get_frames_drawn())


## THE COTTAGE RAISED IN ITS OWN MENU (Kong): what it needs, each load going in
## and the house coming up with it, then "Raise it". The rules do all of it.
func _raise() -> void:
	_clean()
	var db: CaptainStore = sea.session.store
	db.save.erase("charter")
	_house(0, 0.0, [])
	p["home_seen"] = true
	p["doubloons"] = 48200.0
	p["timber"] = 30.0
	p["iron"] = 10.0
	db.save["discoveries"] = ["a", "b", "c"]
	db.save["hold"] = {}
	var small: Array = (db.save["species"] as Array).filter(func(f: Dictionary) -> bool: return str(f["habitat"]) == "shallows")
	for k: int in 4:
		db.save["hold"][Js.key(float(small[k]["id"]))] = 10.0
	sea._dock("home")
	await _wait_s(0.2)
	var m: HomesteadRoom = null
	for n: Node in sea._room_layer.get_children():
		if n is HomesteadRoom:
			m = n
	m._raise.site = ""
	m._picks["build"] = "house"
	m._paint()
	await _wait_s(0.8)
	_mark()
	await _wait_s(0.7)
	for k: int in 2:
		await m._raise._bring("fish:shallows", mini(10, HomeWorks.left(db, "fish:shallows")), float(small[k]["id"]))
		await _wait_s(0.3)
	for g: String in ["timber", "iron", "coin"]:
		await _wait_s(0.25)
		await m._raise._bring(g, HomeWorks.left(db, g), null)
		await _wait_s(0.3)
	await _wait_s(0.75)
	print("RAISED ", HomeWorks.missing(db), " ", Engine.get_frames_drawn())
	await m._raise._raise_it()
	await _hold()


## HOME, IN ONE TAKE (Kong: the cuts between these felt rough): the cottage paid
## for in its menu, the menu lifts off the island and it goes up there, house after
## house to the Castle by night; then along to your boat at the pier by morning,
## and the Locker opens round her.
func _hearth(brief: bool = false) -> void:
	const BEAT: float = 60.0 / 86.0
	_clean()
	sea._portal.visible = false
	sea._beasts.visible = false
	var db: CaptainStore = sea.session.store
	sea._fit_call.process_mode = Node.PROCESS_MODE_DISABLED     # (no "Use it?" over the last of it)
	db.save.erase("charter")
	_house(0, 0.0, [])
	p["home_seen"] = true
	p["doubloons"] = 48200.0
	p["timber"] = 30.0
	p["iron"] = 10.0
	db.save["discoveries"] = ["a", "b", "c"]
	db.save["hold"] = {}
	var small: Array = (db.save["species"] as Array).filter(func(f: Dictionary) -> bool: return str(f["habitat"]) == "shallows")
	for k: int in 4:
		db.save["hold"][Js.key(float(small[k]["id"]))] = 10.0
	# What the Locker will hold.
	p["unlocked_boats"] = ["oak", "fire", "golden", "celestial", "ice", "abyssal", "mahogany", "periwinkle"]
	p["unlocked_hats"] = ["golden", "cheetah", "midnight", "sky", "spotted", "santa", "santa_candy", "santa_jolly", "santa_glacier", "tricorn", "tricorn_ghost", "rain", "rain_storm", "straw", "straw_gold", "horned", "horned_black", "horned_dragon"]
	p["unlocked_character_colors"] = ["pink", "sky", "ruby", "crystal", "galaxy", "golden", "mint"]
	p["unlocked_pets"] = ["parrot_red", "parrot_gold", "monkey_golden", "seal_gray", "lizard_indigo", "crab_gold"]
	p["rod_tier"] = 5.0
	var rods: Dictionary = {}
	for r0: Dictionary in Rules.data()["rods"]:
		rods[str(r0.get("slug", r0.get("id", ""))).trim_prefix("rod_")] = 1.0
	var port: Dictionary = Chart.port("home")
	var isle: Vector2 = Vector2(float(port["x"]), float(port["y"]))
	var berth0: Vector2 = Vector2(float(port["berth"]["x"]), float(port["berth"]["y"]))
	var wide0: float = float(port["r"])
	sea._boat.position = isle + Vector2(700.0, 400.0)
	sea._boat.heading = 0.0
	var t0: float = _base
	var now: Array = [t0]
	Clock.install(func() -> float: return now[0])
	var cam: Cam = Cam.new()
	cam.sea = sea
	cam.at = isle + Vector2(0, 30.0)
	cam.zoom = 0.98
	tree.root.add_child(cam)
	# THE FRIENDS FIRST, AND THE MENU OPENS OVER THEM (Kong: straight from sailing
	# with friends into the upgrade screen, no shack in between). One take, on the
	# water off the island; the view goes across to it under the menu.
	var off: Vector2 = isle + Vector2(1450.0, 2100.0)
	sea._boat.position = off
	cam.at = off
	cam.zoom = 1.4
	_friends(["Ben", "Cal", "Dot"])
	var ends: Array = [Vector2(-360, -170), Vector2(370, -140), Vector2(300, 210)]
	var starts: Array = [Vector2(-1500, -420), Vector2(1550, -330), Vector2(1400, 620)]
	var m0: int = 0
	for f: int in range(-50, 150):
		if f == 0:
			_mark()
			m0 = Engine.get_frames_drawn()
		now[0] = float(now[0]) + 1000.0 / 60.0
		for i0: int in 3:
			var u0: float = clampf((f + 50 - i0 * 12) / 170.0, 0.0, 1.0)
			var at0: Vector2 = off + (starts[i0] as Vector2).lerp(ends[i0], 1.0 - pow(1.0 - u0, 2.6))
			var v0: Vector2 = ((ends[i0] as Vector2) - starts[i0]) * (2.6 * pow(1.0 - u0, 1.6)) / 170.0 * 60.0
			(_mates[i0] as Shipmate).state({ "x": at0.x, "y": at0.y, "vx": v0.x, "vy": v0.y, "facing": 1.0 if i0 == 0 else -1.0, "pose": "rest" })
		await tree.process_frame
	t0 = now[0]
	print("MENU ", Engine.get_frames_drawn())
	sea._dock("home")
	var across: Callable = func(u1: float) -> void:
		cam.at = off.lerp(isle + Vector2(0, 30.0), u1)
		cam.zoom = lerpf(1.4, 0.98, u1)
	var tw1: Tween = sea.create_tween()
	tw1.tween_method(across, 0.0, 1.0, 1.8).set_delay(0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw1.tween_callback(func() -> void:
		sea._boat.position = isle + Vector2(700.0, 400.0)
		for mt: Variant in _mates:
			(mt as Node2D).visible = false)
	await _frames(2)
	var m: HomesteadRoom = null
	for n: Node in sea._room_layer.get_children():
		if n is HomesteadRoom:
			m = n
	m._raise.site = ""
	m._picks["build"] = "house"
	m._paint()
	await _wait_s(0.55)
	for k: int in 2:
		await m._raise._bring("fish:shallows", mini(10, HomeWorks.left(db, "fish:shallows")), float(small[k]["id"]))
		await _wait_s(0.2)
	for g: String in ["timber", "iron", "coin"]:
		await _wait_s(0.2)
		await m._raise._bring(g, HomeWorks.left(db, g), null)
		await _wait_s(0.25)
	await _wait_s(0.6)
	print("RAISED ", HomeWorks.missing(db))
	Sound.anvil(false)
	_house(1, 0.0, [1, 1])           # the cottage is up as the menu lifts: no shack
	m.close()
	_clean()
	await _wait_s(0.25)
	print("POP ", Engine.get_frames_drawn())
	var steps: Array = [
		[0.0, 1, [1, 1]], [1.0, 2, [1, 1, 1]], [1.5, 3, [2, 2, 1, 1, 1]],
		[2.0, 4, [3, 2, 2, 2, 2, 2]], [3.0, 5, [3, 3, 3, 3, 3, 3]],
	]
	var land: Array = Js.list(Rules.data().get("homeLand"))
	var big: Array = land[land.size() - 1]
	var dock_end: Vector2 = Vector2(float(big[0]), float(big[1])) + (berth0 - isle) * float(big[2]) / wide0
	var want_at: Vector2 = cam.at
	var want_z: float = cam.zoom
	var from_at: Vector2 = Vector2.ZERO
	var from_z: float = 1.0
	var i: int = 0
	var off_b: float = 4.5 if brief else 5.0     # beats: the Castle has had its moment
	var pan_s: float = 1.4 if brief else 1.7     # seconds along to the boat
	var pan_z: float = 3.7 if brief else 2.9           # (the Locker's own framing of her is 2.9)
	if brief:
		cam.near = pan_z
	for f: int in int((off_b * BEAT + pan_s) * 60.0):
		var s: float = f / 60.0
		# She drifts off as the island grows, clear of its shore; and no buyer in the corner.
		# (To the end of the Castle's dock: the zoom ends on her there, over open water.)
		sea._boat.position = (isle + Vector2(700.0, 400.0)).lerp(dock_end, smoothstep(1.4 * BEAT, 3.0 * BEAT, s))
		for w: Node in sea._world.get_children():
			if w is Buyer:
				(w as Buyer).visible = false
		# The day: morning at the shack, dusk at the Castle, night over it, and dawn
		# on the way to the boat.
		var day: float = 0.5 * smoothstep(0.0, 3.2 * BEAT, s) + 0.16 * smoothstep(3.0 * BEAT, off_b * BEAT, s) + 0.44 * smoothstep(off_b * BEAT, off_b * BEAT + pan_s, s)
		now[0] = t0 + SeaClock.CYCLE_MS * day
		if i < steps.size() and s >= float(steps[i][0]) * BEAT:
			_go_up(steps[i])
			var row: Array = land[mini(int(steps[i][1]), land.size() - 1)]
			want_at = Vector2(float(row[0]), float(row[1]) - 10.0)
			want_z = 0.98 * pow(460.0 / float(row[2]), 0.82)
			if int(steps[i][1]) == 5:
				want_z *= 0.86
				want_at.y -= 90.0
			i += 1
		if s < off_b * BEAT:
			cam.at = cam.at.lerp(want_at, 1.0 - exp(-1.0 / 60.0 * 8.0))
			cam.zoom = lerpf(cam.zoom, want_z, 1.0 - exp(-1.0 / 60.0 * 8.0))
			from_at = cam.at
			from_z = cam.zoom
		else:
			var u: float = smoothstep(0.0, 1.0, (s - off_b * BEAT) / pan_s)
			cam.zoom = from_z * pow(pan_z / from_z, u)
			cam.at = from_at.lerp(sea._boat.position + Vector2(-430.0 / pan_z, 165.0 / pan_z / Chart.GROUND), u)
		await tree.process_frame
	print("LOCKER ", Engine.get_frames_drawn())
	db.save["rodItems"] = rods       # (now, or he is offered one on the way)
	cam.boat = true
	hud._open_loadout()
	sea._locker.slot = "boat"
	sea._locker._show_tab("boat")
	var picks: Array = [
		["boat", "equipped_boat", "celestial"], ["boat", "equipped_boat", "golden"],
		["rod", "rod_tier", 7.0], ["rod", "rod_tier", 10.0],
		["skin", "character_color", "galaxy"], ["skin", "character_color", "sky"], ["hat", "equipped_hat", "golden"],
		["pet", "equipped_pet", "monkey_golden"], ["pet", "equipped_pet", "parrot_gold"],
	]
	if brief:
		await _dress_up(m0)
		await _hold()
		return
	await _wait_s(0.5)
	for st: Array in picks:
		p[st[1]] = st[2]
		if st[0] == "boat":
			sea._locker._show_tab("boat")
		else:
			sea._locker.pick_slot(st[0])
		sea._boat.set_look(Skipper.look_of(p))
		Sound.plip()
		await _wait_s(0.42)
	await _hold()


## EVERYTHING THERE IS TO WEAR, FAST (Kong, 2026-12-30): the Locker flips through
## boats, rods and captains, a thing to each quarter beat, then down the hats, kind
## after kind, with a whole outfit to go with each. All in the one Locker: lifting it
## to come in close was a cut of its own (Kong: less seamless).
## (No flames on the captain or his boat: Kong did not like them here.)
const FLIPS: Array = [
	["boat", "equipped_boat", ["mahogany", "periwinkle", "ice", "golden", "celestial"]],
	["rod", "rod_tier", [3.0, 6.0, 10.0, 17.0, 18.0]],
	["skin", "character_color", ["pink", "sky", "ruby", "crystal", "galaxy"]],
]
## color, boat, hat, rod, pet (in the order the Locker lists the hats)
const OUTFITS: Array = [
	["autumn", "mahogany", "cheetah", 8.0, "parrot_red"],
	["pink", "offwhite", "santa_candy", 6.0, "monkey_golden"],
	["gray", "desert", "santa_jolly", 11.0, "parrot_red"],
	["ice", "ice", "santa_glacier", 9.0, "seal_gray"],
	["sand", "charcoal", "tricorn", 13.0, "parrot_gold"],
	["spectral", "ethereal", "tricorn_ghost", 17.0, "parrot_gold"],
	["forest", "oak", "rain", 5.0, "crab_gold"],
	["blue", "jetblack", "rain_storm", 19.0, "seal_gray"],
	["ruby", "periwinkle", "straw", 10.0, "parrot_red"],
	["gilded", "golden", "straw_gold", 14.0, "crab_gold"],
	["storm", "pistachio", "horned", 12.0, "lizard_indigo"],
	["abyssal", "abyssal", "horned_black", 16.0, "lizard_indigo"],
	["galaxy", "celestial", "horned_dragon", 18.0, "monkey_golden"],
]


func _dress_up(m0: int) -> void:
	const Q: float = 60.0 / 86.0 / 4.0        # a quarter beat
	const IN: float = 0.38                     # where edit_short.py comes in, on a beat
	var lk: Locker = sea._locker
	await _wait_s(0.35)
	# On the music's own grid from here.
	var q: int = ceili(((Engine.get_frames_drawn() - m0) / 60.0 - IN) / Q)
	var till: Callable = func(k: int) -> void:
		while Engine.get_frames_drawn() - m0 < roundi((IN + k * Q) * 60.0):
			await tree.process_frame
	print("FLIPS ", Engine.get_frames_drawn() - m0)
	for row: Array in FLIPS:
		for one: Variant in row[2]:
			await till.call(q)
			q += 1
			p[row[1]] = one
			if row[0] == "boat":
				lk._show_tab("boat")
			else:
				lk.pick_slot(row[0])
			sea._boat.set_look(Skipper.look_of(p))
			Sound.plip()
	print("OUTFITS ", Engine.get_frames_drawn() - m0)
	for n: int in OUTFITS.size():
		var o: Array = OUTFITS[n]
		await till.call(q)
		q += 2 if n < 3 else 1            # (picking up speed)
		for i: int in 5:
			p[["character_color", "equipped_boat", "equipped_hat", "rod_tier", "equipped_pet"][i]] = o[i]
		lk.pick_slot("hat")
		sea._boat.set_look(Skipper.look_of(p))
		Sound.plip()
		# (The page goes down with them, the one she wears in the middle of it.)
		await tree.process_frame
		await tree.process_frame
		var called: String = str(Skipper._find("hats", o[2])["name"])
		for l: Node in lk._scroll.find_children("*", "Label", true, false):
			if (l as Label).text == called:
				lk._scroll.scroll_vertical += int((l as Label).global_position.y - 560.0)
	print("LAST ", Engine.get_frames_drawn() - m0)
	await _wait_s(1.15)
	# THE PAGE GOES AND THE BOAT AFTER IT (Kong: the join to the crew was janky):
	# off to the left the two of them, the water darkening behind, and the crew's
	# cards come up on that same dark water in the next shot.
	lk.close()
	_clean()
	print("SHUT ", Engine.get_frames_drawn() - m0)
	# (A plain dusk over the live water: a menu's own water cannot be faded in.)
	var bed: ColorRect = ColorRect.new()
	bed.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bed.color = Color(0.012, 0.085, 0.075, 0.0)
	sea._room_layer.add_child(bed)
	var b: Boat = sea._boat
	var from: Vector2 = b.position
	for f: int in 110:
		var s: float = f / 60.0
		var u: float = clampf((s - 0.04) / 1.3, 0.0, 1.0)
		b.position = from + Vector2(-470.0 * pow(u, 2.2), 0.0)
		bed.color.a = 0.84 * smoothstep(0.1, 1.25, s)
		await tree.process_frame


## One house goes up on the island: a squash as it lands, dust off its foot.
func _go_up(st: Array) -> void:
	_house(int(st[1]), 0.0, st[2])
	var hs: Sprite2D = sea._home_house
	if hs != null and is_instance_valid(hs):
		var full: Vector2 = hs.scale
		hs.create_tween().tween_property(hs, "scale", full, 0.26).from(full * Vector2(0.97, 0.72)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var du: Dust = Dust.new()
		du.wide = hs.texture.get_width() * full.x * 0.8
		var box: Rect2 = hs.get_rect()
		du.position = hs.position + Vector2(box.get_center().x * full.x, (box.end.y - box.size.y * 0.1) * full.y)
		hs.get_parent().add_child(du)
	if int(st[1]) == 5:
		Sound.boom()
		Sound.bell()
	else:
		Sound.anvil(true)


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

## A mix of ships in the line (skins are the Man-o-War's alone).
const CREW_SHIPS: Array = [{}, { "shipTier": 3.0, "shipSkin": null }, { "shipTier": 6.0, "shipSkin": "galaxy_hull" }, { "shipTier": 4.0, "shipSkin": null }]


## FOUR SHIPS IN A LINE: "round" (both sides trading fire) or "xfire" (every
## captain's shot landing as one).
func _line(kind: String) -> void:
	var db: CaptainStore = sea.session.store
	var u: String = sea.session.uid
	p["expedition_xp"] = 2000.0
	p["ship_tier"] = _tier()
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
	for nm: String in (["Anna"] if kind == "duel" else ["Anna", "Ben", "Cal", "Dot"]):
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
	if kind == "duel":              # Krust and nobody else, as his scene left it
		Battle.foes(kb).resize(1)
	for fo0: Dictionary in Battle.foes(kb):
		fo0.erase("role")
		# Shots land in a film: no armour, and no sidestepping once the round is
		# resolved (below: their speed is what moves the target on the aim bar).
		fo0["dr"] = 0.0
		fo0["acc"] = -40.0
		if kind != "xfire":
			fo0["pattern"] = ["fire"]
		fo0["affix"] = {}
		fo0["max"] = 900.0
		fo0["hp"] = 900.0 if kind != "xfire" or fo0 != Battle.foes(kb)[0] else 330.0
	var gate: Vector2 = North.SEA_GATE + Vector2(-300, -1300)
	for i: int in range(1, seats.size()):
		var m: Shipmate = sea._mate(str(seats[i]["key"]))
		m.set_mate_name(str(seats[i]["name"]) if seats[i].has("name") else str(seats[i]["key"]).capitalize())
		m.set_look(Skipper.look_of(p).merged(LOOKS[i - 1], true).merged(CREW_SHIPS[i], true))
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
	for s0: Dictionary in kb["seats"]:
		s0["charges"] = 3.0
	kb["seats"][0]["speed"] = 99.0      # yours is the first shot away
	push.call("plan", [])
	var guard: int = 0
	while (bs._pumping or bs._foe_nodes.is_empty() or bs._t < 6.0) and guard < 900:
		guard += 1
		await tree.process_frame
	var plans: Array = []
	for s: Dictionary in kb["seats"]:
		s["charges"] = 3.0
		var i2: int = plans.size()
		if kind == "duel":
			plans.append({ "action": "fire", "aim": "critical", "target": 0 })
		elif kind == "round":
			plans.append({ "action": "fire" if i2 % 2 == 0 else "volley", "aim": "critical" if i2 < 3 else "hit", "target": i2 % maxi(1, Battle.foes(kb).size()) })
		else:
			plans.append({ "action": "volley" if i2 == 1 else "fire", "aim": "critical", "target": 0 })
	for fo: Dictionary in Battle.foes(kb):
		fo.erase("role")
		var j: int = Battle.foes(kb).find(fo)
		if kind != "xfire":
			fo["action"] = "fire"
			fo["charges"] = 3.0
		else:
			fo["action"] = "reload"
		bs._shown_hp["e%d" % j] = float(fo["hp"])
	_mark()
	# Aimed on screen (Kong: so players see the bar): Fire, the needle across, and
	# the critical it lands is the one the round is played with.
	await _wait_s(0.45)
	bs._choose("fire")
	OS.set_environment("QUICK_AIM", "1")
	await _lock_true(bs)
	print("LOCKED ", Engine.get_frames_drawn())
	await _wait_s(0.55)
	for fo: Dictionary in Battle.foes(kb):
		fo["speed"] = -20.0
	if kind == "duel":
		_near_fight(1.35)
		if bs._deck_log != null:
			bs._deck_log.visible = false
	push.call("playing", Battle.resolve(kb, plans))
	if kind == "duel":
		# He fires back, and again: shot for shot.
		for r2: int in 2:
			await _wait_s(0.4)
			while bs._pumping:
				await tree.process_frame
			print("TRADE ", Engine.get_frames_drawn())
			var fk: Dictionary = Battle.foes(kb)[0]
			fk["action"] = "fire"
			fk["charges"] = 3.0
			fk["speed"] = 60.0 if r2 == 0 else -20.0
			kb["seats"][0]["charges"] = 3.0
			push.call("playing", Battle.resolve(kb, [{ "action": "volley", "aim": "hit" if r2 == 0 else "critical", "target": 0 }]))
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


## A CHASE SKIN'S ABILITY, by the rules (Kong caught one with another's attack):
## SKIN names the crewmate, their own class says what it does and the fight's
## own rules say what it comes to.
func _chase() -> void:
	_near_fight(1.3)
	var bs: BattleStage = await _into_raid("cartographer")
	await _wait_s(0.8)
	var file: String = OS.get_environment("SKIN")
	var slug: String = OS.get_environment("SLUG")
	var cls: String = str(Crew.t()["classBySlug"][slug])
	var s0: Dictionary = bs.b["seats"][0]
	var sc: Dictionary = s0["crew"][0]
	sc["filename"] = file
	sc["name"] = str(Js.nz(Js.obj(Crew.t()["names"]).get(slug), slug.capitalize()))
	sc["cls"] = cls
	sc["ms"] = (Crew.t()["classes"][cls]["milestones"] as Array).back()
	s0["used"] = []
	s0["abilityThisTurn"] = false
	var ev: Array = []
	preload("res://core/battle_crew.gd").use_ability(bs.b, 0, sc["id"], 0, ev)
	bs._busy = true
	bs._clear_deck()
	print("ABILITY hp ", Battle.foes(bs.b)[0]["max"], " ", sc["name"], " ", cls, " ", ev)
	_mark()
	for x: Dictionary in ev:
		await bs._one(x)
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


## THE DIVE: the breather's question, dive chosen, the water taking her down.
func _dive2() -> void:
	var gt: GauntletTable = await _down("davy")
	Js.obj(gt._r["run"].get("roll"))["cleared"] = 18.0
	gt._r["run"]["pot"] = 7400.0
	gt._r["caps"]["me"]["boons"] = { "powder_and_shot": 2.0, "wildfire": 1.0, "broadside_mastery": 1.0 }
	gt._breather()
	await _wait_s(2.9)
	_mark()
	await _wait_s(1.6)
	gt.handle("me", sea.session, ["vote", "dive"])
	await _hold()


## THE GAUNTLET, ONE RUN GOING DOWN (Kong: the old clips felt "kinda random"): the
## power picked, and the very next shot sets a ship alight. The whirlpool is the
## way in and only that, turning slowly (Kong: one at every depth was "a bit
## nauseating"); between depths the ship keeps its place and the water changes.
func _g_run() -> void:
	tree.root.gui_disable_input = true
	var g: Gulf = _gulf(1.0)
	var gt: GauntletTable = await _down("davy")
	var bs: BattleStage = _stage()
	while bs._busy:
		await tree.process_frame
	var want: Array = ["ghostward", "wildfire", "powder_and_shot"]
	gt._r["run"]["banned"] = Js.list(Gauntlet.t().get("boons")).map(func(x: Dictionary) -> String: return str(x["id"])).filter(func(x: String) -> bool: return not want.has(x))
	var foe: Dictionary = Battle.foes(bs.b)[0]
	foe["max"] = 140.0
	foe["hp"] = 140.0
	gt._r["b"] = bs.b
	gt._open_draft("", 1)
	var ids: Array = Js.list(Js.obj(gt._r.get("draft")).get("cards")).map(func(x: Dictionary) -> String: return str(x.get("id")))
	print("DRAFT ", ids)
	await _wait_s(2.6)
	g.spin(0.0)
	_mark()
	print("OPEN ", Engine.get_frames_drawn())
	g.open(0.5)
	await _wait_s(1.15)
	var picks: Array = bs._ov._picks
	var at: int = maxi(0, ids.find("wildfire"))
	for n: int in picks.size():
		if n != at:
			(picks[n] as Control).create_tween().tween_property(picks[n], "modulate:a", 0.25, 0.2)
	var card: Control = picks[at]
	card.pivot_offset = card.size / 2.0
	Motion.ease_rise(card.create_tween(), card, "scale", Vector2(1.12, 1.12), 0.22)
	await _wait_s(0.5)
	preload("res://game/battle_stage_dive.gd")._sheet_aside(bs)
	_strike(bs, true)
	await _until_hit(bs)
	await _wait_s(1.3)
	await _hold()


## A DEEPER WATER, one big hit in it: DEPTH, and PAY how hard the guns hit by then.
func _g_deep() -> void:
	tree.root.gui_disable_input = true
	var d: int = int(OS.get_environment("DEPTH"))
	var gt: GauntletTable = await _down("davy")
	var bs: BattleStage = _stage()
	while bs._busy:
		await tree.process_frame
	var run: Dictionary = gt._r["run"]
	run["roll"]["cleared"] = float(d - 1)
	run["roll"]["prevWasBoss"] = true
	Dice.install(Dice.Mulberry32.new(int(OS.get_environment("DSEED")) if OS.get_environment("DSEED") != "" else 3))
	for n: int in 400:
		run["peek"] = gt._roll_field(1)
		if "%s:%s" % [run["peek"]["enemy"].get("raidId"), run["peek"]["enemy"].get("key")] == OS.get_environment("FOE") and not run["peek"]["isElite"]:
			break
	gt._r["b"] = bs.b
	bs.b["seats"][0]["dmgMult"] = float(bs.b["seats"][0]["dmgMult"]) * float(OS.get_environment("PAY"))
	gt._descend()
	await _wait_s(1.0)
	var guard: int = 0
	while (bs._pumping or bs._busy) and guard < 1200:
		guard += 1
		await tree.process_frame
	await _wait_s(1.0)
	bs._clear_deck()      # (gone before the picture fades in)
	await _wait_s(0.6)
	print("FOE ", Battle.foes(bs.b)[0]["name"], " ", Battle.foes(bs.b)[0]["max"])
	var dc: Control = preload("res://game/battle_stage_hud.gd").DepthCall.new()
	dc.depth = d
	dc.band = Gauntlet.band(d, "davy")
	bs.add_child(dc)
	if bs._deck_log != null:      # (the trailer's own words stand there)
		bs._deck_log.visible = false
	# (Whole when the ball leaves, gone when it lands.)
	Battle.foes(bs.b)[0]["armor"] = 0.0
	_strike(bs, false)
	await _wait_s(float(OS.get_environment("LEAD")) if OS.get_environment("LEAD") != "" else 0.1)
	_mark()
	await _until_hit(bs)
	if OS.get_environment("LAST") == "":
		# (Its name gone before the next depth's comes up in the same place.)
		await _wait_s(0.25)
		dc.leave()
		await _wait_s(1.0)
	else:
		# The deepest goes dark, so no ship ever fades over the boats that follow.
		await _wait_s(0.5)
		var l: CanvasLayer = CanvasLayer.new()
		l.layer = 90
		tree.root.add_child(l)
		var v: ColorRect = ColorRect.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.color = Color(0.01, 0.05, 0.075, 0.0)
		l.add_child(v)
		v.create_tween().tween_property(v, "color:a", 1.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await _wait_s(1.2)
	await _hold()


## Your shot, by the rules: a critical, and alight with it when it leaves them afloat.
func _strike(bs: BattleStage, burn: bool) -> void:
	bs._busy = true
	bs._clear_deck()
	var foe: Dictionary = Battle.foes(bs.b)[0]
	foe["speed"] = -90.0
	foe["dr"] = 0.0
	foe["affix"] = {}
	foe["action"] = "reload"
	bs._shown_hp["e0"] = float(foe["hp"])
	bs.b["seats"][0]["charges"] = 3.0
	var ev: Array = Battle.resolve(bs.b, [{ "action": "fire", "aim": "critical", "target": 0 }]).filter(func(x: Dictionary) -> bool: return x["t"] in ["shot", "eAblaze", "sunkEnemy"])
	if burn:
		foe.erase("burn")
		ev = ev.filter(func(x: Dictionary) -> bool: return x["t"] != "eAblaze") + [{ "t": "eAblaze", "seat": 0, "dmg": 12.0, "turns": 3.0 }]
	print("GUN ", Engine.get_frames_drawn(), " ", ev.map(func(x: Dictionary) -> String: return "%s %s" % [x["t"], x.get("dmg", x.get("raw", ""))]))
	for x: Dictionary in ev:
		if x["t"] == "eAblaze":      # (alight from the ball that lights it, not before)
			foe["burn"] = { "turns": 3.0, "dmg": 12.0, "by": 0.0 }
		await bs._one(x)


func _until_hit(bs: BattleStage) -> void:
	var h0: float = float(bs._shown_hp["e0"])
	var guard: int = 0
	while float(bs._shown_hp.get("e0", h0)) == h0 and guard < 400:
		guard += 1
		await tree.process_frame
	print("HIT ", Engine.get_frames_drawn())


## INSIDE THE WHIRLPOOL: the arms sweeping in over the whole picture and the dark
## with them (shut), or out past it (open). Turned to the same place whenever it is
## fully shut, so one clip ends on the very picture the next begins with.
class Gulf:
	extends Control
	var k: float = 1.0
	var turn: float = 0.0
	const SPIN: float = 1.1

	func _process(d: float) -> void:
		turn += d * SPIN
		visible = k > 0.001
		queue_redraw()

	func spin(to: float) -> void:
		turn = to

	func open(secs: float) -> void:
		create_tween().tween_property(self, "k", 0.0, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	func shut(secs: float) -> void:
		turn = -secs * SPIN
		var tw: Tween = create_tween()
		tw.tween_property(self, "k", 1.0, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await tw.finished
		print("SHUT ", Engine.get_frames_drawn())

	func _draw() -> void:
		var c: Vector2 = size / 2.0
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.045, 0.2, 0.215, smoothstep(0.1, 0.85, k)))
		draw_set_transform(c, 0.0, Vector2(1.0, 0.72))
		var open_by: float = 1.0 - k
		var rad: float = 1350.0 * (1.0 + open_by * 0.3)
		var eye: float = 620.0 * (1.0 + open_by * 0.5)
		draw_texture_rect(FxSheet.glow(), Rect2(-Vector2(eye, eye), Vector2(eye, eye) * 2.0), false, Color(0.0, 0.015, 0.03, k))
		# The broad bands of the maelstrom's own water, under its foam.
		for band: int in 7:
			var bp: PackedVector2Array = PackedVector2Array()
			var bw: PackedFloat32Array = PackedFloat32Array()
			for j0: int in 26:
				var s2: float = j0 / 25.0
				bp.append(Vector2.from_angle(TAU * band / 7.0 + 0.35 + turn + s2 * 3.4) * rad * (1.0 - s2 * 0.88))
				bw.append(lerpf(230.0, 14.0, sqrt(s2)))
			FxSheet.ribbon(self, bp, bw, Color(0.1, 0.33, 0.34, 0.55 * smoothstep(0.1, 0.8, k)) if band % 2 == 0 else Color(0.015, 0.11, 0.13, 0.6 * smoothstep(0.1, 0.8, k)))
		for ring: int in 2:
			var arms: int = 7 if ring == 0 else 11
			for arm: int in arms:
				var a0: float = TAU * arm / arms + turn * (1.0 if ring == 0 else 1.35) + ring * 0.3
				var seed0: float = float(arm * 13 + ring * 71)
				var torn: int = 5 if ring == 0 else 8
				for i: int in torn:
					var gap: float = sin(seed0 * 0.7 + i * 1.9)
					if ring == 1 and gap < -0.2:
						continue
					var s0: float = float(i) / torn
					var s1: float = s0 + (0.94 + 0.14 * gap if ring == 0 else 0.5 + 0.2 * gap) / torn
					var pts: PackedVector2Array = PackedVector2Array()
					var ws: PackedFloat32Array = PackedFloat32Array()
					for j: int in 12:
						var q: float = j / 11.0
						var s: float = lerpf(s0, s1, q)
						pts.append(Vector2.from_angle(a0 + s * 3.4) * rad * (1.0 - s * 0.9))
						ws.append(lerpf(58.0, 8.0, s) * (1.0 if ring == 0 else 0.4) * pow(sin(q * PI), 0.6) * (0.75 + 0.25 * gap))
					FxSheet.ribbon(self, pts, ws, Color(0.66, 0.85, 0.86, smoothstep(0.0, 0.55, k) * 0.6 * (0.62 - s0 * 0.4) * (1.0 if ring == 0 else 0.6)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _gulf(k: float) -> Gulf:
	var l: CanvasLayer = CanvasLayer.new()
	l.layer = 90
	tree.root.add_child(l)
	var g: Gulf = Gulf.new()
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.k = k
	l.add_child(g)
	return g


## THE MAELSTROM: her ship standing in to it, alone.
func _whirl() -> void:
	_clean()
	_campaign_open()
	var at: Vector2 = GauntletTable.maelstrom_of("davy")
	sea._xfog.visible = false
	tree.process_frame.connect(func() -> void: sea._xfog.visible = false)
	sea._boat.position = at + Vector2(-1500, 760)
	sea._zoom_to = 0.8
	sea._camera.zoom = Vector2.ONE * 0.8
	sea._boat.target = at + Vector2(-60, 60)
	await _wait_s(0.7)
	_mark()
	# In after her: the view closes on the eye as the ship goes over the edge, until there is only the whirlpool.
	for nm: Node in sea._world.find_children("", "Label", true, false):
		(nm as Label).visible = false
	await _wait_s(2.6)
	var cam: Cam = Cam.new()
	cam.sea = sea
	cam.at = Vector2(sea._camera.position.x, sea._camera.position.y / Chart.GROUND)
	cam.zoom = sea._camera.zoom.x
	tree.root.add_child(cam)
	var c0: Vector2 = cam.at
	var z0: float = cam.zoom
	var g: Gulf = _gulf(0.0)
	var b0: Vector2 = sea._boat.position
	for f: int in 110:
		var u: float = f / 109.0
		cam.at = c0.lerp(at, smoothstep(0.0, 0.8, u))
		cam.zoom = z0 * pow(3.2, u * u)
		sea._boat.scale = Vector2.ONE * lerpf(1.0, 0.45, smoothstep(0.35, 1.0, u))
		if f == 72:
			g.shut(0.6)
		await tree.process_frame
	await _hold()
