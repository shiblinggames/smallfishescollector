extends SceneTree
## THE BIG ANIMALS (core/sightings.gd, game/sea_beasts.gd): everyone sees the
## same ones, each in its own water and hour and off the land; how often a
## captain meets one; and, in the real sea, every kind comes, is seen, goes in
## the book once, and leaves nothing behind.
##   godot --headless --path godot/game -s tests/beast_check.gd

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://beast_captains"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	var base: float = SeaClock.CYCLE_MS * 40000.0
	# Rolled the same for everyone, and only where and when it should be.
	var kinds: Dictionary = {}
	for i: int in 7000:
		var now: float = base + i * 61000.0
		var from: Vector2 = Vector2.from_angle(0.3 + 2.5 * fposmod(i * 0.37, 1.0)) * (3000.0 + 20000.0 * fposmod(i * 0.61, 1.0))
		for e: Dictionary in Sightings.near(from, now):
			var d: Dictionary = Sightings.def(e["id"])
			kinds[e["id"]] = int(kinds.get(e["id"], 0)) + 1
			var p: Vector2 = Sightings.pos(e, (now - float(e["t0"])) / 1000.0)
			check(str(Chart.water_at(p).get("id", "")) in d["waters"], "%s in its own water" % e["id"])
			check(not Chart.off_shore(p)["hit"], "%s off the land" % e["id"])
	check(kinds.size() == Sightings.LIST.size(), "every kind turns up (%s)" % [kinds])
	print("  turned up: %s" % [kinds])
	var one: Array = Sightings.near(Vector2(0, 9000), base)
	Sightings._rolled.clear()
	check(str(one) == str(Sightings.near(Vector2(0, 9000), base)), "rolled again, the same ones")
	# How often: a captain sailing about, and one at anchor.
	for mode: String in ["sailing", "at anchor"]:
		var met: Dictionary = {}
		var mins: float = 0.0
		var views: Dictionary = {}
		var some: int = 0
		var two: int = 0
		var looks: int = 0
		for trip: int in 50:
			var r: float = [2900.0, 6000.0, 9800.0, 14500.0, 21000.0][trip % 5]
			for s: int in range(0, 2400, 12):
				var a: float = 0.5 + fposmod(trip * 0.21, 1.9) + (0.28 * sin(s * 300.0 / r / 0.7) if mode == "sailing" else 0.0)
				var boat: Vector2 = Vector2.from_angle(a) * r
				var t: float = base + trip * 7.7e6 + s * 1000.0
				var up: int = 0
				for e: Dictionary in Sightings.near(boat, t, 3600.0):
					var p: Vector2 = Sightings.pos(e, (t - float(e["t0"])) / 1000.0)
					if p.distance_to(boat) < SeaBeasts.NEAR:
						met["%d %s" % [trip, e["key"]]] = true
					# On the screen, at the sea's own zoom on a 1920 by 1080 one.
					var off: Vector2 = (p - boat).abs()
					if off.x < 960.0 / Sea.ZOOM_DEFAULT and off.y < 540.0 / Sea.ZOOM_DEFAULT / Chart.GROUND:
						up += 1
						views["%d %s" % [trip, e["key"]]] = true
				looks += 1
				some += 1 if up > 0 else 0
				two += 1 if up > 1 else 0
			mins += 40.0
		var per: float = mins / maxf(1.0, met.size())
		print("  %s: one near every %.1f minutes; one on screen every %.1f, %d%% of the time, two at once %d%%" % [mode, per, mins / maxf(1.0, views.size()), roundi(100.0 * some / looks), roundi(100.0 * two / looks)])
		check(some < looks * 0.08 and two < looks * 0.01, "%s: rare" % mode)
		check(per > 20.0 and per < 90.0, "%s: rare, but they do come" % mode)
	# In the sea.
	var start: float = Clock.now_ms()
	var ahead: Array = [0.0]
	Clock.install(func() -> float: return base + SeaClock.CYCLE_MS * float(ahead[1] if ahead.size() > 1 else 0.05) + float(ahead[0]))
	var under: Node = sea._field.under_world
	var hud: FishingHud = sea._hud
	for i: int in 20:
		await process_frame
	Sightings._rolled.clear()
	var quiet: int = under.get_child_count() - sea._beasts._live.size()
	var spots: Dictionary = { "shallows": 3200.0, "open_waters": 6000.0, "deep": 9800.0, "abyss": 14500.0, "ancient_deep": 21000.0 }
	for d: Dictionary in Sightings.LIST:
		if ahead.size() < 2:
			ahead.append(0.05)
		ahead[1] = 0.5 if d["time"] == "night" else 0.05
		sea._boat.position = Vector2.from_angle(1.15) * float(spots[d["waters"][0]])
		var e: Dictionary = { "key": "t_" + str(d["id"]), "id": d["id"], "t0": Clock.now_ms(), "dur": 40.0, "at": Vector2.ZERO, "dir": 0.3, "ph": 0.0, "n": int(d["n"][1]), "seed": 3 }
		e["at"] = sea._boat.position + Vector2(0, 160) - Sightings.pos(e, 14.0)
		Sightings.forced = [e]
		var peak: float = 0.0
		for f: int in 450:
			ahead[0] = float(ahead[0]) + 100.0
			sea._beasts.step(0.1, Clock.now_ms(), Vector2(900, 800), sea._boat.position, Color.DARK_CYAN, Color.WHITE)
			if sea._beasts._live.has(e["key"]):
				peak = maxf(peak, sea._beasts._live[e["key"]].k)
			if f % 10 == 0:
				await process_frame
		check(peak > 0.95, "%s comes up into sight (%.2f)" % [d["id"], peak])
		check(not sea._beasts._live.has(e["key"]), "%s goes" % d["id"])
		check(Js.num(Js.obj(Js.obj(sea.session.profile().get("sightings")).get(d["id"])).get("n")) >= 1.0, "%s is in the book" % d["id"])
	Sightings.forced = []
	check(Js.obj(sea.session.profile().get("sightings")).size() == Sightings.LIST.size(), "the book is full")
	var r2: Dictionary = await sea.session.act("seeSighting", ["blue"])
	check(r2["ok"] and not r2["first"], "seen again: not a first")
	check((await sea.session.act("seeSighting", ["kraken"])).has("error"), "nothing that is not in the sea")
	# Dolphins come to a hull under way, and stay with it.
	var de: Dictionary = { "key": "ride", "id": "dolphins", "t0": Clock.now_ms() - 6000.0, "dur": 80.0, "at": Vector2.ZERO, "dir": 2.2, "ph": 0.0, "n": 5, "seed": 3 }
	sea._boat.position = Vector2(0, 6000)
	de["at"] = sea._boat.position + Vector2(300, 200) - Sightings.pos(de, 6.0)
	Sightings.forced = [de]
	for f: int in 200:
		ahead[0] = float(ahead[0]) + 50.0
		sea._boat.velocity = Vector2(300, 0)
		sea._boat.position += Vector2(15, 0)
		sea._beasts.step(0.05, Clock.now_ms(), Vector2(900, 800), sea._boat.position, Color.DARK_CYAN, Color.WHITE)
	var h: Variant = sea._beasts._live.get("ride")
	if h != null:
		print("  ride: join %.2f, off by %s, hit %s" % [h._join, h.at - sea._boat.position, Chart.off_shore(sea._boat.position + Vector2(165, 0))["hit"]])
	check(h != null and h._join > 0.95 and (h.at as Vector2).distance_to(sea._boat.position + Vector2(165, 0)) < 60.0, "dolphins ride the bow")
	Sightings.forced = []
	ahead[0] = float(ahead[0]) + 1e7
	sea._beasts.step(0.1, Clock.now_ms(), Vector2(900, 800), Vector2(0, -9000), Color.DARK_CYAN, Color.WHITE)
	await create_timer(0.3).timeout
	check(under.get_child_count() <= quiet + sea._beasts._live.size(), "no shadow is left behind (%d, was %d)" % [under.get_child_count(), quiet])
	print("  beast check: %s" % ("ok" if bad == 0 else "FAILED %d" % bad))
	# The scripted clock is this file's own: left in place, the quit crashes.
	Clock.install(Callable())
	quit(1 if bad > 0 else 0)
