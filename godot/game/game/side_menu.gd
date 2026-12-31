class_name SideMenu
extends Control
## WHAT THE FORGE, THE GUNWHARF, THE HOMESTEAD AND THE TAVERN SHARE: a menu with
## no panel (game/side.gd). A field at the left (dark, or the fishing side's
## cream with night = false) with the title, the tabs and what there is to press; whatever is picked, large on the sea. A menu says
## what its tabs are (_tabs), fills the field (_fill) and the sea with it, and
## what stands along the top (_purses).

signal closed

const FIELD_W: float = 820.0
## The words' room inside the field.
const INNER: float = FIELD_W - Side.LEFT - Side.RIGHT
const GAP: int = 8
const OUT_S: float = 0.24
const LAMP: Color = Color(0.93, 0.86, 0.68)
const GOOD: Color = Color(0.62, 0.92, 0.66)
const BAD: Color = Color(1.0, 0.64, 0.54)

var session: Session
var heading: String = ""
var _title_l: Label
## Which side it is on, and how wide its field is (set in _init).
var night: bool = true
var wide: float = FIELD_W
## The game itself goes on behind it, softened, in place of open water.
var live: bool = false
var _tab: String = ""
## What is picked on each tab.
var _picks: Dictionary = {}
var _field: Side.Field
var _right: Control
var _scroll: ScrollContainer
## Where each list was scrolled to (a redraw keeps it).
var _keep: Dictionary = {}
var _drawn: String = ""
var _refocus: bool = false
## A line along the top of the sea: what went wrong, or what came of it.
var _note: String = ""
var _note_col: Color = BAD
var _was: Dictionary = {}


## The word that shuts it ("Close" for one opened anywhere at sea).
var out_word: String = "Leave"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.make()
	if night:
		set_meta("night_root", true)
	Side.sea(self, 0.2, Vector2(0.76, 0.5), live)
	_right = Side.open_side(self, wide)
	_field = Side.Field.new(wide, night)
	add_child(_field)
	_field.come_in()
	_paint()


func close() -> void:
	if Motion.closing(self):
		return
	closed.emit()
	# It goes as it came (it was simply gone in a frame, 2026-12-30): the page off
	# to the left, and the sea clear again.
	if is_inside_tree() and _field != null:
		var tw: Tween = create_tween().set_parallel()
		Motion.ease_exit(tw, _field, "position:x", -wide * 0.35, OUT_S)
		tw.tween_property(self, "modulate:a", 0.0, OUT_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	Motion.dismiss(self, null, null, OUT_S + 0.02)


## Back out of whatever is open inside the menu; false when nothing was.
func _step_back() -> bool:
	if _prize == "":
		return false
	_prize = ""
	_paint()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fish_back"):
		get_viewport().set_input_as_handled()
		if not _step_back():
			close()


# ── What a menu fills in ──────────────────────────────────────────────────────

func _tabs() -> Array:
	return []


## A menu with many pages puts them in groups: [[id, name, [tab keys]], ...].
## The groups stand in the first row, the pages of the one open in a second.
func _groups() -> Array:
	return []


## The page each group was last on.
var _last_in: Dictionary = {}


## [[key, amount, "%s ⟡"], ...] along the top of the sea.
func _purses() -> Array:
	return []


func _fill(_box: VBoxContainer, _v: VBoxContainer) -> void:
	pass


## The list's own name, for where it was scrolled to.
func _place() -> String:
	return _tab


# ── The page ──────────────────────────────────────────────────────────────────

func _paint() -> void:
	if _field == null or not is_inside_tree() or Motion.closing(self):
		return
	if _scroll != null and is_instance_valid(_scroll):
		_keep[_drawn] = _scroll.scroll_vertical
	for holder: Control in [_field.col, _right]:
		for c: Node in holder.get_children():
			holder.remove_child(c)
			c.queue_free()
	_drawn = _place()
	var top: VBoxContainer = _field.pad(0)
	_title_l = Side.fit(Side.word(top, heading, 66, Side.ink(night)), _inner() - 40.0, 66, 36)
	var t: Array = _tabs()
	if not t.is_empty():
		_field.gap(4, top)
		var gs: Array = _groups()
		if gs.is_empty():
			_field.tabs(top, t, _tab, _to_tab, 22)
		else:
			_group_tabs(top, gs, t)
	_field.gap(14)
	_top_bar()
	_above()
	var l: Dictionary = _field.list()
	_scroll = l["scroll"]
	var v: VBoxContainer = Side.show_col(_right)
	_fill(l["box"], v)
	Side.settle(v, _rest())
	_refocus = false
	_scroll.set_deferred("scroll_vertical", int(_keep.get(_drawn, 0)))


func _to_tab(k: Variant) -> void:
	_tab = String(k)
	_say("")
	_opened()
	_paint()


## The groups, and the pages of the one that is open.
func _group_tabs(top: VBoxContainer, gs: Array, t: Array) -> void:
	var first: Array = []
	var pages: Dictionary = {}
	var on: String = ""
	for g: Array in gs:
		var mine: Array = t.filter(func(o: Array) -> bool: return (g[2] as Array).has(o[0]))
		if mine.is_empty():
			continue
		pages[g[0]] = mine
		first.append([g[0], g[1], mine.any(func(o: Array) -> bool: return o.size() > 2 and o[2] == true)])
		if mine.any(func(o: Array) -> bool: return o[0] == _tab):
			on = str(g[0])
			_last_in[on] = _tab
	_field.tabs(top, first, on, func(k: Variant) -> void:
		var there: Array = (pages[k] as Array).map(func(o: Array) -> String: return str(o[0]))
		var was: String = str(_last_in.get(k, ""))
		_to_tab(was if there.has(was) else there[0]), 29)
	if on != "" and (pages[on] as Array).size() > 1:
		_field.tabs(top, pages[on], _tab, _to_tab, 22)


## Where what is picked stands on this tab, so that it never moves
## (Side.settle): [how far down its name is, how tall its picture]. [] leaves
## the page in the middle, for one with nothing to pick between.
func _rest() -> Array:
	return []


## What stays put over the list (what it shows, how it is sorted).
func _above() -> void:
	pass


## A tab was pressed (before it is drawn).
func _opened() -> void:
	pass


func _say(t: String, col: Color = BAD) -> void:
	_note = NextStep.fuller(t)
	_note_col = col


## A rules call's answer: a refusal goes along the top.
func _refused(r: Variant) -> bool:
	if r is Dictionary and (r as Dictionary).has("error"):
		_say(str(r["error"]))
		return true
	_say("")
	return false


func _top_bar() -> void:
	var bar: HBoxContainer = Side.top_bar(_right, close, out_word)
	var at: int = 0
	for o: Array in _purses():
		var key: String = o[0]
		var now: float = float(o[1])
		var how: String = o[2]
		var pl: Label = Side.word(bar, how % Js.thousands(now), 32, Side.FATHOMS if key == "fathoms" else Paper.NIGHT_GOLD, true)
		bar.move_child(pl, at)
		at += 1
		if _was.has(key) and float(_was[key]) != now:
			Motion.count(pl, float(_was[key]), now, func(x: float) -> void:
				pl.text = how % Js.thousands(round(x)))
		_was[key] = now
	if _note != "":
		Side.bar_word(bar, _note, 22, _note_col)


## The words' room inside the field.
func _inner() -> float:
	return wide - Side.LEFT - Side.RIGHT


# ── In the field ──────────────────────────────────────────────────────────────

func _says(box: VBoxContainer, t: String) -> void:
	Side.word(_field.pad(0, box), t, 23, Side.soft(night), false, "read", true)
	_field.gap(10, box)


## How a page works, on hover beside its title (a pad reads it on the list).
func _how_to(box: VBoxContainer, t: String) -> void:
	if Pad.on:
		_says(box, t)
	else:
		Side.more(_title_l, t)


func _head(box: VBoxContainer, t: String) -> Label:
	_field.gap(18, box)
	var l: Label = Side.word(_field.pad(0, box), t, 30, Side.ink(night))
	_field.gap(6, box)
	return l


## Pictures side by side, `cols` to a row.
func _shelf(box: VBoxContainer, cols: int) -> GridContainer:
	var g: GridContainer = GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", GAP)
	g.add_theme_constant_override("v_separation", GAP)
	_field.pad(0, box).add_child(g)
	return g


## One thing on a shelf. shine: how rare, as light.
func _thing(g: GridContainer, h: float, on: bool, tex: Texture2D, name: String, sub: String, shine: String, press: Callable) -> Side.Row:
	var w: float = floorf((_inner() - GAP * (g.columns - 1)) / g.columns)
	var r: Side.Row = Side.tile(_field, g, w, h, on, tex, name, sub)
	if shine != "":
		Side.shine(r.get_meta("pic") as Control, shine, on == night)
	_pressing(r, on, press)
	return r


## One line of a list.
func _line(box: VBoxContainer, h: float, on: bool, tex: Texture2D, name: String, sub: String, right: String, press: Callable) -> Side.Row:
	var r: Side.Row = Side.line(_field, box, h, on, tex, name, sub, right)
	_pressing(r, on, press)
	return r


func _pressing(r: Side.Row, on: bool, press: Callable) -> void:
	r.pressed.connect(func() -> void:
		_refocus = true
		Rumble.tap(8)
		press.call())
	if on and _refocus:
		_grab.call_deferred(r.get_instance_id())


## Drawn again in the same frame, the one asked for is already gone.
func _grab(id: int) -> void:
	var r: Control = instance_from_id(id) as Control
	if r != null and r.is_inside_tree():
		r.grab_focus()


## Pick this and draw again.
func _choose(key: Variant) -> void:
	_picks[_tab] = key
	_say("")
	_paint()


## What stands picked on this tab: still there, or `first`.
func _picked(keys: Array, first: Variant) -> Variant:
	if not _picks.has(_tab) or not keys.has(_picks[_tab]):
		_picks[_tab] = first
	return _picks[_tab]


# ── On the sea ────────────────────────────────────────────────────────────────

## The picture, `tall` of the screen's height, a light behind it. key: how
## rare (Side.shine), a Legendary's with its shafts and embers; else a lamp.
func _picture(v: Control, tex: Texture2D, tall: float, key: String = "") -> TextureRect:
	var h: float = get_viewport_rect().size.y * tall
	var p: TextureRect = Side.picture(v, tex, h, h * 1.25)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if key == "":
		Side.shine(p, "rare", false, false, LAMP)
	else:
		Side.shine(p, key, false, true)
	return p


func _title(v: Control, t: String) -> void:
	Side.fit(Side.word(v, t, 64, Side.ink(true), true), get_viewport_rect().size.x - wide - Side.Field.WANDER - 80.0, 64, 36)


func _words(v: Control, t: String, px: int = 24, col: Color = Side.ink(true)) -> void:
	if t != "":
		Side.word(v, t, px, col, true, "read", true)


## Whether a boat goes straight back out by itself, or stops after this one (the
## Boathouse at level 3; core/trips.gd).
func _keep_going(v: Control, kind: String, key: String, on: bool) -> void:
	_button(v, "Stop after this trip" if on else "Keep them going", func() -> void:
		var r: Variant = await session.act("tripKeep", [kind, key, not on])
		session.persist()
		if _refused(r):
			Sound.slack()
		else:
			Sound.knock()
		_paint(), false, true)


func _row(v: Control, sep: int = 14) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", sep)
	v.add_child(h)
	return h


## The one button.
func _button(v: Control, t: String, press: Callable, off: bool = false, quiet: bool = false) -> Side.Tag:
	var b: Side.Tag = Side.Tag.new(t, true, quiet, quiet)
	b.disabled = off
	b.pressed.connect(press)
	v.add_child(b)
	return b


## The button for something sold: its price, or what is still missing.
func _buy(v: Control, cost: float, nav: int, press: Callable, word: String = "Buy") -> void:
	_field.gap(12, v)
	var p: Dictionary = session.profile()
	var have: int = Loadout.nav_level_from_xp(Js.num(p.get("expedition_xp")))
	var purse: float = Js.num(p.get("doubloons"))
	if have < nav:
		_button(v, "Opens at Navigation %d" % nav, press, true)
		_field.gap(4, v)
		Side.climb(v, "Navigation", have, nav)
		return
	_button(v, "%s for %s ⟡" % [word, Js.thousands(cost)], press, purse < cost)
	if purse < cost:
		Side.climb(v, "Your purse", purse, cost, " ⟡")


# ── What a crate may hold ─────────────────────────────────────────────────────

## The prize being read about, by its id ("" for none).
var _prize: String = ""


## A PRIZE A CRATE MAY HOLD (Kong, 2026-12-29: "you can't see what the drops
## actually do"): held over, it says what it does; pressed, it stands large on
## the sea (_prize_shown) until it is pressed again.
func _prize_tile(g: GridContainer, w: float, h: float, id: String, name: String, sub: String, shine: String = "") -> Side.Row:
	var l: Array = NodeSheet.loot(id)
	var on: bool = _prize == id
	var r: Side.Row = Side.Row.new(_field, h + 88.0, on, false, w)
	g.add_child(r)
	var s: VBoxContainer = NodeSheet.small(r, l[0], w - 8.0, h, name, sub, l[1] if shine == "" else shine, on)
	s.position = Vector2(4, 5)
	r.tooltip_text = prize_tip(id)
	_pressing(r, on, func() -> void:
		_prize = "" if on else id
		_paint())
	return r


## The prize picked, large on the sea in place of whoever holds it; false when
## none is. back: who that is ("" where a line of captains needs the room: the
## tile pressed again, or Esc, puts it away).
func _prize_shown(v: VBoxContainer, tall: float, back: String) -> bool:
	if _prize == "":
		return false
	var l: Array = NodeSheet.loot(_prize)
	_picture(v, l[0], tall, l[1])
	_title(v, prize_name(_prize))
	(v.get_child(-1) as Control).custom_minimum_size.y = 84.0
	# What it does has one height, so nothing moves between one prize and the next.
	var page: VBoxContainer = v
	v = VBoxContainer.new()
	v.custom_minimum_size.y = PRIZE_WORDS
	v.add_theme_constant_override("separation", page.get_theme_constant("separation"))
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(v)
	if Armory.item(_prize).is_empty():
		_words(v, _paint_says(_prize), 23)
	else:
		_does(v, _prize, 0)
		if back == "":
			return true
		_field.gap(4, v)
		_words(v, "You have one already." if Js.includes(Js.list(session.profile().get("raid_items")), _prize) else "Once it is yours, mount it on your ship at the Gunwharf.", 22)
	if back == "":
		return true
	_button(page, "Back to %s" % back, func() -> void:
		_prize = ""
		_paint(), false, true)
	return true


const PRIZE_WORDS: float = 150.0
const PAINT: String = "Paint for your ship. It changes how she looks, not how she fights."
const HAT: String = "A hat for your captain. Put it on in your Locker!"


static func _paint_says(id: String) -> String:
	return HAT if id.begins_with("hat:") else PAINT


static func prize_name(id: String) -> String:
	for sk: Dictionary in Js.list(Rules.data().get("shipSkins")):
		if sk["id"] == id:
			return str(sk.get("name", id))
	var hat: Dictionary = Rules.hat_drop(id)
	return str(hat["name"]) if not hat.is_empty() else item_name(id)


## What a prize says when held over.
static func prize_tip(id: String) -> String:
	return "%s\n%s" % [prize_name(id), _paint_says(id)] if Armory.item(id).is_empty() else item_tip(id, 0)


# ── Raid items ────────────────────────────────────────────────────────────────

static func item_name(id: String) -> String:
	return str(Armory.item(id).get("name", id))


static func item_tex(id: String) -> Texture2D:
	return Skipper.tex(str(Armory.item(id).get("image", "")).trim_prefix("/"))


static func item_shine(id: String) -> String:
	var r: String = Kit.rarity_key(Armory.item(id).get("rarity", ""))
	return "legendary" if not Side.SHINE.has(r) and str(Armory.item(id).get("rarity", "")) == "ancient" else r


## WHAT AN ITEM DOES, large: a number and a few words for each thing, then a
## plain line for whatever is not a number. next: the grade it could go to, its
## numbers under these (-1 for none).
func _does(v: Control, id: String, grade: int, next: int = -1) -> void:
	var now: Array = Forge.tempered_effects(Armory.effects_of(id), grade)
	var then: Array = Forge.tempered_effects(Armory.effects_of(id), next) if next >= 0 else []
	var each: Array = []
	var plain: Array[String] = []
	for i: int in now.size():
		var f: Array = Forge.figure(now[i])
		if f.is_empty():
			plain.append(Forge.effect_line(now[i]) + ".")
			continue
		if i < then.size():
			var g: Array = Forge.figure(then[i])
			f.append_array(["%s at +%d" % [g[0], next] if g[0] != f[0] else "", GOOD])
		each.append(f)
	var small: bool = each.size() > 3
	for i: int in range(0, each.size(), 3):
		Side.numbers(v, each.slice(i, i + 3), 38 if small else 50)
	if each.is_empty() and plain.is_empty():
		plain.append(str(Armory.item(id).get("description", "")))
	if not plain.is_empty():
		_field.gap(4, v)
		_words(v, " ".join(plain), 22)


## What a press on an item says when held over it.
static func item_tip(id: String, grade: int) -> String:
	var l: Array = Forge.lines(id, grade)
	return item_name(id) + "\n" + ("\n".join(PackedStringArray(l)) if not l.is_empty() else str(Armory.item(id).get("description", "")))
