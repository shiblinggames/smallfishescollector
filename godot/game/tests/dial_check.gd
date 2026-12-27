extends SceneTree
## THE DIAL'S TRICKS, checked by the frame (game/dial_tricks.gd):
##   godot --headless --path godot/game -s tests/dial_check.gd

const DT: float = 1.0 / 60.0
var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: ", what)


func off(a: float, b: float) -> float:
	return absf(wrapf(a - b, -180.0, 180.0))


func fresh(tricks: String, fish: float = 3.0, sweep: float = 300.0) -> Dial:
	var d: Dial = Dial.new()
	d.size = Vector2(320, 320)
	root.add_child(d)
	d.set_process(false)
	d.mechanic = tricks
	d.begin(Dial.build_zones(fish, 0.0, 1.0, 1.0, 0.0, 1.0), sweep)
	return d


func _init() -> void:
	await process_frame
	seed(7)
	# Plain: the ring never moves and the needle goes one way at its speed.
	var p: Dial = fresh("")
	var r0: float = p.zone_rot
	var a0: float = p.angle
	for i: int in 60:
		p._process(DT)
	check(p.zone_rot == r0 and off(p.angle, a0 + 300.0) < 0.1, "plain: a still ring, an even needle")

	var rk: Dial = fresh("rock")
	var base: float = rk.zone_rot
	var far: float = 0.0
	for i: int in 600:
		rk._process(DT)
		far = maxf(far, off(rk.zone_rot, base))
	check(far > 27.0 and far <= 28.01, "rock: 28 degrees either way (%.1f)" % far)

	var tn: Dial = fresh("turn")
	base = tn.zone_rot
	for i: int in 60:
		tn._process(DT)
	check(off(tn.zone_rot, base + 38.0) < 0.1, "turn: 38 degrees a second")
	var dr: Dial = fresh("drift")
	base = dr.zone_rot
	for i: int in 60:
		dr._process(DT)
	check(off(dr.zone_rot, base + 80.0) < 0.1, "drift is as it was")

	# Reversal: it turns, never with the catch zone under it or just ahead.
	var turns: int = 0
	var rv: Dial = fresh("reverse")
	for i: int in 7200:
		var before: float = rv.tricks._to
		var ahead: bool = rv.tricks._clear_to_turn()
		var at: float = rv.angle
		rv._process(DT)
		check(off(rv.angle, at) <= 300.0 * DT + 0.01, "reverse: the needle never jumps")
		if rv.tricks._to != before:
			turns += 1
			check(ahead or not rv.zone_at(rv.angle) in ["catch", "perfect"], "reverse: never in the catch zone")
	check(turns > 25 and turns < 100, "reverse: turned %d times in two minutes" % turns)

	# Ink: seen clear first, then on and off; the dark closes and stays.
	var ik: Dial = fresh("ink")
	var splats: int = 0
	var first: float = -1.0
	var wet: bool = false
	for i: int in 1200:
		ik._process(DT)
		var now: bool = ik.tricks.ink_t >= 0.0
		if now and not wet:
			splats += 1
			if first < 0.0:
				first = i * DT
		wet = now
	check(first >= 0.55 and splats >= 4, "ink: a clear look first (%.2fs), then %d splats" % [first, splats])
	var ln: Dial = fresh("lantern")
	for i: int in 30:
		ln._process(DT)
	check(ln.tricks.dark == 0.0, "lantern: a clear look first")
	for i: int in 90:
		ln._process(DT)
	check(ln.tricks.dark == 1.0 and ln.tricks._lamp.visible, "lantern: then dark")

	# A strike stops the needle dead, scores what it is on, and shows it.
	for t: String in ["rock", "turn", "ink", "lantern", "reverse", "ink+turn+reverse", "lantern+rock"]:
		var s: Dial = fresh(t)
		for i: int in 150:
			s._process(DT)
		var at: float = s.angle
		var ring: float = s.zone_rot
		var want: String = s.zone_at(at)
		var got: Array = []
		s.struck.connect(func(r: String, a: float) -> void: got.append_array([r, a]))
		s.strike()
		for i: int in 30:
			s._process(DT)
		check(got == [want, at] and s.angle == at and s.zone_rot == ring, "%s: a strike holds needle and ring" % t)
		check(not s.tricks._ink.visible and not s.tricks._lamp.visible, "%s: the glass clears on a strike" % t)
		s.respin()
		check(s.tricks.dark == 0.0 and s.tricks.ink_t < 0.0, "%s: a new spin starts clean" % t)
		# Every fish can still be caught (and by the Auto Catcher): the needle
		# comes over the catch zone, and the perfect, again and again. (613: at an
		# even 600 the frames fall on the same 36 places every lap.)
		for fish: float in [1.0, 3.0, 5.0]:
			var f: Dial = fresh(t, fish, [0.0, 150.0, 0.0, 330.0, 0.0, 613.0][int(fish)])
			var gap: float = 0.0
			var worst: float = 0.0
			var gold: int = 0
			for i: int in 3600:
				f._process(DT)
				var z: String = f.zone_at(f.angle)
				gap = 0.0 if z in ["catch", "perfect"] else gap + DT
				worst = maxf(worst, gap)
				gold += int(z == "perfect")
			check(worst < 8.0 and gold > 5, "%s, fish %d: catchable (longest wait %.1fs, %d gold frames a minute)" % [t, int(fish), worst, gold])
			f.free()
		s.free()
	# The waters, the weather and the older tricks' looks: they only dress it.
	for w: String in DialTricks.WATERS:
		var g: Dial = fresh("shrink+randomize", 3.0, 0.0)
		g.water = w
		g.tricks.rain = 1.0
		g.tricks.fog = 1.0
		g.rebuild = func(b: float) -> Array: return Dial.build_zones(3.0, 0.0, 1.0, 1.0, -b, 1.0)
		var most: int = 0
		for i: int in 900:
			g._process(DT)
			most = maxi(most, g.tricks._cracks.size())
		check(g.tricks._glass.visible and g.tricks._sky.visible and g.tricks._frost.visible, "%s: water, weather and frost show" % w)
		check(most >= 1 and most <= 3, "%s: a jump cracks the glass, three at most (%d)" % [w, most])
		g._dark = 1.0
		for i: int in 30:
			g._process(DT)
		check(g.tricks._lamp.visible, "%s: a blackout falls" % w)
		g.strike()
		for i: int in 20:
			g._process(DT)
		check(not g.tricks._lamp.visible, "%s: and lifts on a strike" % w)
		g.free()
	# Which fish has which: real fish, real tricks, one each; common ones plain.
	var species: Array = JsJson.parse(FileAccess.get_file_as_string("res://content/fish_species.json"))
	var named: Dictionary = {}
	for f: Dictionary in species:
		named[f["name"]] = f
	var seen: Dictionary = {}
	for t: String in Rules.data()["fishTricks"]:
		check(DialTricks.SAYS.has(t), "%s: the Log can say it" % t)
		for n: String in Rules.data()["fishTricks"][t]:
			check(named.has(n) and not seen.has(n), "%s: a real fish, listed once" % n)
			seen[n] = true
			check(Js.num(named[n]["bite_rarity"]) > 1.0, "%s: a common fish stays plain" % n)
			check(DialTricks.of(n) == t, "%s has its trick" % n)
	check(DialTricks.of("Bluegill") == "", "a Bluegill is plain")
	# An ordinary fish's jumps are rarer, and never from under the needle.
	var ez: Dial = fresh("randomize", 4.0)
	ez.easy = true
	var jumps: int = 0
	for i: int in 3600:
		var was: float = ez.zone_rot
		ez._process(DT)
		if ez.zone_rot != was:
			jumps += 1
	check(jumps >= 12 and jumps <= 50, "easy jumps: %d a minute" % jumps)
	ez.free()
	print("  dial check: %s" % ("ok" if bad == 0 else "FAILED %d" % bad))
	for d: Dial in [p, rk, tn, dr, rv, ik, ln]:
		d.free()
	quit(1 if bad > 0 else 0)
