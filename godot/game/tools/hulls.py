"""THE EXPEDITION SHIPS, CUT, PAINTED AND MEASURED (Kong, 2026-12-28: the ships
"don't match the new art style and I feel like their angles don't work well
with the sailing"; "the style of the ship should still look similar"; "the flag
symbol is our in game symbol so we cannot change that"; it shows heading away
too; "make sure the sizes scale well too").

tools/hull_sheets/<ship>.png holds each ship three times at one scale, sails
blank: her side (bow right), coming toward us, going away. This cuts them,
paints the chapter fleets' and the ship skins' colours over them (all of the
skins are the Man-o-War), lays the game's own emblem on the sails (never
redrawn: _emblem.png is lifted from the first ships; _emblems.json says where),
and writes, for a picture X.png, X.png + X_near.png + X_far.png into port_art/
and art/. game/hull_views.gd gets each view's size, middle and foot (the line
where the hull ends below, which the water follows).

    python tools/hulls.py      (from godot/game)
"""
import json
import os
from collections import deque
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.join(HERE, '..')
SHEETS = os.path.join(HERE, 'hull_sheets')
OUTS = [os.path.join(GAME, 'port_art'), os.path.join(GAME, 'art')]
VIEWS = ['side', 'near', 'far']
# sheet pixels -> the sea's units (a hull about a fifth longer each tier), and
# how deep she sits in it.
SHIPS = {'sloop': (0.328, 7.0), 'schooner': (0.413, 9.0), 'brigantine': (0.51, 12.0), 'galleon': (0.60, 15.0), 'man-o-war': (0.75, 18.0)}
FOOT = 33
# Her side view sits as the fishing boat does (Kong: dead side on was "too
# flat/2d", turned further "too angled, so sailing straight left or right feels
# weird"; "should match the fishing boat orientation"): level, both ends
# swept up, and looked down into a little. The sheet's is ruler straight, so it
# is bent: rise (ends, bow), the line of her near rail, how deep the deck
# behind it shows (deck) and how much more is opened (open).
SWEEP = {
    'sloop': {'mid': 270, 'half': 250, 'rise': 30, 'bow': 16, 'deck': 50, 'open': 12, 'rail': [(60, 622), (200, 634), (320, 636), (450, 622), (552, 585)]},
    'schooner': {'mid': 285, 'half': 245, 'rise': 26, 'bow': 16, 'deck': 44, 'open': 24, 'rail': [(35, 543), (120, 562), (152, 600), (300, 607), (430, 600), (518, 562)]},
    'brigantine': {'mid': 290, 'half': 240, 'rise': 24, 'bow': 26, 'deck': 36, 'open': 28, 'rail': [(20, 540), (100, 546), (200, 562), (330, 565), (420, 556), (500, 528)]},
    'galleon': {'mid': 285, 'half': 240, 'rise': 24, 'bow': 26, 'deck': 24, 'open': 24, 'rail': [(20, 520), (110, 522), (170, 552), (300, 553), (395, 546), (420, 526), (485, 520)]},
    'man-o-war': {'mid': 270, 'half': 240, 'rise': 16, 'bow': 16, 'deck': 24, 'open': 14, 'rail': [(20, 540), (98, 545), (126, 600), (200, 605), (340, 603), (400, 592), (440, 562), (466, 540)]},
}
PAD = 10
# hull, sails, trim (rails, spars, bands; None: the hull's, lighter), emblem, pattern
BAYS = {
    'thread': ('#6b4f3c', '#6f7a62', None, None, None),
    'sunken_hand': ('#e6e0d2', '#8e9a80', None, None, None),
    'the_coffers': ('#7b4660', '#7d6f70', None, None, None),
    'the_last_fathom': ('#2f4674', '#585c72', None, None, None),
}
SKINS = {
    'enemychapter1man-o-war_v2': ('#6b4f3c', '#6f7a62', None, None, None),
    'enemychapter2man-o-war_v2': ('#e6e0d2', '#8e9a80', None, None, None),
    'enemychapter3man-o-war': ('#704a80', '#8a818c', None, None, None),
    'enemychapter4man-o-war': ('#2f4674', '#6a6c80', None, None, None),
    'enemy_finnship': ('#8c1f3c', '#a81f30', '#d0502f', None, 'blood'),
    'tundrahull': ('#7cc3d2', '#b4e0e8', '#d8f3f5', '#f6ffff', 'ice'),
    'volcanichull': ('#7c2c18', '#e0631c', '#e08a2c', '#fff0c8', 'flame'),
    'goldengauntlethull': ('#e6ac22', '#5c5540', '#ffdc62', None, None),
    'badbloodhull': ('#3a2f36', '#1f1c2a', '#9c1f28', None, 'badblood'),
    'pitchblackhull': ('#2b2b31', '#17171a', '#45454e', None, None),
    'galaxyhull': ('#6d8fd0', '#3c2a78', '#b8cdf4', None, 'galaxy'),
    'donsghosthull': ('#c3d0d6', '#e8eff1', '#f3f8f9', '#8fa0aa', None),
}

# Rigging, drawn behind her: x1, y1, x2, y2, sag (sheet pixels, ends tucked
# under wood or sail).
ROPES = {
 # behind the ship: ends tucked under wood or sail; x1,y1,x2,y2,sag
 'brigantine':[(104,284,281,205,16),(281,205,440,332,14),(440,332,572,502,12),(104,284,24,440,4),(281,205,170,520,10),(281,205,392,535,10),(440,332,490,532,4),(281,205,498,376,20),
   (631,275,783,210,14),(783,210,911,380,14),(911,380,1028,578,12),(631,275,590,398,3),(783,210,690,500,8),(783,210,905,590,8),(911,380,958,590,4),
   (1129,374,1298,207,16),(1298,207,1435,292,12),(1435,292,1516,436,10),(1129,374,1070,526,4),(1298,207,1215,560,10),(1298,207,1405,520,8),(1435,292,1478,478,4)],
 'galleon':[(110,276,266,182,14),(266,182,391,270,12),(391,270,580,494,16),(110,276,24,430,5),(110,276,146,450,3),(266,182,165,520,10),(266,182,355,525,10),(391,270,475,508,6),
   (679,230,781,168,10),(781,168,899,256,12),(899,256,1060,552,18),(679,230,602,392,5),(781,168,700,500,8),(781,168,872,560,10),(899,256,958,548,6),
   (1180,286,1301,160,14),(1301,160,1406,236,10),(1406,236,1524,426,12),(1180,286,1082,460,5),(1180,286,1226,480,3),(1301,160,1232,520,8),(1301,160,1385,490,8),(1406,236,1466,470,5)],
 'sloop':[(312,224,60,590,10),(312,224,552,575,10),(312,224,420,284,0),(312,224,216,266,0),(836,216,650,505,10),(836,216,990,628,10),(1311,220,1130,625,10),(1311,220,1482,498,10)],
 'schooner':[(118,326,287,202,14),(287,202,524,535,14),(118,326,42,538,5),(287,202,182,535,10),(287,202,420,555,10),(657,282,800,208,12),(800,208,1008,600,14),(657,282,592,466,4),(800,208,690,505,8),
   (1172,372,1325,200,16),(1325,200,1486,450,12),(1172,372,1096,582,5),(1325,200,1225,555,10),(1325,200,1430,490,8)],
 'man-o-war': [(293,172,177,186,10),(293,172,570,482,14),(177,186,89,292,8),(89,292,24,505,6),(293,172,360,243,0),(293,172,235,230,0),(177,186,238,258,0),(177,186,104,243,0),(396,490,420,575,3),
   (805,172,717,198,8),(805,172,1077,502,14),(717,198,645,293,8),(645,293,588,500,6),(805,172,877,244,0),(805,172,743,233,0),(717,198,655,255,0),(914,497,914,590,3),
   (1335,174,1264,216,8),(1335,174,1526,400,14),(1264,216,1187,314,8),(1187,314,1106,548,6),(1335,174,1395,222,0),(1335,174,1279,244,0),(1264,216,1325,265,0),(1264,216,1207,274,0),(1444,471,1448,530,2)],
}
# Masts, yards and bowsprits: x1, y1, x2, y2, half width. Weathered wood, and
# slimmer than they were painted.
POLES = {
 'sloop':[(312,216,312,272,16),(312,552,312,632,16),(212,267,424,288,12),(212,552,456,542,8),(835,208,835,262,17),(834,545,834,622,17),(734,240,941,293,12),(734,516,965,577,8),(1311,213,1311,282,17),(1311,532,1311,600,17),(1206,294,1409,257,12),(1212,558,1438,498,8)],
 'schooner':[(118,318,118,370,14),(116,505,116,546,14),(287,194,287,250,14),(287,516,287,601,14),(46,383,160,370,9),(42,507,176,492,7),(202,249,391,262,10),(206,518,424,499,7),
   (657,274,657,322,13),(655,446,655,488,14),(800,200,800,260,14),(800,525,800,600,14),(585,338,690,321,9),(575,452,701,434,7),(710,245,905,288,10),(706,504,926,546,7),
   (1172,365,1172,412,14),(1170,542,1170,588,14),(1325,193,1325,256,14),(1325,505,1325,574,14),(1105,431,1207,406,9),(1102,557,1223,518,7),(1235,278,1412,242,10),(1246,526,1441,460,7)],
 'brigantine':[(104,278,104,474,9),(281,196,281,258,14),(281,500,281,558,15),(440,326,440,374,11),(440,506,440,552,12),(183,260,371,265,9),(184,501,386,486,6),(402,376,500,377,8),(500,540,580,500,14),
   (631,270,631,424,9),(783,204,783,262,14),(779,500,779,564,16),(911,374,911,418,12),(909,555,909,600,13),(692,240,875,292,10),(690,476,865,519,6),(856,425,971,416,9),(958,603,1036,580,15),
   (1129,368,1129,548,10),(1298,200,1298,284,14),(1298,476,1298,576,17),(1435,287,1435,330,11),(1434,455,1434,512,13),(1193,287,1389,254,10),(1200,515,1390,463,6),(1398,343,1485,320,9),(1470,478,1522,434,12)],
 'galleon':[(110,270,110,308,11),(108,416,108,446,11),(266,175,266,222,12),(265,282,265,296,11),(265,482,265,552,12),(391,264,391,300,11),(390,348,390,364,10),(389,484,389,546,11),(52,309,160,307,7),(218,224,316,221,7),(180,297,341,297,7),(357,300,430,298,7),(347,366,442,361,7),(496,526,588,492,11),
   (679,225,679,266,11),(677,368,677,408,12),(781,160,781,212,12),(781,276,781,292,11),(781,472,781,540,13),(899,250,899,290,11),(898,344,898,360,11),(896,500,896,554,12),(626,266,717,266,7),(732,215,834,206,7),(701,298,859,288,8),(865,293,940,286,7),(849,367,956,354,8),(955,584,1066,552,13),
   (1180,280,1180,328,11),(1180,446,1180,476,13),(1301,154,1301,210,12),(1301,270,1301,290,11),(1300,476,1300,552,14),(1406,230,1406,268,10),(1409,316,1409,332,9),(1412,456,1412,502,11),(1114,334,1219,319,8),(1260,215,1349,201,7),(1230,301,1373,275,8),(1382,273,1444,261,7),(1386,342,1459,325,7),(1478,468,1529,422,10)],
 'man-o-war': [(293,168,293,232,6),(293,205,293,232,16),(177,182,177,250,6),(177,218,177,243,16),(89,290,89,328,5),(295,308,295,325,7),(178,324,178,344,7),(89,405,89,418,6),(295,472,295,488,8),(179,472,179,488,8),(295,562,295,600,9),(178,562,178,600,9),(90,492,90,525,8),
   (102,243,240,259,5),(232,230,362,244,5),(48,327,118,331,5),(226,322,382,335,5),(102,342,240,351,5),(30,418,112,420,5),(92,493,228,486,5),(218,491,398,490,6),(460,540,572,481,9),
   (805,168,805,235,6),(805,207,805,228,17),(717,195,717,258,6),(717,230,717,250,16),(645,291,645,325,5),(806,310,806,328,7),(718,325,718,345,7),(645,400,645,410,6),(807,478,807,495,8),(718,474,718,486,8),(807,578,807,620,10),(718,558,718,600,10),(645,488,645,522,8),
   (740,233,879,245,5),(652,255,757,264,5),(602,324,662,327,5),(724,324,902,338,5),(646,342,743,348,5),(587,408,656,409,5),(634,484,734,481,5),(719,493,916,497,6),(970,570,1079,501,10),
   (1335,170,1335,240,6),(1335,206,1335,226,16),(1335,226,1337,360,7),(1264,214,1264,262,6),(1264,245,1264,263,16),(1264,262,1265,585,8),(1187,312,1187,352,5),(1186,433,1186,550,8),(1333,528,1333,600,9),(1407,535,1407,568,9),
   (1276,245,1398,221,5),(1204,275,1327,265,5),(1132,355,1231,350,5),(1338,318,1427,309,5),(1232,369,1359,359,5),(1112,454,1256,445,5),(1365,476,1446,471,5),(1270,522,1363,529,5),(1440,515,1528,398,11)],
}
# Bits of sail cut off by a mast (x0, y0, x1, y1).
SCRAPS = {'brigantine': [(110, 285, 145, 422), (590, 275, 706, 392), (1072, 372, 1202, 530)]}
# Lit stern windows (x0, y0, x1, y1), which keep their glow in every colour.
LIT = {'man-o-war': [(24, 540, 92, 622), (584, 526, 630, 602), (1108, 578, 1204, 672)]}
# Poles already slim: shaved less (a filter's size).
SHAVE = {'man-o-war': 3}
WOOD, MAST, ROPE = '#75472a', '#7c6a53', '#7b6e58'


def hexc(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def parts(mask, least):
    """The mask's pieces of at least `least` quarter-size pixels."""
    q = 4
    h, w = mask.shape[0] // q * q, mask.shape[1] // q * q
    m = mask[:h, :w].reshape(h // q, q, w // q, q).mean((1, 3)) > 0.3
    keep = np.zeros_like(m)
    seen = ~m
    for y, x in zip(*np.nonzero(m)):
        if seen[y, x]:
            continue
        run, dq = [], deque([(y, x)])
        seen[y, x] = True
        while dq:
            a, b = dq.popleft()
            run.append((a, b))
            for c, d in ((a + 1, b), (a - 1, b), (a, b + 1), (a, b - 1)):
                if 0 <= c < m.shape[0] and 0 <= d < m.shape[1] and not seen[c, d]:
                    seen[c, d] = True
                    dq.append((c, d))
        if len(run) >= least:
            for a, b in run:
                keep[a, b] = True
    for _ in range(2):
        g = keep.copy()
        g[1:] |= keep[:-1]; g[:-1] |= keep[1:]; g[:, 1:] |= keep[:, :-1]; g[:, :-1] |= keep[:, 1:]
        keep = g
    out = np.zeros_like(mask)
    out[:h, :w] = np.repeat(np.repeat(keep, q, 0), q, 1)
    return out


def noise(shape, cell, seed):
    r = np.random.default_rng(seed)
    h, w = shape
    g = r.random((h // cell + 3, w // cell + 3))
    y, x = np.mgrid[0:h, 0:w] / cell
    i, j = y.astype(int), x.astype(int)
    f, k = y - i, x - j
    f, k = f * f * (3 - 2 * f), k * k * (3 - 2 * k)
    return (g[i, j] * (1 - k) + g[i, j + 1] * k) * (1 - f) + (g[i + 1, j] * (1 - k) + g[i + 1, j + 1] * k) * f


def warped(shape, cell, seed, sx=1.0, sy=1.0, amt=1.2):
    a = noise(shape, cell, seed + 1) - 0.5
    b = noise(shape, cell, seed + 2) - 0.5
    n = noise((shape[0] * 3, shape[1] * 3), cell, seed)
    y, x = np.mgrid[0:shape[0], 0:shape[1]].astype(float)
    y = np.clip(y * sy + shape[0] * .5 + b * cell * amt * 2, 0, shape[0] * 3 - 1).astype(int)
    x = np.clip(x * sx + shape[1] * .5 + a * cell * amt * 2, 0, shape[1] * 3 - 1).astype(int)
    return n[y, x]


def tones(n, cuts, cols, soft=0.012):
    out = np.broadcast_to(hexc(cols[0]), n.shape + (3,)).copy()
    for c, col in zip(cuts, cols[1:]):
        k = smooth(c - soft, c + soft, n)[..., None]
        out = out * (1 - k) + hexc(col) * k
    return out


def stars(shape, n, seed):
    r = np.random.default_rng(seed)
    m = np.zeros(shape)
    for _ in range(n):
        y, x, s = r.integers(6, shape[0] - 6), r.integers(6, shape[1] - 6), r.choice([1.4, 1.4, 2.0, 2.8])
        yy, xx = np.mgrid[-5:6, -5:6]
        m[y - 5:y + 6, x - 5:x + 6] = np.maximum(m[y - 5:y + 6, x - 5:x + 6], np.clip(s + .5 - np.hypot(yy, xx), 0, 1))
    return m


def cracks(shape, cell, seed, width):
    r = np.random.default_rng(seed)
    h, w = shape
    gy, gx = h // cell + 3, w // cell + 3
    py, px = r.random((gy, gx)), r.random((gy, gx))
    y, x = np.mgrid[0:h, 0:w] / cell
    d1 = np.full(shape, 9.0); d2 = np.full(shape, 9.0)
    for a in (0, 1, 2):
        for b in (0, 1, 2):
            i, j = np.clip(y.astype(int) + a, 0, gy - 1), np.clip(x.astype(int) + b, 0, gx - 1)
            d = np.hypot(i + py[i, j] - 1 - y, j + px[i, j] - 1 - x)
            d2 = np.where(d < d1, d1, np.minimum(d2, d)); d1 = np.minimum(d1, d)
    # Broken off here and there, and thinning out, as a brush would leave them.
    n = noise(shape, 44, seed + 50)
    return (1 - smooth(.3, 1, (d2 - d1) * cell / np.maximum(width * 1.5 * smooth(.42, .75, n), .01)))


def blur(a, r):
    k = int(r * 3) + 1
    g = np.exp(-.5 * (np.arange(-k, k + 1) / r) ** 2)
    g /= g.sum()
    a = a.astype('float32')
    p = np.pad(a, [(k, k), (0, 0)], 'edge')
    a = sum(g[i] * p[i:i + a.shape[0]] for i in range(2 * k + 1))
    p = np.pad(a, [(0, 0), (k, k)], 'edge')
    return sum(g[i] * p[:, i:i + a.shape[1]] for i in range(2 * k + 1))


def lines(shape, segs, half=None):
    """Those lines as a mask; ropes hang by their sag."""
    im = Image.new('L', (shape[1] * 2, shape[0] * 2))
    d = ImageDraw.Draw(im)
    t = np.linspace(0, 1, 28)
    for x1, y1, x2, y2, k in segs:
        sag = k if half else 0
        d.line([(2 * (x1 + (x2 - x1) * j), 2 * (y1 + (y2 - y1) * j + sag * 4 * j * (1 - j))) for j in t], fill=255, width=int(half * 2 if half else k * 4), joint='curve')
    return np.asarray(im.resize((shape[1], shape[0]), Image.LANCZOS)).astype(float) / 255


def worn(ship, sheet, boxes, cols):
    """What makes her less of a toy (Kong: "slightly too cartoony"): grain and
    planks along the hull, her drawn lines firmer, a wet foot, slim weathered
    poles, rigging. As maps, so every fleet and skin takes them."""
    rgb, al = sheet[..., :3], sheet[..., 3]
    lum = rgb @ np.array([.299, .587, .114])
    sat = (rgb.max(-1) - rgb.min(-1)) / np.maximum(rgb.max(-1), 1)
    warm = smooth(.28, .5, sat) * (rgb[..., 0] > rgb[..., 2]) * (al > 60)
    pole = lines(lum.shape, POLES[ship]) * smooth(.2, .4, blur(warm, 1.0))
    h, w = lum.shape
    y, x = np.mgrid[0:h, 0:w].astype(float)
    line = np.zeros(w)
    for v, b, c in zip(VIEWS, boxes, cols):
        f, _, _ = foot(np.asarray(crop(Image.fromarray(al.astype('uint8')), b, c)), v)
        fx = (np.arange(FOOT) + .5) / FOOT * (b[2] - b[0]) + b[0]
        line[c[0]:c[1]] = np.interp(np.arange(c[0], c[1]), fx, np.array(f) * (b[3] - b[1]) + b[1])
    u = (y - line * np.clip((y - 250) / 400, 0, 1) + 2000).astype(int)
    grain = noise((3200, w // 10 + 8), 4, 5)[u, (x / 10).astype(int)] - .5
    streak = noise((3200, w // 22 + 8), 13, 8)[u, (x / 22).astype(int)] - .5
    det = 1 + .16 * grain + .22 * streak + .12 * (noise((h, w), 70, 2) - .5)
    det += np.clip(lum - blur(lum, 7), -40, 30) / 150
    wet = smooth(-46, -4, y - line) * (1 - pole) * .45
    thin = blur(np.asarray(Image.fromarray(al.astype('uint8')).filter(ImageFilter.MinFilter(SHAVE.get(ship, 5)))).astype(float), .7)
    alpha = np.where(blur(pole, 1.5) > .3, np.minimum(al, thin), al)
    lit = np.zeros((h, w))
    for x0, y0, x1, y1 in LIT.get(ship, []):
        lit[y0:y1, x0:x1] = (smooth(130, 160, lum) * smooth(.64, .68, rgb[..., 1] / np.maximum(rgb[..., 0], 1)))[y0:y1, x0:x1]
    fold = 1 + .24 * (noise((h, w), 46, 31) - .5) + .12 * (noise((h, w), 9, 32) - .5)
    return {'lit': lit[..., None], 'cloth': SCRAPS.get(ship, []), 'det': 1 + (det - 1) * warm, 'pole': pole, 'wet': wet * warm, 'alpha': alpha, 'fold': fold, 'rope': lines(lum.shape, ROPES[ship], 2.2)}


def rigged(rgb, wear, rope):
    """Her rigging behind her, and the slimmer outline."""
    a, r = wear['alpha'] / 255, wear['rope']
    out = a + r * (1 - a)
    rgb = (rgb * a[..., None] + rope * (r * (1 - a))[..., None]) / np.maximum(out, 1e-3)[..., None]
    return np.dstack([rgb, out * 255])


def plain(sheet, wear):
    """Her own colours: brown wood, grey poles, worn black canvas."""
    rgb, al = sheet[..., :3], sheet[..., 3]
    lum = rgb @ np.array([.299, .587, .114])
    sat = (rgb.max(-1) - rgb.min(-1)) / np.maximum(rgb.max(-1), 1)
    warm = (smooth(.28, .5, sat) * (rgb[..., 0] > rgb[..., 2]) * (al > 20))[..., None]
    r = lum / np.median(lum[warm[..., 0] > .9]) * wear['det']
    r = np.clip(np.where(r > 1, 1 + (r - 1) * .6, r), .25, 1.4)[..., None]
    p = wear['pole'][..., None]
    c = hexc(WOOD) * (1 - p) + hexc(MAST) * p
    dark, lit = np.clip(1 - r, 0, 1), np.clip(r - 1, 0, 1)
    paint = c * np.where(r < 1, r ** 1.15, 1) * (1 - dark * np.array([.10, .06, -.10])) + lit * np.array([140, 118, 84.])
    paint = paint * (1 - wear['wet'][..., None] * np.array([.38, .28, .34]))
    cloth = ((lum < 100) & (sat < .3) & (al > 60))[..., None] * (1 - warm)
    canvas = (lum * .95 + 3)[..., None] * wear['fold'][..., None] * np.array([1.02, 1.0, .98])
    out = rgb * (1 - warm) + paint * warm
    out = out * (1 - cloth) + canvas * cloth
    out = out * (1 - wear['lit']) + rgb * wear['lit']
    return rigged(out, wear, hexc(ROPE))


def dye(sheet, look, quads, wear):
    hull, sail, trim, _, pat = look
    rgb = sheet[..., :3]
    mx, mn = rgb.max(-1), rgb.min(-1)
    sat = (mx - mn) / np.maximum(mx, 1)
    lum = rgb @ np.array([.299, .587, .114])
    shape = lum.shape
    solid = sheet[..., 3] > 128
    warm = smooth(.28, .5, sat) * (rgb[..., 0] > rgb[..., 2])
    dark = solid & (sat < .3) & (lum < 95)
    cloth_at = parts(dark, 160)
    for x0, y0, x1, y1 in wear['cloth']:   # sail too small to tell from a window
        cloth_at[y0:y1, x0:x1] |= dark[y0:y1, x0:x1]
    cloth = cloth_at * (1 - warm)
    base = np.median(lum[solid & (warm > .9)])
    cbase = np.median(lum[solid & (cloth > .9)])
    r = lum / base * wear['det']
    H, S = hexc(hull), hexc(sail)
    T = hexc(trim) if trim else np.clip(H * 1.18 + 14, 0, 255)
    paint = np.broadcast_to(H, shape + (3,)).copy()
    canvas = np.broadcast_to(S, shape + (3,)).copy()
    glow = np.zeros(shape)
    if pat == 'flame':
        n = warped(shape, 60, 5, 1.0, .55, 1.5)
        canvas = tones(n, [.36, .52, .66], ['#a3300f', '#d8551a', '#f08a26', '#ffc24a'])
        c = cracks(shape, 74, 3, 6.0); glow = c * (warm > .5)
    elif pat == 'galaxy':
        n = warped(shape, 90, 11, 1, 1, 1.4)
        canvas = tones(n, [.38, .55, .70], ['#241c52', '#3f2b80', '#6b3a96', '#a04c9c'])
        s = stars(shape, 2600, 4)
        for q in quads:   # none behind the emblem
            xs, ys = [p[0] for p in q], [p[1] for p in q]
            s[int(min(ys)):int(max(ys)), int(min(xs)):int(max(xs))] = 0
        s = s[..., None]
        canvas = canvas * (1 - s) + np.array([250, 244, 255.]) * s
        n2 = warped(shape, 110, 21)
        paint = tones(n2, [.45, .62], ['#5c7cc4', '#7a9cdc', '#9db9ee'])
    elif pat == 'ice':
        canvas = tones(warped(shape, 80, 7, 1, .6), [.45, .62], ['#9fd4e0', '#bfe6ed', '#def6f8'])
        c = cracks(shape, 90, 9, 6.0)[..., None]
        canvas = canvas * (1 - .55 * c) + np.array([244, 254, 255.]) * .55 * c
        c = cracks(shape, 80, 13, 6.0)[..., None]
        paint = paint * (1 - .7 * c) + np.array([226, 248, 252.]) * .7 * c
    elif pat == 'blood':
        canvas = tones(warped(shape, 90, 17, 1, .6), [.42, .62], ['#861627', '#a92032', '#c43a42'])
    elif pat == 'badblood':
        canvas = tones(warped(shape, 85, 29), [.60, .70], ['#1f1c2a', '#38192a', '#5a1a26'])
    tr = smooth(1.12, 1.3, lum / base)[..., None]
    paint = paint * (1 - tr) + T * tr
    # Poles: the trim's colour, or the hull's gone grey with weather.
    pole_c = T if trim else H * .45 + hexc(MAST) * .55
    paint = paint * (1 - wear['pole'][..., None]) + pole_c * wear['pole'][..., None]
    # Her three tones of wood, kept (the shadow a little toward the night).
    light = np.clip(np.where(r > 1, 1 + (r - 1) * .6, r), 0, 1.3)[..., None]
    lift = np.where(light < 1, light ** (.9 if H.mean() < 90 else .7), 1 + (light - 1) * np.where(trim, .1, .35))
    wood = np.clip(paint * lift, 0, 255) * (1 - wear['wet'][..., None] * np.array([.38, .28, .34]))
    if pat == 'flame':
        g = glow[..., None] * smooth(.3, .6, r)[..., None]
        wood = wood * (1 - g) + np.array([255, 150, 50.]) * g
    fold = np.clip(lum / cbase, .6, 1.25)[..., None]
    sails = np.clip(canvas * (.35 + .65 * fold) * (1 + (wear['fold'][..., None] - 1) * .7), 0, 255)
    out = rgb * (1 - warm[..., None]) + wood * warm[..., None]
    c = np.clip(cloth, 0, 1)[..., None]
    out = out * (1 - c) + sails * c
    out = out * (1 - wear['lit']) + rgb * wear['lit']
    return rigged(out, wear, pole_c * .85)


def emblem(im, quads, tint):
    e = Image.open(os.path.join(SHEETS, '_emblem.png')).convert('RGB').crop((5, 4, 67, 82))
    e = e.resize((e.width * 6, e.height * 6), Image.LANCZOS)
    l = np.asarray(e.convert('L')).astype(float)
    hi = hexc(tint) if tint else np.array([233, 230, 218.])
    a = np.zeros(l.shape + (4,), 'uint8')
    a[..., :3] = np.where((l > 188)[..., None], hi, hi * .88)
    a[..., 3] = (np.clip((l - 105) / 50, 0, 1) * 255).astype('uint8')
    e = Image.fromarray(a)
    w, h = e.size
    for q in quads:
        m, b = [], []
        for (px, py), (u, v) in zip(q, [(0, 0), (w, 0), (w, h), (0, h)]):
            m += [[px, py, 1, 0, 0, 0, -u * px, -u * py], [0, 0, 0, px, py, 1, -v * px, -v * py]]
            b += [u, v]
        im.alpha_composite(e.transform(im.size, Image.PERSPECTIVE, np.linalg.solve(np.array(m, float), np.array(b, float)), Image.BICUBIC))


def cuts(sheet):
    n = (sheet[..., 3] > 60).sum(0)
    w = len(n)
    a = int(w * .33) + int(np.argmin(n[int(w * .33):int(w * .45)]))
    b = int(w * .63) + int(np.argmin(n[int(w * .63):int(w * .74)]))
    out = []
    for x0, x1 in ((0, a), (a, b), (b, w)):
        ys, xs = np.nonzero(sheet[:, x0:x1, 3] > 40)
        out.append((x0 + xs.min() - PAD, ys.min() - PAD, x0 + xs.max() + 1 + PAD, ys.max() + 1 + PAD))
    return out, [(0, a), (a, b), (b, w)]


def crop(sheet_im, box, cols, keep=None):
    """One view, with nothing of its neighbours in the margin."""
    a = np.asarray(sheet_im).copy()
    a[:, :cols[0]] = 0
    a[:, cols[1]:] = 0
    al = a if a.ndim == 2 else a[..., 3]
    good = parts(al > 60, 260)
    if keep is not None:
        good |= keep
    al[~good] = 0
    return Image.fromarray(a).crop(box)


def sweep(im, ship, box):
    """The side view (cropped at box), bent: every column slid up toward the
    ends, and the deck behind the near rail opened."""
    q = SWEEP[ship]
    a = np.asarray(im.convert('RGBa') if im.mode == 'RGBA' else im).astype(float)
    flat = a.ndim == 2
    a = a[..., None] if flat else a
    h, w = a.shape[:2]
    up = q['rise'] + q['bow'] + q['open'] + 30
    x = np.arange(w) + box[0]
    t = (x - q['mid']) / q['half']
    lift = np.where(t < 0, q['rise'], q['bow']) * np.minimum(np.abs(t), 1.35) ** 2
    rail = np.interp(x, *zip(*q['rail'])) - box[1]
    # Past the rail there is no deck: the bowsprit moves up whole.
    rail = rail + np.clip(x - q['rail'][-1][0] + 14, 0, 60) * 2.0
    y = np.arange(h + up)[:, None] - up + lift[None, :]      # where each came from, unbent
    k = q['open']
    d = q['deck']
    src = np.where(y > rail, y, np.where(y > rail - d - k, rail - (rail - y) * d / (d + k), y + k))
    i = np.floor(src).astype(int)
    f = (src - i)[..., None]
    c = np.arange(w)[None, :]
    pad = np.pad(a, [(1, 2), (0, 0), (0, 0)])
    i = np.clip(i, -1, h) + 1
    out = (pad[i, c] * (1 - f) + pad[i + 1, c] * f).round().clip(0, 255).astype('uint8')
    return Image.fromarray(out[..., 0]) if flat else Image.fromarray(out, 'RGBa').convert('RGBA')


def foot(alpha, view):
    """The hull's lowest line across the picture, as shares of its height: her
    own bottom where it runs along, carried on straight past stem and stern
    (whatever overhangs there, the bowsprit too, is out of the water)."""
    h, w = alpha.shape
    solid = alpha > 128
    low = np.where(solid.any(0), h - np.argmax(solid[::-1], 0), -1).astype(float)
    x0 = int(np.argmax(np.where(low < 0, -1, low)))
    step = 10
    def slope(x):
        a, b = max(0, x - step), min(w - 1, x + step)
        return abs(low[b] - low[a]) / (b - a) if low[a] > 0 and low[b] > 0 else 9
    lim = .22 if view == 'side' else .95
    lo = hi = x0
    while lo > 0 and slope(lo - 1) < lim: lo -= 1
    while hi < w - 1 and slope(hi + 1) < lim: hi += 1
    line = low.copy()
    if view == 'side':
        line[:] = low[x0]
    else:
        k = 24
        a = (low[lo + k] - low[lo]) / k
        b = (low[hi] - low[hi - k]) / k
        for x in range(w):
            if x < lo: line[x] = low[lo] + np.clip(a, -.7, .7) * (x - lo)
            if x > hi: line[x] = low[hi] + np.clip(b, -.7, .7) * (x - hi)
        ker = np.ones(31) / 31
        line = np.convolve(np.pad(line, 15, 'edge'), ker, 'valid')
    xs = (np.arange(FOOT) + .5) / FOOT * w
    return [round(float(np.interp(x, np.arange(w), line)) / h, 4) for x in xs], lo / w, hi / w


# How much deeper than her sink she sits amidships, in the sea's units: the water
# cuts across her round bottom instead of following it (Kong: "how they sit in
# the water ... I want it to feel natural"), so her ends still lift clear.
DRAFT = {'sloop': 6.0, 'schooner': 7.0, 'brigantine': 9.0, 'galleon': 9.0, 'man-o-war': 6.0}


def afloat(f, lo, hi, deep, h, sink=None):
    """The foot the water follows. Side on (sink given) it is nearly a straight
    line, bowed a touch, and she meets it only where her bottom reaches it."""
    if sink is not None:
        x, y = (np.arange(FOOT) + .5) / FOOT, np.array(f)
        for _ in range(4):
            line = y.max() - deep / h - .45 * deep / h * np.clip((2 * x - lo - hi) / (hi - lo), -1.3, 1.3) ** 2
            fine = np.linspace(0, 1, 801)
            under = fine[np.interp(fine, x, y) >= np.interp(fine, x, line) - .8 * sink / h]
            lo, hi = float(under[0]), float(under[-1])
        return [round(float(q), 4) for q in line], lo, hi
    u = np.clip(((np.arange(FOOT) + .5) / FOOT - lo) / (hi - lo), 0, 1)
    return [round(float(y - deep / h * np.sin(np.pi * s) ** .7), 4) for y, s in zip(f, u)], lo, hi


def save(im, rel, few):
    if few:
        im = im.quantize(colors=256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE)
    for o in OUTS:
        p = os.path.join(o, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        im.save(p, optimize=True)


def paint_one(job):
    sheet, name, look, quads, boxes, cols, wear, ship, trim = job
    pic = Image.fromarray((dye(sheet, look, quads, wear) if look else plain(sheet, wear)).round().clip(0, 255).astype('uint8'), 'RGBA')
    emblem(pic, quads, look[3] if look else None)
    done = {v: crop(pic, b, c, wear['rope'] > .02) for v, b, c in zip(VIEWS, boxes, cols)}
    done['side'] = sweep(done['side'], ship, boxes[0]).crop(trim)
    for v in VIEWS:
        save(done[v], name + ('' if v == 'side' else '_' + v) + '.png', bool(look) and not look[4])
    return 3


def main():
    quads = json.load(open(os.path.join(SHEETS, '_emblems.json')))
    table = {}
    work = []
    for ship, (k, sink) in SHIPS.items():
        sheet = np.asarray(Image.open(os.path.join(SHEETS, ship + '.png')).convert('RGBA')).astype(float).copy()
        sheet[..., 3] *= parts(sheet[..., 3] > 60, 40)
        boxes, cols = cuts(sheet)
        row = {}
        for v, b, c in zip(VIEWS, boxes, cols):
            if v == 'side':
                a = sweep(crop(Image.fromarray(sheet[..., 3].astype('uint8')), b, c), ship, b)
                x0, y0, x1, y1 = a.point(lambda q: 255 if q > 40 else 0).getbbox()
                trim = (x0 - PAD, y0 - PAD, x1 + PAD, y1 + PAD)
                a = np.asarray(a.crop(trim))
            else:
                a = np.asarray(crop(Image.fromarray(sheet[..., 3].astype('uint8')), b, c))
            f, lo, hi = foot(a, 'near')
            f, lo, hi = afloat(f, lo, hi, DRAFT[ship] / k, a.shape[0], sink / k if v == 'side' else None)
            row[v] = {'w': a.shape[1], 'h': a.shape[0], 'lo': round(lo, 4), 'hi': round(hi, 4), 'foot': f}
        table[ship] = {'k': k, 'sink': sink, 'views': row}
        wear = worn(ship, sheet, boxes, cols)
        jobs = [('ship-hero/%s_v3' % ship, None)] + [('fleet/%s_%s' % (b, ship), l) for b, l in BAYS.items()]
        if ship == 'man-o-war':
            jobs += list(SKINS.items())
        work += [(sheet, name, look, quads[ship], boxes, cols, wear, ship, trim) for name, look in jobs]
    with ThreadPoolExecutor(4) as ex:
        n = sum(ex.map(paint_one, work))
    gd = ['class_name HullViews', 'extends RefCounted', '## Written by tools/hulls.py: do not edit the table by hand.', '## Each ship\'s three pictures (side, near, far): size in pixels, the hull\'s', '## bottom left and right (lo, hi) and along it (foot), as shares; k: pixels to', '## the sea\'s units; sink: how deep she sits.', 'const SHIPS: Dictionary = {']
    for s, r in table.items():
        gd.append('\t"%s": { "k": %s, "sink": %s, "views": {' % (s, r['k'], r['sink']))
        for v in VIEWS:
            d = r['views'][v]
            gd.append('\t\t"%s": { "w": %d, "h": %d, "lo": %s, "hi": %s, "foot": %s },' % (v, d['w'], d['h'], d['lo'], d['hi'], json.dumps(d['foot'])))
        gd.append('\t} },')
    gd.append('}')
    path = os.path.join(GAME, 'game', 'hull_views.gd')
    tail = ''
    if os.path.exists(path):
        old = open(path, encoding='utf-8').read()
        if '# END TABLE' in old:
            tail = old.split('# END TABLE', 1)[1]
    open(path, 'w', encoding='utf-8', newline='\n').write('\n'.join(gd) + '\n# END TABLE' + (tail or '\n'))
    print('%d pictures' % n)


if __name__ == '__main__':
    main()
