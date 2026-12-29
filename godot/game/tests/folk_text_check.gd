extends SceneTree
## THE REGULARS', TRADERS' AND TAVERN'S WORDS AS THE PORT SAYS THEM (Kong,
## 2026-12-29): port_rules folkText is laid over the six Kong did not write,
## the three friends' words stay as they were, and nothing holds a word the
## house does not use.

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: ", what)


func _initialize() -> void:
	var web: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/rules.json"))
	var regs: Dictionary = Rules.data()["regulars"]
	var edits: Dictionary = Rules.data()["folkText"]
	check(edits.size() == 6, "six are rewritten (%d)" % edits.size())
	for id: String in ["pell", "brill", "yoon"]:
		check(not edits.has(id), "%s keeps Kong's words" % id)
		check(Folk.by_id(id)["lines"].size() == 5, "%s still talks" % id)
	for id: String in edits:
		var f: Dictionary = Folk.by_id(id)
		check(f["greeting"] == edits[id]["greeting"], "%s greets as the port has it" % id)
		check(f["lines"][0] == edits[id]["lines"][0], "%s says the new lines" % id)
		check(regs["asks"][id] == edits[id]["asks"], "%s is asked the new things" % id)
		check(f["afterMax"].size() == 12 and f["tierUp"].size() == 4, "%s has all of it" % id)
		for v: Dictionary in f["favourites"]:
			check(int(v["id"]) > 0 and str(v["name"]) != "" and v["brought"].size() == 3, "%s still wants a fish" % id)
		for m: Dictionary in regs["moorings"]:
			if m["folkId"] == id:
				check(m["line"] == edits[id]["mooringLine"], "%s calls the new line from the boat" % id)
	check(Js.list(web["traders"]["hints"]) != Rules.data()["traders"]["hints"], "the traders' tips are the port's")
	check(Rules.data()["traders"].has("cell"), "and the rest of the traders' rules stand")
	var no: RegEx = RegEx.create_from_string("(?i)—|\\b(man|men|human|humans|people|kid|kids|gem|gems)\\b")
	for part: Variant in [edits, Rules.data()["traders"], Tavern.data()["lines"]]:
		var hit: RegExMatch = no.search(JSON.stringify(part))
		check(hit == null, "no word the house does not use (%s)" % (hit.get_string() if hit != null else ""))
	print("  folk text check: %s" % ("ok" if bad == 0 else "%d failed" % bad))
	quit(0 if bad == 0 else 1)
