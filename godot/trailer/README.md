# The gameplay trailer

A Steam trailer of about 100 seconds (and a two minute one), recorded from the real game and cut by script, so it can
be shot again whenever the game changes.

- `shots.py`: the shot list. Each shot is a `tests/shot.gd` mode, its settings and how
  long it runs. The shots are staged in `game/tests/trailer_film.gd` (the first
  trailer's, some still used, in `trailer_shots.gd`).
- `record.py`: records every shot (or the ones named), three at a time, at 1920x1080
  and 60fps, silent on the speakers. Clips land in `clips/`; where each starts, and the
  moments worth cutting on, go in `clips/marks.json`.
- `sheet.py`: a contact sheet of a clip, for checking a shot.
- `joins.py`: every join in the cut film, frame by frame, for finding rough ones.
- `edit_short.py`, `edit_long.py`: the two films: the order, how many beats each shot
  runs, and the words on screen.
- `cut.py`: puts one together. Every cut is on a beat of the theme.

To run, from this folder:

    python record.py              # all shots, about 5 minutes
    python record.py xfire home   # just these
    python sheet.py 0.5 xfire     # clips/sheet_xfire.jpg, a frame every half second
    python cut.py                 # roughcut.mp4, under a minute
    python cut.py trailer.mp4     # the finished file and its poster
    python cut.py long            # the two minute one (no longer kept up); never run both at once

`clips/` and the films are not committed (they are large).

Shots change by plain cuts; the fourth number in `EDIT` is the length of a dissolve, kept for a change of place or time of day.
