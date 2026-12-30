# Cuts the trailer from the recorded clips (record.py, clips/marks.json).
#   python cut.py              -> roughcut.mp4 (quick, to look at)
#   python cut.py trailer.mp4  -> the finished file, slow and clean, and its poster
# Every cut falls ON A BEAT of the theme (86 bpm, clips/beats.json): a shot's
# length is counted in beats. How one shot becomes the next is trans.py's (a wave,
# the dial's ring, mist, a page ...); 0 is a plain cut. The words are laid on here (CAPTIONS), so a line can
# change without filming again. The game's own sounds play under the music.
import concurrent.futures, json, pathlib, subprocess, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = pathlib.Path(__file__).resolve().parent
CLIPS, ART = HERE / "clips", HERE.parent / "game" / "art"
OUT = HERE / (sys.argv[1] if len(sys.argv) > 1 else "roughcut.mp4")
FINAL = OUT.name == "trailer.mp4"
marks = json.loads((CLIPS / "marks.json").read_text())

# (shot, seconds in from its MARK, beats it runs, the transition INTO it and its
# seconds, brighter)
# A shot used twice is named "clip#2" the second time.
EDIT = [
    ("open", 0.6, None, 0, 1.18),       # runs from nought to the sixth beat
    ("cast1", 0.15, 6, ("wave r", 0.5), 1.08),
    ("q_storm", 0.80, 3, ("iris 0.5,0.46", 0.5), 1.12),
    ("q_abyss", 0.10, 3, ("iris 0.5,0.46", 0.4), 1.35),
    # The south's story: Finn and his jobs
    ("finn", 0.55, 4, ("wash", 0.5), 1.0),
    ("finn#2", 6.60, 4, 0, 1.0),
    ("finn_done", 0.15, 3, ("page l", 0.35), 1.0),
    ("marlin", 0.65, 3, ("wave u", 0.45), 1.25),
    ("log", 0.9, 3, ("page r", 0.4), 1.0),
    ("badges", 0.6, 3, ("page r", 0.35), 1.0),
    # All of it, and who you sail it with (the group fish stays a surprise, Kong)
    ("world", 0.15, 8, ("iris 0.5,0.46", 0.5), 1.1),
    ("mates", 0.80, 5, ("dive 0.5,0.52", 0.55), 1.08),
    ("treasure", 0.70, 3, ("wave u", 0.45), 1.12),
    ("tavern", 0.3, 2, ("page r", 0.35), 1.12),
    ("rigging", 0.1, 2, ("page r", 0.35), 1.12),
    ("voyage", 0.3, 2, ("page r", 0.35), 1.08),
    # Home, and what is yours
    ("home", 0.0, 6, ("wave r", 0.5), 1.06),   # its houses land on its own beats
    ("wardrobe", 0.40, 3, ("page r", 0.4), 1.0),
    ("wardrobe#2", 5.05, 3, 0, 1.0),
    # The North's story
    ("north2", 1.00, 5, ("mist", 0.8), 1.22),
    ("camp", 0.60, 3, ("fade", 0.4), 1.3),
    ("story", 0.35, 7, ("mist", 0.7), 1.15),
    ("krust", 1.0, 7, ("mist", 0.7), 1.2),
    # A crew and a ship to answer him
    ("recruits", 8.05, 2, ("wash", 0.45), 1.12),
    ("recruits#2", 11.65, 5, 0, 1.12),
    ("skinreel", 2.95, 4, ("page r", 0.35), 1.1),
    ("forge2", 0.30, 6, ("ember", 0.55), 1.1),
    ("fit", 0.55, 7, ("iris 0.29,0.24", 0.45), 1.12),
    # Night, and the raid
    ("dusk", 0.0, 4, ("wave r", 0.6), 1.2),
    ("line", 2.30, 5, ("smoke", 0.6), 1.3),
    ("chase_mako", 0.20, 8, ("bolt", 0.45), 1.2),
    ("xfire", 0.15, 6, ("smoke", 0.55), 1.3),
    # The gauntlet
    ("dive2", 1.00, 6, ("wave u", 0.6), 1.12),
    ("fuse", 0.35, 6, ("dive 0.5,0.5", 0.45), 1.12),
    ("haul", 3.05, 4, ("fade", 0.4), 1.15),
    ("sunset", 0.45, 12, ("wave r", 0.9), 1.08),
]
FIRST = 6
# (words, the shot they come up on, seconds into it, seconds they stay)
CAPTIONS = [
    ("Fish the open sea.", "cast1", 0.25, 3.5),
    ("Follow Finn's story in the south.", "finn", 0.1, 4.6),
    ("Fill the log.", "log", 0.1, 1.9),
    ("Earn every badge.", "badges", 0.1, 1.9),
    ("Explore a massive world.", "world", 0.9, 4.2),
    ("Sail it with friends.", "mates", 0.4, 2.7),
    ("Hunt buried treasure.", "treasure", 0.1, 1.9),
    ("Build a home worth sailing back to.", "home", 0.3, 3.6),
    ("Collect boats, rods, hats and pets.", "wardrobe", 0.2, 4.4),
    ("Fight through another story up north.", "north2", 0.5, 4.4),
    ("Post a notice and see who answers.", "recruits", 0.25, 3.6),
    ("Arm your ship.", "forge2", 0.3, 3.2),
    ("Take on raids solo or with friends.", "dusk", 0.3, 2.3),
    ("Go as far as you can for the best treasure...", "dive2", 0.4, 3.5),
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

def half(i):
    """Frames of the transition INTO shot i on each side of its cut."""
    return round(EDIT[i][3][1] * 30) if i < len(EDIT) and EDIT[i][3] else 0


# ── The words ────────────────────────────────────────────────────────────────
# Over a menu the foot goes nearly solid: the words never sit on its buttons.
MENUS = ["finn", "log", "badges", "treasure", "wardrobe", "forge2"]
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
for i, (text, shot, at, stay) in enumerate(CAPTIONS):
    words([(text, font("Sansita-ExtraBold.ttf", 62), 0)], 130 if shot in TOP else 918, CLIPS / f"cap{i}.png", "bare" if shot in TOP else "menu" if shot in MENUS else "foot")
    if shot in MENUS:            # on from cut to cut, or the buttons blink through
        last = max(j for j, s in enumerate(EDIT) if s[0].split("#")[0] == shot)
        at, stay = 0.0, cuts[last + 1] - AT[shot] - half(last + 1) / 120
    laid.append((CLIPS / f"cap{i}.png", AT[shot] + at, stay, shot in MENUS))
words([(TITLE[0], font("cinzel-latin-700-normal.woff2", 124), 12), (TITLE[1], font("AlegreyaSans-ExtraBold.ttf", 34), 8)], 96, CLIPS / "cap_title.png", "all")
laid.append((CLIPS / "cap_title.png", AT["sunset"] + TITLE_AT, TOTAL - AT["sunset"] - TITLE_AT + 1.0, False))

# ── The picture and the game's sounds ────────────────────────────────────────
# Each shot's own frames in the cut (`body`), and between two shots a short clip
# of its own painted by trans.py, half each side of the beat.
def grade(g):
    return f"fps=60,scale=1920:1080,eq=gamma={g}:contrast=1.05:saturation=1.1,format=yuv420p"


def job(i):
    """All a transition is made of, for trans.paint (made again only when one of these changes)."""
    h, length = half(i), round(cuts[i] * 60) - round(cuts[i - 1] * 60)
    side = lambda j, first: (str(CLIPS / f"{EDIT[j][0].split('#')[0]}.avi"), marks[EDIT[j][0].split("#")[0]]["start"] + EDIT[j][1] + first / 60, grade(EDIT[j][4]))
    return EDIT[i][3][0], side(i - 1, length - h), side(i, -h), 2 * h, str(CLIPS / f"trans{i}.mkv")


with concurrent.futures.ThreadPoolExecutor(8) as ex:
    list(ex.map(lambda j: subprocess.run([sys.executable, str(HERE / "trans.py"), json.dumps(j)], check=True), [job(i) for i in range(1, len(EDIT)) if half(i)]))
inputs, fc, parts = [], "", []
for i, (name, off, _b, tr, g) in enumerate(EDIT):
    name = name.split("#")[0]
    m = marks[name]
    h, nxt = half(i), half(i + 1)
    start, end = round(cuts[i] * 60), round(cuts[i + 1] * 60)
    n = end - start - h - nxt                       # the shot's own frames
    lead = min(h / 60, m["start"] + off)            # its sound starts under the transition
    a = m["start"] + off - lead
    long = (end - start + nxt) / 60 + lead
    room = m["start"] + m["dur"] - a
    if long > room + 0.02:
        print(f"  {name}: wants {long:.2f}s, holds {room:.2f}s")
    inputs += ["-ss", f"{a:.4f}", "-t", f"{long + 0.1:.4f}", "-i", str(CLIPS / f"{name}.avi")]
    skip = round(lead * 60) + h
    fc += (f"[{i}:v]{grade(g)},tpad=stop_mode=clone:stop_duration=1,trim=start_frame={skip}:end_frame={skip + n},setpts=PTS-STARTPTS,settb=1/60[v{i}];"
           f"[{i}:a]aresample=48000,atrim=end={long:.4f},asetpts=PTS-STARTPTS,apad=whole_dur={long:.4f},"
           f"afade=t=in:d={max(0.04, lead * 2):.3f},afade=t=out:st={long - max(0.06, nxt / 30):.4f}:d={max(0.06, nxt / 30):.3f},"
           f"adelay={round((start / 60 - lead) * 1000)}:all=1[a{i}];")
for i in range(len(EDIT)):
    if half(i):
        k = sum(1 for x in inputs if x == "-i")
        inputs += ["-i", str(CLIPS / f"trans{i}.mkv")]
        fc += f"[{k}:v]fps=60,trim=end_frame={2 * half(i)},setpts=PTS-STARTPTS,format=yuv420p,setsar=1,settb=1/60[t{i}];"
        parts.append(f"[t{i}]")
    parts.append(f"[v{i}]")
fc = fc.replace("format=yuv420p,tpad", "format=yuv420p,setsar=1,tpad")
fc += "".join(parts) + f"concat=n={len(parts)}:v=1:a=0,settb=1/60[film];"
cur, NIN = "film", sum(1 for x in inputs if x == "-i")
n = len(EDIT)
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
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-ss", f"{AT['open'] + 0.8:.2f}", "-i", str(OUT), "-frames:v", "1", "-q:v", "2", str(HERE / "trailer-poster.jpg")])
print(f"{OUT.name}  {TOTAL:.1f}s")
for s, c in zip(EDIT, cuts):
    print(f"  {c:6.2f}  {s[0]}")
