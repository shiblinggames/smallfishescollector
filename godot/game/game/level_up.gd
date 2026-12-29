class_name LevelUp
extends Control
## THE FISHING LEVEL-UP (Godot port of LevelRewardsGrant / LevelUpCelebration,
## fishing pass 2).
##
## Shown when claimFishingLevelRewards covered a level (to > from), which it
## does on opening the sea and after a catch that crossed one: most levels pay
## nothing and every one of them is still a level. No panel (Kong,
## 2026-12-28): the sea softened, the new level very large, counting up from
## the old one, then what it opened as pictures and what it made stronger in
## plain lines. A press closes it.

signal closed

const Page = preload("res://game/charter_cards.gd")
## As many as stand on one screen; the rest are in the Fishing guide.
const PICS: int = 5
const LINES: int = 5

var claim: Dictionary = {}
var _t: float = 0.0
var _num: Label


func _ready() -> void:
	var v: VBoxContainer = Page.page(self, true)
	Rumble.buzz(Rumble.LEVEL_UP)
	Sound.chest(true)
	var from: int = int(claim["from"])
	var to: int = int(claim["to"])
	_num = Side.word(v, str(from), 190, Side.ink(true), true)
	_num.add_theme_constant_override("line_spacing", 0)
	Side.shine(_num, "epic", false, false, SideMenu.LAMP)
	Page.title(v, "Fishing level", 40)
	Page.gap(v, 12)
	var later: Array[Control] = _brought(v, from, to)
	Page.gap(v, 22)
	var on: Side.Tag = Page.button(v, "Carry on", _close)
	on.visible = OS.get_environment("FILM_QUIET") == ""
	on.grab_focus.call_deferred()
	later.append(on)
	# In: the number counts up, then the rest follows it in.
	var tw: Tween = create_tween()
	tw.tween_interval(0.3)
	var steps: int = maxi(1, to - from)
	var per: float = clampf(0.9 / steps, 0.13, 0.42)
	for n: int in range(from + 1, to + 1):
		tw.tween_callback(func() -> void:
			_num.text = str(n)
			_num.pivot_offset = _num.size / 2.0
			_num.scale = Vector2(1.14, 1.14)
			# A stepped tick that climbs (plip is the bobber's nibble).
			Sound.job_tick(n - from))
		tw.tween_property(_num, "scale", Vector2.ONE, per).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i: int in later.size():
		later[i].modulate.a = 0.0
		Motion.ease_fade(create_tween(), later[i], "modulate:a", 1.0, 0.35).set_delay(0.5 + 0.09 * i)


## What the levels crossed brought: pictures side by side, then plain lines.
func _brought(v: Control, from: int, to: int) -> Array[Control]:
	var out: Array[Control] = []
	var lines: Array = gains(from, to)
	var granted: Array = claim.get("granted", [])
	for g: Dictionary in granted:
		var label: String = reward_label(g["reward"])
		if label != "":
			lines.append(["Earned", label])
	var pics: Array = []
	var words: Array = []
	for sec: String in ["Learned", "Stronger", "Unlocked", "Earned"]:
		for l: Array in lines:
			if l[0] == sec:
				(pics if l.size() > 2 and l[2] != null else words).append(l)
	if not pics.is_empty():
		var row: HBoxContainer = Page.row(v, 30)
		out.append(row)
		for l: Array in pics.slice(0, PICS):
			var one: VBoxContainer = VBoxContainer.new()
			one.mouse_filter = Control.MOUSE_FILTER_IGNORE
			one.custom_minimum_size = Vector2(210, 0)
			row.add_child(one)
			Side.shine(Side.picture(one, l[2], 130.0), "uncommon", false, false, SideMenu.LAMP)
			var where: String = "Now at the Tackle Shop" if str(l[1]).contains(" at the Tackle Shop") else "Yours to wear"
			Side.fit(Side.word(one, str(l[1]).replace(" at the Tackle Shop", "").replace("The ", ""), 25, Side.ink(true), true), 240.0, 25, 18)
			Side.word(one, where, 20, Side.ink(true), true, "read")
		Page.gap(v, 8)
	for l: Array in words.slice(0, LINES):
		var t: String = str(l[1])
		if l[0] == "Learned" and t.contains(": "):
			out.append(Side.word(v, "You learned %s" % t.get_slice(": ", 0), 34, Side.ink(true), true))
			t = t.substr(t.find(": ") + 2)
		elif l[0] == "Earned":
			out.append(Side.word(v, "+" + t, 40, Paper.NIGHT_GOLD, true))
			continue
		out.append(Page.say(v, t, 26))
	var over: int = maxi(0, pics.size() - PICS) + maxi(0, words.size() - LINES)
	if over > 0:
		out.append(Page.say(v, "And %d more. The Fishing guide has them all." % over, 23))
	var nx: Array = next_unlock(to)
	if not nx.is_empty():
		out.append(Page.say(v, "Next, at Fishing %d: %s" % [int(nx[0]), nx[1]], 23, Color(Side.ink(true), 0.8)))
	return out


## EVERYTHING A LEVEL BRINGS (Kong, 2026-10-01: "show your stat increases and
## what you unlock; tell you everything, or as much as it can"). For the
## levels crossed: [section, line] pairs. Stronger: the catch zone (one
## degree every five levels) and the perfect streak's ceiling. Unlocked: new
## waters, rods, reels and hooks the shops will now sell you, colours earned,
## the Master daily. Earned: what the level paid.
static func gains(from: int, to: int) -> Array:
	var out: Array = []
	var d: Dictionary = Rules.data()
	var cz: int = int(Rules.level_catch_bonus(to)) - int(Rules.level_catch_bonus(from))
	if cz > 0:
		out.append(["Stronger", "Catch zone +%d° (%d° from your level now)" % [cz, int(Rules.level_catch_bonus(to))]])
	var s0: float = Rules.streak_mult(10.0, float(from))
	var s1: float = Rules.streak_mult(10.0, float(to))
	if "%.2f" % s1 != "%.2f" % s0:
		out.append(["Stronger", "A full perfect streak pays ×%.2f XP (was ×%.2f)" % [s1, s0]])
	var mins: Dictionary = d["zones"]["minLevel"]
	for w: Dictionary in Chart.WATERS:
		var need: int = int(mins.get(w["id"], 1))
		if need > from and need <= to:
			out.append(["Unlocked", "%s is open to you, and the portal to it" % w["name"]])
	var rods: Array = d["rods"]
	for k: Variant in d["rodShop"]:
		var lr: int = int(Js.num((d["rodShop"][k] as Dictionary).get("levelReq")))
		if lr > from and lr <= to and int(k) < rods.size():
			var captain: bool = (d["rodShop"][k] as Dictionary).get("captainRod") == true
			out.append(["Unlocked", "%s at the Tackle Shop%s" % [rods[int(k)]["name"], " (Captain)" if captain else ""], Skipper.tex("%s_thumb.png" % rods[int(k)].get("slug", ""))])
	for kind: Array in [["reels", "reel"], ["hooks", "hook"]]:
		for g: Dictionary in d[kind[0]]:
			var lr2: int = int(Js.num(g.get("levelReq")))
			if lr2 > from and lr2 <= to:
				out.append(["Unlocked", "%s at the Tackle Shop" % g["name"], Skipper.tex(str(g.get("imageUrl", "")).replace(".png", "_thumb.png")) if Skipper.tex(str(g.get("imageUrl", "")).replace(".png", "_thumb.png")) != null else Skipper.tex(g.get("imageUrl"))])
	var by: Dictionary = d["fishingColorsByLevel"]
	var c0: Array = by.get(str(from), [])
	for cid: Variant in by.get(str(to), []):
		if not c0.has(cid):
			for cc: Dictionary in d["characterColors"]:
				if cc["id"] == cid:
					out.append(["Unlocked", "The %s look" % cc["name"], Skipper.look_art(cid)])
	var tiers: Array = d["fishHoldTiers"]
	for k: Variant in d["levelRewards"]:
		var hf: Variant = (d["levelRewards"][k] as Dictionary).get("holdFloor")
		if hf != null and int(k) > from and int(k) <= to:
			var ht: Dictionary = tiers[clampi(int(hf), 0, tiers.size() - 1)]
			out.append(["Stronger", "Your hold is now a %s, %d fish (free)" % [ht["name"], int(ht["capacity"])]])
	var lg: Dictionary = Js.obj(d.get("levelGates"))
	for bt: Variant in Js.obj(lg.get("bait")):
		var bl: int = int(lg["bait"][bt])
		if bl > from and bl <= to:
			out.append(["Unlocked", "%s at the Tackle Shop" % Rules.bait(str(bt)).get("name", bt), Skipper.tex(Rules.bait(str(bt)).get("imageUrl"))])
	for hk: Variant in Js.obj(lg.get("hold")):
		var hl: int = int(lg["hold"][hk])
		if hl > from and hl <= to:
			out.append(["Unlocked", "The %s at the Shipyard" % (tiers[clampi(int(hk), 0, tiers.size() - 1)] as Dictionary)["name"]])
	for sk: Variant in Js.obj(lg.get("special")):
		var sl: int = int(lg["special"][sk])
		if sl > from and sl <= to:
			for sp: Dictionary in d["specialItems"]:
				if sp["id"] == sk:
					out.append(["Unlocked", "The %s" % sp["name"]])
	for fk: Variant in Js.obj(lg.get("feature")):
		var fl: int = int(lg["feature"][fk])
		if fl > from and fl <= to:
			out.append(["Unlocked", { "market_advanced": "The Market's Advanced board: moods, the Sea Index, movers and price history", "den_roulette": "Fish Roulette in the Den", "den_blackjack": "Blackjack in the Den", "chart_minefield": "The Minefield in the Chart Room", "chart_rigging": "Lay the Rigging in the Chart Room", "chart_hold": "The Hold in the Chart Room", "parlor_king": "The Pirate King in the Parlor" }.get(fk, str(fk))])
	# The Den's daily buy-in grows with Fishing (port rules casino.capByLevel).
	for st: Variant in Js.list(Js.obj(d.get("casino")).get("capByLevel")):
		var cl: int = int((st as Array)[0])
		if cl > 1 and cl > from and cl <= to:
			out.append(["Stronger", "The Den: buy in up to %s chips a day" % Js.thousands(float((st as Array)[1]))])
	var names: Dictionary = { "hull_speed_tier": "Hull speed", "hull_handling_tier": "Rudder", "hull_accel_tier": "Rig", "lantern_tier": "Lantern" }
	var su: Dictionary = Js.obj(d.get("shipUpgrades"))
	for lvk: Variant in su:
		if int(lvk) > from and int(lvk) <= to:
			for c: Variant in su[lvk]:
				out.append(["Stronger", "%s upgraded to tier %d (free)" % [names.get(c, c), int(su[lvk][c]) + 1]])
	var sg: Dictionary = Js.obj(lg.get("ship"))
	for c2: Variant in sg:
		for tk: Variant in sg[c2]:
			var tl: int = int(sg[c2][tk])
			if tl > from and tl <= to:
				out.append(["Unlocked", "%s tier %d at the Shipyard" % [names.get(c2, c2), int(tk) + 1]])
	var mm: int = int(Js.num(d["daily"].get("masterMinLevel")))
	if mm > from and mm <= to:
		out.append(["Unlocked", "A fourth daily challenge, the Master"])
	for s: Dictionary in Rules.skills():
		if int(s["level"]) > from and int(s["level"]) <= to:
			out.append(["Learned", "%s: %s" % [s["name"], s["text"]]])
	return out


## Everything one level brings, gifts included (the Fishing guide).
static func level_lines(lv: int) -> Array:
	var out: Array = gains(lv - 1, lv)
	if lv <= int(Js.num(Rules.data().get("levelRewardMax", 100))):
		var lab: String = reward_label(Js.obj((Rules.data()["levelRewards"] as Dictionary).get(str(lv))))
		if lab != "":
			out.append(["Earned", lab])
	return out


## The next level after this one that brings anything, and the headline of
## it: a skill first, then an unlock, a free upgrade, a gift. [level, text],
## or [] at the top.
static func next_unlock(lv: int) -> Array:
	for n: int in range(lv + 1, 101):
		var lines: Array = level_lines(n)
		for sec: String in ["Learned", "Unlocked", "Stronger", "Earned"]:
			for l: Array in lines:
				if l[0] == sec:
					var t: String = str(l[1]).split(":")[0] if sec == "Learned" else str(l[1])
					return [n, t.replace(" at the Tackle Shop", "").replace(" is open to you, and the portal to it", " opens")]
	return []


## rewardLabel: "360 ⟡, 15 ◆ and 5 Minnow".
static func reward_label(r: Dictionary) -> String:
	var parts: Array[String] = []
	if Js.num(r.get("doubloons")) > 0:
		parts.append("%s ⟡" % Js.thousands(float(r["doubloons"])))
	if Js.num(r.get("gems")) > 0 and Rules.web_only:
		parts.append("%d ◆" % int(r["gems"]))
	for type: Variant in Js.obj(r.get("bait")):
		if int((r["bait"] as Dictionary)[type]) > 0:
			parts.append("%d %s" % [int((r["bait"] as Dictionary)[type]), Rules.bait(type)["name"]])
	# (A hold raised is told under Stronger, by gains().)
	if parts.size() <= 1:
		return parts[0] if parts.size() == 1 else ""
	return ", ".join(parts.slice(0, parts.size() - 1)) + " and " + parts[parts.size() - 1]


func _process(delta: float) -> void:
	_t += delta


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_close()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fish_act") or event.is_action_pressed("fish_back"):
		get_viewport().set_input_as_handled()
		_close()


## `closed` goes first (the sea takes over at once), then it fades out.
func _close() -> void:
	if _t < 0.6 or Motion.closing(self):
		return
	closed.emit()
	Motion.dismiss(self)
