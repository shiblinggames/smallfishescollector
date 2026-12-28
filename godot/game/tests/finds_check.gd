extends SceneTree
## THINGS TO FIND (core/finds.gd): the same ones for everyone, in their own
## water and hour, off the land; every story read through in order, once each,
## nothing paid; how often a captain meets one; and in the real sea one can be
## pulled up to, opened and closed, and the Log keeps it.
##   godot --headless --path godot/game -s tests/finds_check.gd

const SeaHunts = preload("res://game/sea_hunts.gd")

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	Captains.dir_override = "user://finds_captains"
	for f: String in DirAccess.get_files_at(Captains.dir_override) if DirAccess.dir_exists_absolute(Captains.dir_override) else PackedStringArray():
		DirAccess.remove_absolute("%s/%s" % [Captains.dir_override, f])
	Main.straight_to_sea = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var sea: Sea = main.get_child(main.get_child_count() - 1)
	var base: float = SeaClock.CYCLE_MS * 40000.0
	# The words: pictures there, no stray punctuation, a home for every part.
	for d: Dictionary in Finds.list():
		check(Skipper.tex(d["art"]) != null, "%s has its picture" % d["id"])
		check(SeaFinds.FindNode.LOOK.has(d["id"]), "%s knows how it floats" % d["id"])
		for p: Dictionary in d["parts"]:
			check(not ("—" in p["body"] or "–" in p["body"]), "%s: no dashes" % p["title"])
			for w: String in p.get("waters", []):
				check(w in d["waters"], "%s: in a water its kind is found in" % p["title"])
		for w: String in d["waters"]:
			check((d["parts"] as Array).any(func(p: Dictionary) -> bool: return not p.has("waters") or w in p["waters"]), "%s has something to say in %s" % [d["id"], w])
	# Where and when.
	var kinds: Dictionary = {}
	for i: int in 2000:
		var now: float = base + i * 311000.0
		var from: Vector2 = Vector2.from_angle(0.3 + 2.5 * fposmod(i * 0.37, 1.0)) * (3000.0 + 20000.0 * fposmod(i * 0.61, 1.0))
		for e: Dictionary in Finds.near(from, now):
			var d: Dictionary = Finds.def(e["id"])
			kinds[e["id"]] = true
			check(str(Chart.water_at(e["at"]).get("id", "")) in d["waters"], "%s in its own water" % e["id"])
			check(not Chart.off_shore(e["at"])["hit"], "%s off the land" % e["id"])
			check(Finds.from_key(e["key"], now) == e, "its key finds it")
			check(Finds.from_key(e["key"], now + 3.0e6).is_empty(), "and not once it is long gone")
	check(kinds.size() == Finds.list().size(), "every kind turns up (%s)" % [kinds.keys()])
	for junk: String in ["", "a,b,c", "1,2", "999999,1,1", "0,0,0"]:
		check(Finds.from_key(junk, base).is_empty(), "a made-up key finds nothing: %s" % junk)
	var seen: String = str(Finds.near(Vector2(0, 9000), base))
	Finds._rolled.clear()
	check(seen == str(Finds.near(Vector2(0, 9000), base)), "rolled again, the same ones")
	# How often one comes into view.
	for mode: String in ["sailing", "at anchor"]:
		var met: Dictionary = {}
		var two: int = 0
		var some: int = 0
		var looks: int = 0
		for trip: int in 60:
			var r: float = [2900.0, 6000.0, 9800.0, 14500.0, 20000.0][trip % 5]
			for s: int in range(0, 2400, 12):
				var a: float = 0.5 + fposmod(trip * 0.14, 2.0) + (0.28 * sin(s * 300.0 / r / 0.7) if mode == "sailing" else 0.0)
				var at: Vector2 = Vector2.from_angle(a) * r
				var up: int = 0
				for e: Dictionary in Finds.near(at, base + trip * 7.7e6 + s * 1000.0):
					# On the screen, at the sea's own zoom on a 1920 by 1080 one.
					var off: Vector2 = ((e["at"] as Vector2) - at).abs()
					if off.x < 960.0 / Sea.ZOOM_DEFAULT and off.y < 540.0 / Sea.ZOOM_DEFAULT / Chart.GROUND:
						met["%d %s" % [trip, e["key"]]] = true
						up += 1
				looks += 1
				some += 1 if up > 0 else 0
				two += 1 if up > 1 else 0
		var per: float = 2400.0 / maxf(1.0, met.size())
		print("  %s: one in view every %.1f minutes; one on screen %d%% of the time, two at once %d%%" % [mode, per, roundi(100.0 * some / looks), roundi(100.0 * two / looks)])
		check(two < looks * 0.01 and some < looks * 0.14, "rare, and never two at once")
		if mode == "sailing":
			check(per > 20.0 and per < 110.0, "rare, but they do come")
	# Every story, read through; nothing paid.
	Clock.install(func() -> float: return base)
	var before: Dictionary = sea.session.profile().duplicate(true)
	for d: Dictionary in Finds.list():
		var want: int = (d["parts"] as Array).size()
		var last: int = -1
		for i: int in want + 3:
			var parts_in: Array = (d["parts"] as Array)[mini(i, want - 1)].get("waters", d["waters"])
			Finds.forced = [{ "key": "f%d" % i, "id": d["id"], "at": Vector2(0, 6000), "t0": base, "dur": 600.0, "seed": 3, "water": parts_in[-1] }]
			var r: Dictionary = await sea.session.act("openFind", ["f%d" % i])
			var again: Dictionary = await sea.session.act("openFind", ["f%d" % i])
			check(r.get("ok", false) and again["part"] == r["part"] and not again["first"], "%s: opened twice, the same page" % d["id"])
			if i < want:
				check(r["first"], "%s: something new (%d)" % [d["id"], i])
				if d["id"] != "wreck":
					check(int(r["part"]) == last + 1, "%s: in order" % d["id"])
				last = int(r["part"])
			else:
				check(not r["first"], "%s: read out, an old page again" % d["id"])
	Finds.forced = []
	check(Finds.count(sea.session.profile()) == Finds.parts_total(), "all %d kept" % Finds.parts_total())
	var after: Dictionary = sea.session.profile()
	for k: String in after:
		check(k in ["finds", "updated_at"] or str(after[k]) == str(before.get(k)), "nothing else changed: %s" % k)
	check((await sea.session.act("openFind", ["nope"])).has("error"), "nothing there, nothing read")
	# In the sea: reached, opened, closed, gone.
	sea.session.profile().erase("finds")
	for f: int in 10:
		await process_frame
	sea._boat.position = Vector2.from_angle(1.15) * 6000.0
	Finds.forced = [{ "key": "real", "id": "raft", "at": sea._boat.position + Vector2(90, 90), "t0": base - 60000.0, "dur": 600.0, "seed": 3, "water": "open_waters" }]
	sea._story_t = 99.0
	for f: int in 5:
		await process_frame
	check(sea._stories.has("real"), "it is on the water")
	var reach: Variant = SeaHunts.story_in_reach(sea, sea._boat.position)
	check(reach != null and reach[0] == "Hail the raft", "and can be hailed (%s)" % [reach])
	var had: int = sea._room_layer.get_child_count()
	await sea._story("real")
	await process_frame
	check(sea._room_layer.get_child_count() == had + 1, "its panel opens")
	check(SeaHunts.story_in_reach(sea, sea._boat.position)[0] == "Talk to Rafferty", "met now, it has a name")
	(sea._room_layer.get_child(had) as Node).queue_free()
	Finds.forced = []
	sea._story_t = 99.0
	for f: int in 5:
		await process_frame
	check(not sea._stories.has("real") and sea._room_layer.get_child_count() == had, "and nothing is left behind")
	print("  finds check: %s" % ("ok" if bad == 0 else "FAILED %d" % bad))
	# The scripted clock is this file's own: left in place, the quit crashes.
	Clock.install(Callable())
	quit(1 if bad > 0 else 0)
