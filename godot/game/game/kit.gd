class_name Kit
extends RefCounted
## THE GAME'S DESIGN SYSTEM (Godot port, the style kit). Every screen is built
## from these pieces, so the same role always looks the same. The web was the
## reference, not the rule: where it styled one role five ways (close buttons,
## eyebrows, modal shells, three grey inks, two rarity palettes) one standard
## was chosen, and it is written here. docs/systems/steam-port.md, "The style
## kit", lists each choice.
##
## A room has an ACCENT (the Almanac violet, the shops gold, the sea warm sand)
## that tints its eyebrows, selected tabs and borders; everything else is
## shared.

# ── Colour ─────────────────────────────────────────────────────────────────────

## One warm ink ramp for every screen (was three: violet, cool, warm grey).
const INK: Color = Color("#f4ecd8")
const INK_2: Color = Color("#d8d2c6")
const DIM: Color = Color("#9a9488")
const FAINT: Color = Color("#6a6764")

## Doubloons (⟡) and good-news toasts ONLY. On paper, money is Paper.MONEY.
const GOLD: Color = Color("#f0c040")
const GOLD_HI: Color = Color("#f5cf6a")
const SAND: Color = Color("#ffce8a")
const BRONZE: Color = Color("#c4a96a")
const VIOLET: Color = Color("#a78bfa")
const TEAL: Color = Color("#5eead4")
const SKY: Color = Color("#7dd3fc")
const BLUE: Color = Color("#60a5fa")

const GOOD: Color = Color("#7fd6a0")
const WARN: Color = Color("#e8c98a")
const UP: Color = Color("#4ade80")
const DOWN: Color = Color("#f87171")
const DANGER_INK: Color = Color("#f0a0a0")

## Meaning, in dark contexts (their paper twins come through Kit.ink()).
const HELP: Color = Color("#7fd6a0")
const HARM: Color = Color("#f2826e")
const CAUTION: Color = Color("#f0c56a")
## XP is the sky; a cast (the fishing action) is its own cyan.
const XP: Color = SKY
const CAST: Color = Color("#67d4e8")

## LETTERING ON THE WATER (the compass, story line, XP bar, level-up, chart
## gain, crew calls, side banner, Sea Gate sign, isle names): one cream, one
## gold, always with Kit.lift (a Label) or Kit.sea_string (drawn).
const SEA_INK: Color = Color(0.97, 0.94, 0.86)
const SEA_GOLD: Color = Color(1.0, 0.82, 0.45)
## The shade under lettering on the water.
const SEA_SHADE: Color = Color(0.02, 0.07, 0.09, 0.6)

## WORLD LIGHT, in GDScript and the shaders alike (water.gdshader mirrors
## these as GLOW_TEAL and LAMP).
const GLOW_TEAL: Color = TEAL
const LAMP: Color = Color(1.0, 0.76, 0.46)

## Battle outcome colours (BattleLook aliases these; never hand-type them).
const HEAL: Color = Color(0.5, 0.95, 0.6)
const SHIELD: Color = Color("#8ccfff")
const ICE: Color = Color(0.75, 0.88, 1.0)
const FIRE: Color = Color(1.0, 0.52, 0.24)
const DMG_TAKEN: Color = Color(1.0, 0.45, 0.35)

## THE SCRIM: one tinted base (never pure black) at three weights.
const SCRIM_BASE: Color = Color(0.008, 0.024, 0.04)
## The fishing focus and celebrations.
const SCRIM_FOCUS: float = 0.42
## Every sheet, room popup and entry screen.
const SCRIM_SHEET: float = 0.55
## Reveals (a hero moment that blocks).
const SCRIM_HERO: float = 0.8

# ── Spacing and shape ──────────────────────────────────────────────────────────

## Radii: large buttons, rows and panels; small buttons and plates; chips and
## pills; sheets and modals.
const R_LARGE: int = 12
const R_SMALL: int = 9
const R_PILL: int = 999
const R_SHEET: int = 18
## The separator between short facts on one line.
const SEP: String = "  ·  "
## Eyebrows sit at this alpha over their ink.
const EYEBROW_ALPHA: float = 0.72
## Small-caps tracking (em): eyebrows, and buttons/chips/tags. Two values only.
const TRACK_EYEBROW: float = 0.16

## The base every panel stands on (opaque: panels sit over art).
const BASE: Color = Color("#0a1016")
const BASE_DEEP: Color = Color("#080e15")

## PAPER (Kong, 2026-10-01: every screen on painted paper and wood). Panels
## are paper now (Pane turns a dark fill into paper, see Pane.paperize), and
## words ON paper are inked: a light neutral becomes the ink ramp, a bright
## accent its own dark pigment (Kit.ink). Words on the water or a dark
## backdrop keep their light colour, so nothing a screen asks for is lost.
## SEA-WORN PARCHMENT (Kong, 2026-10-01: the first paper was too bright): a
## warm, aged ground, deeper than fresh paper, so a sheet sits in the scene
## instead of glaring over it. The inks are deepened to keep their contrast.
const PAPER: Color = Color(0.91, 0.855, 0.73)
const PAPER_INK: Color = Color(0.18, 0.13, 0.09)
const PAPER_INK_SOFT: Color = Color(0.33, 0.26, 0.19)
const WOOD_HI: Color = Color(0.6, 0.4, 0.22)
const WOOD_LO: Color = Color(0.45, 0.28, 0.15)
const WOOD_INK: Color = Color(0.98, 0.94, 0.85)


## The colour a word takes on paper.
static func ink(c: Color) -> Color:
	var l: float = c.get_luminance()
	if l < 0.5:
		return c
	if c.s < 0.28:
		return Color(PAPER_INK if l >= 0.72 else PAPER_INK_SOFT, c.a)
	return Color.from_hsv(c.h, minf(1.0, c.s * 1.15), c.v * 0.5, c.a)


## The colour a word takes on the night paper: dark inks come up to cream,
## a coloured ink keeps its hue and is lifted.
static func night_ink(c: Color) -> Color:
	var l: float = c.get_luminance()
	if l >= 0.5:
		return c
	# The plain ink is a warm near-black: it goes to plain cream, not to tan.
	if c.s < 0.28 or l < 0.16:
		return Color(Paper.NIGHT_INK if l < 0.3 else Paper.NIGHT_INK_SOFT, c.a)
	return Color.from_hsv(c.h, c.s * 0.8, maxf(0.82, c.v), c.a)


## Whether a control sits on the night paper: the nearest ancestor that says.
static func on_night(n: Node) -> bool:
	var p: Node = n.get_parent()
	var hops: int = 0
	while p != null and hops < 24:
		if p.has_meta("night") and p.get_meta("night") == true:
			return true
		if p.has_meta("paper") and p.get_meta("paper") == true:
			return false
		if p is CanvasLayer or p is Viewport:
			return false
		p = p.get_parent()
		hops += 1
	return false


## Whether a control sits on paper: the nearest ancestor that says.
static func on_paper(n: Node) -> bool:
	var p: Node = n.get_parent()
	var hops: int = 0
	while p != null and hops < 24:
		if p.has_meta("paper"):
			return bool(p.get_meta("paper"))
		if p is CanvasLayer or p is Viewport:
			return false
		p = p.get_parent()
		hops += 1
	return false


## A label is inked when it lands on paper (and again if it is restyled).
static func _hook(l: Label, col: Color) -> void:
	l.set_meta("raw_ink", col)
	if not l.has_meta("ink_hooked"):
		l.set_meta("ink_hooked", true)
		l.tree_entered.connect(func() -> void: Kit._settle(l))
	if l.is_inside_tree():
		_settle(l)


static func _settle(l: Label) -> void:
	if l.has_meta("lifted") or not l.has_meta("raw_ink"):
		return
	var raw: Color = l.get_meta("raw_ink")
	l.add_theme_color_override("font_color", night_ink(raw) if on_night(l) else (ink(raw) if on_paper(l) else raw))


## THE RARITY TABLE (one for the game: fish, crew, skins, raid items and the
## gauntlet key into it by name; numbers 1-5 are the first five). Paper's
## pigments are derived from it (Paper.rarity).
const RARITY: Dictionary = {
	"common": Color("#94a3b8"),
	"uncommon": Color("#4ade80"),
	"rare": Color("#60a5fa"),
	"epic": Color("#c084fc"),
	"legendary": Color("#f59e0b"),
	"chase": Color("#ff7a59"),
	"ancient": Color("#66e6d9"),
}
const RARITY_ORDER: Array[String] = ["common", "uncommon", "rare", "epic", "legendary"]


## The rarity key for a number (1-5) or a name (any case). Unknown: "".
static func rarity_key(r: Variant) -> String:
	if r is String or r is StringName:
		var k: String = String(r).to_lower()
		return k if RARITY.has(k) else ""
	if r is int or r is float:
		return RARITY_ORDER[clampi(int(r) - 1, 0, 4)]
	return ""


## A rarity's colour, by number (1-5) or name. Unknown: DIM.
static func rarity(r: Variant) -> Color:
	var k: String = rarity_key(r)
	return RARITY[k] if k != "" else DIM


static func a(c: Color, alpha: float) -> Color:
	return Color(c, alpha)


# ── Type ───────────────────────────────────────────────────────────────────────
#
# Role: [family, weight, px, tracking (em), upper]. Sansita ("title") for
# names, titles, buttons and numbers that matter; Alegreya Sans ("read") for
# everything read. (Kong, 2026-12-28: Cinzel and Karla did not suit the new
# art; screens that still ask for "cinzel" or "karla" by name get the pair
# that took their places.) Both are under the SIL Open Font License, the
# licences beside them in port_art/fonts.

## Small-caps tracking has two values: .16 for eyebrows, .08 for buttons,
## chips and tags. The floor is 10px. Toasts and sentences are Karla
## (body_strong or value); Cinzel is for names, titles and headline words.
const ROLES: Dictionary = {
	"hero": ["title", 800, 48, 0.0, false],
	"display": ["title", 800, 34, 0.0, false],
	"display_sm": ["title", 800, 28, 0.0, false],
	"title": ["title", 700, 22, 0.02, false],
	"figure": ["title", 700, 24, 0.0, false],
	"heading": ["title", 700, 17, 0.02, false],
	"name": ["title", 700, 15, 0.0, false],
	"name_strong": ["read", 800, 17, 0.0, false],
	"number": ["title", 800, 17, 0.0, false],
	"eyebrow": ["read", 800, 12, 0.07, true],
	"eyebrow_hero": ["read", 800, 13, 0.07, true],
	"label": ["read", 700, 14, 0.0, false],
	"body": ["read", 500, 17, 0.0, false],
	"body_strong": ["read", 700, 17, 0.0, false],
	"desc": ["read", 500, 16, 0.0, false],
	"small": ["read", 700, 15, 0.0, false],
	"note": ["read", 500, 15, 0.0, false],
	"value": ["read", 800, 16, 0.0, false],
	"button": ["title", 700, 16, 0.0, false],
	"button_quiet": ["title", 700, 15, 0.0, false],
	"button_small": ["title", 700, 14, 0.0, false],
	"chip": ["read", 800, 13, 0.0, false],
	"tag": ["read", 800, 13, 0.0, false],
}

static var _files: Dictionary = {}
static var _vars: Dictionary = {}


static func font(family: String, weight: int) -> Font:
	var file: String = "Sansita-ExtraBold" if weight >= 800 else "Sansita-Bold"
	if family in ["read", "karla"]:
		file = "AlegreyaSans-ExtraBold" if weight >= 800 else ("AlegreyaSans-Bold" if weight >= 600 else "AlegreyaSans-Medium")
	if not _files.has(file):
		var path: String = "res://art/fonts/%s.ttf" % file
		var fv: FontVariation = FontVariation.new()
		fv.base_font = load(path) if ResourceLoader.exists(path) else ThemeDB.fallback_font
		# Figures that stand level with the capitals.
		fv.opentype_features = { "lnum": 1 }
		# Both faces set their words so close that small ones ran together
		# ("forthelot"; Kong, 2026-12-28).
		fv.spacing_space = 2
		_files[file] = fv
	return _files[file]


## A role's font (tracked), for draw_string and anything that is not a Label.
static func role_font(role: String) -> Font:
	var r: Array = ROLES[role]
	return tracked(r[0], r[1], r[2], r[3])


## A role's size in px.
static func role_px(role: String) -> int:
	return int(ROLES[role][2])


## The role nearest a hand-picked pixel size (for screens that size type by
## hand: Sheet.text and Room.text). caps: a short upper-case line (an eyebrow
## or a tag); title: a Cinzel title.
static func role_for_px(px: int, title: bool = false, caps: bool = false) -> String:
	if caps:
		return "tag" if px <= 10 else "eyebrow"
	if title:
		if px >= 44:
			return "hero"
		if px >= 31:
			return "display"
		if px >= 26:
			return "display_sm"
		if px >= 23:
			return "figure"
		if px >= 20:
			return "title"
		if px >= 16:
			return "heading"
		return "name"
	if px >= 20:
		return "figure"
	if px >= 16:
		return "body_strong"
	if px >= 15:
		return "body"
	if px >= 14:
		return "desc"
	return "small"


## A font with letter-spacing (tracking in em at this size).
static func tracked(family: String, weight: int, px: int, em: float) -> Font:
	if em == 0.0:
		return font(family, weight)
	var key: String = "%s%d/%d/%s" % [family, weight, px, em]
	if not _vars.has(key):
		var v: FontVariation = FontVariation.new()
		v.base_font = font(family, weight)
		v.spacing_glyph = int(round(em * px))
		_vars[key] = v
	return _vars[key]


## Style a label for a role (and colour).
static func style(l: Label, role: String, col: Color = INK) -> Label:
	var r: Array = ROLES[role]
	l.add_theme_font_override("font", tracked(r[0], r[1], r[2], r[3]))
	l.add_theme_font_size_override("font_size", r[2])
	l.add_theme_color_override("font_color", col)
	l.uppercase = r[4]
	_hook(l, col)
	return l


## A label in a role. wrap: it wraps at the width it is given.
static func text(parent: Node, t: String, role: String, col: Color = INK, wrap: bool = false) -> Label:
	var l: Label = Label.new()
	l.text = t
	style(l, role, col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size = Vector2(120, 0)
	if parent != null:
		parent.add_child(l)
	return l


## A label sized in pixels, put on the kit's faces: a short upper-case line is
## an eyebrow (Karla 700, tracked); a title is Cinzel (800 when large); anything
## else is Karla (600 when small). For screens that size type by hand.
static func face(l: Label, px: int, title: bool) -> Label:
	if l.has_theme_color_override("font_color"):
		_hook(l, l.get_theme_color("font_color"))
	var t: String = l.text
	var upper: bool = t.length() > 2 and t == t.to_upper() and t != t.to_lower()
	if upper:
		l.add_theme_font_override("font", tracked("karla", 700, px, TRACK_EYEBROW))
	elif title:
		l.add_theme_font_override("font", font("cinzel", 800 if px >= 22 else 700))
	else:
		l.add_theme_font_override("font", font("karla", 600 if px <= 14 else 400))
	return l


## A soft glow under a title (RoomHeader's text-shadow).
static func glow(l: Label, c: Color) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(c.darkened(0.4), 0.22))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 5)
	return l


## Words over art or the water: the one shade recipe (SEA_SHADE, an outline of
## 6px at 16px and under, 8px above) so they read on anything.
static func lift(l: Label) -> Label:
	# Lettering on the water is not lit by the sun or the lanterns.
	l.light_mask = 0
	l.set_meta("lifted", true)
	if l.has_meta("raw_ink"):
		l.add_theme_color_override("font_color", l.get_meta("raw_ink"))
	var px: int = l.get_theme_font_size("font_size") if l.has_theme_font_size_override("font_size") or l.is_inside_tree() else 16
	l.add_theme_color_override("font_shadow_color", SEA_SHADE)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_constant_override("shadow_outline_size", sea_outline(px))
	return l


## The shade outline lettering on the water takes at this size.
static func sea_outline(px: int) -> int:
	return 5 if px <= 16 else 7


## Lettering on the water, DRAWN (for _draw code): the shade outline, then the
## words. align and width as draw_string's; alpha fades both together.
static func sea_string(ci: CanvasItem, f: Font, pos: Vector2, t: String, px: int, col: Color = SEA_INK, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, alpha: float = 1.0) -> void:
	var shade: Color = Color(SEA_SHADE, SEA_SHADE.a * col.a * alpha)
	ci.draw_string_outline(f, pos + Vector2(0, 1), t, align, width, px, sea_outline(px), shade)
	ci.draw_string(f, pos, t, align, width, px, Color(col, col.a * alpha))


# ── Surfaces ───────────────────────────────────────────────────────────────────

## A modal or sheet: radius 18, opaque base, a hairline in the accent, a deep
## shadow (was five recipes).
static func modal(accent: Color = SAND, pad: Variant = 18) -> Dictionary:
	return { "radius": 18, "fill": [BASE], "border": [1, Color(accent, 0.28)], "shadow": [Color(0, 0, 0, 0.6), 36, Vector2(0, 14)], "pad": pad }


## A card that carries one lit thing (the catch card, the crate): flat, deep,
## one accent hairline.
static func card(accent: Color, pad: Variant = 16) -> Dictionary:
	return { "radius": 16, "fill": [BASE_DEEP], "border": [1, Color(accent, 0.4)], "shadow": [Color(0, 0, 0, 0.55), 24, Vector2(0, 8)], "pad": pad }


## A panel inside a panel.
static func inset(pad: Variant = 12) -> Dictionary:
	return { "radius": 12, "fill": [Color(1, 1, 1, 0.04)], "border": [1, Color(1, 1, 1, 0.08)], "pad": pad }


## A tile: one flat ground (paper, once painted), no coloured rim, accent bar,
## gradient or shadow (M4, 2026-10-09). Its state is in the line round it:
## "active" (in hand) an inked ring in Paper's red, "ready" (gold) a gold-ink
## hairline, "owned" a hairline, "locked" a fainter one. The colour argument
## is kept for old callers and no longer tints anything (no colour coding).
static func tile(_c: Color, state: String = "owned", pad: Variant = 14) -> Dictionary:
	var line: Array = [1, Color(1, 1, 1, 0.08)]
	match state:
		"active":
			line = [2, Color(Paper.RED, 0.8)]
		"ready":
			line = [1, Color(ink(GOLD), 0.7)]
		"locked":
			line = [1, Color(1, 1, 1, 0.05)]
	return { "radius": R_LARGE, "fill": [Color(0.06, 0.066, 0.088, 0.97)], "border": line, "pad": pad }


## A door or feature card: one flat ground and a hairline (the accent wash
## and its glow are gone, M4). The colour argument is kept for old callers.
static func door(_c: Color, pad: Variant = 12) -> Dictionary:
	return { "radius": R_LARGE, "fill": [Color(0.016, 0.04, 0.07, 0.94)], "border": [1, Color(1, 1, 1, 0.1)], "pad": pad }


## A row in a list.
static func row(pad: Variant = 12) -> Dictionary:
	return { "radius": 12, "fill": [Color(0.067, 0.078, 0.098, 0.96)], "border": [1, Color(1, 1, 1, 0.07)], "pad": pad }


static func pane(parent: Node, spec: Dictionary) -> Pane:
	var p: Pane = Pane.new(spec)
	if parent != null:
		parent.add_child(p)
	return p


## THE dim behind a modal: the tinted base at a weight, SCRIM_SHEET (every
## sheet, room popup and entry screen, the default), SCRIM_FOCUS (the fishing
## focus, celebrations) or SCRIM_HERO (reveals). Old callers' `true` is HERO.
## It fades in (Motion.SCRIM_IN) unless fade = false; Motion.scrim_out (or
## Motion.dismiss) takes it away.
static func scrim(parent: Node, weight: Variant = SCRIM_SHEET, fade: bool = true) -> ColorRect:
	var w: float = SCRIM_SHEET
	if weight is bool:
		w = SCRIM_HERO if weight else SCRIM_SHEET
	elif weight is float or weight is int:
		w = float(weight)
	var r: ColorRect = ColorRect.new()
	r.color = Color(SCRIM_BASE, w)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if parent != null:
		parent.add_child(r)
	if fade:
		Motion.scrim_in(r)
	return r


## The pill a word sits in on the water (the HUD's clock, Auto, chips): one
## recipe instead of five copies. hot: the hovered or stronger face.
static func water_pill(pad: Variant = [10, 3, 10, 4], hot: bool = false) -> Dictionary:
	return { "radius": R_PILL, "fill": [Color(0.016, 0.04, 0.07, 0.86 if hot else 0.72)], "border": [1, Color(0.7, 0.83, 0.89, 0.45 if hot else 0.22)], "pad": pad }


# ── Buttons ────────────────────────────────────────────────────────────────────
#
# kind: "primary" (flat ink, the one thing to do; cream on the night paper), "accent" (a
# wash of the room's colour), "secondary" (paper), "danger", or "quiet" (a
# secondary in Karla, button_quiet, for a deliberately quiet large action).
# size: "large" (radius 12) or "small" (radius 9, the in-row actions).
# THE TYPEFACE RULE (M3): every large button is Cinzel (the button role) so a
# footer's buttons side by side match; only "quiet" is Karla. Small buttons
# are button_small (Karla capitals).

static func button(t: String, kind: String = "secondary", size: String = "large", accent: Color = GOLD) -> Pane.PaneButton:
	var big: bool = size == "large"
	var r: int = 12 if big else 9
	var pad: Array = [18, 11, 18, 11] if big else [12, 6, 12, 7]
	var n: Dictionary
	var h: Dictionary
	var ink: Color
	match kind:
		"primary":
			# THE ONE THING TO DO, FLAT (Kong, 2026-10-10: no "faux wood
			# styling"; it was a plank of stained wood): solid ink with paper
			# words, no grain, gradient or shadow; on the night paper it turns
			# cream with dark words (primary_specs, applied as it lands).
			var ps: Array = primary_specs(false, pad, r)
			n = ps[0]
			h = ps[1]
			ink = PAPER
		"accent":
			var tint: Color = PAPER.lerp(accent, 0.2)
			n = { "radius": r, "fill": [tint, tint.darkened(0.04)], "border": [1, Color(ink(accent), 0.55)], "shadow": [Color(0, 0, 0, 0.14), 6, Vector2(0, 2)], "pad": pad, "paper": true }
			h = n.duplicate()
			h["fill"] = [PAPER.lerp(accent, 0.32), PAPER.lerp(accent, 0.26)]
			h["border"] = [1, Color(ink(accent), 0.85)]
			ink = ink(accent).darkened(0.15)
		"danger":
			var red: Color = Color(0.7, 0.22, 0.18)
			n = { "radius": r, "fill": [PAPER.lerp(red, 0.14)], "border": [1, Color(red, 0.6)], "shadow": [Color(0, 0, 0, 0.14), 6, Vector2(0, 2)], "pad": pad, "paper": true }
			h = n.duplicate()
			h["fill"] = [PAPER.lerp(red, 0.24)]
			ink = red.darkened(0.2)
		_:
			n = { "radius": r, "fill": [PAPER], "border": [1, Color(PAPER_INK, 0.8)], "shadow": [Color(0, 0, 0, 0.14), 6, Vector2(0, 2)], "pad": pad, "paper": true }
			h = n.duplicate()
			h["fill"] = [PAPER.lightened(0.1)]
			h["border"] = [1, Color(PAPER_INK, 0.75)]
			ink = PAPER_INK
	var b: Pane.PaneButton = Pane.PaneButton.new(n, h)
	b.text = t
	var role: Array = ROLES["button" if big else "button_small"]
	if kind == "quiet" and big:
		role = ROLES["button_quiet"]
	b.add_theme_font_override("font", tracked(role[0], role[1], role[2], role[3]))
	b.add_theme_font_size_override("font_size", role[2])
	if role[4]:
		b.text = t.to_upper()
	for st: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, ink)
	b.add_theme_color_override("font_disabled_color", Color(ink, 0.4))
	b.custom_minimum_size = Vector2(0, 46 if big else 32)
	if kind == "primary":
		b.set_meta("primary", [pad, r])
		b.tree_entered.connect(func() -> void:
			if Paper._root(b) == 1:
				b.go_night(true))
	tap(b)
	return b


## The flat primary's two faces (normal, hovered): ink on the day paper,
## cream on the night's.
static func primary_specs(dark: bool, pad: Array, r: int) -> Array:
	var face: Color = Paper.NIGHT_INK if dark else PAPER_INK
	var n: Dictionary = { "radius": r, "fill": [face], "pad": pad, "keep": true }
	var h: Dictionary = n.duplicate()
	h["fill"] = [face.lightened(0.12) if not dark else face.lightened(0.08)]
	return [n, h]


static func _ink_all(b: Button, c: Color) -> void:
	for st: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, c)
	b.add_theme_color_override("font_disabled_color", Color(c, 0.4))


## Press feedback: a small squeeze, as the web's whileTap (Motion.press and
## Motion.release).
static func tap(c: Control) -> void:
	c.resized.connect(func() -> void: c.pivot_offset = c.size / 2.0)
	if c is BaseButton:
		var b: BaseButton = c
		b.button_down.connect(func() -> void:
			if not b.disabled:
				Motion.press(c))
		b.button_up.connect(func() -> void: Motion.release(c))


## THE close button: a 30px circle with a drawn X (was five sizes). night: the
## expedition side's night paper (it also turns night by itself when it lands
## under a night root).
static func close_button(night: bool = false) -> Pane.PaneButton:
	var specs: Array = _close_specs(night)
	var b: Pane.PaneButton = Pane.PaneButton.new(specs[0], specs[1])
	b.custom_minimum_size = Vector2(30, 30)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	b.tooltip_text = "Close"
	var x: Glyph = Glyph.new()
	x.kind = "x"
	x.color = Paper.NIGHT_INK if night else PAPER_INK
	x.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(x)
	b.tree_entered.connect(func() -> void:
		var nt: bool = night or Pane.night_root(b)
		if nt and b.normal.get("keep", false) != true:
			var ns: Array = _close_specs(true)
			b.restyle(ns[0], ns[1])
		x.color = Paper.NIGHT_INK if nt else PAPER_INK
		x.queue_redraw())
	tap(b)
	return b


static func _close_specs(night: bool) -> Array:
	if night:
		var nn: Dictionary = { "radius": 15, "fill": [Paper.NIGHT_PAPER_HI], "border": [1, Color(Paper.NIGHT_INK_FAINT, 0.6)], "shadow": [Color(0, 0, 0, 0.3), 5, Vector2(0, 2)], "pad": 0, "keep": true, "night": true }
		var nh: Dictionary = nn.duplicate()
		nh["fill"] = [Paper.NIGHT_PAPER_HI.lightened(0.08)]
		nh["border"] = [1, Color(Paper.NIGHT_INK, 0.7)]
		return [nn, nh]
	var n: Dictionary = { "radius": 15, "fill": [PAPER], "border": [1, Color(PAPER_INK, 0.8)], "shadow": [Color(0, 0, 0, 0.16), 5, Vector2(0, 2)], "pad": 0, "paper": true }
	var h: Dictionary = n.duplicate()
	h["fill"] = [PAPER.lightened(0.1)]
	h["border"] = [1, Color(PAPER_INK, 0.8)]
	return [n, h]


static func _back_specs(dark: bool) -> Array:
	var lk: Color = Paper.NIGHT_INK if dark else PAPER_INK
	var n: Dictionary = { "radius": R_PILL, "fill": [Color(lk, 0.0)], "border": [1, Color(lk, 0.55)], "pad": [26, 6, 13, 6], "keep": true }
	var h: Dictionary = n.duplicate()
	h["fill"] = [Color(lk, 0.1)]
	h["border"] = [1, Color(lk, 0.85)]
	return [n, h]


## THE back pill: a flat pill drawn in a hairline, a chevron, the place it
## goes back to (Kong, 2026-10-10: it was stained wood). Ink on the day paper,
## cream on the night's; hover fills it faintly.
static func back_pill(label: String) -> Pane.PaneButton:
	var specs: Array = _back_specs(false)
	var b: Pane.PaneButton = Pane.PaneButton.new(specs[0], specs[1])
	b.text = label
	b.tooltip_text = "Back to %s" % label
	var r: Array = ROLES["button_small"]
	b.add_theme_font_override("font", tracked(r[0], r[1], r[2], r[3]))
	b.add_theme_font_size_override("font_size", r[2])
	_ink_all(b, PAPER_INK)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var chev: Glyph = Glyph.new()
	chev.kind = "back"
	chev.color = PAPER_INK
	b.tree_entered.connect(func() -> void:
		if Paper._root(b) == 1:
			var ns: Array = Kit._back_specs(true)
			b.restyle(ns[0], ns[1])
			Kit._ink_all(b, Paper.NIGHT_INK)
			chev.color = Paper.NIGHT_INK
			chev.queue_redraw())
	chev.position = Vector2(9, 0)
	chev.size = Vector2(12, 30)
	chev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(chev)
	b.resized.connect(func() -> void: chev.size = Vector2(12, b.size.y))
	tap(b)
	return b


# ── Small pieces ───────────────────────────────────────────────────────────────

## THE chip: a pill (radius 999 everywhere) tinted in one colour.
static func chip(parent: Node, t: String, c: Color, quiet: bool = false) -> Pane:
	var p: Pane = Pane.new({ "radius": 999, "fill": [Color(c, 0.06 if quiet else 0.11)], "border": [1, Color(c, 0.18 if quiet else 0.33)], "pad": [8, 2, 8, 3] })
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text(p, t, "chip", Color(c, 0.6) if quiet else c)
	if parent != null:
		parent.add_child(p)
	return p


## Gear standing: active (in hand), owned, next, locked.
static func status(parent: Node, kind: String, label: String = "") -> Pane:
	var c: Color = { "active": Color("#5fd9bd"), "owned": UP, "next": GOLD, "locked": Color("#7a7775") }[kind]
	var t: String = label if label != "" else { "active": "Active", "owned": "Owned", "next": "Next", "locked": "Locked" }[kind]
	return chip(parent, t, c)


## THE progress bar: 7 tall (3 for the mini), a faint track and a flat fill
## easing to its value (Motion.COUNT, QUART out). Night-aware: on the night
## paper its track is a cream hairline.
static func bar(parent: Node, frac: float, c: Color, mini: bool = false) -> Bar:
	var b: Bar = Bar.new()
	b.color = c
	b.custom_minimum_size = Vector2(0, 3 if mini else 7)
	b.set_value(frac, false)
	if parent != null:
		parent.add_child(b)
	return b


## A label on the left, its value on the right (tones: good, warn, bad).
static func stat_row(parent: Node, label: String, value: String, tone: String = "", rule: bool = true) -> HBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	parent.add_child(v)
	var h: HBoxContainer = HBoxContainer.new()
	h.custom_minimum_size = Vector2(0, 30)
	v.add_child(h)
	var l: Label = text(h, label, "small", Color(DIM, 1.0))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var col: Color = GOOD if tone == "good" else (WARN if tone == "warn" else (DOWN if tone == "bad" else INK))
	var r: Label = text(h, value, "value", col)
	r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if rule:
		# The rule is inked for whichever paper it lands on.
		var line: ColorRect = ColorRect.new()
		line.color = Color(Paper.ink(), 0.15)
		line.custom_minimum_size = Vector2(0, 1)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.tree_entered.connect(func() -> void: line.color = Color(Paper.ink(line), 0.15))
		v.add_child(line)
	return h


## A section: a Cinzel heading, an optional note under it. (The coloured
## accent bar before the heading is gone, M4; the argument is kept for old
## callers.)
static func section(parent: Node, title: String, note: String = "", _accent: Color = Color(0, 0, 0, 0)) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	parent.add_child(v)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	text(h, title, "heading", INK)
	if note != "":
		var n: Label = text(v, note, "note", DIM, true)
		n.add_theme_font_override("font", italic())
	return v


## Rule text shown as written, with its em-dashes turned to commas. The
## rod, hook and gear descriptions come from content/rules.json, which is
## re-exported from the web for parity and cannot be hand-edited, so the
## dashes are taken out where the text is shown.
static func clean_copy(t: String) -> String:
	t = t.strip_edges().trim_prefix("— ").trim_prefix("—")
	return t.replace(" — ", ", ").replace(" —", ",").replace("— ", ", ").replace("—", ", ").strip_edges()


static var _italic: FontVariation = null


static func italic() -> Font:
	if _italic == null:
		_italic = FontVariation.new()
		_italic.base_font = font("karla", 400)
		_italic.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
	return _italic


## Money: the value, then the glyph in its colour a little smaller. role:
## "price" (gold) or "total" (ink). gems: ◆ in violet; doubloons ⟡ in gold.
static func money(parent: Node, n: float, role: String = "price", gems: bool = false, size_role: String = "value") -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var glyph_c: Color = Color("#c084fc") if gems else GOLD
	text(h, Js.thousands(n), size_role, (glyph_c if role == "price" else INK))
	var g: Label = text(h, "◆" if gems else "⟡", size_role, glyph_c)
	g.add_theme_font_size_override("font_size", int(ROLES[size_role][2] * 0.85))
	g.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if parent != null:
		parent.add_child(h)
	return h


## Art standing on its own: a halo of colour behind it (the Almanac's shelf).
## No floor shadow under it (M5, 2026-10-09: art stands flat, as the crew
## cards do). silhouette: not discovered yet (a dark silhouette); for known
## but not owned, use the greyed shader (Kit.grey).
static func art(parent: Node, url: Variant, box: Vector2, halo: Color, silhouette: bool = false) -> Control:
	var holder: Control = Control.new()
	holder.custom_minimum_size = box
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h: TextureRect = TextureRect.new()
	h.texture = Glow.radial(128, halo)
	h.modulate.a = 0.0 if silhouette else 0.3
	h.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# A round pool of light, sized by the box's height, whatever its width.
	var hr: float = box.y * 0.62
	h.anchor_left = 0.5
	h.anchor_right = 0.5
	h.anchor_top = 0.5
	h.anchor_bottom = 0.5
	h.offset_left = -hr
	h.offset_right = hr
	h.offset_top = -hr
	h.offset_bottom = hr
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(h)
	var pic: TextureRect = TextureRect.new()
	pic.texture = Skipper.tex(url)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.offset_left = box.x * 0.06
	pic.offset_right = -box.x * 0.06
	pic.offset_top = box.y * 0.04
	pic.offset_bottom = -box.y * 0.1
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if silhouette:
		pic.modulate = Color(0, 0, 0, 0.26)
	holder.add_child(pic)
	if parent != null:
		parent.add_child(holder)
	return holder


static var _grey_shader: Shader = null


## Known but not owned: the art in grey pencil (fx/greyed.gdshader), the one
## look every screen uses for it.
static func grey(c: CanvasItem) -> CanvasItem:
	if _grey_shader == null:
		_grey_shader = preload("res://game/fx/greyed.gdshader")
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _grey_shader
	c.material = m
	return c


# ── Tabs ───────────────────────────────────────────────────────────────────────

## Pill tabs (or a joined segmented control) in the room's accent. options:
## [[key, label], ...]. on_pick gets the key.
static func tabs(parent: Node, options: Array, current: Variant, accent: Color, on_pick: Callable, joined: bool = false) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 0 if joined else 6)
	for i: int in options.size():
		var o: Array = options[i]
		var on: bool = o[0] == current
		var r: int = 9 if joined else 999
		var n: Dictionary = { "radius": r, "fill": [PAPER.lerp(accent, 0.22) if on else PAPER], "border": [1, Color(ink(accent), 0.6) if on else Color(PAPER_INK, 0.3)], "pad": [12, 5, 12, 6], "paper": true }
		var hot: Dictionary = n.duplicate()
		hot["fill"] = [PAPER.lerp(accent, 0.3) if on else PAPER.lightened(0.1)]
		var b: Pane.PaneButton = Pane.PaneButton.new(n, hot)
		b.text = String(o[1])
		var role: Array = ROLES["button_small"]
		b.add_theme_font_override("font", tracked(role[0], role[1], role[2], role[3]))
		b.add_theme_font_size_override("font_size", role[2])
		var tab_ink: Color = ink(accent).darkened(0.15) if on else PAPER_INK_SOFT
		for st: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(st, tab_ink)
		b.pressed.connect(func() -> void: on_pick.call(o[0]))
		tap(b)
		h.add_child(b)
	if parent != null:
		parent.add_child(h)
	return h


# ── Motion ─────────────────────────────────────────────────────────────────────
#
# Thin wrappers over Motion (game/motion.gd), kept for the screens that call
# them. New code calls Motion directly.

## A modal rising in: Motion.panel_in (SINE fade, CUBIC rise, no BACK).
static func modal_in(c: Control) -> void:
	Motion.panel_in(c)


## Art popping in: Motion.arrive at the instrument size. Never on text (words
## use Motion.rise_word).
static func pop(c: Control, delay: float = 0.0) -> void:
	Motion.arrive(c, "m", delay)


static func stagger(c: Control, i: int) -> void:
	Motion.stagger(c, i)


# ── Drawn bits ─────────────────────────────────────────────────────────────────

## Small vector marks drawn rather than typed: the X, the back chevron, the
## forward chevron, a lock, a tick.
class Glyph:
	extends Control
	var kind: String = "x"
	var color: Color = Color("#cfcabf")

	func _draw() -> void:
		var c: Vector2 = size / 2.0
		match kind:
			"x":
				var d: float = 5.0
				draw_line(c + Vector2(-d, -d), c + Vector2(d, d), color, 2.2, true)
				draw_line(c + Vector2(d, -d), c + Vector2(-d, d), color, 2.2, true)
			"back":
				draw_polyline(PackedVector2Array([c + Vector2(3, -5), c + Vector2(-2, 0), c + Vector2(3, 5)]), color, 2.6, true)
			"next":
				draw_polyline(PackedVector2Array([c + Vector2(-2, -5), c + Vector2(3, 0), c + Vector2(-2, 5)]), color, 2.2, true)
			"tick":
				draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1, 4), c + Vector2(6, -5)]), color, 2.2, true)
			"lock":
				draw_rect(Rect2(c + Vector2(-6, -1), Vector2(12, 9)), color, false, 2.0)
				draw_arc(c + Vector2(0, -2), 4.0, PI, TAU, 12, color, 2.0, true)
			"trophy":
				# The Almanac's cup: a bowl, two handles, a stem and a foot.
				var k: float = minf(size.x, size.y) / 24.0
				var o: Vector2 = c - Vector2(12, 12) * k
				var cup: PackedVector2Array = PackedVector2Array()
				for i: int in 9:
					var t: float = PI * i / 8.0
					cup.append(o + (Vector2(12, 8.2) + Vector2(cos(t) * 4.0, sin(t) * 4.3)) * k)
				cup.append(o + Vector2(8, 4) * k)
				cup.append(o + Vector2(16, 4) * k)
				draw_colored_polygon(cup, Color(color, 0.9))
				draw_polyline(PackedVector2Array([o + Vector2(8, 5.4) * k, o + Vector2(5.6, 5.4) * k, o + Vector2(6.4, 8.6) * k, o + Vector2(8.2, 9.7) * k]), color, 1.5 * k, true)
				draw_polyline(PackedVector2Array([o + Vector2(16, 5.4) * k, o + Vector2(18.4, 5.4) * k, o + Vector2(17.6, 8.6) * k, o + Vector2(15.8, 9.7) * k]), color, 1.5 * k, true)
				draw_line(o + Vector2(12, 12.5) * k, o + Vector2(12, 15.7) * k, color, 1.5 * k, true)
				draw_colored_polygon(PackedVector2Array([o + Vector2(10, 15.7) * k, o + Vector2(14, 15.7) * k, o + Vector2(14.7, 19) * k, o + Vector2(9.3, 19) * k]), Color(color, 0.9))


## A gradient laid over art (the web's linear-gradient washes): stops of
## [color, at] along a CSS angle. Ignores the mouse.
static func wash(parent: Node, stops: Array, angle: float = 180.0) -> Pane:
	var p: Pane = Pane.new({ "radius": 0, "fill": stops, "angle": angle, "pad": 0, "keep": true })
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if parent != null:
		parent.add_child(p)
	return p


## The progress bar, drawn: a rounded track and a fill brightening along it.
class Bar:
	extends Control
	var color: Color = TEAL
	var frac: float = 0.0

	func set_value(f: float, animate: bool = true) -> void:
		var goal: float = clampf(f, 0.0, 1.0)
		if not animate or not is_inside_tree():
			frac = goal
			queue_redraw()
			return
		Motion.count(self, frac, goal, func(v: float) -> void:
			frac = v
			queue_redraw(), true)

	func _draw() -> void:
		var track: Color = Color(1, 1, 1, 0.07)
		if Paper.is_night(self):
			track = Paper.NIGHT_HAIR
		elif Kit.on_paper(self):
			track = Color(PAPER_INK, 0.12)
		_pill(Rect2(Vector2.ZERO, size), track, track)
		if frac > 0.0:
			_pill(Rect2(Vector2.ZERO, Vector2(maxf(size.y, size.x * frac), size.y)), color, color)

	func _pill(rect: Rect2, from: Color, to: Color) -> void:
		var r: float = rect.size.y / 2.0
		var pts: PackedVector2Array = PackedVector2Array()
		var cols: PackedColorArray = PackedColorArray()
		for i: int in 9:
			var t: float = PI / 2.0 + PI * i / 8.0
			pts.append(rect.position + Vector2(r, r) + Vector2(cos(t), -sin(t)) * r)
			cols.append(from)
		for i: int in 9:
			var t: float = -PI / 2.0 + PI * i / 8.0
			pts.append(rect.position + Vector2(rect.size.x - r, r) + Vector2(cos(t), -sin(t)) * r)
			cols.append(to)
		draw_polygon(pts, cols)
