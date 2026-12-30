class_name ConvergenceFx
extends RefCounted
## A CONVERGENCE SHOWING ITSELF (Kong, 2026-12-29: "just special moments").
## The eight change numbers only, so the rarest thing a run can build looked
## like any other fight. Each has one signature now, the FIRST time in a fight
## it does its work, with its name; after that it is quiet.

const BattleStagePlayback = preload("res://game/battle_stage_playback.gd")

## id -> [colour, what sets it off]
const SIGNS: Dictionary = {
	"the_reckoning": [Color("#ffdf8a"), "crit"],
	"executioners_court": [Color("#ff5a6e"), "crit"],
	"feast_of_the_deep": [Color("#ff4438"), "leech"],
	"the_vise": [Color("#b07cff"), "hit"],
	"perfect_storm": [Color("#7fd4ff"), "reflect"],
	"the_riptide": [Color("#35d8c0"), "reflect"],
	"bulwark_of_the_abyss": [Color("#5b8cff"), "struck"],
	"the_windfall": [Color("#ffc94a"), "start"],
}


static func color_of(id: String) -> Color:
	return (SIGNS[id] as Array)[0] if SIGNS.has(id) else Side.TOGETHER


## What an event was, as a convergence sees it: [cause, seat].
static func _cause(x: Dictionary) -> Array:
	match str(x["t"]):
		"begin", "nextFight":
			return ["start", -1]
		"shot":
			if x.get("dodged", false) or x["aim"] == "miss" or x.get("eParried", false) or x.get("walled", false):
				return []
			return ["crit" if x["aim"] == "critical" else "hit", int(x["seat"])]
		"leech":
			return ["leech", int(x["seat"])]
		"reflect", "parry":
			return ["reflect", int(x["seat"])] if x.has("enemyHp") else []
		"eShot":
			return [] if x.get("dodged", false) or x.get("parried", false) or x.get("fog", false) else ["struck", int(x["target"])]
	return []


## After an event has played: anything it woke for the first time this fight.
static func after(bs: BattleStage, x: Dictionary) -> void:
	if x["t"] in ["begin", "nextFight"]:
		bs._signs.clear()
	if bs.gauntlet == "" or bs.autoplay or bs._killing or bs._fx == null:
		return
	var why: Array = _cause(x)
	if why.is_empty():
		return
	var seats: Array = bs.b["seats"]
	for i: int in seats.size():
		if int(why[1]) >= 0 and int(why[1]) != i or seats[i].get("sunk", false):
			continue
		for id: Variant in Js.list(seats[i].get("cv")):
			var tag: String = "%d:%s" % [i, id]
			if bs._signs.has(tag) or not SIGNS.has(id):
				continue
			var on: String = SIGNS[id][1]
			# (A critical is a hit as well.)
			if on != why[0] and not (on == "hit" and why[0] == "crit"):
				continue
			bs._signs[tag] = true
			await play(bs, str(id), i)
			break # One at a time: a second waits for its next chance.


static func play(bs: BattleStage, id: String, seat: int) -> void:
	var fx: BattleFx = bs._fx
	var c: Color = color_of(id)
	var me: Vector2 = bs._seat_at(seat)
	var foe: Vector2 = bs._enemy_at
	var own: bool = id in ["bulwark_of_the_abyss", "the_windfall", "feast_of_the_deep"]
	bs._num((me if own else foe) + Vector2(0, 185), str(Gauntlet.convergence_def(id).get("name", "")), c.lightened(0.25), true)
	fx.blaze(true)
	match id:
		"the_reckoning":
			# Judgement: one shaft of light straight down.
			fx.mark("gaze", foe, c, 1.0, 1.0)
			await bs._wait(0.18)
			_blow(bs, foe, c)
		"executioners_court":
			# Five blades fall round her, one after another.
			fx.mark("blades", foe, c, 1.1, 1.0)
			await bs._wait(0.42)
			_blow(bs, foe, c)
		"feast_of_the_deep":
			fx.mark("streams", me, c, 1.2, 1.0, { "from": foe })
			await bs._wait(0.5)
			fx.glyph_burst(me, "ember", c.lightened(0.2), 14, 150.0, 20.0, -80.0)
			Sound.seal(true)
		"the_vise":
			# Two jaws close on her.
			fx.mark("jaws", foe, c, 1.1, 1.0)
			await bs._wait(0.3)
			_blow(bs, foe, c)
		"perfect_storm":
			for k: int in 3:
				fx.lightning(foe + Vector2((k - 1) * 55.0, 0), c, 1.4, 260.0)
				await bs._wait(0.09)
			_blow(bs, foe, c)
		"the_riptide":
			fx.mark("vortex", foe, c, 1.4, 1.0)
			await bs._wait(0.35)
			fx.splash(foe)
			BattleStagePlayback._react(bs, -1 - bs._cur, "hit")
		"bulwark_of_the_abyss":
			fx.mark("dome", me, c, 1.4, 1.0)
			Sound.seal(true)
		"the_windfall":
			for k: int in 18:
				fx._marks.append({ "kind": "comet", "p": me, "t": -k * 0.028, "life": 0.34, "c": c, "big": 1.0, "from": Vector2(randf_range(-260, 100), -430.0), "to": Vector2(randf_range(-60, 60), -30.0) })
			await bs._wait(0.6)
			fx.glyph_burst(me, "ember", c, 26, 300.0, 28.0, 260.0)
			fx.mark("shock", me, c, 0.7, 0.7)
			Sound.seal(true)
	await bs._wait(0.55)
	if is_instance_valid(fx):
		fx.blaze(false)


static func _blow(bs: BattleStage, at: Vector2, c: Color) -> void:
	bs._fx.mark("shock", at, c, 0.7, 0.8)
	bs._fx.burst(at, true)
	BattleStagePlayback._react(bs, -1 - bs._cur, "crit")
	Sound.impact(true)
	Rumble.buzz([0, 60, 30, 60])
