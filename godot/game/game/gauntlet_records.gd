class_name GauntletRecords
## THE RECORDS of a descent, this captain's own (kept by GauntletPay.record in
## game/gauntlet_pay.gd), a tab of the dive's entry screen
## (game/gauntlet_entry.gd): Solo and Co-op with the deepest of each, the last
## dive, and what every descent has come to; the one picked is told back large
## on the sea: its depth, its pot, who was there, the powers it carried and how
## the guns went.

const Rewards = preload("res://game/rewards.gd")


static func clock(ms: float) -> String:
	if ms <= 0.0 or ms > 1e15:
		return "-"
	var s: int = int(round(ms / 1000.0))
	if s >= 3600:
		return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]
	return "%d:%02d" % [s / 60, s % 60]


static func fill(m: SideMenu, box: VBoxContainer, v: VBoxContainer, variant: String, p: Dictionary) -> void:
	var b: String = "dons_gauntlet_" if variant == "don" else "gauntlet_"
	var at: String = m._picked(["solo", "coop", "last"], "last" if not Js.obj(p.get(b + "last_run")).is_empty() else "solo")
	var last: Dictionary = Js.obj(p.get(b + "last_run"))
	for o: Array in [["last", "Last dive"], ["solo", "Deepest solo"], ["coop", "Deepest co-op"]]:
		var key: String = o[0]
		var deep: int = int(Js.num(last.get("depth"))) if key == "last" else int(Js.num(p.get(b + key + "_deepest")))
		var sub: String = "Nothing yet"
		if key == "last":
			if not last.is_empty():
				sub = "Banked" if last.get("banked", false) == true else "Sunk"
		elif Js.num(p.get(b + key + "_runs_completed")) + Js.num(p.get(b + key + "_runs_sunk")) > 0.0:
			sub = "%d banked, %d sunk" % [int(Js.num(p.get(b + key + "_runs_completed"))), int(Js.num(p.get(b + key + "_runs_sunk")))]
		var r: Side.Row = m._line(box, 92.0, at == key, null, o[1], sub, "", func() -> void: m._choose(key))
		if deep > 0:
			var hb: Node = r.get_child(r.get_child_count() - 1)
			Side.word(hb, str(deep), 54, r.ink()).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m._head(box, "Every descent")
	Side.numbers(m._field.pad(0, box), [[Js.thousands(Js.num(p.get("gauntlet_fathoms_earned"))), "Fathoms earned", "", null, Side.FATHOMS], [Js.thousands(Js.num(p.get("gauntlet_max_hit"))), "biggest single hit"]], 46)
	# Told back.
	var snap: Dictionary = last if at == "last" else Js.obj(p.get(b + at + "_deepest_run"))
	if snap.is_empty():
		m._picture(v, Skipper.tex("donsgauntlet.png" if variant == "don" else "davyjones.png"), 0.36)
		m._title(v, "No dive yet")
		m._words(v, "%s is waiting." % ("The Don" if variant == "don" else "Davy"))
		return
	_told(m, v, snap, "" if at == "last" else clock(Js.num(p.get(b + at + "_best_depth_ms"))), int(Js.num(p.get(b + at + "_deepest_died"))) if at != "last" else 0)


static func _told(m: SideMenu, v: VBoxContainer, snap: Dictionary, best: String, died: int) -> void:
	var banked: bool = snap.get("banked", false) == true
	Side.word(v, "Depth %d" % int(Js.num(snap.get("depth"))), 104, Side.ink(true), true)
	Side.word(v, ("Banked %s ⟡" if banked else "Sunk with %s ⟡") % Js.thousands(Js.num(snap.get("pot"))), 38, Paper.NIGHT_GOLD if banked else SideMenu.BAD, true)
	var crew: Array = Js.list(snap.get("crew"))
	m._words(v, "%s, in %s, on %s." % ["With " + BattleLook.join_names(crew) if not crew.is_empty() else "Alone", clock(Js.num(snap.get("ms"))), str(snap.get("at", "")).left(10)])
	m._field.gap(14, v)
	# What it carried, as pictures on their kind's colour: the powers in blue
	# with their tier, the synergies in gold, the curses in red.
	var boons: Dictionary = Js.obj(snap.get("boons"))
	var carried: Array = boons.keys().map(func(id: String) -> Array:
		var d: Dictionary = Gauntlet.boon_def(id)
		return [GauntletCodex._art(d), Gauntlet.tier_label(int(boons[id])), str(d.get("name", id))])
	var syns: Array = []
	var curses: Array = []
	for id: Variant in Js.list(snap.get("taken")) + Js.list(snap.get("takenCv")):
		var d: Dictionary = Gauntlet.confluence_def(str(id))
		if d.is_empty():
			d = Gauntlet.convergence_def(str(id))
		syns.append([GauntletCodex._art(d), "", str(d.get("name", id))])
	for id: String in Js.obj(snap.get("curses")):
		var c: Dictionary = Gauntlet.curse_def(id)
		curses.append([GauntletCodex._art(c), "", str(c.get("name", id)) + ", a curse"])
	var all: Array = []
	for kind: Array in [[carried, Rewards.POWER], [syns, Rewards.SYNERGY], [curses, Rewards.CURSE]]:
		for o: Array in kind[0]:
			all.append(o + [kind[1]])
	var px: float = 76.0 if all.size() <= 14 else 58.0
	var per: int = 7 if px > 70.0 else 9
	for i: int in range(0, all.size(), per):
		var h: HBoxContainer = m._row(v, 8)
		for o: Array in all.slice(i, i + per):
			var t: TextureRect = Side.picture(h, o[0], px, px)
			Rewards.backed(t, o[3])
			t.mouse_filter = Control.MOUSE_FILTER_PASS
			t.tooltip_text = o[2]
			if o[1] != "":
				var l: Label = Side.word(t, o[1], 22, Side.ink(true), true)
				l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
				l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
				l.grow_vertical = Control.GROW_DIRECTION_BEGIN
	if all.is_empty():
		m._words(v, "No powers taken.", 22)
	var marks: int = Js.list(snap.get("marks")).size()
	if marks > 0:
		m._words(v, "%d Mark%s of the Don" % [marks, "" if marks == 1 else "s"], 22)
	m._field.gap(14, v)
	var st: Dictionary = Js.obj(snap.get("stats"))
	var shots: float = Js.num(st.get("shots"))
	if shots > 0.0:
		Side.numbers(v, [[Js.thousands(Js.num(st.get("highestHit"))), "biggest hit"], [Js.thousands(Js.num(st.get("dmgDealt"))), "dealt"], [Js.thousands(Js.num(st.get("dmgTaken"))), "taken"]], 46)
		m._words(v, "%d shots, %d%% of them critical." % [int(shots), int(round(Js.num(st.get("crits")) / maxf(1.0, shots) * 100.0))], 22)
	var more: Array[String] = []
	if best not in ["", "-"]:
		more.append("Best time to this depth %s." % best)
	if died > 0:
		more.append("Deepest sunk %d." % died)
	m._words(v, " ".join(more), 22)
