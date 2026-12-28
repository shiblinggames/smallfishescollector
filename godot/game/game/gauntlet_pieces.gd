extends RefCounted
## Part of GauntletOverlay: the drawn widgets its phase builders lay on the
## sheet (GCard, OrderStrip, ArtStand, ChestArt, BankPane, CrewPane). Split out
## of game/gauntlet_overlay.gd on 2026-10-10 for size; the overlay reaches them
## through its own consts of the same names.

## A card on the table: a small kicker, its name, what it does, a foot line.
## Every picture sits whole on ONE warm dab of paint (BattleLook.dab; Kong,
## 2026-12-28: "the whole gauntlet ui ... matched to our new art refresh"), so
## the dark pictures read on the dark paper. A card of the spread is its
## picture, then its words centred under it: no box, no rarity colours (a
## legendary's dab is gold). Three shapes: the spread's tall card, `wide` (the
## picture at the left) and `short` (a choice in words, on one flat fill).
## Taken, it fades and a captain's face is stamped on it.
class GCard:
	extends Button
	var art: Texture2D
	var tone: Color = Dossier.SOFT
	var kicker: String = ""
	var title: String = ""
	var body: String = ""
	var foot: String = ""
	var foot_tone: Color = Dossier.FAINT
	var stamp: Texture2D
	var stamp_name: String = ""
	var live: bool = false
	var dim: bool = false
	var own: bool = false
	var legend: bool = false
	var banish: bool = false
	var wide: bool = false
	var short: bool = false
	var voters: Array = []
	## Room kept free at the right (the shrine's stake).
	var inset_r: float = 0.0
	## A bond's role: its mark in the card's corner.
	var role: String = ""
	var delay: float = -1.0
	var _t: float = 0.0
	var _frames: int = 0
	var _hover: float = 0.0

	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		clip_contents = false

	func _ready() -> void:
		if delay >= 0.0:
			# Dealt: each card comes up in turn, the one arrival with a
			# bounce (BACK is kept for the dealt cards only).
			modulate.a = 0.0
			var y0: float = position.y
			position.y += 12.0
			var tw: Tween = create_tween().set_parallel()
			Motion.ease_fade(tw, self, "modulate:a", 1.0, 0.24).set_delay(delay)
			Motion.ease_pop(tw, self, "position:y", y0, 0.3).set_delay(delay)
			if legend:
				tw.tween_callback(func() -> void: Sound.seal(true)).set_delay(delay + 0.2)

	func _process(d: float) -> void:
		_t += d
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if live or banish else Control.CURSOR_ARROW
		# Hover eases in and out (as every hover in the fight does).
		var want: float = 1.0 if is_hovered() and (live or banish) else 0.0
		if _hover != want:
			_hover = lerpf(_hover, want, Motion.hover_k(d))
			if absf(_hover - want) < 0.01:
				_hover = want
			queue_redraw()
		elif _frames < 12:
			_frames += 1
			queue_redraw()

	func _draw() -> void:
		var rr: Rect2 = Rect2(Vector2(0, -4.0 * _hover), size)
		var taken: bool = stamp != null or stamp_name != ""
		var a: float = 0.32 if taken else (0.6 if dim else 1.0)
		if wide:
			# Wide: the picture at the left, the words beside it.
			var side: float = minf(size.y, size.x * 0.34)
			BattleLook.on_dab(self, art, Rect2(rr.position + Vector2(0, (size.y - side) / 2.0), Vector2(side * 1.06, side)), a)
			var wx: float = side * 1.06 + 30.0
			var ww: float = size.x - wx - 8.0
			_words(Vector2(wx, rr.position.y + maxf(6.0, (size.y - _fit_h(ww, _pick(ww, size.y))) / 2.0 - 4.0)), ww, a, false)
			return
		if short:
			# A choice in words alone: one soft flat fill, brighter under the
			# pointer. No rim, no shadow.
			BattleLook.draw_box(self, rr, BattleLook.box(Color(1, 1, 1, 0.05 + 0.06 * _hover), Color(0, 0, 0, 0), 0, 12))
			var sw: float = size.x - 48.0 - inset_r
			_words(Vector2(24.0, rr.position.y + maxf(8.0, (size.y - _fit_h(sw, _pick(sw, size.y))) / 2.0 - 4.0)), sw, a, false)
		else:
			# A card of the spread: its picture on a dab of paint, the words
			# centred under it. No box; under the pointer the dab lights and
			# an inked ring goes round it (red to banish).
			var side2: float = minf(size.x - 6.0, 172.0)
			var g: Rect2 = Rect2(Vector2(rr.get_center().x - side2 / 2.0, rr.position.y + 4.0), Vector2(side2, side2 * 0.944))
			BattleLook.on_dab(self, art, g, a, legend, _hover)
			if banish or _hover > 0.01:
				Paper.ring(self, g.get_center(), g.size * 0.53, 0.0, Color(Dossier.HARM if banish else Paper.CHOSEN, 1.0 if banish else _hover), 3.0)
			if role != "":
				_role_mark(Vector2(g.end.x - 14.0, g.position.y + 16.0), a)
			_words(Vector2(6.0, g.end.y + 14.0), size.x - 12.0, a, true)
			if not voters.is_empty():
				draw_string(Kit.font("karla", 800), Vector2(6.0, rr.end.y - 6.0), "Voted:  " + ", ".join(PackedStringArray(voters)), HORIZONTAL_ALIGNMENT_CENTER, size.x - 12.0, 14, Dossier.WARN)
		if taken:
			# The face over the faded card, and whose it is.
			var sc: Vector2 = Vector2(rr.get_center().x, rr.position.y + 84.0) if not short else Vector2(rr.end.x - 46.0 - inset_r, rr.get_center().y)
			BattleLook.medallion(self, sc, 34.0 if not short else 24.0, stamp, BattleLook.GOLD, stamp_name.substr(0, 1), 1.0, Vector2(0.5, 0.5), 0.5)
			if not short:
				BattleLook.say(self, Kit.font("cinzel", 700), sc.x, sc.y + 62.0, "Taken by %s" % stamp_name if stamp_name != "You" else "Yours", 17, BattleLook.GOLD, 5)

	## The role's mark: a shield (tank), a cross (healer), a pennant (support),
	## a gunsight (gunner), drawn in one ink: the shape carries the role (no
	## colour coding).
	func _role_mark(c: Vector2, a: float) -> void:
		var col: Color = Color(Dossier.SOFT, a)
		draw_circle(c, 17.0, Color(Paper.tone(Paper.NIGHT_PAPER_DEEP), a))
		match role:
			"tank":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -9), c + Vector2(8, -9), c + Vector2(8, 1), c + Vector2(0, 10), c + Vector2(-8, 1)]), col)
			"healer":
				draw_rect(Rect2(c + Vector2(-2.5, -8), Vector2(5, 16)), col)
				draw_rect(Rect2(c + Vector2(-8, -2.5), Vector2(16, 5)), col)
			"support":
				draw_line(c + Vector2(-6, -9), c + Vector2(-6, 10), col, 2.0, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -9), c + Vector2(9, -4), c + Vector2(-5, 1)]), col)
			_:
				draw_arc(c, 7.5, 0.0, TAU, 24, col, 2.0, true)
				draw_line(c + Vector2(0, -11), c + Vector2(0, -4), col, 2.0)
				draw_line(c + Vector2(0, 4), c + Vector2(0, 11), col, 2.0)
				draw_line(c + Vector2(-11, 0), c + Vector2(-4, 0), col, 2.0)
				draw_line(c + Vector2(4, 0), c + Vector2(11, 0), col, 2.0)

	## The lettering steps down only when the words would run off the card; the
	## flavour goes last of all.
	const SIZES: Array = [[21, 17, 15, true], [19, 16, 14, true], [17, 15, 13, true], [17, 15, 13, false], [15, 13, 12, false], [14, 12, 11, false]]

	func _pick(w: float, room: float) -> Array:
		for sz: Array in SIZES:
			if _fit_h(w, sz) <= room:
				return sz
		return SIZES[SIZES.size() - 1]

	func _words(at: Vector2, w: float, a: float, mid: bool) -> float:
		var room: float = size.y - at.y - (26.0 if not voters.is_empty() else 4.0)
		var pick: Array = _pick(w, room)
		var y: float = at.y
		if kicker != "":
			y = _para(Kit.font("karla", 700), at.x, y, kicker, w, 13, Color(BattleLook.GOLD if legend else Dossier.SOFT, a), mid) + 4.0
		y = _para(Kit.font("cinzel", 700), at.x, y, title, w, int(pick[0]), Color(Dossier.INK, a), mid) + 6.0
		y = _para(Kit.font("karla", 600), at.x, y, body, w, int(pick[1]), Color(Dossier.INK, 0.86 * a), mid) + 8.0
		if foot != "" and (pick[3] or foot_tone != Dossier.FAINT):
			y = _para(Kit.font("karla", 600), at.x, y, foot, w, int(pick[2]), Color(foot_tone if foot_tone != Dossier.FAINT else Dossier.SOFT, a), mid)
		return y

	## How tall the words would stand at these sizes.
	func _fit_h(w: float, sz: Array) -> float:
		var h: float = 4.0
		if kicker != "":
			h += _lines(Kit.font("karla", 700), kicker, w, 13) * 17.0 + 4.0
		h += _lines(Kit.font("cinzel", 700), title, w, int(sz[0])) * (int(sz[0]) + 4.0) + 6.0
		h += _lines(Kit.font("karla", 600), body, w, int(sz[1])) * (int(sz[1]) + 4.0) + 8.0
		if foot != "" and (sz[3] or foot_tone != Dossier.FAINT):
			h += _lines(Kit.font("karla", 600), foot, w, int(sz[2])) * (int(sz[2]) + 4.0)
		return h

	func _lines(f: Font, s: String, w: float, fs: int) -> int:
		if s == "":
			return 0
		var n: int = 0
		for part: String in s.split("\n"):
			var cur: String = ""
			n += 1
			for word: String in part.split(" "):
				var tr: String = word if cur == "" else cur + " " + word
				if f.get_string_size(tr, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w and cur != "":
					n += 1
					cur = word
				else:
					cur = tr
		return n

	func _para(f: Font, x: float, y: float, s: String, w: float, fs: int, c: Color, mid: bool = false) -> float:
		if s == "":
			return y
		var lines: PackedStringArray = []
		for part: String in s.split("\n"):
			var cur: String = ""
			for word: String in part.split(" "):
				var tr: String = word if cur == "" else cur + " " + word
				if f.get_string_size(tr, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w and cur != "":
					lines.append(cur)
					cur = word
				else:
					cur = tr
			lines.append(cur)
		for ln: String in lines:
			y += fs + 4.0
			draw_string(f, Vector2(x, y), ln, HORIZONTAL_ALIGNMENT_CENTER if mid else HORIZONTAL_ALIGNMENT_LEFT, w, fs, c)
		return y


## The order of the table: faces in turn, the one at it lit, the ones done
## ticked.
class OrderStrip:
	extends Control
	var faces: Array = []
	var names: Array = []
	var done: Array = []
	var at: int = 0
	var _t: float = 0.0

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		for i: int in faces.size():
			var c: Vector2 = Vector2(66.0 + i * 132.0, 24.0)
			if i < faces.size() - 1:
				draw_line(c + Vector2(30, 0), c + Vector2(102, 0), Color(1, 1, 1, 0.12), 1.5)
			var lit: bool = i == at
			var col: Color = BattleLook.GOLD if lit else (Dossier.HELP if done[i] else Color(1, 1, 1, 0.3))
			if lit:
				draw_circle(c, 27.0 + 2.0 * sin(_t * Motion.PULSE_CALL), Color(BattleLook.GOLD, 0.18))
			BattleLook.medallion(self, c, 21.0, faces[i], col, str(names[i]).substr(0, 1), 1.0 if (lit or not done[i]) else 0.6, Vector2(0.5, 0.5), 0.5)
			BattleLook.say(self, Kit.font("karla", 800), c.x, 64.0, str(names[i]), 14, BattleLook.GOLD if lit else Dossier.SOFT)


## A painting stood whole on its dab (the shrine, the Fence's boat): never cut
## to a strip.
class ArtStand:
	extends Control
	var tex: Texture2D
	var _frames: int = 0

	func _process(_d: float) -> void:
		if _frames < 12:
			_frames += 1
			queue_redraw()

	func _draw() -> void:
		if tex == null:
			return
		var d: float = minf(size.x, size.y)
		BattleLook.dab(self, Rect2((size - Vector2(d, d)) / 2.0, Vector2(d, d)))
		var sc: float = minf(size.x / float(tex.get_width()), size.y / float(tex.get_height())) * 0.94
		var ts: Vector2 = tex.get_size() * sc
		draw_texture_rect(tex, Rect2((size - ts) / 2.0, ts), false)


## A chest's painting and its name.
class ChestArt:
	extends Control
	var tex: Texture2D
	var label: String = ""
	## Sunk: dimmed and cold, settling slowly in the dark.
	var sunk: bool = false
	## Rolled: shut until open_at, shaking harder toward it, then open with a
	## burst of light and coin.
	var shut: Texture2D = null
	var open_at: float = -1.0
	var _t: float = 0.0
	var _frames: int = 0

	func _process(d: float) -> void:
		_t += d
		if _frames < 12 or sunk or (open_at > 0.0 and _t < open_at + 2.0):
			_frames += 1
			queue_redraw()

	func _draw() -> void:
		BattleLook.dab(self, Rect2(size.x * 0.04, (size.y - 40.0 - size.x * 0.88) / 2.0, size.x * 0.92, size.x * 0.88), 0.35 if sunk else 1.0)
		if shut != null and _t < open_at:
			# Shut, rattling harder as the lid gives.
			var k: float = clampf(_t / open_at, 0.0, 1.0)
			var sc0: float = minf(size.x / float(shut.get_width()), (size.y - 40.0) / float(shut.get_height()))
			var ts0: Vector2 = shut.get_size() * sc0
			var jig: Vector2 = Vector2(sin(_t * 47.0), cos(_t * 39.0)) * 3.0 * k * k
			draw_set_transform(Vector2(size.x / 2.0, ts0.y) + jig, sin(_t * 31.0) * 0.05 * k * k, Vector2.ONE)
			draw_texture_rect(shut, Rect2(Vector2(-ts0.x / 2.0, -ts0.y), ts0), false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			BattleLook.say(self, Kit.font("cinzel", 700), size.x / 2.0, size.y - 8.0, label, 21, Dossier.INK)
			return
		if open_at > 0.0:
			# The burst: light, and coin thrown up out of it, falling back.
			var since: float = _t - open_at
			if since < 1.6:
				var c0: Vector2 = Vector2(size.x / 2.0, size.y * 0.42)
				var g: Texture2D = FxSheet.glow()
				var fl: float = 1.0 - smoothstep(0.0, 1.0, since)
				draw_texture_rect(g, Rect2(c0 - Vector2(170, 170), Vector2(340, 340)), false, Color(BattleLook.GOLD, 0.55 * fl))
				for k2: int in 22:
					var ang: float = -PI / 2.0 + (fposmod(k2 * 0.618, 1.0) - 0.5) * 2.2
					var sp: float = 260.0 + 160.0 * fposmod(k2 * 0.37, 1.0)
					var pos: Vector2 = c0 + Vector2.from_angle(ang) * sp * since + Vector2(0, 420.0 * since * since)
					draw_circle(pos, 4.5, Color(1.0, 0.82, 0.32, 1.0 - smoothstep(0.9, 1.6, since)))
		if tex != null:
			var sc: float = minf(size.x / float(tex.get_width()), (size.y - 40.0) / float(tex.get_height()))
			var ts: Vector2 = tex.get_size() * sc
			var dy: float = 6.0 * sin(_t * 0.8) if sunk else 0.0
			draw_texture_rect(tex, Rect2(Vector2((size.x - ts.x) / 2.0, dy), ts), false, Color(0.45, 0.6, 0.65, 0.85) if sunk else Color.WHITE)
			if sunk:
				# Bubbles rising off it.
				for k: int in 7:
					var f: float = fposmod(_t * 0.25 + k * 0.143, 1.0)
					var bx: float = size.x * (0.35 + 0.3 * fposmod(k * 0.37, 1.0)) + sin(_t * 2.0 + k) * 6.0
					var by: float = ts.y * (0.8 - f * 0.9)
					draw_arc(Vector2(bx, by), 3.0 + k % 3, 0.0, TAU, 12, Color(0.8, 0.95, 1.0, 0.5 * (1.0 - f)), 1.2, true)
		BattleLook.say(self, Kit.font("cinzel", 700), size.x / 2.0, size.y - 8.0, label, 21, Dossier.INK)


## What banking now pays this captain: the pot through the chest, the rest,
## and the chase drops' odds.
class BankPane:
	extends Control
	var view: Dictionary = {}
	var pot: float = 0.0
	var variant: String = "davy"
	var chest_tex: Texture2D
	var _frames: int = 0

	func _process(_d: float) -> void:
		if _frames < 12:
			_frames += 1
			queue_redraw()

	func _draw() -> void:
		BattleLook.on_dab(self, chest_tex, Rect2(0, 0, 186, 176))
		var chest: Dictionary = Js.obj(view.get("chest"))
		var kf: Font = Kit.font("karla", 600)
		var x0: float = 212.0
		var wd: float = size.x - x0
		draw_string(Kit.font("karla", 700), Vector2(x0, 26), "If you bank now", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Dossier.SOFT)
		draw_string(Kit.font("cinzel", 700), Vector2(x0, 70), "%s ⟡" % Js.thousands(Js.num(view.get("doubloons"))), HORIZONTAL_ALIGNMENT_LEFT, -1, 42, BattleLook.GOLD)
		draw_string(kf, Vector2(x0, 98), "%s in the pot, times %s for the %s" % [Js.thousands(pot), str(chest.get("potMult", 1)), str(view.get("chestLabel", ""))], HORIZONTAL_ALIGNMENT_LEFT, wd, 15, Dossier.SOFT)
		draw_string(Kit.font("karla", 700), Vector2(x0, 134), "+%s Navigation XP   ·   +%s Fathoms" % [Js.thousands(Js.num(view.get("navXp"))), Js.thousands(Js.num(view.get("fathoms")))], HORIZONTAL_ALIGNMENT_LEFT, wd, 16, Dossier.INK)
		draw_string(Kit.font("karla", 700), Vector2(x0, 158), "+%s XP to every hand" % Js.thousands(Js.num(view.get("crewXp"))), HORIZONTAL_ALIGNMENT_LEFT, wd, 16, Dossier.INK)
		draw_string(Kit.font("cinzel", 700), Vector2(0, 212), "The chest could hold", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Dossier.INK)
		# Two columns: the drop, then its chance.
		var col: float = (size.x - 28.0) / 2.0
		var n: int = 0
		for o: Dictionary in Js.list(view.get("odds")):
			var at: Vector2 = Vector2(float(n % 2) * (col + 28.0), 238.0 + float(n / 2) * 24.0)
			var ch: String = ("%.1f%%" % (float(o["chance"]) * 100.0)) if o.get("lockedUntilDepth") == null else "depth %d" % int(o["lockedUntilDepth"])
			draw_string(kf, at, str(o["name"]), HORIZONTAL_ALIGNMENT_LEFT, col - 70.0, 15, Dossier.INK)
			draw_string(Kit.font("karla", 700), at, ch, HORIZONTAL_ALIGNMENT_RIGHT, col, 15, Dossier.SOFT)
			n += 1


## The crew's hulls and votes, and the run's curses and this captain's powers.
class CrewPane:
	extends Control
	var rows: Array = []
	var curses: Dictionary = {}
	var boons: Dictionary = {}
	var _frames: int = 0

	## Static once painted: redrawn for its first frames only (the faces'
	## textures land a frame or two late), as the other panes do.
	func _process(_d: float) -> void:
		if _frames < 12:
			_frames += 1
			queue_redraw()

	func _draw() -> void:
		var head: Font = Kit.font("cinzel", 700)
		draw_string(head, Vector2(0, 16), "The crew", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Dossier.INK)
		var y: float = 34.0
		for r: Dictionary in rows:
			BattleLook.medallion(self, Vector2(24, y + 22), 22.0, r.get("face"), Color(1, 1, 1, 0.3), str(r["name"]).substr(0, 1), 1.0, Vector2(0.5, 0.5), 0.5)
			draw_string(head, Vector2(58, y + 14), str(r["name"]), HORIZONTAL_ALIGNMENT_LEFT, size.x - 170.0, 17, Dossier.INK)
			var share: float = clampf(float(r["hp"]) / maxf(1.0, float(r["max"])), 0.0, 1.0)
			var col: Color = Dossier.HARM if share < 0.3 else (Dossier.WARN if share < 0.6 else Dossier.HELP)
			BattleLook.bar(self, Rect2(58, y + 22, size.x - 58.0, 9), share, share, 0.0, col, col.darkened(0.5))
			draw_string(Kit.font("karla", 600), Vector2(58, y + 50), "%d / %d hull  ·  %s%s" % [int(r["hp"]), int(r["max"]), BattleLook.count(int(r["boons"]), "power"), ("  ·  " + BattleLook.count(int(r["marks"]), "Mark")) if int(r["marks"]) > 0 else ""], HORIZONTAL_ALIGNMENT_LEFT, size.x - 58.0, 14, Dossier.SOFT)
			# Every row says where its captain stands in the vote (only the ones
			# who had voted showed, so nobody could see who was still deciding).
			var v: String = str(r.get("vote", ""))
			if v != "" or r.get("voting", false) == true:
				var t: String = str({ "bank": "Bank", "hold": "Hold", "dive": "Dive" }.get(v, "Deciding"))
				draw_string(Kit.font("karla", 700), Vector2(58, y + 14), t, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 58.0, 14, Dossier.INK if v != "" else Dossier.SOFT)
			y += 66.0
		y += 10.0
		# Sized to what is carried: a long run steps down to smaller rows.
		_px = 40.0
		if y + 90.0 + _rows_of(_names(curses, false)) * 46.0 + _rows_of(_names(boons, true)) * 46.0 > size.y:
			_px = 30.0
		y = _shelf(y, "Curses on the crew", _names(curses, false))
		_shelf(y + 14.0, "Your powers", _names(boons, true))

	## The size of a picture on the shelf below (its row is a little more).
	var _px: float = 40.0

	func _names(d: Dictionary, power: bool) -> Array:
		var out: Array = []
		for id: String in d:
			var cd: Dictionary = Gauntlet.boon_def(id) if power else Gauntlet.curse_def(id)
			var tier: int = int(d[id])
			out.append([str(cd.get("name", id.capitalize())) + ("  " + Gauntlet.tier_label(tier) if tier > 1 or power else ""), _tex(cd.get("image"))])
		return out

	func _rows_of(l: Array) -> int:
		return int(ceilf(l.size() / 2.0))

	## A heading and its pictures by name, two to a row. Returns the foot of it.
	func _shelf(y: float, head: String, l: Array) -> float:
		draw_string(Kit.font("cinzel", 700), Vector2(0, y + 12), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Dossier.INK)
		y += 24.0
		if l.is_empty():
			draw_string(Kit.font("karla", 600), Vector2(0, y + 16), "None yet.", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Dossier.FAINT)
			return y + 26.0
		var col: float = size.x / 2.0
		for i: int in l.size():
			var at: Vector2 = Vector2(float(i % 2) * col, y + float(i / 2) * (_px + 6.0))
			BattleLook.on_dab(self, l[i][1], Rect2(at, Vector2(_px, _px)))
			draw_string(Kit.font("karla", 600), at + Vector2(_px + 9.0, _px / 2.0 + 5.0), str(l[i][0]), HORIZONTAL_ALIGNMENT_LEFT, col - _px - 14.0, 15 if _px > 35.0 else 14, Dossier.INK)
		return y + _rows_of(l) * (_px + 6.0)

	var _texs: Dictionary = {}

	func _tex(path: Variant) -> Texture2D:
		var p: String = str(path if path != null else "").trim_prefix("/")
		if p == "":
			return null
		if not _texs.has(p):
			_texs[p] = Skipper.tex(p)
		return _texs[p]
