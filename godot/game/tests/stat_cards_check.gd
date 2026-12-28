extends SceneTree
## THE FIGHT'S STAT CARDS, OPENED (Godot port): every enemy in every raid, an
## elite of every affix, a pack ship of every part and combo, a captain with
## everything on them. Each says who it is and what it does, and everything on
## it has a picture that is really there.
##
##   godot --headless --path godot/game -s tests/stat_cards_check.gd

const Seat = preload("res://core/battle_seat.gd")

var bad: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: %s" % what)


func _init() -> void:
	await process_frame
	for k: String in Dossier.PIC:
		check(Dossier.pic(k) != null, "\"%s\" has a picture" % k)
	for k: String in EnemyCard.STATUS:
		check(Dossier.PIC.has(k), "the status %s has a picture" % k)
	for k: String in Js.obj(Js.obj(Rules.data()["raidAffixes"])["affixes"]):
		check(Dossier.PIC.has(k), "the affix %s has a picture" % k)
	for k: String in EnemyCard.ROLE_DESC:
		check(Dossier.PIC.has(k), "the part %s has a picture" % k)

	# Every enemy as the raids send them, one card at a time.
	var seen: int = 0
	for rid: String in Js.obj(Rules.data()["raids"]):
		var raid: Dictionary = Rules.data()["raids"][rid]
		for eid: String in Js.obj(raid.get("enemies")):
			var d: Dictionary = Js.obj(raid["enemies"][eid])
			for k: String in ["special", "ultimate"]:
				if not Js.obj(d.get(k)).is_empty() and k == "special":
					check(EnemyCard._special_pic(d[k]) != "special", "%s's %s has its own picture" % [d.get("name"), d[k].get("name")])
			if Js.list(d.get("phases")).is_empty() and Js.obj(d.get("special")).is_empty():
				continue
			seen += 1
			var c: EnemyCard = await _enemy({ "name": d.get("name", ""), "max": 100.0, "min": 3.0, "maxDmg": 8.0, "speed": 4.0, "crit": 0.1, "boss": true,
				"special": Js.obj(d.get("special")), "ultimate": Js.obj(d.get("ultimate")), "phases": Js.list(d.get("phases")), "pattern": Js.list(d.get("pattern")) })
			check(_says(c, str(d.get("name", ""))), "%s is named" % d.get("name"))
			if not Js.obj(d.get("special")).is_empty():
				check(_says(c, str(d["special"].get("name", ""))), "%s's special is there" % d.get("name"))
			check(not Js.list(d.get("phases")).size() > 0 or _says(c, "Phase %d" % (Js.list(d["phases"]).size() + 1)), "%s's phases are there" % d.get("name"))
			c.free()
	check(seen > 10, "there were enemies to open (%d)" % seen)

	# A plain ship: no field, its name on the water. Then everything at once.
	var plain: EnemyCard = await _enemy({ "name": "Reef Raider", "max": 20.0, "min": 2.0, "maxDmg": 5.0 })
	check(not plain._field.visible and _says(plain, "Reef Raider"), "a plain ship stands alone")
	plain.free()
	for cb: Dictionary in Js.list(_find(Rules.data(), "combos")):
		check(Dossier.PIC.has(str(cb["id"])), "the combo %s has a picture" % cb["id"])
		var cc: EnemyCard = await _enemy({ "name": "Reef Raider", "max": 20.0, "role": cb["role"], "combo": { "id": cb["id"], "half": "role", "withName": "Reef Brute" } })
		check(_says(cc, str(cb["name"])) and _says(cc, "Reef Brute"), "%s names its other half" % cb["name"])
		cc.free()
	var st: Dictionary = {}
	for k: String in EnemyCard.STATUS:
		st[k] = { "mag": 0.2, "turns": 2.0 }
	var on_all: Dictionary = { "statuses": st, "burn": { "turns": 2.0, "dmg": 5.0 }, "freeze": 1.0 }
	var full: Dictionary = { "name": "Reef Raider", "max": 20.0, "elite": true, "affix": Rules.data()["raidAffixes"]["affixes"]["vampiric"], "dr": 0.3, "fog": 0.4, "fogName": "Sea Smoke", "critDrift": 0.4,
		"parry": 0.3, "parryPct": 0.5, "bite": 0.3, "decoy": 3.0, "aegis": { "name": "The Last Wall" }, "snare": { "turns": 2.0 }, "ward": 1.0, "shield": 9.0 }
	full.merge(on_all)
	var fc: EnemyCard = await _enemy(full)
	for w: String in ["Vampiric", "Sea Smoke", "Shark's Bite", "Signal Flares", "The Last Wall", "Ablaze", "Frozen", "Snared", "Marked", "+9 shield"]:
		check(_says(fc, w), "all at once says %s" % w)
	_pictured(fc)
	fc.free()

	# A captain with everything.
	var s: Dictionary = { "name": "Anna", "face": { "characterColor": "blue", "hat": null }, "tier": 4.0, "hp": 40.0, "max": 77.0, "shield": 5.0, "shipMin": 4.0, "power": 20.0, "speed": 6.0, "nav": 6.0, "fortune": 10.0,
		"items": Js.list(Rules.data()["raidItems"]).slice(0, 5).map(func(i: Dictionary) -> String: return i["id"]), "mega": Armory.augment("railgun"), "used": [1.0],
		"crew": [{ "id": 1.0, "name": "Bloo", "filename": "", "cls": "", "ms": { "desc": "Heals." } }, { "id": 2.0, "name": "Finch", "filename": "", "cls": "", "ms": { "desc": "Fires twice." } }],
		"classes": Seat._class_cards({ "1": "master_gunner", "2": "surgeon_ii_a" }), "tidesTaken": [{ "title": "A Drifting Wreck", "label": "Strip the hold", "description": "Hits harder." }],
		"brace": { "pct": 0.3 }, "afflict": { "kind": "squall", "passes": 1.0 }, "repossessed": Rules.data()["raidItems"][0]["id"], "ward": { "turns": 1.0 } }
	s.merge(on_all)
	var c2: CaptainCard = CaptainCard.new()
	c2.s = s
	root.add_child(c2)
	await _wait()
	for w: String in ["Anna", "Your ", "Order given", "Fires twice.", "Railgun", "Master Gunner", "Strip the hold", "Repossessed", "Braced", "1 shot", "evasion"]:
		check(_says(c2, w), "the captain's card says %s" % w)
	# Everything on a shelf can be picked, and says what it does.
	for id: Variant in s["items"]:
		var it: Dictionary = Armory.item(str(id))
		for n: Node in c2.find_children("", "Button", true, false):
			if _says(n, str(it["name"])):
				(n as Button).pressed.emit()
				break
		await _wait()
		check(_says(c2, str(it["description"])), "%s says what it does" % it["name"])
	var shut: Array = [false]
	c2.closed.connect(func() -> void: shut[0] = true)
	c2.close()
	for f: int in 120:
		if not is_instance_valid(c2):
			break
		await process_frame
	check(shut[0] and not is_instance_valid(c2), "it shuts")
	print("stat cards ok" if bad == 0 else "stat cards: %d wrong" % bad)
	quit(0 if bad == 0 else 1)


func _enemy(e: Dictionary) -> EnemyCard:
	var c: EnemyCard = EnemyCard.new()
	c.e = e
	c.hp = 10.0
	c.portrait = Skipper.tex("wardrum.png")
	root.add_child(c)
	await _wait()
	return c


## No picture on it is an empty one.
func _pictured(c: Control) -> void:
	for n: Node in c.find_children("", "TextureRect", true, false):
		check((n as TextureRect).texture != null, "a picture on the card is there")


func _wait() -> void:
	for f: int in 3:
		await process_frame


func _says(c: Node, words: String) -> bool:
	return c.find_children("", "Label", true, false).any(func(l: Node) -> bool: return (l as Label).text.contains(words))


func _find(o: Variant, key: String) -> Variant:
	if o is Dictionary:
		if (o as Dictionary).has(key):
			return o[key]
		for k: Variant in o:
			var r: Variant = _find(o[k], key)
			if r != null:
				return r
	return null
