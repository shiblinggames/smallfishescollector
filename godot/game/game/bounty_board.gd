class_name BountyBoard
extends SideMenu
## THE POSTING HOUSE'S BOUNTY BOARD (Godot port of BountiesPanel; core/
## bounties.gd). Two rooms: ORDERS, the wall itself with every order nailed up
## as a poster (game/bounty_posters.gd), and YOUR RANK, the docks' medals down
## the field, the picked one large on the sea, and the next milestone. Finish
## every order and a new board is posted at once.

## The tiers in words (no colour per tier: the words carry it).
const TIER_NAME: Dictionary = { "easy": "Easy", "medium": "Medium", "hard": "Hard", "elite": "Elite", "crew": "With the crew" }

var _st: Dictionary = {}
var _read: bool = false
var _wall: BountyPosters = null


func _init() -> void:
	heading = "Bounties"
	wide = 760.0
	_tab = "board"


func _ready() -> void:
	super._ready()
	_load()


## ONE CREW BOARD: in a Charter the board is the founder's (session.act runs
## it there: a crewmate's own game dealt a board of its own, with no crew
## order, the walkthrough 2026-10-11). Until a crewmate's arrives the field
## says it is being read; a redraw keeps the old board up until then.
## had: what hung there before, when something new goes up (null: nothing does).
func _load(had: Variant = null) -> void:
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
	_new = [] if had == null else Js.list(_st.get("bounties")).map(func(o: Dictionary) -> String: return str(o["id"])).filter(func(i: String) -> bool: return not (had as Array).has(i))
	_paint()
	_new = []


func _purses() -> Array:
	return [["doubloons", Js.num(session.profile().get("doubloons")), "%s ⟡"]]


func _tabs() -> Array:
	if _st.get("unlocked") != true:
		return []
	return [["board", "Orders"], ["rank", "Your rank", int(_st["milestonesReady"]) > 0]]


# ── The wall ──────────────────────────────────────────────────────────────────

## The orders nailed up since the wall was last drawn.
var _new: Array = []


func _paint() -> void:
	if _field == null or not is_inside_tree() or Motion.closing(self):
		return
	var up: bool = _tab == "board" and (not _read or _st.get("unlocked") == true)
	_field.visible = not up
	if not up:
		if _wall != null:
			_wall.queue_free()
			_wall = null
		super._paint()
		return
	for c: Node in _right.get_children():
		_right.remove_child(c)
		c.queue_free()
	if _wall == null:
		_wall = BountyPosters.new(self)
		add_child(_wall)
		move_child(_wall, _right.get_index())
	else:
		_wall.refresh(_new)
	_top_bar()


func _is_news() -> bool:
	return not Js.obj(_st.get("news")).is_empty()


## The line over the wall: what a new chapter did to it, or what finishing it
## brings.
func _news() -> String:
	if not _read:
		return "Reading the board..."
	var news: Dictionary = Js.obj(_st.get("news"))
	if not news.is_empty():
		return "The board is open. Every chapter you clear adds another order." if news["first"] else "%s is behind you. The board now posts %d orders." % [_cap(str(news["boss"])), int(news["orders"])]
	var t: String = "Finish the board for %d more points and a new one." % int(_st["sweepPoints"])
	var nx: Dictionary = _st["next"]
	return t if nx.is_empty() else t + " Beat %s and it posts another order." % str(nx["boss"])


# ── The field ─────────────────────────────────────────────────────────────────

func _rest() -> Array:
	return [408, 350]


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	if _st.is_empty():
		_says(box, "The board couldn't be read.")
		return
	if not _st["unlocked"]:
		_says(box, str(_st["lockReason"]))
		_picture(v, Skipper.tex("bty_blades.png"), 0.36).self_modulate = Color(0.45, 0.5, 0.56)
		_title(v, "Not yet")
		_words(v, "Bounties are orders to go and do something out past the Sea Gate. Each pays doubloons and bounty points.", 26)
		return
	var pts: float = float(_st["points"])
	var ranks: Array = Bounties.data()["ranks"]
	var rank: Dictionary = _st["rank"]
	_says(box, "Every order you claim pays bounty points. You have %s." % Js.thousands(pts))
	var now: String = str(_picked(ranks.map(func(r: Dictionary) -> String: return str(r["title"])), str((rank if not rank.is_empty() else ranks[0])["title"])))
	for r: Dictionary in ranks:
		var t: String = str(r["title"])
		var has: bool = pts >= float(r["points"])
		var l: Side.Row = _line(box, 112.0, now == t, _medal(r), t, "%s bounty points" % Js.thousands(float(r["points"])), "Your rank" if t == str(rank.get("title", "")) else "", func() -> void: _choose(t))
		if not has:
			(l.get_meta("pic") as Control).self_modulate = Color(0.4, 0.46, 0.52)
		if now == t:
			_standing(v, r, has)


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


static func _medal(rank: Dictionary) -> Texture2D:
	return Skipper.tex(str(rank.get("emblem", "")).trim_prefix("/"))


# ── On the sea ────────────────────────────────────────────────────────────────

## The medal picked, and the next milestone to collect.
func _standing(v: VBoxContainer, r: Dictionary, has: bool) -> void:
	var pts: float = float(_st["points"])
	var pic: TextureRect = _picture(v, _medal(r), 0.4)
	if not has:
		pic.self_modulate = Color(0.4, 0.46, 0.52)
	_title(v, str(r["title"]))
	_words(v, str(r["blurb"]), 25)
	if not has:
		_field.gap(8, v)
		Side.climb(v, "Bounty points", pts, float(r["points"]))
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
	if _wall != null:
		_wall.busy = true
	var r: Variant = await session.act("claimBounty", [id])
	session.persist()
	if not is_inside_tree():
		return
	if not (r is Dictionary and (r as Dictionary).get("ok") == true):
		Sound.slack()
		_refused(r)
		_free_wall()
		_load()
		return
	var d: Dictionary = r
	if _wall != null:
		await _wall.pay_off(id)
	if not is_inside_tree() or Motion.closing(self):
		return
	var t: String = "%d bounty point%s." % [int(d["points"]), "" if int(d["points"]) == 1 else "s"]
	if d["sweep"]:
		t += " A new board is posted."
	if not (d["rankGained"] as Dictionary).is_empty():
		t += " You are a %s now." % str(d["rankGained"]["title"])
		_tab = "rank"
		_picks.erase(_tab)
	_say(t, GOOD)
	_free_wall()
	_load([] if d["sweep"] else null)


func _free_wall() -> void:
	if _wall != null:
		_wall.busy = false


func _swap(id: String) -> void:
	var was: Array = (_st["bounties"] as Array).map(func(o: Dictionary) -> String: return str(o["id"]))
	if _wall != null:
		_wall.busy = true
	var r: Variant = await session.act("rerollBounty", [id])
	session.persist()
	if not is_inside_tree():
		return
	if _refused(r):
		Sound.slack()
	elif _wall != null:
		await _wall.pull_down(id)
		if not is_inside_tree() or Motion.closing(self):
			return
	_free_wall()
	_load(was)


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
