extends SceneTree
## Whoever leads the raid party stands over the expedition ship as she sails:
## the first seat's picture and no other's, changed with the seat, gone with
## it, put away in a fight; an enemy's ship has none of ours.
var bad: int = 0

func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  FAILED: ", what)

func _initialize() -> void:
	await process_frame
	for sd: Dictionary in Rules.data()["ships"]:
		var r: HullRig = HullRig.new()
		r.tex = Skipper.tex(str(sd["seaImageUrl"]).trim_prefix("/"))
		root.add_child(r)
		check(r._face_over == null, "nobody seated, nobody over her")
		r.captain_is("Angelfish.png")
		var f: CaptainFace = r._face_over
		check(f != null and f.texture != null and f.texture.resource_path.contains("Angelfish"), "%s: the captain's picture" % sd["seaImageUrl"])
		var tall: float = HullViews.size(r._ship).y
		check(f.position.y * Chart.GROUND < -tall * 0.9, "over her masts")
		r.captain_is("Angelfish_archangel.png")
		check(r._face_over == f and f.texture.resource_path.contains("archangel"), "a new captain, or a new skin, shows")
		r.captain_away(true)
		for k: int in 90:
			f._process(0.02)
		check(not f.visible, "put away in a fight")
		r.captain_away(false)
		f._process(0.5)
		check(f.visible, "back after it")
		r.captain_is("")
		check(f.texture == null, "gone with the seat")
		r.queue_free()
	# Every crewmate who can be hired has a picture to stand there.
	for c: Dictionary in Rules.data()["crewCards"] if Rules.data().has("crewCards") else []:
		check(Skipper.tex("card_thumbs/%s.png" % str(c["filename"]).get_basename()) != null, "%s has a picture" % c["filename"])
	print("captain over the ship: ", "ok" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad > 0 else 0)
