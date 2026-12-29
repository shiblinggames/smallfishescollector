class_name BattleLook
extends RefCounted
## THE FIGHT'S LOOK (Kong, 2026-10-03). The plates and the deck "look a bit
## elementary"; then, of a brass-trim pass: "I don't like the brass trim
## aesthetic. I like the flat, clean aesthetic look that we have still in the
## game." So: FLAT AND CLEAN, in the expedition side's night-paper browns.
## Solid fills, one faint hairline, rounded corners, a soft shadow at most; no
## rims, gloss, sheen or flourishes. Colour carries meaning only (green your
## line, red the enemy, gold a critical or what is chosen). Every captain wears
## their own avatar (CharacterAvatar, as the web's leaderboards show it);
## the orders carry drawn icons (no emoji). Everything draws onto a CanvasItem
## so the plates on the water, the deck and the turn track share one hand.

## The battle's named colours are aliases of Kit or Paper tokens (2026-10-09);
## a few drawn pieces below (the ball, the crew card's light) keep their own.
const LACQUER: Color = Paper.NIGHT_PAPER_DEEP
const LACQUER_HI: Color = Paper.NIGHT_PAPER_HI
const LACQUER_LO: Color = Paper.NIGHT_PAPER_LO
const HAIR: Color = Paper.NIGHT_HAIR
const CREAM: Color = Paper.NIGHT_INK
const MUTED: Color = Paper.NIGHT_INK_SOFT
const ALLY: Color = Kit.HELP
const ALLY_LO: Color = Paper.GREEN
const FOE: Color = Kit.HARM
const FOE_LO: Color = Paper.RED
const SHIELD: Color = Kit.SHIELD
const GOLD: Color = Kit.GOLD
## Outcomes: a heal, ice, fire, a critical, damage you take, and a plain word.
const HEAL: Color = Kit.HEAL
const ICE: Color = Kit.ICE
const FIRE: Color = Kit.FIRE
const CRIT: Color = Kit.GOLD
const DMG_TAKEN: Color = Kit.DMG_TAKEN
const WORD: Color = Paper.NIGHT_INK

static var _boxes: Dictionary = {}


## A rounded box (cached): fill, hairline, its width, corner radius, and a soft
## shadow (or a glow, in the shadow's colour).
static func box(bg: Color, rim: Color, rim_w: int, r: float, shadow: float = 0.0, shadow_col: Color = Color(0, 0, 0, 0.45)) -> StyleBoxFlat:
	# Keyed by integers, not formatted strings: dozens of boxes ask each frame.
	# Colours quantise to 8 bits a channel (as to_html did), so animated alphas
	# add at most 256 boxes a colour.
	var key: Vector4i = Vector4i(bg.to_rgba32(), rim.to_rgba32(), shadow_col.to_rgba32(), (rim_w & 0xFF) | ((int(r) & 0xFFF) << 8) | ((int(shadow) & 0xFFF) << 20))
	if _boxes.has(key):
		return _boxes[key]
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = rim
	s.set_border_width_all(rim_w)
	s.set_corner_radius_all(int(r))
	s.corner_detail = 12
	s.anti_aliasing = true
	if shadow > 0.0:
		s.shadow_color = shadow_col
		s.shadow_size = int(shadow)
		s.shadow_offset = Vector2(0, shadow * 0.3)
	_boxes[key] = s
	return s


static func draw_box(ci: CanvasItem, r: Rect2, s: StyleBoxFlat) -> void:
	s.draw(ci.get_canvas_item(), r)


## A flat dark slip, cut on the slant as every slip in the game is: no
## hairline, no round corners, no shadow. Lit (the one acting), it is more
## solid and a gold stroke runs under it.
static func panel(ci: CanvasItem, r: Rect2, radius: float = 12.0, alpha: float = 1.0, glow: float = 0.0, glow_col: Color = GOLD) -> void:
	var cut: float = minf(radius, 9.0)
	ci.draw_colored_polygon(PackedVector2Array([r.position, r.position + Vector2(r.size.x + cut * 0.5, -2.0), r.end + Vector2(-cut * 0.5, 0.0), Vector2(r.position.x + cut * 0.5, r.end.y + 2.0)]), Color(Paper.tone(LACQUER), (0.95 if glow > 0.0 else 0.8) * alpha))
	if glow > 0.0:
		FxSheet.stroke(ci, Vector2(r.position.x + cut, r.end.y + 6.0), Vector2(r.end.x - cut, r.end.y + 4.0), 6.0, Color(glow_col, (0.6 + 0.4 * glow) * alpha), true)


## A health bar: a flat trough, the pale trail where hull was just lost (it
## drains after the hit), the fill, and a shield as a thin bar along the top.
static func bar(ci: CanvasItem, r: Rect2, frac: float, trail: float, shield: float, hi: Color, _lo: Color, alpha: float = 1.0) -> void:
	slab(ci, r, Color(0, 0, 0, 0.5 * alpha))
	frac = clampf(frac, 0.0, 1.0)
	trail = clampf(trail, 0.0, 1.0)
	if trail > frac + 0.002:
		slab(ci, Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * trail), r.size.y)), Color(CREAM, 0.6 * alpha))
	if frac > 0.0:
		slab(ci, Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * frac), r.size.y)), Color(hi, alpha))
	if shield > 0.0:
		slab(ci, Rect2(r.position, Vector2(maxf(6.0, r.size.x * clampf(shield, 0.0, 1.0)), 5.0)), Color(SHIELD, alpha))


## A flat piece cut on the slant (a bar, a tag, a key): nothing in a fight is
## round-cornered or outlined.
static func slab(ci: CanvasItem, r: Rect2, col: Color) -> void:
	var c: float = clampf(r.size.y * 0.16, 1.0, 5.0)
	ci.draw_colored_polygon(PackedVector2Array([r.position, Vector2(r.end.x + c, r.position.y), Vector2(r.end.x - c, r.end.y), Vector2(r.position.x + c * 0.6, r.end.y)]), col)


## A cannonball: a flat dark disc with a faint ring; empty, the ring alone.
## A ball in the rack (Kong, 2026-10-09: loaded balls drawn black on the dark
## plate looked like nothing was gained): loaded, lit iron with a highlight;
## empty, a faint ring. pop (1 to 0, just loaded): it lands a size larger, in
## a ring of cream light, and settles.
static func ball(ci: CanvasItem, c: Vector2, rad: float, full: bool, alpha: float = 1.0, pop: float = 0.0) -> void:
	if full:
		var r: float = rad * (1.0 + 0.55 * pop * pop)
		if pop > 0.0:
			ci.draw_texture_rect(FxSheet.glow(), Rect2(c - Vector2(rad, rad) * 3.0, Vector2(rad, rad) * 6.0), false, Color(CREAM, 0.8 * pop * alpha))
		ci.draw_circle(c, r, Color(0.5, 0.51, 0.55, alpha).lerp(Color(CREAM, alpha), 0.5 * pop))
		ci.draw_circle(c + Vector2(r * 0.18, r * 0.2), r * 0.72, Color(0.24, 0.25, 0.28, 0.6 * alpha))
		ci.draw_circle(c + Vector2(-r * 0.34, -r * 0.34), r * 0.34, Color(0.9, 0.92, 0.95, 0.85 * alpha))
	else:
		ci.draw_circle(c, rad * 0.8, Color(1, 1, 1, 0.16 * alpha))


static func _head(ci: CanvasItem, tip: Vector2, dir: Vector2, s: float, col: Color) -> void:
	var d: Vector2 = dir.normalized()
	var n: Vector2 = Vector2(-d.y, d.x)
	ci.draw_colored_polygon(PackedVector2Array([tip, tip - d * s + n * s * 0.6, tip - d * s - n * s * 0.6]), col)


## An order's icon, flat strokes and discs: s is its half size.
static func icon(ci: CanvasItem, kind: String, c: Vector2, s: float, col: Color) -> void:
	match kind:
		"fire":
			for k: int in 3:
				var y: float = c.y - s * 0.3 + k * s * 0.3
				ci.draw_line(Vector2(c.x - s, y), Vector2(c.x - s * 0.2, y), Color(col, 0.35 + 0.2 * k), 1.8, true)
			ci.draw_circle(c + Vector2(s * 0.35, 0), s * 0.5, col)
		"volley":
			for p: Vector2 in [Vector2(-0.45, 0.32), Vector2(0.45, 0.32), Vector2(0.0, -0.4)]:
				ci.draw_circle(c + p * s, s * 0.34, col)
		"mega":
			var pts: PackedVector2Array = PackedVector2Array()
			for k: int in 16:
				var a: float = TAU * k / 16.0 - PI / 2.0
				pts.append(c + Vector2(cos(a), sin(a)) * s * (1.0 if k % 2 == 0 else 0.45))
			ci.draw_colored_polygon(pts, col)
		"reload":
			ci.draw_arc(c, s * 0.72, -PI * 0.85, PI * 0.55, 24, col, 2.2, true)
			var tip: Vector2 = c + Vector2(cos(PI * 0.55), sin(PI * 0.55)) * s * 0.72
			_head(ci, tip + Vector2(-s * 0.1, 0), Vector2(-1, -0.15), s * 0.45, col)
		"dodge":
			var pl: PackedVector2Array = PackedVector2Array()
			for k: int in 13:
				var u: float = k / 12.0
				pl.append(c + Vector2(-s + 1.7 * s * u, sin(u * TAU * 0.9) * s * 0.45))
			ci.draw_polyline(pl, col, 2.2, true)
			_head(ci, pl[pl.size() - 1] + Vector2(s * 0.3, 0), pl[pl.size() - 1] - pl[pl.size() - 3], s * 0.42, col)
		"flee":
			for k: int in 2:
				var x: float = c.x + s * 0.35 - k * s * 0.6
				ci.draw_polyline(PackedVector2Array([Vector2(x, c.y - s * 0.6), Vector2(x - s * 0.5, c.y), Vector2(x, c.y + s * 0.6)]), Color(col, 1.0 - 0.35 * k), 2.2, true)
		"special":
			# The kit: a chest with a cross on it.
			ci.draw_rect(Rect2(c.x - s * 0.75, c.y - s * 0.5, s * 1.5, s * 1.05), Color(col, 0.3))
			ci.draw_rect(Rect2(c.x - s * 0.75, c.y - s * 0.5, s * 1.5, s * 1.05), col, false, 1.8)
			ci.draw_line(c + Vector2(0, -s * 0.28), c + Vector2(0, s * 0.36), col, 2.4, true)
			ci.draw_line(c + Vector2(-s * 0.32, s * 0.04), c + Vector2(s * 0.32, s * 0.04), col, 2.4, true)
		"back":
			ci.draw_polyline(PackedVector2Array([c + Vector2(s * 0.3, -s * 0.55), c + Vector2(-s * 0.3, 0), c + Vector2(s * 0.3, s * 0.55)]), col, 2.2, true)
		"drum":
			ci.draw_rect(Rect2(c.x - s * 0.7, c.y - s * 0.35, s * 1.4, s * 0.8), Color(col, 0.3))
			_ellipse(ci, c + Vector2(0, -s * 0.35), Vector2(s * 0.7, s * 0.22), col)
			ci.draw_line(c + Vector2(-s * 0.2, -s * 0.5), c + Vector2(s * 0.5, -s), col, 1.6, true)
		_:
			ci.draw_circle(c, s * 0.4, col)


static func _ellipse(ci: CanvasItem, c: Vector2, r: Vector2, col: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for k: int in 25:
		var a: float = TAU * k / 24.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	ci.draw_polyline(pts, col, 1.6, true)


## WHERE THE FACE IS in each redrawn enemy portrait (docs/systems/art-style.md):
## its middle, as a share of the picture across and down, and how far out from
## it to show, as a share of the width. They are wide, with a prop or a claw
## out to the side, so one crop for all of them made the faces small.
const FACE_AT: Dictionary = {
	"reefraider": Vector3(0.538, 0.364, 0.180),
	"crowsnestmarksman": Vector3(0.392, 0.372, 0.267),
	"saltwatercorsair": Vector3(0.510, 0.374, 0.171),
	"barnacle_pete": Vector3(0.528, 0.313, 0.243),
	"krust_worker": Vector3(0.462, 0.352, 0.170),
	"krust_soldier": Vector3(0.519, 0.325, 0.211),
	"krust_brute": Vector3(0.500, 0.339, 0.144),
	"krust_overseer": Vector3(0.500, 0.327, 0.395),
	"Captainkrust": Vector3(0.479, 0.423, 0.179),
	"raid4_snapjaw": Vector3(0.421, 0.357, 0.220),
	"raid7_oldscar": Vector3(0.447, 0.275, 0.252),
	"driftscout": Vector3(0.500, 0.373, 0.322),
	"soundinghand": Vector3(0.500, 0.378, 0.258),
	"wakebreaker": Vector3(0.500, 0.271, 0.173),
	"thesurveyor": Vector3(0.500, 0.342, 0.204),
	"thecartographer": Vector3(0.500, 0.343, 0.194),
	"raid4_silverdart": Vector3(0.500, 0.280, 0.184),
	"raid4_gulletmaw": Vector3(0.486, 0.274, 0.208),
	"raid4_theexactor": Vector3(0.500, 0.342, 0.231),
	"raid4_tollmasterspet": Vector3(0.479, 0.335, 0.197),
	"raid5_feint": Vector3(0.444, 0.431, 0.229),
	"raid5_sham": Vector3(0.492, 0.405, 0.195),
	"raid5_bulwark": Vector3(0.399, 0.347, 0.184),
	"raid5_mirage": Vector3(0.527, 0.303, 0.196),
	"raid5_admiralruse": Vector3(0.500, 0.334, 0.266),
	"raid6_theleech": Vector3(0.382, 0.207, 0.235),
	"raid6_thebreaker": Vector3(0.489, 0.263, 0.209),
	"quartermasterghost": Vector3(0.486, 0.334, 0.116),
	"raid6_thequartermaster": Vector3(0.500, 0.311, 0.144),
	"raid7_thescute": Vector3(0.467, 0.232, 0.118),
	"raid7_thebank": Vector3(0.434, 0.357, 0.131),
	"raid7_themangrove": Vector3(0.433, 0.267, 0.154),
	"raid7_therasp": Vector3(0.377, 0.282, 0.126),
	"raid7_thewedge": Vector3(0.500, 0.240, 0.136),
	"raid7_themuzzle": Vector3(0.488, 0.344, 0.177),
	"raid7_salbrackwater": Vector3(0.463, 0.340, 0.147),
	"raid8_theripper": Vector3(0.500, 0.236, 0.124),
	"raid8_therender": Vector3(0.420, 0.352, 0.155),
	"raid8_thegnash": Vector3(0.500, 0.298, 0.125),
	"raid8_thegorge": Vector3(0.392, 0.331, 0.132),
	"raid8_thereaper": Vector3(0.359, 0.386, 0.147),
	"raid8_thecloser": Vector3(0.489, 0.276, 0.140),
	"raid8_donfinleone": Vector3(0.480, 0.310, 0.127),
	"finn_final": Vector3(0.500, 0.326, 0.121),
}


## A round portrait: a captain's avatar or an enemy's face cropped round
## (uv_c, uv_r across), with no ring round it. No
## texture: the first letter of the name.
static func medallion(ci: CanvasItem, c: Vector2, rad: float, tex: Texture2D, col: Color, letter: String, alpha: float = 1.0, uv_c: Vector2 = Vector2(0.5, 0.34), uv_r: float = 0.3) -> void:
	ci.draw_circle(c, rad, Color(Paper.tone(LACQUER_LO), alpha))
	if tex != null:
		var at: Variant = FACE_AT.get(tex.resource_path.get_file().get_basename())
		if at is Vector3:
			uv_c = Vector2((at as Vector3).x, (at as Vector3).y)
			uv_r = (at as Vector3).z
		var asp: float = float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
		var pts: PackedVector2Array = PackedVector2Array()
		var uvs: PackedVector2Array = PackedVector2Array()
		for k: int in 40:
			var a: float = TAU * k / 40.0
			var d: Vector2 = Vector2(cos(a), sin(a))
			pts.append(c + d * rad)
			uvs.append(uv_c + Vector2(d.x * uv_r, d.y * uv_r * asp))
		ci.draw_colored_polygon(pts, Color(1, 1, 1, alpha), uvs, tex)
	else:
		ci.draw_circle(c, rad, Color(col.darkened(0.6), alpha))
		var f: Font = Kit.font("cinzel", 800)
		var fs: int = int(rad * 1.0)
		var w: float = f.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		ci.draw_string(f, Vector2(c.x - w / 2.0, c.y + fs * 0.36), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(CREAM, alpha))


## Words drawn centred on x, sitting on the baseline y.
static func say(ci: CanvasItem, f: Font, x: float, y: float, s: String, fs: int, col: Color, outline: int = 0) -> float:
	var w: float = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if outline > 0:
		ci.draw_string_outline(f, Vector2(x - w / 2.0, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, outline, Color(0, 0, 0, 0.7 * col.a))
	ci.draw_string(f, Vector2(x - w / 2.0, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	return w


## WHAT A SHIP IS UNDER, as slips from the right: blue what helps it, red what
## hurts it (Side.HELPS and HURTS), its picture as on the stat card and, when
## they all fit in `room`, its name.
static func under(ci: CanvasItem, right: Vector2, room: float, ids: Array, alpha: float = 1.0) -> void:
	if ids.is_empty():
		return
	var f: Font = tag_font()
	var names: Array = ids.map(func(id: String) -> String: return str(EnemyCard.STATUS[id][0]) if EnemyCard.STATUS.has(id) else id.capitalize())
	var wide: float = 0.0
	for n: String in names:
		wide += f.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 40.0
	var x: float = right.x
	for i: int in ids.size():
		var w: float = f.get_string_size(names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 36.0 if wide <= room else 28.0
		x -= w
		if right.x - x > room:
			return
		Side.slip(ci, PackedVector2Array([Vector2(x, right.y + 1), Vector2(x + w - 1, right.y), Vector2(x + w, right.y + 23), Vector2(x + 2, right.y + 24)]), Color(Side.HELPS if EnemyCard.helps(ids[i]) else Side.HURTS, alpha))
		var t: Texture2D = Dossier.pic(ids[i])
		if t != null:
			var s: Vector2 = t.get_size() * (20.0 / maxf(t.get_width(), t.get_height()))
			ci.draw_texture_rect(t, Rect2(Vector2(x + 14.0, right.y + 12.0) - s / 2.0, s), false, Color(1, 1, 1, alpha))
		if wide <= room:
			ci.draw_string(f, Vector2(x + 28.0, right.y + 18.5), names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(CREAM, alpha))
		x -= 4.0


## A small flat pill of words (a tag, a status), in the tag role: Karla 800
## at 10px, capitals tracked .08 (the floor; nothing is drawn at 9px).
static func pill(ci: CanvasItem, left: Vector2, s: String, tone: Color, alpha: float = 1.0) -> float:
	var t: String = s.capitalize()
	var w: float = pill_w(t)
	slab(ci, Rect2(left, Vector2(w, 21)), Color(tone.darkened(0.45), alpha))
	ci.draw_string(tag_font(), left + Vector2(7, 15.5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(tone.lightened(0.3), alpha))
	return w


## The tag role's font (battle pills and plate tags).
static func tag_font() -> Font:
	return Kit.role_font("tag")


## A pill's width for these words.
static func pill_w(s: String) -> float:
	return tag_font().get_string_size(s.capitalize(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 14.0


## Words wrapped to w and drawn centred on x, one line under the other from
## the baseline y (seat cards, whose lines ran into the next seat). Returns the
## baseline of the last line.
static func say_wrapped(ci: CanvasItem, f: Font, x: float, y: float, s: String, fs: int, col: Color, w: float, max_lines: int = 2) -> float:
	var lines: Array = BattleLook.wrap(f, s, fs, w)
	if lines.size() > max_lines:
		lines = lines.slice(0, max_lines)
	for i: int in lines.size():
		say(ci, f, x, y + i * (fs + 4.0), str(lines[i]), fs, col)
	return y + maxi(0, lines.size() - 1) * (fs + 4.0)


## Names joined as a sentence says them: "Anna", "you and Anna", "you, Anna
## and Ben" (the walkthrough, 2026-10-11: "Waiting on Anna, you." read badly;
## a caller puts "you" first).
static func join_names(names: Array) -> String:
	var n: Array = names.map(func(x: Variant) -> String: return str(x))
	if n.is_empty():
		return ""
	if n.size() == 1:
		return str(n[0])
	return "%s and %s" % [", ".join(PackedStringArray(n.slice(0, n.size() - 1))), n[n.size() - 1]]


## "Ben is choosing", "Ben and Cal are choosing".
static func names_are(names: Array, doing: String) -> String:
	return "%s %s %s" % [join_names(names), "is" if names.size() == 1 else "are", doing]


## A count with its word, pluralised: "1 power", "3 powers".
static func count(n: int, word: String, plural: String = "") -> String:
	return "%d %s" % [n, word if n == 1 else (plural if plural != "" else word + "s")]


## A flat button on the night side (the fight's own, never the day paper's
## torn edge): lacquer, a gold hairline, cream words; lighter under the
## pointer. For "Go on without them" and its kin.
static func night_button(text: String, wide: float = 0.0) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", Kit.font("karla", 800))
	b.add_theme_font_size_override("font_size", 23)
	for st: Array in [["normal", 0.0], ["hover", 0.1], ["pressed", -0.05], ["disabled", 0.0], ["focus", 0.0]]:
		var sb: StyleBoxFlat = box(Paper.tone(LACQUER_HI).lightened(float(st[1])) if float(st[1]) >= 0.0 else Paper.tone(LACQUER_HI).darkened(-float(st[1])), Color(0, 0, 0, 0), 0, 0).duplicate() as StyleBoxFlat
		sb.skew = Vector2(0.08, 0.0)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		b.add_theme_stylebox_override(str(st[0]), sb)
	for c: Array in [["font_color", CREAM], ["font_hover_color", Kit.GOLD_HI], ["font_pressed_color", CREAM], ["font_disabled_color", MUTED]]:
		b.add_theme_color_override(str(c[0]), c[1])
	if wide > 0.0:
		b.custom_minimum_size = Vector2(wide, 0)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


## An action's word on the deck, and the recommended one's.
const WORD_PX: int = 31
const WORD_BIG: int = 36


## A dot on the fight track.
static func knot(ci: CanvasItem, c: Vector2, s: float, fill: Color, rim: Color) -> void:
	ci.draw_circle(c, s * 0.8, fill)
	if rim.a > 0.0 and fill.a < 0.6:
		ci.draw_arc(c, s * 0.8, 0.0, TAU, 20, rim, 1.2, true)


# ── The deck's keys ────────────────────────────────────────────────────────────

## An order's key on the deck: a flat rounded tile that lightens under the
## pointer, its icon, its name, what it costs, and its key in a small cap.
## The lead order is tinted gold; a chosen one wears a gold hairline.
## Words broken into lines no wider than w.
static func wrap(f: Font, text: String, fs: int, w: float) -> Array:
	var out: Array = []
	var cur: String = ""
	for word: String in text.split(" ", false):
		var t: String = word if cur == "" else cur + " " + word
		if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w and cur != "":
			out.append(cur)
			cur = word
		else:
			cur = t
	if cur != "":
		out.append(cur)
	return out


## A keyboard key: a cream slip with its letter, as the sailing screen's, so a shortcut reads as a key and not as a count or a rank.
## Centred on c; returns its width.
static func keycap(ci: CanvasItem, c: Vector2, key: String, a: float = 1.0) -> float:
	var f: Font = Kit.font("karla", 800)
	var w: float = maxf(28.0, f.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 14.0)
	var r: Rect2 = Rect2(c - Vector2(w * 0.5, 13.0), Vector2(w, 26.0))
	slab(ci, r, Color(Side.paper(false), 0.92 * a))
	say(ci, f, c.x, r.end.y - 6.5, key, 19, Color(Side.ink(false), a))
	return w


class ActionKey:
	extends Button
	var kind: String = ""
	var label: String = ""
	var sub: String = ""
	## Its key, and its button on a controller: the prompt shows whichever hand
	## the player is using.
	var key_hint: String = ""
	var pad_hint: String = ""
	var hint: String:
		get:
			return pad_hint if Pad.on else key_hint
	var primary: bool = false
	var chosen: bool = false
	var accent: Color = BattleLook.GOLD
	var _hover: float = 0.0
	## The deck's look (Kong, 2026-10-05: no paper strip, no pill buttons): a
	## round dark disc on the water, its icon in it, its word and key under.
	var disc: bool = false
	## The main action's disc: larger, whether or not it can be pressed now.
	var big: bool = false

	func pad_changed() -> void:
		queue_redraw()

	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		add_to_group("pad_hints")
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _process(delta: float) -> void:
		var want: float = 1.0 if is_hovered() and not disabled else 0.0
		if _hover != want:
			_hover = lerpf(_hover, want, Motion.hover_k(delta))
			if absf(_hover - want) < 0.01:
				_hover = want
			queue_redraw()

	func _draw() -> void:
		if disc:
			_draw_disc()
			return
		var a: float = 0.38 if disabled else 1.0
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		var bg: Color = Paper.tone(BattleLook.LACQUER_HI).lerp(Paper.tone(BattleLook.LACQUER_HI).lightened(0.12), _hover)
		var rim: Color = Color(1, 1, 1, 0.08 + 0.1 * _hover)
		if primary and not disabled:
			bg = bg.lerp(accent.darkened(0.45), 0.4)
			rim = Color(accent, 0.45 + 0.3 * _hover)
		if chosen:
			rim = Color(BattleLook.GOLD, 0.95)
		if primary and not disabled:
			# The main action carries a little light of its own.
			draw_texture_rect(FxSheet.glow(), r.grow(14.0), false, Color(accent, 0.12 + 0.1 * _hover))
		# Chosen, it is a cream slip with dark words, as every chosen thing is.
		if chosen:
			bg = Side.paper(false)
		BattleLook.slab(self, r, Color(bg, a))
		var tx: float = r.position.x + 14.0
		var ink: Color = Color(Side.ink(false) if chosen else BattleLook.CREAM, a)
		if kind != "":
			var ic: float = 13.0 if size.y >= 50.0 else 11.0
			BattleLook.icon(self, kind, Vector2(r.position.x + 14.0 + ic, r.get_center().y), ic, Color(accent if not disabled else BattleLook.CREAM, a))
			tx = r.position.x + 22.0 + ic * 2.0
		var f: Font = Kit.font("karla", 800)
		var fs: int = 23
		var avail: float = r.end.x - tx - (26.0 if hint != "" else 8.0)
		while fs > 11 and f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > avail:
			fs -= 1
		var cy: float = r.get_center().y
		draw_string(f, Vector2(tx, cy + (-2.0 if sub != "" else 7.0)), label, HORIZONTAL_ALIGNMENT_LEFT, avail, fs, ink)
		if sub != "":
			draw_string(Kit.font("karla", 600), Vector2(tx, cy + 20.0), sub, HORIZONTAL_ALIGNMENT_LEFT, avail + 20.0, 19, Color(Side.soft(false) if chosen else BattleLook.MUTED, a))
		if hint != "":
			var kw: float = maxf(15.0, Kit.font("karla", 800).get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 8.0)
			var kr: Rect2 = Rect2(Vector2(r.end.x - 7.0 - kw, r.position.y + 7 if sub != "" else r.get_center().y - 7.5), Vector2(kw, 15))
			BattleLook.slab(self, kr, Color(1, 1, 1, 0.08 * a))
			BattleLook.say(self, Kit.font("karla", 800), kr.get_center().x, kr.end.y - 4.0, hint, 10, Color(BattleLook.MUTED, a))


	## Words on the water (Kong, 2026-10-05: no discs, no icons): the action in
	## Cinzel with a soft shadow, Fire larger and in gold, the key small under,
	## Fire's shot as balls under it. Hover lifts and brightens; spent fades.
	func _draw_disc() -> void:
		var a: float = 0.45 if disabled else 1.0
		var lift: float = 3.0 * _hover
		var f: Font = Kit.font("cinzel", 700)
		var fs: int = BattleLook.WORD_BIG if big else BattleLook.WORD_PX
		var word: String = label
		var gold: bool = big and not disabled
		var col: Color = BattleLook.GOLD.lerp(Color(1.0, 0.9, 0.6), 0.25 * _hover) if gold else BattleLook.CREAM.lerp(Color.WHITE, 0.4 * _hover)
		if chosen:
			col = BattleLook.GOLD
		var cx: float = size.x * 0.5
		var y: float = 34.0 - lift
		# A soft dark breath behind the word so it reads on any water.
		draw_texture_rect(FxSheet.glow(), Rect2(Vector2(cx - size.x * 0.55, y - 34.0), Vector2(size.x * 1.1, 52.0)), false, Color(0, 0, 0, 0.32 * a))
		if gold:
			draw_texture_rect(FxSheet.glow(), Rect2(Vector2(cx - size.x * 0.5, y - 36.0), Vector2(size.x, 56.0)), false, Color(BattleLook.GOLD, 0.1 + 0.1 * _hover))
		BattleLook.say(self, f, cx, y, word, fs, Color(col, a), 6)
		var y2: float = y + 20.0
		if sub != "":
			BattleLook.say(self, Kit.font("karla", 800), cx, y2 + 6.0, sub, 20, Color(BattleLook.CREAM, 0.85 * a), 5)
			y2 += 22.0
		if hint != "":
			BattleLook.keycap(self, Vector2(cx, y2 + 8.0), hint, (1.0 if not disabled else 0.35))


## A CREW HAND STANDING UP OUT OF THE DECK (Kong, 2026-10-05: the orders were
## "too blended into the bar"; then no boxes, no class colours). Frameless:
## their art stands on a soft halo of warm light (no shadow under them),
## their name and order in plain words under them, their key drawn as a key;
## hovered, a caption over them says what the order does.
## Ready: the light breathes. Hovered: they rise a little. Ordered: they stand
## up out of the line and the light comes up full. Spent: grey, the light out.
class CrewCard:
	extends Button
	var tex: Texture2D
	var hand: String = ""
	var state: String = ""
	## Its key, and its button on a controller: the prompt shows whichever hand
	## the player is using.
	var key_hint: String = ""
	var pad_hint: String = ""
	var hint: String:
		get:
			return pad_hint if Pad.on else key_hint
	## Shown over them on hover: the order's name and what it does (or, when
	## spent, why).
	var title: String = ""
	var desc: String = ""
	var chosen: bool = false
	var _hover: float = 0.0
	var _lift: float = 0.0
	var _on: float = 0.0
	var _t: float = randf() * 6.0
	var _cap: float = 0.0
	## Tests and films: the caption shown as if hovered.
	var pin_caption: bool = false
	## The one a controller is on (the D-pad moves it): as if hovered.
	var picked: bool = false
	## After a fight (Kong, 2026-10-05: "the dopamine of getting xp"): their XP
	## rising off them, a level reached flashing gold, the new order's words.
	var gain: String = ""
	var level_up: String = ""
	var unlock: String = ""
	var _gt: float = -1.0
	const LIGHT: Color = Color(1.0, 0.86, 0.6)

	func pad_changed() -> void:
		queue_redraw()

	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		add_to_group("pad_hints")
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(138, 186)

	func _process(delta: float) -> void:
		_t += delta
		_hover = lerpf(_hover, 1.0 if (is_hovered() or (picked and Pad.on)) and not disabled else 0.0, Motion.hover_k(delta))
		var want: float = 18.0 if chosen else (-6.0 if disabled else 6.0 * _hover)
		_lift = lerpf(_lift, want, Motion.hover_k(delta))
		_on = lerpf(_on, 1.0 if chosen else 0.0, 1.0 - exp(-delta * 10.0))
		_cap = move_toward(_cap, 1.0 if is_hovered() or pin_caption or (picked and Pad.on) else 0.0, delta * 9.0)
		if gain != "":
			_gt += delta
		# Its caption over the neighbours while it shows.
		z_index = 5 if _cap > 0.0 else 0
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var grey: bool = disabled
		var floor_y: float = size.y - 58.0
		var g: Texture2D = FxSheet.glow()
		var breath: float = Motion.pulse(_t, Motion.PULSE_BREATH)
		# The light behind them (none when spent).
		if not grey:
			var ga: float = lerpf(0.16 + 0.08 * breath + 0.14 * _hover, 0.62, _on)
			var hs: float = lerpf(1.0, 1.25, _on)
			var hc: Vector2 = Vector2(w * 0.5, floor_y - 58.0 - _lift)
			draw_texture_rect(g, Rect2(hc - Vector2(70, 70) * hs, Vector2(140, 140) * hs), false, Color(LIGHT, ga))
		# The crewmate, standing on the floor line (no shadow or pool under
		# them: Kong, 2026-10-05, "the shadows look weird").
		if tex != null:
			var ts: Vector2 = tex.get_size()
			var box: Vector2 = Vector2(w - 6.0, floor_y - 6.0)
			var k: float = minf(box.x / ts.x, box.y / ts.y)
			var dw: Vector2 = ts * k
			var at: Vector2 = Vector2((w - dw.x) * 0.5, floor_y - dw.y - _lift)
			var tint: Color = Color(0.38, 0.38, 0.42, 0.6) if grey else Color.WHITE.lerp(Color(1.08, 1.04, 0.96), _on)
			draw_texture_rect(tex, Rect2(at, dw), false, tint)
		# Their key (drawn as a key), their name; their order under.
		var f: Font = Kit.font("cinzel", 800)
		var fs: int = 24
		var cap_w: float = 0.0 if hint == "" or grey else (36.0 if hint.length() < 2 else 50.0)
		while fs > 17 and f.get_string_size(hand, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w - 8.0 - cap_w:
			fs -= 1
		var nw: float = f.get_string_size(hand, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x0: float = w * 0.5 - (nw + cap_w) * 0.5
		if cap_w > 0.0:
			BattleLook.keycap(self, Vector2(x0 + cap_w * 0.5 - 4.0, floor_y + 15.0), hint)
		BattleLook.say(self, f, x0 + cap_w + nw * 0.5, floor_y + 23.0, hand, fs, Color(BattleLook.CREAM, 0.6 if grey else 1.0), 6)
		f = Kit.font("karla", 800)
		var ss: int = 21
		while ss > 16 and f.get_string_size(state, HORIZONTAL_ALIGNMENT_LEFT, -1, ss).x > w - 4.0:
			ss -= 1
		BattleLook.say(self, f, w * 0.5, floor_y + 47.0, state, ss, Color(BattleLook.GOLD, 1.0) if chosen else Color(BattleLook.CREAM, 0.6 if grey else 0.85), 5)
		if _cap > 0.01:
			_draw_caption(floor_y)
		if gain != "" and _gt >= 0.0:
			_draw_gain(floor_y)

	func _draw_gain(floor_y: float) -> void:
		var cx: float = size.x * 0.5
		var f: Font = Kit.font("cinzel", 800)
		var u: float = clampf(_gt / 1.4, 0.0, 1.0)
		var a: float = minf(1.0, _gt * 4.0) * (1.0 - smoothstep(0.75, 1.0, u)) if level_up == "" else minf(1.0, _gt * 4.0)
		var y: float = floor_y - 150.0 - _lift - 34.0 * u
		BattleLook.say(self, f, cx, y, gain, 24, Color(Kit.XP, a), 6)
		if level_up != "":
			var la: float = clampf((_gt - 0.6) * 3.0, 0.0, 1.0)
			if la > 0.0:
				var pulse: float = 1.0 + 0.25 * maxf(0.0, 1.0 - (_gt - 0.6) * 2.5)
				draw_texture_rect(FxSheet.glow(), Rect2(Vector2(cx - 90.0 * pulse, floor_y - 150.0 - 60.0 * pulse), Vector2(180.0 * pulse, 120.0 * pulse)), false, Color(BattleLook.GOLD, 0.45 * la))
				BattleLook.say(self, f, cx, floor_y - 114.0 - _lift, level_up, 30, Color(BattleLook.GOLD, la), 7)
				if unlock != "":
					var lines: Array = BattleLook.wrap(Kit.font("karla", 800), unlock, 18, 260.0)
					var yy: float = floor_y - 90.0 - _lift
					for ln: String in lines:
						BattleLook.say(self, Kit.font("karla", 800), cx, yy, ln, 18, Color(BattleLook.CREAM, la), 5)
						yy += 22.0

	## Over them while hovered: what the order is and does, in plain words,
	## with how to give it from the keyboard (or, spent, why not).
	func _draw_caption(floor_y: float) -> void:
		var a: float = _cap
		var cw: float = 400.0
		var cx: float = size.x * 0.5
		var body: Font = Kit.font("karla", 600)
		var lines: Array = BattleLook.wrap(body, desc, 23, cw)
		var h: float = 36.0 + 28.0 * lines.size() + (28.0 if hint != "" and not disabled else 0.0)
		var top: float = floor_y - 138.0 - _lift - h
		draw_texture_rect(FxSheet.glow(), Rect2(Vector2(cx - cw * 0.75, top - 26.0), Vector2(cw * 1.5, h + 52.0)), false, Color(0, 0, 0, 0.75 * a))
		BattleLook.say(self, Kit.font("cinzel", 700), cx, top + 18.0, title, 30, Color(BattleLook.CREAM, a), 5)
		var y: float = top + 50.0
		for ln: String in lines:
			BattleLook.say(self, body, cx, y, ln, 23, Color(BattleLook.CREAM, a), 6)
			y += 28.0
		if hint != "" and not disabled:
			var pw: float = Kit.font("karla", 800).get_string_size("Press", HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
			BattleLook.say(self, Kit.font("karla", 800), cx - 12.0 - pw * 0.5 + 6.0, y + 9.0, "Press", 21, Color(BattleLook.CREAM, 0.85 * a), 5)
			BattleLook.keycap(self, Vector2(cx + 32.0, y + 3.0), hint, a)


## THE DAB a painted picture sits on in the dives' dark menus (Kong,
## 2026-12-28): one flat, slightly uneven patch of warm grey paint, so a black
## cannon or a dark curse reads on dark paper. `cut`: how much of it shows,
## from the top (a bust standing on a line). `gold` for a legendary.
const DAB: Color = Color(0.70, 0.65, 0.555)
const DAB_GOLD: Color = Color(0.86, 0.69, 0.36)
static var _dab: Texture2D


static func dab(ci: CanvasItem, r: Rect2, alpha: float = 1.0, gold: bool = false, lit: float = 0.0, cut: float = 1.0) -> void:
	if _dab == null:
		_dab = load("res://art/gauntlet/extras/ground.png")
	if _dab != null:
		ci.draw_texture_rect_region(_dab, Rect2(r.position, r.size * Vector2(1.0, cut)), Rect2(Vector2.ZERO, _dab.get_size() * Vector2(1.0, cut)), Color((DAB_GOLD if gold else DAB).lightened(0.16 * lit), alpha))


## The dab as a node filling `host`, behind what is added to it after: a
## square in the middle of whatever room it is given.
static func ground(host: Control, gold: bool = false, alpha: float = 1.0) -> Control:
	var g: Control = Control.new()
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.draw.connect(func() -> void:
		var s: float = minf(g.size.x, g.size.y) * 1.04
		dab(g, Rect2((g.size - Vector2(s, s)) / 2.0, Vector2(s, s)), alpha, gold))
	host.add_child(g)
	return g


## A picture on its dab, whole and unstretched, inside r.
static func on_dab(ci: CanvasItem, t: Texture2D, r: Rect2, alpha: float = 1.0, gold: bool = false, lit: float = 0.0) -> void:
	dab(ci, r, alpha, gold, lit)
	if t != null:
		var box: Vector2 = r.size * 0.84
		var sc: float = minf(box.x / float(t.get_width()), box.y / float(t.get_height()))
		var ts: Vector2 = t.get_size() * sc
		ci.draw_texture_rect(t, Rect2(r.get_center() - ts / 2.0, ts), false, Color(1, 1, 1, alpha))
