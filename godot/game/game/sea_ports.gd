extends RefCounted
## Part of Sea (game/sea.gd): THE PORTS AND THE NORTH. Each port drawn on the
## water (its plate, its buildings, its berth), the northern rocks, what
## tying up at each berth opens, the Mainland's doors, the expedition row, the
## change of boat at the seam, the Sea Gate, and the crew hall's sunrise. The
## state (the berths, the house) stays on the Sea.
## Split out of game/sea.gd on 2026-10-10 for size.


## THE HOME ISLAND GROWS with the last two houses (Kong, 2026-12-29: the Castle
## was too big for it), south and east into open water (port_rules homeLand: the
## centre and radius for each house). Its berth keeps its place by the dock. The
## one entry in Chart.ports() is changed, so the shore, the autopilot and the
## chart all follow. True if it is not the size it was.
static var _land0: Dictionary = {}


static func grow_home(o: Sea) -> bool:
	var rows: Array = Js.list(Rules.data().get("homeLand"))
	if rows.is_empty():
		return false
	var port: Dictionary = Chart.port("home")
	if _land0.is_empty():
		_land0 = port.duplicate(true)
	var row: Array = rows[mini(Homestead.tier(Homestead.of(o.session.store)), rows.size() - 1)]
	if float(port["r"]) == float(row[2]):
		return false
	var k: float = float(row[2]) / float(_land0["r"])
	port["x"] = float(row[0])
	port["y"] = float(row[1])
	port["r"] = float(row[2])
	port["berth"]["x"] = float(row[0]) + (float(_land0["berth"]["x"]) - float(_land0["x"])) * k
	port["berth"]["y"] = float(row[1]) + (float(_land0["berth"]["y"]) - float(_land0["y"])) * k
	SeaRoute.again()
	return true


## How much smaller a thing of the same size is on the bigger island.
static func _home_k(d: float) -> float:
	return float(_land0.get("r", d / 2.0)) * 2.0 / d


## A boat where there is land now is put at the dock.
static func off_the_land(o: Sea) -> void:
	# (The harbor was redrawn 2026-12-30: a save may lie where there is land now.)
	if o._boat != null:
		o._boat.position = Chart.off_shore(o._boat.position, o._boat.clear() + 20.0).get("at", o._boat.position)
	var port: Dictionary = Chart.port("home")
	if o._boat != null and Shore.inside(port, o._boat.position, o._boat.clear()):
		o._boat.position = Shore.nearest(port, Vector2(float(port["berth"]["x"]), float(port["berth"]["y"])), o._boat.clear() + 20.0)


static func draw_port(o: Sea, port: Dictionary) -> void:
	if port["id"] == "home":
		grow_home(o)
		for n: Node in o._home_land:
			n.queue_free()
		o._home_land = []
	var c: Vector2 = Vector2(float(port["x"]), float(port["y"]))
	var r: float = float(port["r"])
	var d: float = r * 2.0
	var pl: Variant = port.get("plate")
	if pl != null:
		var plate: Sprite2D = Sprite2D.new()
		plate.texture = Lit.tex(String((pl as Dictionary)["art"]))
		if plate.texture != null:
			var w: float = d * float(pl.get("width", 1.0))
			var sc: float = w / float(plate.texture.get_width())
			plate.scale = Vector2(sc, sc / Chart.GROUND)
			var h: float = plate.texture.get_height() * sc
			plate.position = c + Vector2(0, (0.5 - float(pl.get("water", 0.42))) * h / Chart.GROUND)
			plate.z_index = -2
			o._world.add_child(plate)
			Shore.trace(plate)
			if port["id"] == "home":
				o._home_land.append(plate)
	var bds: Array = port["buildings"]
	# The Homestead wears the house that stands (core/homestead.gd).
	if port["id"] == "home":
		bds = [Homestead.sea_building(o.session.store)]
	# The Crew Hall's island wears what the captain has built there.
	elif port["id"] == "crew_hall":
		bds = []
		refresh_hall(o)
	# The forge's island wears the best forge the captain owns.
	elif port["id"] == "forge_isle":
		bds = []
		refresh_forge(o)
	for bd: Dictionary in bds:
		var b: Sprite2D = Sprite2D.new()
		b.texture = Lit.tex(String(bd["art"]))
		if b.texture == null:
			continue
		var bs: float = d * float(bd["scale"]) / float(b.texture.get_width())
		b.scale = Vector2(bs, bs / Chart.GROUND)
		b.offset = Vector2(0, -b.texture.get_height() / 2.0)
		b.position = c + Vector2(-r + float(bd["x"]) / 100.0 * d, -r + float(bd["y"]) / 100.0 * d)
		o._world.add_child(b)
		if port["id"] == "home":
			if o._home_house != null and is_instance_valid(o._home_house):
				o._home_house.queue_free()
			o._home_house = b
			refresh_site(o)
			HomeLights.place(o)
	# Its quay, out in the water off the painted shore (the web's were laid to
	# the land's circle, and some of them are on the beach).
	var be: Dictionary = port["berth"]
	var quay: Vector2 = Vector2(float(be["x"]), float(be["y"]))
	if Shore.inside(port, quay, Chart.HULL + SeaRoute.KEEP_OFF + 10.0):
		quay = Shore.nearest(port, quay, Chart.HULL + SeaRoute.KEEP_OFF + 12.0)
		be["x"] = quay.x
		be["y"] = quay.y
	var berth: Berth = Berth.new()
	berth.r = float(be["r"])
	berth.position = Vector2(float(be["x"]), float(be["y"]))
	berth.z_index = -1
	o._world.add_child(berth)
	o._berths[port["id"]] = berth
	if port["id"] == "home":
		o._home_land.append(berth)


## THE FORGE ON ITS ISLAND (port_rules seaForge): the Forge, the Abyssal Forge or
## the Accelerator, by what the Lockers have sold; redrawn when one is bought.
static func refresh_forge(o: Sea) -> void:
	if o._own_forge != null and is_instance_valid(o._own_forge):
		o._own_forge.queue_free()
	o._own_forge = null
	var port: Dictionary = Chart.port("forge_isle")
	var d: float = float(port["r"]) * 2.0
	var p: Dictionary = o.session.profile()
	var bd: Dictionary = Rules.data()["seaForge"][2 if Forge.has_transmute(p) else (1 if Forge.has_abyssal(p) else 0)]
	var s: Sprite2D = Sprite2D.new()
	s.texture = Lit.tex(str(bd["art"]))
	if s.texture == null:
		s.free()
		return
	var sc: float = d * float(bd["scale"]) / float(s.texture.get_width())
	s.scale = Vector2(sc, sc / Chart.GROUND)
	s.offset = Vector2(0, -s.texture.get_height() / 2.0)
	s.position = Vector2(float(port["x"]), float(port["y"])) + (Vector2(float(bd["x"]), float(bd["y"])) / 100.0 - Vector2(0.5, 0.5)) * d
	o._own_forge = s
	o._world.add_child(s)


## THE CREW HALL ON ITS ISLAND (port_rules seaHall): the hall, the training yard
## and the stores the captain owns, redrawn whole after an upgrade. One node, so
## the stores always stand behind the hall and the yard before it.
static func refresh_hall(o: Sea) -> void:
	if o._own_hall != null and is_instance_valid(o._own_hall):
		o._own_hall.queue_free()
	var port: Dictionary = Chart.port("crew_hall")
	var d: float = float(port["r"]) * 2.0
	var prof: Dictionary = o.session.profile()
	var rules: Dictionary = Rules.data()["seaHall"]
	var tier: int = Crew.clamp_hall(prof.get("crew_hall_tier"))
	var yard: int = Crew.clamp_hall(prof.get("crew_drill_level"))
	var stores: int = Crew.clamp_hall(prof.get("crew_stores_level"))
	var row: Dictionary = rules["tiers"][tier - 1]
	var at: Array = row["hall"]
	var corner: Vector2 = Vector2(float(port["x"]), float(port["y"])) - Vector2(d, d) / 2.0
	var foot: Vector2 = corner + Vector2(float(at[1]), float(at[2])) / 100.0 * d
	o._own_hall = Node2D.new()
	o._own_hall.position = foot
	for b: Array in [
		["/crew/hall-stores-%d.png" % stores, rules["storesSize"][stores - 1], row["stores"]],
		["/crew/hall_%d.png" % tier, at[0], [at[1], at[2]]],
		["/crew/hall-drill-%d.png" % yard, rules["yardSize"][yard - 1], row["yard"]],
	]:
		var s: Sprite2D = Sprite2D.new()
		s.texture = Lit.tex(str(b[0]))
		if s.texture == null:
			s.free()
			continue
		var sc: float = d * float(b[1]) / float(s.texture.get_width())
		s.scale = Vector2(sc, sc / Chart.GROUND)
		s.offset = Vector2(0, -s.texture.get_height() / 2.0)
		s.position = corner + Vector2(float(b[2][0]), float(b[2][1])) / 100.0 * d - foot
		o._own_hall.add_child(s)
	o._world.add_child(o._own_hall)


## What the Homestead shows: its house, and how far the next one has come
## ("1:2" is a cottage with a longhouse at its second stage; core/home_works.gd).
static func home_now(o: Sea) -> String:
	var db: CaptainStore = o.session.store
	var share: float = HomeWorks.share(db)
	var out: String = "%d:%d" % [Homestead.tier(Homestead.of(db)), HomeRaise.stage(share) if share > 0.0 else -1]
	for y: Dictionary in HomeWorks.yards() if HomeWorks.on() else []:
		var lv: int = HomeWorks.level(db, y["id"])
		out += ":%d%s" % [lv, "+" if lv == 0 and HomeWorks.share(db, y["id"]) > 0.0 else ""]
	return out


## THE BUILDING SITE: the crew's next house going up on the free side of the
## island, a pile of timber first, then its frame, then its walls (port_rules
## homeWorks.sites: x, y and width, in parts of the island, by house).
static func refresh_site(o: Sea) -> void:
	if o._home_site != null and is_instance_valid(o._home_site):
		o._home_site.queue_free()
	o._home_site = null
	o._home_was = home_now(o)
	_yards(o)
	var st: int = int(o._home_was.get_slice(":", 1))
	if st < 0:
		return
	var house: int = Homestead.tier(Homestead.of(o.session.store)) + 1
	var at: Array = Js.list(Js.obj(HomeWorks.cfg().get("sites")).get(str(house)))
	var t: Texture2D = HomeRaise.art(house, HomeWorks.share(o.session.store))
	if t == null or at.is_empty():
		return
	var port: Dictionary = Chart.port("home")
	var d: float = float(port["r"]) * 2.0
	var s: Sprite2D = Sprite2D.new()
	s.texture = t
	var sc: float = d * float(at[2]) * (0.4 if st == 0 else 1.0) / float(t.get_width())
	s.scale = Vector2(sc, sc / Chart.GROUND)
	s.offset = Vector2(0, -t.get_height() / 2.0)
	# (The Castle rises behind the house: its first timber lies out in front.)
	var k: int = 3 if st == 0 and at.size() > 4 else 0
	s.position = Vector2(float(port["x"]), float(port["y"])) + (Vector2(float(at[k]), float(at[k + 1])) / 100.0 - Vector2(0.5, 0.5)) * d
	o._home_site = s
	o._world.add_child(s)


## THE BUILDINGS ROUND THE HOUSE (HomeWorks.yards), each at its spot (port_rules
## homeWorks.yards, "at": where its foot stands, in parts of the island) and as
## wide as its level; a pile of timber where a first one has been begun. Furthest
## back first, so a nearer one stands before it.
static func _yards(o: Sea) -> void:
	if o._home_yards != null and is_instance_valid(o._home_yards):
		o._home_yards.queue_free()
	o._home_yards = null
	if not HomeWorks.on():
		return
	var db: CaptainStore = o.session.store
	var port: Dictionary = Chart.port("home")
	var d: float = float(port["r"]) * 2.0
	var hold: Node2D = Node2D.new()
	hold.position = Vector2(float(port["x"]), float(port["y"])) + Vector2(0, 0.16) * d
	var rows: Array = HomeWorks.yards().duplicate()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"][1] < b["at"][1])
	for y: Dictionary in rows:
		var lv: int = HomeWorks.level(db, y["id"])
		if lv <= 0 and HomeWorks.share(db, y["id"]) <= 0.0:
			continue
		var s: Sprite2D = Sprite2D.new()
		s.texture = Lit.tex("/" + str(y["levels"][lv - 1]["image"])) if lv > 0 else Skipper.tex("goods_timber.png")
		if s.texture == null:
			s.free()
			continue
		var tall: float = 0.6 if y["id"] == "watchtower" else 1.0
		var sc: float = d * (float(HomeWorks.cfg()["yardWide"][lv - 1]) * tall if lv > 0 else 0.07) * pow(_home_k(d), 0.6) / float(s.texture.get_width())
		s.scale = Vector2(sc, sc / Chart.GROUND)
		s.offset = Vector2(0, -s.texture.get_height() / 2.0)
		s.position = (Vector2(float(y["at"][0]), float(y["at"][1])) / 100.0 - Vector2(0.5, 0.66)) * d
		# Its shadow on the grass, as the houses have (the same picture's scale, a
		# little wider and taller: yard-<id>-<level>-shade.png).
		var under: Texture2D = Skipper.tex(str(y["levels"][lv - 1]["image"]).replace(".png", "-shade.png")) if lv > 0 else null
		if under != null:
			var sh: Sprite2D = Sprite2D.new()
			sh.texture = under
			sh.scale = s.scale
			sh.position = s.position
			var more: Vector2 = under.get_size() - s.texture.get_size()
			sh.offset = s.offset + more / 2.0
			hold.add_child(sh)
		hold.add_child(s)
	o._home_yards = hold
	o._world.add_child(hold)


## The house redrawn after a build.
static func refresh_home(o: Sea) -> void:
	if grow_home(o):
		draw_port(o, Chart.port("home"))
		off_the_land(o)
		return
	refresh_site(o)
	if o._home_house == null or not is_instance_valid(o._home_house):
		return
	var bd: Dictionary = Homestead.sea_building(o.session.store)
	var port: Dictionary = Chart.port("home")
	var c: Vector2 = Vector2(float(port["x"]), float(port["y"]))
	var r: float = float(port["r"])
	var d: float = r * 2.0
	o._home_house.texture = Lit.tex(String(bd["art"]))
	if o._home_house.texture == null:
		return
	var bs: float = d * float(bd["scale"]) / float(o._home_house.texture.get_width())
	o._home_house.scale = Vector2(bs, bs / Chart.GROUND)
	o._home_house.offset = Vector2(0, -o._home_house.texture.get_height() / 2.0)
	o._home_house.position = c + Vector2(-r + float(bd["x"]) / 100.0 * d, -r + float(bd["y"]) / 100.0 * d)
	HomeLights.place(o)


## The rocks of the north (North), and the Sea Gate's name.
static func draw_north(o: Sea) -> void:
	# STANDING IN THE SEA (Kong: "the waterlines on the rocks don't look good
	# or natural"): wet and dark along its own foot (fx/rock_foot.gdshader),
	# with the shore's foam lapping round it as it does the islands.
	for r: Array in North.rocks():
		var t: Texture2D = Skipper.tex(r[0])
		if t == null:
			continue
		var holder: Node2D = Node2D.new()
		holder.position = Vector2(float(r[1]), float(r[2]))
		o._world.add_child(holder)
		var s: Sprite2D = Sprite2D.new()
		s.texture = t
		var sc: float = float(r[3]) / float(t.get_width())
		s.scale = Vector2(sc, sc / Chart.GROUND)
		var band: Vector2 = Skipper._band(t)
		# Standing on the water: the picture's foot at its point.
		s.offset = Vector2(0, -t.get_height() * (band.y - 0.5))
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = preload("res://game/fx/rock_foot.gdshader")
		m.set_shader_parameter("foot", Shore.foot_of(t)["strip"])
		m.set_shader_parameter("size", t.get_size() * sc)
		m.set_shader_parameter("seed", randf() * 50.0)
		s.material = m
		Shore.trace_foot(s)
		holder.add_child(s)
	for sign: Array in [["The Sea Gate", North.SEA_GATE + Vector2(0, 520.0)]]:
		var holder: Node2D = Node2D.new()
		holder.position = sign[1]
		holder.scale = Vector2(1.0, 1.0 / Chart.GROUND)
		holder.z_index = 5
		o._world.add_child(holder)
		# Lettering on the water: the one recipe (the hero role, Kit.lift),
		# lifted out of the night with the other words on the water.
		var l: Label = Kit.lift(Kit.text(null, sign[0], "hero", Kit.SEA_INK))
		holder.add_child(l)
		l.position = Vector2(-l.get_minimum_size().x / 2.0, -30.0)
		o._gate_sign = l


## The bell and the buzz of tying up.
static func dock_bell() -> void:
	Rumble.buzz([18, 40, 24])
	Sound.bell()


## A room over the sea from a mooring: it gets the session, holds the HUD
## while it is up, and on_closed runs as it closes.
static func open_room(o: Sea, room: Control, on_closed: Callable) -> void:
	room.set("session", o.session)
	room.connect("closed", on_closed)
	o._hold(room, o._room_layer)


## Tying up: the bell, then whatever the port opens.
## TYING UP (Kong, 2026-12-30: "very rigid how you dock"): she drifts in to the
## nearest stretch of shore by herself, and then it opens. Steer and she is let
## go. land: a port or an isle.
static func tie_up(o: Sea, land: Dictionary, then: Callable) -> void:
	o._boat.glide_to(Shore.nearest(land, o._boat.position, o._boat.clear() + 8.0), func() -> void:
		if o.stage == null and not o._hud.busy():
			then.call())


static func dock(o: Sea, id: String) -> void:
	top_up(o, false)
	match id:
		"home":
			dock_bell()
			# (The bait on the line now, for an outfit saved at home.)
			if o._hud._bait != str(Js.nz(o.session.profile().get("last_used_bait"), "worm")):
				o.session.act("pickBait", [o._hud._bait])
			var hr: HomesteadRoom = HomesteadRoom.new()
			var fight: Array = [""]
			hr.practise.connect(func(raid: String) -> void: fight[0] = raid)
			open_room(o, hr, func() -> void:
				o.refresh_home()
				o._hud.set_bait(str(Js.nz(o.session.profile().get("last_used_bait"), "worm")))
				o._boat.set_look(o._my_look())
				if fight[0] != "":
					o.practise(fight[0]))
		"mainland":
			o._go_ashore()
		"shipyard":
			dock_bell()
			o._enter_room("shipyard")
		"crew_hall":
			dock_bell()
			open_room(o, CrewHall.new(), func() -> void:
				o._hud.refresh()
				refresh_hall(o))
		"forge_isle":
			dock_bell()
			open_room(o, ForgeBench.new(), o._hud.refresh)
		"posting_house":
			dock_bell()
			open_room(o, BountyBoard.new(), o._hud.refresh)
		"charterhouse":
			dock_bell()
			open_room(o, VoyageBoard.new(), o._hud.refresh)
		"trawl_fleet":
			dock_bell()
			open_room(o, TrawlHarbor.new(), o._hud.refresh)
		"trawl_docks":
			# The Tally House: the day's orders, in the Locker.
			dock_bell()
			o._open_locker("orders", "")
		"gunwharf":
			dock_bell()
			# Somebody to seat or something to mount: straight to Your ship.
			var gs: GunwharfSheet = GunwharfSheet.new()
			if NextStep.to_fit(o.session.store, o.session.uid):
				gs._tab = "ship"
			open_room(o, gs, func() -> void:
				o._open_sea_gate()
				reship(o))
		_:
			Rumble.tap(10)
			var p: Dictionary = Chart.port(id)
			if North.COMING.has(id):
				Sound.bell()
				o._show_find(SeaFinds.panel(o._room_layer, str(Js.obj(p.get("plate")).get("art", "")).trim_prefix("/"), "Moored", str(p.get("name", "")),
					[[str(p.get("blurb", "")).replace("’", "'"), "body_strong"], [North.COMING[id], "note"], ["Its rooms come in a later build of the port.", "small"]], []))
			else:
				o._hud.toast("%s isn't built yet in this build." % p.get("name", "That port"))


static func go_ashore(o: Sea) -> void:
	dock_bell()
	var a: Ashore = Ashore.new()
	a.chose.connect(o._enter_room)
	o._hold(a, o._hud_layer)


static func enter_room(o: Sea, door: String) -> void:
	# A Room, or a menu with no panel (SideMenu).
	var room: Control
	match door:
		"market":
			room = MarketRoom.new()
		"shipyard":
			room = ShipyardRoom.new()
		"den", "den:slots", "den:roulette", "den:blackjack":
			# "den:roulette": the Den opened on that game (the crew's
			# callout's Join, game/den_callout.gd).
			room = DenRoom.new()
			if door.contains(":"):
				(room as DenRoom).game = door.get_slice(":", 1)
		"parlor":
			room = ParlorRoom.new()
		"chart_room":
			room = ChartStudy.new()
		"tavern":
			room = TavernRoom.new()
		_:
			room = TackleRoom.new()
	room.set("session", o.session)
	room.connect("closed", func() -> void:
		o._boat.set_look(Skipper.look_of(o.session.profile()))
		o._boat.set_fit(o.session.profile())
		o._send_look()
		o._hud.refresh())
	o._hold(room, o._room_layer)


## The expedition row (Crew, Recruits, Ship), north of the seam.
static func open_expedition(o: Sea, what: String) -> void:
	if o._hud.busy():
		return
	var c: Control
	if what == "ship":
		open_fit(o)
		return
	else:
		var ch: CrewHall = CrewHall.new()
		ch.session = o.session
		ch.at_hall = false
		ch.room = "roster" if what == "crew" else "recruit"
		ch.closed.connect(func() -> void: o._hud.refresh())
		c = ch
	o._hold(c, o._room_layer)


## YOUR SHIP, FITTED OUT ANYWHERE AT SEA (Kong, 2026-12-29): the Gunwharf's
## own screen (game/fit_out.gd) without the yard. item: a raid item to fit.
static func open_fit(o: Sea, item: String = "") -> void:
	if o._hud.busy():
		return
	var g: GunwharfSheet = GunwharfSheet.new()
	g.session = o.session
	g.at_sea = true
	g.fit_item = item
	g._tab = "ship"
	g.heading = str(Js.nz(o.session.profile().get("ship_name"), "Your ship"))
	g.out_word = "Back"
	g.closed.connect(func() -> void: o._hud.refresh())
	o._hold(g, o._room_layer)


## THE CHANGE OF BOAT (North): over the seam, the ship. Never with a line in
## the water: it waits until she has reeled in.
static func ship_side(o: Sea) -> void:
	# Practising off the home island: the ship is out, in fishing water.
	if o.practising:
		return
	if o._sided and not (o._hud.phase == "idle" or o._hud.phase == "result"):
		return
	var want: bool = North.ship_water(o._boat.position, o._boat.on_ship)
	if want == o._boat.on_ship:
		o._sided = true
		return
	var sa: Dictionary = North.ship_art(o.session.profile().get("ship_tier"), o.session.profile().get("equipped_ship_skin"))
	var art: String = sa["art"]
	# The first time (opening the sea already north) is no crossing.
	var crossing: bool = o._sided
	o._sided = true
	o._boat.set_ship(want, Skipper.tex(art), crossing)
	o._hud.set_side(want, crossing)
	if not crossing:
		return
	# The water gives under her: rings running out, one after another.
	for k: int in 3:
		o.get_tree().create_timer(0.12 * k).timeout.connect(func() -> void:
			if is_instance_valid(o._boat):
				o._field.ring(o._boat.position, 120.0 + 70.0 * k, 1.6 + 0.3 * k, 0.6 - 0.15 * k))
	o._seam_lights.flare(o._boat.position)
	Rumble.buzz([0, 30, 30, 50])
	if want:
		Sound.horn()
	else:
		Sound.bell()
	# WHY, THE FIRST TIME EACH WAY (Kong, 2026-12-30: "so people aren't super
	# confused"; the words are Kong's).
	var why: String = ""
	var once: String = "crossed_seam" if want else "crossed_back"
	if o.session.profile().get(once) != true:
		o.session.store.update_profile(o.session.uid, { once: true })
		why = "The northern seas need a bigger boat and a crew." if want else "The southern seas need your fishing boat."
	if want:
		o._hud.side_banner("The Anchorage", "Aboard your %s" % str((sa["def"] as Dictionary).get("name", "ship")), why)
	else:
		o._hud.side_banner("The Fishing Grounds", "Back on your boat", why)


## SUNRISE AT THE CREW HALL (Kong, 2026-10-02): a fresh board of hopefuls comes
## in each sea day; say so when it does, and on coming back to one not yet
## looked at (the board is stamped when the hall is opened).
static func crew_morning(o: Sea, now: float) -> void:
	if Crew.port().is_empty():
		return
	var key: String = Crew.board_key(now)
	if key == o._crew_key:
		return
	var first: bool = o._crew_key == ""
	o._crew_key = key
	if str(o.session.profile().get("last_free_recruit_date", "")) == key:
		return
	if first and o.session.profile().get("last_free_recruit_date") == null and Crew.live(o.session.store).is_empty():
		# A captain who has never been to the hall hears of it once they have.
		return
	o._hud.news("sea", "New hopefuls at the Crew Hall",
		"A fresh board of hands is looking for a ship, up north.",
		Skipper.tex("crew/hall_%d.png" % Crew.clamp_hall(o.session.profile().get("crew_hall_tier"))))


## HOME, SAID ONCE (Kong, 2026-12-29: "nudge players towards the homestead"):
## the first time they carry something their house could use.
static func home_calls(o: Sea) -> void:
	if o._home_told or not HomeWorks.beckons(o.session.store, o.session.uid):
		return
	o._home_told = true
	o._hud.news("sea", "You've got something to build with",
		"Your island could use a real house. Drop off fish, timber and iron there. The compass marks it in gold.",
		Skipper.tex("sea/home-raise-2-2.png"))


## THE RACK'S OWN SALES (core/rack.gd): once each sunrise, whatever the Market
## now pays the captain's price for.
static func rack_morning(o: Sea) -> void:
	if o.has_meta("racking") or not Rack.due(o.session.store):
		return
	o.set_meta("racking", true)
	var r: Variant = await o.session.act("rackMorning", [])
	if not is_instance_valid(o):
		return
	o.remove_meta("racking")
	if not (r is Dictionary) or Js.num(r.get("fishSold")) <= 0.0:
		return
	o.session.persist()
	o._hud.refresh()
	var first: Dictionary = r["what"][0]
	var fish: String = str((o.session.store.species(float(first["id"])) as Dictionary)["name"])
	o._hud.news("sea", "The rack sold %s for %s ⟡" % ["%d fish" % int(r["fishSold"]) if (r["what"] as Array).size() > 1 else "your %s" % fish, Js.thousands(float(r["earned"]))],
		"The Market paid your price.", Skipper.fish_thumb(fish))


## The Watchtower: a new sea month has washed more timber up. Said once a month.
static func timber_back(o: Sea) -> void:
	if o.has_meta("timber_back") or not HomeWorks.timber_back(o.session.store, o.session.uid):
		return
	o.set_meta("timber_back", true)
	await o.session.act("timberTold", [])
	if not is_instance_valid(o):
		return
	o.remove_meta("timber_back")
	o.session.persist()
	var n: int = HomeWorks.isles_marked(o.session.store, o.session.uid).size()
	o._hud.news("sea", "Timber's washed up again", "%s on your map." % ("It's marked" if n == 1 else "%d islands are marked" % n), Skipper.tex("goods_timber.png"))


## SAVINGS (core/savings.gd): their time is up. Said once for each deposit.
static func savings_done(o: Sea) -> void:
	if not Savings.done(o.session.store):
		return
	var s: Dictionary = Savings.of(o.session.store)
	if o.get_meta("saved_told", 0.0) == float(s["until"]):
		return
	o.set_meta("saved_told", float(s["until"]))
	o._hud.news("sea", "Your savings are done", "%s ⟡ is waiting for you at home, %s of it interest." % [Js.thousands(float(s["back"])), Js.thousands(float(s["back"]) - float(s["n"]))], Skipper.tex("home_coin.png"))


## THE CASTLE'S STEWARD (core/rounds.gd): the morning's rounds, done and told once.
static func steward(o: Sea) -> void:
	if o.has_meta("steward") or not Rounds.steward_due(o.session.store, o.session.uid):
		return
	o.set_meta("steward", true)
	var r: Variant = await o.session.act("stewardRounds", [])
	if not is_instance_valid(o):
		return
	o.remove_meta("steward")
	if not (r is Dictionary) or not (r as Dictionary).has("ok"):
		return
	o.session.persist()
	if Js.num(r["did"]) > 0.0:
		o._hud.news("sea", "Your steward did the rounds", ". ".join(PackedStringArray(HomeRounds.told(r).map(func(t: Array) -> String: return str(t[1])))) + ".", Skipper.tex("set_lantern.png"))


## THE BUNKHOUSE'S LINE (core/bunks.gd): whoever finished is up, and the next in
## line is in.
static func bunk_line(o: Sea) -> void:
	if o.has_meta("bunking") or not Bunks.settle_due(o.session.store, o.session.uid):
		return
	o.set_meta("bunking", true)
	var r: Variant = await o.session.act("bunkLine", [])
	if not is_instance_valid(o):
		return
	o.remove_meta("bunking")
	if not (r is Dictionary) or Js.list(r.get("went")).is_empty():
		return
	o.session.persist()
	var woke: Array = Js.list(r.get("woke"))
	var said: String = "%s got into a bunk" % r["went"][0] if (r["went"] as Array).size() == 1 else "%d of your crew got into bunks" % (r["went"] as Array).size()
	var line: String = "They were next in line."
	if woke.size() == 1:
		var g: Dictionary = woke[0]
		said = "%s finished training" % g["name"]
		line = "%s XP%s. %s is in the bunk now." % ["+" + Js.thousands(float(g["newXP"]) - float(g["oldXP"])), ", now level %d" % int(g["newLevel"]) if g["newLevel"] > g["oldLevel"] else "", r["went"][0]]
	elif woke.size() > 1:
		said = "%d stints of training finished" % woke.size()
		line = "The next in line got in each time."
	o._hud.news("sea", said, line, Skipper.tex("sea/yard-bunkhouse-3.png"))


## THE STOREHOUSE'S BAIT (core/harbour.gd): topped up on docking, or out here.
static func top_up(o: Sea, at_sea: bool) -> void:
	if o.has_meta("topping") or not Harbour.top_up_due(o.session.store, o.session.uid, at_sea):
		return
	o.set_meta("topping", true)
	var r: Variant = await o.session.act("topUpBait", [at_sea])
	if not is_instance_valid(o):
		return
	o.remove_meta("topping")
	if not (r is Dictionary) or Js.list(r.get("got")).is_empty():
		return
	o.session.persist()
	o._hud.refresh()
	var bits: PackedStringArray = []
	var art: String = ""
	for g: Array in r["got"]:
		for b: Dictionary in Rules.data()["baits"]:
			if b["type"] == g[0]:
				bits.append("%d %s" % [int(g[1]), b["name"]])
				art = b["imageUrl"] if art == "" else art
	o._hud.news("sea", "Bait topped up for %s ⟡" % Js.thousands(float(r["spent"])), ", ".join(bits), Skipper.tex(art.trim_prefix("/")))


static func held_at_gate(o: Sea) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - o._gate_note_t < 6.0:
		return
	o._gate_note_t = now
	o._hud.toast(str(NextStep.gate(o.session.store, o.session.uid).get("line", "")))


## Held on a shut bay's rim, or the level wall: the helm says which, and
## what opens it.
static func held_at_bay(o: Sea, line: String) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - o._bay_note_t < 4.0:
		return
	o._bay_note_t = now
	Rumble.tap(12)
	Sound.knock()
	o._hud.toast(line)


## Out of the Gunwharf: a new hull or paint shows on the water at once.
static func reship(o: Sea) -> void:
	o._hud.refresh()
	if not o._boat.on_ship:
		return
	var sa: Dictionary = North.ship_art(o.session.profile().get("ship_tier"), o.session.profile().get("equipped_ship_skin"))
	o._boat.set_ship(true, Skipper.tex(sa["art"]))


## The Sea Gate opens with a captain seated to fight (an empty ship does not
## go out: every fight past it is fought by the crew in the seats).
static func open_sea_gate(o: Sea) -> void:
	North.gate_open = NextStep.gate(o.session.store, o.session.uid).is_empty()
