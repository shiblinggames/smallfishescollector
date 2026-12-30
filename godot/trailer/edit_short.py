# THE TRAILER, 90 seconds (Kong, 2026-12-30: the two minute one was too long for
# the page). A burst of fighting near the front, nothing shown twice; the badges,
# the level guide, the second catch and the skins page are in edit_long.py only.
# (shot, seconds in from its MARK, beats it runs, dissolve INTO it, brighter)
# A shot used twice is named "clip#2" the second time.
EDIT = [
    # One take: past an island, a catch, what it pays, what a level opens
    ("first", 0.3, None, 0, 1.25),
    # And there is this too: hard in and hard out, on the beat
    ("xfire_early", 0.95, 4, 0, 1.3),  # small ships: a Man-o-War is endgame (Kong)
    ("q_abyss", 0.1, 9, 0, 1.2),        # off the hook and onto its page, one take
    # The fishing campaign: his two best lines, and a job done
    ("finn", 0.25, 6, 0.35, 1.0),
    ("finn_done", 0.2, 5, 0.35, 1.0),
    ("world", 0.9, 7, 0.45, 1.1),
    ("mates", 0.8, 3, 0.45, 1.08),
    # Home, one take: paid for, raised to a Castle, along to your boat, the Locker
    ("hearth90", 0.51, 15, 0.35, 1.04),
    # The expedition campaign
    ("north2", 1.2, 3, 0.45, 1.22),
    ("story", 0.8, 5, 0.45, 1.15),
    ("krust", 1.4, 6, 0.45, 1.2),
    # A crew and a ship to answer him
    ("recruits", 11.85, 4, 0.45, 1.12),
    ("forge2", 0.30, 5, 0.35, 1.1),
    ("fit", 0.75, 5, 0.35, 1.12),
    # Night, and the raid
    ("dusk", 0.3, 3, 0.5, 1.2),
    ("line", 2.30, 4, 0.35, 1.3),
    ("chase_mako", 0.2, 7, 0, 1.2),
    # The gauntlet, one run
    ("whirl", 1.6, 3, 0.4, 1.12),
    ("g_run", 2.3, 3, 0.35, 1.12),
    ("g_run#2", 7.25, 3, 0.3, 1.12),
    ("dive2", 0.6, 6, 0.35, 1.12),
    ("haul", 3.05, 4, 0.4, 1.15),
    ("sunset", 0.45, 9, 0.9, 1.08),
]
FIRST = 12
CLOSER = {}
# (words, the shot they come up on, seconds into it, seconds they stay)
CAPTIONS = [
    ("Fish the open sea.", "first", 1.4, 3.2),
    ("Fill the log.", "q_abyss", 3.55, 3.2),
    ("Play through a fishing campaign.", "finn", 0.1, 4.6),
    ("Explore a massive world.", "world", 1.2, 3.4),
    ("Sail it with friends.", "mates", 0.1, 1.9),
    ("Build a home worth sailing back to.", "hearth90", 0.0, 2.45, "menu"),
    ("Build a home worth sailing back to.", "hearth90", 1.95, 2.9),     # (and on, as the menu lifts)
    ("Collect boats, rods, hats and pets.", "hearth90", 7.65, 2.75, "menu"),
    ("Fight through an expedition campaign.", "north2", 0.2, 1.9),
    ("Post a notice and see who answers.", "recruits", 0.1, 2.3),
    ("Arm your ship.", "forge2", 0.3, 3.2),
    ("Take on raids solo or with friends.", "dusk", 0.2, 1.9),
    ("Dive into the gauntlet.", "whirl", 0.1, 1.8),
    ("Win a fight.", "g_run", 0.2, 1.8),
    ("Take a power.", "g_run#2", 0.0, 2.0),
    ("Go as far as you can for the best treasure...", "dive2", 1.3, 2.9),
    ("...or just go back to fishing.", "sunset", 0.6, 2.3),
]
MENUS = ["finn", "q_abyss", "forge2", "g_run#2"]
TOP = ["recruits"]
TITLE_AT = 3.1          # seconds into the last shot
