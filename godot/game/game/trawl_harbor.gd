class_name TrawlHarbor
extends SideMenu
## THE TRAWL HARBOR (Godot port of the web's trawl docks; core/trawls.gd),
## with no panel (game/side_menu.gd, 2026-12-28). The field: the five waters,
## each by its isle, and who is out on it. On the sea: the water picked and
## what a run there takes, or the hand who is out and what they should bring
## back. Sending a hand lists the free ones in the field, best first, the one
## picked large with the haul they would make. A finished run's haul comes in
## with its tale. Esc steps back, then closes.

const ISLE: Dictionary = { "shallows": "shallows", "open_waters": "open", "deep": "deep", "abyss": "abyss", "ancient_deep": "ancient" }

## The water a hand is being picked for ("" when none), and the hand.
var _picking: String = ""
var _hand: float = -1.0
## The last haul brought in, shown until put away.
var _haul: Dictionary = {}
var _tick: float = 0.0
## The countdown on the sea, as [Label, endsMs]: refreshed in place.
var _clock: Array = []
## A run is still out: the menu is drawn again when it comes due.
var _due: float = INF


func _init() -> void:
	heading = "Trawl Harbor"
	wide = 760.0


func _purses() -> Array:
	return [["doubloons", Js.num(session.profile().get("doubloons")), "%s ⟡"]]


func _place() -> String:
	return "hands" if _picking != "" else "waters"


func _step_back() -> bool:
	if _picking == "" and _haul.is_empty():
		return false
	_picking = ""
	_haul = {}
	_say("")
	_paint()
	return true


## The countdown moves on its own: its words are refreshed in place, and the
## menu is only drawn again when a run comes due, so pad focus and hover are
## not lost every 20 s.
func _process(delta: float) -> void:
	_tick += delta
	if _tick < 20.0:
		return
	_tick = 0.0
	var now: float = Clock.now_ms()
	if _due <= now and _picking == "" and _haul.is_empty():
		_paint()
		return
	if not _clock.is_empty() and is_instance_valid(_clock[0]):
		(_clock[0] as Label).text = _back(float(_clock[1]) - now)


## Time left on a run, in sea days (and the last day in minutes).
static func _back(ms: float) -> String:
	var days: float = maxf(0.0, ms) / SeaClock.CYCLE_MS
	if days > 1.0:
		return "Back within %d sea days" % int(ceil(days))
	return "Back today, in %s" % VoyageBoard._left(ms)


static func _isle(key: String) -> Texture2D:
	return Skipper.tex("sea/isle-%s.webp" % ISLE[key])


# ── The field ─────────────────────────────────────────────────────────────────

func _rest() -> Array:
	return [430, 350]


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	_clock = []
	_due = INF
	var st: Dictionary = RulesApi.run(session.store, session.uid, "trawlState", [])
	if _picking != "":
		_hands(box, v, st["freeCrew"])
		return
	var zones: Array = st["zones"]
	var out: int = zones.filter(func(z: Dictionary) -> bool: return z["trawl"] != null).size()
	var slots: int = int(st["unlockedSlots"])
	_how_to(box, "Send a crew to fish for you.")
	var now: String = str(_picked(zones.map(func(z: Dictionary) -> String: return str(z["key"])), _first(zones)))
	for z: Dictionary in zones:
		var key: String = z["key"]
		var sub: String = "Runs %s" % _days(int(z["seaDays"]))
		var right: String = ""
		if not z["unlocked"]:
			sub = _shut(st, z)
		elif z["trawl"] != null:
			sub = "%s is out there" % str(z["trawl"]["crew"]["name"])
			right = "Out"
			if z["trawl"]["ready"]:
				sub = "%s is back" % str(z["trawl"]["crew"]["name"]) if z["trawl"]["home"] else "%s went back out" % str(z["trawl"]["crew"]["name"])
				right = "Bring in"
			if not z["trawl"]["home"]:
				_due = minf(_due, float(z["trawl"]["endsMs"]))
		var r: Side.Row = _line(box, 100.0, now == key, _isle(key), str(z["label"]), sub, right, func() -> void:
			_haul = {}
			_choose(key))
		var pic: TextureRect = r.get_meta("pic")
		if not z["unlocked"]:
			pic.self_modulate = Color(0.42, 0.47, 0.52)
	_field.gap(20, box)
	var nx: Array = st["nextSlot"]
	if slots > 0:
		Side.word(_field.pad(0, box), "Hands out", 30, Side.ink(true))
		Side.pips(_field.pad(0, box), out, slots).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if not nx.is_empty():
		_field.gap(4, box)
		_says(box, "Your first hand can go at" if slots == 0 else "One more can go at")
		var pr: Dictionary = session.profile()
		Side.along(_field.pad(0, box), "Fishing", session.level(), Trawls.UNLOCK_LEVEL if slots == 0 else int(nx[0]))
		if slots > 0 and int(nx[1]) > 0:
			Side.along(_field.pad(0, box), "Navigation", Loadout.nav_level_from_xp(Js.num(pr.get("expedition_xp"))), int(nx[1]))
	if not _haul.is_empty():
		_haul_side(v)
		return
	for z: Dictionary in zones:
		if z["key"] == now:
			_water(v, st, z, out, slots)


## Which water stands picked first: one with a haul to bring in, else one free.
func _first(zones: Array) -> String:
	for z: Dictionary in zones:
		if z["trawl"] != null and z["trawl"]["ready"]:
			return str(z["key"])
	for z: Dictionary in zones:
		if z["unlocked"] and z["trawl"] == null:
			return str(z["key"])
	return str(zones[0]["key"])


static func _days(n: int) -> String:
	return "%d sea day%s" % [n, "" if n == 1 else "s"]


static func _shut(st: Dictionary, z: Dictionary) -> String:
	if int(st["fishingLevel"]) < int(z["minLevel"]):
		return "Opens at Fishing %d" % int(z["minLevel"])
	return "Opens after Chapter III" if z["key"] == "ancient_deep" else "Opens further into Finn's story"


## The free hands for the water, best trawlers first, each with their haul.
func _hands(box: VBoxContainer, v: VBoxContainer, free: Array) -> void:
	var z: Dictionary = Trawls.zone(_picking)
	Side.word(_field.pad(0, box), "Who fishes the %s?" % str(z["label"]), 30, Side.ink(true))
	_field.gap(4, box)
	_says(box, "Savvy brings in fishing XP, Fortune doubloons.")
	if free.is_empty():
		_step_back.call_deferred()
		return
	if not free.any(func(c: Dictionary) -> bool: return float(c["id"]) == _hand):
		_hand = float(free[0]["id"])
	for c: Dictionary in free:
		var id: float = float(c["id"])
		var sub: String = "Savvy %d, Fortune %d%s" % [int(c["savvy"]), int(c["fortune"]), ", in your raid party" if c["inRaidParty"] else ""]
		var e: Dictionary = Trawls.expected(_picking, c["savvy"], c["fortune"])
		_line(box, 92.0, id == _hand, Skipper.tex("card_thumbs/%s.png" % _file(id, str(c["filename"])).get_basename()), str(c["name"]), sub, "%s XP" % Js.thousands(float(e["xp"])), func() -> void:
			_hand = id
			_paint())
		if id != _hand:
			continue
		_crew(v, id, str(c["filename"]), 0.38)
		_title(v, str(c["name"]))
		_words(v, "Level %d. Gone for %s." % [int(c["level"]), _days(int(z["seaDays"]))], 25)
		_field.gap(6, v)
		Side.numbers(v, [["~%s" % Js.thousands(float(e["xp"])), "Fishing XP"], ["~%s ⟡" % Js.thousands(float(e["doubloons"])), "Doubloons"]])
		if c["inRaidParty"]:
			_words(v, "They leave your raid party to go.", 22)
		_field.gap(14, v)
		var h: HBoxContainer = _row(v)
		_button(h, "Send them out", func() -> void: _send(id))
		_button(h, "Not now", func() -> void: _step_back(), false, true)


# ── On the sea ────────────────────────────────────────────────────────────────

func _water(v: VBoxContainer, st: Dictionary, z: Dictionary, out: int, slots: int) -> void:
	var key: String = z["key"]
	if z["trawl"] != null:
		var t: Dictionary = z["trawl"]
		var c: Dictionary = t["crew"]
		_crew(v, float(c["id"]), str(c["filename"]), 0.4)
		_title(v, str(c["name"]))
		_words(v, "Back from the %s with the nets full." % z["label"] if t["home"] else "Out fishing the %s." % z["label"], 26)
		_field.gap(6, v)
		Side.numbers(v, [["~%s" % Js.thousands(float(t["expectedXp"])), "Fishing XP"], ["~%s ⟡" % Js.thousands(float(t["expectedDoubloons"])), "Doubloons"]])
		_field.gap(14, v)
		if t["ready"]:
			_button(v, "Bring them in" if int(t["hauls"]) == 1 and t["home"] else "Bring in %d %s" % [int(t["hauls"]), "haul" if int(t["hauls"]) == 1 else "hauls"], func() -> void: _collect(key))
		if Trips.alone(session.store):
			_keep_going(v, "trawl", key, t["again"])
		if t["home"]:
			return
		var left: float = float(t["endsMs"]) - Clock.now_ms()
		Side.Level.on(v, 1.0 - left / maxf(1.0, float(t["runMs"])))
		var l: Label = Side.word(v, _back(left), 28, Side.ink(true), true)
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		l.tooltip_text = "About %s of real time" % VoyageBoard._left(left)
		_clock = [l, float(t["endsMs"])]
		return
	var pic: TextureRect = _picture(v, _isle(key), 0.4)
	_title(v, str(z["label"]))
	if not z["unlocked"]:
		pic.self_modulate = Color(0.42, 0.47, 0.52)
		_words(v, _shut(st, z), 26)
		return
	var free: Array = st["freeCrew"]
	Side.numbers(v, [[int(z["seaDays"]), "Sea day" if int(z["seaDays"]) == 1 else "Sea days"], [free.size(), "Free hand" if free.size() == 1 else "Free hands"]])
	_field.gap(14, v)
	var last: Dictionary = {}
	for c: Dictionary in free:
		if float(c["id"]) == Trips.last_hand(session.store, key):
			last = c
	if Trips.again(session.store) and not last.is_empty() and out < slots:
		_button(v, "Send %s again" % str(last["name"]), func() -> void: _repeat(key))
	_button(v, "Send a hand", func() -> void:
		_picking = key
		_hand = -1.0
		_say("")
		_paint(), out >= slots or free.is_empty())
	if slots == 0:
		_words(v, "The first hand can go at Fishing %d." % Trawls.UNLOCK_LEVEL, 22)
	elif out >= slots:
		_words(v, "Every hand you can send is out.", 22)
	elif free.is_empty():
		_words(v, "You need a crew first. Hire someone at the Crew Hall, up north." if Crew.live(session.store).is_empty() else "Nobody is free. The rest are at sea or in a bunk.", 22)


## What came home: the tale, the numbers and what was in the nets.
func _haul_side(v: VBoxContainer) -> void:
	var b: Array = Trawls.BUMPERS.get(str(_haul["bumper"]), Trawls.BUMPERS["normal"])
	_crew(v, float(_haul.get("id", -1.0)), str(_haul.get("filename", "")), 0.3)
	_title(v, str(b[0]) if str(b[0]) != "" else "%s is home" % str(_haul["crewName"]))
	_words(v, str(_haul.get("event", "")), 26)
	_field.gap(6, v)
	Side.numbers(v, [["+%s" % Js.thousands(float(_haul["xpGained"])), "Fishing XP"], ["+%s ⟡" % Js.thousands(float(_haul["doubloonsGained"])), "Doubloons"]])
	if Js.num(_haul.get("timber")) > 0.0:
		var tr: HBoxContainer = _row(v, 12)
		Side.picture(tr, Skipper.tex("goods_timber.png"), 84.0, 100.0)
		Side.word(tr, "+%d timber" % int(_haul["timber"]), 32, Side.ink(true), true).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if int(_haul["newFishingLevel"]) > int(_haul["oldFishingLevel"]):
		_words(v, "Fishing level %d" % int(_haul["newFishingLevel"]), 30, GOOD)
	var seen: Array = (_haul["fish"] as Array).filter(func(n: Variant) -> bool: return not _giant(str(n)))
	if not seen.is_empty():
		var row: HBoxContainer = _row(v, 26)
		for n: Variant in seen:
			var one: VBoxContainer = VBoxContainer.new()
			one.custom_minimum_size = Vector2(150, 0)
			row.add_child(one)
			Side.picture(one, Skipper.fish_thumb(str(n)), 92.0)
			Side.fit(Side.word(one, str(n), 22, Side.ink(true), true, "read"), 170.0, 22, 16)
	_field.gap(12, v)
	var h: HBoxContainer = _row(v)
	_button(h, "Stow the catch", func() -> void: _step_back())
	if _haul.get("outAgain") != true and Trips.again(session.store):
		_button(h, "Send them again", func() -> void:
			_haul = {}
			_repeat(str(_picks[_tab])))
	elif _haul.get("outAgain") == true:
		_words(v, "They're already back out there.", 22)


## One of the six giants: never shown before it is landed (Kong, 2026-12-28).
func _giant(n: String) -> bool:
	for f: Dictionary in session.store.save["species"]:
		if str(f["name"]) == n:
			return f["habitat"] == "ancient_deep" and Js.num(f.get("sell_value")) == 0.0
	return false


## The hand's own record in the crew ({} when gone).
func _of(id: float) -> Dictionary:
	for c: Dictionary in Crew.live(session.store):
		if float(c["id"]) == id:
			return Crew.card(Js.num(c.get("card_id")))
	return {}


## The picture they wear: their skin's, when they have one on.
func _file(id: float, base: String) -> String:
	return Skins.filename_for(session.profile(), str(_of(id).get("slug", "")), base)


## A hand, large, in their own light (their rarity's, or their skin's).
func _crew(v: VBoxContainer, id: float, base: String, tall: float) -> void:
	var card: Dictionary = _of(id)
	var skin: Dictionary = Skins.by_id(Skins.equipped(session.profile()).get(str(card.get("slug", ""))))
	var h: float = get_viewport_rect().size.y * tall
	var p: TextureRect = Side.picture(v, Skipper.tex("card-arts/%s.webp" % _file(id, base).get_basename()), h, h * 1.25)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	Side.shine(p, Skins.tier_of(skin) if not skin.is_empty() else CrewHall.rare_name(card), false, true, Color(str(skin["color"])) if skin.has("color") and skin.get("chase", false) else null)
	if not skin.is_empty():
		ChaseFx.over(p, skin, true)


# ── What is pressed ───────────────────────────────────────────────────────────

func _send(id: float) -> void:
	var key: String = _picking
	var r: Variant = await session.act("deployTrawl", [key, id])
	session.persist()
	if _refused(r):
		Sound.slack()
	else:
		Sound.plip()
	_picking = ""
	_picks[_tab] = key
	_paint()


func _repeat(key: String) -> void:
	var r: Variant = await session.act("tripAgain", ["trawl", key])
	session.persist()
	if _refused(r):
		Sound.slack()
	else:
		Sound.plip()
	_paint()


func _collect(key: String) -> void:
	# Who it was, before the run is struck off.
	var who: Dictionary = {}
	for z: Dictionary in RulesApi.run(session.store, session.uid, "trawlState", [])["zones"]:
		if z["key"] == key and z["trawl"] != null:
			who = z["trawl"]["crew"]
	var r: Variant = await session.act("collectTrawl", [key])
	session.persist()
	if not _refused(r) and r is Dictionary:
		_haul = r
		_haul["id"] = Js.num(who.get("id"))
		_haul["filename"] = str(who.get("filename", ""))
		_picks[_tab] = key
		Sound.chest(str(r["bumper"]) in ["good", "bumper", "jackpot"])
	else:
		Sound.slack()
	_paint()
