class_name HomePractice
extends RefCounted
## THE PRACTICE YARD, a page of the Homestead (core/practice.gd): every boss
## beaten so far, and one button to fight them again right off the island. In a
## Charter it is called like any raid, and whoever is near can join.

var room: HomesteadRoom


func fill(box: VBoxContainer, v: VBoxContainer) -> void:
	var all: Array = Practice.raids(room.session.store)
	if all.is_empty():
		room._says(box, "Beat a boss up north and you can fight them again here.")
		room._picture(v, Skipper.tex("bty_blades.png"), 0.3)
		room._title(v, "Nobody to practise on yet")
		return
	var pick: String = str(room._picked(all, all[-1]))
	room._head(box, "Bosses you've beaten")
	for id: String in all:
		var hard: bool = id.ends_with("_challenge")
		room._line(box, 84.0, id == pick, NodeSheet._portrait(Practice.boss(id)), str(Practice.boss(id).get("name", "")), "Challenge" if hard else str(Battle.raid_def(id).get("raidTitle", "")), "", func() -> void: room._choose(id))
	room._picture(v, NodeSheet._portrait(Practice.boss(pick)), 0.36)
	room._title(v, str(Practice.boss(pick).get("name", "")))
	room._words(v, "The real fight, as many times as you like. You can't lose anything, and it doesn't pay anything either.", 26)
	var crew: bool = HomeWorks.crewed(room.session.store)
	if crew:
		room._words(v, "Your friends can join in if they're near home.", 26)
	room._field.gap(8, v)
	var gate: Dictionary = NextStep.gate(room.session.store, room.session.uid)
	room._button(v, "Call the crew" if crew else "Fight", func() -> void:
		room.practise.emit(pick)
		room.close(), not gate.is_empty())
	if not gate.is_empty():
		room._words(v, "Seat your crew at the Gunwharf first.", 25)
