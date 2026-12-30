"""HAT COLOURS (Kong, 2026-12-30): the Santa hat and the tricorn, repainted
from their own pictures, light and shade kept.

    python tools/hat_colors.py        (from godot/game; needs Pillow, numpy)

Reads port_art/hat_santa.png, hat_tricorn.png, hat_rain.png, hat_horned.png and
hat_straw_base.png (the straw as painted, red band), writes hat_<id>.png beside
them. Then node tools/setup.mjs. The legendary ones (santa_aurora,
santa_jolly, santa_glacier, tricorn_ghost, rain_storm, horned_dragon, straw_gold) are paintings of their own.
"""
import numpy as np
from PIL import Image


def ramp(v, stops):
    """Shade v (0 to 1) through colours, dark to light."""
    at = np.linspace(0, 1, len(stops))
    return np.stack([np.interp(v, at, [int(s[i:i + 2], 16) for s in stops]) for i in (0, 2, 4)], -1)


def load(name):
    a = np.array(Image.open("port_art/hat_%s.png" % name).convert("RGBA")).astype(float)
    return a, a[..., :3] @ np.array([0.3, 0.59, 0.11])


def norm(l, m):
    lo, hi = np.percentile(l[m > 0.6], [1, 99])
    return np.clip((l - lo) / (hi - lo), 0, 1)


def put(a, parts, name):
    out = a.copy()
    out[..., :3] = sum(c * m[..., None] for m, c in parts)
    Image.fromarray(np.clip(out, 0, 255).astype("uint8")).save("port_art/hat_%s.png" % name, optimize=True)


a, l = load("santa")
r, g, b = a[..., 0], a[..., 1], a[..., 2]
seen = a[..., 3] > 200
cloth = np.clip(((r - g) / np.maximum(r, 1) - 0.25) / 0.25, 0, 1)
fur = 1 - cloth
vc, vf = norm(l, cloth * seen), norm(l, fur * seen)
CREAM = ["b5a68a", "f4ead2"]
for name, c, f in [
    ("santa_pine", ["12301f", "1f5a37", "2f7a48"], CREAM),
    ("santa_frost", ["2c5f8c", "4f93bf", "84bfdd"], ["a9c0d3", "f3f8fb"]),
    ("santa_gingerbread", ["4a2814", "83491f", "ab672f"], CREAM),
    ("santa_coal", ["15151b", "2a2a33", "45454f"], ["7d7f88", "cfd1d6"]),
]:
    put(a, [(cloth, ramp(vc, c)), (fur, ramp(vf, f))], name)
# Candy cane: broad stripes across the cloth.
h, w = l.shape
yy, xx = np.mgrid[0:h, 0:w]
s = np.sin((xx * 0.86 + yy * 0.55 + 10 * np.sin(yy / 34.0)) / w * 2 * np.pi * 5.2)
s = np.clip(s * 5 + 0.5, 0, 1)
stripes = ramp(vc, ["8f1512", "c2211a", "d8352a"]) * s[..., None] + ramp(vc, ["bfae9a", "eee3cf", "fbf4e6"]) * (1 - s[..., None])
put(a, [(cloth, stripes), (fur, ramp(vf, CREAM))], "santa_candy")

a, l = load("tricorn")
r, g, b = a[..., 0], a[..., 1], a[..., 2]
seen = a[..., 3] > 200
trim = np.clip((r - b - 55) / 45, 0, 1)
feather = np.clip((l - 95) / 50, 0, 1) * (1 - trim)
xs = np.arange(a.shape[1])
feather *= (xs > a.shape[1] * 0.68)
felt = np.clip(1 - trim - feather, 0, 1)
vt, vq, vk = norm(l, trim * seen), norm(l, feather * seen), norm(l, felt * seen)
GOLD, SILVER = ["9a6a14", "e2ad2b", "f3cf62"], ["76808c", "b9c3cd", "e6ecf0"]
for name, k, t, q in [
    ("tricorn_navy", ["0f1b33", "1d3357", "35537f"], SILVER, ["a9b4c2", "f2f5f8"]),
    ("tricorn_emerald", ["0c2a20", "17503a", "2b7655"], GOLD, ["c9b98d", "f6eed6"]),
    ("tricorn_crimson", ["3a0a10", "741820", "a32c33"], GOLD, ["1b1518", "4a4046"]),
    ("tricorn_ivory", ["a8987c", "dccfb4", "f5edda"], GOLD, ["6d1219", "b8262d"]),
    # For finishing treasure hunts (portHats "hunts").
    ("tricorn_hunter", ["3a2112", "7a4a26", "a87040"], GOLD, ["0f5a5c", "35a39a"]),
    ("tricorn_gold", ["8a5a10", "dba226", "ffdf78"], ["0f4a38", "1f8a63", "5fcf9c"], ["d9cfb8", "fffaf0"]),
]:
    put(a, [(felt, ramp(vk, k)), (trim, ramp(vt, t)), (feather, ramp(vq, q))], name)

a, l = load("rain")
v = norm(l, (a[..., 3] > 200).astype(float))
for name, k in [
    ("rain_navy", ["12233f", "24457a", "3d68a3"]),
    ("rain_red", ["6e1512", "b52a22", "d9483a"]),
    ("rain_moss", ["263317", "4b6229", "70893f"]),
]:
    put(a, [(np.ones_like(l), ramp(v, k))], name)

a, l = load("horned")
r, b = a[..., 0], a[..., 2]
seen = a[..., 3] > 200
warm = np.clip((r - b - 18) / 14, 0, 1)
horn = warm * np.clip((b - 78) / 28, 0, 1)
brass = np.clip(warm - horn, 0, 1)
steel = np.clip(1 - horn - brass, 0, 1)
vh, vb, vs = norm(l, horn * seen), norm(l, brass * seen), norm(l, steel * seen)
BONE = ["9c8a62", "dccfa6", "f3ead0"]
for name, k, t, q in [
    ("horned_bronze", ["3d1f10", "7d4422", "a9683a"], ["1f4a44", "3a7c70", "62a896"], BONE),
    ("horned_frost", ["2b4b68", "5a8cb0", "93c0d8"], ["76808c", "b9c3cd", "e6ecf0"], ["8fb4c9", "d3e8f0", "f6fbfc"]),
    ("horned_black", ["0f0f14", "23232c", "3c3c48"], ["5a0f12", "9c1f22", "c93a34"], ["17171c", "34343e", "5a5a66"]),
    ("horned_drowned", ["0c3a3a", "1f7570", "56b3a2"], ["9a6a14", "e2ad2b", "f3cf62"], ["3a2a4a", "6d5488", "a58cc0"]),
]:
    put(a, [(steel, ramp(vs, k)), (brass, ramp(vb, t)), (horn, ramp(vh, q))], name)

# The straw hat was painted with a red band, and a straw hat with a red band on
# a pirate is somebody else's famous hat: no colour here has one.
a, l = load("straw_base")
r, g = a[..., 0], a[..., 1]
seen = a[..., 3] > 200
band = np.clip((r / np.maximum(g, 1) - 2.1) / 0.8, 0, 1)
straw = 1 - band
vs, vb = norm(l, straw * seen), norm(l, band * seen)
NATURAL = ["7a5320", "cf9a45", "eec473"]
for name, k, t in [
    ("straw", NATURAL, ["173a66", "2b609c", "4684bd"]),
    ("straw_palm", NATURAL, ["1c4a2b", "2f7a45", "4f9d5c"]),
    ("straw_bleached", ["9a8f7c", "d9d0bb", "f5efdf"], ["a8432f", "dc6a4c", "f08e6c"]),
    ("straw_plum", ["4a2f1c", "805630", "ab7c49"], ["45204f", "713a80", "9458a3"]),
    ("straw_castaway", ["17181d", "33353d", "555862"], ["b3a88f", "e6ddc6", "f8f2e2"]),
]:
    put(a, [(straw, ramp(vs, k)), (band, ramp(vb, t))], name)
