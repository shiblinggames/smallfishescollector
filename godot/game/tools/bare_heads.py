"""BARE HEADS (Kong, 2026-12-30: hats that are not bandanas).

Every captain's sheet has a red bandana painted into it, so any other hat had
its tail hanging out behind. This takes it off: for each colour and pose, the
piece of the sheet round the head with no bandana, the back fin made whole and
a strip of forehead drawn up under where a hat sits. game/skipper.gd (bare)
lays the piece over the sheet when the hat worn says "bare".

    python tools/bare_heads.py        (from godot/game; needs Pillow, numpy)

Writes port_art/bare/<colour>_<pose>.webp. Run it again for a new colour, then
node tools/setup.mjs. AT below must match Skipper.BARE_AT.
"""
import glob
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

POSES = {"rest": (0, 0), "wait": (66, -32), "cast": (60, 1)}
AT = (496, 400)          # the piece's corner on the rest sheet; moved with the pose
SIZE = (230, 232)
FIN = [(636, 560), (641, 556), (645, 560), (654, 571), (663, 586), (670, 600), (675, 619), (660, 622), (646, 596)]
FIN_FROM = (-6, 26)


def grow(k, f, n):
    return np.array(Image.fromarray((k * 255).astype("uint8")).filter(f(n))) > 0


def sheet(color, pose):
    return np.array(Image.open("art/fishing_%s%s.png" % ("" if color == "default" else color + "_", pose)).convert("RGBA"))


def bandana(pose):
    """Where it is: the same red in five sheets whose bodies all differ."""
    st = np.stack([sheet(c, pose) for c in ["default", "sky", "blue", "mint", "pink"]]).astype(int)
    r, g, b, a = [st[..., i] for i in range(4)]
    m = ((r > 85) & (g < 75) & (b < 75) & (r - g > 45) & (a > 40))[:4].all(0)
    m[620:] = False
    m = grow(grow(grow(m, ImageFilter.MedianFilter, 3), ImageFilter.MaxFilter, 5), ImageFilter.MinFilter, 5)
    body = ((st[..., :3].max(0) - st[..., :3].min(0)).max(-1) > 38) & (a.min(0) > 120)
    body = grow(grow(body, ImageFilter.MinFilter, 3), ImageFilter.MaxFilter, 3)
    red = ((r > g + 10) & (r > b + 10)).all(0) & (a.max(0) > 4)
    near = grow(m, ImageFilter.MaxFilter, 13)
    if pose == "cast":  # the scraps of tail showing past the raised fin
        near[535:606, 692:790] = True
    return (grow(m, ImageFilter.MaxFilter, 9) | (near & (red | (a.min(0) < 60)))) & ~body


def forehead(a, ox, oy):
    tops = {}
    for x in range(500 + ox, 642 + ox):
        col = np.where(a[446 + oy:512 + oy, x, 3] > 200)[0]
        if len(col) and col[0] <= 52:
            tops[x] = 446 + oy + col[0]
    xs = list(tops)
    x0, x1 = min(xs), max(xs)
    tone = {x: np.median(a[tops[x] + 3:tops[x] + 6, x, :3], 0) for x in xs}
    for x in xs:
        c = np.median(np.array([tone[q] for q in xs if abs(q - x) <= 26]), 0)
        for d in range(-3, 26):
            if x < x0 + max(0, d) * 0.9 or x > x1 - max(0, d) * 0.45:
                continue
            g = 1.0 if d > 0 else (d + 3) / 3.0
            y = tops[x] - d
            a[y, x, :3] = np.clip(a[y, x, :3] * (1 - g) + c * g, 0, 255)
            a[y, x, 3] = 255


def bleed(a):
    """What cannot be seen takes the colour beside it, or a dark rim shows."""
    seen = a[..., 3] > 0
    a[..., :3][~seen] = 0
    for _ in range(12):
        add, n = np.zeros(a.shape[:2] + (3,)), np.zeros(a.shape[:2])
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            s = np.roll(seen, (dy, dx), (0, 1))
            add += np.roll(a[..., :3], (dy, dx), (0, 1)) * s[..., None]
            n += s
        new = ~seen & (n > 0)
        a[..., :3][new] = (add[new] / n[new][:, None]).astype("uint8")
        seen = seen | new


def main():
    os.makedirs("port_art/bare", exist_ok=True)
    colors = ["default"] + sorted(os.path.basename(p)[8:-9] for p in glob.glob("art/fishing_*_rest.png"))
    for pose, (ox, oy) in POSES.items():
        off = bandana(pose)
        fin = np.zeros_like(off)
        if pose != "cast":
            im = Image.new("L", (off.shape[1], off.shape[0]), 0)
            ImageDraw.Draw(im).polygon([(x + ox, y + oy) for x, y in FIN], fill=255)
            fin = (np.array(im) > 0) & grow(off, ImageFilter.MaxFilter, 7)
        for c in colors:
            a = sheet(c, pose)
            src = np.roll(a, (-FIN_FROM[1], -FIN_FROM[0]), (0, 1))
            a[..., 3][off] = 0
            a[fin] = src[fin]
            forehead(a, ox, oy)
            bleed(a)
            x, y = AT[0] + ox, AT[1] + oy
            Image.fromarray(a[y:y + SIZE[1], x:x + SIZE[0]]).save("port_art/bare/%s_%s.webp" % (c, pose), lossless=True)
    print(len(colors), "captains,", len(POSES), "poses")


main()
