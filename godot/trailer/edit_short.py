# THE TRAILER, 90 seconds (Kong, 2026-12-30: the two minute one was too long for
# the page). The fights wait their turn (an early burst of one felt random, Kong); the badges,
# the level guide, the second catch and the skins page are in edit_long.py only.
# (shot, seconds in from its MARK, beats it runs, dissolve INTO it, brighter)
# A shot used twice is named "clip#2" the second time.
EDIT = [
    # One take: past an island, a catch, what it pays, what a level opens
    ("first", 0.3, None, 0, 1.25),
    ("q_abyss", 0.1, 14, 0.35, 1.2),        # off the hook and onto its page, one take
    # The fishing campaign: his two best lines, and a job done
    ("finn", 0.15, 8, 0.45, 1.0),
    ("finn_done", 0.2, 5, 0.35, 1.0),
    ("world", 0.9, 7, 0.45, 1.1),
    # Home, one take: paid for, raised to a Castle, along to your boat, the Locker
    ("hearth90", 0.38, 19, 0.45, 1.04),
    # The expedition campaign
    ("story", 0.8, 5, 0.45, 1.15),
    # The north's waters: one ship, one island passing (each clip picks up where the
    # last leaves off), and only the sea changes
    ("bay_green", 0.0, 2, 0.45, 1.05),
    ("bay_jade", 1.395, 2, 0.45, 1.1),
    ("bay_gold", 2.79, 2, 0.45, 1.1),
    ("bay_dark", 4.186, 2, 0.45, 1.35),
    ("krust", 1.4, 6, 0.45, 1.2),
    # A crew and a ship to answer him
    ("recruits", 11.85, 4, 0.45, 1.12),
    ("forge2", 0.30, 5, 0.35, 1.1),
    ("fit", 0.75, 5, 0.35, 1.12),
    # Night, and the raid
    ("dusk", 0.3, 3, 0.5, 1.2),
    ("line", 1.15, 5, 0.35, 1.3),        # aimed, on the bar: it lands, and hits
    ("chase_mako", 0.1, 2, 0, 1.2),   # Mako alone: not the strike close up (Kong)
    ("xfire", 0.8, 5, 0, 1.3),
    # The gauntlet, one run
    ("whirl", 1.6, 3, 0.4, 1.12),
    ("g_run", 7.25, 3, 0.35, 1.12),
    ("dive2", 0.3, 5, 0.35, 1.12),
    ("haul", 3.05, 3, 0.4, 1.15),
    ("sunset", 0.45, 9, 0.9, 1.08),
]
FIRST = 12
CLOSER = {}
# (words, the shot they come up on, seconds into it, seconds they stay)
CAPTIONS = [
    ("Fish the open sea.", "first", 1.4, 3.2),
    ("Fill the log.", "q_abyss", 4.0, 4.95, "menu"),
    ("Play through a fishing campaign.", "finn", 1.05, 4.45, "menu"),
    ("Explore a massive world.", "world", 1.2, 3.4),
    ("Sail it with friends.", "hearth90", 0.15, 1.85),
    ("Build a home worth sailing back to.", "hearth90", 2.25, 2.85, "menu"),
    ("Build a home worth sailing back to.", "hearth90", 4.6, 2.7),     # (and on, as the menu lifts)
    ("Collect boats, rods, hats and pets.", "hearth90", 10.0, 2.9, "menu"),
    ("Fight through an expedition campaign.", "story", 0.3, 2.9),
    ("Recruit new crew.", "recruits", 0.1, 2.3),
    ("Arm your ship.", "forge2", 0.3, 3.2),
    ("Take on raids solo or with friends.", "dusk", 0.2, 1.9),
    ("Dive into the gauntlet.", "whirl", 0.1, 1.8),
    ("Choose your powers.", "g_run", 0.0, 2.0),
    ("Go as far as you can for the best treasure...", "dive2", 1.35, 2.3),
    ("...or just go back to fishing.", "sunset", 0.6, 2.3),
]
MENUS = ["forge2", "g_run"]
TOP = ["recruits", "story"]
TITLE_AT = 3.1          # seconds into the last shot
