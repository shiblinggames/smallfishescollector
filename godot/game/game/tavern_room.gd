class_name TavernRoom
extends SideMenu
## THE TAVERN (Godot port of /tavern, the social room; core/tavern.gd), the
## room with other captains in it. A menu with no panel (game/side_menu.gd;
## Kong, 2026-12-28), on the day's cream:
##   OVERHEARD  three snatches of the room's talk, turning over on the hour
##              (how the game teaches itself: nobody is talking to you); the
##              two at that table stand on the sea, talking
##   REGULARS   the nine out on the water and where you stand with them, read
##              only: rapport moves by pulling alongside them
##   YOUR CREW  the Charter's captains, who is aboard now, and their papers
## The web's daily tot and races are gone with the port's cuts.

## The talk last read out (it is said line by line only the first time).
var _said: String = ""


func _init() -> void:
	heading = "The Tavern"
	night = false
	wide = 700.0
	_tab = "heard"


func _tabs() -> Array:
	return [["heard", "Overheard"], ["regulars", "The regulars"], ["crew", "Your crew"]]


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	match _tab:
		"regulars":
			_regulars(box, v)
		"crew":
			_crew(box, v)
		_:
			_overheard(box, v)


## A captain in the place of a tile's or a line's picture.
static func _stand_in(r: Side.Row, face: Dictionary, wide_px: float) -> void:
	var pic: Control = r.get_meta("pic")
	var b: Control = Avatar.bust(face, wide_px)
	b.set_anchors_preset(Control.PRESET_CENTER)
	b.position = -b.custom_minimum_size / 2.0
	pic.add_child(b)


## One of two at a table, turned to the other.
static func _turned(face: Dictionary, at: int) -> Dictionary:
	return face.merged({ "mirrored": at == 0 }, true)


## Captains sat at a table, lamplight behind them: one, or two talking.
func _at_table(v: Control, faces: Array, px: float) -> void:
	var tall: float = px * Avatar.BUST.size.y / Avatar.BUST.size.x
	var gap: float = px * 0.16
	var across: float = px * faces.size() + gap * (faces.size() - 1)
	var c: Control = Control.new()
	c.custom_minimum_size = Vector2(across + 120.0, tall + 74.0)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(c)
	for i: int in faces.size():
		var b: Control = Avatar.bust(_turned(faces[i], i) if faces.size() > 1 else faces[i], px)
		b.position = Vector2(60.0 + i * (px + gap), 0)
		Side.shine(b, "rare", false, false, LAMP)
		c.add_child(b)
	var top: Control = Control.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.draw.connect(func() -> void:
		var w: float = top.size.x
		for x: float in [34.0, w - 58.0]:
			Side.slip(top, PackedVector2Array([Vector2(x, tall + 20), Vector2(x + 24, tall + 20), Vector2(x + 21, tall + 72), Vector2(x + 3, tall + 70)]), Color("#3a2215"))
		Side.slip(top, PackedVector2Array([Vector2(6, tall - 5), Vector2(w - 3, tall - 3), Vector2(w - 8, tall + 30), Vector2(2, tall + 28)]), Color("#4a2c1b"))
		Side.slip(top, PackedVector2Array([Vector2(0, tall - 7), Vector2(w - 2, tall - 5), Vector2(w, tall + 9), Vector2(3, tall + 8)]), Color("#8a5a34")))
	c.add_child(top)


# ── Overheard ─────────────────────────────────────────────────────────────────

func _overheard(box: VBoxContainer, v: VBoxContainer) -> void:
	var talk: Array = Tavern.overheard(session.uid, Clock.now_ms())
	var pick: int = _picked(range(talk.size()), 0)
	for i: int in talk.size():
		var h: Dictionary = talk[i]
		var two: bool = (h["say"] as Array).size() > 1
		var r: Side.Row = Side.Row.new(_field, 150.0, i == pick)
		box.add_child(r)
		_pressing(r, i == pick, func() -> void: _choose(i))
		var row: HBoxContainer = r.inside(4)
		for k: int in (2 if two else 1):
			var b: Control = Avatar.bust(_turned(h["faces"][k], k) if two else h["faces"][k], 128.0)
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(b)
		var l: Label = Side.give(Side.word(row, _cap(str(h["from"])), 27, r.ink()))
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_field.gap(16, box)
	_says(box, "The room turns over on the hour.")
	var table: Dictionary = talk[pick]
	var says: Array = table["say"]
	_at_table(v, (table["faces"] as Array).slice(0, 2 if says.size() > 1 else 1), 290.0 if says.size() > 1 else 400.0)
	_field.gap(26, v)
	var first: bool = _said != str(says[0])
	_said = str(says[0])
	for i: int in says.size():
		var l: Label = Side.word(v, "“%s”" % says[i], 30, Side.ink(true), true, "read", true)
		if says.size() > 1:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if i % 2 == 1 else HORIZONTAL_ALIGNMENT_LEFT
		_field.gap(8, v)
		if first and i > 0:
			l.modulate.a = 0.0
			var tw: Tween = l.create_tween()
			tw.tween_interval(0.9 * i)
			tw.tween_property(l, "modulate:a", 1.0, 0.25)


static func _cap(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)


# ── The regulars ──────────────────────────────────────────────────────────────

func _regulars(box: VBoxContainer, v: VBoxContainer) -> void:
	var st: Array = Folk.state(session.store, session.uid)
	st.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["points"]) > float(b["points"]))
	var ids: Array = st.map(func(r: Dictionary) -> String: return str(r["folkId"]))
	var pick: String = _picked(ids, ids[0])
	var g: GridContainer = _shelf(box, 3)
	for r: Dictionary in st:
		var id: String = str(r["folkId"])
		var f: Dictionary = Folk.by_id(id)
		var row: Side.Row = _thing(g, 180.0, id == pick, null, str(f.get("short", f["name"])), Folk.TIER_NAME[int(r["tier"])], "", func() -> void: _choose(id))
		_stand_in(row, Js.obj(f.get("face")), 150.0)
		if float(r["points"]) <= 0.0 and id != pick:
			(row.get_meta("pic") as Control).modulate.a = 0.5
		if id == pick:
			_regular_side(v, f, r)


func _regular_side(v: VBoxContainer, f: Dictionary, r: Dictionary) -> void:
	var tier: int = int(r["tier"])
	_at_table(v, [Js.obj(f.get("face"))], 400.0)
	_field.gap(12, v)
	_title(v, str(f["name"]))
	_words(v, "%s, in %s." % [str(f["role"]), _water(str(f["zoneId"]))], 25)
	_words(v, Kit.clean_copy(str(f.get("blurb", ""))), 23)
	_field.gap(6, v)
	Side.word(v, Folk.TIER_NAME[tier], 44, Side.ink(true), true)
	_words(v, "They could not think more of you." if tier >= 4 else ("Pull alongside and have a word. Regulars warm to captains who keep turning up." if float(r["points"]) <= 0.0 else "Next, %s." % Folk.TIER_NAME[tier + 1].to_lower()), 23)
	if r["want"] != null:
		_field.gap(10, v)
		var row: HBoxContainer = _row(v, 12)
		Side.picture(row, Skipper.fish_thumb(str(r["want"]["name"])), 84.0, 130.0)
		var l: Label = Side.word(row, "Would love a %s." % str(r["want"]["name"]), 26, Side.ink(true), true)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER


static func _water(zone: String) -> String:
	return str(Finn.WATER_NAMES.get(zone, "Open water")).replace("The ", "the ")


# ── Your crew ─────────────────────────────────────────────────────────────────

func _crew(box: VBoxContainer, v: VBoxContainer) -> void:
	var ch: Charter = session.charter
	var berths: Array = Js.list(ch.data.get("berths")) if ch != null else []
	if berths.size() <= 1:
		_says(box, "You are sailing on your own.")
		_says(box, "A Charter is a crew of captains sharing one sea, one purse and one homestead. Found one from the title screen, and friends can join it there.")
		_at_table(v, [_look(Skipper.look_of(session.profile()))], 440.0)
		_field.gap(12, v)
		_title(v, "Just you")
		return
	var pick: String = _picked(berths.map(func(b: Dictionary) -> String: return str(b["key"])), str(berths[0]["key"]))
	var g: GridContainer = _shelf(box, 3)
	var aboard: int = 0
	for b: Dictionary in berths:
		var key: String = str(b["key"])
		var here: bool = ch.sessions.has(b["key"])
		aboard += 1 if here else 0
		var r: Side.Row = _thing(g, 180.0, key == pick, null, str(b.get("name", "?")), "Aboard" if here else "Ashore", "", func() -> void: _choose(key))
		_stand_in(r, _look(Js.obj(b.get("look"))), 150.0)
		if not here and key != pick:
			(r.get_meta("pic") as Control).modulate.a = 0.5
		if key != pick:
			continue
		_at_table(v, [_look(Js.obj(b.get("look")))], 440.0)
		_field.gap(12, v)
		_title(v, str(b.get("name", "?")))
		_words(v, "Aboard now." if here else "Ashore.", 26)
		_field.gap(12, v)
		_button(v, "Read the papers", func() -> void: _papers(ch, key))
	_field.gap(16, box)
	_says(box, "%s, %d of %d aboard." % [str(ch.data.get("name", "The Charter")), aboard, berths.size()])


static func _look(l: Dictionary) -> Dictionary:
	return { "characterColor": str(Js.nz(l.get("color"), "default")), "hat": l.get("hat") }


func _papers(ch: Charter, key: String) -> void:
	var log: CaptainsLog = CaptainsLog.for_berth(ch, key)
	if log != null:
		add_child(log)
