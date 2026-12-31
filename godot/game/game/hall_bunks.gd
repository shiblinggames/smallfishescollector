class_name HallBunks
extends VBoxContainer
## THE BUNKS ROOM OF THE CREW HALL. Rules: core/bunks.gd. Lines in the hall's
## list (game/crew_hall.gd, game/side.gd), and whatever is picked on the sea.
##
##   A BUNK     only the ones you have; the sixth is the Leviathan's. Empty: the
##              bed, and Choose who trains (the list becomes the crew who can).
##              Training: their portrait over the bed, faded, and the time
##              left. Done: Collect, which plays game/wake_moment.gd, then any
##              promotion card.
##   THE DEEP   the Leviathan bunk's new trait, offered beside the one they
##              have: keep or take. One offer at a time.
##   UPGRADES   faster training (drills) and longer training (stores).
##   THE LINE   with the Bunkhouse at home, who trains next (core/bunks.gd).

const LEVIATHAN: Color = Color("#3fd6c4")
const GOLD: Color = Paper.NIGHT_GOLD
const BED_FADED: float = 0.35

var hall: CrewHall
## What the lines say now: they are drawn again when it changes.
var _said: String = ""
var _tick: float = 0.0


func st() -> Dictionary:
	return hall._state


## Every bunk: { slot, terms ({} when empty), member }.
func bunks() -> Array:
	var out: Array = []
	for i: int in Bunks.slots_of(hall.session.store, hall.session.profile()):
		out.append({ "slot": i, "terms": {}, "member": {} })
	for k: String in Js.obj(st().get("bunkTerms")):
		var t: Dictionary = st()["bunkTerms"][k]
		var slot: int = int(Js.num(t.get("slot")))
		for b: Dictionary in out:
			if b["slot"] != slot:
				continue
			b["terms"] = t
			for m: Dictionary in Js.list(st().get("roster")):
				if float(m["id"]) == float(k):
					b["member"] = m
	return out


static func done(b: Dictionary) -> bool:
	return not (b["terms"] as Dictionary).is_empty() and Bunks.stint_done(b["terms"]["since"], Clock.now_ms(), float(b["terms"]["cap"]))


static func left(b: Dictionary) -> String:
	if (b["terms"] as Dictionary).is_empty():
		return ""
	if done(b):
		return "Done"
	var m: int = int(ceil(Bunks.ms_until_done(b["terms"]["since"], Clock.now_ms(), float(b["terms"]["cap"])) / 60000.0))
	return "%dh %dm" % [m / 60, m % 60] if m >= 60 else "%dm" % m


func _all_said() -> String:
	return ",".join(PackedStringArray(bunks().map(func(b: Dictionary) -> String: return left(b))))


func _process(delta: float) -> void:
	if _said == "" or hall._busy:
		return
	_tick += delta
	if _tick >= 1.0:
		_tick = 0.0
		if _all_said() != _said:
			hall._draw_room()


func _bed(slot: int) -> Texture2D:
	return Skipper.tex("crew/bunk-leviathan.png" if slot == 5 else "crew/bunk-%d.png" % mini(5, int(Js.num(st().get("hallTier")))))


func build() -> void:
	var all: Array = bunks()
	_said = _all_said()
	# One offer from the deep at a time; the next follows its answer.
	var waiting: Array = Js.list(st().get("roster")).filter(func(m: Dictionary) -> bool: return m.get("pendingTrait") != null)
	if hall._pick_kind == "offer":
		hall._pick = {}
	if not waiting.is_empty():
		hall._pick_first(["offer", "bunk", "ladder", "line"], "offer", waiting[0])
		hall._line(76.0, "offer", waiting[0], hall._pick_kind == "offer", hall._thumb(str(waiting[0].get("filename", ""))), "%s has a new trait to choose" % str(waiting[0].get("name", "")), "", "", hall._shine_of(waiting[0]))
		hall._field.gap(10, hall._list)
	var first: Dictionary = { "slot": 0 }
	for b: Dictionary in all:
		if done(b):
			first = { "slot": b["slot"] }
			break
	# Whoever was picked in the line may have got into a bunk since.
	if hall._pick_kind == "line" and _lined(hall._pick.get("id")).is_empty():
		hall._pick = {}
	hall._pick_first(["offer", "bunk", "ladder", "line"], "bunk", first)
	# THE BEDS, side by side: whoever is training stands over theirs.
	var beds: GridContainer = _grid(3)
	for b: Dictionary in all:
		var slot: int = b["slot"]
		var empty: bool = (b["member"] as Dictionary).is_empty()
		var on: bool = hall._picked("bunk", "slot", slot)
		var r: Side.Row = Side.tile(hall._field, beds, 188.0, 190.0, on, _bed(slot), ("Leviathan" if slot == 5 else ("At home" if slot >= Bunks.HOME_SLOT else "Empty")) if empty else str(b["member"].get("name", "")), left(b))
		if not empty:
			var bed: Control = r.get_meta("pic")
			bed.self_modulate.a = BED_FADED
			var who: TextureRect = Side.picture(bed, hall._thumb(str(b["member"].get("filename", ""))), 0.0)
			who.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			Side.shine(who, hall._shine_of(b["member"]), on)
		_press(r, "bunk", { "slot": slot }, on)
	_the_line()
	hall._field.gap(22, hall._list)
	var two: GridContainer = _grid(2)
	for kind: String in ["drill", "stores"]:
		var lv: int = _level(kind)
		var on: bool = hall._picked("ladder", "kind", kind)
		_press(Side.tile(hall._field, two, 288.0, 176.0, on, _ladder_art(kind, lv), "Train faster" if kind == "drill" else "Train longer", "%s %s" % _gives(kind, lv)), "ladder", { "kind": kind }, on)


## Whoever is waiting for a bunk, first to last, and one more place.
func _the_line() -> void:
	var db: CaptainStore = hall.session.store
	if not Bunks.lines_up(db):
		return
	hall._heading("Next in line")
	var row: GridContainer = _grid(3)
	var n: int = 0
	for e: Dictionary in Bunks.line(db):
		var m: Dictionary = _roster(float(e["crew_id"]))
		if m.is_empty():
			continue
		n += 1
		var on: bool = hall._picked("line", "id", m["id"])
		_press(Side.tile(hall._field, row, 188.0, 150.0, on, hall._thumb(str(m.get("filename", ""))), str(m.get("name", "")), _place(n)), "line", { "id": m["id"] }, on)
	hall._field.gap(8, hall._list)
	var add: Side.Tag = Side.Tag.new("Line someone up", true, true, true)
	add.pressed.connect(func() -> void: pick_for(-1))
	var at: HBoxContainer = HBoxContainer.new()
	hall._field.pad(0, hall._list).add_child(at)
	at.add_child(add)


static func _place(n: int) -> String:
	return "Next" if n == 1 else "%d%s" % [n, "th" if n % 100 in [11, 12, 13] else (["th", "st", "nd", "rd"][n % 10] if n % 10 < 4 else "th")]


func _roster(id: float) -> Dictionary:
	for m: Dictionary in Js.list(st().get("roster")):
		if float(m["id"]) == id:
			return m
	return {}


func _lined(id: Variant) -> Dictionary:
	if id != null and Bunks.line(hall.session.store).any(func(e: Dictionary) -> bool: return float(e["crew_id"]) == float(id)):
		return _roster(float(id))
	return {}


func _line_side(v: VBoxContainer) -> void:
	var m: Dictionary = _lined(hall._pick.get("id"))
	if m.is_empty():
		return
	hall._picture(v, str(m.get("filename", "")), 0.44, hall._worn(m), null, hall._shine_of(m))
	hall._title(v, str(m.get("name", "")))
	var busy: bool = m.get("raidSlot") != null or m.get("voyageSlot") != null
	hall._words(v, "Busy right now. The next one goes first." if busy else ("Gets in as soon as a bunk is free." if Bunks.fills(hall.session.store) else "Gets in when you collect the next one who's done."), 26)
	hall._field.gap(14, v)
	var out: Side.Tag = Side.Tag.new("Take out of the line")
	out.pressed.connect(func() -> void:
		var h: CrewHall = hall
		if (await h._act("lineUp", [m["id"]])).has("state"):
			Sound.slack()
			h._pick = {}
			h._draw_room())
	v.add_child(out)


func _grid(cols: int) -> GridContainer:
	var g: GridContainer = GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	hall._field.pad(0, hall._list).add_child(g)
	return g


func _press(r: Side.Row, kind: String, what: Dictionary, on: bool) -> void:
	var h: CrewHall = hall
	r.pressed.connect(func() -> void:
		h._pick = what
		h._pick_kind = kind
		h._refocus = true
		Rumble.tap(8)
		h._draw_room())
	if on and h._refocus:
		r.grab_focus.call_deferred()


## What is picked, on the sea.
func side(v: VBoxContainer) -> void:
	match hall._pick_kind:
		"offer":
			_offer_side(v)
		"ladder":
			_ladder_side(v)
		"train":
			_train_side(v)
		"line":
			_line_side(v)
		"bunk":
			_bunk_side(v)


func _bunk_side(v: VBoxContainer) -> void:
	var slot: int = int(hall._pick["slot"])
	var b: Dictionary = {}
	for x: Dictionary in bunks():
		if x["slot"] == slot:
			b = x
	if b.is_empty():
		return
	hall._picture(v, "", 0.44, {}, _bed(slot))
	if (b["member"] as Dictionary).is_empty():
		hall._title(v, "Leviathan bunk" if slot == 5 else ("The bunk at home" if slot >= Bunks.HOME_SLOT else "Empty bunk"))
		if slot == 5:
			hall._words(v, "Its sleepers dream up a new trait.", 26)
		Side.numbers(v, [_gives("drill", _level("drill")), _gives("stores", _level("stores"))])
		hall._field.gap(14, v)
		var go: Side.Tag = Side.Tag.new("Choose who trains")
		go.pressed.connect(func() -> void: pick_for(slot))
		v.add_child(go)
		return
	# Their portrait over the bed, the bed faded behind (Kong, 2026-12-28).
	var bed: Control = hall._art
	bed.self_modulate.a = BED_FADED
	var who: TextureRect = Side.picture(bed, Skipper.tex("card-arts/%s.webp" % str(b["member"].get("filename", "")).get_basename()), 0.0)
	who.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	Side.shine(who, hall._shine_of(b["member"]))
	hall._title(v, str(b["member"].get("name", "")))
	if not done(b):
		Side.numbers(v, [[left(b), "Left to train"]])
		return
	hall._field.gap(14, v)
	var db: CaptainStore = hall.session.store
	var c: Side.Tag = Side.Tag.new("Collect the XP")
	c.pressed.connect(func() -> void: collect(b))
	v.add_child(c)
	if slot == 5 or not Bunks.again(db):
		return
	var more: Side.Tag = Side.Tag.new("Collect and train again")
	more.pressed.connect(func() -> void: collect(b, "trainAgain"))
	v.add_child(more)
	var nxt: float = Bunks._first_ready(db)
	if nxt >= 0.0:
		hall._words(v, "Collect, and %s gets in next." % str(_roster(nxt).get("name", "")), 24)


# ── The two upgrades ──────────────────────────────────────────────────────────

func _level(kind: String) -> int:
	return int(Js.num(st().get("drillLevel" if kind == "drill" else "storesLevel")))


func _ladder_art(kind: String, lv: int) -> Texture2D:
	return Skipper.tex("crew/hall-%s-%d.png" % [kind, lv])


## What a level gives: the number and its words.
func _gives(kind: String, lv: int) -> Array:
	if kind == "drill":
		return [Js.thousands(Bunks.rate_per_hour(lv)), "XP an hour"]
	var hrs: int = int(Bunks.cap_hours(lv))
	return [str(hrs), "hour at a time" if hrs == 1 else "hours at a time"]


func _ladder_side(v: VBoxContainer) -> void:
	var kind: String = str(hall._pick["kind"])
	var lv: int = _level(kind)
	hall._picture(v, "", 0.4, {}, _ladder_art(kind, mini(6, lv + 1)))
	hall._title(v, "Train faster" if kind == "drill" else "Train longer")
	if lv >= 6:
		Side.numbers(v, [_gives(kind, lv)])
		hall._words(v, "Fully upgraded.", 26)
		return
	hall._words(v, "XP an hour" if kind == "drill" else "Hours at a time", 26)
	Side.numbers(v, [[_gives(kind, lv)[0], "Now"], [_gives(kind, lv + 1)[0], "Next"]])
	hall._field.gap(14, v)
	var cost: float = float((Bunks.b()["drillCost"] if kind == "drill" else Bunks.b()["storesCost"])[lv - 1])
	var locked: bool = int(Js.num(st().get("hallTier"))) < lv + 1
	var b: Side.Tag = Side.Tag.new("Needs a bigger hall" if locked else "Upgrade for %s ⟡" % Js.thousands(cost))
	b.disabled = locked or Js.num(st().get("doubloons")) < cost
	b.pressed.connect(func() -> void:
		var h: CrewHall = hall
		var r: Dictionary = await h._act("buyHallUpgrade", [kind])
		if r.has("state"):
			Sound.chest(true)
			Rumble.buzz([0, 30, 30, 50])
			h._draw_room())
	v.add_child(b)


# ── The deep's offer ──────────────────────────────────────────────────────────

func _offer_side(v: VBoxContainer) -> void:
	var m: Dictionary = hall._pick
	hall._picture(v, str(m.get("filename", "")), 0.4, hall._worn(m), null, hall._shine_of(m))
	hall._title(v, str(m.get("name", "")))
	hall._words(v, "Slept in the Leviathan bunk, and woke up different.", 26)
	hall._field.gap(14, v)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 36)
	v.add_child(row)
	for o: Array in [["Keep", Bunks.net_trait(Js.list(m.get("effects"))), false], ["Take", Bunks.net_trait([m["pendingTrait"]]), true]]:
		var t: Array = o[1]
		var lab: String = str(Js.obj(Crew.t().get("traitLabels")).get("%d,%d,%d" % [int(t[0]), int(t[1]), int(t[2])], ""))
		var bits: Array = []
		for k: int in 3:
			if int(t[k]) != 0:
				bits.append("%s %+d" % [["Power", "Dodge", "Fortune"][k], int(t[k])])
		var one: VBoxContainer = VBoxContainer.new()
		one.add_theme_constant_override("separation", 6)
		row.add_child(one)
		var b: Side.Tag = Side.Tag.new("%s %s" % [o[0], lab if lab != "" else "no trait"])
		b.pressed.connect(func() -> void: _answer(m, o[2]))
		one.add_child(b)
		Side.word(one, ", ".join(PackedStringArray(bits)) if not bits.is_empty() else "No effect", 23, Side.ink(true), true, "read")


func _answer(m: Dictionary, take: bool) -> void:
	var h: CrewHall = hall
	var r: Dictionary = await h._act("resolveTraitOffer", [m["id"], take])
	if not r.has("state"):
		return
	if take:
		Sound.seal(true)
	else:
		Sound.slack()
	h._pick = {}
	h._draw_room()


# ── Putting a hand in, and taking them out ────────────────────────────────────

## An empty bunk: the list becomes the crew who can take it, and only them.
func pick_for(slot: int) -> void:
	hall._ask = { "kind": "train", "slot": slot, "hours": int(Js.num(st().get("capHours"))) }
	hall._pick = {}
	hall._pick_kind = ""
	hall._draw_room()


func train_list() -> void:
	var slot: int = int(hall._ask["slot"])
	hall._says("Who trains in the Leviathan bunk?" if slot == 5 else ("Who trains next?" if slot < 0 else "Who trains?"))
	var lined: Array = Bunks.line(hall.session.store).map(func(e: Dictionary) -> float: return float(e["crew_id"])) if slot < 0 else []
	var bunked: Array = Js.list(st().get("bunkedCrewIds")).map(func(x: Variant) -> float: return float(x))
	var out: int = 0
	var any: bool = false
	for mem: Dictionary in Js.list(st().get("roster")):
		if bunked.has(float(mem["id"])) or lined.has(float(mem["id"])) or mem.get("pendingTrait") != null or mem.get("raidSlot") != null or mem.get("voyageSlot") != null or not Bunks.can_bunk(Js.num(mem.get("xp")), float(slot)):
			out += 1
			continue
		any = true
		hall._pick_first(["train"], "train", mem)
		hall._hand_line(mem, "train")
	if out > 0:
		hall._field.gap(12, hall._list)
		hall._says(("%s busy, in line already or fully trained." if slot < 0 else "%s busy or fully trained.") % ("Everyone is" if not any else "1 other is" if out == 1 else "%d others are" % out))
	hall._ask_foot("Back to the bunks")


func _train_side(v: VBoxContainer) -> void:
	var m: Dictionary = hall._pick
	var slot: int = int(hall._ask["slot"])
	var hours: int = int(hall._ask["hours"])
	hall._picture(v, str(m.get("filename", "")), 0.42, hall._worn(m), null, hall._shine_of(m))
	hall._title(v, str(m.get("name", "")))
	hall._words(v, "%s, level %d" % [hall._kind_words(m), Crew.level(Js.num(m.get("xp")))], 26)
	Side.numbers(v, [["+%s" % Js.thousands(floor(Bunks.rate_per_hour(st().get("drillLevel")) * hours)), "XP"], [hours, "Hour" if hours == 1 else "Hours"]])
	if slot == 5:
		var row: HBoxContainer = HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		v.add_child(row)
		for h: int in range(1, int(Js.num(st().get("capHours"))) + 1):
			var b: Side.Tag = Side.Tag.new("%dh" % h, true, true, h != hours)
			b.pressed.connect(func() -> void:
				hall._ask["hours"] = h
				Sound.plip()
				hall._draw_room())
			row.add_child(b)
	hall._field.gap(14, v)
	var go: Side.Tag = Side.Tag.new(("Line %s up" if slot < 0 else "Train %s") % str(m.get("name", "")))
	go.pressed.connect(func() -> void: _put_in(slot, float(m["id"]), hours))
	v.add_child(go)


func _put_in(slot: int, crew_id: float, hours: int) -> void:
	var h: CrewHall = hall
	var r: Dictionary = await h._act("lineUp" if slot < 0 else "bunkCrew", [crew_id] if slot < 0 else [crew_id, float(slot), float(hours)])
	if not r.has("state"):
		return
	Sound.seal(false)
	Rumble.tap(14)
	h._end_ask()


## A finished stint collected: the hand rises, the XP counts in, the levels
## tick up, then any draw from the deep and any promotion.
func collect(b: Dictionary, op: String = "collectBunk") -> void:
	var before: Dictionary = (b["member"] as Dictionary).duplicate()
	var h: CrewHall = hall
	if h._busy:
		return
	h._busy = true
	var r: Variant = await h.session.act(op, [float(before.get("id", -1))])
	var promos: Variant = await h.session.act("checkPromotions")
	h.session.persist()
	h._busy = false
	if not (r is Dictionary) or (r as Dictionary).has("error"):
		h._note(str((r as Dictionary).get("error", "Could not collect.")) if r is Dictionary else "Could not collect.")
		return
	var res: Dictionary = r
	var wake: WakeMoment = WakeMoment.new()
	wake.member = before
	wake.grant = Js.list(res.get("grants"))[0] if not Js.list(res.get("grants")).is_empty() else {}
	wake.leviathan = Bunks.is_leviathan(float(b["slot"]))
	wake.from_rect = h._art.get_global_rect() if h._art != null and is_instance_valid(h._art) else h.get_global_rect()
	wake.hall = h
	h.add_child(wake)
	await wake.done
	if not is_instance_valid(h) or not h.is_inside_tree():
		return
	h._state = res["state"]
	h._draw_room()
	if res.has("next"):
		h._note("%s is in the bunk now." % res["next"], true)
	elif res.get("again") == true:
		h._note("%s is training again." % str(before.get("name", "")), true)
	_promote(h, Js.list(promos))


## Any promotions, one card after another. Static so the coroutine outlives
## this HallBunks, which the redraw above freed: awaiting on self would drop
## every card after the first.
static func _promote(h: CrewHall, promos: Array) -> void:
	for p: Variant in promos:
		if not is_instance_valid(h):
			return
		var pc: PromotionCard = PromotionCard.new()
		pc.promo = p
		h.add_child(pc)
		await pc.done
