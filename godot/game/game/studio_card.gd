class_name StudioCard
extends CanvasLayer
## "SHIBLING GAMES", BEFORE THE SEA (Kong's own clip, 2026-12-29:
## port_art/studio/studio-mark.ogv, made from his StudioMark.mp4). It stands over
## the title, which is already up and running underneath. It is in by 1.8s, held
## to 2.8s, and any key, button or click sends it away at once. That press goes
## no further, so it cannot also choose something on the title.
##
## It leaves in two beats that do not overlap: the mark goes, and only then does
## the ground open onto the title. The ground is the clip's own navy, and the
## window opens on it too (project.godot boot_splash), so no seam or flash shows.

const NAVY: Color = Color("061020")
const CLIP: String = "res://art/studio/studio-mark.ogv"
## Its sound, mixed to the clip: a wooden piece set down and a note for each
## snap, and a warm chord as the last lands (1.1s).
const TUNE: String = "res://art/studio/studio-mark.ogg"
const SHOWN: float = 2.8
const WIDE: float = 720.0
## The clip's shape (1408 x 608: Godot smears a clip whose sides are not a multiple
## of 16, or whose frames build on one another, so every frame here is whole).
const SHAPE: float = 1408.0 / 608.0

## The clip's ground drawn clear: a converted video can be a shade off its navy.
const CLEAR: String = "shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(c.rgb, smoothstep(0.14, 0.5, max(c.r, max(c.g, c.b))) * COLOR.a);
}"

var _ground: ColorRect
var _mark: VideoStreamPlayer
var _tune: AudioStreamPlayer
var _leaving: bool = false


func _ready() -> void:
	layer = 120
	_ground = ColorRect.new()
	_ground.color = NAVY
	_ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ground.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_ground)
	_mark = VideoStreamPlayer.new()
	_mark.stream = load(CLIP) if ResourceLoader.exists(CLIP) else null
	_mark.expand = true
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = CLEAR
	_mark.material = m
	add_child(_mark)
	_tune = AudioStreamPlayer.new()
	_tune.stream = load(TUNE) if ResourceLoader.exists(TUNE) else null
	_tune.bus = "SFX"
	_tune.volume_db = -4.0
	add_child(_tune)
	var put: Callable = func() -> void:
		var w: float = minf(WIDE, _ground.size.x * 0.7)
		_mark.size = Vector2(w, w / SHAPE)
		_mark.position = (_ground.size - _mark.size) / 2.0
	_ground.resized.connect(put)
	put.call()
	if _mark.stream == null:
		queue_free()
		return
	# The title is built in these first moments; the clip waits for it.
	for f: int in 3:
		await get_tree().process_frame
	if _leaving:
		return
	_mark.play()
	if _tune.stream != null:
		_tune.play()
	await get_tree().create_timer(SHOWN).timeout
	leave()


func _input(e: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if e.is_pressed() and not e.is_echo() and (e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton):
		leave()


func leave() -> void:
	if _leaving:
		return
	_leaving = true
	_mark.paused = true
	# (Its own tween: the ground must not wait on the sound.)
	create_tween().tween_property(_tune, "volume_db", -50.0, 0.8).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	var t: Tween = create_tween()
	t.set_parallel()
	t.tween_property(_mark, "modulate:a", 0.0, 0.42).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	t.tween_property(_mark, "position:y", _mark.position.y - 20.0, 0.42).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	t.chain().tween_property(_ground, "modulate:a", 0.0, 0.4).set_trans(Tween.TRANS_SINE)
	t.chain().tween_callback(queue_free)
