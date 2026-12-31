class_name SeaWarm
extends RefCounted
## THE SEA'S PICTURES, READ AHEAD (2026-12-31). Setting out took about three
## seconds on a black screen, half of it the islands and hulls coming off the
## disk one by one. They are asked for while the title is up instead, on
## another thread; the sea then finds them read (load() takes what a thread has
## read, or waits for the one it wants). Nothing here changes what is drawn.

static var _asked: Dictionary = {}


static func begin() -> void:
	if DisplayServer.get_name() == "headless" or not _asked.is_empty():
		return
	for url: String in pictures():
		_ask("res://art/%s" % url.trim_prefix("/"))
		# The normal map of land that takes the light (Lit.tex).
		_ask("res://art/%s.n.png" % url.trim_prefix("/").get_basename())


static func _ask(path: String) -> void:
	if not _asked.has(path) and ResourceLoader.exists(path):
		_asked[path] = ResourceLoader.load_threaded_request(path) == OK


## Every island's plate and what stands on it, south and north, the hulls at
## anchor with their captains, and the sky's clouds.
static func pictures() -> Array[String]:
	var out: Array[String] = []
	var w: Dictionary = Campaign.water()
	for land: Dictionary in Chart.ports() + Js.list(Rules.data()["isles"]) + Js.list(w["isles"]):
		out.append(str(Js.obj(land.get("plate")).get("art", "")))
		for b: Dictionary in Js.list(land.get("buildings")):
			out.append(str(b.get("art", "")))
	for e: Dictionary in Js.list(w["encounters"]):
		out.append(str(Js.nz(e.get("portrait"), "")))
	out.append_array(["sea-clouds.webp", "sea/kelp-deep.webp", "sea/kelp-canopy.webp"])
	return out.filter(func(u: String) -> bool: return u != "")
