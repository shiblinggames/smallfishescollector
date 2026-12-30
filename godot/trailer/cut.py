# Cuts the trailer from the recorded clips (record.py, clips/marks.json).
#   python cut.py              -> roughcut.mp4 (quick, to look at)
#   python cut.py trailer.mp4  -> the finished file, slow and clean, and its poster
# Every cut falls ON A BEAT of the theme (86 bpm, clips/beats.json): a shot's
# length is counted in beats. Hard cuts, but for a few dissolves where the
# day or the place turns. The words are laid on here (CAPTIONS), so a line can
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
    ("open", 0.6, None, 0, 1.18),       # runs from nought to the sixth beat
    ("cast1", 0.15, 6, 0, 1.08),
    ("q_deep", 0.0, 3, 0, 1.18),
    ("q_storm", 0.80, 3, 0, 1.12),
    ("q_abyss", 0.10, 3, 0, 1.35),
    ("log", 0.9, 3, 0, 1.0),
    ("badges", 0.6, 3, 0, 1.0),
    # Friends, and what there is to do (the group fish stays a surprise, Kong)
    ("mates", 0.80, 6, 0, 1.08),
    ("treasure", 0.70, 3, 0, 1.12),
    ("tavern", 0.3, 2, 0, 1.12),
    ("rigging", 0.0, 2, 0, 1.12),
    ("voyage", 0.3, 2, 0, 1.08),
    # Home, and what is yours
    ("home", 0.0, 6, 0, 1.06),          # its houses land on its own beats
    ("wardrobe", 0.40, 3, 0, 1.0),
    ("wardrobe#2", 5.05, 4, 0, 1.0),
    # The North
    ("north2", 1.00, 6, 0.3, 1.22),
    ("camp", 0.30, 5, 0, 1.3),
    ("recruits", 8.05, 2, 0, 1.12),
    ("recruits#2", 11.65, 5, 0, 1.12),
    ("skinreel", 2.95, 5, 0, 1.1),
    ("forge2", 0.30, 6, 0, 1.1),
    ("fit", 0.55, 7, 0, 1.12),
    # Night, and the raid
    ("dusk", 0.0, 4, 0.5, 1.2),
    ("line", 2.30, 5, 0, 1.3),
    ("chase_mako", 0.20, 8, 0, 1.2),
    ("xfire", 0.15, 7, 0, 1.3),
    # The gauntlet
    ("dive2", 1.00, 6, 0.3, 1.12),
    ("fuse", 0.35, 6, 0, 1.12),
    ("haul", 3.05, 4, 0.3, 1.15),
    ("sunset", 0.45, 14, 0.9, 1.08),
]
FIRST = 6
# (words, the shot they come up on, seconds into it, seconds they stay)
CAPTIONS = [
    ("Fish the open sea.", "cast1", 0.15, 3.6),
    ("Fill the log.", "log", 0.1, 1.9),
    ("Earn every badge.", "badges", 0.1, 1.9),
    ("Sail a world with friends.", "mates", 0.3, 3.0),
    ("Hunt buried treasure.", "treasure", 0.1, 1.9),
    ("Build a home worth sailing back to.", "home", 0.3, 3.6),
    ("Collect boats, rods, hats and pets.", "wardrobe", 0.2, 4.4),
    ("Explore the northern seas.", "north2", 0.5, 3.4),
    ("Sign on new hands.", "recruits", 0.1, 3.4),
    ("Arm your ship.", "forge2", 0.3, 3.2),
    ("Take on raids solo or with friends.", "dusk", 0.2, 2.5),
    ("Go as far as you can for the best treasure...", "dive2", 0.3, 3.7),
    ("...or just go back to fishing.", "sunset", 0.9, 3.3),
]
TITLE = ("SEAS THE BOOTY", "WISHLIST ON STEAM")
TITLE_AT = 4.7          # seconds into the last shot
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
MENUS = ["log", "badges", "treasure", "wardrobe", "forge2"]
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
    else:                        # the whole picture down a little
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
    words([(text, font("Sansita-ExtraBold.ttf", 62), 0)], 918, CLIPS / f"cap{i}.png", "menu" if shot in MENUS else "foot")
    if shot in MENUS:            # on from cut to cut, or the buttons blink through
        last = max(j for j, s in enumerate(EDIT) if s[0].split("#")[0] == shot)
        at, stay = 0.0, cuts[last + 1] - AT[shot]
    laid.append((CLIPS / f"cap{i}.png", AT[shot] + at, stay, shot in MENUS))
words([(TITLE[0], font("cinzel-latin-700-normal.woff2", 124), 12), (TITLE[1], font("AlegreyaSans-ExtraBold.ttf", 34), 8)], 96, CLIPS / "cap_title.png", "all")
laid.append((CLIPS / "cap_title.png", AT["sunset"] + TITLE_AT, TOTAL - AT["sunset"] - TITLE_AT + 1.0, False))

# ── The picture and the game's sounds ────────────────────────────────────────
inputs, fc = [], ""
for i, (name, off, _b, dis, g) in enumerate(EDIT):
    name = name.split("#")[0]
    m = marks[name]
    nxt = EDIT[i + 1][3] if i + 1 < len(EDIT) else 0
    # A dissolve sits across its cut: half a dissolve borrowed on each side.
    lead = min(dis / 2, m["start"] + off)
    a = m["start"] + off - lead
    n = round((cuts[i + 1] + nxt / 2) * 60) - round((cuts[i] - dis / 2) * 60)
    room = m["start"] + m["dur"] - a
    if n / 60 > room + 0.02:
        print(f"  {name}: wants {n / 60:.2f}s, holds {room:.2f}s")
    inputs += ["-ss", f"{a:.4f}", "-t", f"{n / 60 + 0.1:.4f}", "-i", str(CLIPS / f"{name}.avi")]
    fc += (f"[{i}:v]fps=60,trim=end_frame={n},setpts=PTS-STARTPTS,tpad=stop_mode=clone:stop_duration=1,trim=end_frame={n},"
           f"scale=1920:1080,eq=gamma={g}:contrast=1.05:saturation=1.1,format=yuv420p,settb=1/60[v{i}];"
           f"[{i}:a]aresample=48000,atrim=end={n / 60:.4f},asetpts=PTS-STARTPTS,apad=whole_dur={n / 60:.4f},"
           f"afade=t=in:d=0.04,afade=t=out:st={n / 60 - 0.06:.4f}:d=0.06,"
           f"adelay={round((cuts[i] - dis / 2) * 1000) if i else 0}:all=1[a{i}];")
cur, length = "v0", round((cuts[1] + EDIT[1][3] / 2) * 60)
for i in range(1, len(EDIT)):
    dis, nxt = EDIT[i][3], (EDIT[i + 1][3] if i + 1 < len(EDIT) else 0)
    if dis:
        fc += f"[{cur}][v{i}]xfade=transition=fade:duration={dis}:offset={length / 60 - dis:.4f},settb=1/60[x{i}];"
    else:
        fc += f"[{cur}][v{i}]concat=n=2:v=1:a=0,settb=1/60[x{i}];"
    cur, length = f"x{i}", round((cuts[i + 1] + nxt / 2) * 60)
n = len(EDIT)
for j, (path, at, stay, hard) in enumerate(laid):
    inputs += ["-loop", "1", "-framerate", "60", "-t", f"{stay:.3f}", "-i", str(path)]
    out = "" if hard or path.name == "cap_title.png" else f",fade=t=out:st={stay - 0.45:.3f}:d=0.45:alpha=1"
    fc += (f"[{n + j}:v]format=rgba,fade=t=in:d={0.12 if hard else 0.45}:alpha=1{out},setpts=PTS-STARTPTS+{at:.4f}/TB[c{j}];"
           f"[{cur}][c{j}]overlay=eof_action=pass:format=auto[o{j}];")
    cur = f"o{j}"
fc += f"[{cur}]vignette=angle=PI/8,fade=t=in:d=0.5,fade=t=out:st={TOTAL - 0.9:.3f}:d=0.9,format=yuv420p[vout];"

# ── The music ────────────────────────────────────────────────────────────────
# The theme from its first note to the sunset; low as night falls, back in full
# on the first broadside. Under the sunset, the theme's own last bars.
q = n + len(laid)
inputs += ["-i", str(ART / "fishingsoundtrack.ogg"), "-i", str(ART / "fishingperfect.mp3")]
night, raid, sun = AT["dusk"], AT["line"], AT["sunset"]
last = min(BEATS, key=lambda b: abs(b - (BEATS[-1] - (TOTAL - sun))))
fc += (f"[{q}:a]aresample=48000,asplit=2[m1][m2];"
       f"[m1]atrim=end={sun + 0.5:.3f},volume='if(between(t,{night:.3f},{raid:.3f}),max(0.25,1-(t-{night:.3f})*1.6),1)':eval=frame,afade=t=out:st={sun - 0.5:.3f}:d=1[t1];"
       f"[m2]atrim=start={last - 0.5:.3f},asetpts=PTS-STARTPTS,afade=t=in:d=1,volume=3dB,adelay={round((sun - 0.5) * 1000)}:all=1[t2];"
       f"[t1][t2]amix=inputs=2:normalize=0:duration=longest[score];"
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
