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
    ("q_abyss", 0.1, 14, 0.35, 1.2),        # off the hook and onto its page, one take
    # The fishing campaign: his two best lines, and a job done
    ("finn", 0.15, 8, 0.45, 1.0),
    ("finn_done", 0.2, 6, 0.35, 1.0),
    ("world", 0.9, 7, 0.45, 1.1),
    # Home, one take: paid for, raised to a Castle, along to your boat, the Locker,
    # and everything there is to wear, fast (Kong)
    ("hearth90", 0.38, 26, 0.45, 1.04),     # (the outfits change on the quarter beat: keep the 0.38)
    # The expedition campaign: Doby's scene lifts off the first of the north's waters,
    # and one ship sails on while only the sea changes (each clip picks up where the
    # last leaves off)
    ("story", 0.8, 8, 0.45, 1.12),
    ("bay_jade", 1.83, 2, 0.45, 1.1),
    ("bay_gold", 3.225, 2, 0.45, 1.1),
    ("bay_dark", 4.62, 2, 0.45, 1.35),
    ("krust", 1.4, 7, 0.45, 1.2),
    # A crew and a ship to answer him, one take, and on into the night
    ("muster", 0.15, 20, 0.45, 1.12),
    # The raid
    ("line", 1.07, 5, 0.35, 1.3),        # aimed, on the bar: it lands, and hits
    ("chase_mako", 0.1, 2, 0, 1.2),   # Mako alone: not the strike close up (Kong)
    ("xfire", 0.8, 5, 0, 1.3),
    # The gauntlet, one run
    # (joined through the dark, going down and coming home: never one ship over another, Kong)
    ("whirl", 2.42, 3, 0, 1.12),
    ("g_run", 7.08, 5, 0.3, 1.12),
    ("g_run#2", 25.56, 9, 0, 1.15),
    ("sunset", 0.45, 10, 0.5, 1.08),
]
FIRST = 13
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
    ("Collect boats, rods, hats and pets.", "hearth90", 10.0, 4.45, "menu"),
    ("Collect boats, rods, hats and pets.", "hearth90", 14.6, 3.2),     # (and on, close up)
    ("Fight through an expedition campaign.", "story", 0.3, 2.9),
    ("Recruit new crew.", "muster", 0.75, 2.85, "top"),
    ("Arm your ship.", "muster", 4.35, 2.95, "menu"),
    ("Take on raids solo or with friends.", "muster", 12.0, 1.85),
    ("Dive into the gauntlet.", "whirl", 0.1, 1.8),
    ("Choose your powers.", "g_run", 0.4, 2.1, "menu"),
    ("Go as far as you can for the best treasure...", "g_run#2", 0.6, 4.6, "menu"),
    ("...or just go back to fishing.", "sunset", 0.6, 2.3),
]
MENUS = []
TOP = ["story"]
NIGHT = ("muster", 11.95)   # where the music goes low, till the raid
TITLE_AT = 3.1          # seconds into the last shot
