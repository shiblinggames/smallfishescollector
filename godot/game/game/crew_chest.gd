class_name CrewChest
extends SideMenu
## THE CREW CHEST (Kong, 2026-10-06: "super easy to use? And looks good?"; no
## panel since 2026-12-28, game/side_menu.gd). The field: Raid items, Rods,
## Scrap, and what was lately moved. Items and rods show one side at a time, the
## chest or yours, each with its count, sorted three ways; raid items can be
## narrowed to what they do in a fight, or to what the other side has none of
## (Kong, 2026-12-28: "there will be so many things"). What is pressed stands
## large on the sea with how many are on each side, and Take or Put in. A second press on it, or
## a shift-press, moves without the button. What cannot move says why. Every
## move goes through the founder's game: Charter.chest_run ("crewChest").

const TABS: Array = [["items", "Raid items"], ["rods", "Rods"], ["scrap", "Scrap"], ["lately", "Lately"]]
const RARITY_IDX: Dictionary = { "common": 0.0, "uncommon": 1.0, "rare": 2.0, "epic": 3.0, "legendary": 4.0, "ancient": 4.0 }
const SOME: Array = [10, 100]
const SORTS: Array = [["best", "Rarest first"], ["new", "Newest first"], ["name", "A to Z"]]
## What a raid item is for, by its effects. One that does two things is under
## both.
const SHOWS: Array = [["all", "All"], ["damage", "Damage"], ["defense", "Defense"], ["ailments", "Ailments"], ["charge", "Charge"]]
const FOR: Dictionary = {
	"damage": ["boss_damage_mult", "nonboss_damage_mult", "crit_damage_mult", "ramp_damage_per_turn", "first_shot_mult", "crit_upgrade_chance", "crit_ramp_turns", "avenge_elite_mult", "ambush_each_phase", "dodge_pierce_chance", "pierce_crit"],
	"defense": ["incoming_damage_mult", "max_hp_mult", "lethal_save", "parry_chance", "first_blow_parry_chance", "max_hit_pct", "ward_pct", "lifesteal_pct"],
	"ailments": ["burn_chance", "freeze_chance", "weaken_on_hit", "corrode_on_hit", "feeble_on_hit", "afflicted_damage_mult", "crit_spread_chance"],
	"charge": ["start_charge_chance", "extra_start_charge_chance", "reload_charge_chance", "charge_on_hit_chance", "crit_strip_charge", "speed_roll_nav_pct"],
}

var _chest: Dictionary = {}
var _busy: bool = false
## Which side is shown, what kind, and how it is sorted.
var _side: String = "chest"
var _show: String = "all"
var _sort: String = "best"
## Where the picked one stood (its last copy gone, the next takes its place).
var _at: int = 0
var _rows: Dictionary = { "chest": [], "hold": [] }
## The large picture, and each side's word (a move flies to it).
var _pic: TextureRect = null
var _sides: Dictionary = {}


func _init() -> void:
	heading = "The crew chest"
	live = true
	out_word = "Close"
	_tab = "items"


func _ready() -> void:
	_chest = _view()
	super()
	# A crewmate's move reaches this game as a fresh save: shown at once.
	session.changed.connect(_on_changed)


func _view() -> Dictionary:
	return Js.obj(Js.obj(session.save.get("charter")).get("chest"))


func _on_changed() -> void:
	if _busy:
		return
	_chest = _view()
	_paint()


func close() -> void:
	if session.changed.is_connected(_on_changed):
		session.changed.disconnect(_on_changed)
	super()


func _tabs() -> Array:
	return TABS


func _place() -> String:
	return "/".join([_tab, _side, _show, _sort])


## The sides, the sort, and (raid items) what kind: kept over the list.
func _above() -> void:
	_sides.clear()
	if _tab != "items" and _tab != "rods":
		return
	for s: String in _rows:
		_rows[s] = _item_rows(s) if _tab == "items" else _rod_rows(s)
	var top: VBoxContainer = _field.pad(0)
	var line: HBoxContainer = HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(line)
	var h: HFlowContainer = _field.tabs(line, [["chest", "In the chest  %d" % _total("chest")], ["hold", "Yours  %d" % _total("hold")]], _side, func(k: Variant) -> void:
		_side = str(k)
		_at = 0
		_choose_none(), 27)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for w: Node in h.get_children():
		_sides[w.get_meta("key")] = w
	var now: int = 0
	for i: int in SORTS.size():
		if SORTS[i][0] == _sort:
			now = i
	var first: String = "Best first" if _tab == "rods" and _sort == "best" else str(SORTS[now][1])
	var sort: HFlowContainer = _field.tabs(line, [["", first]], null, func(_k: Variant) -> void:
		_sort = str(SORTS[(now + 1) % SORTS.size()][0])
		_choose_none(), 21)
	sort.custom_minimum_size.x = 150
	(sort.get_child(0) as Button).tooltip_text = "Press to sort another way"
	if _tab == "items":
		_field.gap(4, top)
		_field.tabs(top, SHOWS + [["lack", "You have none" if _side == "chest" else "Not in the chest"]] + ([["want", "Wanted"]] if _anyone_wants() else []), _show, func(k: Variant) -> void:
			_show = str(k)
			_at = 0
			_choose_none(), 21)
	_field.gap(6)


func _choose_none() -> void:
	_say("")
	_paint()


func _total(side: String) -> int:
	var n: int = 0
	for o: Dictionary in _rows[side]:
		n += int(o["n"])
	return n


func _opened() -> void:
	_at = 0


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	_pic = null
	match _tab:
		"items": _shown(box, v, "No raid items in it yet." if _side == "chest" else "You hold none. They come from raid and dive crates.")
		"rods": _shown(box, v, "No rods in it yet." if _side == "chest" else "No spare rods. The bamboo rod never leaves you.")
		"scrap": _scrap(box, v)
		"lately": _lately(box, v)


# ── What lies on each side ────────────────────────────────────────────────────

## One thing: { side, id, kind, name, tex, n (how many), spare (how many can
## move), why (it cannot), shine }.
func _item_rows(side: String) -> Array:
	var have: Dictionary = {}
	if side == "chest":
		for id: Variant in Js.obj(_chest.get("items")):
			have[str(id)] = int(Js.num(_chest["items"][id]))
	else:
		for x: Variant in Js.list(session.profile().get("raid_items")):
			have[str(x)] = int(have.get(str(x), 0)) + 1
	var mounted: Array = Js.list(session.profile().get("equipped_raid_items"))
	var out: Array = []
	for id: Variant in _sorted(have.keys(), side):
		var n: int = have[id]
		var spare: int = n - (1 if side == "hold" and mounted.has(id) else 0)
		out.append({ "side": side, "id": id, "kind": "item", "name": item_name(id), "tex": item_tex(id), "n": n, "spare": spare,
			"why": "It is mounted on your ship." if spare <= 0 else "", "short": "Mounted" if spare <= 0 else "", "shine": item_shine(id) })
	return out


## As the sort says; ties by name.
func _sorted(ids: Array, side: String) -> Array:
	var out: Array = ids.duplicate()
	var rank: Dictionary = {}
	for id: Variant in ids:
		var name: String = item_name(str(id)) if _tab == "items" else str(Rules.rod_by_id(str(id)).get("name", ""))
		var by: float = 0.0
		if _sort == "new":
			by = _when(str(id), name, side)
		elif _sort == "best":
			by = float(RARITY_IDX.get(str(Armory.item(str(id)).get("rarity", "")), 0.0)) if _tab == "items" else Js.num(Rules.rod_by_id(str(id)).get("tier"))
		rank[id] = [by, name]
	out.sort_custom(func(a: Variant, b: Variant) -> bool:
		if rank[a][0] != rank[b][0]:
			return rank[a][0] > rank[b][0]
		return rank[a][1] < rank[b][1])
	return out


## How new it is on that side: the chest by its log, your raid items by the
## order you came by them.
func _when(id: String, name: String, side: String) -> float:
	if side == "hold":
		return float(Js.list(session.profile().get("raid_items")).rfind(id)) if _tab == "items" else float(Js.obj(session.save.get("rodItems")).keys().find(id))
	var log: Array = Js.list(_chest.get("log"))
	for i: int in range(log.size() - 1, -1, -1):
		if log[i].get("verb") == "put" and _bare(str(log[i].get("what", ""))) == name:
			return float(i)
	return -1.0


## Does it belong to the kind shown?
func _fits(o: Dictionary) -> bool:
	if _tab != "items" or _show == "all":
		return true
	if _show == "want":
		return o["name"] != "" and not HomeWorks.wanted_by(session.store, "item:%s" % o["id"]).is_empty()
	if _show == "lack":
		return _count(_rows["hold" if _side == "chest" else "chest"], o["id"]) == 0
	var def: Dictionary = Armory.item(o["id"])
	if _show == "charge" and not Js.obj(def.get("activated")).is_empty():
		return true
	return Js.list(def.get("effects")).any(func(e: Dictionary) -> bool: return (FOR[_show] as Array).has(e.get("type")))


## Does a crewmate want anything (the Homestead's wanted list)?
func _anyone_wants() -> bool:
	var ch: Dictionary = Js.obj(session.save.get("charter"))
	return HomeWorks.has(session.store, "wanted") and Js.list(ch.get("members")).any(func(m: Dictionary) -> bool:
		return m.get("key") != ch.get("me") and not Js.list(m.get("wants")).is_empty())


## "Anna wants this", "Anna and Ben want this", or "".
func _wanted(o: Dictionary) -> String:
	var who: Array = HomeWorks.wanted_by(session.store, "%s:%s" % [o["kind"], o["id"]])
	return "" if who.is_empty() else "%s %s this" % [" and ".join(PackedStringArray(who)), "wants" if who.size() == 1 else "want"]


func _rod_req(rod: Dictionary) -> int:
	return int(Js.num(Js.obj(Js.obj(Rules.data().get("rodShop")).get(Js.key(float(rod["tier"])))).get("levelReq")))


func _rod_rows(side: String) -> Array:
	var p: Dictionary = session.profile()
	var lvl: int = Rules.level_from_xp(Js.num(p.get("fishing_xp")))
	var have: Dictionary = Js.obj(_chest.get("rods")) if side == "chest" else Js.obj(session.save.get("rodItems"))
	var out: Array = []
	for id: Variant in _sorted(have.keys(), side):
		var rod: Dictionary = Rules.rod_by_id(str(id))
		var n: int = int(Js.num(have[id]))
		if rod.is_empty() or str(id) == "bamboo" or n <= 0:
			continue
		var spare: int = n
		var why: String = ""
		var short: String = ""
		if side == "chest":
			var req: int = _rod_req(rod)
			if lvl < req:
				spare = 0
				why = "Reach Fishing %d to take it." % req
				short = "Fishing %d" % req
		elif rod.get("earnedOnly") == true:
			spare = 0
			why = "You earned it, so it stays with you."
			short = "Earned"
		elif Js.num(p.get("rod_tier")) == float(rod["tier"]):
			spare = n - 1
			if spare <= 0:
				why = "You are fishing with it. Switch rods first."
				short = "In your hand"
		out.append({ "side": side, "id": str(id), "kind": "rod", "name": str(rod["name"]), "tex": Skipper.tex(TackleRoom._rod_art(rod)), "n": n, "spare": spare,
			"why": why, "short": short, "shine": "", "tier": float(rod["tier"]) })
	return out


# ── Raid items and rods ───────────────────────────────────────────────────────

func _shown(box: VBoxContainer, v: VBoxContainer, none: String) -> void:
	var list: Array = (_rows[_side] as Array).filter(_fits)
	if list.is_empty():
		_says(box, none if (_rows[_side] as Array).is_empty() else "Nothing like that here.")
		_picture(v, Skipper.tex("metalcrateopen.png"), 0.44)
		_title(v, "Shared by the crew")
		_words(v, "Anything one of you puts in, any of you can take out.", 26)
		return
	var key: String = "%s/%s" % [_tab, _side]
	var ids: Array = list.map(func(o: Dictionary) -> String: return o["id"])
	if not ids.has(_picks.get(key, "")):
		_picks[key] = ids[mini(_at, ids.size() - 1)]
	var pick: String = _picks[key]
	_at = ids.find(pick)
	_field.gap(10, box)
	var g: GridContainer = _shelf(box, 3)
	for o: Dictionary in list:
		var on: bool = o["id"] == pick
		var sub: String = "Wanted" if _wanted(o) != "" else str(o["short"]) if o["short"] != "" else ("×%d" % o["n"] if o["n"] > 1 else "")
		var r: Side.Row = _thing(g, 172.0, on, o["tex"], o["name"], sub, o["shine"], func() -> void:
			if _busy:
				return
			var fast: bool = Input.is_key_pressed(KEY_SHIFT)
			if (on or fast) and int(o["spare"]) > 0:
				_move(o, int(o["spare"]) if fast else 1)
			elif not on:
				_picks[key] = o["id"]
				_choose_none())
		if int(o["spare"]) <= 0 and not on:
			(r.get_meta("pic") as Control).modulate.a = 0.5
	_large(v, list[_at])


func _count(list: Array, id: String) -> int:
	for o: Dictionary in list:
		if o["id"] == id:
			return o["n"]
	return 0


func _large(v: VBoxContainer, o: Dictionary) -> void:
	_pic = _picture(v, o["tex"], 0.36, o["shine"])
	_title(v, o["name"])
	if o["kind"] == "item":
		_does(v, o["id"], Forge.grade_of(session.profile(), o["id"]) if o["side"] == "hold" else 0)
	else:
		var each: Array = TackleRoom.effects(Rules.rod_by_id(o["id"]))
		if not each.is_empty():
			Side.numbers(v, each.slice(0, 4), 44)
	_field.gap(10, v)
	if _wanted(o) != "":
		_words(v, _wanted(o) + ".", 30, GOOD)
	_words(v, "%d in the chest, %d with you" % [_count(_rows["chest"], o["id"]), _count(_rows["hold"], o["id"])], 26)
	_field.gap(10, v)
	var verb: String = "Take" if o["side"] == "chest" else "Put in"
	if int(o["spare"]) <= 0:
		_words(v, o["why"], 26)
		return
	_button(v, "%s one" % verb if o["n"] > 1 else ("Take it" if o["side"] == "chest" else "Put it in"), func() -> void: _move(o, 1), _busy)
	if int(o["spare"]) > 1:
		_field.gap(6, v)
		_button(v, "%s all %d" % [verb, o["spare"]], func() -> void: _move(o, int(o["spare"])), _busy, true)


# ── Scrap ─────────────────────────────────────────────────────────────────────

func _scrap(box: VBoxContainer, v: VBoxContainer) -> void:
	var inside: int = int(Js.num(_chest.get("scrap")))
	var mine: int = int(Js.num(session.profile().get("forge_scrap")))
	_pic = _picture(v, Skipper.tex("forge_scrap.png"), 0.44)
	_title(v, "Forge scrap")
	Side.numbers(v, [[Js.thousands(inside), "In the chest"], [Js.thousands(mine), "With you"]], 64)
	_words(v, "The forge uses it to improve raid items. Break down spare ones there to make more.", 24)
	for part: Array in [["Take some out", "take", inside, "The chest holds none."], ["Put some in", "put", mine, "You have none."]]:
		_head(box, part[0])
		if part[2] <= 0:
			_says(box, part[3])
			continue
		var amounts: Array = SOME.filter(func(n: int) -> bool: return n < part[2]) + [part[2]]
		for n: int in amounts:
			_line(box, 84.0, false, Skipper.tex("forge_scrap.png"), Js.thousands(n), "All of it" if n == part[2] else "", "", func() -> void:
				if not _busy:
					_move({ "kind": "scrap", "id": "", "side": "chest" if part[1] == "take" else "hold", "name": "scrap" }, n))


# ── Lately ────────────────────────────────────────────────────────────────────

## Who moved what, newest first: the thing's own picture, and whose hands.
func _lately(box: VBoxContainer, v: VBoxContainer) -> void:
	var log: Array = Js.list(_chest.get("log")).duplicate()
	log.reverse()
	_picture(v, Skipper.tex("metalcrateopen.png"), 0.44)
	_title(v, "Shared by the crew")
	_words(v, "Anything one of you puts in, any of you can take out.", 26)
	if log.is_empty():
		_says(box, "Nothing has been moved yet.")
	for e: Dictionary in log:
		var what: String = str(e.get("what", ""))
		var r: Side.Row = Side.line(_field, box, 84.0, false, _tex_of(what), _named(what), "%s %s" % [e.get("by", "Somebody"), "put it in" if e.get("verb") == "put" else "took it"])
		r.focus_mode = Control.FOCUS_NONE
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE


## "scrap x25" reads "25 scrap", "War Drum x2" reads "War Drum ×2".
func _named(what: String) -> String:
	return "%s scrap" % what.substr(7) if what.begins_with("scrap x") else what.replace(" x", " ×")


static func _bare(what: String) -> String:
	var x: int = what.rfind(" x")
	return what.left(x) if x > 0 and what.substr(x + 2).is_valid_int() else what


## The log keeps names ("War Drum x2"): the picture that goes with one.
func _tex_of(what: String) -> Texture2D:
	var bare: String = _bare(what)
	for it: Dictionary in Rules.data()["raidItems"]:
		if str(it.get("name", "")) == bare:
			return item_tex(str(it["id"]))
	for rod: Dictionary in Rules.data()["rods"]:
		if str(rod["name"]) == bare:
			return Skipper.tex(TackleRoom._rod_art(rod))
	return Skipper.tex("forge_scrap.png")


# ── Moving things ─────────────────────────────────────────────────────────────

## Move `n` copies across in one action (the founder's game moves as many as it
## can and says how many); the picture slides to where it lies now.
func _move(o: Dictionary, n: int) -> void:
	if _busy:
		return
	_busy = true
	var verb: String = "take" if o["side"] == "chest" else "put"
	var from: Rect2 = _pic.get_global_rect() if _pic != null and is_instance_valid(_pic) else Rect2()
	var r: Variant = await session.act("crewChest", [verb, o["kind"], o["id"], float(maxi(1, n))])
	_busy = false
	if not is_inside_tree() or Motion.closing(self):
		return
	var d: Dictionary = r if r is Dictionary else {}
	_chest = Js.obj(d.get("chest", _view()))
	if not _refused(r):
		var moved: int = n if o["kind"] == "scrap" else int(Js.num(d.get("moved", 1.0)))
		var what: String = "%s scrap" % Js.thousands(moved) if o["kind"] == "scrap" else str(o["name"]) + (" ×%d" % moved if moved > 1 else "")
		_say("%s %s." % ["Took" if verb == "take" else "Put in", what], GOOD)
		Sound.plip()
	_refocus = true
	_paint()
	if not d.has("error") and o["kind"] != "scrap":
		_fly(o["tex"], from, "hold" if verb == "take" else "chest")


func _fly(tex: Texture2D, from: Rect2, side: String) -> void:
	await get_tree().process_frame
	var to: Variant = _sides.get(side)
	if from.size == Vector2.ZERO or not is_instance_valid(to):
		return
	var at: Rect2 = (to as Control).get_global_rect()
	var dest: Rect2 = Rect2(at.get_center() - Vector2(32, 32), Vector2(64, 64))
	var g: TextureRect = Side.picture(self, tex, 0.0)
	g.top_level = true
	g.size = from.size
	g.global_position = from.position
	var tw: Tween = g.create_tween().set_parallel()
	tw.tween_property(g, "global_position", dest.position, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(g, "size", dest.size, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(g, "modulate:a", 0.0, 0.12).set_delay(0.28)
	tw.chain().tween_callback(g.queue_free)
