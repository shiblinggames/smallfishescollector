class_name SaveFile
extends RefCounted
## THE CAPTAIN'S SAVE FILE, a port of web/lib/data/local/saveFile.ts (Godot
## port, stage 0).
##
## One captain's game as one JSON document, in the SAME format as the web's
## local save (format "seasthebooty-local-save", version 13), so a save moves
## between the TypeScript build and this one and the two can be compared
## directly. The save is kept as the plain dictionary the JSON is: the rules
## are ported to read and write it in the same shape the TS does.
##
## The fish species are game content (content/fish_species.json), re-attached
## on load and never written, so a content update reaches an old save.
##
## Only v13 opens: the web is a beta and nothing carries to Steam (Kong,
## 2026-09-30), so the older formats' upgrades were not ported. A later format
## adds its upgrade here, as the TS does in MIGRATIONS.

const FORMAT: String = "seasthebooty-local-save"
const VERSION: int = 13


## { save, carried, saved_at } on success, { error } otherwise.
static func deserialize(text: String, species: Array) -> Dictionary:
	var parsed: Variant = JsJson.parse(text)
	if typeof(parsed) != TYPE_DICTIONARY or (parsed as Dictionary).get("format") != FORMAT:
		return { "error": "not a Seas the Booty save" }
	var file: Dictionary = parsed
	var version: int = int(file.get("version", 0))
	if version > VERSION:
		return { "error": "this save is from a newer version of the game (v%d)" % version }
	if version < VERSION:
		return { "error": "no upgrade from save v%d" % version }
	var save: Dictionary = file["save"]
	save["species"] = species
	return { "save": save, "carried": file.get("carried", {}), "saved_at": str(file.get("savedAt", "")) }


## What a web captain brought that this game only keeps for them never changes
## while they play, so its text is written out once and used again.
static var _kept: Dictionary = { "of": null, "text": "" }


## Written by the engine, not JsJson (2026-12-31): a long-played captain is a
## megabyte, and JsJson took 60 ms over it, four frames after every catch. The
## engine takes a quarter of that. Its whole numbers read "25.0" where the web
## writes 25, the same number to both.
static func serialize(save: Dictionary, carried: Dictionary = {}, saved_at: String = "") -> String:
	var state: Dictionary = save.duplicate(false)
	state.erase("species")
	if saved_at == "":
		saved_at = Time.get_datetime_string_from_system(true) + "Z"
	if not is_same(_kept["of"], carried):
		_kept = { "of": carried, "text": JSON.stringify(carried, "", false, true) }
	return '{"format":%s,"version":%d,"savedAt":%s,"save":%s,"carried":%s}' % [JSON.stringify(FORMAT), VERSION, JSON.stringify(saved_at), JSON.stringify(state, "", false, true), _kept["text"]]


static var _rescued: Dictionary = {}


## A SAVE CAUGHT BETWEEN TWO NAMES (2026-12-31). Windows takes the old file away
## before the new one gets its name, so a game that dies in that instant leaves
## only <id>.json.tmp, whole, and the captain was gone from the title. Looked
## for once a run, before anything is listed: a lone .tmp that reads is given
## its name back. One standing beside its save is a write that never finished,
## and goes (or it would bring a retired captain back).
static func rescue(dir: String) -> void:
	if _rescued.has(dir):
		return
	_rescued[dir] = true
	for f: String in DirAccess.get_files_at(dir):
		if not f.ends_with(".json.tmp"):
			continue
		var from: String = ProjectSettings.globalize_path("%s/%s" % [dir, f])
		var to: String = from.trim_suffix(".tmp")
		if FileAccess.file_exists(to):
			DirAccess.remove_absolute(from)
		elif JSON.new().parse(FileAccess.get_file_as_string(from)) == OK:
			DirAccess.rename_absolute(from, to)


## Write atomically: the whole text to a temp file, then renamed over the save,
## so a crash mid-write leaves the old save whole. A write that fails part way
## (a full disk, a locked file) is thrown away and never renamed over the save.
static func write_file(file_path: String, text: String) -> Error:
	var tmp: String = file_path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	var stored: bool = f.store_string(text)
	f.flush()
	var err: Error = f.get_error()
	f.close()
	if not stored or err != OK:
		DirAccess.remove_absolute(tmp)
		return err if err != OK else ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(tmp, file_path)
