class_name TraderPanel
extends "res://game/talk_modal.gd"
## HAILING SOMEONE ON THE WATER (the rest of the sea, stage 4), in the talk's
## own shell: at the left what they say, whatever has to be read and what you
## can do; on the softened sea them in their boat, what they sell beside them,
## and the offer as large numbers. Words to read stand on the cream, not on the
## sea (Kong, 2026-12-28: small words there are hard to read).
##
## A peddler or a deep tinker sells a bundle of bait under the shop's price; a
## salter buys the whole hold; a blockade runner cuts a deck for a rod (the
## stake and the odds shown before anyone pays). A talker only talks: "Go on"
## walks their lines. One of the nine regulars opens the conversation
## ("Speak to"), and at full rapport the two who carry a rod no shop sells
## will part with it here. Six deals a day across the whole sea; it says how
## many are left.

## A deal went through (the sea greys their plate), and the purse or the
## hold moved (the HUD redraws).
signal dealt(key: String)
signal changed

var trader: Dictionary = {}
var already_dealt: bool = false
var deals_left: int = 6
var _folk: Dictionary = {}
var _rap: Dictionary = {}
var _note: Label
## What went wrong ("" for nothing).
var _wrong: String = ""
var _paid: Dictionary = {}
var _at: int = 0
var _done: bool = false
var _cut: Variant = null


func _ready() -> void:
	if trader.get("folkId") != null:
		_folk = Folk.by_id(str(trader["folkId"]))
	_build(str(trader["name"]), _what(), 0.2, 130.0)
	_note = _err
	_draw_all()
	if not _folk.is_empty():
		await _read_rap()
		if is_inside_tree() and not Motion.closing(self):
			_draw_all()


func _read_rap() -> void:
	var rows: Variant = await session.act("folkState", [])
	if rows is Array:
		for r: Dictionary in rows:
			if r["folkId"] == _folk["id"]:
				_rap = r


func _what() -> String:
	if trader.has("roleLabel"):
		return str(trader["roleLabel"])
	if not _folk.is_empty():
		return Folk.role_for(_folk, Folk.tier_for(Js.num(_rap.get("points"))))
	var kind: String = str(Rules.data()["traders"]["kindLabel"].get(trader["kind"], ""))
	return kind + Kit.SEP + str(trader["mood"]) if trader["deal"] == "talk" and str(trader.get("mood", "")) != "" else kind


func _words_now() -> String:
	if trader["deal"] == "talk":
		var lines: Array = trader.get("lines", [trader["line"]])
		return str(lines[_at % lines.size()])
	return str(trader["line"])


func _spent() -> bool:
	return already_dealt or _done


## The rod a runner stakes, or the one a regular keeps back.
func _rod(tier: Variant) -> Dictionary:
	for r: Dictionary in Rules.data()["rods"]:
		if tier != null and float(r["tier"]) == float(tier):
			return r
	return {}


func _owned(rod: Dictionary) -> bool:
	return not rod.is_empty() and Js.num(Js.obj(session.save.get("rodItems")).get(rod["id"])) > 0.0


## WHAT A FRIENDSHIP IS FOR: at full rapport, the rod no shop stocks. Nothing
## hints at it beforehand.
func _kept_rod() -> Dictionary:
	if _folk.is_empty() or _folk.get("rodTier") == null or int(_rap.get("tier", 0)) != 4:
		return {}
	return _rod(_folk["rodTier"])


func _wipe(v: Control) -> void:
	for c: Node in v.get_children():
		v.remove_child(c)
		c.queue_free()


## A plain thing to know, under their words.
func _tell(t: String) -> void:
	Side.word(_more, t, 24, Side.soft(false), false, "read", true)


func _draw_all() -> void:
	_wipe(_stage)
	_wipe(_more)
	_clear_choices()
	var deal: String = str(trader["deal"])
	var kept: Dictionary = _kept_rod()
	_role.text = _what()
	_line.text = _words_now()
	# Them, and what they have, side by side.
	var rod: Dictionary = _rod(trader.get("rodTier")) if deal == "wager" else kept
	var goods: Texture2D = null
	if deal == "bait":
		goods = Skipper.tex(Rules.bait(trader["baitType"]).get("imageUrl"))
	elif not rod.is_empty():
		goods = Skipper.tex("%s_thumb.png" % rod.get("slug", ""))
	var row: HBoxContainer = Page.row(_stage, 14)
	Page.afloat(row, BuyerPanel.look(trader), 330.0 if goods != null else 420.0)
	if goods != null:
		Side.shine(Side.picture(row, goods, 0.0, 230.0), "rare", false, false, SideMenu.LAMP)
	Page.gap(_stage, 14)
	if not rod.is_empty():
		Side.fit(Side.word(_stage, str(rod["name"]), 48, Side.ink(true), true), 700.0, 48, 32)
	if _paid.has("earned"):
		var box: VBoxContainer = VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.add_child(box)
		BuyerPanel.paid(box, float(_paid["earned"]))
	elif not already_dealt:
		_draw_offer(deal, rod)
	if not kept.is_empty():
		_draw_kept(kept)
	_note.text = _wrong
	_note.add_theme_color_override("font_color", Paper.RED)
	if _wrong == "" and _paid.has("qty"):
		_note.text = "%d %s aboard." % [int(_paid["qty"]), Rules.bait(_paid["baitType"]).get("name", "bait")]
		_note.add_theme_color_override("font_color", Paper.GREEN)
	_note.visible = _note.text != ""
	_draw_choices(deal, rod)


## The offer: the numbers on the sea, whatever has to be read under his words.
func _draw_offer(deal: String, rod: Dictionary) -> void:
	match deal:
		"wager":
			if _cut != null:
				_tell(("He turns the card, looks at it for a long moment, and hands the %s across. Equip it from the tackle shop." % _cut["rodName"]) if _cut["won"]
					else "He turns the card, shakes his head once, and pockets your stake. That is the deal you agreed to. Come back tomorrow.")
				return
			Side.numbers(_stage, [["%s ⟡" % Js.thousands(float(trader["stake"])), "the stake"], ["1 in %d" % int(Js.round(1.0 / float(trader["odds"]))), "your odds"]])
			if _owned(rod):
				_tell("You already carry the %s. He has nothing to cut you for." % rod.get("name", "rod"))
			else:
				_tell("One cut of the deck. Win and the rod is yours for the stake. Lose and he keeps the stake and you get nothing. Once a night, whoever you find out here.")
		"bait":
			Side.word(_stage, "%d %s" % [int(trader["qty"]), str(Rules.bait(trader["baitType"]).get("name", "bait"))], 48, Side.ink(true), true)
			Side.numbers(_stage, [["%s ⟡" % Js.thousands(float(trader["cost"])), "for the lot"],
				["%d%%" % int(Js.round((1.0 - float(trader["cost"]) / float(trader["shopCost"])) * 100.0)), "under the shop"]])
		"buy":
			BuyerPanel.offer_hold(_stage, session, float(trader["rate"]))
			_tell("Paid now. The Market ashore pays full price.")


func _draw_kept(rod: Dictionary) -> void:
	if _owned(rod):
		_tell("The %s is stowed. It is in your tackle now." % rod["name"])
		return
	Side.word(_stage, "%s ⟡" % Js.thousands(float(rod["cost"])), 54, Paper.NIGHT_GOLD, true)
	_field.gap(8, _more)
	_tell("%s will part with the %s. %s" % [_folk["short"], rod["name"], str(rod.get("description", ""))])


func _buy_kept() -> void:
	if _busy:
		return
	_busy = true
	var r: Variant = await session.act("buyFolkRod", [_folk["id"]])
	_busy = false
	_wrong = _refusal(r)
	if _wrong == "":
		session.persist()
		Rumble.buzz([0, 30, 60, 90])
		Sound.chest(true)
		changed.emit()
	_draw_all()


func _refusal(r: Variant) -> String:
	if r is Dictionary and not (r as Dictionary).has("error"):
		return ""
	return str((r as Dictionary)["error"]) if r is Dictionary else "The deal fell through. Try again."


func _draw_choices(deal: String, rod: Dictionary) -> void:
	var talk: bool = deal == "talk"
	var wager: bool = deal == "wager"
	if not _folk.is_empty():
		_choice_line("Speak to %s" % _folk["short"], "", "", true, false, _open_scene)
		var kept: Dictionary = _kept_rod()
		if not kept.is_empty() and not _owned(kept):
			_choice_line("Take the %s" % kept["name"], "", "%s ⟡" % Js.thousands(float(kept["cost"])), false, false, _buy_kept)
	elif not talk and not _spent() and _cut == null and not (wager and _owned(rod)):
		if wager:
			_choice_line("Cut the deck", "", "%s ⟡" % Js.thousands(float(trader["stake"])), true, false, _cut_deck)
		else:
			var none: bool = deals_left <= 0
			var left: String = "%d %s left today" % [deals_left, "deal" if deals_left == 1 else "deals"]
			if deal == "bait":
				_choice_line("Buy the lot", left, "%s ⟡" % Js.thousands(float(trader["cost"])), not none, none, _strike)
			else:
				_choice_line("Sell the hold", left, "", not none, none, _strike)
	if talk and (trader.get("lines", []) as Array).size() > 1:
		_choice_line("Go on", "", "", _folk.is_empty(), false, func() -> void:
			_at += 1
			_draw_all())
	_choice_line("Thank them" if talk else ("Sail on" if _spent() or _cut != null else "No thanks"), "", "", false, false, close)
	_grab_first.call_deferred()


func _strike() -> void:
	if _busy:
		return
	_busy = true
	Rumble.tap(14)
	var r: Variant = await session.act("strikeDeal", [trader["key"]])
	_busy = false
	_wrong = _refusal(r)
	if _wrong == "":
		session.persist()
		Rumble.buzz([0, 30, 40, 60])
		_done = true
		deals_left -= 1
		_paid = r
		dealt.emit(trader["key"])
		changed.emit()
	_draw_all()


func _cut_deck() -> void:
	if _busy:
		return
	_busy = true
	Rumble.tap(14)
	var r: Variant = await session.act("wagerForRunnerRod", [trader["key"]])
	_busy = false
	_wrong = _refusal(r)
	if _wrong == "":
		session.persist()
		_cut = { "won": r["won"], "rodName": r["rodName"] }
		if r["won"]:
			Rumble.buzz([0, 40, 60, 80, 40, 120])
			Sound.chest(true)
			dealt.emit(trader["key"])
		else:
			Rumble.tap(30)
		changed.emit()
	_draw_all()


func _open_scene() -> void:
	Rumble.tap(10)
	if _rap.is_empty():
		await _read_rap()
	var s: FolkScene = FolkScene.new()
	s.session = session
	s.folk = _folk
	s.rap = _rap
	s.look = BuyerPanel.look(trader)
	s.changed.connect(func(rap: Dictionary) -> void:
		_rap = rap
		changed.emit())
	# This one stands aside while the two of you talk.
	_field.visible = false
	_right.visible = false
	s.closed.connect(func() -> void:
		_field.visible = true
		_right.visible = true
		_draw_all())
	add_child(s)
