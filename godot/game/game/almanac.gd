class_name Almanac
extends SideMenu
## THE ALMANAC: the Locker's Log, a page of its own with no panel
## (game/side_menu.gd, the fishing side's cream). What you have met is pictures
## in the field; the one picked stands large on the sea with your record of it.
## Fish (by water, each with its prestige, or in eight other orders), Goldens,
## Giants (the Long Vigil and the release), Sightings, Stories, Pets and Stats.
## What has not been met is only its shape; a giant not landed is a question
## mark, never its shape. It reads the save again each time it opens and after
## a claim or a prestige; the Locker stamps it read when it is left, so what is
## new stays marked for the whole visit. closed: leave to the sea; back: the
## Locker's other pages.

signal back

const LockerCrates = preload("res://game/locker_crates.gd")
const ZONES: Array = [["shallows", "The Shallows"], ["open_waters", "Open Waters"], ["deep", "The Deep"], ["abyss", "The Abyss"], ["ancient_deep", "The Ancient Deep"]]
const RARITY_NAMES: Array[String] = ["Common", "Uncommon", "Rare", "Epic", "Legendary"]
const VIEWS: Array = [["water", "By water"], ["new", "New"], ["missing", "Missing"], ["trophies", "Trophies"], ["count", "Most caught"], ["size", "Biggest"], ["worth", "Worth most"], ["rarity", "Rarest"], ["date", "Newest"]]
const FRAME: Array[String] = ["", "Rope and driftwood", "Iron banding", "Verdigris brass", "Blood-dark", "Struck in gold"]
const ROMAN: Array[String] = ["", "I", "II", "III", "IV", "V"]
const TELL: Dictionary = {
	143: "Perfect or nothing, every phase. No dark to fight, just your own hands.",
	144: "The ring circles you the whole way down.",
	145: "The armored ram. Every phase comes faster than the last.",
	146: "It coils, and the ring rocks like a swell.",
	147: "It bears down: the ring drifts and the needle quickens together.",
	148: "The breathing jaw. The window closes and opens as you watch.",
}

var _d: Dictionary = {}
var _view: String = "water"
## Asking before a prestige or a release, in place.
var _asking: bool = false


func _init() -> void:
	night = false
	wide = 820.0
	heading = "The Almanac"
	_tab = "fish"


func _ready() -> void:
	_d = AlmanacData.build(session.store, session.uid)
	super()


## The Locker closes, and this with it.
func close() -> void:
	closed.emit()


## Stamp the book as read (closing it, or going back to the Locker).
func mark_read() -> void:
	session.act("markAlmanacViewed")
	session.persist()


func _step_back() -> bool:
	if not _asking:
		return false
	_asking = false
	_paint()
	return true


func _reload() -> void:
	_d = AlmanacData.build(session.store, session.uid)
	_asking = false
	_paint()


func _opened() -> void:
	_asking = false


func _choose(key: Variant) -> void:
	_asking = false
	super(key)


func _tabs() -> Array:
	return [["fish", "Fish", int(_d["newCount"]) > 0], ["goldens", "Goldens"], ["giants", "Giants"], ["sightings", "Sightings"], ["stories", "Stories"], ["pets", "Pets"], ["stats", "Stats"]]


func _place() -> String:
	return _tab + (_view if _tab == "fish" else "")


func _top_bar() -> void:
	super()
	var bar: Node = _right.get_child(0)
	var b: Side.Tag = Side.Tag.new("The Locker", true, true, true)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(back.emit)
	bar.add_child(b)
	bar.move_child(b, bar.get_child_count() - 2)


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	match _tab:
		"fish":
			_fish_page(box, v)
		"goldens":
			_goldens(box, v)
		"giants":
			_giants(box, v)
		"sightings":
			_sightings(box, v)
		"stories":
			_stories(box, v)
		"pets":
			_pets(box, v)
		"stats":
			_stats(box, v)


# ── Small things ──────────────────────────────────────────────────────────────

static func _art(name: String) -> String:
	return "fish/%s" % ResultCard.fish_art_path(name).get_file()


static func _golden(pic: CanvasItem) -> void:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://game/golden.gdshader")
	pic.material = m


static func _date(iso: Variant) -> String:
	var ms: float = Js.parse_ms(iso)
	if is_nan(ms):
		return ""
	var d: Dictionary = Time.get_datetime_dict_from_unix_time(int(ms / 1000.0))
	var months: Array = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%d %s %d" % [d["day"], months[int(d["month"]) - 1], d["year"]]


static func _rarity(e: Dictionary) -> String:
	return RARITY_NAMES[clampi(int(e["rarity"]) - 1, 0, 4)]


func _tier(e: Dictionary) -> String:
	if e["pbLength"] == null or e["lengthMin"] == null or e["lengthMax"] == null:
		return ""
	return Rules.tier_for_length(float(e["pbLength"]), float(e["lengthMin"]), float(e["lengthMax"])).capitalize()


func _italic(v: Control, t: String, px: int = 22) -> void:
	Side.word(v, t, px, Side.ink(true), true, "read", true).add_theme_font_override("font", Kit.italic())


## New since the book was last left.
func _fresh(at: Variant) -> bool:
	var read: Variant = session.profile().get("almanac_viewed_at")
	return at != null and (read == null or Js.parse_ms(at) > Js.parse_ms(read))


## A question mark where a giant's picture would be.
static func _question(on: Control, px: int, c: Color, at_sea: bool) -> void:
	var q: Label = Side.word(on, "?", px, c, at_sea)
	q.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


# ── Fish ──────────────────────────────────────────────────────────────────────

func _entries(filter: Callable) -> Array:
	return (_d["entries"] as Array).filter(func(e: Dictionary) -> bool: return not AlmanacData.is_giant(e) and filter.call(e))


func _by(list: Array, key: Callable) -> Array:
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return key.call(a) < key.call(b))
	return list


## This order's fish, and what to say when there are none.
func _sorted() -> Array:
	var caught: Callable = func(e: Dictionary) -> bool: return e["everCaught"]
	match _view:
		"new":
			var l: Array = _entries(func(e: Dictionary) -> bool: return e["isNew"])
			l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["firstCaughtAt"]) > str(b["firstCaughtAt"]))
			return l
		"missing":
			return _by(_entries(func(e: Dictionary) -> bool: return not e["everCaught"]), func(e: Dictionary) -> Array: return [e["rarity"], e["name"]])
		"trophies":
			return _entries(func(e: Dictionary) -> bool: return _tier(e) == "Trophy")
		"count":
			return _by(_entries(func(e: Dictionary) -> bool: return float(e["count"]) > 0.0), func(e: Dictionary) -> float: return -float(e["count"]))
		"size":
			return _by(_entries(func(e: Dictionary) -> bool: return e["pbLength"] != null), func(e: Dictionary) -> float: return -float(e["pbLength"]))
		"worth":
			return _by(_entries(caught), func(e: Dictionary) -> float: return -float(e["sellValue"]))
		"rarity":
			return _by(_entries(caught), func(e: Dictionary) -> Array: return [-float(e["rarity"]), -float(e["difficulty"]), e["name"]])
		"date":
			var l: Array = _entries(func(e: Dictionary) -> bool: return e["everCaught"] and e["firstCaughtAt"] != null)
			l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["firstCaughtAt"]) > str(b["firstCaughtAt"]))
			return l
	return _entries(func(_e: Dictionary) -> bool: return true)


func _fish_page(box: VBoxContainer, v: VBoxContainer) -> void:
	_field.tabs(_field.pad(0, box), VIEWS, _view, func(k: Variant) -> void:
		_view = String(k)
		_picks.erase("fish")
		_paint(), 19)
	_field.gap(12, box)
	var list: Array = _sorted()
	var keys: Array = list.map(func(e: Dictionary) -> String: return "f:%d" % int(e["id"]))
	if _view != "water":
		if list.is_empty():
			_says(box, "Nothing missing. Every fish in every water is in the book." if _view == "missing" else ("Nothing new since you last looked." if _view == "new" else "Nothing here yet. Go and land some."))
			return
		_specimens(box, list, _picked(keys, keys[0]))
		_shown(v, list)
		return
	var first: String = "w:shallows"
	for e: Dictionary in list:
		if e["isNew"]:
			first = "f:%d" % int(e["id"])
			break
	for z: Array in ZONES:
		keys.append("w:" + str(z[0]))
	var now: String = _picked(keys, first)
	for z: Array in ZONES:
		var here: Array = list.filter(func(e: Dictionary) -> bool: return e["habitat"] == z[0])
		if here.is_empty():
			continue
		var w: Dictionary = _water_of(z, here)
		var lvl: int = w["level"]
		var sub: String = "★".repeat(lvl) + "☆".repeat(5 - lvl) if z[0] != "ancient_deep" else ""
		if w["waits"]:
			sub += "   Something waits here"
		_line(box, 76.0, now == "w:" + str(z[0]), null, z[1], sub, "%d of %d" % [w["got"], here.size()], func() -> void: _choose("w:" + str(z[0])))
		_field.gap(8, box)
		_specimens(box, here, now)
		_field.gap(20, box)
	if now.begins_with("w:"):
		for z: Array in ZONES:
			if now == "w:" + str(z[0]):
				_water(v, z, list.filter(func(e: Dictionary) -> bool: return e["habitat"] == z[0]))
	else:
		_shown(v, list)


func _shown(v: VBoxContainer, list: Array) -> void:
	for e: Dictionary in list:
		if _picks["fish"] == "f:%d" % int(e["id"]):
			_fish(v, e)


## The shelf: four to a row.
func _specimens(box: VBoxContainer, list: Array, now: String) -> void:
	var g: GridContainer = _shelf(box, 4)
	for e: Dictionary in list:
		var key: String = "f:%d" % int(e["id"])
		var on: bool = key == now
		var got: bool = e["everCaught"]
		var sub: String = "New" if e["isNew"] else ("Trophy" if _tier(e) == "Trophy" else "")
		match _view:
			"new", "date":
				sub = _date(e["firstCaughtAt"])
			"missing", "rarity":
				sub = _rarity(e)
			"count":
				sub = "×%s" % Js.thousands(float(e["count"]))
			"size":
				sub = FishingHud.length_text(float(e["pbLength"]))
			"worth":
				sub = "%s ⟡" % Js.thousands(float(e["sellValue"]))
		var r: Side.Row = _thing(g, 132.0, on, Skipper.tex(_art(e["name"]).replace("fish/", "fish_thumbs/")), e["name"] if got else "???", sub, "", func() -> void: _choose(key))
		var pic: Control = r.get_meta("pic")
		# So many side by side read best with their names all one size.
		Side.fit(pic.get_parent().get_child(1) as Label, 136.0, 19, 15)
		if not got:
			Side.shape(pic, on)
		elif e["everGolden"]:
			_golden(pic)
		elif e["isNew"]:
			PaintIn.on(pic, session.uid, float(e["id"]), e["firstCaughtAt"])


## One fish: how it looks, your record of it, and what is known.
func _fish(v: VBoxContainer, e: Dictionary) -> void:
	var got: bool = e["everCaught"]
	var gold: bool = e["everGolden"]
	var pic: TextureRect = _picture(v, Skipper.tex(_art(e["name"])), 0.3, "" if not got else ("legendary" if gold else Kit.rarity_key(e["rarity"])))
	var water: String = ""
	for z: Array in ZONES:
		if z[0] == e["habitat"]:
			water = z[1]
	var best: String = FishBias.best_text(str(e["name"]))
	if not got:
		Side.shape(pic, true)
		_title(v, "???")
		_words(v, "%s, in %s. Not landed yet." % [_rarity(e), _the(water)])
		_words(v, best)
		return
	if gold:
		_golden(pic)
	_title(v, e["name"])
	if e["scientificName"] != null:
		_italic(v, e["scientificName"])
	_words(v, "%s, from %s%s" % [_rarity(e), _the(water), "" if not gold else (". Golden taken" if e.get("goldenBy") == null else ". Golden taken by %s" % e["goldenBy"])], 22)
	_field.gap(4, v)
	var each: Array = [["×%s" % Js.thousands(float(e["count"])), "caught"], ["%s ⟡" % Js.thousands(float(e["sellValue"])), "worth each"]]
	var goldens: int = (_d["goldens"] as Array).filter(func(g: Dictionary) -> bool: return float(g["fishId"]) == float(e["id"])).size()
	if goldens > 0:
		each.append([str(goldens), "golden" if goldens == 1 else "goldens"])
	if e["pbLength"] != null:
		each.insert(1, [FishingHud.length_text(float(e["pbLength"])), "your best" if e.get("pbBy") == null else "the best, %s" % e["pbBy"]])
	Side.numbers(v, each, 46)
	if e["pbLength"] != null and e["lengthMin"] != null and e["lengthMax"] != null:
		var span: Span = Span.new()
		var room: float = float(e["lengthMax"]) - float(e["lengthMin"])
		span.at = clampf((float(e["pbLength"]) - float(e["lengthMin"])) / room, 0.0, 1.0) if room > 0.0 else 1.0
		span.from = FishingHud.length_text(float(e["lengthMin"]))
		span.to = FishingHud.length_text(float(e["lengthMax"]))
		span.says = _tier(e)
		v.add_child(span)
	if e["funFact"] != null:
		_words(v, e["funFact"], 22)
	var trick: String = DialTricks.of(str(e["name"]))
	var known: Array[String] = [best, "On the dial: %s" % DialTricks.SAYS[trick] if trick != "" else ""]
	_words(v, "  ".join(PackedStringArray(known.filter(func(s: String) -> bool: return s != ""))), 21, Paper.NIGHT_GOLD)
	var facts: Array[String] = ["Difficulty %d of 5" % int(e["difficulty"])]
	for k: String in ["sizeCategory", "dietType"]:
		if e[k] != null:
			facts.append(str(e[k]).capitalize())
	if e["region"] != null:
		facts.append(str(e["region"]))
	_words(v, "  ·  ".join(PackedStringArray(facts)), 20, Side.soft(true))
	var when: Array[String] = ["First caught %s" % _date(e["firstCaughtAt"]), "last %s" % _date(e["lastCaughtAt"])]
	if e["pbAt"] != null:
		when.append("best landed %s" % _date(e["pbAt"]))
	if e["firstCaughtAt"] != null:
		_words(v, ", ".join(PackedStringArray(when)), 20, Side.soft(true))


## A water's name inside a sentence.
static func _the(water: String) -> String:
	return "the " + water.trim_prefix("The ") if water.begins_with("The ") else water


# ── A water ───────────────────────────────────────────────────────────────────

func _water_of(z: Array, here: Array) -> Dictionary:
	var got: int = here.filter(func(e: Dictionary) -> bool: return e["everCaught"]).size()
	var done: bool = here.all(func(e: Dictionary) -> bool: return float(e["cycleCount"]) > 0.0) and z[0] != "ancient_deep"
	return { "got": got, "done": done, "level": int(Js.num((_d["prestige"] as Dictionary).get(z[0]))), "boost": int(Js.num((_d["goldenBoosts"] as Dictionary).get(z[0]))),
		"claimed": (_d["zoneRewardsClaimed"] as Dictionary).get(z[0], false), "waits": done }


## How far a water is charted, what charting it pays, and its prestige.
func _water(v: VBoxContainer, z: Array, here: Array) -> void:
	var w: Dictionary = _water_of(z, here)
	var lvl: int = w["level"]
	var boost: int = w["boost"]
	var best: Dictionary = {}
	for e: Dictionary in here:
		if e["everCaught"] and (best.is_empty() or float(e["rarity"]) > float(best["rarity"])):
			best = e
	if not best.is_empty():
		_picture(v, Skipper.tex(_art(best["name"])), 0.32)
	_title(v, z[1])
	_field.gap(4, v)
	var each: Array = [["%d of %d" % [w["got"], here.size()], "fish charted"]]
	if lvl > 0:
		each.append(["★ %d" % lvl, "prestige"])
		each.append(["+%d%%" % (lvl * 10), "XP on every catch here"])
	if boost > 0:
		each.append(["+%d%%" % (boost * 10), "goldens here"])
	Side.numbers(v, each, 50)
	_field.gap(6, v)
	Side.Level.on(v, float(w["got"]) / maxf(1.0, here.size()))
	_field.gap(10, v)
	if z[0] == "ancient_deep":
		return
	var pays: String = "%s ⟡" % Js.thousands(FishingRules.zone_reward_doubloons(z[0], lvl))
	if not w["done"]:
		_words(v, "This water has paid you for this time round." if w["claimed"] else "Chart every fish here and it pays %s." % pays)
		return
	if not w["claimed"]:
		_words(v, "Every fish here is charted.")
		_button(v, "Claim %s" % pays, func() -> void:
			var r: Dictionary = await session.act("claimZoneReward", [z[0]])
			session.persist()
			if not _refused(r):
				Sound.chest(false)
			_reload())
		return
	var top: bool = lvl >= 5
	var gives: String = "a permanent +10% golden catch chance here" if top else "a permanent +%d%% XP on every catch here" % ((lvl + 1) * 10)
	if not _asking:
		_words(v, "Start this water's log again for %s." % gives)
		_button(v, "Wipe it for goldens" if top else "Prestige %d" % (lvl + 1), func() -> void:
			_asking = true
			_paint())
		return
	_words(v, "Your log of %s is wiped and cannot be brought back. Your goldens stay. In return, %s." % [_the(z[1]), gives])
	var two: HBoxContainer = _row(v, 16)
	_button(two, "Yes, wipe it", func() -> void:
		var r: Dictionary = await session.act("prestigeZone", [z[0]])
		session.persist()
		if not _refused(r):
			Sound.chest(true)
		_reload())
	_button(two, "Not yet", func() -> void:
		_asking = false
		_paint(), false, true).size_flags_vertical = Control.SIZE_SHRINK_CENTER


# ── Goldens ───────────────────────────────────────────────────────────────────

func _goldens(box: VBoxContainer, v: VBoxContainer) -> void:
	var all: Array = _d["goldens"]
	var kept: Array = all.filter(func(g: Dictionary) -> bool: return g["status"] != "sold")
	if kept.is_empty():
		_title(v, "No goldens yet" if all.is_empty() else "Nothing on the wall")
		_words(v, "A perfect catch rolls 1 in 1,000 for a golden. Land enough perfects and the sea pays one out." if all.is_empty() else "You have landed %d in your time and sold every one. Keep the next." % all.size())
		return
	var sold: float = 0.0
	for g: Dictionary in all:
		if g["status"] == "sold":
			sold += Js.num(g.get("soldFor"))
	_says(box, "%d mounted of %d ever landed.%s" % [kept.size(), all.size(), "" if sold <= 0.0 else " The rest sold for %s ⟡." % Js.thousands(sold)])
	var keys: Array = kept.map(func(g: Dictionary) -> String: return str(g["id"]))
	var now: String = _picked(keys, keys[0])
	var s: GridContainer = _shelf(box, 4)
	for g: Dictionary in kept:
		var key: String = str(g["id"])
		var size_is: String = FishingHud.length_text(Js.num(g.get("sizeIn"))) if g.get("sizeIn") != null else ""
		var r: Side.Row = _thing(s, 142.0, key == now, Skipper.tex(_art(g["name"]).replace("fish/", "fish_thumbs/")), g["name"], size_is, "", func() -> void: _choose(key))
		_golden(r.get_meta("pic"))
		if key != now:
			continue
		_golden(_picture(v, Skipper.tex(_art(g["name"])), 0.44, "legendary"))
		_title(v, g["name"])
		if size_is != "":
			Side.numbers(v, [[size_is, "long"]])
		_words(v, "Landed %s%s" % [_date(g["caughtAt"]), (" by " + str(g["by"])) if g.get("by") != null else ""])


# ── Giants ────────────────────────────────────────────────────────────────────

func _giants(box: VBoxContainer, v: VBoxContainer) -> void:
	var unlocked: bool = _d["vigilUnlocked"]
	var vigil: Dictionary = _d["vigil"]
	var caught: Array = _d["ancientCatches"]
	_says(box, "Finn is done, and the six are stirring again. Put one back in the water and it will come up harder than it did the first time." if unlocked else "Six things that should not still be down there. They fetch nothing at market because nobody would dare buy one.")
	var ids: Array = Vigil.ANCIENT_IDS.map(func(x: Variant) -> int: return int(x))
	var first: int = ids[0]
	for id: int in ids:
		if Js.includes(caught, float(id)):
			first = id
			break
	var now: int = _picked(ids, first)
	var g: GridContainer = _shelf(box, 3)
	for id: int in ids:
		var f: Dictionary = Js.obj(session.store.species(float(id)))
		var got: bool = Js.includes(caught, float(id))
		var entry: Dictionary = Js.obj(vigil.get(Js.key(float(id))))
		var rank: int = int(Js.nz(entry.get("rank"), 1.0))
		var away: bool = entry.get("released") == true
		var name: String = str(f.get("name", "?")) if got else "???"
		var sub: String = "" if not got or not unlocked else ("Released" if away else "Rank %s" % ROMAN[rank])
		var on: bool = id == now
		var r: Side.Row = _thing(g, 168.0, on, Skipper.tex(_art(str(f.get("name", "")))) if got else null, name, sub, "", func() -> void: _choose(id))
		var pic: Control = r.get_meta("pic")
		if not got:
			_question(pic, 76, Color(r.ink(), 0.4), false)
		elif away:
			Side.shape(pic, on)
		elif unlocked and rank >= 5:
			_golden(pic)
		if on:
			_giant(v, float(id), str(f.get("name", "?")), got, rank, away, unlocked, Vigil.total(vigil) if unlocked else float(caught.size()))


func _giant(v: VBoxContainer, id: float, name: String, got: bool, rank: int, away: bool, unlocked: bool, total: float) -> void:
	if not got:
		_question(_picture(v, null, 0.44), 300, Side.ink(true), true)
		_title(v, "???")
		_words(v, "Still down there.")
		return
	var pic: TextureRect = _picture(v, Skipper.tex(_art(name)), 0.32 if unlocked else 0.44, "" if away else "legendary")
	if away:
		Side.shape(pic, true)
	elif unlocked and rank >= 5:
		_golden(pic)
	_title(v, name)
	if not unlocked:
		Side.numbers(v, [["%d of 6" % int(total), "raised"]])
		return
	Side.numbers(v, [[ROMAN[rank], "rank"], ["%d of 30" % int(total), "the Long Vigil"]])
	_field.gap(4, v)
	if away:
		_words(v, "It is out there now, and it will not come up for ordinary bait. Take a Golden or Luminous Lure down to the Ancient Deep and land it on a perfect to raise its rank.")
		return
	_words(v, "Mounted in: %s" % FRAME[rank].to_lower(), 21, Side.soft(true))
	if rank >= 5:
		_words(v, "Mastered. There is nothing left this one can teach you.")
		return
	_words(v, TELL.get(int(id), ""))
	if not _asking:
		_words(v, "At Rank %s:  %s" % [ROMAN[rank + 1], " ".join(PackedStringArray(vigil_changes(rank + 1)))], 21)
		_field.gap(8, v)
		_button(v, "Give it back for Rank %s" % ROMAN[rank + 1], func() -> void:
			_asking = true
			_paint())
		return
	_words(v, "Your wall is one short until you land it again. Come back with it on a perfect and it mounts at Rank %s." % ROMAN[rank + 1])
	_release(v, id, name)


## How often the light fails, by the rank being fought for: the one column
## of the web's VIGIL_SCALE that BossFight.VIGIL_SCALE does not carry.
const VIGIL_LIGHT: Dictionary = { 2: 0.0, 3: 0.03, 4: 0.05, 5: 0.08 }


## vigilChanges: what gets harder at the next rank. The phases, window and
## needle columns are read from BossFight.VIGIL_SCALE so a retune there is
## described here too.
static func vigil_changes(attempting: int) -> Array[String]:
	var out: Array[String] = []
	if not BossFight.VIGIL_SCALE.has(attempting):
		return out
	var nxt: Array = (BossFight.VIGIL_SCALE[attempting] as Array) + [VIGIL_LIGHT.get(attempting, 0.0)]
	var prev: Array = []
	if BossFight.VIGIL_SCALE.has(attempting - 1):
		prev = (BossFight.VIGIL_SCALE[attempting - 1] as Array) + [VIGIL_LIGHT.get(attempting - 1, 0.0)]
	var extra: int = int(nxt[0]) - (int(prev[0]) if prev.size() > 0 else 0)
	if extra > 0:
		out.append("One more phase to hold." if extra == 1 else "%d more phases to hold." % extra)
	if prev.is_empty():
		out.append("The landing window now closes with every phase.")
	elif float(nxt[2]) > float(prev[2]):
		out.append("The window closes faster.")
	# The window's start is a shrink, negative and falling as it tightens
	# (-6, -9, ...), so tighter is LESS. The web compares with > here
	# (lib/ancientVigil.ts) and never shows this line; a port departure.
	if float(nxt[1]) < (float(prev[1]) if prev.size() > 0 else 0.0):
		out.append("It starts tighter than before.")
	if prev.is_empty() or float(nxt[3]) > float(prev[3]):
		out.append("The needle quickens harder each phase.")
	if float(nxt[4]) > (float(prev[4]) if prev.size() > 0 else 0.0):
		out.append("The light fails more often.")
	return out


## Give it back: held for 1.6 seconds, the bar draining if you let go.
func _release(v: VBoxContainer, id: float, name: String) -> void:
	_field.gap(8, v)
	var bar: Side.Level = Side.Level.on(v, 0.0)
	_field.gap(8, v)
	var two: HBoxContainer = _row(v, 16)
	var hold: Side.Tag = _button(two, "Hold to release", func() -> void: pass)
	_button(two, "Leave it on the wall", func() -> void:
		_asking = false
		_paint(), false, true).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var state: Dictionary = { "held": false, "done": false, "p": 0.0, "last": 0 }
	hold.button_down.connect(func() -> void: state["held"] = true)
	hold.button_up.connect(func() -> void: state["held"] = false)
	var timer: Timer = Timer.new()
	timer.wait_time = 1.0 / 60.0
	timer.autostart = true
	v.add_child(timer)
	timer.timeout.connect(func() -> void:
		if state["done"]:
			return
		state["p"] = clampf(float(state["p"]) + (timer.wait_time / 1.6 if state["held"] else -timer.wait_time / 0.8), 0.0, 1.0)
		bar.set_to(float(state["p"]))
		var step: int = int(float(state["p"]) * 5.0)
		if step > int(state["last"]):
			Rumble.tap(6)
		state["last"] = step
		if float(state["p"]) >= 1.0:
			state["done"] = true
			two.visible = false
			_let_go(id, name))
	hold.grab_focus.call_deferred()


func _let_go(id: float, name: String) -> void:
	var r: Dictionary = await session.act("releaseAncient", [id])
	session.persist()
	if not is_inside_tree():
		return
	if not _refused(r):
		_say("%s opens its eye and turns for the dark. It will only rise for a Golden or Luminous Lure." % name, GOOD)
	_reload()


# ── Sightings ─────────────────────────────────────────────────────────────────

## WHAT HAS PASSED BY (Kong, 2026-12-26; core/sightings.gd): every animal of
## the open sea, a shape and where to look until it is seen. A new one is
## painted in, as a new fish is.
func _sightings(box: VBoxContainer, v: VBoxContainer) -> void:
	var seen: Dictionary = Js.obj(session.profile().get("sightings"))
	_says(box, "Big animals pass by out on the open sea. Get close to one and it goes in the book.")
	Side.along(_field.pad(0, box), "Seen", seen.size(), Sightings.LIST.size(), false)
	var keys: Array = Sightings.LIST.map(func(k: Dictionary) -> String: return k["id"])
	var first: String = keys[0]
	for k: String in keys:
		if seen.has(k):
			first = k
			break
	var now: String = _picked(keys, first)
	var g: GridContainer = _shelf(box, 3)
	for i: int in Sightings.LIST.size():
		var k: Dictionary = Sightings.LIST[i]
		var s: Dictionary = Js.obj(seen.get(k["id"]))
		var has: bool = not s.is_empty()
		var on: bool = now == k["id"]
		var fresh: bool = has and _fresh(s["first"])
		var r: Side.Row = _thing(g, 142.0, on, Skipper.tex(k["art"]), k["name"] if has else "???", "New" if fresh else "", "", func() -> void: _choose(k["id"]))
		# The shadow is all anyone has ever seen of it.
		var dark: bool = not has or k["id"] == "shadow"
		if dark:
			Side.shape(r.get_meta("pic"), on)
		elif fresh:
			PaintIn.on(r.get_meta("pic"), session.uid, 9000.0 + i, s["first"])
		if not on:
			continue
		var pic: TextureRect = _picture(v, Skipper.tex(k["art"]), 0.44)
		if dark:
			Side.shape(pic, true)
		_title(v, k["name"] if has else "???")
		if has:
			_italic(v, k["line"], 24)
			_field.gap(6, v)
			var n: int = int(maxf(1.0, Js.num(s["n"])))
			Side.numbers(v, [[str(n), "time seen" if n == 1 else "times seen"], [_date(s["first"]), "first seen"]], 42)
			_field.gap(4, v)
		_words(v, k["when"])


# ── Stories ───────────────────────────────────────────────────────────────────

## WHAT WAS FOUND AFLOAT (core/finds.gd): each story, its parts by name once
## read (press one to read it again), and roughly where the rest turn up.
func _stories(box: VBoxContainer, v: VBoxContainer) -> void:
	var prof: Dictionary = session.profile()
	_says(box, "Things turn up out there: letters, lanterns, wrecks, stranger things. Pull up beside one to read it.")
	var keys: Array = Finds.list().map(func(d: Dictionary) -> String: return d["id"])
	if keys.is_empty():
		return
	var first: String = keys[0]
	for k: String in keys:
		if Finds.count(prof, k) > 0:
			first = k
			break
	var now: String = _picked(keys, first)
	for d: Dictionary in Finds.list():
		var id: String = d["id"]
		var parts: Array = d["parts"]
		var n: int = Finds.count(prof, id)
		var on: bool = id == now
		var fresh: bool = false
		for i: int in parts.size():
			fresh = fresh or _fresh(Finds.read_at(prof, id, i))
		var r: Side.Row = _line(box, 100.0, on, Skipper.tex(d["art"]), d["name"] if n > 0 else "???", "%d of %d read" % [n, parts.size()], "New" if fresh else "", func() -> void: _choose(id))
		if n == 0:
			Side.shape(r.get_meta("pic"), on)
		if not on:
			continue
		var pic: TextureRect = _picture(v, Skipper.tex(d["art"]), 0.3)
		if n == 0:
			Side.shape(pic, true)
		_title(v, d["name"] if n > 0 else "???")
		if n < parts.size():
			_words(v, d["when"])
		_field.gap(8, v)
		for i: int in parts.size():
			var at: Variant = Finds.read_at(prof, id, i)
			if at == null:
				continue
			var b: Side.Say = Side.Say.new(parts[i]["title"], 26, Side.ink(true), Paper.NIGHT_GOLD)
			b.dot = _fresh(at)
			b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			b.pressed.connect(func() -> void:
				Sound.page()
				SeaFinds.story(self, id, i, false))
			v.add_child(b)


# ── Pets ──────────────────────────────────────────────────────────────────────

func _pets(box: VBoxContainer, v: VBoxContainer) -> void:
	_says(box, "Nearly every one came out of a crate, from about 1 in 200 wooden ones up to 1 in 10 Ancient Chests.")
	var owned: Array = _d["unlockedPets"]
	var weights: Dictionary = Rules.data()["petSpeciesWeights"]
	var wsum: float = 0.0
	for s: Variant in weights:
		wsum += float(weights[s])
	var all: Array = Rules.data()["pets"]
	var groups: Dictionary = {}
	for pet: Dictionary in all:
		if not groups.has(pet["species"]):
			groups[pet["species"]] = []
		(groups[pet["species"]] as Array).append(pet)
	var keys: Array = all.map(func(p: Dictionary) -> String: return p["id"])
	var first: String = keys[0]
	for k: String in keys:
		if Js.includes(owned, k):
			first = k
			break
	var now: String = _picked(keys, first)
	for species: Variant in groups:
		var list: Array = groups[species]
		var got: int = 0
		var vsum: float = 0.0
		for pet: Dictionary in list:
			got += 1 if Js.includes(owned, pet["id"]) else 0
			vsum += 0.0 if pet["earnedOnly"] else float(pet["weight"])
		_head(box, "%s  %d of %d" % [String(species).capitalize(), got, list.size()])
		var g: GridContainer = _shelf(box, 5)
		for pet: Dictionary in list:
			var id: String = pet["id"]
			var has: bool = Js.includes(owned, id)
			var on: bool = id == now
			var tex: Texture2D = LockerCrates.trimmed(Skipper.tex(pet["restImageUrl"]))
			var r: Side.Row = _thing(g, 122.0, on, tex, pet["name"] if has else "???", "", "", func() -> void: _choose(id))
			if not has:
				Side.shape(r.get_meta("pic"), on)
			if not on:
				continue
			var pic: TextureRect = _picture(v, tex, 0.44)
			if not has:
				Side.shape(pic, true)
			_title(v, pet["name"] if has else "???")
			if pet["earnedOnly"]:
				_words(v, "Never from a crate. This one is earned.")
			elif wsum > 0.0 and vsum > 0.0:
				Side.numbers(v, [["%.1f%%" % (100.0 * float(weights.get(species, 0.0)) / wsum * float(pet["weight"]) / vsum), "of the pets that turn up"]])
			if not has:
				_words(v, "Not found yet.")


# ── Stats ─────────────────────────────────────────────────────────────────────

func _stats(box: VBoxContainer, v: VBoxContainer) -> void:
	var st: Dictionary = _d["stats"]
	var all: Array = _d["entries"]
	var catches: float = 0.0
	var worth: float = 0.0
	for e: Dictionary in all:
		catches += float(e["count"])
		worth += float(e["count"]) * float(e["sellValue"])
	var charted: int = all.filter(func(e: Dictionary) -> bool: return e["everCaught"]).size()
	var top: Array = _by(all.filter(func(e: Dictionary) -> bool: return float(e["count"]) > 0.0), func(e: Dictionary) -> float: return -float(e["count"]))
	var rod: Texture2D = Skipper.tex("%s_thumb.png" % Rules.rod(Js.num(session.profile().get("rod_tier"))).get("slug", ""))
	var pages: Array = [
		["career", rod, "The career", "%s catches" % Js.thousands(catches)],
		["ledger", Skipper.tex("refit_hold.png"), "The ledger", "%s ⟡ earned selling" % Js.thousands(float(st["doubloonsFromFish"]))],
		["caught", Skipper.tex(_art(top[0]["name"]).replace("fish/", "fish_thumbs/")) if not top.is_empty() else Skipper.tex("hook_gold_big.png"), "Most caught", str(top[0]["name"]) if not top.is_empty() else "Nothing yet"],
		["crates", Skipper.tex("goldcrateclosed.png"), "Crates opened", Js.thousands(float(st["cratesOpened"]))],
		["bait", Skipper.tex("chum.png"), "Bait used", "%d kinds" % (st["baitUsed"] as Dictionary).size()],
	]
	var now: String = _picked(pages.map(func(p: Array) -> String: return p[0]), "career")
	for p: Array in pages:
		_line(box, 104.0, p[0] == now, p[1], p[2], p[3], "", func() -> void: _choose(p[0]))
		if p[0] == now:
			_title(v, p[2])
			_field.gap(18, v)
	var each: Array = []
	match now:
		"career":
			# The one that says how far along they are, then the rest in even
			# columns; what has never happened is left out.
			Side.word(v, "%d of %d" % [charted, all.size()], 72, Paper.NIGHT_GOLD, true)
			_words(v, "kinds of fish charted", 26)
			Side.Level.on(v, float(charted) / maxf(1.0, all.size()))
			_field.gap(26, v)
			var g: GridContainer = GridContainer.new()
			g.columns = 3
			g.mouse_filter = Control.MOUSE_FILTER_IGNORE
			g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			g.add_theme_constant_override("h_separation", 16)
			g.add_theme_constant_override("v_separation", 22)
			v.add_child(g)
			for f: Array in [[catches, "catches"], [st["casts"], "casts"], [st["perfects"], "perfects"], [st["bestPerfectStreak"], "best perfect streak"],
				[st["trophySizeCatches"], "trophies"], [(_d["goldens"] as Array).size(), "goldens landed"], [st["doubleCatches"], "double catches"],
				[st["jackpots"], "rod jackpots"], [st["snags"], "snags"], [st["fishingXP"], "Fishing XP"]]:
				if float(f[0]) <= 0.0:
					continue
				var cell: VBoxContainer = VBoxContainer.new()
				cell.custom_minimum_size = Vector2(214, 0)
				cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
				cell.add_theme_constant_override("separation", 1)
				g.add_child(cell)
				Side.word(cell, Js.thousands(float(f[0])), 38, Side.ink(true), true)
				Side.word(cell, f[1], 24, Side.soft(true), true, "read")
		"ledger":
			each = [["%s ⟡" % Js.thousands(float(st["doubloonsFromFish"])), "earned selling"], ["%s ⟡" % Js.thousands(worth), "worth landed"],
				[Js.thousands(float(st["fishSoldCount"])), "fish sold"], ["%s ⟡" % Js.thousands(float(st["biggestSale"])), "best single sale"]]
		"caught":
			var out: Array = []
			for e: Dictionary in top.slice(0, 6):
				out.append([Skipper.tex(_art(e["name"])), "×%s" % Js.thousands(float(e["count"])), e["name"]])
			_pictures(v, out, "Nothing landed yet.")
		"crates":
			var out: Array = []
			for tier: String in LockerCrates.TIER_ORDER:
				if Js.num((st["crateOpens"] as Dictionary).get(tier)) > 0.0:
					out.append([CrateMoment._tex("%sclosed.png" % CrateMoment.TIERS[tier][2]), Js.thousands(Js.num(st["crateOpens"][tier])), CrateMoment.TIERS[tier][0]])
			_pictures(v, out, "Nothing counted yet. The next crate you crack starts the tally.")
		"bait":
			var out: Array = []
			for b: Variant in st["baitUsed"]:
				var def: Dictionary = Rules.bait(b)
				out.append([Skipper.tex(def.get("imageUrl")), Js.thousands(float(st["baitUsed"][b])), def["name"]])
			_pictures(v, out, "Nothing used yet.")
	for i: int in range(0, each.size(), 2 if now == "ledger" else 3):
		Side.numbers(v, each.slice(i, i + (2 if now == "ledger" else 3)), 48)
		_field.gap(16, v)


## Pictures with a number under each, three to a row.
func _pictures(v: VBoxContainer, each: Array, none: String) -> void:
	if each.is_empty():
		_words(v, none)
	var row: HBoxContainer = null
	for i: int in each.size():
		if i % 3 == 0:
			row = _row(v, 34)
		var one: VBoxContainer = VBoxContainer.new()
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		one.add_theme_constant_override("separation", 1)
		row.add_child(one)
		Side.picture(one, each[i][0], 140.0, 200.0)
		Side.word(one, str(each[i][1]), 40, Side.ink(true), true)
		Side.word(one, str(each[i][2]), 22, Side.ink(true), true, "read")


## YOUR BEST between the smallest and the largest there is: a line with a mark
## where yours sits.
class Span:
	extends Control
	var at: float = 0.0
	var from: String = ""
	var to: String = ""
	var says: String = ""

	func _init() -> void:
		custom_minimum_size = Vector2(440, 44)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _write(t: String, x: float, c: Color) -> void:
		var f: Font = Kit.font("read", 700)
		var w: float = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var p: Vector2 = Vector2(clampf(x - w / 2.0, 0.0, size.x - w), 40.0)
		Side.breath(self, f, p, t, 24)
		draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, c)

	func _draw() -> void:
		var x: float = size.x * at
		Side.slip(self, PackedVector2Array([Vector2(0, 9), Vector2(size.x, 8), Vector2(size.x - 2, 14), Vector2(2, 15)]), Color(Side.ink(true), 0.3))
		Side.slip(self, PackedVector2Array([Vector2(x - 4, 1), Vector2(x + 4, 0), Vector2(x + 3, 22), Vector2(x - 4, 21)]), Paper.NIGHT_GOLD)
		if at > 0.24:
			_write(from, 0.0, Side.soft(true))
		if at < 0.76:
			_write(to, size.x, Side.soft(true))
		_write(says, x, Paper.NIGHT_GOLD)
