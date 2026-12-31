class_name TripsMenu
extends SideMenu
## THE CREW'S TRIPS FROM ANYWHERE AT SEA (the Boathouse at level 2): the
## Homestead's Trips page by itself (game/home_trips.gd).

var _trips: HomeTrips = HomeTrips.new()


func _init() -> void:
	heading = "Your crew's trips"
	night = false
	wide = 690.0
	out_word = "Close"


func _purses() -> Array:
	return [["doubloons", Js.num(session.profile().get("doubloons")), "%s ⟡"]]


func _fill(box: VBoxContainer, v: VBoxContainer) -> void:
	_trips.room = self
	_trips.fill(box, v)
