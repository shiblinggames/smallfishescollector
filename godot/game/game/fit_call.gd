class_name FitCall
extends Control
## SOMETHING NEW FOR YOUR SHIP (Kong, 2026-12-29: winning an item should offer
## to put it on). Whatever way a raid item came aboard (a raid's crate, a dive,
## a cache, the forge, the crew chest), once she is back on open water with
## nothing up, a few words come over the sea: its picture, what it does, "Fit
## it" and "Not now". Fit it opens Your ship with it in hand. Asked once; it
## goes by itself after LIFE seconds, and the Ship button keeps a dot. A rod
## got from a trader or the crew chest is offered the same way, and "Use it"
## puts it straight in hand (the Tackle Shop does that itself).

const LIFE: float = 16.0
## How long the sea must be quiet first.
const CALM: float = 1.0

var sea: Sea
var holder: VBoxContainer = null
var _asked: Dictionary = {}
var _quiet: float = 0.0
var _t: float = 0.0
var _count: int = -1
var _rods: Dictionary = {}
var _rod_items: int = -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# What is new from before is on the Ship button's dot, not called again.
	for id: String in Armory.unseen(sea.session.profile()):
		_asked[id] = true
	_count = Js.list(sea.session.profile().get("raid_items")).size()
	for t: Variant in sea.session.store.held_rod_tiers(sea.session.uid):
		_rods[float(t)] = true
	_rod_items = _rod_count()


func _rod_count() -> int:
	return Js.obj(sea.session.save.get("rodItems")).size()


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
	# One she has had in hand is not news.
	_rods[Js.num(sea.session.profile().get("rod_tier"))] = true
	if held.size() == _count and _rod_count() == _rod_items:
		return
	_quiet = _quiet + delta if _free_now() else 0.0
	if _quiet < CALM:
		return
	_quiet = 0.0
	_count = held.size()
	_rod_items = _rod_count()
	var rod: float = -1.0
	for t: Variant in sea.session.store.held_rod_tiers(sea.session.uid):
		if not _rods.has(float(t)):
			_rods[float(t)] = true
			rod = float(t)
	var new: Array = Armory.unseen(sea.session.profile()).filter(func(id: String) -> bool: return not _asked.has(id))
	for id: String in new:
		_asked[id] = true
	if not new.is_empty():
		_show(new)
	elif rod >= 0.0:
		_show_rod(rod)


func _show(new: Array) -> void:
	var pics: Array = new.slice(0, 3).map(func(id: String) -> Array: return [SideMenu.item_tex(id), SideMenu.item_shine(id)])
	var one: String = new[0]
	var grade: int = int(Js.num(Js.obj(sea.session.profile().get("raid_item_grades")).get(one)))
	_call(pics, SideMenu.item_name(one) if new.size() == 1 else "%d new raid items" % new.size(),
		", ".join(PackedStringArray(Forge.brief(one, grade).slice(0, 2))) if new.size() == 1 else "None of them is on your ship yet.",
		"Fit it" if new.size() == 1 else "Look at them", func() -> void: sea.open_fit(one))


func _show_rod(tier: float) -> void:
	var rod: Dictionary = Rules.rod(tier)
	_call([[Skipper.tex("%s_thumb.png" % rod.get("slug", "")), ""]], str(rod["name"]),
		", ".join(PackedStringArray(Locker.LockerLoadout.brief(sea.session, "rod", tier).slice(0, 2))), "Use it", func() -> void: _use(tier))


func _use(tier: float) -> void:
	var r: Variant = await sea.session.act("equipTackleRod", [tier])
	if r is Dictionary and (r as Dictionary).has("error"):
		sea._hud.toast(str((r as Dictionary)["error"]))
		return
	sea.session.persist()
	if not is_inside_tree():
		return
	sea._boat.set_look(Skipper.look_of(sea.session.profile()))
	sea._hud.refresh()
	Rumble.tap(10)
	Sound.clunk()


## pics: [picture, how rare] each.
func _call(pics: Array, title: String, does: String, yes: String, then: Callable) -> void:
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
	for pic: Array in pics:
		var p: TextureRect = Side.picture(row, pic[0], 104.0, 104.0)
		if pic[1] != "":
			Side.shine(p, pic[1])
	var words: VBoxContainer = VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	Side.word(words, title, 34, Side.ink(true), true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	Side.word(words, does, 24, Side.ink(true), true, "read").horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var tags: HBoxContainer = HBoxContainer.new()
	tags.alignment = BoxContainer.ALIGNMENT_CENTER
	tags.add_theme_constant_override("separation", 14)
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(tags)
	var fit: Side.Tag = Side.Tag.new(yes, true, true)
	fit.pressed.connect(func() -> void:
		away()
		then.call())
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
