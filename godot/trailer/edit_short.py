# THE TRAILER, about 100 seconds (Kong, 2026-12-30: the two minute one was too long for
# the page). The fights wait their turn (an early burst of one felt random, Kong); the badges,
# the level guide, the second catch and the skins page are in edit_long.py only.
# (shot, seconds in from its MARK, beats it runs, dissolve INTO it, brighter)
# A shot used twice is named "clip#2" the second time.
# NO PAGE OF WORDS EVER FADES INTO ANOTHER SCENE (Kong: rough joins): every menu and
# talk shuts onto the water on screen first, and the dissolve is water to water.
EDIT = [
    # One take: past an island, a catch, what it pays, what a level opens
    ("first", 0.3, None, 0, 1.25),
    # Off the hook and onto its page, and the book shuts on her sailing up to Finn, by
    # day: one take (Kong: never back to the night she caught it in)
    ("q_abyss", 0.57, 22, 0.35, 1.12),
    # The fishing campaign: his two best lines, and a job done
    ("finn_done", 0.2, 6, 0.35, 1.0),
    ("world", 0.9, 7, 0.45, 1.1),
    # Home, one take: paid for, raised to a Castle, along to your boat, the Locker,
    # and everything there is to wear, fast (Kong)
    ("hearth90", 0.38, 25, 0.45, 1.04),     # (the outfits change on the quarter beat: keep the 0.38)
    # A crew and a ship for the north, all on one dark water
    ("muster", 0.2, 23, 0.45, 1.12),
    # The expedition campaign: Doby's scene lifts off the first of the north's waters,
    # and one ship sails on while only the sea changes (each clip picks up where the
    # last leaves off)
    ("story", 0.8, 8, 0.45, 1.12),
    ("bay_gold", 1.83, 2, 0.45, 1.1),        # (one more sea, and on: four took too long, Kong)
    ("krust", 1.4, 7, 0.45, 1.2),
    # The raid: straight into it with him, shot for shot (Kong), the same water and
    # both ships where his scene leaves them
    ("duel", 1.0, 9, 0.45, 1.2),
    ("chase_mako", 0.1, 2, 0, 1.2),   # Mako alone: not the strike close up (Kong)
    ("xfire", 0.8, 5, 0, 1.3),
    # The gauntlet, one run going down (Kong: the old clips felt "kinda random"): in with
    # the raid's own ship, a power picked, that power at work, then deeper and deeper. The
    # whirlpool covers the way in only, slowly (at every depth it was nauseating, Kong): that
    # cut is hard, on SHUT and OPEN (clips/*.log). Then the ship keeps its place and one
    # water dissolves into the next. What a run pays is left to be found: no chest, no words on treasure (Kong).
    ("whirl", 2.29, 3, 0, 1.12),
    ("g_run", 0.0, 5, 0, 1.12),
    ("g_5", 0.0, 1.5, 0.35, 1.12),
    ("g_15", 0.0, 1.5, 0.35, 1.12),
    ("g_25", 0.0, 3, 0.35, 1.12),
    ("sunset", 0.45, 10, 0.5, 1.08),
]
FIRST = 13
CLOSER = {}
# (words, the shot they come up on, seconds into it, seconds they stay)
CAPTIONS = [
    ("Fish the open sea.", "first", 1.4, 3.2),
    ("Fill the log.", "q_abyss", 4.0, 4.95, "menu"),
    ("Play through a fishing campaign.", "q_abyss", 11.5, 3.6, "menu"),
    ("Explore a massive world.", "world", 1.2, 3.4),
    ("Sail it with friends.", "hearth90", 0.15, 1.85),
    ("Build a home worth sailing back to.", "hearth90", 2.25, 2.85, "menu"),
    ("Build a home worth sailing back to.", "hearth90", 4.6, 2.7),     # (and on, as the menu lifts)
    ("Collect boats, rods, hats and pets.", "hearth90", 10.0, 6.5, "menu"),
    ("Recruit new crew.", "muster", 0.9, 3.9, "top"),
    ("Collect their skins.", "muster", 4.95, 2.9, "top"),
    ("Arm your ship.", "muster", 8.45, 2.85, (1466, 640)),      # beside the anvil: the foot is the items (Kong)
    ("Fight through an expedition campaign.", "story", 0.3, 2.9),
    ("Take on raids solo...", "duel", 2.3, 3.3),
    ("...or with friends.", "xfire", 0.9, 2.3),
    ("Dive into the gauntlet.", "whirl", 0.1, 1.8),
    ("Choose your powers.", "g_run", 0.3, 1.4, "menu"),
    ("See how deep you can go.", "g_5", 0.15, 3.1),
    ("Or just go back to fishing.", "sunset", 0.6, 2.3),
]
MENUS = []
TOP = ["story"]
NIGHT = ("krust", 0.0)   # where the music goes low, till the raid
TITLE_AT = 3.1          # seconds into the last shot
