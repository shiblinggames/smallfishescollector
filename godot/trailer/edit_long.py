# THE LONG TRAILER, two minutes (Kong's sixth pass): a second video for the page.
# (shot, seconds in from its MARK, beats it runs, dissolve INTO it, brighter)
# A shot used twice is named "clip#2" the second time.
EDIT = [
    # Past an island and the line goes out, one take: what comes up, what
    # it pays, and what a level opens
    ("first", 0.3, None, 0, 1.25),
    ("ladder", 0.3, 4, 0.35, 1.0),
    ("q_storm", 0.5, 7, 0.35, 1.12),
    ("q_abyss", 0.1, 10, 0.35, 1.2),    # off the hook and onto its page, one take
    ("badges", 0.6, 3, 0.3, 1.0),
    # The fishing campaign: he talks, he sets a job, it is done
    ("finn", 0.15, 10, 0.45, 1.0),
    ("finn_done", 0.2, 5, 0.35, 1.0),
    # All of it, and who you sail it with (the group fish stays a surprise, Kong)
    ("world", 0.9, 8, 0.45, 1.1),
    ("mates", 0.8, 4, 0.45, 1.08),
    # Home, one take: paid for, raised to a Castle, along to your boat, the Locker
    ("hearth", 0.0, 19, 0.45, 1.04),
    # The expedition campaign
    ("north2", 1.2, 4, 0.45, 1.22),
    ("story", 0.8, 6, 0.45, 1.15),
    ("krust", 1.4, 6, 0.45, 1.2),
    # A crew and a ship to answer him
    ("recruits", 8.05, 2, 0.45, 1.12),
    ("recruits#2", 11.85, 4, 0.3, 1.12),
    ("skinreel", 2.95, 3, 0.3, 1.1),
    ("forge2", 0.30, 6, 0.35, 1.1),
    ("fit", 0.75, 6, 0.35, 1.12),
    # Night, and the raid: hard cuts, on the blows
    ("dusk", 0.3, 3, 0.5, 1.2),
    ("line", 1.15, 5, 0.35, 1.3),        # aimed, on the bar: it lands, and hits
    ("chase_mako", 0.2, 7, 0, 1.2),
    ("xfire", 0.8, 5, 0, 1.3),
    # The gauntlet, one run
    ("whirl", 1.6, 3, 0.4, 1.12),
    ("g_run", 2.1, 4, 0.35, 1.12),      # the shot lands, she sinks
    ("g_run#2", 7.25, 3, 0.3, 1.12),    # and a power for it
    ("dive2", 0.1, 8, 0.35, 1.12),      # bank it or dive: down she goes
    ("haul", 3.05, 4, 0.4, 1.15),
    ("sunset", 0.45, 11, 0.9, 1.08),
]
FIRST = 13
# Shots brought closer, held at the top middle (the level bar stays in).
CLOSER = {"q_storm": (1.3, 0.5, 0)}
# (words, the shot they come up on, seconds into it, seconds they stay)
CAPTIONS = [
    ("Fish the open sea.", "first", 1.4, 3.2),
    ("Level up. Unlock new gear and new waters.", "ladder", 0.1, 2.6),
    ("Play through a fishing campaign.", "finn", 1.05, 5.85, "menu"),
    ("Fill the log.", "q_abyss", 3.5, 2.45, "menu"),
    ("Earn every badge.", "badges", 0.1, 1.9),
    ("Explore a massive world.", "world", 1.4, 4.2),
    ("Sail it with friends.", "mates", 0.2, 2.4),
    ("Build a home worth sailing back to.", "hearth", 0.95, 2.95, "menu"),
    ("Build a home worth sailing back to.", "hearth", 3.4, 2.7),     # (and on, as the menu lifts)
    ("Collect boats, rods, hats and pets.", "hearth", 9.5, 3.6, "menu"),
    ("Fight through an expedition campaign.", "north2", 0.3, 2.5),
    ("Recruit new crew.", "recruits", 0.1, 3.6),
    ("Arm your ship.", "forge2", 0.3, 3.2),
    ("Take on raids solo or with friends.", "dusk", 0.2, 1.9),
    ("Dive into the gauntlet.", "whirl", 0.1, 1.8),
    ("Win a fight.", "g_run", 0.3, 2.3),
    ("Take a power.", "g_run#2", 0.0, 2.0),
    ("Go as far as you can for the best treasure...", "dive2", 1.9, 3.4),
    ("...or just go back to fishing.", "sunset", 0.8, 2.9),
]
MENUS = ["ladder", "badges", "forge2", "g_run#2"]
TOP = ["recruits"]
TITLE_AT = 4.1          # seconds into the last shot
NIGHT = ("dusk", 0)     # where the music goes low
