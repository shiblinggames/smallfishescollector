extends RefCounted
## Part of Sea (game/sea.gd): THE PORTAL AND THE RECALL. The Homestead
## Portal's well (its rung, whether it is live, its sheet), the passage that
## carries her (portal, recall and the way back to the Gunwharf all use it),
## and the free recall home. The state (the well, whether a passage is under
## way) stays on the Sea.
## Split out of game/sea.gd on 2026-10-10 for size.


## The well's rung and whether it is live (a stone opened, or a rung above the
## first: a built portal is never dead water).
static func portal_state(o: Sea) -> void:
	var n: int = Portal.furthest(o.session.store, o.session.uid)
	o._portal.tier = maxi(1, n)
	o._portal.live = n > 0
	o._portal.refresh()


static func open_portal(o: Sea) -> void:
	Rumble.buzz([12, 50, 18])
	# Course and way both die here: stepping into something, not past it.
	o._boat.velocity = Vector2.ZERO
	o._boat.target = null
	var sh: PortalSheet = PortalSheet.new()
	sh.session = o.session
	if o._berths.has("gunwharf"):
		sh.harbor = clear_spot(o, (o._berths["gunwharf"] as Node2D).position)
	sh.sail.connect(func(x: float, y: float, accent: Color) -> void:
		var at: Vector2 = clear_spot(o, Vector2(x, y))
		o._warp(at.x, at.y, accent))
	o._hold(sh, o._hud_layer)


## The nearest open water to this spot, clear of every shore.
static func clear_spot(o: Sea, at: Vector2) -> Vector2:
	for k: int in 6:
		var off: Dictionary = Chart.off_shore(at, o._boat.clear() + 30.0)
		if not off["hit"]:
			break
		at = off["at"]
	return at


# ── From anywhere (the Castle) ────────────────────────────────────────────────

## Why a portal cannot open there off the chart, "" when it can. (The clouds are
## the chart's own business: WorldMap._been.)
static func no_way(o: Sea, at: Vector2) -> String:
	if o._hud.phase != "idle" and o._hud.phase != "result":
		return "Bring the line in first."
	if North.is_north(at):
		if North.in_anchorage(at):
			return ""
		if not North.gate_open:
			return str(NextStep.gate(o.session.store, o.session.uid).get("line", ""))
		var shut: Dictionary = CampaignWater.hold(at)
		if shut["hit"]:
			return str(shut["line"])
		return "" if at.distance_to(North.RAID_ORIGIN) < North.RAID_EDGE - 200.0 else "That's off the edge of the sea."
	if at.y > 0.0 and at.length() > float(o._boat.level_wall["r"]) - 120.0:
		return str(o._boat.level_wall["line"])
	return ""


static func open_at(o: Sea, at: Vector2) -> void:
	var why: String = no_way(o, at)
	if why != "":
		o._hud.toast(why)
		return
	var to: Vector2 = clear_spot(o, at)
	o._warp(to.x, to.y, Color(str(Portal.HOME_TO["accent"])))


## THE PASSAGE (PortalRide): drawn into the well, through, and thrown up out
## of another where she is going. Portal, recall and every other way.
static func warp(o: Sea, x: float, y: float, accent: Color) -> void:
	if o._warping:
		return
	o._warping = true
	o._portal_armed = false
	await PortalRide.go(o, x, y, accent)
	o._warping = false
	o._flush_position()


static func home(o: Sea) -> bool:
	return o._boat.position.distance_to(Vector2(float(Portal.HOME_TO["x"]), float(Portal.HOME_TO["y"]))) < 900.0


## What the recall button does from here, for the HUD: go back, or home.
static func show_recall(o: Sea) -> void:
	var goes: bool = home(o) and not Portal.back_to(o.session.store, o.session.uid).is_empty()
	o._hud.set_recall(0.0 if goes else Portal.recall_left_ms(o.session.profile(), "fishing"), goes)


## The free recall home, once a sea day: the rules stamp it, then the passage.
static func press_recall(o: Sea) -> void:
	if o._warping or o._hud.busy():
		return
	var to: Dictionary = Portal.HOME_TO
	if home(o):
		# Home already: the same button goes back to where it took her from.
		if Portal.back_to(o.session.store, o.session.uid).is_empty():
			o._hud.toast("You are already home")
			return
		var g: Variant = await o.session.act("goBack", [])
		if g is Dictionary and g.get("ok", false):
			o.session.persist()
			o._recall_t = 99.0
			var at: Vector2 = clear_spot(o, Vector2(float(g["x"]), float(g["y"])))
			o._warp(at.x, at.y, Color(str(to["accent"])))
		return
	var left: float = Portal.recall_left_ms(o.session.profile(), "fishing")
	if left > 0.0:
		o._hud.toast("Recall ready in %dm" % int(ceil(left / 60000.0)))
		return
	var r: Variant = await o.session.act("spendRecall", ["fishing", { "x": o._boat.position.x, "y": o._boat.position.y }])
	if r is Dictionary and r.get("ok", false):
		o.session.persist()
		o._recall_t = 99.0
		await o._warp(float(to["x"]), float(to["y"]), Color(str(to["accent"])))
		if not Portal.back_to(o.session.store, o.session.uid).is_empty() and o.session.profile().get("tip_goback") != true:
			o.session.store.update_profile(o.session.uid, { "tip_goback": true })
			o._hud.toast("Press it again and you're right back where you were")
	elif r is Dictionary and r.get("readyAt") != null:
		o._hud.toast("Recall ready in %dm" % maxi(1, int(ceil((Js.parse_ms(r["readyAt"]) - Clock.now_ms()) / 60000.0))))
	else:
		o._hud.toast("The recall didn't go through")


## Back to the Gunwharf's berth (a lost fight, a gate that held): the sea
## dims and she is there.
static func warp_to_gunwharf(o: Sea) -> void:
	if not o._berths.has("gunwharf"):
		return
	var at: Vector2 = (o._berths["gunwharf"] as Node2D).position
	o._warp(at.x, at.y, Color(0.85, 0.75, 0.6))
