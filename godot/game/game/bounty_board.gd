class_name BountyBoard
extends SideMenu
## THE POSTING HOUSE'S BOUNTY BOARD (Godot port of BountiesPanel; core/
## bounties.gd), with no panel (game/side_menu.gd, 2026-12-28). The field: the
## orders on this board, each by its picture, and your standing with the
## docks. On the sea: the order picked, what it pays and how far along it is,
## with a Claim when done and the board's one swap; or your rank's medal, the
## medals still ahead and the next milestone. Finish every order and a new
## board is posted at once.

## The tiers in words (no colour per tier: the words carry it).
const TIER_NAME: Dictionary = { "easy": "Easy", "medium": "Medium", "hard": "Hard", "elite": "Elite", "crew": "With the crew" }
const STANDING: String = "standing"

var _st: Dictionary = {}
var _read: bool = false


func _init() -> void:
	heading = "Bounties"
	wide = 760.0


func _ready() -> void:
	super._ready()
	_load()


## ONE CREW BOARD: in a Charter the board is the founder's (session.act runs
## it there: a crewmate's own game dealt a board of its own, with no crew
## order, the walkthrough 2026-10-11). Until a crewmate's arrives the field
## says it is being read; a redraw keeps the old board up until then.
func _load() -> void:
	var r: Variant = await session.act("bountyState", [])
	if not is_instance_valid(self) or Motion.closing(self) or not is_inside_tree():
		return
	_read = true
	if r is Dictionary and (r as Dictionary).has("unlocked"):
		_st = r
		if not Js.obj(_st.get("news")).is_empty():
			# Through the session (fire and forget), so a Charter crewmate's
			# flag goes to the founder and is not undone by the next save the
			# founder sends.
			session.act("markBountyRungSeen", [float(_st["news"]["chapter"])])
			session.persist()
	else:
		_st = {}
		_refused(r)
	_paint()


func _purses() -> Array:
	return [["doubloons", Js.num(session.profile().get("doubloons")), "%s ⟡"]]


# ── The field ─────────────────────────────────────────────────────────────────

func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	if _st.is_empty():
		_says(box, "The board could not be read." if _read else "Reading the board...")
		return
	if not _st["unlocked"]:
		_says(box, str(_st["lockReason"]))
		_picture(v, Skipper.tex("bty_blades.png"), 0.36).self_modulate = Color(0.45, 0.5, 0.56)
		_title(v, "Not yet")
		_words(v, "Bounties are orders to go and do something out past the Sea Gate. Each pays doubloons and bounty points.", 26)
		return
	var news: Dictionary = Js.obj(_st.get("news"))
	if not news.is_empty():
		var n: int = int(news["orders"])
		Side.word(_field.pad(0, box), "The board is open. Every chapter you clear adds another order." if news["first"] else "%s is behind you. The board now posts %d orders." % [_cap(str(news["boss"])), n], 24, Paper.NIGHT_GOLD, false, "read", true)
		_field.gap(12, box)
	else:
		_says(box, "Finish the board for %d more points and a new one." % int(_st["sweepPoints"]))
	var orders: Array = _st["bounties"]
	var keys: Array = orders.map(func(o: Dictionary) -> String: return str(o["id"]))
	keys.append(STANDING)
	var now: String = str(_picked(keys, _first(orders)))
	for o: Dictionary in orders:
		var id: String = str(o["id"])
		var right: String = "Paid" if o["claimed"] else ("Done" if _done(o) else "%d of %d" % [int(o["progress"]), int(o["target"])])
		var r: Side.Row = _line(box, 104.0, now == id, art_of(id), str(o["name"]), "%s, %s ⟡" % [TIER_NAME[o["tier"]], Js.thousands(float(o["pay"]))], right, func() -> void: _choose(id))
		# A long order is written smaller before it is cut short.
		Side.fit(r.find_children("", "Label", true, false)[0], 345.0, 31, 21)
		if o["claimed"]:
			(r.get_meta("pic") as Control).modulate = Color(1, 1, 1, 0.45)
		elif _done(o):
			Side.shine(r.get_meta("pic") as Control, "rare", now == id, false, LAMP)
	_field.gap(18, box)
	var rank: Dictionary = _st["rank"]
	_line(box, 104.0, now == STANDING, _medal(rank if not rank.is_empty() else _st["nextRank"], rank.is_empty()), str(rank["title"]) if not rank.is_empty() else "No rank yet", "%s bounty points" % Js.thousands(float(_st["points"])), "Collect" if int(_st["milestonesReady"]) > 0 else "", func() -> void: _choose(STANDING))
	var nx: Dictionary = _st["next"]
	if not nx.is_empty():
		_field.gap(16, box)
		_says(box, "Beat %s and the board posts another order." % str(nx["boss"]))
	if now == STANDING:
		_standing(v)
		return
	for o: Dictionary in orders:
		if o["id"] == now:
			_order(v, o)


## Which order stands picked first: one to claim, else one still to do.
func _first(orders: Array) -> String:
	for o: Dictionary in orders:
		if _done(o) and not o["claimed"]:
			return str(o["id"])
	for o: Dictionary in orders:
		if not o["claimed"]:
			return str(o["id"])
	return STANDING


static func _done(o: Dictionary) -> bool:
	return float(o["progress"]) >= float(o["target"])


static func _cap(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)


## THE ORDER'S PICTURE: who is hunted, or what kind of work it is.
static func art_of(id: String) -> Texture2D:
	var o: Dictionary = Bounties.by_id(id)
	if id.begins_with("crew_"):
		return Skipper.tex("bty_crew.png")
	var m: Dictionary = Js.obj(o.get("meter"))
	var raid: String = str(m.get("raidId", ""))
	if raid == "" and not Js.list(m.get("raidIds")).is_empty():
		raid = str(m["raidIds"][-1])
	if raid != "":
		var def: Dictionary = Battle.raid_def(raid.trim_suffix("_challenge"))
		var t: Texture2D = NodeSheet._portrait(Js.obj(Js.obj(def.get("enemies")).get(def.get("bossId"))))
		if t != null:
			return t
	var kind: String = str(m.get("kind", ""))
	var what: String = str(m.get("eventKind", m.get("column", "")))
	if kind.begins_with("voyage"):
		return Skipper.tex("bty_chart.png")
	if what.ends_with("_hit"):
		return Skipper.tex("bty_shot.png")
	if what.begins_with("gauntlet"):
		return Skipper.tex("davyjones.png")
	return Skipper.tex("bty_blades.png")


static func _medal(rank: Dictionary, _unearned: bool = false) -> Texture2D:
	return Skipper.tex(str(rank.get("emblem", "")).trim_prefix("/"))


# ── On the sea ────────────────────────────────────────────────────────────────

func _order(v: VBoxContainer, o: Dictionary) -> void:
	var id: String = str(o["id"])
	var pic: TextureRect = _picture(v, art_of(id), 0.38)
	_title(v, str(o["name"]))
	_words(v, str(o["desc"]), 26)
	_field.gap(6, v)
	var each: Array = [[Js.thousands(float(o["pay"])) + " ⟡", "Pays"], [int(o["points"]), "Bounty point" if int(o["points"]) == 1 else "Bounty points"]]
	if float(o["target"]) > 1.0:
		each.append(["%d of %d" % [int(o["progress"]), int(o["target"])], "So far"])
	Side.numbers(v, each)
	_field.gap(14, v)
	if o["claimed"]:
		pic.modulate = Color(1, 1, 1, 0.6)
		_words(v, "Paid. The rest of the board is still up.", 24)
	elif _done(o):
		_button(v, "Claim", func() -> void: _claim(id))
	else:
		if float(o["target"]) > 1.0:
			Side.Level.on(v, float(o["progress"]) / float(o["target"]))
			_field.gap(10, v)
		if o.get("crew", false):
			_words(v, "Every captain aboard counts toward it.", 22)
		elif not _st["rerollUsed"]:
			_button(v, "Swap it", func() -> void: _swap(id), false, true).tooltip_text = "Trade this order for another as hard. One swap a board."


## Your medal, the ones still ahead, and the next milestone to collect.
func _standing(v: VBoxContainer) -> void:
	var pts: float = float(_st["points"])
	var rank: Dictionary = _st["rank"]
	var nr: Dictionary = _st["nextRank"]
	var pic: TextureRect = _picture(v, _medal(rank if not rank.is_empty() else nr), 0.32)
	if rank.is_empty():
		pic.self_modulate = Color(0.4, 0.46, 0.52)
	_title(v, str(rank["title"]) if not rank.is_empty() else "No rank yet")
	_words(v, str(rank["blurb"]) if not rank.is_empty() else "Take orders off the board and the docks will learn your name.", 25)
	var each: Array = [[Js.thousands(pts), "Bounty points"]]
	if not nr.is_empty():
		each.append([Js.thousands(float(nr["points"]) - pts), "To %s" % str(nr["title"])])
	Side.numbers(v, each)
	_field.gap(4, v)
	var row: HBoxContainer = _row(v, 20)
	for r: Dictionary in Bounties.data()["ranks"]:
		var has: bool = pts >= float(r["points"])
		var one: VBoxContainer = VBoxContainer.new()
		one.add_theme_constant_override("separation", 0)
		one.tooltip_text = str(r["title"])
		row.add_child(one)
		Side.picture(one, _medal(r), 88.0, 88.0).self_modulate = Color.WHITE if has else Color(0.3, 0.37, 0.43)
		Side.word(one, Js.thousands(float(r["points"])), 21, Side.ink(true), true, "read")
	_field.gap(12, v)
	var m: Dictionary = _st["nextMilestone"]
	if m.is_empty():
		_words(v, "Every milestone is collected.", 24, GOOD)
		return
	if int(_st["milestonesReady"]) > 0:
		_button(v, "Collect %s" % str(m["label"]), _collect)
		return
	Side.Level.on(v, pts / maxf(1.0, float(m["points"])))
	_words(v, "%s at %s points" % [str(m["label"]), Js.thousands(float(m["points"]))], 24)


# ── What is pressed ───────────────────────────────────────────────────────────

func _claim(id: String) -> void:
	var r: Variant = await session.act("claimBounty", [id])
	session.persist()
	if r is Dictionary and (r as Dictionary).get("ok") == true:
		Sound.chest(true)
		var d: Dictionary = r
		var t: String = "%d bounty point%s." % [int(d["points"]), "" if int(d["points"]) == 1 else "s"]
		if d["sweep"]:
			t += " A new board is posted."
		if not (d["rankGained"] as Dictionary).is_empty():
			t += " You are a %s now." % str(d["rankGained"]["title"])
			_picks[_tab] = STANDING
		else:
			_picks.erase(_tab)
		_say(t, GOOD)
	else:
		Sound.slack()
		_refused(r)
	_load()


func _swap(id: String) -> void:
	var was: int = (_st["bounties"] as Array).map(func(o: Dictionary) -> String: return str(o["id"])).find(id)
	var r: Variant = await session.act("rerollBounty", [id])
	session.persist()
	if _refused(r):
		Sound.slack()
	else:
		Sound.plip()
	await _load()
	# The order that took its place is the one to look at.
	if is_inside_tree() and _note == "" and was >= 0 and was < Js.list(_st.get("bounties")).size():
		_choose(str(_st["bounties"][was]["id"]))


func _collect() -> void:
	var r: Variant = await session.act("claimBountyMilestone", [])
	session.persist()
	if r is Dictionary and (r as Dictionary).get("ok") == true:
		Sound.chest(true)
		_say("Collected: %s." % str(r["label"]), GOOD)
	else:
		Sound.slack()
		_refused(r)
	_load()
