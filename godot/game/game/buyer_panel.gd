class_name BuyerPanel
extends "res://game/talk_modal.gd"
## HAILING A WATER'S BUYER (docking): the buyer in their boat on the softened
## sea with what they give for the whole hold as large numbers, and at the left
## their words and Sell the hold or No thanks (the talk's own shell). Selling
## goes through Selling.sell_to_resident; the numbers then give way to what it
## paid. Escape and B close it.

signal sold

var info: Dictionary = {}
var _offer: VBoxContainer


func _ready() -> void:
	_build(str(info["name"]), "Buyer", 0.2, 130.0)
	_line.text = str(info["line"])
	Side.word(_more, "The Market ashore pays full price, but the catch has to be aboard when you get there.", 24, Side.soft(false), false, "read", true)
	Page.afloat(_stage, look(info), 400.0)
	Page.gap(_stage, 14)
	_offer = VBoxContainer.new()
	_offer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_offer)
	var pays: float = offer_hold(_offer, session, float(info["rate"]))
	_choice_line("Sell the hold", "Paid now, right here", "%s ⟡" % Js.thousands(pays), true, false, _do_sell)
	_choice_line("No thanks", "", "", false, false, close)
	_grab_first.call_deferred()


## Someone at sea's look, in the Skipper's own keys.
static func look(who: Dictionary) -> Dictionary:
	var l: Dictionary = Js.obj(who.get("look"))
	return { "color": l.get("characterColor", l.get("color", "default")), "boat": l.get("boatId", l.get("boat")), "hat": l.get("hatId", l.get("hat")) }


## What the whole hold brings at a rate, in numbers; the sum of it back.
static func offer_hold(v: Control, s: Session, rate: float) -> float:
	var pays: float = Selling._hold_at_rate(s.store, s.store.hold_stacks(s.uid), rate)
	Side.word(v, "%s ⟡" % Js.thousands(pays), 72, Paper.NIGHT_GOLD, true)
	Page.gap(v, 6)
	Side.numbers(v, [[str(int(s.store.hold_count(s.uid))), "fish aboard"], ["%d%%" % int(Js.round(rate * 100.0)), "of market value"]], 46)
	return pays


## What a sale paid, in place of the offer.
static func paid(v: Control, earned: float) -> void:
	for c: Node in v.get_children():
		v.remove_child(c)
		c.queue_free()
	var l: Label = Side.word(v, "", 84, Paper.NIGHT_GOLD, true)
	Motion.count(l, 0.0, earned, func(x: float) -> void: l.text = "+%s ⟡" % Js.thousands(round(x)))
	Side.word(v, "The hold is empty", 28, Side.ink(true), true, "read")


func _do_sell() -> void:
	if _busy:
		return
	_busy = true
	var r: Dictionary = await session.act("sellToResident", [info["zoneId"]])
	_busy = false
	_err.visible = r.has("error")
	if r.has("error"):
		_err.text = r["error"]
		return
	session.persist()
	Rumble.buzz([0, 30, 40, 60])
	paid(_offer, float(r["earned"]))
	_clear_choices()
	_choice_line("Sail on", "", "", true, false, close)
	_grab_first.call_deferred()
	sold.emit()
