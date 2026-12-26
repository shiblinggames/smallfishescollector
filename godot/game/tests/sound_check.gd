extends SceneTree
## The recorded sounds (Sound.TAKES): every one is there, is short enough for
## what it plays under, and its own call is the thing that plays it. A missing
## file falls back quietly in the game, so only this says so.
##   godot --headless --path godot/game -s tests/sound_check.gd

const CALLS: Dictionary = { "hit_crit": ["hit", [true]], "splash": ["ball_splash", []], "load": ["load_ball", []] }


func _initialize() -> void:
	var bad: int = 0
	var s: Sound = Sound.new()
	root.add_child(s)
	await process_frame
	for take: String in Sound.TAKES:
		if not Sound._takes.has(take):
			print("FAILED %s: no art/sfx/%s.ogg (run tools/setup.mjs, then open the project once)" % [take, take])
			bad += 1
			continue
		var st: AudioStream = Sound._takes[take]
		if st.get_length() < 0.2 or st.get_length() > 6.5:
			print("FAILED %s: %.1f seconds long" % [take, st.get_length()])
			bad += 1
		for p: AudioStreamPlayer in s._sfx:
			p.stop()
		var c: Array = CALLS.get(take, [take, []])
		(Sound as Script).callv(c[0], c[1])
		if s._sfx[0].stream != st:
			print("FAILED %s: Sound.%s() plays something else" % [take, c[0]])
			bad += 1
	print("sound ok: %d recorded" % Sound.TAKES.size() if bad == 0 else "sound FAILED: %d" % bad)
	s.queue_free()
	await create_timer(0.3).timeout
	quit(1 if bad else 0)
