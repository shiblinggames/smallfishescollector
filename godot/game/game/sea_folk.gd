extends RefCounted
## Part of Sea (game/sea.gd): THE PEOPLE ON THE WATER. The regulars and Yoon,
## the strangers round the boat, the buyers' and traders' panels, Finn, and
## the crew in a Charter (their ships, their looks, their votes, and what
## this captain is doing, for them). The state (who stands where, who was
## dealt with) stays on the Sea.
## Split out of game/sea.gd on 2026-10-10 for size.


# ── The crew ───────────────────────────────────────────────────────────────────

const Cards = preload("res://game/charter_cards.gd")
const DEN_CALLOUT: GDScript = preload("res://game/den_callout.gd")

## The Den's games as a status says them.
const DEN_WORDS: Dictionary = { "roulette": "roulette", "blackjack": "blackjack", "slots": "slots" }


## CREWMATE STATUS (Kong, 2026-10-06): in a raid (which fight), diving (how
## deep), ashore, fishing (which water), away (nothing pressed for three
## minutes), or where she is sailing.
static func status_text(o: Sea) -> String:
	var at: Vector2 = o._boat.position
	for c: Node in o._hud_layer.get_children():
		if c is BattleStage and not (c as BattleStage).is_queued_for_deletion():
			var bs: BattleStage = c
			if bs.gauntlet != "":
				var dep: int = int(Js.num(bs.b.get("depth")))
				return "diving  ·  depth %d" % dep if dep > 0 else "diving"
			var raid: Dictionary = Battle.raid_def(bs.raid_id)
			if raid.is_empty() or bs.b.is_empty():
				return "in a fight"
			return "in a raid  ·  fight %d of %d" % [int(Js.num(bs.b.get("fight"))) + 1, int(Battle.fight_at(raid, 0)["of"])]
	# THE DEN AND THE WATER TOGETHER (Kong, 2026-10-11): a captain at the Den
	# reads "at the Den  ·  roulette" (the walkthrough: they just read
	# "ashore"), so the crew know where to find them. Before "away": play at
	# the tables is not input the sea sees.
	for rc: Node in o._room_layer.get_children():
		if rc is DenRoom and not rc.is_queued_for_deletion():
			return "at the Den  ·  %s" % DEN_WORDS.get((rc as DenRoom).game, "the tables")
	if o._input_ms > 0 and Time.get_ticks_msec() - o._input_ms > 180000:
		return "away"
	var port: Dictionary = Chart.berth_at(at)
	if o._room_layer.get_child_count() > 0:
		return "ashore at %s" % port["name"] if not port.is_empty() else "ashore"
	if o._hud.phase != "idle":
		var w: Dictionary = Chart.water_at(at)
		return "fishing  ·  %s" % w["name"] if not w.is_empty() else "fishing"
	if not port.is_empty():
		return "in port at %s" % port["name"]
	if North.is_north(at):
		if North.in_anchorage(at):
			return "in the anchorage"
		var ch: Dictionary = ChapterLook.at(at)
		if not ch.is_empty() and float(ch["k"]) > 0.5:
			return "sailing  ·  %s" % Charting.bay_name(str(ch["bay"]))
		return "sailing north"
	var w2: Dictionary = Chart.water_at(at)
	# Still on the water is "at rest", not "sailing".
	var how: String = "at rest" if o._boat.velocity.length() < 8.0 else "sailing"
	return "%s  ·  %s" % [how, w2["name"]] if not w2.is_empty() else how


## A Charter's crew line, wired to the sea: their ships and looks, one
## leaving, the votes, their pings and the waters they fish.
static func join_crew(o: Sea) -> void:
	o.net.mate_boat.connect(o._on_mate_boat)
	o.net.mate_look.connect(o._on_mate_look)
	# A node of the Sea's own carries the crew's comings and goings: a method
	# on it, not a lambda holding the Sea, so the connection goes with the Sea
	# (a freed Sea's lambda stayed on CrewNet, and the next leave errored).
	var link: CrewLink = CrewLink.new()
	link.name = "CrewLink"
	link.sea = o
	o.add_child(link)
	o.net.mate_gone.connect(link.on_gone)
	o._send_look()
	o.net.proposed.connect(o._on_proposed)
	o._pings = CrewPings.new()
	o._pings.sea = o
	o._hud_layer.add_child(o._pings)
	# Under the HUD and its sheets (they drew across an open sheet).
	o._hud_layer.move_child(o._pings, o._hud.get_index())
	var cw: CrewWatersView = CrewWatersView.new()
	cw.sea = o
	cw.fishing = o.net.fishing
	cw.my_key = o.net.key
	o._hud_layer.add_child(cw)
	o._hunt = CrewHuntView.new()
	o._hunt.sea = o
	o._hunt.hunt = o.net.hunt
	o._hunt.my_key = o.net.key
	o._hud_layer.add_child(o._hunt)
	o._landlord = GreatShadow.put(o, CrewHunt.def())
	# A crewmate sitting down at a shared Den table, called out with a Join
	# (THE DEN AND THE WATER TOGETHER, game/den_callout.gd).
	var dc: Control = DEN_CALLOUT.new()
	dc.set("sea", o)
	o._hud_layer.add_child(dc)


static func mate(o: Sea, k: String) -> Shipmate:
	if not o._mates.has(k):
		var m: Shipmate = Shipmate.new()
		o._world.add_child(m)
		o._mates[k] = m
	return o._mates[k]


static func on_mate_look(o: Sea, k: String, mate_name: String, look: Dictionary) -> void:
	if k == o.net.key:
		return
	var m: Shipmate = mate(o, k)
	var fresh: bool = m.mate_name == ""
	m.set_mate_name(mate_name)
	m.set_look(look)
	if fresh:
		# One who left or dropped and came back is back aboard, not new.
		var link: CrewLink = o.get_node_or_null("CrewLink") as CrewLink
		if link != null and link.left.has(k):
			link.left.erase(k)
			o._hud.news("crew", "%s is back aboard" % mate_name, "", face_of(o, look))
			var bs: BattleStage = link.stage()
			if bs != null and (bs.b.get("seats", []) as Array).any(func(s: Dictionary) -> bool: return s.get("key") == k):
				bs._log_line("%s is back in the line." % mate_name)
		else:
			o._hud.news("crew", "%s is on the water" % mate_name, "", face_of(o, look))


## A crewmate's own face, for the news of them (each look made once).
static var _faces: Dictionary = {}


static func face_of(o: Sea, look: Dictionary) -> Texture2D:
	var key: String = "%s|%s|%s" % [o.get_instance_id(), look.get("color"), look.get("hat")]
	if not _faces.has(key):
		_faces[key] = Avatar.texture_of({ "characterColor": look.get("color", "default"), "hat": look.get("hat") }, o._hud)
	return _faces[key]


## THE CREW'S COMINGS AND GOINGS on this Sea (a child of it, so its
## connections to CrewNet end with it): a crewmate leaving or dropping, and
## a fight under way when this captain rejoins.
class CrewLink:
	extends Node

	var sea: Sea
	## Keys that left or dropped while this Sea was up (their return is a
	## "back aboard").
	var left: Dictionary = {}
	## The fight open on this Sea, if any.
	func stage() -> BattleStage:
		for c: Node in sea._hud_layer.get_children():
			if c is BattleStage and not (c as BattleStage).is_queued_for_deletion():
				return c
		return null

	func on_gone(k: String, how: String) -> void:
		if not sea._mates.has(k):
			return
		var gone: Shipmate = sea._mates[k]
		var who: String = gone.mate_name
		left[k] = true
		var line: String = "%s left the Charter" % who if how == "left" else "Lost touch with %s's game" % who
		sea._hud.news("crew", line, "", (load("res://game/sea_folk.gd") as GDScript).call("face_of", sea, gone._look))
		var bs: BattleStage = stage()
		if bs != null and (bs.b.get("seats", []) as Array).any(func(s: Dictionary) -> bool: return s.get("key") == k):
			bs._log_line("%s. The line sails on." % line)
		gone.leave()
		sea._mates.erase(k)

	# (A captain back mid-fight is taken into the line by the raid and dive
	# musters, RaidMuster._back_in and GauntletMuster's: one place, not two.)

	## THE LINE GOING QUIET (Kong, 2026-10-11): on a crewmate's sea, when
	## nothing has come from the founder's game for QUIET seconds, "Lost touch
	## with Anna's game..." on the water, so the seconds before the line is
	## given up are not silent; it fades if the line comes back. Not in the
	## first seconds of a sea (the founder's own sea may still be opening).
	const QUIET: float = 2.5
	const SETTLING: float = 6.0
	var _age: float = 0.0
	var _quiet: Label = null
	var _quiet_t: float = 0.0

	## SOMEBODY ASKS TO JOIN (the founder's sea; CrewNet.knocks): a card, once
	## they are at nothing else (a fight, a fish on, an open menu). Until then a
	## line says who waits. It goes by itself if they stop asking.
	var _ask: Cards.Asking = null
	var _ask_id: int = 0
	var _told: Dictionary = {}

	func _knocks() -> void:
		if _ask != null:
			if not is_instance_valid(_ask) or Motion.closing(_ask):
				_ask = null
			elif not sea.net.knocks.has(_ask_id):
				_ask.away()
			return
		for id: Variant in sea.net.knocks:
			var who: String = str(sea.net.knocks[id]["name"])
			var main: Main = sea.get_parent() as Main
			if sea.stage != null or stage() != null or sea._hud.busy() or not sea._hud.phase in ["idle", "result"] or (main != null and main.menu_open()):
				if not _told.has(id):
					_told[id] = true
					sea._hud.toast("%s asks to join. They will wait until you are free." % who)
				return
			_ask_id = int(id)
			_ask = Cards.Asking.new()
			_ask.head = "%s asks to join" % who
			_ask.words = "They start as a new captain, share the crew's purse and Crew Hall, and keep their berth for good."
			_ask.note = "Only say yes to somebody you know."
			_ask.yes_word = "Welcome aboard"
			_ask.answered.connect(func(yes: bool) -> void: sea.net.answer_knock(int(id), yes))
			sea._hold(_ask, sea._room_layer)
			Sound.bell()
			return

	func _process(delta: float) -> void:
		_age += delta
		if sea.net.hosting:
			_knocks()
		var net: CrewNet = sea.net
		var silent: bool = false
		if net != null and not net.hosting and net.sunk_info.is_empty() and net.heard_ms > 0 and _age > SETTLING:
			var mp: MultiplayerPeer = net.multiplayer.multiplayer_peer
			silent = mp != null and mp.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and Time.get_ticks_msec() - net.heard_ms > int(QUIET * 1000.0)
		if silent and _quiet == null:
			_quiet = Kit.lift(Kit.text(sea._hud_layer, "Lost touch with %s's game..." % net.founder_name(), "heading", Kit.SEA_INK))
			_quiet.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
			_quiet.offset_left = -360
			_quiet.offset_right = 360
			_quiet.offset_top = 190
			_quiet.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_quiet.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_quiet_t = 0.0
			Motion.note_in(_quiet)
		elif not silent and _quiet != null:
			Motion.note_out(_quiet)
			_quiet = null
		if _quiet != null and _quiet.modulate.a > 0.5:
			# A slow breath while it waits (not a blink).
			_quiet_t += delta
			_quiet.self_modulate.a = 0.7 + 0.3 * cos(_quiet_t * 2.2)


## The crew is asked to agree to something: whoever asks, in their boat on the
## softened sea, Agree or Not now.
static func on_proposed(o: Sea, n: int, by: String, text: String) -> void:
	var p: Cards.Asking = Cards.Asking.new()
	for m: Dictionary in o.net.last_roster:
		if str(m.get("name", "")) == by:
			p.look = Js.obj(m.get("look"))
	p.head = "%s asks the crew" % by
	p.words = text
	p.note = "It goes ahead only if everyone aboard agrees."
	p.answered.connect(func(yes: bool) -> void: o.net.vote(n, yes))
	o._hold(p, o._room_layer)


# ── Finn ───────────────────────────────────────────────────────────────────────

## Finn on the water, with the shallows' fish he talks of, his splashes
## ringing the water (and plipping when she is near).
static func build_finn(o: Sea) -> void:
	o._finn = FinnHull.new()
	for sp: Dictionary in o.session.save["species"]:
		if sp["habitat"] == "shallows":
			o._finn.catch_names.append(sp["name"])
	o._finn.splashed.connect(func(at: Vector2) -> void:
		o._field.ring(at, 90.0, 1.2, 0.7)
		if at.distance_to(o._boat.position) < 900.0:
			Sound.plip())
	o._finn.gone = Finn.gone(o.session.profile())
	o._world.add_child(o._finn)


## FACE TO FACE (Kong, 2026-12-30: "it feels like you're pulling up past him
## instead of in front of him"): she eases in bow to bow with them, on the side
## she came from so she never crosses them, and they stop and turn to her. Then
## the talk opens. Steer and she is let go.
const MEET: Vector2 = Vector2(215.0, 24.0)


static func meet(o: Sea, w: Wanderer, then: Callable) -> void:
	if o._boat.gliding():
		return
	var side: float = 1.0 if o._boat.position.x >= w.position.x else -1.0
	var at: Vector2 = w.position + Vector2(MEET.x * side, MEET.y)
	var off: Dictionary = Chart.off_shore(at, o._boat.clear())
	if off["hit"]:
		at = off["at"]
	if o._met != null and is_instance_valid(o._met):
		o._met.met = null
	o._met = w
	w.met = o._boat
	o._boat.glide_to(at, func() -> void:
		if o.stage != null or o._hud.busy() or not is_instance_valid(w):
			return
		o._boat.face_to(signf(w.position.x - o._boat.position.x))
		then.call())
	o._boat.face_to(-side)


## The talk over (or she steered off): they go back to their beat.
static func meet_tick(o: Sea) -> void:
	if o._met == null or o._boat.gliding() or o._hud.busy():
		return
	if is_instance_valid(o._met):
		o._met.met = null
	o._met = null


static func finn_tick(o: Sea, delta: float) -> void:
	meet_tick(o)
	if o._finn == null:
		return
	# The calm round him: slow rings going out, as off nobody else.
	o._finn_ring += delta
	if o._finn_ring >= 3.2 and not o._finn.gone:
		o._finn_ring = 0.0
		o._field.ring(o._finn.position, 170.0, 3.2, 0.32)
	o._finn_t += delta
	if o._finn_t >= 1.0:
		o._finn_t = 0.0
		finn_refresh(o)


static func finn_refresh(o: Sea) -> void:
	var r: Variant = Finn.state(o.session.store, o.session.uid)
	if not (r is Dictionary):
		return
	o._finn_st = r
	o._finn.gone = Finn.gone(o.session.profile())
	GreatShadow.refresh(o)
	var q: Variant = o._finn_st.get("quest")
	if o._finn_st.get("questReady", false):
		o._finn.mark = "!"
	elif q == null and not Finn.next_quest(Js.list(o._finn_st.get("questsDone")), int(Js.num(o._finn_st.get("fishingLevel")))).is_empty():
		o._finn.mark = "?"
	else:
		o._finn.mark = ""
	o._hud.set_story(o._finn_st)


static func open_finn(o: Sea) -> void:
	Rumble.tap(12)
	o._boat.velocity = Vector2.ZERO
	o._boat.target = null
	finn_refresh(o)
	var sc: FinnScene = FinnScene.new()
	sc.session = o.session
	sc.st = o._finn_st
	sc.changed.connect(func() -> void:
		o.session.persist()
		finn_refresh(o))
	sc.paid.connect(func(xp: float, from: Vector2) -> void: o._hud.story_pour(xp, from))
	var moment: Array = [0]
	sc.chapter_done.connect(func(n: int) -> void: moment[0] = n)
	sc.closed.connect(func() -> void:
		# A chapter closed: the sea round her answers (game/finn_moment.gd).
		if moment[0] > 0:
			FinnMoment.play(o._world, o._boat.position, o._field, moment[0], o._boat.z_index + 1)
			# The story has opened the next water (Finn.water_lock), if the
			# level has too.
			var chs: Array = Finn.chapters()
			if moment[0] < chs.size():
				var band: String = str((chs[moment[0]] as Dictionary)["band"])
				if Finn.water_lock(band, o.session.level(), Js.list(o.session.profile().get("finn_quests_done")), o.session.profile().get("waters_kept")) == "":
					o._hud.news("sea", "%s is open to you" % Finn.WATER_NAMES.get(band, band), "A new water to fish.")
		finn_refresh(o)
		o._hud.after_story.call_deferred())
	o._hold(sc, o._hud_layer)


# ── The regulars, the wanderers and the buyers ─────────────────────────────────

## The nine regulars and Yoon, where the chart moors them: each regular works
## their own water (all the slack it leaves them, in legs with a sit between);
## Yoon barely moves.
static func moor_regulars(o: Sea) -> void:
	for m: Dictionary in Rules.data()["regulars"]["moorings"]:
		var f: Dictionary = Folk.by_id(str(m["folkId"]))
		var info: Dictionary
		if m["folkId"] == "yoon":
			info = Traders.yoon()
		else:
			info = {
				"key": "folk:%s" % m["folkId"], "kind": "talker", "folkId": m["folkId"], "name": m["name"],
				"x": m["x"], "y": m["y"], "line": m["line"],
				"driftR": Chart.drift_r(Vector2(float(m["x"]), float(m["y"])), m["zoneId"]) / 0.6,
				"driftRate": m["driftRate"], "driftPhase": m["driftPhase"], "look": m["look"],
				"deal": "talk", "topic": "chat", "mood": "One of the regulars", "lines": [m["line"]],
			}
		var w: Wanderer = Wanderer.new()
		w.info = info
		w.role = str(f.get("role", "One of the regulars"))
		if not f.is_empty():
			w.accent = Color(str(f["accent"]))
		o._world.add_child(w)
		o._regulars[info["key"]] = w


## The strangers round the boat: re-derived when the boat crosses a cell or
## night comes and goes (the runners), and the day's dealt list when the sea
## day turns.
static func wanderers(o: Sea, now: float, clock: Dictionary, lift: Color) -> void:
	var day: int = Traders.sea_day(now)
	if day != o._dealt_day:
		o._dealt_day = day
		load_dealt(o)
	var at: Vector2 = o._boat.position
	var cell: float = float(Rules.data()["traders"]["cell"])
	var night: bool = clock["phase"] == "night" or clock["phase"] == "dusk"
	var ck: String = "%d:%d|%s|%d" % [int(floor(at.x / cell)), int(floor(at.y / cell)), night, day]
	if ck != o._trader_cell:
		o._trader_cell = ck
		var want: Dictionary = {}
		for t: Dictionary in Traders.around(at.x, at.y, 2400.0, day, now):
			want[t["key"]] = t
		for k: String in o._strangers.keys():
			if not want.has(k) and k != o._hailing:
				# A trader leaving the water fades off it (never gone in a frame).
				Motion.leave(o._strangers[k] as Wanderer, true, false)
				o._strangers.erase(k)
		var labels: Dictionary = Rules.data()["traders"]["kindLabel"]
		for k: String in want:
			if o._strangers.has(k):
				continue
			var w: Wanderer = Wanderer.new()
			w.info = want[k]
			w.role = str(labels.get(want[k]["kind"], ""))
			w.done = o._dealt_keys.has(k)
			o._world.add_child(w)
			o._strangers[k] = w
			# And one coming into it fades in.
			w.modulate.a = 0.0
			Motion.ease_fade(w.create_tween(), w, "modulate:a", 1.0, Shipmate.FADE)
	for list: Dictionary in [o._regulars, o._strangers]:
		for k: String in list:
			(list[k] as Wanderer).lift = lift
	if o._finn != null:
		o._finn.lift = lift


static func load_dealt(o: Sea) -> void:
	var r: Variant = await o.session.act("dealtToday", [])
	o._dealt_keys = r if r is Array else []
	for k: String in o._strangers:
		(o._strangers[k] as Wanderer).done = o._dealt_keys.has(k)


static func hail_wanderer(o: Sea, w: Wanderer) -> void:
	Rumble.tap(12)
	var key: String = w.info["key"]
	o._hailing = key
	var p: TraderPanel = TraderPanel.new()
	p.session = o.session
	p.trader = w.info
	p.already_dealt = o._dealt_keys.has(key)
	p.deals_left = int(Rules.data()["traders"]["dealsPerDay"]) - o._dealt_keys.size()
	p.dealt.connect(func(k: String) -> void:
		if not o._dealt_keys.has(k):
			o._dealt_keys.append(k)
		if is_instance_valid(w):
			w.done = true)
	p.changed.connect(func() -> void: o._hud.refresh())
	p.closed.connect(func() -> void: o._hailing = "")
	o._hold(p, o._hud_layer)


static func hail(o: Sea, b: Buyer) -> void:
	Rumble.tap(12)
	var p: BuyerPanel = BuyerPanel.new()
	p.session = o.session
	p.info = b.info
	p.closed.connect(func() -> void: o._dealt[b.info["zoneId"]] = true)
	p.sold.connect(func() -> void: o._hud.refresh())
	o._hold(p, o._hud_layer)
