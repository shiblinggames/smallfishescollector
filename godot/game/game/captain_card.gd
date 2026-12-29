class_name CaptainCard
extends Dossier
## THE CAPTAIN'S LEDGER (Godot port of RaidCombat's PlayerStatsPopup): click
## your own plate in a fight (or a crewmate's, in a Charter's raid). On
## game/dossier.gd: the captain over their ship, the hull and the numbers
## (damage, crits, initiative, evasion, fortune) large on the sea; on the field, as pictures, what is on the ship right now, the crew and which
## orders are spent, the gear aboard and the Mega, the class and the tides.

var s: Dictionary = {}
var mine: bool = true

const STATUS: Dictionary = {
	"weaken": ["Weakened", false, "Your shots deal %s less damage."],
	"feeble": ["Feeble", false, "You take %s more damage."],
	"marked": ["Marked", false, "Marked for death: you take %s more damage from all sources."],
	"slowed": ["Slowed", false, "You are %s slower in turn order."],
	"silence": ["Silenced", false, "Your crew's orders are locked."],
	"corrode": ["Corroded", false, "Your shield takes %s more damage."],
	"fortify": ["Fortified", true, "You take %s less damage."],
	"enrage": ["Enraged", true, "You deal %s more damage."],
	"regen": ["Mending", true, "You heal %s each round."],
	"blinded": ["Blinded", false, "Your aim bar is dark but for a window round the needle."],
	"narrowed": ["Narrowed", false, "Every band on your aim bar is smaller."],
}


func _ready() -> void:
	var sa: Dictionary = North.ship_art(s.get("tier"), s.get("shipSkin"))
	art = Skipper.tex(str(sa["art"]).trim_prefix("/"))
	who = Js.obj(s.get("face"))
	var ship: String = str(Js.obj(sa["def"]).get("name", "Ship"))
	title = ("Your " if mine else "%s's " % s.get("name", "")) + ship.to_lower()
	called = str(s.get("name", "Captain"))
	hull = float(s.get("hp", 0.0))
	hull_max = float(s.get("max", 1.0))
	shield = float(s.get("shield", 0.0))
	hull_col = HELP
	var sm: float = float(s.get("shipMin", 1.0))
	var pmax: float = maxf(sm, float(Js.round(sm + 2.0 + floor(float(s.get("power", 0.0)) / 4.0))))
	var hit_min: float = maxf(sm, floor(pmax * 0.4))
	figures = [
		["%d–%d" % [int(hit_min), int(pmax)], "damage a hit"],
		["%d–%d" % [int(2.0 * sm), int(Js.round(pmax * 1.5))], "on a critical"],
		[str(int(s.get("speed", 0.0))), "initiative"],
		[str(int(s.get("nav", 0.0))), "evasion"],
		[str(int(s.get("fortune", 0.0))), "fortune"],
	]
	super._ready()


func _content(box: VBoxContainer) -> void:
	var now: Array = _now()
	if not now.is_empty():
		_head(box, "Right now")
		for it: Array in now:
			_one(box, pic(it[3]) if not it[3] is Texture2D else it[3], it[0], it[1], it[2], "", [], false, _kind(str(it[3])))
	var crew: Array = []
	var used: Array = Js.list(s.get("used"))
	for c: Dictionary in Js.list(s.get("crew")):
		var cd: Dictionary = Js.obj(Js.obj(Crew.t().get("classes")).get(c["cls"]))
		var spent: bool = used.any(func(u: Variant) -> bool: return float(u) == float(c["id"]))
		crew.append({ "key": "crew%s" % c["id"], "tex": Skipper.tex("card_thumbs/%s.png" % str(c.get("filename", "")).get_basename()), "name": c["name"],
			"sub": "Order given" if spent else str(cd.get("name", "")), "back": spent, "does": str(Js.obj(c.get("ms")).get("desc", "")) })
	var gear: Array = []
	for id: Variant in Js.list(s.get("items")):
		var it: Dictionary = Armory.item(str(id))
		if not it.is_empty():
			gear.append({ "key": str(id), "tex": item_tex(str(id)), "name": it.get("name", ""), "shine": item_shine(str(id)), "does": str(it.get("description", "")) })
	var mg: Dictionary = Js.obj(s.get("mega"))
	if not mg.is_empty():
		gear.append({ "key": "mega", "tex": Skipper.tex("ult_%s.png" % mg.get("id", "")), "name": mg.get("name", ""), "sub": "The Mega", "shine": "legendary",
			"does": "%s A full magazine of %d for x%s." % [str(mg.get("tagline", "")).replace(" — ", ": "), int(Armory.aug()["megaCost"]), str(mg.get("megaMult", ""))] })
	# First an order still to give, then whatever there is.
	var all: Array = crew + gear
	var fresh: Array = all.filter(func(o: Dictionary) -> bool: return not o.get("back", false)) + all
	_picked(all.map(func(o: Dictionary) -> String: return o["key"]), "" if fresh.is_empty() else str(fresh[0]["key"]))
	if not crew.is_empty():
		_head(box, "Crew orders, each once a raid")
		_shelf_of(box, crew)
	if not gear.is_empty():
		_head(box, "Gear aboard")
		_shelf_of(box, gear)
	var cls: Array = Js.list(s.get("classes"))
	if not cls.is_empty():
		_head(box, "Ship class")
		for c: Dictionary in cls:
			_one(box, _class_pic(str(c["name"])), str(c["name"]), "", "", "", Js.list(c.get("bullets")).map(func(bl: Variant) -> Array: return [str(Js.obj(bl).get("label", "")), Side.HURTS_LIT if Js.obj(bl).get("positive") == false else Side.soft(true)]))
	var tides: Array = Js.list(s.get("tidesTaken"))
	if not tides.is_empty():
		_head(box, "Tides taken this raid")
		for t: Dictionary in tides:
			_one(box, pic("tide"), str(t.get("label", "")), str(t.get("title", "")), str(t.get("description", "")))


## The badge of the class a pick belongs to ("True Aim" is the Gunner's).
static func _class_pic(name: String) -> Texture2D:
	var defs: Dictionary = Js.obj(Js.obj(Rules.data().get("shipClasses")).get("classes"))
	for id: String in defs:
		if str(Js.obj(defs[id]).get("name", "")) == name:
			for k: String in ["gunner", "ironside", "surgeon", "helmsman"]:
				if id.contains(k):
					return Skipper.tex("class_%s.png" % k)
	return Skipper.tex("class_refit.png")


## [name, turns, what it means, its picture].
func _now() -> Array:
	var items: Array = []
	var st: Dictionary = Js.obj(s.get("statuses"))
	for id: String in st:
		var d: Array = STATUS.get(id, [id.capitalize(), false, "%s"])
		var m: float = Js.num(Js.obj(st[id]).get("mag"))
		var amt: String = ("%d%%" % int(round(m * 100.0))) if id not in ["slowed", "regen"] else str(int(m))
		var txt: String = (d[2] as String) % amt if (d[2] as String).contains("%s") else d[2]
		items.append([d[0], EnemyCard._turns(int(Js.num(Js.obj(st[id]).get("turns")))), txt, id])
	var bn: Dictionary = Js.obj(s.get("burn"))
	if not bn.is_empty():
		items.append(["Ablaze", EnemyCard._turns(int(Js.num(bn.get("turns")))), "Your hull is on fire: %d at the end of each turn until a heal puts it out." % int(Js.num(bn.get("dmg"))), "burn"])
	if s.get("frozenNow", false) or Js.num(s.get("freeze")) > 0.0:
		items.append(["Frozen", "", "Iced over: your next turn is skipped.", "frozen"])
	var w: Dictionary = Js.obj(s.get("ward"))
	if not w.is_empty() and Js.num(w.get("turns")) > 0.0:
		items.append(["Vengeance ward", EnemyCard._turns(int(Js.num(w["turns"]))), "The next blow that would sink you does not: you hold, and hit back harder.", "ward"])
	var br: Dictionary = Js.obj(s.get("brace"))
	if not br.is_empty():
		items.append(["Braced", "", "The next hits on you are cut by %d%%." % int(round(Js.num(br.get("pct")) * 100.0)), "brace"])
	var af: Dictionary = Js.obj(s.get("afflict"))
	if not af.is_empty():
		items.append([str(af.get("kind", "")).capitalize(), "%d shot%s" % [int(Js.num(af.get("passes"))), "" if int(Js.num(af.get("passes"))) == 1 else "s"], "Your aim bar is interfered with for your next shots.", str(af.get("kind", ""))])
	var rp: Variant = s.get("repossessed")
	if rp != null:
		items.append(["Repossessed", "this fight", "The Quartermaster has switched off your %s through his tracker." % Armory.item(str(rp)).get("name", "gear"), "repossessed"])
	return items
