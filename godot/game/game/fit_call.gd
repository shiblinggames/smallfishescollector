class_name FitCall
extends Control
## SOMETHING NEW FOR YOUR SHIP (Kong, 2026-12-29: winning an item should offer
## to put it on). Whatever way a raid item came aboard (a raid's crate, a dive,
## a cache, the forge, the crew chest), once she is back on open water with
## nothing up, a few words come over the sea: its picture, what it does, "Fit
## it" and "Not now". Fit it opens Your ship with it in hand. Asked once; it
## goes by itself after LIFE seconds, and the Ship button keeps a dot.

const LIFE: float = 16.0
## How long the sea must be quiet first.
const CALM: float = 1.0

var sea: Sea
var holder: VBoxContainer = null
var _asked: Dictionary = {}
var _quiet: float = 0.0
var _t: float = 0.0
var _count: int = -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# What is new from before is on the Ship button's dot, not called again.
	for id: String in Armory.unseen(sea.session.profile()):
		_asked[id] = true
	_count = Js.list(sea.session.profile().get("raid_items")).size()


func _free_now() -> bool:
	return sea.stage == null and sea._chart == null and sea._locker == null and not sea._hud.busy() and sea._hud_layer.visible and sea._hud.visible \
		and sea._room_layer.get_child_count() == 0 and sea._hud.phase in ["idle", "result"]


func _process(delta: float) -> void:
	if holder != null:
		_t += delta
		if _t > LIFE or not _free_now():
			away()
		return
	var held: Array = Js.list(sea.session.profile().get("raid_items"))
	if held.size() == _count:
		return
	_quiet = _quiet + delta if _free_now() else 0.0
	if _quiet < CALM:
		return
	_quiet = 0.0
	_count = held.size()
	var new: Array = Armory.unseen(sea.session.profile()).filter(func(id: String) -> bool: return not _asked.has(id))
	for id: String in new:
		_asked[id] = true
	if not new.is_empty():
		_show(new)


func _show(new: Array) -> void:
	_t = 0.0
	holder = VBoxContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	holder.offset_left = -420
	holder.offset_right = 420
	# (Below the boat: the chapter's name and the compass have the top.)
	holder.offset_top = 560
	holder.add_theme_constant_override("separation", 8)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(row)
	for id: String in new.slice(0, 3):
		var p: TextureRect = Side.picture(row, SideMenu.item_tex(id), 104.0, 104.0)
		Side.shine(p, SideMenu.item_shine(id))
	var words: VBoxContainer = VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	var one: String = new[0]
	var grade: int = int(Js.num(Js.obj(sea.session.profile().get("raid_item_grades")).get(one)))
	Side.word(words, SideMenu.item_name(one) if new.size() == 1 else "%d new raid items" % new.size(), 34, Side.ink(true), true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	Side.word(words, ", ".join(PackedStringArray(Forge.brief(one, grade).slice(0, 2))) if new.size() == 1 else "None of them is on your ship yet.", 24, Side.ink(true), true, "read").horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var tags: HBoxContainer = HBoxContainer.new()
	tags.alignment = BoxContainer.ALIGNMENT_CENTER
	tags.add_theme_constant_override("separation", 14)
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(tags)
	var fit: Side.Tag = Side.Tag.new("Fit it" if new.size() == 1 else "Look at them", true, true)
	fit.pressed.connect(func() -> void:
		away()
		sea.open_fit(one))
	tags.add_child(fit)
	var no: Side.Tag = Side.Tag.new("Not now", true, true, true)
	no.pressed.connect(away)
	tags.add_child(no)
	Sound.plip()
	Motion.note_in(holder)


func away() -> void:
	if holder != null and is_instance_valid(holder):
		Motion.note_out(holder)
	holder = null
