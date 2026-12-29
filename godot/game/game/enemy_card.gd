class_name EnemyCard
extends Dossier
## THE ENEMY'S STAT CARD (Godot port of RaidCombat's EnemyStatsPopup; Kong,
## 2026-10-03: click an enemy for "their full art image like in the web game
## and their stats and statuses"). On game/dossier.gd: it stands large on
## the sea with its hull, its numbers (damage, volley, initiative,
## crits) and one fuzzy tell about how it fights (never the turn-by-turn
## pattern: reading that is the player's puzzle). On the field, as pictures:
## what is on it right now, what it does (an elite's affix and every ability,
## in the web's words), and a boss's phases with the move each one telegraphs
## and what answers it. The crate's odds are not here (Kong: they belong to the
## raid's entry).

## The fight's enemy (core/battle.gd b["enemy"]), its shown hull, and where
## it stands in the raid ("The Throne, fight 7 of 7").
var e: Dictionary = {}
var hp: float = 0.0
var portrait: Texture2D
var where: String = ""

const STATUS: Dictionary = {
	"weaken": ["Weakened", false, "deals %s less damage"],
	"feeble": ["Feeble", false, "takes %s more damage"],
	"marked": ["Marked", false, "is marked for death: takes %s more damage from all sources"],
	"slowed": ["Slowed", false, "is %s slower in turn order"],
	"silence": ["Silenced", false, "has its special abilities locked"],
	"corrode": ["Corroded", false, "takes %s more damage to its shield"],
	"fortify": ["Fortified", true, "takes %s less damage"],
	"enrage": ["Enraged", true, "deals %s more damage"],
	"regen": ["Mending", true, "heals %s each round"],
	"blinded": ["Blinded", false, "sees only near its needle"],
	"narrowed": ["Narrowed", false, "has a smaller mark to hit"],
}
## What is on a ship and helps it, besides the statuses that do.
const BOONS: Array = ["ward", "brace", "aegis"]


## Whether what is on a ship helps it or hurts it.
static func helps(id: String) -> bool:
	return BOONS.has(id) or (STATUS.has(id) and STATUS[id][1])


const ROLE_DESC: Dictionary = {
	"shieldwright": "Every few turns it spends its turn throwing a barrier over its most hurt ally (or itself).",
	"sawbones": "Every few turns it spends its turn patching up its most hurt ally (or itself).",
	"hexer": "Every few turns it hexes a captain: Blinded (you see only near the needle) or Narrowed (a smaller mark to hit).",
	"rallier": "Every few turns it rallies its whole line: they hit harder for a while.",
	"breakwater": "It may throw itself in front of a shot aimed at an ally, taking the blow instead.",
	"spotter": "Every few turns it spots a captain: Marked, every hit on them lands harder for a while.",
}
const RESPONSE: Dictionary = { "brace": "a defensive one", "shield": "a defensive one", "snare": "a disrupting one", "heal": "a recovery one", "burst": "a heavy-hitting one" }


func _ready() -> void:
	var boss: bool = e.get("boss", false)
	var elite: bool = e.get("elite", false)
	art = portrait
	foot = _behavior()
	lead = ("Boss" if boss else ("Elite" if elite else "Enemy")) + ("  ·  " + str(e["pack"]).substr(0, 1).to_upper() + str(e["pack"]).substr(1) if str(e.get("pack", "")) != "" else "") + ("  ·  " + where if where != "" else "")
	title = str(e.get("name", ""))
	hull = hp
	hull_max = float(e.get("max", 1.0))
	shield = float(e.get("shield", 0.0))
	hull_col = HARM
	var mn: float = float(e.get("min", 0.0))
	var mx: float = float(e.get("maxDmg", 0.0))
	figures = [
		["%d–%d" % [int(mn), int(mx)], "damage a shot"],
		["%d–%d" % [int(mn * 2.0), int(mx * 2.0)], "a volley"],
		[str(int(e.get("speed", 0.0))), "initiative"],
		["%d%%" % int(round(float(e.get("crit", 0.0)) * 100.0)), "crit, %d–%d" % [int(floor(mn * 1.5)), int(floor(mx * 1.5))]],
	]
	super._ready()


## Nothing on it and nothing up its sleeve: a plain ship.
func _plain() -> bool:
	return _now().is_empty() and _does_what().is_empty() and Js.list(e.get("phases")).is_empty()


## Everything it can do: [picture, name, what kind of thing, what it does].
func _does_what() -> Array:
	var does: Array = []
	if str(e.get("role", "")) != "":
		var rd: Dictionary = Js.obj(Battle.roles_cfg().get(str(e["role"])))
		does.append([str(e["role"]), str(rd.get("name", "")), "role", str(ROLE_DESC.get(str(e["role"]), ""))])
	# A co-op pack's combo, and the other half it needs.
	var cb: Dictionary = Js.obj(e.get("combo"))
	if not cb.is_empty():
		var cd: Dictionary = Gauntlet.combo_def(str(cb["id"]))
		does.append([str(cb["id"]), str(cd.get("name", "")), "combo", _combo_desc(cd, cb) + " Sink either ship and the combo breaks."])
	var af: Dictionary = Js.obj(e.get("affix"))
	if not af.is_empty():
		does.append([str(af.get("id", "")), str(af.get("name", "")), "elite affix", str(af.get("description", ""))])
	var dr: float = float(e.get("dr", 0.0))
	if dr > 0.0:
		var pct: int = int(round(dr * 100.0))
		does.append(["dr", "%s, %d%% off" % [e.get("drName", "Carapace"), pct], "ability", "Takes %d%% less from single shots and grazes. Volleys do full damage." % pct])
	if float(e.get("fog", 0.0)) > 0.0 and str(e.get("fogName", "")) != "":
		does.append(["fog", str(e["fogName"]), "ability", "Fog drifts over your aim bar and hides the gold. You can still count the beat."])
	if float(e.get("critDrift", 0.0)) > 0.0:
		does.append(["drift", str(e.get("critDriftName", "")) if str(e.get("critDriftName", "")) != "" else "Rolling Plate", "ability", "The gold on your aim bar wanders, sometimes right out into the gray. Hit it and it's always a critical. Miss it out there and you only graze."])
	if float(e.get("parry", 0.0)) > 0.0:
		does.append(["parry", str(e.get("parryName", "Riposte")), "counter", "When he dodges your shot, he hits back for %d%% of his usual damage, %d%% of the time." % [int(round(float(e.get("parryPct", 0.0)) * 100.0)), int(round(float(e["parry"]) * 100.0))]])
	if float(e.get("bite", 0.0)) > 0.0:
		does.append(["bite", "Shark's Bite", "ability", "When it hits you, there's a %d%% chance you lose a loaded cannonball too. Dodge, brace or take it all on a shield and you keep it." % int(round(float(e["bite"]) * 100.0))])
	var sp: Dictionary = Js.obj(e.get("special"))
	if not sp.is_empty():
		does.append([_special_pic(sp), str(sp.get("name", "")), "special", _special_desc(sp)])
	var ul: Dictionary = Js.obj(e.get("ultimate"))
	if not ul.is_empty():
		does.append(["ultimate", str(ul.get("name", "")), "ultimate", "Once it is fully loaded, it fires everything at once, for about %sx a normal shot. Its cannonballs glow when it can. Brace, shield, or knock some of them off first." % str(Js.nz(ul.get("mult"), 2.6))])
	var tier: int = int(e.get("decoy", 0.0))
	if tier > 0:
		does.append(["flares", "Signal Flares", "ability", "Every few turns it sends up %d flares. Hit each amber one before it burns down, or it hurts your hull.%s" % [3 + tier * 2, " Leave the red ones alone. Hitting a red one hurts more than missing an amber one." if tier >= 3 else ""]])
	return does


func _content(box: VBoxContainer) -> void:
	# On it right now: first, since it changes what to do this turn.
	var now: Array = _now()
	if not now.is_empty():
		_head(box, "Right now")
		for it: Array in now:
			_one(box, pic(it[3]), it[0], it[1], it[2], "", [], false, _kind(it[3]))
	var does: Array = _does_what()
	if not does.is_empty():
		_head(box, "What it does")
		for d: Array in does:
			_one(box, pic(d[0]) if PIC.has(d[0]) else pic("special"), d[1], d[2], d[3])
	# A boss's phases.
	var ph: Array = Js.list(e.get("phases"))
	if not ph.is_empty():
		_head(box, "It rises again")
		for i: int in ph.size():
			var p: Dictionary = Js.obj(ph[i])
			var aside: String = "of its hull back"
			if Js.num(p.get("damageMult")) > 1.0:
				aside += ", hits %d%% harder" % int(round((Js.num(p["damageMult"]) - 1.0) * 100.0))
			var telegraph: String = ""
			var more: Array = []
			var chk: Dictionary = Js.obj(p.get("check"))
			if not chk.is_empty():
				telegraph = "“%s”  %s" % [chk.get("name", ""), chk.get("telegraph", "")]
				var hint: String = str(chk.get("hint", ""))
				more.append([hint if hint != "" else _counter_cue(Js.list(chk.get("responses"))), WARN])
			_one(box, null, "Phase %d" % (i + 2), aside, telegraph, "%d%%" % int(round(Js.num(p.get("revivePct")) * 100.0)), more)


## What a special looks like: what it puts on you, or on itself.
static func _special_pic(sp: Dictionary) -> String:
	for k: String in ["aimAttack", "status"]:
		if PIC.has(str(sp.get(k, ""))):
			return str(sp[k])
	return "special"


## What is on it right now: [name, turns, what it means, its picture].
func _now() -> Array:
	var items: Array = []
	var ag: Dictionary = Js.obj(e.get("aegis"))
	if not ag.is_empty():
		items.append([str(ag.get("name", "The Last Wall")), "", "Single shots bounce right off this. You'll need to hit it with everything at once.", "aegis"])
	var st: Dictionary = Js.obj(e.get("statuses"))
	for id: String in st:
		var d: Array = STATUS.get(id, [id.capitalize(), false, "%s"])
		var m: float = Js.num(Js.obj(st[id]).get("mag"))
		var amt: String = ("%d%%" % int(round(m * 100.0))) if id not in ["slowed", "regen"] else str(int(m))
		var t: int = int(Js.num(Js.obj(st[id]).get("turns")))
		var txt: String = (d[2] as String) % amt if (d[2] as String).contains("%s") else d[2]
		items.append([d[0], _turns(t), "It " + txt + ".", id])
	var bn: Dictionary = Js.obj(e.get("burn"))
	if not bn.is_empty():
		items.append(["Ablaze", _turns(int(Js.num(bn.get("turns")))), "It's on fire. It loses %d HP at the end of each of its turns." % int(Js.num(bn.get("dmg"))), "burn"])
	if e.get("frozenNow", false) or Js.num(e.get("freeze")) > 0.0:
		items.append(["Frozen", "", "Frozen solid. It loses its next turn, and it can't dodge until it thaws.", "frozen"])
	var sn: Dictionary = Js.obj(e.get("snare"))
	if Js.num(sn.get("turns")) > 0.0:
		items.append(["Snared", _turns(int(Js.num(sn["turns"]))), "Its rigging's caught. When it tries to dodge, it might not manage it, and has to do something else.", "snare"])
	if float(e.get("ward", 0.0)) > 0.0:
		items.append(["Vengeance ward", "", "The next hit that would sink it doesn't. It stays up with a fifth of its hull, and hits a quarter harder.", "ward"])
	return items


static func _turns(t: int) -> String:
	return ("%d turn%s left" % [t, "" if t == 1 else "s"]) if t > 0 else ""


static func _special_desc(s: Dictionary) -> String:
	var turns: int = int(Js.nz(s.get("turns"), 2.0))
	var passes: int = int(Js.nz(s.get("aimPasses"), 2.0))
	var mag: float = Js.num(s.get("magnitude"))
	var pct: int = int(round(mag * 100.0))
	match str(s.get("aimAttack", "")):
		"decoys":
			return "Puts false gold bands on your aim bar for your next %d shots. Lock onto one and the shot misfires." % passes
		"hardened":
			return "For your next %d shots, it takes two taps to lock instead of one." % passes
		"squall":
			return "Wind pushes your aim needle around for your next %d shots." % passes
	match str(s.get("status", "")):
		"fortify":
			return "Takes %d%% less damage for %d turns." % [pct, turns]
		"slowed":
			return "Your ship is %d slower for %d turns. You go first less often and dodge less." % [int(mag), turns]
		"weaken":
			return "Your shots deal %d%% less damage for %d turns." % [pct, turns]
		"feeble":
			return "You take %d%% more damage for %d turns." % [pct, turns]
		"regen":
			return "Heals %d HP a turn for %d turns." % [int(mag), turns]
		"silence":
			return "Your crew can't use their abilities for %d turns." % turns
	return str(s.get("line", ""))


static func _counter_cue(responses: Array) -> String:
	var cats: Array = []
	for r: Variant in responses:
		var c: String = str(RESPONSE.get(str(r), ""))
		if c != "" and not cats.has(c):
			cats.append(c)
	if cats.size() >= 4:
		return "Any crew ability will stop this."
	return "A crew ability can stop this: %s." % " or ".join(PackedStringArray(cats))


## The web's enemyBehaviorHint: honest about WHAT it does, fuzzy about when.
func _behavior() -> String:
	var pat: Array = Js.list(e.get("pattern"))
	var n: int = maxi(1, pat.size())
	var c: Dictionary = { "reload": 0, "fire": 0, "volley": 0, "dodge": 0 }
	for a: Variant in pat:
		if c.has(str(a)):
			c[str(a)] = int(c[str(a)]) + 1
	var shots: int = int(c["fire"]) + int(c["volley"])
	var parts: Array = []
	if int(c["volley"]) >= 2:
		parts.append("Loves a volley.")
	elif int(c["volley"]) == 1:
		parts.append("Loads up slowly, then fires a volley." if int(c["reload"]) >= 2 else "Fires a volley now and then.")
		if int(c["fire"]) >= 3:
			parts.append("Plenty of single shots too.")
	elif shots > int(c["reload"]):
		parts.append("Shoots a lot.")
	elif int(c["reload"]) > shots:
		parts.append("Takes a long time to reload.")
	else:
		parts.append("Shoots about as often as you do.")
	if float(c["dodge"]) / float(n) >= 0.25 or int(c["dodge"]) >= 3:
		parts.append("Dodges a lot.")
	return " ".join(PackedStringArray(parts))


## A combo in plain words, naming the other half.
func _combo_desc(cd: Dictionary, cb: Dictionary) -> String:
	var role_half: bool = str(cb.get("half", "")) == "role"
	var other: String = str(cb.get("withName", "its partner"))
	var me: String = str(e.get("name", "this ship"))
	var heavy: String = me if not role_half else other
	var lead: String = "With the %s.  " % other
	match str(cd.get("id", "")):
		"hammer_anvil": return lead + "The %s hits a Blinded or Narrowed captain %d%% harder." % [heavy, int(round(float(cd.get("pct", 0.25)) * 100.0))]
		"shield_sword": return lead + "The Breakwater is %d%% more likely to take a shot aimed at the %s." % [int(round(float(cd.get("chance", 0.25)) * 100.0)), heavy]
		"called_shot": return lead + "The %s has +%d%% crit chance against a Marked captain." % [heavy, int(round(float(cd.get("crit", 0.2)) * 100.0))]
		"war_drums": return lead + "When the Rallier rallies the line, the %s also loads a cannonball." % heavy
		"field_surgeon": return lead + "Whenever the Breakwater takes a shot for an ally, it is patched up for %d%% of its hull." % int(round(float(cd.get("pct", 0.06)) * 100.0))
	return lead
