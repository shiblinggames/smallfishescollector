class_name Skipper
extends Node2D
## THE CAPTAIN ON THE BOAT (Godot port of app/(app)/sea/seaCaptain.ts and
## skiffArt.ts, fishing pass 3).
##
## A stack of the web's sprites in a 210-wide box (the sheets are 900x800), each
## part placed by the web's percentages of the box for the pose: its LEFT edge
## at left%, its TOP edge at top%, its width at width% (the height follows the
## art), turned about its centre (the rod about its bottom-right corner). Bottom
## to top: the character in their color, the hat, the boat, the rod, the reel,
## the stern pet, the bow pet, the hook (in the water, so hidden, while waiting).
## The base sheet already has a plain hull and a red bandana painted in, so no
## hat or boat means no overlay. The whole stack is nudged up and left (the
## sheet keeps room for the rod and line there) and centred on the boat.
##
## The web's sea draws only the stern pet; the bow pet (the Baby Plesiosaurus,
## "It rides the bow") appeared only in the loadout preview. Here it rides the
## bow on the water too.

const W: float = 210.0
const H: float = 210.0 * 800.0 / 900.0

## The rod, reel and hook placements (seaCaptain.ts), top/left/width/rotate.
const ROD: Dictionary = { "rest": [37.0, -12.0, 107.5, 0.0], "wait": [37.5, -8.0, 107.5, 0.0], "cast": [-8.5, 3.5, 100.5, 0.0] }
const REEL: Dictionary = { "rest": [15.0, -10.3, 222.0, -18.0], "wait": [-5.2, -3.1, 222.0, -36.5], "cast": [38.9, -42.0, 219.5, 46.5] }
const HOOK: Dictionary = { "rest": [39.5, -10.5, 204.5, 0.0], "wait": [39.5, -10.5, 222.0, 0.0], "cast": [40.5, -73.0, 204.5, 66.5] }

var look: Dictionary = {}
var frame: String = "rest"
var box_scale: float = 1.0
## How far this pose was moved to keep the hull where the rest pose has it.
var pose_shift: Vector2 = Vector2.ZERO
static var _marks: Dictionary = {}
## ON THE WATER (seaCaptain.ts): a soft shadow under the hull, her whole
## picture thrown back by the water (mirrored about the waterline, foreshortened
## to 55%, faint, and shearing slowly so it reads as water and not as a second
## boat), and the sea coming up the bottom of the hull. Off for previews.
var water: bool = false
const LIE: float = 0.55
const MIRROR_ALPHA: float = 0.26
const MIRROR_SHEAR: float = 0.021
const MIRROR_RATE: float = 0.78
const SINK: float = 0.04
## How much of that depth the water rises at her bow and stern.
const ARC: float = 1.0
static var _bands: Dictionary = {}
static var _shadow_mat: ShaderMaterial
static var _mirror_mat: ShaderMaterial
## Where the sun throws a hull's shadow, on the sea's plane (world units), and
## how strong (Skipper.sun, from the Sea each frame).
static var _sun_off: Vector2 = Vector2(0, 8)
static var _sun_k: float = 1.0
var _shadow: Sprite2D
var _shadow_base: Vector2 = Vector2.ZERO
var _mirror: Node2D
var _mirror_base: float = 0.0
var _waterline: float = 30.0
## HOW SHE SITS IN THE SEA (Godot over the web baseline): bob and roll on the
## swell, a heel into turns, the bow lifting under way. Set by whoever sails
## her (sway()); pivoted on the waterline.
var _bob: float = 0.0
var _rock: float = 0.0
var _t: float = randf() * 100.0
var _wob: float = 0.0
var _phase: float = randf() * 6.28


## A LOOK (a character colour) as a picture: just the captain, head and
## shoulders, cut from their sheet, with no boat under them, so a look never
## reads as a boat (Kong, 2026-10-01). Every sheet puts the captain in the
## same place.
static var _looks: Dictionary = {}


static func look_art(color: Variant) -> Texture2D:
	var id: String = str(Js.nz(color, "default"))
	if _looks.has(id):
		return _looks[id]
	var sheet: Texture2D = tex("fishing_rest.png" if id == "default" else "fishing_%s_rest.png" % id)
	if sheet == null:
		return null
	var at: AtlasTexture = AtlasTexture.new()
	at.atlas = sheet
	at.region = Rect2(415, 385, 340, 240)
	_looks[id] = at
	return at


## THE CAPTAIN WITH NO BANDANA, for a hat that is not one ("bare" on the hat):
## the sheets have a red one painted in, and its tail hung out behind anything
## else. The piece round the head is laid over the sheet (tools/bare_heads.py
## makes them, port_art/bare). A few are held; the oldest goes first.
const BARE_AT: Dictionary = { "rest": Vector2i(496, 400), "wait": Vector2i(562, 368), "cast": Vector2i(556, 401) }
static var _bare: Dictionary = {}


static func body_tex(color: Variant, pose: String, hat: Variant) -> Texture2D:
	var stem: String = _sheet_stem(str(Js.nz(color, "default")))
	var sheet: Texture2D = tex(stem % pose)
	if sheet == null or _find("hats", hat).get("bare") != true:
		return sheet
	var id: String = "default" if stem == "fishing_%s.png" else str(color)
	var key: String = "bare_%s_%s" % [id, pose]
	if _bare.has(key):
		return _bare[key]
	var piece: Texture2D = tex("bare/%s_%s.webp" % [id, pose])
	var img: Image = sheet.get_image()
	var over: Image = piece.get_image() if piece != null else null
	if img == null or over == null:
		return sheet
	for i: Image in [img, over]:
		if i.is_compressed():
			i.decompress()
		i.clear_mipmaps()
		i.convert(Image.FORMAT_RGBA8)
	img.blit_rect(over, Rect2i(Vector2i.ZERO, over.get_size()), BARE_AT[pose])
	if sheet.has_mipmaps():
		img.generate_mipmaps()
	var t: ImageTexture = ImageTexture.create_from_image(img)
	# (The hull's measures are kept by a picture's path.)
	t.take_over_path("bare://" + key)
	if _bare.size() >= 12:
		_bare.erase(_bare.keys()[0])
	_bare[key] = t
	return t


## THE HATS BY KIND (hatKinds, a hat's "kind"; none is a bandana): each
## [key, its heading, its hats], for sale first by price, then by how rare the
## crates hold them, then the earned. One order wherever hats are listed; a new
## kind is a line in hatKinds.
static func hats_by_kind() -> Array:
	var out: Array = []
	var rarity: Dictionary = Js.obj((Rules.data()["crate"] as Dictionary).get("cosmeticRarity"))
	for k: Array in Rules.data()["hatKinds"]:
		var rows: Array = []
		var n: int = 0
		for h: Dictionary in Rules.data()["hats"]:
			n += 1
			if str(h.get("kind", "bandana")) != str(k[0]):
				continue
			var at: float = float(h["cost"])
			if h.get("earned") == true:
				at = 2.0e9
			elif h["crateOnly"]:
				at = 1.0e9 + 1.0e6 * ["common", "uncommon", "rare", "epic"].find(str(rarity.get("hat:%s" % h["id"], "common")))
			rows.append([at + n, h])
		rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		out.append([k[0], k[1], rows.map(func(r: Array) -> Dictionary: return r[1])])
	return out


## A thing's picture for a menu's shelf. The hats that are not bandanas are
## wide and painted edge to edge, so they stood twice a bandana's size there
## (Kong, 2026-12-30): they get room round them. Everything else is tex().
const SHELF_BOX: Vector2 = Vector2(490, 390)
static var _shelved: Dictionary = {}


static func shelf_tex(url: Variant) -> Texture2D:
	var t: Texture2D = tex(url)
	if t == null or not (Rules.data()["portHats"] as Array).any(func(h: Dictionary) -> bool: return h["restImageUrl"] == url):
		return t
	if not _shelved.has(url):
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = t
		at.region = Rect2(Vector2.ZERO, t.get_size())
		var room: Vector2 = SHELF_BOX - t.get_size()
		at.margin = Rect2(room / 2.0, room)
		_shelved[url] = at
	return _shelved[url]


static func tex(url: Variant) -> Texture2D:
	if url == null or String(url) == "":
		return null
	if String(url).begins_with("fish_thumbs/"):
		return _thumb_tex(String(url))
	var path: String = "res://art/%s" % String(url).trim_prefix("/")
	var t: Texture2D = _kept.get(path)
	if t == null:
		t = load(path) if ResourceLoader.exists(path) else null
	if t != null:
		# The latest last, so the one longest unasked for is the one let go.
		_kept.erase(path)
		_kept[path] = t
		if _kept.size() > KEEP:
			_kept.erase(_kept.keys()[0])
	return t


## THE LAST PICTURES SHOWN, HELD (2026-12-31): a page let its pictures go as it
## shut and read them off the disk again the next time, a tenth of a second of
## stopped water at the Den's door every visit.
const KEEP: int = 64
static var _kept: Dictionary = {}


## The fish thumbnails (tools/setup.mjs, 192 px), held once loaded: a shelf
## of every fish then costs nothing to open again. The painting itself when
## there is no thumbnail.
static var _thumbs: Dictionary = {}


static var _warming: Dictionary = {}


static func _thumb_tex(url: String) -> Texture2D:
	if _thumbs.has(url):
		return _thumbs[url]
	var path: String = "res://art/%s" % url
	var t: Texture2D
	if _warming.has(path):
		_warming.erase(path)
		t = ResourceLoader.load_threaded_get(path)
	else:
		t = load(path) if ResourceLoader.exists(path) else tex(url.replace("fish_thumbs/", "fish/"))
	_thumbs[url] = t
	return t


## Start loading every fish's thumbnail on worker threads (the Sea calls this
## on opening), so the first Log is not a wait.
static func warm_fish_thumbs(names: Array) -> void:
	for n: Variant in names:
		var path: String = "res://art/fish_thumbs/%s" % ResultCard.fish_art_path(str(n)).get_file()
		if _warming.has(path) or _thumbs.has(path.trim_prefix("res://art/")) or not ResourceLoader.exists(path):
			continue
		if ResourceLoader.load_threaded_request(path) == OK:
			_warming[path] = true


## A fish's picture, small (for shelves, tiles and notes).
static func fish_thumb(name: String) -> Texture2D:
	return tex("fish_thumbs/%s" % ResultCard.fish_art_path(name).get_file())


## What a profile wears, as the web reads it (lib/core/seaPage.ts).
static func look_of(p: Dictionary) -> Dictionary:
	var rod: Dictionary = Rules.effective_rod(Js.num(p.get("rod_tier")), p.get("completionist_effects"))
	var reels: Array = Rules.data()["reels"]
	var hooks: Array = Rules.data()["hooks"]
	return {
		"color": str(Js.nz(p.get("character_color"), "default")),
		"hat": p.get("equipped_hat"), "boat": p.get("equipped_boat"),
		"pet": p.get("equipped_pet"), "petBow": p.get("equipped_pet_bow"),
		"rodSlug": rod.get("slug"),
		"reel": (reels[clampi(int(Js.num(p.get("reel_tier"))), 0, reels.size() - 1)] as Dictionary).get("imageUrl"),
		"hook": (hooks[clampi(int(Js.num(p.get("hook_tier"))), 0, hooks.size() - 1)] as Dictionary).get("imageUrl"),
		"shipTier": p.get("ship_tier"), "shipSkin": p.get("equipped_ship_skin"),
	}


func set_look(l: Dictionary) -> void:
	look = l
	# Every pose now, so the first cast in a new hat does not catch.
	if l.get("empty") != true and _find("hats", l.get("hat")).get("bare") == true:
		for f: String in BARE_AT:
			body_tex(l.get("color", "default"), f, l.get("hat"))
	_build()


func set_frame(f: String) -> void:
	if f == frame:
		return
	thrown = f == "wait" and frame == "cast"
	line_tow = null
	line_off = null
	rod_pull = 0.0
	frame = f
	frame_at = line_clock
	# The line carries on from where its end was, so nothing jumps.
	line_from = line_end_prev if line_end_ok else null
	if f != "wait":
		line_target = null
		line_slack = 0.0
		line_snap_t = -1.0
	_build()


## THE LINE (game/fishing_line.gd): where it runs to in a fight (a global
## point, or null for the pose's own), how slack it hangs (0 taut, 1 limp),
## and when it snapped (seconds, or -1). Cleared when the pose changes.
var line_target: Variant = null
var line_slack: float = 0.0
## Where it goes into the water while she waits (global, set by the boat): the
## hull rides the swell and the spot does not. Null: the pose's own end.
var line_spot: Variant = null
var line_snap_t: float = -1.0
var frame_at: float = 0.0
## The line's own clock: game time (process deltas), so its motion keeps pace
## with the game and not the wall.
var line_clock: float = 0.0
## When the bobber last dipped (a nibble before the bite), or -1.
var line_dip_t: float = -1.0
## Where the line's end was last drawn (this node's space), and where it
## starts from in a new pose (eased from there to the pose's own end).
## The rope (game/fishing_line.gd), in world space, kept across poses.
var line_pts: PackedVector2Array = PackedVector2Array()
var line_prev: PackedVector2Array = PackedVector2Array()
var line_end_prev: Vector2 = Vector2.ZERO
var line_end_ok: bool = false
var line_from: Variant = null
## THE THROW (Kong, 2026-12-29: the cast "still feels a little bit off": the
## rod stood still through the whole flight, then snapped down after the hook
## was in). The rod swings back about her hand, whips forward as the pose turns
## to waiting, and settles; the line reads its tip from here too. thrown: this
## wait came out of a cast. line_belly: the line's middle, trailing behind.
var thrown: bool = false
var rod_swing: float = 0.0
var line_belly: Variant = null
## The hook on its way forward with the rod, off the tip, and where it was let go.
var line_tow: Variant = null
var line_off: Variant = null
var hook_tilt: float = 0.0
## Where the rod is held, in each sheet's pixels.
const GRIP: Dictionary = { "rest": Vector2(478, 636), "wait": Vector2(542, 610) }
## THE THROW IS DRAWN ON THE RESTING PICTURE (Kong, 2026-12-30: the fishing
## animation "still feels off"). The painted cast pose threw both arms in the
## air in one frame and could not hold the rod; now she keeps it in her hands
## and only the rod moves, back over her shoulder and forward.
static func drawn(f: String) -> String:
	return "rest" if f == "cast" else f


## How far she lifts the rod against a fish (radians; game/reel_fight.gd).
var rod_pull: float = 0.0
## Degrees: how far back it goes, and the same place from the waiting rod
## (which is held 19.6 lower), so nothing jumps as one becomes the other.
const SWING_BACK: float = 80.0
const REST_OVER_WAIT: float = 19.6
## What turns with the rod: [node, its place, its turn].
var _swingers: Array = []


## Seconds since a thrown hook was let go, or -1 when none is in the air.
func flight() -> float:
	var t: float = line_clock - frame_at
	return t if frame == "wait" and thrown and t < Motion.CAST_FLY_S else -1.0


func _swing_at() -> float:
	var t: float = line_clock - frame_at
	if frame == "cast":
		return deg_to_rad(SWING_BACK * smoothstep(0.0, Motion.CAST_BACK_S * 0.92, t))
	if frame == "wait" and thrown and t < 0.62:
		var top: float = SWING_BACK + REST_OVER_WAIT
		if t < 0.16:
			return deg_to_rad(lerpf(top, -13.0, smoothstep(0.0, 0.16, t)))
		return deg_to_rad(lerpf(-13.0, 0.0, smoothstep(0.16, 0.6, t)))
	return rod_pull if frame == "wait" else 0.0


func _swing_rod() -> void:
	var a: float = _swing_at()
	if a == rod_swing and a == 0.0:
		return
	rod_swing = a
	var grip: Vector2 = sheet_point(frame, GRIP[drawn(frame)])
	for s: Array in _swingers:
		if is_instance_valid(s[0]):
			(s[0] as Node2D).position = grip + ((s[1] as Vector2) - grip).rotated(a)
			(s[0] as Node2D).rotation = float(s[2]) + a


## The captain's sheet name in their colour, with a %s for the pose (an
## unknown colour is the default's).
static func _sheet_stem(color: String) -> String:
	if color != "default":
		for c: Dictionary in Rules.data()["characterColors"]:
			if c["id"] == color:
				return "fishing_" + color + "_%s.png"
	return "fishing_%s.png"


## A pose's shift by sheet and pose, as a fraction of the sheet, worked out
## once: a sheet nobody is showing is not held, so asking for it again read it
## off the disk (every frame, for Finn's line: 6 ms of each).
static var _shifts: Dictionary = {}


## How far a pose's sheet is moved to hold the hull still (as _build does).
func shift_for(f: String) -> Vector2:
	if drawn(f) == "rest":
		return Vector2.ZERO
	var w: float = W * box_scale
	var h: float = H * box_scale
	var stem: String = _sheet_stem(look.get("color", "default"))
	var key: String = stem % f
	if not _shifts.has(key):
		var a: Vector2 = _hull_mark(tex(stem % "rest"))
		var b: Vector2 = _hull_mark(tex(key))
		_shifts[key] = Vector2.ZERO if a == Vector2.INF or b == Vector2.INF else a - b
	return _shifts[key] * Vector2(w, h)


## A point on a pose's sheet (in its pixels), in this node's space, whatever
## pose is showing.
func sheet_point(f: String, p: Vector2) -> Vector2:
	var w: float = W * box_scale
	var h: float = H * box_scale
	var origin: Vector2 = Vector2(-w / 2.0 - 0.08 * w, -h / 2.0 - 0.26 * h) + shift_for(f)
	return origin + p * (w / 900.0)


static func _find(list_key: String, id: Variant) -> Dictionary:
	if id == null:
		return {}
	for d: Dictionary in Rules.data()[list_key]:
		if d["id"] == id:
			return d
	return {}


func _build() -> void:
	for c: Node in get_children():
		c.queue_free()
	var w: float = W * box_scale
	var h: float = H * box_scale
	var origin: Vector2 = Vector2(-w / 2.0 - 0.08 * w, -h / 2.0 - 0.26 * h)
	# HOLD THE HULL STILL BETWEEN POSES (Godot over the web baseline): the
	# wait and cast sheets draw the boat 60-odd px right of the rest sheet
	# (and wait 32 px higher), so the whole boat jumped when she cast. Each
	# pose is moved by its own measured hull shift, and the parts placed on it
	# move with it.
	pose_shift = shift_for(frame)
	var pic: String = drawn(frame)
	origin += pose_shift
	# The character, in their color (an unknown color is the default).
	_roles = {}
	_swingers = []
	# A boat with nobody in it (look.empty): her hull alone, no captain's sheet.
	if look.get("empty") != true:
		_roles["skin"] = _part(body_tex(look.get("color", "default"), pic, look.get("hat")), origin, [0.0, 0.0, 100.0, 0.0], w, h, false)
	var hat: Dictionary = _find("hats", look.get("hat"))
	if not hat.is_empty():
		_roles["hat"] = _part(tex(hat["restImageUrl"]), origin, _pos(hat["positions"][pic]), w, h, false)
	_hull_sprite = null
	var boat: Dictionary = _find("boats", look.get("boat"))
	if not boat.is_empty():
		var hull_url: String = boat["restImageUrl"]
		# Her far rail, which a captain hides (only Finn's is ever empty).
		if look.get("empty") == true:
			hull_url = "boat_%s_empty.png" % look["boat"]
		_hull_sprite = _part(tex(hull_url), origin, _pos(boat["positions"][pic]), w, h, false)
	if look.get("rodSlug") != null:
		_roles["rod"] = _part(tex("%s_%s.png" % [look["rodSlug"], pic]), origin, ROD[pic], w, h, true)
	if look.get("reel") != null:
		_roles["reel"] = _part(tex(look["reel"]), origin, REEL[pic], w, h, false)
	for key: String in ["pet", "petBow"]:
		var pet: Dictionary = _find("pets", look.get(key))
		if not pet.is_empty():
			var o: Dictionary = (Rules.data()["petOverlays"] as Dictionary)[pet["species"]][pic]
			_roles[key] = _part(tex(pet["restImageUrl"]), origin, _pos(o), w, h, false)
	# The hook hangs on the end of the live line now (game/fishing_line.gd),
	# so it moves with it; it is no longer placed here.
	_roles["boat"] = _hull_sprite if _hull_sprite != null else _roles.get("skin")
	for role: String in ["rod", "reel"]:
		if _roles.get(role) != null:
			_swingers.append([_roles[role], (_roles[role] as Node2D).position, (_roles[role] as Node2D).rotation])
	if water:
		_water_fx(origin, h, _hull_sprite)
	_swing_rod()
	# The line, drawn live from the rod's tip (cleared from the sheets).
	if look.get("rodSlug") != null:
		var fl: FishingLine = FishingLine.new()
		fl.skipper = self
		add_child(fl)


var _hull_sprite: Sprite2D
## The parts by what they are (skin, hat, rod, boat, pet, petBow), for anyone
## pointing at them (the Locker's callouts).
var _roles: Dictionary = {}


## Where a part is drawn, in this node's space: the middle of its picture
## (the rod: two thirds of the way out to its tip). Vector2.INF when absent.
func anchor(role: String) -> Vector2:
	var s: Variant = _roles.get(role)
	if s == null or not is_instance_valid(s):
		return Vector2.INF
	var sp: Sprite2D = s
	var r: Rect2 = sp.get_rect()
	var at: Vector2 = r.get_center()
	if role == "rod":
		at = r.position + r.size * Vector2(0.3, 0.3)
	elif role == "skin":
		at = r.get_center() + Vector2(r.size.x * 0.1, r.size.y * 0.16)
	elif role == "boat" and sp == _roles.get("skin"):
		at = r.get_center() + Vector2(0, r.size.y * 0.28)
	return sp.transform * at


func _water_fx(origin: Vector2, h: float, hull: Sprite2D) -> void:
	var parts: Array = get_children().filter(func(c: Node) -> bool: return c is Sprite2D and not c.is_queued_for_deletion())
	if hull == null and not parts.is_empty():
		hull = parts[0]
	if parts.is_empty():
		return
	# Where the water is: the lowest PAINTED row of the hull (the sheets keep a
	# margin under it, and mirroring about the box's edge threw the picture
	# loose of the boat), a little up it.
	var hh: float = hull.texture.get_height() * absf(hull.scale.y)
	var top_y: float = hull.position.y - hh / 2.0 if hull.centered else hull.position.y + hull.offset.y * absf(hull.scale.y)
	var keel_frac: float = _keel(hull)
	# The same depth under the water for every hull, as a share of the
	# captain's box (a boat overlay is a much shorter picture than the sheet).
	var waterline: float = top_y + hh * keel_frac - SINK * h
	# The shadow, under everything.
	if hull != null:
		if _shadow_mat == null:
			_shadow_mat = ShaderMaterial.new()
			_shadow_mat.shader = preload("res://game/fx/hull_shadow.gdshader")
		var sh: Sprite2D = _twin(hull)
		sh.material = _shadow_mat
		sh.position.y += 4.0
		_shadow = sh
		_shadow_base = sh.position
		add_child(sh)
		move_child(sh, 0)
	# The reflection: a twin of every part, in a box flipped about the
	# waterline. A child at y lands at P - LIE * y; it should land at
	# water + (water - y) * LIE, so P is water * (1 + LIE).
	var group: CanvasGroup = CanvasGroup.new()
	group.fit_margin = 12.0
	if _mirror_mat == null:
		_mirror_mat = ShaderMaterial.new()
		_mirror_mat.shader = preload("res://game/fx/hull_mirror.gdshader")
	group.material = _mirror_mat
	_mirror = group
	_waterline = waterline
	_mirror_base = waterline * (1.0 + LIE)
	_mirror.position = Vector2(0, _mirror_base)
	_mirror.scale = Vector2(1.0, -LIE)
	for c: Sprite2D in parts:
		var tw: Sprite2D = _twin(c)
		_mirror.add_child(tw)
		if c == _roles.get("rod") or c == _roles.get("reel"):
			_swingers.append([tw, tw.position, tw.rotation])
	add_child(_mirror)
	move_child(_mirror, 1 if hull != null else 0)
	# IN the water: every upright part that reaches below the waterline goes
	# under it (the base sheet paints a plain hull under the boat overlay, so
	# it goes too), and the water she pushes aside rings her at it.
	var keel: float = top_y + hh * keel_frac
	# The water follows the keel's own slope (Kong: "even the fishing boats sit
	# at a slight angle"): measured on the hull's picture, as a slope on the
	# boat (px per px), and carried into each part's own picture so the cut is
	# one line across all of them.
	var hr: Rect2 = hull.get_rect()
	var hcx: float = (hull.transform * hr.get_center()).x
	var hw: float = hr.size.x * absf(hull.scale.x)
	var slope: float = keel_tilt(hull.texture) * hh / maxf(1.0, hw) * (-1.0 if hull.flip_h else 1.0)
	# Where she is at the water, bow to stern, and how much higher the water
	# meets her at either end than amidships.
	var sp: Vector2 = span_at(hull.texture, (waterline - top_y) / hh - (keel - waterline) / hh * 0.35)
	if hull.flip_h:
		sp = Vector2(1.0 - sp.y, 1.0 - sp.x)
	var mid_x: float = hcx + ((sp.x + sp.y) * 0.5 - 0.5) * hw
	var half: float = maxf(1.0, (sp.y - sp.x) * 0.5 * hw)
	var arc: float = (keel - waterline) * ARC
	for c: Sprite2D in parts:
		if c.rotation != 0.0 or not c.centered:
			continue
		var ch: float = c.texture.get_height() * absf(c.scale.y)
		var cw: float = c.texture.get_width() * absf(c.scale.x)
		var ctop: float = c.position.y - ch / 2.0
		var pcx: float = (c.transform * c.get_rect().get_center()).x
		var wl: float = waterline + slope * (pcx - hcx)
		if ctop + ch <= wl - absf(slope) * cw / 2.0:
			continue
		c.material = afloat_mat("res://game/fx/waterline.gdshader", c, (wl - ctop) / ch, (keel - waterline) / ch, _phase)
		(c.material as ShaderMaterial).set_shader_parameter("tilt", slope * cw / ch * (-1.0 if c.flip_h else 1.0))
		var at: float = (mid_x - pcx) / cw * (-1.0 if c.flip_h else 1.0) + 0.5
		for o: Array in [["arc", arc / ch], ["mid", at], ["half_w", half / cw]]:
			(c.material as ShaderMaterial).set_shader_parameter(o[0], o[1])
	var collar: Sprite2D = collar_of(hull, (waterline - top_y) / hh, (keel - waterline) / hh, _phase)
	(collar.material as ShaderMaterial).set_shader_parameter("tilt", slope * hw / hh * (-1.0 if hull.flip_h else 1.0))
	(collar.material as ShaderMaterial).set_shader_parameter("arc", arc / hh)
	add_child(collar)
	move_child(collar, _mirror.get_index() + 1)


## A material for something afloat (fx/waterline.gdshader on the thing,
## fx/water_collar.gdshader on a twin behind it): cut and depth are fractions
## of the picture's height (the water, and the keel below it).
static func afloat_mat(shader: String, spr: Sprite2D, cut: float, depth: float, phase: float) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(shader)
	m.set_shader_parameter("cut", cut)
	m.set_shader_parameter("depth", maxf(depth, 0.01))
	m.set_shader_parameter("aspect", float(spr.texture.get_width()) * absf(spr.scale.x) / maxf(1.0, float(spr.texture.get_height()) * absf(spr.scale.y)))
	m.set_shader_parameter("phase", phase)
	m.set_shader_parameter("ref", float(spr.texture.get_height()) * absf(spr.scale.y) / H)
	return m


## The water pushed aside round something afloat: a twin of it, its region
## grown a quarter each way so the ring runs past the picture's edge.
static func collar_of(spr: Sprite2D, cut: float, depth: float, phase: float) -> Sprite2D:
	var c: Sprite2D = Sprite2D.new()
	c.texture = spr.texture
	c.scale = spr.scale
	c.position = spr.position
	c.rotation = spr.rotation
	var sz: Vector2 = spr.texture.get_size()
	c.region_enabled = true
	c.region_rect = Rect2(-sz * 0.25, sz * 1.5)
	var m: ShaderMaterial = afloat_mat("res://game/fx/water_collar.gdshader", spr, cut, depth, phase)
	m.set_shader_parameter("span", span_at(spr.texture, cut - depth * 0.35))
	c.material = m
	return c


static var _tilts: Dictionary = {}


## THE KEEL'S SLOPE in a picture (Kong: "the displacement should be angled
## with the bottom of the boat"): the lowest painted row down each column of
## the hull, fitted with a straight line across its middle, as the change in
## height-fraction per width-fraction. Columns whose bottom is well above the
## keel (a bowsprit, an overhanging stern, a rope) are left out. Measured once.
static func keel_tilt(t: Texture2D) -> float:
	var key: String = t.resource_path
	if _tilts.has(key):
		return _tilts[key]
	var out: float = 0.0
	var img: Image = t.get_image()
	if img != null:
		if img.is_compressed():
			img.decompress()
		var w: int = img.get_width()
		var h: int = img.get_height()
		var used: Rect2i = img.get_used_rect()
		var bottoms: Array = []
		for x: int in range(used.position.x, used.end.x, 2):
			for y: int in range(used.end.y - 1, used.position.y, -1):
				if img.get_pixel(x, y).a > 0.5:
					bottoms.append(Vector2(float(x) / w, float(y) / h))
					break
		# Only the hull's own bottom: within a fifth of the picture of the lowest.
		var low: float = 0.0
		for b: Vector2 in bottoms:
			low = maxf(low, b.y)
		var pts: Array = bottoms.filter(func(b: Vector2) -> bool: return b.y > low - 0.12)
		if pts.size() > 8:
			# Its middle (the rounded bow and stern ends bend away).
			var x0: float = (pts[0] as Vector2).x
			var x1: float = (pts[pts.size() - 1] as Vector2).x
			pts = pts.filter(func(b: Vector2) -> bool: return b.x > lerpf(x0, x1, 0.2) and b.x < lerpf(x0, x1, 0.8))
			var n: float = pts.size()
			var sx: float = 0.0
			var sy: float = 0.0
			var sxx: float = 0.0
			var sxy: float = 0.0
			for b: Vector2 in pts:
				sx += b.x
				sy += b.y
				sxx += b.x * b.x
				sxy += b.x * b.y
			var den: float = n * sxx - sx * sx
			if n > 4 and absf(den) > 0.000001:
				out = clampf((n * sxy - sx * sy) / den, -0.4, 0.4)
	_tilts[key] = out
	return out


static var _spans: Dictionary = {}


## Where a picture is painted along one row (left, right, as fractions of its
## width), measured once.
static func span_at(t: Texture2D, row: float) -> Vector2:
	var key: String = "%s@%.3f" % [t.resource_path, row]
	if _spans.has(key):
		return _spans[key]
	var out: Vector2 = Vector2(0.3, 0.7)
	var img: Image = t.get_image()
	if img != null:
		if img.is_compressed():
			img.decompress()
		var y: int = clampi(int(row * img.get_height()), 0, img.get_height() - 1)
		# The longest unbroken run: the fishing line on the same row is not
		# the hull.
		var lo: int = -1
		var hi: int = -1
		var run_lo: int = -1
		for x: int in img.get_width() + 1:
			var solid: bool = x < img.get_width() and img.get_pixel(x, y).a > 0.5
			if solid and run_lo < 0:
				run_lo = x
			elif not solid and run_lo >= 0:
				if x - 1 - run_lo > hi - lo:
					lo = run_lo
					hi = x - 1
				run_lo = -1
		if hi > lo:
			out = Vector2(float(lo) / img.get_width(), float(hi + 1) / img.get_width())
	_spans[key] = out
	return out


func _twin(c: Sprite2D) -> Sprite2D:
	var t: Sprite2D = Sprite2D.new()
	t.texture = c.texture
	t.centered = c.centered
	t.offset = c.offset
	t.position = c.position
	t.scale = c.scale
	t.rotation = c.rotation
	t.flip_h = c.flip_h
	t.visible = c.visible
	return t


## Where a captain sheet's hull is (the middle of its brown span, and its
## lowest row), as fractions of the sheet; measured once.
static func _hull_mark(t: Texture2D) -> Vector2:
	if t == null:
		return Vector2.INF
	var key: String = t.resource_path
	if _marks.has(key):
		return _marks[key]
	var img: Image = t.get_image()
	var out: Vector2 = Vector2.INF
	if img != null:
		if img.is_compressed():
			img.decompress()
		var small: Image = img.duplicate()
		small.resize(img.get_width() / 3, img.get_height() / 3, Image.INTERPOLATE_NEAREST)
		var lo: int = small.get_width()
		var hi: int = -1
		var bot: int = 0
		for y: int in range(int(small.get_height() * 0.7), small.get_height()):
			for x: int in small.get_width():
				var c: Color = small.get_pixel(x, y)
				if c.a > 0.78 and c.r > c.g and c.g >= c.b and c.r - c.b > 0.16:
					lo = mini(lo, x)
					hi = maxi(hi, x)
					bot = maxi(bot, y)
		if hi >= 0:
			out = Vector2((lo + hi) / 2.0 / small.get_width(), float(bot) / small.get_height())
	_marks[key] = out
	return out


## Where the keel is, as a fraction of the hull picture's height. The
## captain's own sheets paint the line and the hook below the hull while she
## waits, so on those it is the lowest row of the hull's brown, not of the
## paint.
func _keel(hull: Sprite2D) -> float:
	var k: float = _band(hull.texture).y
	if hull == _roles.get("skin"):
		var m: Vector2 = _hull_mark(hull.texture)
		if m != Vector2.INF:
			k = minf(k, m.y + 3.0 / hull.texture.get_height())
	return k


## WHERE A SHIP'S KEEL SITS in a picture, as a fraction of its height: the
## lowest painted row down each column across the middle 60% of the painted
## width, taken at the 75th percentile (that reproduces every base hull's
## hand-set seaKeel to within 0.003; a skin's padded plate has its own).
## Measured once.
static var _keels: Dictionary = {}


static func keel_frac(t: Texture2D) -> float:
	var key: String = t.resource_path
	if _keels.has(key):
		return _keels[key]
	var out: float = 0.75
	var img: Image = t.get_image()
	if img != null:
		if img.is_compressed():
			img.decompress()
		var r: Rect2i = img.get_used_rect()
		var lows: Array = []
		for x: int in range(r.position.x + int(r.size.x * 0.2), r.position.x + int(r.size.x * 0.8), 3):
			for y: int in range(r.end.y - 1, r.position.y, -1):
				if img.get_pixel(x, y).a > 0.5:
					lows.append(float(y) / img.get_height())
					break
		if not lows.is_empty():
			lows.sort()
			out = lows[int(lows.size() * 0.75)]
	_keels[key] = out
	return out


## How much of a picture's width is painted (a skin's plate is padded).
static func paint_width(t: Texture2D) -> float:
	var key: String = t.resource_path + "#w"
	if _keels.has(key):
		return _keels[key]
	var out: float = 1.0
	var img: Image = t.get_image()
	if img != null:
		if img.is_compressed():
			img.decompress()
		out = float(img.get_used_rect().size.x) / maxf(1.0, float(img.get_width()))
	_keels[key] = out
	return out


## The painted rows of a picture, as a fraction of its height (top, bottom),
## measured once.
static func _band(t: Texture2D) -> Vector2:
	var key: String = t.resource_path
	if _bands.has(key):
		return _bands[key]
	var out: Vector2 = Vector2(0.0, 1.0)
	var img: Image = t.get_image()
	if img != null:
		if img.is_compressed():
			img.decompress()
		var r: Rect2i = img.get_used_rect()
		if r.size.y > 0:
			out = Vector2(float(r.position.y) / img.get_height(), float(r.end.y) / img.get_height())
	_bands[key] = out
	return out


## The swell and her way, applied about the waterline. rough scales the swell
## (deeper water, a squall); heel and pitch are degrees (a turn, the bow lifting
## under way), eased in.
func sway(delta: float, rough: float, heel: float = 0.0, pitch: float = 0.0) -> void:
	_t += delta
	var bob: float = (sin(_t * 1.15 + _phase) * 2.6 + sin(_t * 0.67 + _phase * 1.7) * 1.8) * rough
	var roll: float = (sin(_t * 0.92 + _phase * 0.6) * 1.4 + sin(_t * 1.61 + _phase) * 0.6) * rough
	var k: float = 1.0 - exp(-delta * 3.0)
	_bob = lerpf(_bob, bob, k)
	_rock = lerpf(_rock, roll + heel + pitch, k)
	# (A throw rocks her a little, back and then forward.)
	var rot: float = deg_to_rad(_rock) + rod_swing * 0.06 * signf(scale.x)
	var pivot: Vector2 = Vector2(0, _waterline)
	rotation = rot
	position = Vector2(0, _bob) + pivot - pivot.rotated(rot)
	if _mirror != null and is_instance_valid(_mirror):
		# Water flips a lean, and keeps the picture mostly where it is.
		_mirror.rotation = -2.0 * rot
		_mirror.position.y = _mirror_base - _bob * 0.75


## THE SUN ON THE HULLS: every hull's shadow falls away from the sun, long
## when it is low, short at noon, faint by the moon (SeaClock.sky).
static func sun(off: Vector2, strength: float) -> void:
	_sun_off = off
	_sun_k = strength
	if _shadow_mat != null:
		_shadow_mat.set_shader_parameter("strength", 0.30 * strength)


func _process(delta: float) -> void:
	line_clock += delta
	_swing_rod()
	if _shadow != null and is_instance_valid(_shadow) and water:
		_shadow.position = _shadow_base + get_global_transform().basis_xform_inv(_sun_off)
	if _mirror == null or not is_instance_valid(_mirror):
		return
	_wob += delta
	_mirror.skew = sin(_wob * MIRROR_RATE + _phase) * MIRROR_SHEAR + sin(_wob * MIRROR_RATE * 1.63 + _phase * 2.1) * MIRROR_SHEAR * 0.45


static func _pos(o: Dictionary) -> Array:
	return [float(o["top"]), float(o["left"]), float(o["width"]), float(o["rotate"])]


## One layer: top%, left%, width% of the box, turned by rotate degrees.
func _part(t: Texture2D, origin: Vector2, p: Array, w: float, h: float, pivot_bottom_right: bool) -> Sprite2D:
	if t == null:
		return null
	var pw: float = w * float(p[2]) / 100.0
	var ph: float = pw * float(t.get_height()) / float(t.get_width())
	var top_left: Vector2 = origin + Vector2(w * float(p[1]) / 100.0, h * float(p[0]) / 100.0)
	var s: Sprite2D = Sprite2D.new()
	s.texture = t
	s.scale = Vector2(pw / float(t.get_width()), ph / float(t.get_height()))
	s.rotation_degrees = float(p[3])
	if pivot_bottom_right:
		s.centered = false
		s.offset = -Vector2(t.get_width(), t.get_height())
		s.position = top_left + Vector2(pw, ph)
	else:
		s.position = top_left + Vector2(pw, ph) / 2.0
	add_child(s)
	return s
