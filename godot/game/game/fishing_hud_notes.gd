extends RefCounted
## Part of FishingHud: THE NOTES. The toasts in the lane under the top stack
## (or over the dial while it is up), and the corner notes at the top right
## (the news: achievements, finds, the crew's comings and goings, all through
## news()). Split out of game/fishing_hud.gd on 2026-10-10 for size;
## the HUD forwards toast(), news(), notes_bottom() and _toast.

## The HUD these notes are said on.
var h: FishingHud
## The newest toast (its words are what was last said).
var _toast: Label
## Where the toasts stack: under the lane, or over the dial while it is up.
var _toasts: VBoxContainer
## Toasts held back while a side banner has the sky.
var _toast_wait: Array = []
var _now: float = 0.0
## The lane's stub (an empty hidden label standing for "no toast yet"), kept
## as a reference: it used to be read as the lane's child 0, so anything that
## reordered or freed it made a real toast the "stub", which then never left
## (co-op walkthrough, 2026-10-11: a gold toast stayed up all session).
var _stub: Label
## THE TOAST QUEUE (co-op walkthrough, 2026-10-11: callouts flooded the lane
## and toasts piled on each other): at most TOAST_MAX show; the rest wait
## their turn here, [text, tone], and while any wait the oldest showing one
## leaves once it has been read (TOAST_READ) rather than holding its full time.
var _toast_q: Array = []
const TOAST_READ: float = 1.6
const TOAST_Q_MAX: int = 8


func _init(hud: FishingHud) -> void:
	h = hud


## THE TOASTS: notes stacked under the lane (placed each frame), each in,
## held and out on the NOTE moves; nothing overwrites another.
func build() -> void:
	_toasts = VBoxContainer.new()
	_toasts.add_theme_constant_override("separation", 2)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FishingHud._place(_toasts, Vector2(0.5, 0.0), Vector2(-FishingHud.TOAST_W / 2.0, FishingHud.LANE_Y), Vector2(FishingHud.TOAST_W, 0))
	h.add_child(_toasts)
	_stub = Label.new()
	_stub.visible = false
	_toasts.add_child(_stub)
	_toast = _stub


## THE NEWS (Kong, 2026-12-29: "grouped as well? or collapsed?"). A toast in
## the middle ANSWERS what you just did; what HAPPENS (an achievement, an order
## done, a crewmate coming in) is news, and all of it comes through news() to
## one place at the top right:
##   - what comes in together, of one kind, is one note ("3 achievements");
##   - it waits while you are reeling, fighting or in a menu, and what waited
##     comes as one note a kind, or one for the lot if there were many kinds;
##   - a note folds away into the News button, which counts what is new and
##     opens all of it, by kind (game/news_sheet.gd).
## Settings, Play, News: "count" shows no notes, only the count.
const KINDS: Dictionary = {
	"feats": { "name": "Achievements", "many": "%d achievements" },
	"finds": { "name": "Finds and orders", "many": "%d finds and orders" },
	"crew": { "name": "Your Charter", "many": "%d from your Charter" },
	"sea": { "name": "Around the sea", "many": "%d around the sea" },
}
const KEEP: int = 60
## How long the news lets itself gather before it is told.
const GATHER: float = 0.6
## All of it this sitting, newest first: { kind, title, line, art, at, new }.
var told: Array = []
## Not yet shown.
var _news_q: Array = []
var _news_wait: float = 0.0
var _note_t: float = 0.0


## What the rules just earned (Achievements.sweep queues it in the save),
## taken off the save and shown as notes. A great many at once (a save from
## before achievements) is one note.
func _drain_badges() -> void:
	var q: Array = Js.list(h.session.save.get("badges_new"))
	if q.is_empty():
		return
	h.session.save.erase("badges_new")
	# This machine's captain: the same achievements on Steam.
	SteamLayer.achieve(q)
	var pts: Dictionary = Rules.data()["badgePoints"]
	var defs: Dictionary = {}
	for d: Dictionary in Achievements.defs():
		defs[d["id"]] = d
	var badges: Array = q.filter(func(x: Variant) -> bool: return not str(x).begins_with("color:") and not str(x).begins_with("hat:"))
	var cols: Array = q.filter(func(x: Variant) -> bool: return str(x).begins_with("color:"))
	if badges.size() > 8:
		var sum: float = 0.0
		for b: Variant in badges:
			sum += float(pts.get(b, 0.0))
		news("feats", "%d achievements" % badges.size(), "+%d points. Press the level bar to see them." % int(sum))
	else:
		for b: Variant in badges:
			var d: Dictionary = defs.get(b, {})
			news("feats", str(d.get("name", b)), "%s  ·  +%d point%s" % [d.get("description", ""), int(pts.get(b, 0.0)), "" if int(pts.get(b, 0.0)) == 1 else "s"], Skipper.tex(d.get("imageUrl")))
	for x: Variant in q:
		if str(x).begins_with("hat:"):
			var h: Dictionary = Skipper._find("hats", str(x).trim_prefix("hat:"))
			news("feats", "New hat: %s" % h.get("name", ""), "Wear it from the Locker, Look.", Skipper.tex(h.get("restImageUrl")))
	for c: Variant in cols:
		var cid: String = str(c).trim_prefix("color:")
		var nm: String = cid.capitalize()
		for cc: Dictionary in Rules.data()["characterColors"]:
			if cc["id"] == cid:
				nm = cc["name"]
		news("feats", "New colour: %s" % nm, "Earned with achievement points. Wear it from the Locker, Look.", Skipper.look_art(cid))


var _badge_note: Control


## Recording a film (godot/trailer, FILM_QUIET): no corner notes at all.
static var _film_quiet: bool = OS.get_environment("FILM_QUIET") != ""


## Something happened. kind: one of KINDS. art: the thing itself (the crate, the
## badge, a crewmate's face), never a picture that only stands for it.
func news(kind: String, title: String, line: String = "", art: Texture2D = null) -> void:
	var n: Dictionary = { "kind": kind, "title": title, "line": line, "art": art, "at": Time.get_ticks_msec(), "new": true }
	told.push_front(n)
	if told.size() > KEEP:
		told.resize(KEEP)
	_news_q.append(n)
	_news_wait = GATHER
	h.paint_news()


## How many have not been looked at.
func fresh() -> int:
	return told.reduce(func(sum: int, n: Dictionary) -> int: return sum + (1 if n["new"] else 0), 0)


## Nothing in hand that news would break into.
func _calm() -> bool:
	return h.phase in ["idle", "result"] and not h.busy() and h.is_visible_in_tree() and not is_instance_valid(h._side_banner)


## What is waiting, told as few notes as it can be: { title, line, art }.
static func told_as(q: Array) -> Array:
	var by: Dictionary = {}
	for n: Dictionary in q:
		if not by.has(n["kind"]):
			by[n["kind"]] = []
		(by[n["kind"]] as Array).append(n)
	var out: Array = []
	for k: String in by:
		var each: Array = by[k]
		if each.size() == 1:
			out.append(each[0])
			continue
		var names: PackedStringArray = PackedStringArray()
		for n: Dictionary in each:
			if not names.has(str(n["title"])):
				names.append(str(n["title"]))
		var said: String = ", ".join(names.slice(0, 3))
		if names.size() > 3:
			said += " and %d more" % (names.size() - 3)
		out.append({ "title": str(KINDS[k]["many"]) % each.size(), "line": said, "art": null })
	if out.size() < 3:
		return out
	var parts: PackedStringArray = PackedStringArray()
	for k: String in by:
		parts.append(str(KINDS[k]["many"]) % (by[k] as Array).size() if (by[k] as Array).size() > 1 else str((by[k] as Array)[0]["title"]))
	return [{ "title": "%d pieces of news" % q.size(), "line": ", ".join(parts), "art": null }]


var _to_show: Array = []


func _badge_step(delta: float) -> void:
	# Recording a film (godot/trailer, FILM_QUIET): no notices at the corner.
	if _film_quiet or str(GameSettings.value("news")) == "count":
		_news_q.clear()
		_to_show.clear()
		return
	_note_t -= delta
	_news_wait -= delta
	if _note_t > 0.0 or not _calm():
		return
	if _to_show.is_empty():
		if _news_q.is_empty() or _news_wait > 0.0:
			return
		_to_show = told_as(_news_q)
		_news_q.clear()
	_show_note(_to_show.pop_front())


func _show_note(n: Dictionary) -> void:
	_note_t = Motion.NOTE_HOLD + 1.4
	if _badge_note != null and is_instance_valid(_badge_note):
		Motion.leave(_badge_note)
	# No slip (2026-12-28): a large picture and its words, on water darkened
	# softly behind them.
	var note: Note = Note.new()
	# Unseen until it is measured and placed.
	note.modulate.a = 0.0
	h.add_child(note)
	_badge_note = note
	if n["art"] != null:
		Side.picture(note, n["art"], 92.0, 92.0).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_child(col)
	var words: Array[Label] = [Side.word(col, str(n["title"]), 28, Side.ink(true), true, "title", true)]
	if str(n["line"]) != "":
		words.append(Side.word(col, str(n["line"]), 24, Side.ink(true), true, "read", true))
	for l: Label in words:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.custom_minimum_size.x = 400.0
	Sound.chest(false)
	await h.get_tree().process_frame
	if not is_instance_valid(note):
		return
	note.reset_size()
	# Under the top-right column as it measures now (the water's name, its
	# blurb, a stir line that may wrap, the clock row, the back pill).
	note.position = Vector2(h.size.x - note.size.x - 24.0, _tr_bottom() + 12.0)
	var tw: Tween = note.create_tween()
	note.set_meta("_motion", tw)
	Motion.ease_fade(tw, note, "modulate:a", 1.0, 0.25)
	tw.parallel().tween_property(note, "position:x", note.position.x, 0.3).from(note.position.x + 40.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(Motion.NOTE_HOLD)
	# It folds away into the News button.
	tw.tween_callback(func() -> void:
		note.pivot_offset = Vector2(note.size.x / 2.0, 0.0)
		var to: Vector2 = h.news_at() - Vector2(note.size.x / 2.0, 0.0)
		var out: Tween = note.create_tween().set_parallel()
		note.set_meta("_motion", out)
		out.tween_property(note, "position", to, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		out.tween_property(note, "scale", Vector2(0.16, 0.16), 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		out.tween_property(note, "modulate:a", 0.0, 0.14).set_delay(0.22)
		out.chain().tween_callback(note.queue_free))


## The bottom of the top-right column, in this HUD's coordinates.
func _tr_bottom() -> float:
	if h._tr == null:
		return 150.0
	return h._tr.position.y + h._tr.get_combined_minimum_size().y


## The column above has grown: a piece of news that is up moves down clear of it.
func clear_corner() -> void:
	if _badge_note != null and is_instance_valid(_badge_note):
		_badge_note.position.y = maxf(_badge_note.position.y, _tr_bottom() + 12.0)


## Where the top-right lane is free from (the derby sits here): under the
## column, and under a corner note while one is up.
func notes_bottom() -> float:
	var y: float = _tr_bottom() + 12.0
	if _badge_note != null and is_instance_valid(_badge_note) and _badge_note.modulate.a > 0.01:
		y = maxf(y, _badge_note.position.y + _badge_note.size.y + 12.0)
	return y


## THE TOASTS (spec 1.6 and 1.2): each a note on the water in the toast lane,
## in on NOTE_IN, held NOTE_HOLD, out on NOTE_OUT; a newer one stacks under
## the last instead of overwriting it, a repeat only holds the one showing a
## little longer, and while a side banner has the sky they wait for it.
## tone: "" plain words, "good" good news (the gold), "name" a place or a
## headline word (Cinzel), "danger" a warning, "dim" quiet.
func toast(text: String, tone: String = "") -> void:
	text = NextStep.fuller(text)
	if text == "":
		return
	if _toasts == null:
		return
	if is_instance_valid(h._side_banner) and not h._side_banner.is_queued_for_deletion():
		# A place's name is the banner's to say; anything else waits for it.
		if tone != "name":
			_toast_wait.append([text, tone])
		return
	var live: Array = _live()
	for n: Label in live:
		if n.text == text:
			n.set_meta("until", _now + Motion.NOTE_HOLD)
			_toast = n
			return
	# The lane is full: it waits its turn (once; a repeat already waiting
	# is not queued twice).
	if live.size() >= FishingHud.TOAST_MAX:
		if not _toast_q.any(func(q: Array) -> bool: return q[0] == text):
			_toast_q.append([text, tone])
			if _toast_q.size() > TOAST_Q_MAX:
				_toast_q.pop_front()
		return
	var l: Label
	match tone:
		"name":
			l = Side.word(_toasts, text, 30, Kit.SEA_INK, true)
		"good":
			l = Side.word(_toasts, text, 25, Kit.SEA_GOLD, true, "read")
		"danger":
			l = Side.word(_toasts, text, 25, Kit.DANGER_INK, true, "read")
		"dim":
			l = Side.word(_toasts, text, 25, Kit.DIM, true, "read")
		_:
			l = Side.word(_toasts, text, 25, Kit.SEA_INK, true, "read")
	Kit.lift(l)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Clear of the news at the right.
	l.custom_minimum_size.x = 500.0
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_meta("until", _now + Motion.NOTE_IN + Motion.NOTE_HOLD)
	l.set_meta("born", _now)
	Motion.note_in(l)
	_toast = l


## The toasts showing now (not the stub, not one already leaving).
func _live() -> Array:
	var live: Array = []
	for n: Node in _toasts.get_children():
		if n is Label and n != _stub and n.visible and not n.has_meta("gone") and not n.is_queued_for_deletion():
			live.append(n)
	return live


## The stub (kept for anything that still asks for it).
func _toast_stub() -> Node:
	return _stub


func _toast_out(l: Label) -> void:
	if l.has_meta("gone"):
		return
	l.set_meta("gone", true)
	l.set_meta("gone_at", _now)
	Motion.note_out(l)


## Each frame: toasts whose time is up leave; held ones go once the banner
## has gone; the lane sits under the top stack, or over the dial while it
## is up (over the dim, above the fight's readouts).
func _toast_step(delta: float) -> void:
	_now += delta
	# A banner with a tip under it stays long: once it could be read, it makes
	# way for whatever is waiting.
	if not _toast_wait.is_empty() and is_instance_valid(h._side_banner) and h._side_banner.has_meta("why_until") and Time.get_ticks_msec() > int(h._side_banner.get_meta("why_until")):
		h._side_banner.remove_meta("why_until")
		Motion.leave(h._side_banner, true, false)
	if not _toast_wait.is_empty() and not is_instance_valid(h._side_banner):
		var held: Array = _toast_wait.duplicate()
		_toast_wait.clear()
		for w: Array in held:
			toast(w[0], w[1])
	for n: Node in _toasts.get_children():
		if not (n is Label) or n == _stub:
			continue
		if not n.has_meta("gone") and _now >= float(n.get_meta("until", 0.0)):
			_toast_out(n as Label)
		elif n.has_meta("gone") and _now - float(n.get_meta("gone_at", _now)) > Motion.NOTE_OUT + 0.6 and not n.is_queued_for_deletion():
			# A toast sent out in the same frame it arrived: its fade-in (which
			# waits a frame to be laid out) killed the fade-out, and it stayed
			# up for good. Whatever is still here this long after leaving goes.
			n.queue_free()
	# The queue: while toasts wait, the oldest showing one leaves once read;
	# a waiting one comes in as soon as there is room.
	if not _toast_q.is_empty() and not is_instance_valid(h._side_banner):
		var live: Array = _live()
		if live.size() >= FishingHud.TOAST_MAX:
			var oldest: Label = live[0]
			if _now - float(oldest.get_meta("born", 0.0)) >= TOAST_READ:
				_toast_out(oldest)
		else:
			var q: Array = _toast_q.pop_front()
			toast(q[0], q[1])
	# A wrapping toast measures itself one letter wide the frame it is made
	# (a name 400px tall) and does not say when it settles: the lane asks
	# again each frame, or it keeps that height and, over the dial, grows
	# off the top of the screen (2026-10-12). A box never shrinks on its own
	# when its minimum drops, so it is cut back to it (the offsets below
	# then set where it stands).
	for n: Node in _toasts.get_children():
		(n as Control).update_minimum_size()
	_toasts.size = Vector2(_toasts.size.x, 0.0)
	if h._dial != null and h._dial.visible:
		var bottom: float = h._dial.position.y - (100.0 if h._status.text != "" else 10.0)
		_toasts.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_toasts.offset_top = bottom
		_toasts.offset_bottom = bottom
	else:
		var y: float = h._lane.position.y + h._lane.get_combined_minimum_size().y + (6.0 if h._lane.get_combined_minimum_size().y > 0.0 else 0.0)
		_toasts.grow_vertical = Control.GROW_DIRECTION_END
		_toasts.offset_top = y
		_toasts.offset_bottom = y


## A note's row, and the soft dark on the water behind it.
class Note:
	extends HBoxContainer
	static var _soft: Texture2D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_constant_override("separation", 18)
		if _soft == null:
			_soft = Glow.radial(128, Side.OUTLINE, false)

	func _draw() -> void:
		draw_texture_rect(_soft, Rect2(-size * Vector2(0.28, 0.6), size * Vector2(1.56, 2.2)), false, Color(1, 1, 1, 0.85))
