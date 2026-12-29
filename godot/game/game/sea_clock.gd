class_name SeaClock
extends RefCounted
## THE SEA'S DAY, a port of web/lib/seaClock (Godot port, stage 1).
##
## A sea day is 48 real minutes; a third of it is night, with a fade either
## side. darkness runs 0 to 1, warmth peaks with the sun on the horizon.

const CYCLE_MS: float = 48.0 * 60.0 * 1000.0
const NIGHT_FRACTION: float = 1.0 / 3.0
const FADE: float = 0.09
## Sunrise, into each cycle: when a sea day begins (the market's prices, the
## Crew Hall's board, everything that is "once a day").
const SUNRISE_MS: float = CYCLE_MS * 2.0 / 3.0
const MONTH: int = 30


## THE SEA DAY AND THE SEA MONTH (Kong, 2026-12-29: "switch everything to sea
## days"). Nothing in the port waits on a real day or a real Monday: a day
## turns at sunrise. What the web did weekly comes round once a sea MONTH, 30
## days, which is 24 real hours: a week of sea days (5.6 hours) paid out the
## Parlor and the Chart Room faster than fishing did (Kong, 2026-12-29: keep
## the pay, make the wait longer).
static func day(now_ms: float) -> int:
	return int(floor((now_ms - SUNRISE_MS) / CYCLE_MS))


static func month(now_ms: float) -> int:
	return int(floor(float(day(now_ms)) / MONTH))


## When the next month begins, in words: "in 3 sea days", or "at sunrise".
static func next_month(now_ms: float) -> String:
	var left: int = MONTH - posmod(day(now_ms), MONTH)
	return "at sunrise" if left == 1 else "in %d sea days" % left


## A NEW GAME BEGINS IN THE MORNING (Kong, 2026-12-29: "force a day start"):
## how far to move this game's clock on so it is just past dawn now. Kept in
## the save (a solo captain's, or the Charter's from when it first sails) and
## set on Clock.shift whenever that game is at sea.
static func morning_shift() -> float:
	return fposmod(CYCLE_MS * (0.5 + NIGHT_FRACTION / 2.0 + FADE + 0.004) - Time.get_unix_time_from_system() * 1000.0, CYCLE_MS)


## { t, phase, darkness, warmth }.
static func at(now_ms: float) -> Dictionary:
	var t: float = fposmod(now_ms, CYCLE_MS) / CYCLE_MS
	var night_start: float = 0.5 - NIGHT_FRACTION / 2.0
	var night_end: float = 0.5 + NIGHT_FRACTION / 2.0
	var darkness: float
	var phase: String
	if t < night_start - FADE:
		darkness = 0.0; phase = "day"
	elif t < night_start:
		darkness = (t - (night_start - FADE)) / FADE; phase = "dusk"
	elif t < night_end:
		darkness = 1.0; phase = "night"
	elif t < night_end + FADE:
		darkness = 1.0 - (t - night_end) / FADE; phase = "dawn"
	else:
		darkness = 0.0; phase = "day"
	var warmth: float = 0.0
	if phase == "dusk":
		warmth = sin(PI * ((t - (night_start - FADE)) / FADE))
	elif phase == "dawn":
		warmth = sin(PI * ((t - night_end) / FADE))
	return { "t": t, "phase": phase, "darkness": darkness, "warmth": warmth }


## THE SKY'S PATH (Kong, 2026-10-02: "a real day and night over 48 minutes,
## the sun rising east and setting west, moving the shadows and the light on
## the water"). By day the sun rises in the east, crosses the northern sky
## (the top of the screen, so at noon shadows fall toward you, as the painted
## art is lit) and sets in the west; by night the moon takes the same road,
## lower and fainter. { toward (the way to the light, on the sea's plane),
## elev (0 on the horizon, 1 overhead), moon, u (how far across, 0 to 1),
## low (the sun near the horizon, 0 to 1, daytime only) }.
## The look only: night for the rules is still at()'s phase.
static func sky(now_ms: float) -> Dictionary:
	var t: float = fposmod(now_ms, CYCLE_MS) / CYCLE_MS
	var night_start: float = 0.5 - NIGHT_FRACTION / 2.0
	var night_end: float = 0.5 + NIGHT_FRACTION / 2.0
	var moon: bool = t >= night_start and t < night_end
	var u: float = (t - night_start) / NIGHT_FRACTION if moon else fposmod(t - night_end, 1.0) / (1.0 - NIGHT_FRACTION)
	var elev: float = sin(PI * u)
	return {
		"toward": Vector2.from_angle(-PI * u), "elev": elev * (0.75 if moon else 1.0), "moon": moon, "u": u,
		"low": 0.0 if moon else 1.0 - smoothstep(0.0, 0.42, elev),
	}


## The sea's time of day in words: sunrise at 6 am, sunset at 8 pm.
static func time_label(now_ms: float) -> String:
	var s: Dictionary = sky(now_ms)
	var hours: float = 20.0 + float(s["u"]) * 10.0 if s["moon"] else 6.0 + float(s["u"]) * 14.0
	var h: int = int(floor(hours)) % 24
	var m: int = int(floor(fposmod(hours, 1.0) * 60.0 / 5.0)) * 5
	return "%d:%02d %s" % [12 if h % 12 == 0 else h % 12, m, "am" if h < 12 else "pm"]
