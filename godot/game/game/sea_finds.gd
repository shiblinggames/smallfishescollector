class_name SeaFinds
extends RefCounted
## WHAT IS OUT ON THE FISHING SIDE TO FIND (Godot port of IsleRock, the dig
## hint and the bottles in app/(app)/sea/SeaMap.tsx, the rest of the sea,
## stage 3), drawn in the World node, and the panel that says what you found.


## Where an isle's chest or note stands, from its middle: plate.stand, in
## shares of its size (a ring of land has water in the middle), or just below it.
static func stand(isle: Dictionary) -> Vector2:
	var at: Array = Js.list(Js.obj(isle.get("plate")).get("stand"))
	return (Vector2(float(at[0]), float(at[1])) if at.size() == 2 else Vector2(0, 0.08)) * float(isle["r"])


## AN ISLE: its land plate, what stands on it (a chest, or a post with a note;
## an open chest once you have landed, dimmed), and its name with a tick once
## you have been ashore, shown only when you are near or have been.
class IsleNode:
	extends Node2D
	var isle: Dictionary = {}
	var found: bool = false
	var near: bool = false
	var lift: Color = Color.WHITE
	var _prop: Sprite2D
	var _label: Node2D
	var _name: Label
	var _band: Label

	func _ready() -> void:
		position = Vector2(float(isle["x"]), float(isle["y"]))
		var r: float = float(isle["r"])
		var pl: Variant = isle.get("plate")
		if pl != null:
			var plate: Sprite2D = Sprite2D.new()
			plate.texture = Lit.tex(String((pl as Dictionary)["art"]))
			if plate.texture != null:
				var w: float = r * 2.0 * float(pl.get("width", 1.0))
				var sc: float = w / float(plate.texture.get_width())
				plate.scale = Vector2(sc, sc / Chart.GROUND)
				plate.position = Vector2(0, (0.5 - float(pl.get("water", 0.42))) * plate.texture.get_height() * sc / Chart.GROUND)
				plate.z_index = -2
				add_child(plate)
				Shore.trace(plate)
		_prop = Sprite2D.new()
		_prop.centered = true
		add_child(_prop)
		_label = Node2D.new()
		_label.scale = Vector2(1.0, 1.0 / Chart.GROUND)
		# (On a big island the name stands over the chest, not off the far shore.)
		_label.position = Vector2(0, -r * 1.05) if r < 300.0 else SeaFinds.stand(isle) - Vector2(0, 150.0 + r * 0.08)
		_label.z_index = 6
		add_child(_label)
		var v: VBoxContainer = VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		_label.add_child(v)
		_name = Kit.lift(Kit.text(v, isle["name"], "heading", Kit.INK))
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_band = Kit.lift(Kit.text(v, String(isle["band"]).replace("_", " ").capitalize(), "small", Color(1.0, 0.81, 0.54, 0.86)))
		_band.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.resized.connect(func() -> void: v.position = Vector2(-v.size.x / 2.0, -v.size.y))
		refresh()

	func refresh() -> void:
		var r: float = float(isle["r"])
		var note: bool = isle["kind"] == "note"
		var art: String = "sea/isle-note.png" if note else ("sea/isle-chest-open.png" if found else ("sea/isle-chest-deep.png" if isle["band"] in ["deep", "abyss", "ancient_deep"] else "sea/isle-chest.png"))
		_prop.texture = Skipper.tex(art)
		if _prop.texture != null:
			# (A chest is a chest, however big the island.)
			var w: float = clampf(r, 140.0, 190.0) * (0.24 if note else 0.30)
			var sc: float = w / float(_prop.texture.get_width())
			_prop.scale = Vector2(sc, sc / Chart.GROUND)
			_prop.offset = Vector2(0, -_prop.texture.get_height() / 2.0)
			_prop.position = SeaFinds.stand(isle)
		_prop.modulate = Color(0.78, 0.8, 0.76) if found else Color.WHITE
		_name.text = ("✓  " if found else "") + String(isle["name"])
		_name.add_theme_color_override("font_color", Color(0.89, 0.91, 0.88, 0.82) if found else Kit.INK)
		_band.add_theme_color_override("font_color", Color(0.66, 0.78, 0.69, 0.7) if found else Color(1.0, 0.81, 0.54, 0.86))
		_label.visible = near or found

	func _process(_delta: float) -> void:
		_label.modulate = lift


## A BOTTLE bobbing on the water, drifting round where it came to rest.
class BottleNode:
	extends Node2D
	var bottle: Dictionary = {}
	var _spr: Sprite2D

	func _ready() -> void:
		_spr = Sprite2D.new()
		_spr.texture = Skipper.tex("sea/sea-bottle.png")
		if _spr.texture != null:
			var sc: float = 46.0 / float(_spr.texture.get_width())
			_spr.scale = Vector2(sc, sc / Chart.GROUND)
		add_child(_spr)
		if _spr.texture != null:
			# Afloat: the bottom third under the water, the water heaped round it.
			var ph: float = float(int(bottle["seed"]) % 100)
			_collar = Skipper.collar_of(_spr, 0.66, 0.14, ph)
			add_child(_collar)
			move_child(_collar, 0)
			_spr.material = Skipper.afloat_mat("res://game/fx/waterline.gdshader", _spr, 0.66, 0.14, ph)
			_mirror = SeaFinds.reflect(self, _spr, _spr.texture.get_height() * _spr.scale.y * 0.16)
		_place()

	var _mirror: Node2D
	var _collar: Sprite2D

	func _place() -> void:
		var at: Dictionary = Explore.bottle_pos(bottle, Clock.now_ms() / 1000.0)
		position = Vector2(float(at["x"]), float(at["y"]))

	func _process(_delta: float) -> void:
		_place()
		_spr.rotation = sin(Clock.now_ms() / 700.0 + float(int(bottle["seed"]) % 100)) * 0.18
		if _mirror != null:
			(_mirror.get_child(0) as Sprite2D).rotation = -_spr.rotation
		if _collar != null:
			_collar.rotation = _spr.rotation


## A DIG's tell: the water looks odd over a buried site (bubbles that come
## faster as you close in), whether or not you hold its bearing. The bubbles
## are drawn by the sea's reactive water (see Sea._finds); this only holds
## the site's place and its bubble clock, and paints nothing.
class DigHint:
	extends Node2D
	var site: Dictionary = {}
	var strength: float = 0.0
	var bubble_t: float = 0.0

	func _ready() -> void:
		position = Vector2(float(site["x"]), float(site["y"]))


## Esc / B on a bare panel (the find panel, the crew vote): runs on_back, the
## same as the panel's own way out, before the pause menu can take the press.
class Back:
	extends Node
	var on_back: Callable

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("fish_back"):
			get_viewport().set_input_as_handled()
			on_back.call()


## Hangs a Back on `panel` that runs `on_back`.
static func back_closes(panel: Node, on_back: Callable) -> void:
	var b: Back = Back.new()
	b.on_back = on_back
	panel.add_child(b)


## A REFLECTION for something floating (Godot over the web baseline): the
## boats' own (a twin in a CanvasGroup, flipped about the waterline at 55%,
## rippled and faded by fx/hull_mirror.gdshader). waterline is how far below
## the sprite's centre the water meets it.
static func reflect(owner: Node2D, spr: Sprite2D, waterline: float) -> Node2D:
	var g: CanvasGroup = CanvasGroup.new()
	g.fit_margin = 10.0
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = preload("res://game/fx/hull_mirror.gdshader")
	g.material = m
	g.position = Vector2(0, waterline * 1.55)
	g.scale = Vector2(1.0, -0.55)
	g.show_behind_parent = true
	var t: Sprite2D = Sprite2D.new()
	t.texture = spr.texture
	t.scale = spr.scale
	t.position = spr.position
	g.add_child(t)
	owner.add_child(g)
	owner.move_child(g, 0)
	return g


## WHAT YOU FOUND, for a landing, a dig, or a bottle: its picture large on the
## softened sea, its name, and the words (no panel; Kong, 2026-12-28). about: a
## few words on where it came from. lines: words, or [words, "note" / "small"
## for a quieter one]. haul: [[amount, "doubloons"], ...].
static func panel(parent: Node, art: String, about: String, title: String, lines: Array, haul: Array) -> Control:
	var page: GDScript = load("res://game/charter_cards.gd")
	var root: Control = Control.new()
	parent.add_child(root)
	var v: VBoxContainer = page.page(root, true)
	var done: Callable = Motion.dismiss.bind(root)
	root.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			done.call())
	var tex: Texture2D = Skipper.tex(art) if art != "" else null
	if tex != null:
		var pic: TextureRect = Side.picture(v, tex, 330.0, 560.0)
		pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		Side.shine(pic, "rare", false, false, SideMenu.LAMP)
		Motion.arrive(pic, "m")
	page.title(v, title, 64)
	if about != "":
		page.say(v, about, 25, Color(Side.ink(true), 0.85))
	if not haul.is_empty():
		var row: HBoxContainer = page.row(v, 40)
		for h: Array in haul:
			var l: Label = Side.word(row, "", 60, Paper.NIGHT_GOLD, true)
			var how: String = {"gems": "+%s ◆", "timber": "+%s timber"}.get(h[1], "+%s ⟡")
			Motion.count(l, 0.0, float(h[0]), func(x: float) -> void: l.text = how % Js.thousands(round(x)))
	page.gap(v, 6)
	for l: Variant in lines:
		var line: Array = l if l is Array else [l, "body"]
		page.say(v, str(line[0]), 23 if line[1] in ["note", "small"] else 28)
	page.gap(v, 22)
	page.button(v, "Back to the water", done).grab_focus.call_deferred()
	back_closes(root, done)
	return root


## SOMETHING TO FIND (core/finds.gd; Kong, 2026-12-27): a letter boat, a raft,
## a wreck, lanterns, a door. It rides the water where the clock put it, comes
## and goes slowly, and pays nothing. Lanterns bring a few more with them and
## keep their light through the night.
class FindNode:
	extends Node2D
	## By art: how wide on the water, where the waterline crosses the picture,
	## how far below it the bottom is (both shares of its height), and its roll.
	const LOOK: Dictionary = {
		"boat": [105.0, 0.80, 0.2, 0.045], "raft": [105.0, 0.86, 0.13, 0.022], "lantern": [24.0, 0.92, 0.08, 0.07],
		"wreck": [270.0, 0.80, 0.13, 0.014], "door": [56.0, 0.93, 0.06, 0.03], "piano": [88.0, 0.86, 0.14, 0.035], "table": [140.0, 0.88, 0.11, 0.018],
	}
	## How far they sit back into the sea's colour (Kong: subtle, not distracting).
	const QUIET: float = 0.24
	var e: Dictionary = {}
	var lift: Color = Color.WHITE
	var _floats: Array = []

	func _ready() -> void:
		position = e["at"]
		modulate.a = 0.0
		var tex: Texture2D = Skipper.tex(Finds.def(e["id"])["art"])
		if tex == null:
			return
		_float(tex, Vector2.ZERO, 1.0, float(int(e["seed"]) % 100))
		if e["id"] == "lantern":
			var rng: RandomNumberGenerator = RandomNumberGenerator.new()
			rng.seed = int(e["seed"])
			for i: int in 5:
				_float(tex, Vector2.from_angle(i * TAU / 5.0 + rng.randf_range(-0.3, 0.3)) * rng.randf_range(90.0, 240.0), rng.randf_range(0.62, 0.9), rng.randf() * 90.0)

	func _float(tex: Texture2D, at: Vector2, size: float, ph: float) -> void:
		var look: Array = LOOK[e["id"]]
		var h: Node2D = Node2D.new()
		h.position = at
		add_child(h)
		var glow: Sprite2D = null
		if e["id"] == "lantern":
			glow = Sprite2D.new()
			glow.texture = Glow.radial(128, Color(1.0, 0.72, 0.34))
			var add: CanvasItemMaterial = CanvasItemMaterial.new()
			add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			glow.material = add
			glow.scale = Vector2.ONE * 0.9 * size
			h.add_child(glow)
		var spr: Sprite2D = Sprite2D.new()
		spr.texture = tex
		var sc: float = float(look[0]) * size / float(tex.get_width())
		spr.scale = Vector2(sc, sc / Chart.GROUND)
		# Its waterline is where it stands on the sea.
		spr.position = Vector2(0, (0.5 - float(look[1])) * tex.get_height() * spr.scale.y)
		h.add_child(spr)
		var collar: Sprite2D = Skipper.collar_of(spr, look[1], look[2], ph)
		h.add_child(collar)
		h.move_child(collar, 0)
		spr.material = Skipper.afloat_mat("res://game/fx/waterline.gdshader", spr, look[1], look[2], ph)
		(spr.material as ShaderMaterial).set_shader_parameter("quiet", QUIET * (0.4 if e["id"] == "lantern" else 1.0))
		if e["id"] == "wreck":
			# So tall a picture wavers in slower, wider ripples.
			(spr.material as ShaderMaterial).set_shader_parameter("ref", 0.9)
		_floats.append({ "h": h, "spr": spr, "glow": glow, "ph": ph, "roll": look[3], "home": at })

	func _process(_delta: float) -> void:
		var now: float = Clock.now_ms()
		var age: float = (now - float(e["t0"])) / 1000.0
		modulate.a = smoothstep(0.0, 6.0, age) * (1.0 - smoothstep(float(e["dur"]) - 6.0, float(e["dur"]), age))
		var t: float = fposmod(now / 1000.0, 100000.0)
		for f: Dictionary in _floats:
			var ph: float = f["ph"]
			var h: Node2D = f["h"]
			h.rotation = (sin(t * 0.9 + ph) * 0.7 + sin(t * 0.53 + ph * 2.0) * 0.3) * float(f["roll"])
			h.position = (f["home"] as Vector2) + Vector2(sin(t * 0.11 + ph) * 10.0, sin(t * 0.7 + ph) * 3.0)
			if f["glow"] != null:
				var flick: float = 0.9 + 0.07 * sin(t * 5.1 + ph) + 0.03 * sin(t * 11.7 + ph * 3.0)
				(f["spr"] as Sprite2D).modulate = Color(lift.r * flick, lift.g * flick, lift.b * flick)
				(f["glow"] as Sprite2D).modulate = Color(lift.r, lift.g, lift.b, 0.24 * flick)


## A found thing's panel: its picture and what it says.
static func story(parent: Node, id: String, part: int, first: bool) -> Control:
	var d: Dictionary = Finds.def(id)
	var p: Dictionary = d["parts"][part]
	var lines: Array = [[str(p["body"]), "body"]]
	if (d["parts"] as Array).size() > 1:
		lines.append(["%s  ·  %d of %d%s" % [d["name"], part + 1, (d["parts"] as Array).size(), "  ·  kept in your Log" if first else ""], "small"])
	return panel(parent, d["art"], d["eyebrow"], p["title"], lines, [])
