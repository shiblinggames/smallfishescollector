# THE TRAILER'S SHOT LIST, the second trailer (Kong, 2026-12-30: "we can make a
# much much better trailer now"): things happening, never a menu standing still.
# Each shot: a name, the tests/shot.gd mode, its env, and how long it runs
# (MOVIE_S) from its MARK. record.py records them; cut.py cuts the film and lays
# the words on (CAPTIONS there), so a line can change without filming again.
# The shots are staged in game/tests/trailer_film.gd (the first trailer's, still
# usable, in trailer_shots.gd; its list is in git, 2026-10-05).
# Never in it: the six Ancients, Finn's turn, the last bosses (spoilers).


def T(clip, secs, t="0.9", **env):
    return (clip, "trailer", {"CLIP": clip, "SHOT_T": t, "MOVIE_S": str(secs), **env})


def named(name, shot):
    return (name, *shot[1:])


def dive(name, secs, **env):
    return (name, "dive", {"DIVE_STEP": "fight", "DIVE_WAIT": "480", "SHOT_F": "1", "MOVIE_S": str(secs), **env})


SHOTS = [
    # The sea, and a catch
    T("open", 6.5, "0.95", RIG="boat"),
    T("first", 7, "0.9", RIG="boat"),
    T("cast1", 6, "0.9"),
    named("lv30", T("lvup", 3, "0.9", LV="30")),
    T("ladder", 4, "0.9"),
    T("q_storm", 4.5, FILM_CLEAR=""),
    T("q_deep", 4.5, "0.28"),
    T("q_abyss", 19, "0.5"),
    # Friends ("landlord" and "landed", the group fish, are kept out of the cut:
    # a surprise, Kong)
    T("mates", 5.5, "0.92"),
    T("landlord", 14, "0.9"),
    T("landed", 6, "0.9"),
    # Home, and the forge
    T("raise", 3, "0.78"),
    T("home", 5, "0.78"),
    T("hearth", 1, "0.78"),
    T("hearth90", 1.6, "0.78"),
    T("forge2", 6.5),
    # Yours to collect
    T("wardrobe", 9),
    T("badges", 4.5),
    T("log", 4),
    T("crate", 6),
    T("treasure", 4),
    T("recruits", 9),
    T("skinreel", 8),
    T("fit", 3),
    # Ashore
    T("people", 6),
    named("den", ("den", "den", {"DEN_GAME": "slots", "DEN_PLAY": "1", "DEN_F": "1", "MOVIE_S": "5"})),
    named("rigging", ("rigging", "chartroom", {"CHART_TAB": "rigging", "CHART_PLAY": "set", "SHOT_F": "1", "MOVIE_S": "4"})),
    named("voyage", ("voyage", "voyages", {"VOY": "deep", "MOVIE_S": "4"})),
    named("tavern", ("tavern", "tavern", {"MOVIE_S": "4"})),
    # The North
    T("north2", 6, "0.9", FILM_TIER="3"),
    T("bay_green", 6.6, "0.9", FILM_TIER="4"),
    T("bay_jade", 6.6, "0.9", FILM_TIER="4"),
    T("bay_gold", 6.6, "0.9", FILM_TIER="4"),
    T("bay_dark", 6.6, "0.9", FILM_TIER="4"),
    T("camp", 6, "0.9", CAMP_AT="pete", SHIP_SKIN="golden_gauntlet_hull"),
    # The two campaigns, and the whole world
    T("finn", 1, "0.9"),
    T("finn_done", 1.8, "0.9"),
    T("chapter", 4, "0.9"),
    T("marlin", 4, "0.9"),
    T("world", 7, "0.92", RIG="boat"),
    T("story", 2.6, "0.9", FILM_TIER="4"),
    T("krust", 1.8, "0.28", FILM_TIER="5"),
    # Night, and the raid
    T("sunset", 12, "0.262"),
    T("dusk", 5, "0.27"),
    T("muster", 1, "0.9", FILM_TIER="4"),
    T("duel", 1, "0.28", RAID="captain_krust", FIGHT="6", FILM_TIER="5"),
    T("line", 6, "0.27", RAID="cartographer", FIGHT="4", FILM_TIER="5"),
    named("chase_doby", T("chase", 1, "0.27", SKIN="Doby_huntersbane.png", SLUG="doby_mick", SHIP_SKIN="golden_gauntlet_hull")),
    named("chase_mako", T("chase", 1, "0.27", SKIN="Mako_tempest.png", SLUG="mako", FILM_TIER="5")),
    T("xfire", 5, "0.27", RAID="captain_krust", FIGHT="6", FILM_TIER="5"),
    # The gauntlet
    # (one run, in the ship the raid was fought in)
    T("whirl", 0.5, "0.27", FILM_TIER="5"),
    T("g_run", 0.5, FILM_TIER="5"),
    named("g_5", T("g_deep", 0.5, FILM_TIER="5", DEPTH="5", PAY="2.9", LEAD="0.32", STAY="0.24", FOE="captain_krust:brute")),
    named("g_15", T("g_deep", 0.5, FILM_TIER="5", DEPTH="15", PAY="4.3", LEAD="0.32", STAY="0.24", FOE="cartographer:elite")),
    named("g_25", T("g_deep", 0.5, FILM_TIER="5", DEPTH="25", PAY="6.5", LEAD="0.07", STAY="0.02", FOE="tollmasters_cut:elite", LAST="1")),
    T("dive2", 8, SHIP_SKIN="golden_gauntlet_hull"),
    dive("g_krust", 3, ENTRY="krust", DIVE_DEPTH="15", SHIP_SKIN="golden_gauntlet_hull"),
    dive("g_spet", 3, ENTRY="spet", DIVE_DEPTH="35", SHIP_SKIN="golden_gauntlet_hull"),
    dive("g_admiral", 3, DIVE_V="don", ENTRY="admiral", DIVE_DEPTH="25", SHIP_SKIN="golden_gauntlet_hull"),
    T("fuse", 5, CV="perfect_storm", SHIP_SKIN="golden_gauntlet_hull"),
    ("haul", "dive", {"DIVE_STEP": "haul", "DIVE_WAIT": "480", "SHOT_F": "1", "CLEAR_FOES": "1", "HAUL_LOOT": "1", "HAUL_SHUT": "5.1", "MOVIE_S": "7", "SHIP_SKIN": "golden_gauntlet_hull"}),
    # Back to the water, and the name
    T("calm", 9, "0.27", REUSE="together"),
    T("night", 8, "0.5"),
]
# "calm" is the first trailer's "together" (the crew at their lines at sunset).
SHOTS = [(n, m, {**e, "CLIP": "together"}) if n == "calm" else (n, m, e) for n, m, e in SHOTS]
