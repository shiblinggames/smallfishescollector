class_name GoldenChoice
extends Control
## THE GOLDEN CHOICE (Godot port of components/GoldenChoice.tsx, fishing pass 2).
##
## A golden fish waits on hold until it is sold or mounted, and this asks. It
## cannot be dismissed (no Escape, no click outside, no close): on the web a
## dismissable choice stranded seventy percent of every golden ever caught.
## It comes up after a golden is landed and whenever the sea opens with one
## still waiting, oldest first; after an answer the next one in line follows.
## No price is shown, as on the web.
##
## No panel (Kong, 2026-12-28): the fish large on the softened sea, its name,
## what can be done with it, two buttons.

signal answered

const Page = preload("res://game/charter_cards.gd")

var session: Session
var golden: Dictionary = {}
var _error: Label
var _busy: bool = false


func _ready() -> void:
	var v: VBoxContainer = Page.page(self, true)
	var fish: String = str(golden.get("name", ""))
	var art: String = ResultCard.fish_art_path(fish)
	if ResourceLoader.exists(art):
		var pic: TextureRect = Side.picture(v, load(art), 330.0, 620.0)
		pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ResultCard.shine(pic, 5, true, false, true)
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = preload("res://game/golden.gdshader")
		pic.material = m
		Motion.arrive(pic, "l")
	Page.title(v, "A golden %s" % fish if fish != "" else "A golden fish")
	var mounted: bool = golden.get("alreadyMounted", false)
	Page.say(v, "You have one of these on the wall already. This one can only be sold." if mounted else "Sell it, or mount it in your Captain's Log. One of each species only.", 29)
	Page.say(v, "It waits here until you decide. Nothing is lost either way.", 24)
	_error = Page.say(v, "", 24, SideMenu.BAD)
	_error.visible = false
	Page.gap(v, 26)
	var row: HBoxContainer = Page.row(v, 26)
	var sell: Side.Tag = Page.button(row, "Sell it", func() -> void: _answer("sell"), not mounted)
	if mounted:
		sell.grab_focus.call_deferred()
	else:
		Page.button(row, "Mount it", func() -> void: _answer("mount")).grab_focus.call_deferred()


func _answer(how: String) -> void:
	if _busy or Motion.closing(self):
		return
	_busy = true
	var id: float = float(golden["id"])
	var r: Dictionary = await session.act("sellGoldenTrophy" if how == "sell" else "mountGoldenTrophy", [id])
	session.persist()
	_busy = false
	if r.has("error"):
		_error.text = r["error"]
		_error.visible = true
		return
	answered.emit()
	Motion.dismiss(self)


## Block other input while it is up: the choice has to be made.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fish_back") or event.is_action_pressed("fish_act"):
		get_viewport().set_input_as_handled()
