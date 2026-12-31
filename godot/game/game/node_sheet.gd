class_name NodeSheet
extends SideMenu
## A STOP OF THE CAMPAIGN, OPENED (Godot port of app/(app)/sea/SeaNodeSheet.tsx
## with SeaStory's flow), with no panel (game/side_menu.gd): what is said and
## what there is to choose on the night field at the left; the boss, the item,
## the die or whatever it is about large on the sea, with its one button.
##
##   A STORY (or a berth's terms with a scene): the scene plays, and reading
##   it to the end is its clear (markStoryNodeRead, or claimScoutDebt when
##   its pay rides an earlier choice). A replay can be skipped.
##   ANYTHING ELSE with a scene plays it once a session as the intro, then
##   the sheet: the toll (milestone), the cache's two items, the call
##   (event), the bones (dice), the gate (DPS check), the muster, the class
##   pick, the yard's terms (berth), the spoils, or the puzzle.
##   A LOCKED stop that previews says what it is waiting on.
## Whatever cannot be taken back asks once, in place.
## Every action is the rules' (core/campaign.gd), through session.act.

signal done

static var _intro_seen: Dictionary = {}

## The pictures of the stops that have no face of their own (port_art/).
const PUZZLE_ART: Dictionary = { "beacon": "stop_beacon.png", "cipher": "stop_cipher.png", "mirror": "stop_mirror.png", "cargo": "stop_powder.png", "tumbler": "stop_lock.png" }

var sea: Sea
var node_id: String = ""
var _n: Dictionary = {}
var _st: String = "locked"
## Being asked about before it is done ("" for nothing).
var _armed: String = ""
## The bones thrown: { "r": the rules' answer, "o": the option }.
var _rolled: Dictionary = {}
## The softened sea behind it, hidden while a scene or a board plays.
var _soft: Control


func _init() -> void:
	night = true
	wide = 780.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.make()
	session = sea.session
	_n = Campaign.node(node_id)
	_st = str(sea._campaign.status.get(node_id, "locked"))
	# PREVIOUSLY (Kong, 2026-10-16): back to the campaign after a day or more
	# away, the last stop you finished and its line in the Captain's Log first.
	await _previously()
	var has_scene: bool = not Js.list(_n.get("scene")).is_empty()
	var t: String = str(_n["type"])
	if has_scene and (t == "story" or t == "berth") and _st != "locked":
		_play(false)
		return
	if has_scene and _st == "available" and not _intro_seen.has(node_id):
		_intro_seen[node_id] = true
		_play(true)
		return
	_open_sheet()


## The scene: as the read itself, or as the intro before the sheet.
func _play(intro: bool) -> void:
	var sc: StoryScene = StoryScene.new()
	sc.node = _n
	sc.allow_skip = _st == "cleared" and not intro
	sc.cta = "Go on" if intro else str(Js.obj(_n.get("detail")).get("ctaLabel", "Log it"))
	if _st == "cleared" and not intro:
		sc.cta = "Close"
	# THE REVEAL ON THE WATER (FinnReveal): played on the live sea, the
	# stage following each line's cue.
	var reveal: Variant = null
	var cinema: String = str(_n.get("cinema", ""))
	if cinema in ["finn_reveal", "finn_quiet"] and not intro:
		sc.stage_mode = true
		var fr: FinnReveal = FinnReveal.new()
		fr.sea = sea
		fr.kind = "quiet" if cinema == "finn_quiet" else "reveal"
		reveal = fr
	# A story beat on the live sea (StoryStage): Mira's arrival, Krust's ship.
	elif cinema.begins_with("stage_") and not intro:
		sc.stage_mode = true
		var st: StoryStage = StoryStage.new()
		st.sea = sea
		st.kind = cinema.trim_prefix("stage_")
		reveal = st
	if reveal != null:
		sea._world.add_child(reveal)
		# Before the scene is added: its first line comes up as it is.
		sc.line_shown.connect(func(i: int, l: Dictionary) -> void:
			reveal.under = sc.under
			reveal.over = sc.over
			reveal.cue_line(i, l))
	add_child(sc)
	var read: bool = await sc.finished
	if reveal != null:
		reveal.finish()
	if intro:
		_open_sheet()
		return
	if read and _st != "cleared":
		var r: Variant
		if _n.get("payoff") is Dictionary:
			r = await sea.session.act("claimScoutDebt", [node_id])
		else:
			r = await sea.session.act("markStoryNodeRead", [node_id])
		sea.session.persist()
		if r is Dictionary and (r as Dictionary).has("error"):
			sea._hud.toast(str(r["error"]))
		elif r is Dictionary:
			_paid(r)
	_close()


## What a clear paid, said on the sea.
func _paid(r: Dictionary) -> void:
	var bits: Array = []
	if Js.num(r.get("doubloonsDelta")) > 0.0:
		bits.append("+%s ⟡" % Js.thousands(float(r["doubloonsDelta"])))
	if Js.num(r.get("navXpDelta")) > 0.0:
		bits.append("+%s Navigation XP" % Js.thousands(float(r["navXpDelta"])))
	if not bits.is_empty():
		sea._hud.toast("  ·  ".join(PackedStringArray(bits)))
	var leg: Variant = r.get("unlockedLegendary")
	if leg is Dictionary:
		var lu: LegendaryUnlock = LegendaryUnlock.new()
		lu.crew = leg
		sea._hud_layer.add_child(lu)
	Sound.chest(true)


func close() -> void:
	if Motion.closing(self):
		return
	done.emit()
	super.close()


func _close() -> void:
	close()


func _unhandled_input(event: InputEvent) -> void:
	# A scene or a board over it has the keys.
	if _field != null and _field.visible:
		super._unhandled_input(event)


func _step_back() -> bool:
	if _armed == "":
		return super._step_back()
	_armed = ""
	_paint()
	return true


# ── The sheet ─────────────────────────────────────────────────────────────────

func _open_sheet() -> void:
	heading = str(_n["label"])
	super._ready()
	_soft = get_child(_right.get_index() - 1)


## Out of the way of a scene or a board, and back.
func _aside(on: bool) -> void:
	for c: Control in [_soft, _right, _field]:
		c.visible = not on


func _purses() -> Array:
	# Not over a throw: it would say how the die lands before it has.
	if not _rolled.is_empty() or _st == "locked" or _st == "cleared" or not str(_n["type"]) in ["milestone", "event", "dice", "dps_check", "spoils"]:
		return []
	return [["doubloons", _purse(), "%s ⟡"]]


func _purse() -> float:
	return Js.num(session.profile().get("doubloons"))


func _rest() -> Array:
	if _st == "locked" or _st == "cleared" and _n["type"] != "raid":
		return []
	return { "raid": [348, 318], "shop": [400, 306], "class_pick": [424, 324], "event": [404, 360], "dice": [318, 243], "spoils": [450, 342] }.get(str(_n["type"]), [])


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	var ch: Dictionary = Campaign.chapter_for(node_id)
	var num: String = str(ch.get("romanNumeral", ""))
	var det: Dictionary = Js.obj(_n.get("detail"))
	var top: VBoxContainer = _field.pad(10, box)
	Side.word(top, ("Chapter %s, %s" % [num, ch["title"]]) if num != "" else str(ch["title"]), 23, Side.soft(night), false, "read")
	Side.word(top, str(_n.get("flavor", "")), 26, Side.ink(night), false, "read", true)
	_field.gap(16, box)
	if _n["type"] == "raid" and _st != "locked":
		_raid(box, v)
		_story(box, det)
		return
	if _st == "locked":
		_story(box, det)
		_locked(v)
		return
	if _st == "cleared":
		_field.gap(10, box)
		# The web's name for the yard.
		_says(box, str(det.get("summary", _n.get("bridge", ""))).replace("in Manage Ship", "at the Gunwharf"))
		_cleared(v)
		return
	match str(_n["type"]):
		"milestone":
			_story(box, det)
			_toll(v)
		"shop":
			_cache(box, v)
			_story(box, det)
		"event":
			_event(box, v)
			_story(box, det)
		"dice": _dice(box, v)
		# The gate and the yard's plans say their terms at the right, in the
		# game's own numbers; the words of the web's data say others.
		"dps_check": _gate(v)
		"berth": _berth(v)
		"muster": _muster(box, v)
		"class_pick": _class_pick(box, v)
		"spoils": _spoils(box, v)
		"puzzle":
			_story(box, det)
			_puzzle(v)


func _story(box: VBoxContainer, det: Dictionary) -> void:
	if str(det.get("description", "")) != "":
		_field.gap(24, box)
		_says(box, str(det["description"]))


## What the stop is about, large on the sea.
func _show(v: Control, tex: Texture2D, tall: float = 0.44, shine: String = "") -> TextureRect:
	var p: TextureRect = Side.picture(v, tex, get_viewport_rect().size.y * tall, get_viewport_rect().size.x - wide - 130.0)
	if shine == "":
		Side.shine(p, "rare", false, false, LAMP)
	else:
		Side.shine(p, shine, false, true)
	return p


func _face() -> Texture2D:
	return face_of(_n)


## The picture a stop has (the Captain's Log shows it too).
static func face_of(n: Dictionary) -> Texture2D:
	match str(n["type"]):
		"puzzle": return Skipper.tex(PUZZLE_ART[str(Js.nz(Js.obj(n["puzzle"]).get("kind"), "beacon"))])
		"dps_check": return Skipper.tex("stop_gate.png")
		"dice": return Skipper.tex("stop_die.png")
		"muster": return Skipper.tex("stop_slate.png")
		"class_pick": return Skipper.tex("class_refit.png")
		"berth": return Skipper.tex("refit_armory.png" if n.get("armory") != null else "refit_berth.png")
	return Skipper.tex(str(n.get("image", "raidlog.png")).trim_prefix("/"))


func _locked(v: VBoxContainer) -> void:
	_show(v, _face()).self_modulate = Color(0.45, 0.5, 0.56)
	_title(v, "Not yet")
	for o: Dictionary in sea._campaign.view["views"]:
		if o["node"]["id"] == node_id:
			_words(v, str(o.get("lockReason", "")), 26)


func _cleared(v: VBoxContainer) -> void:
	var choice: Variant = Js.obj(sea._campaign.view.get("raidNodeChoices")).get(node_id)
	# A cache and a class are kept where they are used, not with the stop.
	if choice == null and _n["type"] == "shop":
		var held: Array = Js.list(_n["choice"]["items"]).filter(func(id: Variant) -> bool: return Js.list(session.profile().get("raid_items")).has(id))
		choice = held[0] if held.size() == 1 else null
	if _n["type"] == "class_pick":
		var cls: Variant = Js.obj(session.profile().get("ship_classes")).get(_n["classPick"]["chapterId"])
		if cls != null and not GunwharfSheet._class(cls).is_empty():
			_show(v, GunwharfSheet._class_tex(cls))
			_title(v, str(GunwharfSheet._class(cls)["name"]))
			_words(v, "Who you chose to be.", 26)
			return
	var item: bool = choice != null and not Armory.item(str(choice)).is_empty()
	if item:
		_show(v, SideMenu.item_tex(str(choice)), 0.38, SideMenu.item_shine(str(choice)))
	else:
		_show(v, _face())
	_title(v, _choice_label(str(choice)) if choice != null else "Done")
	if choice != null:
		_words(v, "What you took." if item else "What you chose.", 26)
	if not Js.list(_n.get("scene")).is_empty():
		_field.gap(14, v)
		_button(v, "Read the scene again", _replay, false, true)


func _replay() -> void:
	_aside(true)
	var sc: StoryScene = StoryScene.new()
	sc.node = _n
	sc.allow_skip = true
	sc.cta = "Close"
	add_child(sc)
	await sc.finished
	_aside(false)


func _choice_label(id: String) -> String:
	for c: Dictionary in Js.list(Js.obj(_n.get("event")).get("choices")) + Js.list(Js.obj(_n.get("dice")).get("options")):
		if c["id"] == id:
			return str(c["label"])
	if not Armory.item(id).is_empty():
		return SideMenu.item_name(id)
	return {"paid": "Paid the toll", "passed": "Blew the gate"}.get(id, id)


## Run an action; on a refusal say why and keep the sheet; otherwise refresh
## the water and `then` the result.
func _act(op: String, args: Array, then: Callable) -> void:
	var r: Variant = await sea.session.act(op, args)
	sea.session.persist()
	if r is Dictionary and (r as Dictionary).has("error"):
		_say(str(r["error"]))
		Rumble.tap(10)
		_paint()
		return
	sea._campaign.refresh()
	sea._hud.refresh()
	then.call(r)


func _cleared_now(r: Variant) -> void:
	if r is Dictionary:
		_paid(r)
	_close()


## ASKED ONCE, IN PLACE: the button first, then what it means and yes or not yet.
func _asks(v: VBoxContainer, key: String, t: String, sure: String, yes: String, go: Callable) -> void:
	_field.gap(12, v)
	if _armed != key:
		_button(v, t, func() -> void:
			_armed = key
			_paint())
		return
	_words(v, sure, 24)
	var h: HBoxContainer = _row(v)
	_button(h, yes, func() -> void:
		_armed = ""
		go.call())
	_button(h, "Not yet", func() -> void:
		_armed = ""
		_paint(), false, true)


func _choose(key: Variant) -> void:
	_armed = ""
	super._choose(key)


# ── The raid ──────────────────────────────────────────────────────────────────

## Someone or something to look at, not to press: a picture, a name, a few
## words. `shine`: how rare, as light; `on`: on a picked row's light slip.
static func small(parent: Node, tex: Texture2D, w: float, h: float, name: String, sub: String, shine: String = "", on: bool = false) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.custom_minimum_size = Vector2(w, 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 1)
	parent.add_child(v)
	var p: TextureRect = Side.picture(v, tex, h, w)
	if shine != "":
		Side.shine(p, shine, on)
	for o: Array in [[sub, 24, Side.ink(not on), "title"], [name, 19, Side.soft(not on), "read"]] if sub.ends_with("%") else [[name, 21, Side.ink(not on), "title"], [sub, 19, Side.soft(not on), "read"]]:
		if o[0] != "":
			var l: Label = Side.word(v, o[0], o[1], o[2], false, o[3], true)
			l.custom_minimum_size.x = w
			# Small enough that its longest word is never broken.
			var px: int = o[1]
			for one: String in str(o[0]).split(" "):
				while px > 14 and l.get_theme_font("font").get_string_size(one, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w - 2.0:
					px -= 1
			l.add_theme_font_size_override("font_size", px)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.add_theme_constant_override("line_spacing", -5)
	return v


## A thing out of a boss's crate: its picture (a hull's skin shows on a
## Man-o-War) and how rare, as light.
static func loot(id: String) -> Array:
	if not Armory.item(id).is_empty():
		return [SideMenu.item_tex(id), SideMenu.item_shine(id)]
	for sk: Dictionary in Js.list(Rules.data().get("shipSkins")):
		if sk["id"] == id:
			return [Skipper.tex(str(Js.obj(sk.get("imageByTier")).get("6", sk.get("image", ""))).trim_prefix("/")), "rare"]
	var hat: Dictionary = Rules.hat_drop(id)
	return [Skipper.tex(hat["restImageUrl"]), "rare"] if not hat.is_empty() else [null, ""]


## Who waits, who sails with them, what the crate can hold, how you have done,
## and Normal or the Challenge (the harder run, open once this is beaten).
func _raid(box: VBoxContainer, v: VBoxContainer) -> void:
	var rid: String = str(_n["raidId"])
	var raid: Dictionary = Battle.raid_def(rid)
	var foes: Dictionary = Js.obj(raid.get("enemies"))
	var of: int = int(Battle.fight_at(raid, 0)["of"])
	# The run, in the order they come, each once with how many.
	var many: Dictionary = {}
	for i: int in of:
		var e: String = str(Battle.fight_at(raid, i)["enemyId"])
		many[e] = int(many.get(e, 0)) + 1
	many.erase(raid.get("bossId"))
	if not many.is_empty():
		_head(box, "Before the boss")
		var g: GridContainer = _shelf(box, 4)
		for e: String in many:
			small(g, _portrait(foes[e]), 144.0, 104.0, str(foes[e]["name"]), "×%d" % many[e] if many[e] > 1 else "")
	var got: Array = Js.list(Js.obj(Rules.data()["raids"].get(rid)).get("loot")).filter(func(o: Dictionary) -> bool: return loot(str(o["id"]))[0] != null)
	if not got.is_empty():
		_field.gap(14, box)
		_head(box, "The crate may hold")
		var g2: GridContainer = _shelf(box, 4)
		var after: Array = HomeWorks.hunts(session.store, session.uid, rid)
		for o: Dictionary in got:
			var it: Dictionary = Armory.item(str(o["id"]))
			_prize_tile(g2, 152.0, 100.0, str(o["id"]), str(o.get("label", it.get("name", ""))), "You're after this" if after.has(o["id"]) else str(it.get("rarity", "")).capitalize() if not it.is_empty() else "Hat" if str(o["id"]).begins_with("hat:") else "Ship paint")
	# On the sea: the boss.
	var boss: Dictionary = Js.obj(foes.get(raid.get("bossId")))
	var who: String = str(boss.get("name", _n["label"]))
	if not _prize_shown(v, 0.3, who):
		_show(v, _portrait(boss), 0.46)
		_title(v, who)
	var times: int = session.store.clear_count(session.uid, rid)
	var each: Array = [[str(of), "fight" if of == 1 else "fights, back to back"]]
	if times > 0:
		each.append([str(times), "time beaten" if times == 1 else "times beaten"])
		var best: Variant = Js.obj(Js.obj(sea._campaign.view.get("raidRecords")).get(rid)).get("yourBestMs")
		if best != null:
			each.append([_clock(float(best)), "your best"])
	if _prize == "":
		Side.numbers(v, each, 46)
	_field.gap(14, v)
	var ch: Dictionary = {}
	for n: Dictionary in Campaign.nodes():
		if Js.obj(n.get("sideBranch")).get("parentId") == node_id and n["type"] == "raid":
			ch = n
	var h: HBoxContainer = _row(v)
	_button(h, "Set sail" if _st != "cleared" else "Take them on again", func() -> void: _sail(rid))
	if ch.is_empty():
		return
	var shut: bool = str(sea._campaign.status.get(ch["id"], "locked")) == "locked"
	_button(h, "Challenge", func() -> void: _sail(str(ch["raidId"])), shut, true)
	_words(v, "Beat the raid once to open the Challenge." if shut else "The Challenge is harder, and its crate is twice as likely to hold something good.", 21)


static func _portrait(e: Dictionary) -> Texture2D:
	return Skipper.tex(str(e.get("portrait", e.get("image", ""))).trim_prefix("/"))


func _sail(raid: String) -> void:
	_close()
	sea.start_battle(raid, node_id)


static func _clock(ms: float) -> String:
	var s2: int = int(ms / 1000.0)
	return "%d:%02d" % [s2 / 60, s2 % 60]


# ── Each kind of stop ─────────────────────────────────────────────────────────

func _toll(v: VBoxContainer) -> void:
	var amt: float = float(_n["milestone"]["amount"])
	_show(v, _face())
	_title(v, "%s ⟡" % Js.thousands(amt))
	_words(v, "Paid once, and the way through stays open.", 26)
	_field.gap(12, v)
	_button(v, "Pay them", func() -> void:
		_act("claimMilestoneNode", [node_id], func(_r: Variant) -> void:
			Sound.chest(true)
			sea._hud.toast("Paid. The way through is open.")
			_close()), _purse() < amt)
	if _purse() < amt:
		Side.climb(v, "Your purse", _purse(), amt, " ⟡")


func _cache(box: VBoxContainer, v: VBoxContainer) -> void:
	var ids: Array = _n["choice"]["items"]
	var pick: String = str(_picked(ids, ids[0]))
	_head(box, "Take one. The other stays.")
	var g: GridContainer = _shelf(box, 2)
	for id: Variant in ids:
		_thing(g, 210.0, id == pick, SideMenu.item_tex(str(id)), SideMenu.item_name(str(id)), "", SideMenu.item_shine(str(id)), func() -> void: _choose(id))
	_show(v, SideMenu.item_tex(pick), 0.34, SideMenu.item_shine(pick))
	_title(v, SideMenu.item_name(pick))
	_does(v, pick, 0)
	if Js.list(session.profile().get("raid_items")).has(pick):
		_words(v, "You already have one.", 22)
	_asks(v, pick, "Take it", "The other goes back under the counter for good.", "Take the %s" % SideMenu.item_name(pick), func() -> void:
		_act("claimQuartermasterChoice", [node_id, pick], func(_r: Variant) -> void:
			Sound.chest(true)
			sea._hud.toast("%s is yours." % SideMenu.item_name(pick))
			_close()))


## What an outcome pays, as large numbers: [[figure, words], ...].
func _pays(oc: Dictionary, words: String = "") -> Array:
	var out: Array = []
	var d: float = Js.num(oc.get("doubloons", oc.get("amount") if oc.get("type") == "doubloons" else 0))
	if d != 0.0:
		out.append(["%s%s ⟡" % ["+" if d > 0.0 else "−", Js.thousands(absf(d))], words if words != "" else "doubloons"] + (["", null, Side.HURTS_LIT] if d < 0.0 else []))
	var x: float = Js.num(oc.get("navXp", oc.get("amount") if oc.get("type") == "navXp" else 0))
	if x != 0.0:
		out.append(["+%s" % Js.thousands(x), "Navigation XP" + (", " + words if words != "" else "")])
	return out


func _event(box: VBoxContainer, v: VBoxContainer) -> void:
	var all: Array = _n["event"]["choices"]
	var pick: Variant = _picked(all.map(func(o: Dictionary) -> Variant: return o["id"]), all[0]["id"])
	_head(box, "Make the call")
	for c: Dictionary in all:
		var p: Array = _pays(c["outcome"])
		_line(box, 70.0, c["id"] == pick, null, str(c["label"]), "", str(p[0][0]) + (" XP" if p[0][1] == "Navigation XP" else "") if not p.is_empty() else "Nothing", func() -> void: _choose(c["id"]))
		if c["id"] != pick:
			continue
		_show(v, _face(), 0.4)
		_title(v, str(c["label"]))
		if p.is_empty():
			_words(v, "It pays nothing today.", 26)
		else:
			Side.numbers(v, p)
		_words(v, str(c.get("description", "")), 23)
		_asks(v, str(pick), "Make this call", "You only make it once.", str(c["label"]), func() -> void:
			_act("pickRaidEventChoice", [node_id, pick], func(r: Variant) -> void:
				var paid: Dictionary = {}
				if Js.num(r.get("newExpeditionXp")) > 0.0:
					paid["navXpDelta"] = c["outcome"]["amount"]
				if c["outcome"]["type"] == "doubloons":
					paid["doubloonsDelta"] = c["outcome"]["amount"]
				_cleared_now(paid)))


func _dice(box: VBoxContainer, v: VBoxContainer) -> void:
	var d: Dictionary = _n["dice"]
	if not _rolled.is_empty():
		_says(box, str(_rolled["o"]["description"]))
		_roll_show(v)
		return
	var nav: int = Loadout.nav_level_from_xp(Js.num(session.profile().get("expedition_xp")))
	var bonus: int = mini(int(d["maxBonus"]), int(floor(nav / float(d["bonusPerLevels"]))))
	var all: Array = d["options"]
	var pick: Variant = _picked(all.map(func(o: Dictionary) -> Variant: return o["id"]), all[0]["id"])
	_head(box, "One throw. What do you try?")
	for o: Dictionary in all:
		var odds: int = clampi(21 - (int(o["dc"]) - bonus), 0, 20) * 5
		_line(box, 70.0, o["id"] == pick, null, str(o["label"]), "", "%d%%" % odds, func() -> void: _choose(o["id"]))
		if o["id"] != pick:
			continue
		_show(v, _face(), 0.27)
		_title(v, str(o["label"]))
		_words(v, str(o.get("description", "")), 23)
		Side.numbers(v, [["%d%%" % odds, "to win"], ["%d" % maxi(1, int(o["dc"]) - bonus), "or higher on a d20"]], 50)
		# What winning gives in blue, what a miss costs in red.
		var miss: Array = _pays(o["miss"], "if you miss")
		var win: Array = _pays(o["win"], "if you win").map(func(w: Array) -> Array: return w.slice(0, 2) + ["", null, Side.HELPS_LIT])
		Side.numbers(v, win + (miss if not miss.is_empty() else [["Nothing", "if you miss"]]), 34)
		_field.gap(12, v)
		var need: float = Js.num(o.get("requiresDoubloons"))
		_button(v, "Throw the bones", func() -> void:
			_act("rollDiceNode", [node_id, pick], func(r: Variant) -> void:
				_rolled = { "r": r, "o": o }
				_say("")
				_paint()), need > _purse())
		if need > _purse():
			_words(v, "You need %s ⟡ aboard to risk it." % Js.thousands(need), 22)
	_field.gap(10, box)
	_says(box, "Your Navigation is worth +%d on the throw." % bonus)


## The throw: the die tumbles onto the rules' roll.
func _roll_show(v: VBoxContainer) -> void:
	var r: Dictionary = _rolled["r"]
	var o: Dictionary = _rolled["o"]
	var won: bool = r["success"]
	var die: DiceFace = DiceFace.new()
	die.custom_minimum_size = Vector2(0, 300)
	die.final = int(r["roll"])
	v.add_child(die)
	# Its words keep their room while it tumbles, so it lands where it stood.
	var after: VBoxContainer = VBoxContainer.new()
	after.add_theme_constant_override("separation", 6)
	after.modulate.a = 0.0
	v.add_child(after)
	_title(after, "Won" if won else "Missed")
	_words(after, "%d and %d for your Navigation makes %d." % [int(r["roll"]), int(r["bonus"]), int(r["total"])], 24)
	_words(after, str(o.get("winText" if won else "missText", "")), 24)
	var p: Array = _pays({ "doubloons": r["doubloonsDelta"], "navXp": r["navXpDelta"] })
	if not p.is_empty():
		Side.numbers(after, p)
	_field.gap(12, after)
	var b: Side.Tag = _button(after, "Sail on", _close)
	b.disabled = true
	await die.landed
	if not is_instance_valid(after) or Motion.closing(self):
		return
	b.disabled = false
	Motion.ease_fade(after.create_tween(), after, "modulate:a", 1.0, 0.25)
	if won:
		Sound.perfect()
	else:
		Sound.slack()


func _gate(v: VBoxContainer) -> void:
	var dc: Dictionary = _n["dpsCheck"]
	var pv: Dictionary = RulesApi.run(session.store, session.uid, "getDpsCheckPreview", [node_id])
	var pc: float = float(pv["passChance"])
	var cost: float = float(dc["payCost"])
	var mult: float = float(pv["mult"])
	_show(v, _face(), 0.4)
	_title(v, "One shot at it")
	Side.numbers(v, [["%d to %d" % [int(floor(float(pv["rangeMin"]) * mult)), int(floor(float(pv["rangeMax"]) * mult))], "your straight hit"], ["%d" % int(dc["threshold"]), "breaks the gate"], ["%d%%" % int(pc), "your chance"]], 48)
	_words(v, "Miss and it costs you nothing, but you wake back at the Gunwharf.", 23)
	_field.gap(12, v)
	var h: HBoxContainer = _row(v)
	_button(h, "Fire", func() -> void:
		_act("resolveDpsCheck", [node_id, "shot"], func(r: Variant) -> void:
			Sound.cannon(true)
			if r["outcome"] == "passed":
				sea._hud.toast("%d damage. The gate blows open." % int(r["damage"]))
				_close()
			else:
				sea._hud.toast("%d damage. The gate holds, and so do their guns." % int(r["damage"]))
				_close()
				sea.warp_to_gunwharf()))
	_button(h, "Pay %s ⟡ to pass" % Js.thousands(cost), func() -> void:
		_act("resolveDpsCheck", [node_id, "pay"], func(_r: Variant) -> void:
			sea._hud.toast("Paid. They wave you through.")
			_close()), _purse() < cost, true)


func _muster(box: VBoxContainer, v: VBoxContainer) -> void:
	var rep: Dictionary = Campaign.muster_report(_n["muster"], Campaign.muster_party(session.store, session.uid))
	var rows: Array = rep["rows"]
	_head(box, "What Kat checks")
	var list: VBoxContainer = _field.pad(16, box)
	for row: Dictionary in rows:
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 18)
		list.add_child(h)
		var m: Mark = Mark.new()
		m.ok = row["ok"]
		h.add_child(m)
		var t: VBoxContainer = VBoxContainer.new()
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_theme_constant_override("separation", 1)
		h.add_child(t)
		Side.word(t, str(row["label"]), 26, Side.ink(night), false, "title", true)
		if not (row["met"] as Array).is_empty():
			Side.word(t, ", ".join(PackedStringArray(row["met"])), 21, Side.soft(night), false, "read", true)
	_show(v, _face(), 0.4)
	_title(v, "%d of %d" % [rows.filter(func(o: Dictionary) -> bool: return o["ok"]).size(), rows.size()])
	if rep["passed"]:
		_words(v, "Everyone is fit to sail.", 26)
		_field.gap(12, v)
		_button(v, "Muster the crew", func() -> void:
			_act("standForMuster", [node_id], func(_r: Variant) -> void:
				sea._hud.toast("Kat nods. Everyone's ready.")
				_close()))
	else:
		_words(v, "Kat shakes her head. Change who is aboard at the Gunwharf and come back.", 26)


func _class_pick(box: VBoxContainer, v: VBoxContainer) -> void:
	var picks: Dictionary = Js.obj(session.profile().get("ship_classes"))
	var opts: Array = Campaign.offered_classes(picks) if CaptainClass.on() else (Js.list(_n["classPick"].get("options")) if _n["classPick"].get("options") != null else Campaign.offered_classes(picks))
	var first: bool = CaptainClass.normalize(picks).is_empty()
	var pick: Variant = _picked(opts, opts[0])
	_head(box, "Who are you?" if first else "What do you add?")
	for id: Variant in opts:
		var o: Dictionary = GunwharfSheet._class(id)
		_line(box, 116.0, id == pick, GunwharfSheet._class_tex(id), str(o["name"]), str(o.get("tagline", "")), "", func() -> void: _choose(id))
	var c: Dictionary = GunwharfSheet._class(pick)
	_show(v, GunwharfSheet._class_tex(pick), 0.36)
	_title(v, str(c["name"]))
	for b: Dictionary in Js.list(c.get("bullets")):
		_words(v, str(b["label"]).trim_suffix(".") + ".", 25, Side.ink(true) if b["positive"] else BAD)
	_asks(v, str(pick), "Choose %s" % c["name"], "It sails with you on every raid. A refit can change it later.", "Sail as the %s" % c["name"] if first else "Take %s" % c["name"], func() -> void:
		_act("pickShipClass", [node_id, pick], func(_r: Variant) -> void:
			Sound.horn()
			sea._hud.toast(("You sail as the %s." if first else "%s: yours.") % c["name"])
			_close()))


func _berth(v: VBoxContainer) -> void:
	var armory: bool = _n.get("armory") != null
	_show(v, _face())
	_title(v, "One more item mount" if armory else "One more crew berth")
	Side.numbers(v, [["6th", "raid item on your ship" if armory else "hand aboard"], ["%s ⟡" % Js.thousands(Js.num(Js.obj(_n.get("armory" if armory else "berth")).get("price"))), "once, for good"]], 46)
	_words(v, "Taking the plans costs nothing. The Gunwharf does the work whenever you have the coin.", 23)
	_field.gap(12, v)
	_button(v, "Take the plans", func() -> void:
		_act("markStoryNodeRead", [node_id], func(_r: Variant) -> void: _close()))


func _spoils(box: VBoxContainer, v: VBoxContainer) -> void:
	var p: Dictionary = session.profile()
	var free: Variant = p.get("finn_spoil_free")
	var price: float = Campaign.SPOILS_PRICE
	var all: Array = [["fishing", "The Deep Reel", "stop_reel.png", "A second special slot on your rod. Only The Primeval Eye fits in it."], ["nav", "The Sixth Mount", "refit_armory.png", "Room for one more raid item on your ship. Only The Primeval Maw fits there."]]
	var pick: String = str(_picked(["fishing", "nav"], "fishing"))
	_head(box, "The first is yours for nothing" if free == null else "The other one has a price")
	var g: GridContainer = _shelf(box, 2)
	for o: Array in all:
		var have: bool = free == o[0] or p.get("finn_spoil_paid") == o[0]
		_thing(g, 220.0, o[0] == pick, Skipper.tex(o[2]), o[1], "Yours" if have else "", "", func() -> void: _choose(o[0]))
		if o[0] != pick:
			continue
		_show(v, Skipper.tex(o[2]), 0.38, "legendary")
		_title(v, o[1])
		_words(v, o[3], 25)
		if have:
			_words(v, "It is yours.", 26, GOOD)
			continue
		var get_it: Callable = func() -> void:
			_act("chooseSpoil" if free == null else "buySpoil", [pick], func(r: Variant) -> void:
				if r is Dictionary and r.get("ok") == false:
					_say(str(r.get("error", "")))
				else:
					Sound.chest(true)
				_paint())
		if free == null:
			_asks(v, pick, "Take it", "The other will cost %s ⟡." % Js.thousands(price), "Take %s" % o[1], get_it)
		else:
			_field.gap(12, v)
			_button(v, "Buy it for %s ⟡" % Js.thousands(price), get_it, _purse() < price)
			if _purse() < price:
				Side.climb(v, "Your purse", _purse(), price, " ⟡")
	_field.gap(14, box)
	_says(box, "Neither comes with the piece that fits it. Only Finn ever drops those.")


func _puzzle(v: VBoxContainer) -> void:
	var pz: Dictionary = _n["puzzle"]
	_show(v, _face())
	_title(v, "+%s" % Js.thousands(Js.num(pz.get("rewardNavXp"))))
	_words(v, "Navigation XP for cracking it. It costs nothing to try.", 26)
	_field.gap(12, v)
	_button(v, "Crack it", func() -> void:
		var board: PuzzleBoard = PuzzleBoard.make(pz)
		if board == null:
			_say("This board isn't in this build yet.")
			_paint()
			return
		_aside(true)
		board.session = session
		add_child(board)
		var solved: bool = await board.finished
		if not solved:
			_aside(false)
			return
		_act("solvePuzzleNode", [node_id], func(_r: Variant) -> void:
			_cleared_now({ "navXpDelta": pz.get("rewardNavXp", 0) })))


## A tick or a cross, in two brush strokes.
class Mark:
	extends Control
	var ok: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(34, 34)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Color = SideMenu.GOOD if ok else SideMenu.BAD
		if ok:
			draw_colored_polygon(PackedVector2Array([Vector2(3, 17), Vector2(8, 14), Vector2(14, 23), Vector2(29, 4), Vector2(33, 7), Vector2(15, 31)]), c)
		else:
			draw_colored_polygon(PackedVector2Array([Vector2(5, 7), Vector2(9, 4), Vector2(30, 27), Vector2(26, 31)]), c)
			draw_colored_polygon(PackedVector2Array([Vector2(27, 4), Vector2(31, 8), Vector2(9, 30), Vector2(4, 27)]), c)


## A d20 tumbling to its face.
class DiceFace:
	extends Control
	signal landed
	## How large the painted die stands, and where on it its number goes.
	const PX: float = 236.0
	const FACE: Vector2 = Vector2(0, 8)
	## Loaded here: a picture first loaded inside _draw comes out white.
	var die: Texture2D = Skipper.tex("stop_die.png")
	var final: int = 20
	var _shown: int = 1
	var _t: float = 0.0
	var _done: bool = false

	func _process(delta: float) -> void:
		_t += delta
		if not _done:
			if fmod(_t, 0.07) < delta:
				_shown = randi_range(1, 20)
				if randf() < 0.3:
					Sound.plip()
			if _t > 1.3:
				_shown = final
				_done = true
				Rumble.tap(16)
				landed.emit()
				# Landed: draw the final face once more and stop; it is still.
				set_process(false)
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size / 2.0
		var spin: float = 0.0 if _done else _t * 9.0
		var bounce: float = 0.0 if _done else absf(sin(_t * 7.0)) * -26.0 * (1.0 - _t / 1.3)
		var pts: PackedVector2Array = PackedVector2Array()
		for k: int in 6:
			pts.append(c + Vector2(0, bounce) + Vector2.from_angle(spin + TAU * k / 6.0 - PI / 2.0) * 78.0)
		var at: Vector2 = c + Vector2(0, bounce)
		if die != null:
			# The painted die, its number on the face that looks at you.
			draw_set_transform(at, spin)
			draw_texture_rect(die, Rect2(Vector2(-PX, -PX) / 2.0, Vector2(PX, PX)), false)
			draw_set_transform(Vector2.ZERO)
			c += FACE
		else:
			draw_colored_polygon(pts, Color(0.92, 0.88, 0.8))
		var f: Font = Kit.font("cinzel", 800)
		var s: String = str(_shown)
		var sz: Vector2 = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 54)
		draw_string(f, c + Vector2(-sz.x / 2.0, bounce + 19), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 54, Color(0.2, 0.12, 0.06) if _shown != 20 else Color(0.75, 0.5, 0.1))


## The story so far, when it has been a while: the last stop cleared, its
## Captain's Log line, over the water; any press goes on. Kept per captain.
func _previously() -> void:
	var key: String = "campaign_seen:%s" % sea.session.uid
	var last: float = float(Prefs.get_value(key, 0.0))
	var now: float = Time.get_unix_time_from_system()
	Prefs.set_value(key, now)
	if last <= 0.0 or now - last < 20.0 * 3600.0:
		return
	var done: Dictionary = {}
	for n: Dictionary in Rules.data()["campaign"]["nodes"]:
		if str(sea._campaign.status.get(n["id"], "")) == "cleared" and str(n.get("bridge", "")) != "":
			done = n
	if done.is_empty():
		return
	var card: TitleCard = TitleCard.new()
	card.eyebrow = "Previously"
	card.title = str(done.get("label", ""))
	card.subtitle = str(done["bridge"])
	add_child(card)
	await card.finished
