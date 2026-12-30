#!/usr/bin/env python3
"""THE HOME HARBOR (Kong, 2026-12-30): one crescent island round a bay, with
every home building on it but the Homestead. Reads the painted land and the
building pictures, and writes what depends on where they stand:

  port_art/sea/harbor-ground.webp the painted land (harbor-land.webp) with each
                                  building's shadow on it: what the sea draws
  port_art/sea/harbor-town.webp   the same with the buildings on it (the title
                                  screen, the sea chart)
  content/port_rules.json         "harbor": each port's place, its pictures and
                                  its stretch of shore (core/sea_scale.gd)

To move a building, change its row here and run:  python tools/harbor.py
"""
import json, os, re
from PIL import Image, ImageFilter
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
GROUND, WIDE, MID = 0.58, 2200.0, (0.0, 142.0)
# picture, foot of it (shares of the land's width and height), width (share)
TOWN = [('den.png', .440, .222, .088), ('parlor.png', .590, .250, .080), ('tavern.png', .350, .405, .125),
        ('tackle.png', .725, .440, .070), ('market.png', .492, .335, .085), ('charting.png', .905, .535, .062)]
# port: the same, then its quay (where she is towed or steered to). These three
# are painted with their own shadow; the town's get theirs below.
PLACES = {'trawl_fleet': ('trawl-harbor-v3.webp', .133, .735, .130, (.300, .78)),
          'trawl_docks': ('tally-house-v2.webp', .205, .560, .100, (.345, .60)),
          'shipyard': ('shipyard-v3.webp', .815, .705, .165, (.67, .745))}
QUAY = (.545, .60)
land = Image.open(ROOT + '/port_art/sea/harbor-land.webp').convert('RGBA')
W, H = land.size
TALL = WIDE * H / W / GROUND
def at(u, v): return [round(MID[0] + (u - .5) * WIDE, 1), round(MID[1] + (v - .5) * TALL, 1)]
def berth(q): p = at(*q); return {'x': p[0], 'y': p[1], 'r': 330}
def pct(u, v):  # of the port's square, which is WIDE each way
    p = at(u, v); r = WIDE / 2
    return round((p[0] - MID[0] + r) / WIDE * 100, 2), round((p[1] - MID[1] + r) / WIDE * 100, 2)
out = {'mainland': {'x': MID[0], 'y': MID[1], 'r': WIDE / 2, 'berth': berth(QUAY),
    'plate': {'art': '/sea/harbor-ground.webp', 'map': '/sea/harbor-town.webp', 'width': 1, 'water': 0.5, 'aspect': round(H / W, 3)},
    'buildings': [dict(zip(('art', 'x', 'y', 'scale'), ('/sea/' + a, *pct(u, v), w))) for a, u, v, w in TOWN],
    'doors': [{'door': 'chart_room', 'name': 'the Chart Room', 'x': at(1.0, .55)[0], 'y': at(1.0, .55)[1]}]}}
for k, (a, u, v, w, q) in PLACES.items():
    p = at(u, v)
    out[k] = {'on': 'mainland', 'x': p[0], 'y': p[1], 'r': 130, 'plate': None, 'berth': berth(q),
              'buildings': [{'art': '/sea/' + a, 'x': 50, 'y': 50, 'scale': round(w * WIDE / 260, 4)}]}
ALL = sorted(TOWN + [x[:4] for x in PLACES.values()], key=lambda b: b[2])
# Each building's shadow, thrown down and to the right (the light is from the
# upper left): its own shape laid flat, kept to the land.
dark = Image.new('L', land.size, 0)
for a, u, v, w in TOWN:
    i = Image.open(ROOT + '/port_art/sea/' + a).convert('RGBA').getchannel('A')
    iw = round(w * W); ih = round(i.height * w * W / i.width)
    i = i.resize((iw, ih), Image.LANCZOS)
    flat = max(4, round(ih * .42)); lean = round(iw * .30)
    i = i.resize((iw, flat)).transform((iw + lean, flat), Image.AFFINE, (1, lean / flat, -lean, 0, 1, 0)).transpose(Image.FLIP_TOP_BOTTOM)
    # (Laid down toward the viewer from the foot of the far wall.)
    i = i.transpose(Image.FLIP_TOP_BOTTOM)
    dark.paste(255, (round(u * W - iw / 2 + iw * .06), round(v * H - flat * .93)), i)
dark = dark.filter(ImageFilter.GaussianBlur(1.2)).point(lambda k: round(k * .30))
la = land.getchannel('A')
ground = Image.composite(Image.new('RGB', land.size, (26, 44, 40)), land.convert('RGB'), dark).convert('RGBA')
ground.putalpha(la)
ground.save(ROOT + '/port_art/sea/harbor-ground.webp', quality=92)
town = ground.copy()
for a, u, v, w in ALL:
    i = Image.open(ROOT + '/port_art/sea/' + a).convert('RGBA')
    i = i.resize((round(w * W), round(i.height * w * W / i.width)), Image.LANCZOS)
    town.alpha_composite(i, (round(u * W - i.width / 2), round(v * H - i.height)))
town.save(ROOT + '/port_art/sea/harbor-town.webp', quality=90)
# (Where its name goes on the chart: under its own end, clear of the Homestead.)
out['shipyard']['sign'] = 'under'
f = ROOT + '/content/port_rules.json'
s = open(f, encoding='utf8', newline='').read()
row = '  "harbor": ' + json.dumps(out) + ',\n'
s = re.sub(r'  "harbor": .*\n', lambda _: row, s) if '\n  "harbor": ' in s else s.replace('  "portAt": ', '  "_harbor": "THE HOME HARBOR (Kong, 2026-12-30): one crescent island round a bay. Written by tools/harbor.py; laid over the ports in core/sea_scale.gd. on: a port that stands on another\'s land.",\n' + row + '  "portAt": ', 1)
json.loads(s); open(f, 'w', encoding='utf8', newline='').write(s)
print(out)
