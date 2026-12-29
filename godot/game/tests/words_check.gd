extends SceneTree
## The plain words (content/words.json): every left side still finds its place,
## every right side is on the page, and none of them slips back into the voice
## Kong asked out (2026-12-29).

const OUT: Array[String] = ["—", "–", "forged from", "forged in", "whispers of", "the deep itself", "nothing back", "dares", "tapestry", "testament", "beckons", "a vessel", "truly", "unleash", "embrace"]

func _init() -> void:
	var bad: int = 0
	Rules.data()
	var t0: int = Time.get_ticks_usec()
	Words.lay(Rules.data())
	var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
	var files: Dictionary = { "@voyages": Voyages.data(), "@journey": Journey.data(), "@bounties": Bounties.data(), "@homestead": Homestead.data() }
	var n: int = 0
	for part: String in Words.book():
		if part.begins_with("_"):
			continue
		var tree: Variant = files[part] if files.has(part) else Rules.data().get(part)
		var seen: Dictionary = {}
		_all(tree, seen)
		var to: Dictionary = Words.book()[part]
		for old: String in to:
			n += 1
			if seen.has(old):
				bad += 1
				print("STILL THERE  %s: %s" % [part, old.left(80)])
			if not seen.has(to[old]):
				bad += 1
				print("NEVER SHOWN  %s: %s" % [part, str(to[old]).left(80)])
			for w: String in OUT:
				if str(to[old]).to_lower().contains(w):
					bad += 1
					print("VOICE  %s: '%s' in %s" % [part, w, str(to[old]).left(80)])
	print("words check: %d lines, %.1f ms a pass, %s" % [n, ms, "ok" if bad == 0 else "%d FAILED" % bad])
	quit(1 if bad else 0)


func _all(v: Variant, seen: Dictionary) -> void:
	if v is String:
		seen[v] = true
	elif v is Dictionary:
		for k: Variant in v:
			_all(v[k], seen)
	elif v is Array:
		for x: Variant in v:
			_all(x, seen)
