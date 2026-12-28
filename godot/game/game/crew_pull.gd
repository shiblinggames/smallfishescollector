extends RefCounted
## THE PULL (Kong, 2026-10-10: "it should feel more like a game gacha style
## since that's what you're using to roll for better crew"). A notice posted in
## the Crew Hall (game/crew_hall.gd preloads this; no class_name, so no
## --import): its name large on the open sea and three sealed cards under it.
## Presentation only: every card shows exactly the board the rules returned
## (core/crew.gd), in its slot; nothing here rolls.
##
## The cards slide in (Stage.run "pull"), and each seal glows its rarity before
## it turns (none for a common, a soft shimmer for a rare, rays for an epic); a
## legendary is always turned LAST, after a held pause, and breaks open with a
## gold column of light and sparks, drawn in code on the card (no screen
## shake). Any press turns the rest at once (Stage.skip). The free board at
## sunrise gets the light version ("light": slide in, turn, no tell).
##
## Turned, there is no card any more (Kong, 2026-12-28: no panels): the
## painting stands on the sea with its name; a face never had before is marked
## NEW, and each says their one line, typed for a moment (port_rules
## crewQuips). Hiring happens afterwards, in the hall's own list.
## Sounds made in code (Sound.wax_crack, card_flip, fanfare).

## A card, and the gaps the stage keeps round them.
const CARD: Vector2 = Vector2(224, 292)
const GAP: float = 40.0
## The notice's name over them, and the room under them for their lines.
const STRIP: float = 100.0
const FOOT: float = 70.0
const PAD: float = 12.0
## Sealing wax, and a card's back.
const WAX: Color = Color(0.6, 0.14, 0.12)
const BACK: Color = Color(0.215, 0.178, 0.15)


## A notice's cards and wax, by its id: the back, then the wax.
const LOOKS: Dictionary = { "captains_proclamation": [Color(0.36, 0.1, 0.1), Color(0.8, 0.6, 0.24)] }


## THREE SEALED CARDS HELD IN A HAND: a notice's picture, at any size. On the
## sea (alive) they sway a little.
class Fan:
	extends Control
	var id: String
	var alive: bool
	var _t: float = 0.0

	func _init(notice: String, moves: bool) -> void:
		id = notice
		alive = moves
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(moves)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var h: float = size.y * 0.8
		var w: float = h * 0.74
		var lk: Array = look(id)
		var back: Color = lk[0] if LOOKS.has(id) else Paper.tone(lk[0])
		var foot: Vector2 = Vector2(size.x / 2.0, size.y * 1.12)
		for i: int in 3:
			var k: float = float(i) - 1.0
			var a: float = k * 0.27 + (sin(_t * 0.9 + i * 0.8) * 0.018 if alive else 0.0)
			draw_set_transform(foot, a, Vector2.ONE)
			var at: Vector2 = Vector2(-w / 2.0, -size.y * 1.07 + absf(k) * h * 0.02)
			var c: Color = back.lightened(0.06).darkened(0.34 - 0.17 * i)
			Side.slip(self, PackedVector2Array([at + Vector2(w * 0.01, h * 0.015), at + Vector2(w, 0), at + Vector2(w * 0.98, h), at + Vector2(0, h * 0.985)]), c)
			var shade: float = h * 0.02
			draw_line(at + Vector2(0, h * 0.02), at + Vector2(0, h * 0.98), c.darkened(0.35), maxf(1.0, shade), true)
			seal(self, at + Vector2(w, h) / 2.0, h * 0.13, lk[1])
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	static func look(id: String) -> Array:
		return LOOKS.get(id, [BACK, WAX])

	## Sealing wax, r across from its middle: an uneven blob, a pressed ring, a star.
	static func seal(on: CanvasItem, at: Vector2, r: float, wax: Color) -> void:
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in 28:
			var a: float = TAU * i / 28.0
			pts.append(at + Vector2(cos(a), sin(a)) * r * (1.0 + 0.07 * sin(a * 5.0 + 0.7) + 0.04 * sin(a * 9.0 + 2.0)))
		on.draw_colored_polygon(pts, wax)
		on.draw_arc(at, r * 0.64, 0.0, TAU, 32, wax.darkened(0.3), maxf(1.0, r * 0.07), true)
		on.draw_arc(at, r * 0.64, -2.2, -0.6, 12, wax.lightened(0.25), maxf(1.0, r * 0.04), true)
		var star: PackedVector2Array = PackedVector2Array()
		for i: int in 8:
			star.append(at + Vector2.from_angle(-PI / 2.0 + TAU * i / 8.0) * r * (0.36 if i % 2 == 0 else 0.14))
		on.draw_colored_polygon(star, wax.darkened(0.25))


## The words for where a notice is found, by drop source (crewPort.noticeDrops).
const SOURCE_WORDS: Dictionary = { "casket": "caskets", "crate": "crates", "voyage": "voyages" }


# ── Words from the rules' numbers ─────────────────────────────────────────────

## The chance a board of `faces` shows at least one face of rarity r (1-4),
## from a notice's weights (per face, as Crew.roll_rarity reads them).
static func board_chance(weights: Array, r: int, faces: int) -> float:
	var total: float = 0.0
	for w: Variant in weights:
		total += float(w)
	if total <= 0.0 or weights.size() < r:
		return 0.0
	return 1.0 - pow(1.0 - float(weights[r - 1]) / total, faces)


static func one_in(p: float) -> String:
	return "1 in %d" % maxi(1, roundi(1.0 / p))


## Where a notice comes from, in a few words (the drop tables that hold it).
static func found_in(id: String) -> String:
	var where: Array = []
	var drops: Dictionary = Js.obj(Crew.port().get("noticeDrops"))
	for src: Variant in drops:
		for tier: Variant in Js.obj(drops[src]):
			if Js.obj(drops[src][tier]).has(id) and SOURCE_WORDS.has(src) and not where.has(SOURCE_WORDS[src]):
				where.append(SOURCE_WORDS[src])
	if where.is_empty():
		return "Not found anywhere yet"
	var last: String = where.pop_back()
	return "Found in %s" % (("%s and %s" % [", ".join(PackedStringArray(where)), last]) if not where.is_empty() else last)


## Time left to the next board on the sea's clock (a sea day is boardEveryMs
## of real time, 24 sea hours): "in 3h 12m".
static func sea_left(left_ms: float, every_ms: float) -> String:
	var m: int = int(ceil(maxf(0.0, left_ms) / every_ms * 1440.0))
	if m >= 60:
		return "in %dh %dm" % [m / 60, m % 60]
	return "in %dm" % maxi(1, m)


# ── A card ────────────────────────────────────────────────────────────────────

## ONE RECRUIT: a card face down under a wax seal until it turns, then the
## painting itself with its name and who they are. Epics and legendaries keep
## a soft glow of their colour behind them.
class Card:
	extends Control
	var c: Dictionary
	var rar: int = 1
	var rc: Color
	var sealed: bool = false
	## The notice it came by: its back and its wax (look).
	var back: Color = BACK
	var wax: Color = WAX
	var revealed: bool = true
	## The seal's tell (0 to 1) and its clock.
	var tell: float = 0.0
	var _t: float = 0.0
	## The glow that lingers behind an epic or a legendary (0 to 1).
	var linger: float = 0.0
	var face: Control
	var pic: TextureRect
	var fx: Control
	var stamp_layer: Control
	## The legendary's column of light (0 to 1, -1 none) and its sparks.
	var beam: float = -1.0
	var _sparks: Array = []
	var _flipping: bool = false
	## Never had before (the rules' isNew): NEW thumped on as it turns
	## (new_k 0 to 1; -1 for none).
	var is_new: bool = false
	var new_k: float = -1.0
	## Their one line, said as the card turns on a reveal (speak).
	var quip: String = ""
	var speak: bool = false
	var _quip_l: Label
	var _quip_tw: Tween

	func _init(card: Dictionary, painting: Texture2D) -> void:
		c = card
		rar = clampi(int(Js.num(c.get("rarity"))), 1, 4)
		rc = CrewHall.rarity_color(rar)
		size = CARD
		custom_minimum_size = CARD
		pivot_offset = CARD / 2.0
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		face = Control.new()
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(face)
		pic = Side.picture(face, painting, 0.0)
		pic.position = Vector2(-14, 0)
		pic.size = Vector2(CARD.x + 28, CARD.y - 74)
		var v: VBoxContainer = VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.position = Vector2(-20, CARD.y - 74)
		v.size = Vector2(CARD.x + 40, 74)
		v.add_theme_constant_override("separation", -4)
		face.add_child(v)
		Side.fit(Side.word(v, str(c.get("name", "")), 34, Paper.NIGHT_INK, true), CARD.x + 30, 34, 20)
		var cls: Dictionary = Crew.class_of(str(c.get("slug", "")))
		Side.word(v, ("%s %s" % [["Common", "Rare", "Epic", "Legendary"][rar - 1], cls.get("name", "")]).strip_edges(), 19, Paper.NIGHT_INK, true, "read")
		_quip_l = Side.word(face, "", 18, Paper.NIGHT_INK, true, "read", true)
		_quip_l.position = Vector2(-12, CARD.y + 6)
		_quip_l.size = Vector2(CARD.x + 24, 60)
		fx = Control.new()
		fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var add: CanvasItemMaterial = CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		fx.material = add
		fx.draw.connect(_draw_fx)
		add_child(fx)
		stamp_layer = Control.new()
		stamp_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stamp_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stamp_layer.draw.connect(_draw_new)
		add_child(stamp_layer)
		Side.shine(pic, CrewHall.rare_name(c))
		set_process(false)

	## What the hall adds: never had before, and the line to say.
	func dress(fresh: bool, line: String) -> void:
		is_new = fresh and c.get("recruited") != true
		new_k = 1.0 if is_new else -1.0
		quip = line

	## THEIR LINE: typed under them, held a moment, then gone.
	func say() -> void:
		if quip == "":
			return
		if _quip_tw != null:
			_quip_tw.kill()
		_quip_l.text = "\u201C%s\u201D" % quip
		_quip_l.visible_ratio = 0.0
		_quip_tw = create_tween()
		_quip_tw.tween_property(_quip_l, "visible_ratio", 1.0, clampf(quip.length() * 0.028, 0.45, 1.3))

	## Face down under its seal (the pull starts here).
	func seal_up() -> void:
		sealed = true
		revealed = false
		face.visible = false
		stamp_layer.visible = false
		linger = 0.0
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		if beam >= 0.0 or not _sparks.is_empty():
			for s: Dictionary in _sparks:
				s["life"] = float(s["life"]) + delta
				s["v"] = (s["v"] as Vector2) * (1.0 - 1.6 * delta) + Vector2(0, -40.0 * delta)
				s["p"] = (s["p"] as Vector2) + (s["v"] as Vector2) * delta
			_sparks = _sparks.filter(func(s: Dictionary) -> bool: return float(s["life"]) < float(s["max"]))
			fx.queue_redraw()
		if sealed and tell > 0.0:
			queue_redraw()
		if not sealed and beam < 0.0 and _sparks.is_empty():
			set_process(false)

	## The seal's tell in its rarity's colour, rising to `to` over `dur`.
	func tell_to(to: float, dur: float) -> Tween:
		var tw: Tween = create_tween()
		Motion.ease_rise(tw, self, "tell", to, dur)
		return tw

	## Turn it over: a squeeze to nothing across, the face, back out (a
	## legendary breaks open as it lands, burst()). Once only.
	func flip(quick: bool = false, crack: bool = false) -> Tween:
		if _flipping or not sealed:
			return null
		_flipping = true
		if crack:
			Sound.wax_crack()
		var tw: Tween = create_tween()
		var half: float = 0.08 if quick else 0.11
		Motion.ease_exit(tw, self, "scale:x", 0.0, half)
		tw.tween_callback(_turned)
		Motion.ease_rise(tw, self, "scale:x", 1.0, half + 0.05)
		return tw

	func _turned() -> void:
		_flipping = false
		sealed = false
		revealed = true
		tell = 0.0
		face.visible = true
		stamp_layer.visible = true
		queue_redraw()
		Sound.card_flip()
		if is_new:
			new_k = 0.0
			var tn: Tween = create_tween()
			tn.tween_interval(0.12)
			tn.tween_property(self, "new_k", 1.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tn.parallel().tween_method(func(_v: float) -> void: stamp_layer.queue_redraw(), 0.0, 1.0, 0.18)
		if speak:
			say()
		if rar >= 3:
			var tw: Tween = create_tween()
			Motion.ease_fade(tw, self, "linger", 1.0, 0.5)
			tw.parallel().tween_method(func(_v: float) -> void: queue_redraw(), 0.0, 1.0, 0.5)
		if rar >= 4:
			burst()

	## THE LEGENDARY BREAKS OPEN: a gold column of light up through the card
	## and a spray of sparks off the seal, drawn on the card itself.
	func burst() -> void:
		set_process(true)
		beam = 0.0
		var tw: Tween = create_tween()
		tw.tween_property(self, "beam", 1.0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void: beam = -1.0)
		for i: int in 46:
			var a: float = -PI / 2.0 + randf_range(-1.25, 1.25)
			_sparks.append({ "p": CARD / 2.0 + Vector2(randf_range(-20, 20), randf_range(-14, 14)), "v": Vector2.from_angle(a) * randf_range(90.0, 320.0), "life": 0.0, "max": randf_range(0.6, 1.4), "w": randf_range(5.0, 13.0) })

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		# The glow that stays behind an epic or a legendary.
		if linger > 0.0 and not sealed:
			var g: float = 1.0 if rar >= 4 else 0.7
			draw_texture_rect(FxSheet.glow(), r.grow_individual(70 * g, 60 * g, 70 * g, 60 * g), false, Color(rc, 0.32 * linger * g))
		if sealed:
			var jig: Vector2 = Vector2.ZERO
			if rar >= 4 and tell > 0.3:
				# A legendary's seal strains (the card only, a pixel or two).
				jig = Vector2(sin(_t * 47.0), cos(_t * 39.0)) * 1.4 * (tell - 0.3)
			draw_set_transform(jig, 0.0, Vector2.ONE)
			_draw_tell_back(r)
			# The back: one flat slip, cut a little askew.
			Side.slip(self, PackedVector2Array([Vector2(3, 4), Vector2(size.x - 1, 0), Vector2(size.x - 5, size.y - 2), Vector2(0, size.y - 6)]), Paper.tone(back) if back == BACK else back)
			_draw_seal(size / 2.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	## The tell behind the seal: none for a common; a soft shimmer for a rare;
	## rays for an epic; for a legendary, longer rays in gold and a glow that
	## swells while it is held.
	func _draw_tell_back(r: Rect2) -> void:
		if tell <= 0.0 or rar <= 1:
			return
		var c0: Vector2 = r.size / 2.0
		var col: Color = rc if rar < 4 else rc.lightened(0.25)
		var breathe: float = 0.85 + 0.15 * sin(_t * (6.0 if rar == 2 else 4.0))
		var gw: float = (120.0 if rar == 2 else (170.0 if rar == 3 else 260.0)) * breathe * tell
		draw_texture_rect(FxSheet.glow(), Rect2(c0 - Vector2(gw, gw), Vector2(gw, gw) * 2.0), false, Color(col, 0.55 * tell))

	func _draw_seal(at: Vector2) -> void:
		var col: Color = rc if rar < 4 else rc.lightened(0.25)
		# Rays from the seal (epic and legendary), over the card's back.
		if tell > 0.0 and rar >= 3:
			var n: int = 10 if rar == 3 else 14
			var reach: float = (56.0 if rar == 3 else 120.0) * tell
			for i: int in n:
				var a: float = _t * (0.35 if rar == 3 else 0.6) + TAU * i / float(n)
				var d: Vector2 = Vector2.from_angle(a)
				var side: Vector2 = d.orthogonal() * (5.0 if rar == 3 else 7.0)
				var p0: Vector2 = at + d * 24.0
				var p1: Vector2 = at + d * (24.0 + reach * (0.75 + 0.25 * sin(_t * 5.0 + i)))
				draw_colored_polygon(PackedVector2Array([p0 + side, p0 - side, p1]), Color(col, 0.55 * tell))
		if tell > 0.0 and rar >= 2:
			draw_texture_rect(FxSheet.glow(), Rect2(at - Vector2(54, 54), Vector2(108, 108)), false, Color(col, 0.8 * tell))
		Fan.seal(self, at, 38.0, wax.lerp(col, 0.25 * tell) if rar >= 2 else wax)

	func _draw_fx() -> void:
		if beam >= 0.0:
			var gold: Color = CrewHall.rarity_color(4).lightened(0.35)
			var a: float = minf(1.0, beam * 6.0) * (1.0 - smoothstep(0.35, 1.0, beam))
			var cx: float = size.x / 2.0
			var top: float = -260.0
			var w: float = size.x * (0.55 + 0.3 * beam)
			fx.draw_texture_rect(FxSheet.glow(), Rect2(cx - w, top, w * 2.0, size.y - top + 40.0), false, Color(gold, 0.5 * a))
			fx.draw_texture_rect(FxSheet.glow(), Rect2(cx - w * 0.28, top, w * 0.56, size.y - top + 20.0), false, Color(gold, 0.9 * a))
			fx.draw_texture_rect(FxSheet.glow(), Rect2(size / 2.0 - Vector2(150, 150), Vector2(300, 300)), false, Color(gold, 0.7 * a))
		for s: Dictionary in _sparks:
			var u: float = float(s["life"]) / float(s["max"])
			var w2: float = float(s["w"]) * (1.0 - u * 0.6)
			fx.draw_texture_rect(FxSheet.glow(), Rect2((s["p"] as Vector2) - Vector2(w2, w2), Vector2(w2, w2) * 2.0), false, Color(CrewHall.rarity_color(4).lightened(0.4), 1.0 - u))

	## NEW: the word at the painting's top left, thumped on as the card turns.
	func _draw_new() -> void:
		if new_k < 0.0:
			return
		var s: float = lerpf(1.7, 1.0, new_k)
		var a: float = clampf(new_k * 1.6, 0.0, 1.0)
		var f: Font = Kit.font("title", 800)
		stamp_layer.draw_set_transform(Vector2(14, 34), -0.14, Vector2(s, s))
		stamp_layer.draw_string_outline(f, Vector2(-20, 8), "NEW", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 7, Color(Side.OUTLINE, a))
		stamp_layer.draw_string(f, Vector2(-20, 8), "NEW", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(Paper.CHOSEN, a))
		stamp_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ── The board ─────────────────────────────────────────────────────────────────

## THE THREE FACES on the open sea, the notice's name over them. It lays its
## own children (no container) so the cards can slide and turn.
class Stage:
	extends Control
	signal finished
	var cards: Array = []
	var revealing: bool = false
	## Torn down for a fresh board (a press then has nothing to skip).
	var torn: bool = false
	var _tw: Tween
	var _title_l: Label

	func _init(t: String) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(3 * CARD.x + 2 * GAP + 2 * PAD, STRIP + CARD.y + FOOT)
		_title_l = Side.word(self, t, 54, Paper.NIGHT_INK, true)
		_title_l.size = Vector2(custom_minimum_size.x, 70)
		_title_l.pivot_offset = _title_l.size / 2.0

	func add_card(cd: Card) -> void:
		cards.append(cd)
		add_child(cd)
		cd.position = _slot(cards.size() - 1)

	func _slot(i: int) -> Vector2:
		return Vector2(PAD + i * (CARD.x + GAP), STRIP)

	## THE PULL, or the free board's light version. order: which cards turn
	## when (a legendary always last).
	func run(mode: String) -> void:
		revealing = true
		var order: Array = []
		for i: int in cards.size():
			if (cards[i] as Card).rar < 4:
				order.append(i)
		for i: int in cards.size():
			if (cards[i] as Card).rar >= 4:
				order.append(i)
		for i: int in cards.size():
			var cd: Card = cards[i]
			cd.speak = true
			cd.seal_up()
			cd.modulate.a = 0.0
			cd.position = _slot(i) + (Vector2(0, 46) if mode == "pull" else Vector2(36, 0))
		var pull: bool = mode == "pull"
		_tw = create_tween()
		if pull:
			_title_l.modulate.a = 0.0
			_title_l.scale = Vector2(1.3, 1.3)
			_tw.tween_property(_title_l, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			_tw.parallel().tween_property(_title_l, "modulate:a", 1.0, 0.14)
			_tw.tween_callback(func() -> void:
				Sound.seal(false)
				Rumble.buzz([0, 25]))
			_tw.tween_interval(0.12)
		# The cards come in, one after another.
		for i: int in cards.size():
			var cd: Card = cards[i]
			_tw.tween_callback(func() -> void:
				var t3: Tween = create_tween().set_parallel()
				Motion.ease_rise(t3, cd, "position", _slot(cards.find(cd)), 0.3)
				Motion.ease_fade(t3, cd, "modulate:a", 1.0, 0.18)
				if pull:
					Sound.plip())
			_tw.tween_interval(0.09)
		_tw.tween_interval(0.4 if pull else 0.25)
		for j: int in order.size():
			var cd2: Card = cards[order[j]]
			if not pull:
				_tw.tween_callback(func() -> void: cd2.flip(true))
				_tw.tween_interval(0.14)
				continue
			match cd2.rar:
				1:
					_tw.tween_interval(0.12)
				2:
					_tw.tween_callback(func() -> void:
						cd2.tell_to(1.0, 0.35)
						Sound.job_tick(5))
					_tw.tween_interval(0.5)
				3:
					_tw.tween_callback(func() -> void:
						cd2.tell_to(1.0, 0.5)
						Sound.charge())
					_tw.tween_interval(0.8)
				_:
					# The held pause, then the seal straining in gold.
					_tw.tween_interval(0.45)
					_tw.tween_callback(func() -> void:
						cd2.tell_to(1.0, 1.1)
						Sound.charge())
					_tw.tween_interval(1.35)
			_tw.tween_callback(func() -> void:
				cd2.flip(false, true)
				_turn_sound(cd2))
			_tw.tween_interval(0.3 if cd2.rar < 4 else 0.9)
		_tw.tween_callback(_end)

	## Over the card's own crack and flip: a rare's pluck, an epic's chest
	## chord, a legendary's fanfare.
	static func _turn_sound(cd: Card) -> void:
		match cd.rar:
			1:
				pass
			2:
				Sound.job_tick(9)
			3:
				Sound.chest(false)
				Rumble.buzz([0, 30])
			_:
				Sound.fanfare()
				Rumble.buzz([0, 40, 40, 80])

	## A press during the reveal: every card left turns at once.
	func skip() -> void:
		if not revealing or torn:
			return
		if _tw != null:
			_tw.kill()
		_title_l.modulate.a = 1.0
		_title_l.scale = Vector2.ONE
		for i: int in cards.size():
			var cd: Card = cards[i]
			cd.modulate.a = 1.0
			cd.position = _slot(i)
			cd.tell = 0.0
			if cd.sealed:
				cd.flip(true)
				cd.tell = 0.0
				if cd.rar >= 4:
					Sound.fanfare()
		_end()

	func _end() -> void:
		revealing = false
		finished.emit()

	## THE OLD BOARD TORN DOWN: each card flies up and off, a little turned,
	## one after another. The tween, to wait on.
	func tear_down() -> Tween:
		revealing = true
		torn = true
		if _tw != null:
			_tw.kill()
		var tw: Tween = create_tween().set_parallel()
		for i: int in cards.size():
			var cd: Card = cards[i]
			var dir: float = float(i - 1)
			Motion.ease_exit(tw, cd, "position", cd.position + Vector2(dir * 70.0, -120.0), 0.3).set_delay(i * 0.05)
			Motion.ease_exit(tw, cd, "rotation", dir * 0.22 + 0.06, 0.3).set_delay(i * 0.05)
			Motion.ease_exit(tw, cd, "modulate:a", 0.0, 0.3).set_delay(i * 0.05)
		Motion.ease_exit(tw, _title_l, "modulate:a", 0.0, 0.15)
		Sound.whoosh()
		return tw
