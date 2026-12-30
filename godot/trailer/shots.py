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
    T("open", 6, "0.86", RIG="boat"),
    T("cast1", 9, "0.9"),
    T("q_storm", 4.5, FILM_CLEAR=""),
    T("q_deep", 4.5, "0.28"),
    T("q_abyss", 4.5, "0.5"),
    # Friends
    T("mates", 5.5, "0.92"),
    T("landlord", 14, "0.9"),
    T("landed", 6, "0.9"),
    # Home, and the forge
    T("home", 9.5, "0.78"),
    T("forge2", 6.5),
    # Night, and the raid
    T("sunset", 12, "0.262"),
    T("dusk", 5, "0.27"),
    T("line", 6, "0.27", RAID="cartographer", FIGHT="4", SHIP_SKIN="golden_gauntlet_hull"),
    named("chase_kraken", T("chase", 8, "0.27", SKIN="Dole_krakenhunter.png", CLS="leviathan", SHIP_SKIN="golden_gauntlet_hull")),
    named("chase_galaxy", T("chase", 8, "0.27", SKIN="Catfish_galaxy.png", CLS="leviathan", SHIP_SKIN="golden_gauntlet_hull")),
    T("xfire", 5, "0.27", RAID="captain_krust", FIGHT="6", SHIP_SKIN="golden_gauntlet_hull"),
    # The gauntlet
    T("dive2", 8, SHIP_SKIN="golden_gauntlet_hull"),
    dive("g_krust", 3, ENTRY="krust", DIVE_DEPTH="15", SHIP_SKIN="golden_gauntlet_hull"),
    dive("g_spet", 3, ENTRY="spet", DIVE_DEPTH="35", SHIP_SKIN="golden_gauntlet_hull"),
    dive("g_admiral", 3, DIVE_V="don", ENTRY="admiral", DIVE_DEPTH="25", SHIP_SKIN="golden_gauntlet_hull"),
    T("fuse", 5, CV="perfect_storm", SHIP_SKIN="golden_gauntlet_hull"),
    ("haul", "dive", {"DIVE_STEP": "haul", "DIVE_WAIT": "480", "SHOT_F": "1", "CLEAR_FOES": "1", "HAUL_LOOT": "1", "MOVIE_S": "6.5", "SHIP_SKIN": "golden_gauntlet_hull"}),
    # Back to the water, and the name
    T("calm", 9, "0.27", REUSE="together"),
    T("night", 8, "0.5"),
]
# "calm" is the first trailer's "together" (the crew at their lines at sunset).
SHOTS = [(n, m, {**e, "CLIP": "together"}) if n == "calm" else (n, m, e) for n, m, e in SHOTS]
