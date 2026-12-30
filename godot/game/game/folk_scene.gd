class_name FolkScene
extends "res://game/talk_modal.gd"
## A WORD WITH ONE OF THE REGULARS (Godot port of app/(app)/sea/FolkScene.tsx,
## the rest of the sea, stage 4): their face, their voice typed out, where you
## stand with them, and what you can say.
##
## What you can say: the day's word ("So how have you
## been?", +1 rapport, once a day, listed greyed once had), the questions their
## tier opens (free, each once a visit, some with a beat after), and the job:
## ask what they are after, then, once you have landed one since they asked,
## hand it over (+3). A tier crossed puts up the crest: "You are now", the
## tier, and what they said, large on the sea.
##
## Everything goes through Session.act, so a crewmate's word is still theirs:
## rapport is personal in a Charter.
##
## The shell (field, typed line, choices, input) is the talk modal shared
## with FinnScene (game/talk_modal.gd).

## The standing changed: the row as it is now (the trader panel redraws the
## rod block off it).
signal changed(rap: Dictionary)

var folk: Dictionary = {}
var rap: Dictionary = {}
## Their boat, hat and colour, in the Skipper's keys.
var look: Dictionary = {}
var _bar_box: VBoxContainer
var _crest: Control
var _follow: Variant = null
var _gained: float = 0.0


func _ready() -> void:
	_build(str(folk["short"]), Folk.role_for(folk, _tier()))
	_line.done.connect(_show_choices)
	Title.angler(_stage, look, 440.0)
	_bar_box = VBoxContainer.new()
	_bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_box.add_theme_constant_override("separation", 4)
	_stage.add_child(_bar_box)
	_draw_bar(false)
	_line.say(str(folk["greeting"]))


func _tier() -> int:
	return Folk.tier_for(Js.num(rap.get("points")))


## Where you stand: the tier, how far to the next, and the bar (from where it
## was, when something just moved it, with the gain floating off it).
func _draw_bar(animate: bool) -> void:
	for c: Node in _bar_box.get_children():
		c.queue_free()
	var points: float = Js.num(rap.get("points"))
	var tier: int = Folk.tier_for(points)
	var floor_at: float = Folk.TIER_AT[tier]
	var ceil_at: float = Folk.TIER_AT[4] if tier == 4 else Folk.TIER_AT[tier + 1]
	var span: float = maxf(1.0, ceil_at - floor_at)
	var frac: float = 1.0 if tier == 4 else minf(1.0, (points - floor_at) / span)
	var was: float = 1.0 if tier == 4 else clampf((points - _gained - floor_at) / span, 0.0, 1.0)
	Side.word(_bar_box, Folk.TIER_NAME[tier], 46, Side.ink(true), true)
	var bar: Side.Level = Side.Level.on(_bar_box, was if animate else frac)
	var to_go: String = "As far as it goes" if tier == 4 else "%d to go" % int(ceil_at - points)
	Side.word(_bar_box, ("+%d%s" % [int(_gained), Kit.SEP] if animate and _gained > 0.0 else "") + to_go, 25, Side.ink(true), true, "read")
	if animate:
		Motion.count(bar, was, frac, bar.set_to, true)


## What you can say, once they have finished saying theirs (and not under the
## crest).
func _show_choices() -> void:
	_clear_choices()
	if _crest != null:
		return
	var tier: int = _tier()
	var can_chat: bool = not rap.get("chattedToday", false)
	var first: Control = null
	if _follow == null:
		first = _choice("So how have you been?", ("They will have something new to say" if can_chat else "Come back after sunrise"),
			"+1 rapport" if can_chat else "Had today", can_chat, not can_chat, _chat)
	if _follow != null:
		var f: Dictionary = _follow
		first = _choice(str(f["you"]), "", "", false, false, func() -> void:
			_follow = null
			_say(str(f["you"]), str(f["they"])))
	else:
		var asks: Array = Folk.asks(folk["id"])
		var here: Array = Js.list(asks[tier]) if tier < asks.size() else []
		for i: int in here.size():
			if _asked.has(i):
				continue
			var a: Dictionary = here[i]
			_choice(str(a["you"]), "", "", false, false, func() -> void:
				_asked[i] = true
				if a.get("then") != null:
					_follow = a["then"]
				_say(str(a["you"]), str(a["they"])))
		var want: Variant = rap.get("want")
		if want == null:
			_choice("Anything you're after?", "They will name one fish", "", false, false, _ask)
		elif not rap.get("wantReady", false):
			_choice("Still after that %s?" % want["name"], "Go and land one. Something already in the hold will not do.", "Waiting", false, true, Callable())
		else:
			_choice("I got your %s." % want["name"], "", "+%d rapport" % int(Folk.GIFT_POINTS), true, false, _deliver)
		_choice("I should get back to it.", "", "", false, false, close)
		if not can_chat and want != null and not rap.get("wantReady", false):
			_field.gap(10, _choices)
			Side.word(_field.pad(0, _choices), "Nothing is lost by waiting.", 22, Side.soft(false), false, "read")
	for i: int in _choices.get_child_count():
		Kit.stagger(_choices.get_child(i) as Control, i)
	_grab_first.call_deferred()


func _choice(label: String, hint: String, tag: String, warm: bool, spent: bool, run: Callable) -> Side.Row:
	return _choice_line(label, hint, tag, warm, spent, run)


## You say something and they answer: the answer typed under your words.
func _say(you: String, they: String) -> void:
	_said.text = "You: %s" % you
	_said.visible = true
	_clear_choices()
	_line.say(they)


func _them(they: String) -> void:
	_said.visible = false
	_clear_choices()
	_line.say(they)


func _act(op: String) -> Variant:
	if _busy:
		return null
	_busy = true
	_err.visible = false
	_clear_choices()
	var r: Variant = await session.act(op, [folk["id"]])
	_busy = false
	if not r is Dictionary or (r as Dictionary).has("error"):
		_err.text = str((r as Dictionary).get("error", "They did not hear you.")) if r is Dictionary else "They did not hear you."
		_err.visible = true
		_show_choices()
		return null
	session.persist()
	return r


func _chat() -> void:
	var r: Variant = await _act("talkToFolk")
	if r == null:
		return
	_gain(r)
	rap["chattedToday"] = true
	_them(str(r["line"]))


func _ask() -> void:
	var r: Variant = await _act("askForFavourite")
	if r == null:
		return
	rap["want"] = { "fishId": r["fishId"], "name": r["fishName"] }
	rap["wantReady"] = false
	changed.emit(rap)
	_them(str(r["line"]))


func _deliver() -> void:
	var r: Variant = await _act("deliverToFolk")
	if r == null:
		return
	Rumble.buzz([0, 40, 60, 90])
	rap["giftsGiven"] = Js.num(rap.get("giftsGiven")) + 1.0
	rap["want"] = null
	rap["wantReady"] = false
	_gain(r)
	_them(str(r["line"]))


## Points moved: the bar slides from where it was, and a tier crossed puts up
## the crest.
func _gain(r: Dictionary) -> void:
	_gained = float(r["points"]) - Js.num(rap.get("points"))
	rap["points"] = r["points"]
	rap["tier"] = r["tier"]
	_draw_bar(true)
	_role.text = Folk.role_for(folk, int(r["tier"]))
	changed.emit(rap)
	if r.get("tierUp") != null:
		_raise_crest(int(r["tier"]), str(r["tierUp"]))


## YOU ARE NOW: them, the tier and what they said, straight on the softened
## sea; the rest stands aside until it is let go.
func _raise_crest(tier: int, said: String) -> void:
	Rumble.buzz([0, 40, 60, 90])
	Sound.chest(tier >= 4)
	_field.visible = false
	_right.visible = false
	_crest = Control.new()
	add_child(_crest)
	var v: VBoxContainer = Page.page(_crest, true)
	_crest.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			_drop_crest())
	Side.shine(Title.angler(v, look, 400.0), "legendary" if tier >= 4 else "epic", false, tier >= 4, SideMenu.LAMP)
	Page.title(v, Folk.TIER_NAME[tier], 88)
	Page.say(v, "That is what you are to %s now." % folk["short"], 26)
	Page.gap(v, 8)
	Page.say(v, "“%s”" % said, 32)
	Page.gap(v, 24)
	Page.button(v, "Carry on", _drop_crest).grab_focus.call_deferred()
	for i: int in v.get_child_count():
		Kit.stagger(v.get_child(i) as Control, i)


func _drop_crest() -> void:
	if _crest == null:
		return
	_crest.queue_free()
	_crest = null
	_field.visible = true
	_right.visible = true
	if not _line.typing:
		_show_choices()


## Back drops the crest first, then leaves.
func _back() -> void:
	if _crest != null:
		_drop_crest()
	else:
		close()
