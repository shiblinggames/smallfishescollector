class_name CaptainFace
extends Sprite2D
## WHO LEADS THE RAID PARTY, over their ship as she sails (Kong, 2026-12-29:
## "like how portraits of the enemy show up above their ships"): the picture of
## the crewmate in the first seat, in the skin they wear, set and swaying as an
## enemy's is (CampaignWater.Ship). Nobody seated, nobody over her. Put away in
## a fight, where the plates carry the faces.

## As big as an enemy's: this much across by its painted size both ways.
const SIZE: float = 320.0 * 0.46

var who: String = ""
## How tall the ship under it stands.
var tall: float = 280.0
var away: bool = false
var _t: float = randf() * 6.0
static var _painted: Dictionary = {}


## The first seat's picture (its file), or "" with nobody in it.
static func of(s: Session) -> String:
	for c: Dictionary in Crew.live(s.store):
		if c.get("raid_slot") != null and float(c["raid_slot"]) == 0.0:
			return str(Crew._member(c, s.profile())["filename"])
	return ""


func _ready() -> void:
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	show_who(who)
	_process(0.0)


func show_who(file: String) -> void:
	who = file
	texture = Skipper.tex("card_thumbs/%s.png" % file.get_file().get_basename()) if file != "" else null
	if texture == null:
		return
	# The card's picture keeps clear room round the crewmate: sized and stood
	# by what is painted.
	var key: String = texture.resource_path
	if not _painted.has(key):
		var img: Image = texture.get_image()
		if img.is_compressed():
			img.decompress()
		_painted[key] = Rect2(img.get_used_rect())
	var r: Rect2 = _painted[key]
	var s: float = SIZE / sqrt(maxf(1.0, r.get_area()))
	scale = Vector2(s, s / Chart.GROUND)
	centered = false
	offset = -Vector2(r.get_center().x, r.end.y)


func _process(delta: float) -> void:
	_t += delta
	position.y = (-tall * 0.97 + sin(_t * TAU / 6.8) * 6.0) / Chart.GROUND
	modulate.a = move_toward(modulate.a, 0.0 if away else 1.0, delta * 4.0)
	visible = modulate.a > 0.0
