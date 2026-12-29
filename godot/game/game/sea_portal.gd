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
	var t: Variant = o.session.profile().get("portal_tier")
	o._portal.tier = 1 if t == null else int(Js.num(t))
	o._portal.live = Portal.has_stone_for(1, o.session.save.get("discoveries", [])) or o._portal.tier > 1
	o._portal.refresh()


static func open_portal(o: Sea) -> void:
	Rumble.buzz([12, 50, 18])
	# Course and way both die here: stepping into something, not past it.
	o._boat.velocity = Vector2.ZERO
	o._boat.target = null
	var sh: PortalSheet = PortalSheet.new()
	sh.session = o.session
	sh.sail.connect(o._warp)
	sh.built.connect(func() -> void:
		portal_state(o)
		o._hud.refresh())
	o._hold(sh, o._hud_layer)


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


## The free recall home, once a sea day: the rules stamp it, then the passage.
static func press_recall(o: Sea) -> void:
	if o._warping or o._hud.busy():
		return
	var to: Dictionary = Portal.HOME_TO
	if o._boat.position.distance_to(Vector2(float(to["x"]), float(to["y"]))) < 900.0:
		o._hud.toast("You are already home")
		return
	var left: float = Portal.recall_left_ms(o.session.profile(), "fishing")
	if left > 0.0:
		o._hud.toast("Recall ready in %dm" % int(ceil(left / 60000.0)))
		return
	var r: Variant = await o.session.act("spendRecall", ["fishing"])
	if r is Dictionary and r.get("ok", false):
		o.session.persist()
		o._recall_t = 99.0
		o._warp(float(to["x"]), float(to["y"]), Color(str(to["accent"])))
	elif r is Dictionary and r.get("readyAt") != null:
		o._hud.toast("Recall ready in %dm" % maxi(1, int(ceil((Js.parse_ms(r["readyAt"]) - Clock.now_ms()) / 60000.0))))
	else:
		o._hud.toast("The recall did not go through")


## Back to the Gunwharf's berth (a lost fight, a gate that held): the sea
## dims and she is there.
static func warp_to_gunwharf(o: Sea) -> void:
	if not o._berths.has("gunwharf"):
		return
	var at: Vector2 = (o._berths["gunwharf"] as Node2D).position
	o._warp(at.x, at.y, Color(0.85, 0.75, 0.6))
