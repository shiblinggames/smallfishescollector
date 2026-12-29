class_name Words
extends RefCounted
## THE PORT'S PLAIN WORDS (Kong, 2026-12-29: "make sure across descriptions of
## things and menus that nothing sounds or looks too AI"). content/words.json
## holds what the web wrote on the left and what the game says instead on the
## right, a group for each part of rules.json ("rods", "gauntlet") and one for
## each content file of its own ("@voyages"). Laid over last, by the words
## themselves and not by place, so a list that grows does not shift them and a
## raid's Challenge copy is mended with the raid. Not used by the parity rig.

static var _book: Dictionary = {}


static func book() -> Dictionary:
	if _book.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://content/words.json"))
		_book = v if v is Dictionary else { "_about": "" }
	return _book


## Over rules.json's own tree, a group at a time.
static func lay(d: Dictionary) -> void:
	for part: String in book():
		if not part.begins_with("_") and not part.begins_with("@") and d.has(part):
			over(d[part], part)


## Over one tree (a content file passes "@its_name"); the tree comes back.
static func over(v: Variant, part: String) -> Variant:
	if not Rules.web_only and book().get(part) is Dictionary:
		_walk(v, book()[part])
	return v


static func _walk(v: Variant, to: Dictionary) -> void:
	if v is Dictionary:
		for k: Variant in v:
			if v[k] is String:
				v[k] = to.get(v[k], v[k])
			else:
				_walk(v[k], to)
	elif v is Array:
		for i: int in (v as Array).size():
			if v[i] is String:
				v[i] = to.get(v[i], v[i])
			else:
				_walk(v[i], to)
