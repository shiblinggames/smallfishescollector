class_name SteamLayer
extends RefCounted
## STEAM, WHEN IT IS THERE (Godot port, the Charter slice; the desktop shell's
## electron/steam.cjs carried over).
##
## The App ID comes from STB_STEAM_APPID (480 is Valve's public test app,
## Spacewar, for a quick check) or the project setting steam/app_id, 0 until
## the store page exists. With no App ID, or Steam not running, everything here
## does nothing and the game plays the same: a Charter then sails over the
## local network instead (CrewNet), which is how two copies are tested on one
## machine.

static var up: bool = false
static var why: String = "not started"
static var app_id: int = 0


static func start() -> void:
	var env: String = OS.get_environment("STB_STEAM_APPID")
	app_id = int(env) if env.is_valid_int() else int(ProjectSettings.get_setting("steam/app_id", 0))
	if app_id <= 0:
		why = "no Steam App ID configured"
		return
	if not ClassDB.class_exists("Steam"):
		why = "GodotSteam isn't loaded"
		return
	var steam: Object = Engine.get_singleton("Steam")
	var r: Dictionary = steam.call("steamInitEx", app_id, true)
	if int(r.get("status", 1)) != 0:
		why = "Steam didn't start: %s" % r.get("verbal", "")
		return
	up = true
	why = ""


static func steam() -> Object:
	return Engine.get_singleton("Steam") if up else null


## The Charter this captain sails with (its name), for what friends see.
static var charter_name: String = ""


## WHAT FRIENDS SEE (rich presence; godot/steam/rich_presence.vdf is the
## English localization to upload in Steamworks): a token and its values.
static func presence(token: String, vars: Dictionary = {}) -> void:
	if not up:
		return
	for k: Variant in vars:
		steam().call("setRichPresence", str(k), str(vars[k]))
	steam().call("setRichPresence", "steam_display", token)


## Back on the water: with the Charter, or alone at sea.
static func presence_home() -> void:
	if charter_name != "":
		presence("#Charter", { "charter": charter_name })
	else:
		presence("#Sea")


## The lobby friends can join from their list (Join Game): "" when none.
static func joinable(lobby: int) -> void:
	if not up:
		return
	steam().call("setRichPresence", "connect", "+connect_lobby %d" % lobby if lobby != 0 else "")


## Who is playing: their Steam ID, or on the local network a key this machine
## keeps (a second copy on the same machine passes --as=<name> to be someone
## else).
static func player_key() -> String:
	if up:
		return str(steam().call("getSteamID"))
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--as="):
			return "local-" + a.trim_prefix("--as=")
	var k: String = Prefs.get_value("local_player_key", "")
	if k == "":
		k = "local-" + Crypto.new().generate_random_bytes(5).hex_encode()
		Prefs.set_value("local_player_key", k)
	return k


## The name a new captain is offered: the Steam name, cut to what a username
## allows (letters, digits and underscores, 3 to 20), or nothing.
static func suggested_name() -> String:
	if not up:
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("--as="):
				return a.trim_prefix("--as=")
		return ""
	var raw: String = str(steam().call("getPersonaName"))
	var out: String = ""
	for ch: String in raw:
		if (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch == "_":
			out += ch
	return out.left(20) if out.length() >= 3 else ""


## STEAM ACHIEVEMENTS (2026-10-04): every badge the port awards is a Steam
## achievement of the same API name (the badge id; godot/steam/achievements.csv
## is the list to enter in Steamworks, written by tools/steam_achievements.gd).
## Set for this machine's own captain as they are earned, and all of theirs
## again when the sea opens (one earned before Steam was up, or granted at a
## moment rather than by the sweep). Steam ignores one already set; an API name
## not yet entered in Steamworks is simply refused.
static func achieve(ids: Array) -> void:
	if not up or ids.is_empty():
		return
	var any: bool = false
	for id: Variant in ids:
		var s: String = str(id)
		if s.begins_with("color:") or s.begins_with("hat:"):
			continue
		var got: Dictionary = steam().call("getAchievement", s)
		if got.get("ret", false) and not got.get("achieved", false):
			steam().call("setAchievement", s)
			any = true
	if any:
		steam().call("storeStats")
