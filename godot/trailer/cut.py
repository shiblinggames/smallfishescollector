# Cuts the trailer from the recorded clips (record.py, clips/marks.json).
#   python cut.py              -> roughcut.mp4 (quick, to look at)
#   python cut.py trailer.mp4  -> the finished file, slow and clean, and its poster
# Every cut falls ON A BEAT of the theme (86 bpm, clips/beats.json): a shot's
# length is counted in beats. Plain cuts, and a short
# dissolve only where the place or the day turns: painted transitions were tried
# and thrown out (Kong, 2026-12-30: distracting). The words are laid on here (CAPTIONS), so a line can
# change without filming again. The game's own sounds play under the music.
import json, pathlib, subprocess, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = pathlib.Path(__file__).resolve().parent
CLIPS, ART = HERE / "clips", HERE.parent / "game" / "art"
OUT = HERE / (sys.argv[1] if len(sys.argv) > 1 else "roughcut.mp4")
FINAL = OUT.name == "trailer.mp4"
marks = json.loads((CLIPS / "marks.json").read_text())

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
    ("finn", 0.25, 9, 0.35, 1.0),
    ("finn_done", 0.2, 5, 0.35, 1.0),
    # All of it, and who you sail it with (the group fish stays a surprise, Kong)
    ("world", 0.9, 8, 0.45, 1.1),
    ("mates", 0.8, 4, 0.45, 1.08),
    # Home, one take: paid for, raised to a Castle, along to your boat, the Locker
    ("hearth", 0.5, 18, 0.35, 1.04),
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
    ("line", 2.30, 4, 0.35, 1.3),
    ("chase_mako", 0.2, 7, 0, 1.2),
    ("xfire", 0.15, 5, 0, 1.3),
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
CLOSER = {"q_storm": 1.3}
# (words, the shot they come up on, seconds into it, seconds they stay)
CAPTIONS = [
    ("Fish the open sea.", "first", 1.4, 3.2),
    ("Level up. Unlock new gear and new waters.", "ladder", 0.1, 2.6),
    ("Play through a fishing campaign.", "finn", 0.1, 4.6),
    ("Fill the log.", "q_abyss", 3.55, 3.2),
    ("Earn every badge.", "badges", 0.1, 1.9),
    ("Explore a massive world.", "world", 1.4, 4.2),
    ("Sail it with friends.", "mates", 0.2, 2.4),
    ("Build a home worth sailing back to.", "hearth", 0.0, 2.45, "menu"),
    ("Build a home worth sailing back to.", "hearth", 1.95, 2.9),     # (and on, as the menu lifts)
    ("Collect boats, rods, hats and pets.", "hearth", 8.3, 4.1, "menu"),
    ("Fight through an expedition campaign.", "north2", 0.3, 2.5),
    ("Post a notice and see who answers.", "recruits", 0.1, 3.6),
    ("Arm your ship.", "forge2", 0.3, 3.2),
    ("Take on raids solo or with friends.", "dusk", 0.2, 1.9),
    ("Dive into the gauntlet.", "whirl", 0.1, 1.8),
    ("Win a fight.", "g_run", 0.3, 2.3),
    ("Take a power.", "g_run#2", 0.0, 2.0),
    ("Go as far as you can for the best treasure...", "dive2", 1.9, 3.4),
    ("...or just go back to fishing.", "sunset", 0.8, 2.9),
]
TITLE = ("SEAS THE BOOTY", "WISHLIST ON STEAM")
TITLE_AT = 4.1          # seconds into the last shot
SFX_DB = -5.0

BEATS = json.loads((CLIPS / "beats.json").read_text())["beats"]
cuts, k = [0.0], 0
for s in EDIT:
    k += FIRST if s[2] is None else s[2]
    cuts.append(BEATS[k])
TOTAL = cuts[-1]
AT = {s[0]: cuts[i] for i, s in enumerate(EDIT)}

# ── The words ────────────────────────────────────────────────────────────────
# Over a menu the foot goes nearly solid: the words never sit on its buttons.
MENUS = ["ladder", "finn", "q_abyss", "badges", "forge2", "g_run#2"]
# Said above the picture, where the foot has words of its own.
TOP = ["recruits"]
CREAM = (248, 236, 210)


def font(name, size):
    return ImageFont.truetype(str(ART / "fonts" / name), size)


def words(lines, y, path, shade):
    im = Image.new("RGBA", (1920, 1080), (0, 0, 0, 0))
    if shade in ["foot", "menu"]:          # a soft dark band along the foot
        a = Image.new("L", (1, 1080), 0)
        for j in range(1080):
            if shade == "menu":
                a.putpixel((0, j), int(244 * min(1.0, max(0.0, (j - 790) / 110)) ** 1.3))
                continue
            u = max(0.0, (j - 700) / 380)
            a.putpixel((0, j), int(185 * min(1.0, u * 1.25) ** 1.4))
        im.putalpha(a.resize((1920, 1080)))
    elif shade == "all":         # the whole picture down a little
        im = Image.new("RGBA", (1920, 1080), (4, 14, 22, 120))
    glow = Image.new("RGBA", im.size, (0, 0, 0, 0))
    ink = Image.new("RGBA", im.size, (0, 0, 0, 0))
    dg, di = ImageDraw.Draw(glow), ImageDraw.Draw(ink)
    for text, f, track in lines:
        w = sum(f.getlength(c) + track for c in text) - track if track else f.getlength(text)
        x = 960 - w / 2
        for c in (text if track else [text]):
            dg.text((x, y + 3), c, font=f, fill=(0, 0, 0, 200))
            di.text((x, y), c, font=f, fill=CREAM + (255,))
            x += f.getlength(c) + track
        y += f.size * 1.45
    im.alpha_composite(glow.filter(ImageFilter.GaussianBlur(7)))
    im.alpha_composite(ink)
    im.save(path)


laid = []
for i, (text, shot, at, stay, *own) in enumerate(CAPTIONS):
    words([(text, font("Sansita-ExtraBold.ttf", 62), 0)], 130 if shot in TOP else 918, CLIPS / f"cap{i}.png", "bare" if shot in TOP else "menu" if own or shot in MENUS else "foot")
    if shot in MENUS:            # on from cut to cut, or the buttons blink through
        last = max(j for j, s in enumerate(EDIT) if shot in (s[0], s[0].split("#")[0]))
        at = at if at > 1.0 else 0.0            # or on with the page that opens
        stay = cuts[last + 1] - AT[shot] - at
    laid.append((CLIPS / f"cap{i}.png", AT[shot] + at, stay, bool(own) or shot in MENUS))
words([(TITLE[0], font("cinzel-latin-700-normal.woff2", 124), 12), (TITLE[1], font("AlegreyaSans-ExtraBold.ttf", 34), 8)], 96, CLIPS / "cap_title.png", "all")
laid.append((CLIPS / "cap_title.png", AT["sunset"] + TITLE_AT, TOTAL - AT["sunset"] - TITLE_AT + 1.0, False))

# ── The picture and the game's sounds ────────────────────────────────────────
inputs, fc = [], ""
for i, (name, off, _b, dis, g) in enumerate(EDIT):
    name = name.split("#")[0]
    m = marks[name]
    nxt = EDIT[i + 1][3] if i + 1 < len(EDIT) else 0
    # A dissolve sits across its cut: half of it borrowed on each side.
    lead = min(dis / 2, m["start"] + off)
    a = m["start"] + off - lead
    n = round((cuts[i + 1] + nxt / 2) * 60) - round((cuts[i] - dis / 2) * 60)
    room = m["start"] + m["dur"] - a
    if n / 60 > room + 0.02:
        print(f"  {name}: wants {n / 60:.2f}s, holds {room:.2f}s")
    k = CLOSER.get(name, 1)
    near = f"crop=iw/{k}:ih/{k}:(iw-ow)/2:0," if k != 1 else ""
    inputs += ["-ss", f"{a:.4f}", "-t", f"{n / 60 + 0.1:.4f}", "-i", str(CLIPS / f"{name}.avi")]
    fc += (f"[{i}:v]fps=60,trim=end_frame={n},setpts=PTS-STARTPTS,tpad=stop_mode=clone:stop_duration=1,trim=end_frame={n},"
           f"{near}scale=1920:1080:flags=lanczos,setsar=1,eq=gamma={g}:contrast=1.05:saturation=1.1,format=yuv420p,settb=1/60[v{i}];"
           f"[{i}:a]aresample=48000,atrim=end={n / 60:.4f},asetpts=PTS-STARTPTS,apad=whole_dur={n / 60:.4f},"
           f"afade=t=in:d={max(0.05, dis):.2f},afade=t=out:st={n / 60 - max(0.1, nxt):.4f}:d={max(0.1, nxt):.2f},"
           f"adelay={round((cuts[i] - dis / 2) * 1000) if i else 0}:all=1[a{i}];")
cur, length = "v0", round((cuts[1] + EDIT[1][3] / 2) * 60)
for i in range(1, len(EDIT)):
    dis, nxt = EDIT[i][3], (EDIT[i + 1][3] if i + 1 < len(EDIT) else 0)
    if dis:
        fc += f"[{cur}][v{i}]xfade=transition=fade:duration={dis}:offset={length / 60 - dis:.4f},settb=1/60[x{i}];"
    else:
        fc += f"[{cur}][v{i}]concat=n=2:v=1:a=0,settb=1/60[x{i}];"
    cur, length = f"x{i}", round((cuts[i + 1] + nxt / 2) * 60)
n = NIN = len(EDIT)
for j, (path, at, stay, hard) in enumerate(laid):
    inputs += ["-loop", "1", "-framerate", "60", "-t", f"{stay:.3f}", "-i", str(path)]
    gone = 0.15 if hard else 0.45
    out = "" if path.name == "cap_title.png" else f",fade=t=out:st={stay - gone:.3f}:d={gone}:alpha=1"
    fc += (f"[{NIN + j}:v]format=rgba,fade=t=in:d={0.12 if hard else 0.45}:alpha=1{out},setpts=PTS-STARTPTS+{at:.4f}/TB[c{j}];"
           f"[{cur}][c{j}]overlay=eof_action=pass:format=auto[o{j}];")
    cur = f"o{j}"
fc += f"[{cur}]vignette=angle=PI/8,fade=t=in:d=0.5,fade=t=out:st={TOTAL - 0.9:.3f}:d=0.9,format=yuv420p[vout];"

# ── The music ────────────────────────────────────────────────────────────────
# The theme from its first note to the sunset; low as night falls, back in full
# on the first broadside. Under the sunset, the theme's own last bars.
q = NIN + len(laid)
inputs += ["-i", str(ART / "fishingsoundtrack.ogg"), "-i", str(ART / "fishingperfect.mp3")]
night, raid, sun = AT["dusk"], AT["line"], AT["sunset"]
last = min(BEATS, key=lambda b: abs(b - (BEATS[-1] - (TOTAL - sun))))
fc += (f"[{q}:a]aresample=48000,asplit=2[m1][m2];"
       f"[m1]atrim=end={sun + 0.5:.3f},volume='if(between(t,{night:.3f},{raid:.3f}),max(0.25,1-(t-{night:.3f})*1.6),1)':eval=frame,afade=t=out:st={sun - 0.5:.3f}:d=1[th1];"
       f"[m2]atrim=start={last - 0.5:.3f},asetpts=PTS-STARTPTS,afade=t=in:d=1,volume=3dB,adelay={round((sun - 0.5) * 1000)}:all=1[th2];"
       f"[th1][th2]amix=inputs=2:normalize=0:duration=longest[score];"
       + "".join(f"[a{i}]" for i in range(n)) + f"amix=inputs={n}:normalize=0:duration=longest,volume={SFX_DB}dB,asplit=2[sfx][key];"
       f"[score][key]sidechaincompress=threshold=0.05:ratio=3:attack=12:release=300[ducked];"
       f"[{q + 1}:a]aresample=48000,volume=-5dB,adelay={round((sun + TITLE_AT + 0.1) * 1000)}:all=1[sting];"
       f"[ducked][sfx][sting]amix=inputs=3:normalize=0:duration=longest,atrim=end={TOTAL:.3f},afade=t=out:st={TOTAL - 2.2:.3f}:d=2.2,"
       f"alimiter=limit=0.89,loudnorm=I=-14:TP=-1.5:LRA=11[aout]")

enc = ["-preset", "slow", "-crf", "16"] if FINAL else ["-preset", "veryfast", "-crf", "22"]
r = subprocess.run(["ffmpeg", "-y", "-v", "error", *inputs, "-filter_complex", fc, "-map", "[vout]", "-map", "[aout]", "-t", f"{TOTAL:.3f}",
                    "-c:v", "libx264", *enc, "-profile:v", "high", "-pix_fmt", "yuv420p", "-r", "60",
                    "-c:a", "aac", "-b:a", "320k", "-ar", "48000", "-movflags", "+faststart", str(OUT)], capture_output=True, text=True)
if r.returncode:
    print(r.stderr[-3000:])
    raise SystemExit(1)
if FINAL:
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-ss", f"{AT['first'] + 1.2:.2f}", "-i", str(OUT), "-frames:v", "1", "-q:v", "2", str(HERE / "trailer-poster.jpg")])
print(f"{OUT.name}  {TOTAL:.1f}s")
for s, c in zip(EDIT, cuts):
    print(f"  {c:6.2f}  {s[0]}")
