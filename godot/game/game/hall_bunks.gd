class_name HallBunks
extends VBoxContainer
## THE BUNKS ROOM OF THE CREW HALL. Rules: core/bunks.gd. On the night paper,
## inside game/crew_hall.gd. Laid out again on 2026-12-28 (Kong: "atrocious and
## convoluted"): one row of beds, one thing to do on each, two upgrades.
##
##   THE BUNKS  only the beds you have, painted to the hall's tier; the sixth
##              is the Leviathan's. Press an empty one to choose who trains,
##              a finished one to collect (game/bunk_tile.gd). Collecting
##              plays game/wake_moment.gd, then any promotion card.
##   THE DEEP   the Leviathan bunk's new trait, offered beside the one they
##              have: keep or take. One offer at a time.
##   UPGRADES   faster training (drills) and longer training (stores): what
##              it is now, what the next gives, one button.

const LEVIATHAN: Color = Color("#3fd6c4")
const GOLD: Color = Paper.NIGHT_GOLD

var hall: CrewHall
var _tiles: Array = []


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	build()


func st() -> Dictionary:
	return hall._state


func build() -> void:
	for c: Node in get_children():
		c.queue_free()
	_tiles.clear()
	var s: Dictionary = st()
	var tier: int = int(Js.num(s.get("hallTier")))
	var slots: int = int(Crew.hall_def(tier)["bunks"])
	# One offer from the deep at a time; the next follows its answer.
	var waiting: Array = Js.list(s.get("roster")).filter(func(m: Dictionary) -> bool: return m.get("pendingTrait") != null)
	if not waiting.is_empty():
		add_child(_offer_card(waiting[0]))
		Paper.rule(self)
	Paper.text(self, "Crew in a bunk earn XP while you do other things.", "note", Paper.ink_soft(), true)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(row)
	var who: Dictionary = {}
	for k: String in Js.obj(s.get("bunkTerms")):
		var t: Dictionary = s["bunkTerms"][k]
		who[int(Js.num(t.get("slot")))] = { "crewId": k, "terms": t }
	for i: int in slots:
		var tile: BunkTile = BunkTile.new()
		tile.owner_room = self
		tile.slot = i
		tile.art = Skipper.tex("crew/bunk-leviathan.png" if i == 5 else "crew/bunk-%d.png" % mini(5, tier))
		if who.has(i):
			tile.terms = who[i]["terms"]
			tile.member = _member(float(who[i]["crewId"]))
		row.add_child(tile)
		_tiles.append(tile)
	if slots < 6:
		var more: Label = Paper.text(self, "A bigger hall adds another bunk.", "small", Paper.ink_faint())
		more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Paper.rule(self)
	var lad: HBoxContainer = HBoxContainer.new()
	lad.add_theme_constant_override("separation", 28)
	add_child(lad)
	lad.add_child(_ladder("drill"))
	lad.add_child(_ladder("stores"))


func _member(id: float) -> Dictionary:
	for m: Dictionary in Js.list(st().get("roster")):
		if float(m["id"]) == id:
			return m
	return {}


# ── The two upgrades ──────────────────────────────────────────────────────────

func _ladder(kind: String) -> Control:
	var s: Dictionary = st()
	var drill: bool = kind == "drill"
	var lv: int = int(Js.num(s.get("drillLevel" if drill else "storesLevel")))
	var box: HBoxContainer = HBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 14)
	var art: TextureRect = TextureRect.new()
	art.texture = Skipper.tex("crew/hall-%s-%d.png" % ["drill" if drill else "stores", lv])
	art.custom_minimum_size = Vector2(96, 96)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(art)
	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	box.add_child(v)
	var says: Callable = func(l: int) -> String:
		if drill:
			return "%s XP an hour" % Js.thousands(Bunks.rate_per_hour(l))
		var hrs: int = int(Bunks.cap_hours(l))
		return "%d hour%s" % [hrs, "" if hrs == 1 else "s"]
	Paper.text(v, "Training speed" if drill else "Training time", "small", Paper.ink_soft())
	Paper.text(v, str(says.call(lv)), "title", Paper.ink())
	if lv >= 6:
		Paper.text(v, "Fully upgraded", "small", Paper.ink_faint())
		return box
	var cost: float = float((Bunks.b()["drillCost"] if drill else Bunks.b()["storesCost"])[lv - 1])
	Paper.text(v, ("Next: %s" if drill else "Next: %s, so you visit less often") % str(says.call(lv + 1)), "small", Paper.ink_soft(), true)
	var locked: bool = int(Js.num(s.get("hallTier"))) < lv + 1
	var b: Pane.PaneButton = Paper.button("Needs a bigger hall" if locked else "Upgrade  ·  %s ⟡" % Js.thousands(cost), not locked)
	b.disabled = locked or Js.num(s.get("doubloons")) < cost
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(func() -> void:
		var r: Dictionary = await hall._act("buyHallUpgrade", [kind])
		if r.has("state"):
			Sound.chest(true)
			Rumble.buzz([0, 30, 30, 50])
			hall._draw_room()
			_flourish(hall))
	v.add_child(b)
	return box


## A bought tier: the redrawn bunks room warms gold for a beat and settles.
## Static, and every callback and tween is owned by the hall: the redraw has
## already pulled this HallBunks out of the tree and queued it free, so
## nothing after it may run on self.
static func _flourish(h: CrewHall) -> void:
	pass_on_next(h, func() -> void:
		for n: Node in h.find_children("", "HallBunks", true, false):
			var tw: Tween = h.create_tween()
			tw.tween_property(n, "modulate", Color(1.15, 1.1, 0.95), 0.15)
			tw.tween_property(n, "modulate", Color.WHITE, 0.4))


## Runs `f` on the next frame through the hall's tree (this sheet may already
## be out of it, see _flourish).
static func pass_on_next(h: CrewHall, f: Callable) -> void:
	h.get_tree().process_frame.connect(f, CONNECT_ONE_SHOT)


# ── The deep's offer ──────────────────────────────────────────────────────────

func _offer_card(m: Dictionary) -> Control:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	var pic: TextureRect = TextureRect.new()
	pic.texture = hall._thumb(str(m.get("filename", "")))
	pic.custom_minimum_size = Vector2(110, 90)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(pic)
	var says: Label = Paper.text(h, "The deep offers %s a new trait." % str(m.get("name", "")), "body_strong", Paper.ink(), true)
	says.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	says.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_trait_choice("Keep", Bunks.net_trait(Js.list(m.get("effects"))), func() -> void: _answer(m, false, h)))
	h.add_child(_trait_choice("Take", Bunks.net_trait([m["pendingTrait"]]), func() -> void: _answer(m, true, h)))
	return h


## One of the two traits: its name, what it does, and the button that picks it.
func _trait_choice(verb: String, t: Array, pick: Callable) -> Control:
	var v: VBoxContainer = VBoxContainer.new()
	v.custom_minimum_size = Vector2(230, 0)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_theme_constant_override("separation", 4)
	var lab: String = str(Js.obj(Crew.t().get("traitLabels")).get("%d,%d,%d" % [int(t[0]), int(t[1]), int(t[2])], ""))
	var bits: Array = []
	for k: int in 3:
		if int(t[k]) != 0:
			bits.append("%s %+d" % [["Power", "Dodge", "Fortune"][k], int(t[k])])
	var b: Pane.PaneButton = Paper.button("%s %s" % [verb, lab if lab != "" else "no trait"])
	b.pressed.connect(pick)
	v.add_child(b)
	var l: Label = Paper.text(v, "  ".join(PackedStringArray(bits)) if not bits.is_empty() else "No effect", "small", Paper.ink_soft())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return v


func _answer(m: Dictionary, take: bool, card: Control) -> void:
	var r: Dictionary = await hall._act("resolveTraitOffer", [m["id"], take])
	if not r.has("state"):
		return
	if take:
		Sound.seal(true)
	else:
		Sound.slack()
	var tw: Tween = Motion.leave(card, false)
	if tw != null:
		await tw.finished
	hall._draw_room()


# ── Putting a hand in, and taking them out ────────────────────────────────────

## An empty bunk pressed: the crew who can take it, and only them, on a
## sheet of its own over the hall (Picker: Escape or B closes only it).
func pick_for(tile: BunkTile) -> void:
	var pk: Picker = Picker.new()
	hall.add_child(pk)
	var v: VBoxContainer = pk.body
	Paper.night = true
	var lev: bool = Bunks.is_leviathan(float(tile.slot))
	Paper.header(v, "Who trains in the Leviathan bunk?" if lev else "Who trains?", "", pk.close)
	var cap: int = int(Js.num(st().get("capHours")))
	var hours: Array = [cap]
	if lev:
		Paper.text(v, "They earn XP and come out with the offer of a new trait. You can keep the old one.", "note", Paper.ink_soft(), true)
		var hr: HBoxContainer = HBoxContainer.new()
		hr.add_theme_constant_override("separation", 6)
		v.add_child(hr)
		var lab: Label = Paper.text(hr, "For how long?", "body_strong", Paper.ink())
		lab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		# The stint lengths as tabs: the one chosen is inked and underlined.
		var opts: Array = []
		for h: int in range(1, cap + 1):
			opts.append([h, "%dh" % h])
		var holder: HBoxContainer = HBoxContainer.new()
		hr.add_child(holder)
		var paint: Array = [Callable()]
		paint[0] = func() -> void:
			for c: Node in holder.get_children():
				holder.remove_child(c)
				c.queue_free()
			Paper.tabs(holder, opts, hours[0], func(h: Variant) -> void:
				hours[0] = int(h)
				Sound.plip()
				(paint[0] as Callable).call(), true)
		(paint[0] as Callable).call()
		# The paint calls itself, so it holds itself: let go with the sheet.
		holder.tree_exiting.connect(func() -> void: paint[0] = Callable())
	else:
		Paper.text(v, "%s XP, in %d hour%s. They stay in the bunk until it is done." % [Js.thousands(floor(Bunks.rate_per_hour(st().get("drillLevel")) * cap)), cap, "" if cap == 1 else "s"], "note", Paper.ink_soft(), true)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UiTheme.night_scroll(scroll)
	v.add_child(scroll)
	var cards: HFlowContainer = HFlowContainer.new()
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("h_separation", 8)
	cards.add_theme_constant_override("v_separation", 8)
	scroll.add_child(cards)
	var bunked: Array = Js.list(st().get("bunkedCrewIds")).map(func(x: Variant) -> float: return float(x))
	var out: int = 0
	for mem: Dictionary in Js.list(st().get("roster")):
		if bunked.has(float(mem["id"])) or mem.get("pendingTrait") != null or mem.get("raidSlot") != null or mem.get("voyageSlot") != null or not Bunks.can_bunk(Js.num(mem.get("xp")), float(tile.slot)):
			out += 1
			continue
		var cb: Button = Button.new()
		cb.flat = true
		cb.custom_minimum_size = Vector2(112, 160)
		var cv: VBoxContainer = VBoxContainer.new()
		cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_theme_constant_override("separation", 0)
		cb.add_child(cv)
		var pic: TextureRect = TextureRect.new()
		pic.texture = hall._thumb(str(mem.get("filename", "")))
		pic.custom_minimum_size = Vector2(0, 110)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(pic)
		var nl: Label = Paper.text(cv, str(mem.get("name", "")), "small", Paper.ink())
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.clip_text = true
		var sl: Label = Paper.text(cv, "Level %d" % Crew.level(Js.num(mem.get("xp"))), "small", Paper.ink_soft())
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		CrewHall.art_hover(cb, pic)
		var mid: float = float(mem["id"])
		cb.pressed.connect(func() -> void:
			pk.close()
			_put_in(tile, mid, hours[0]))
		cards.add_child(cb)
	if out > 0:
		Paper.text(v, "%s busy or fully trained." % ("Everyone is" if cards.get_child_count() == 0 else "1 other is" if out == 1 else "%d others are" % out), "small", Paper.ink_faint())
	Paper.night = false


func _put_in(tile: BunkTile, crew_id: float, hours: int) -> void:
	var r: Dictionary = await hall._act("bunkCrew", [crew_id, float(tile.slot), float(hours)])
	if not r.has("state"):
		hall._draw_room()
		return
	Sound.seal(false)
	Rumble.tap(14)
	var h: CrewHall = hall
	var slot: int = tile.slot
	h._draw_room()
	_tuck_next(h, slot)


## The new tile tucks its hand in (a drop and a settle). Static so the frame
## callback is not bound to this HallBunks, which the redraw just freed.
static func _tuck_next(h: CrewHall, slot: int) -> void:
	pass_on_next(h, func() -> void:
		for t: BunkTile in h.find_children("", "BunkTile", true, false):
			if t.slot == slot:
				t.tuck_in())


## A finished stint pressed: the hand rises, the XP counts in, the levels
## tick up, then any draw from the deep and any promotion.
func collect(tile: BunkTile) -> void:
	var cid: float = float(tile.member.get("id", -1))
	var before: Dictionary = tile.member.duplicate()
	if hall._busy:
		return
	hall._busy = true
	var r: Variant = await hall.session.act("collectBunk", [cid])
	var promos: Variant = await hall.session.act("checkPromotions")
	hall.session.persist()
	hall._busy = false
	if not (r is Dictionary) or (r as Dictionary).has("error"):
		hall._note(str((r as Dictionary).get("error", "Could not collect.")) if r is Dictionary else "Could not collect.")
		return
	var res: Dictionary = r
	var grant: Dictionary = Js.list(res.get("grants"))[0] if not Js.list(res.get("grants")).is_empty() else {}
	var wake: WakeMoment = WakeMoment.new()
	wake.member = before
	wake.grant = grant
	wake.leviathan = Bunks.is_leviathan(float(tile.slot))
	wake.from_rect = tile.get_global_rect()
	wake.hall = hall
	hall.add_child(wake)
	await wake.done
	var h: CrewHall = hall
	h._state = res["state"]
	h._draw_room()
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


## THE BUNK PICKER'S SHEET: its own scrim and night paper over the hall
## (Paper.open). Escape, the pad's B, the scrim or Close shut only this sheet,
## never the hall behind it.
class Picker:
	extends Control
	var body: VBoxContainer
	var _parts: Dictionary = {}

	func _init() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _ready() -> void:
		_parts = Paper.open(self, Vector2(900, 560), true, close, 22)
		body = _parts["body"]

	func close() -> void:
		if Motion.closing(self):
			return
		Paper.close(self, _parts)

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("fish_back"):
			get_viewport().set_input_as_handled()
			close()
