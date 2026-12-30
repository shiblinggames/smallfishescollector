#!/usr/bin/env python3
"""THE NORTHERN STRONGHOLD (Kong, 2026-12-30): the Crew Hall, the Gunwharf and
the Posting House on one rugged island, round an inlet a ship can sail up. The
Gunwharf holds the land; the other two stand on it ("on"). Its picture is
port_art/sea/stronghold-land.webp; this writes the "stronghold" row of
content/port_rules.json (laid over the ports in core/sea_scale.gd).

To move a building, change its row here and run:  python tools/stronghold.py
(The hall, its yard and its stores keep their places round the hall's own
middle: port_rules seaHall.)
"""
import json, os, re
from PIL import Image
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
# Up and to the left of the arch, clear of it and of the way out.
GROUND, WIDE, MID = 0.58, 2100.0, (-1900.0, -4900.0)
W, H = Image.open(ROOT + '/port_art/sea/stronghold-land.webp').size
TALL = WIDE * H / W / GROUND
# shares of the picture: where it stands (its foot), how wide, and its quay
GUNWHARF = (.770, .655, .205, (.80, 1.06))
POSTING = (.170, .580, .092, (.08, .93))
HALL = (.490, .280, 500, (.42, .99))   # its middle, and its own r
def at(u, v): return [round(MID[0] + (u - .5) * WIDE, 1), round(MID[1] + (v - .5) * TALL, 1)]
def berth(q): p = at(*q); return {'x': p[0], 'y': p[1], 'r': 330}
g, r = at(*GUNWHARF[:2]), WIDE / 2
h, p = at(*HALL[:2]), at(*POSTING[:2])
out = {
    # mark: where its name points on the chart, being the land's own port too.
    # nick: how small a bight a hull still sails into, so the inlet stays open.
    'gunwharf': {'x': MID[0], 'y': MID[1], 'r': r, 'mark': g, 'sign': 'under', 'berth': berth(GUNWHARF[3]),
        'plate': {'art': '/sea/stronghold-land.webp', 'width': 1, 'water': 0.5, 'aspect': round(H / W, 3), 'nick': 15},
        'buildings': [{'art': '/sea/gunwharf-v3.webp', 'x': round((g[0] - MID[0] + r) / WIDE * 100, 2), 'y': round((g[1] - MID[1] + r) / WIDE * 100, 2), 'scale': GUNWHARF[2]}]},
    'crew_hall': {'on': 'gunwharf', 'x': h[0], 'y': h[1], 'r': HALL[2], 'plate': None, 'berth': berth(HALL[3])},
    'posting_house': {'on': 'gunwharf', 'x': p[0], 'y': p[1], 'r': 130, 'plate': None, 'berth': berth(POSTING[3]),
        'buildings': [{'art': '/sea/posting-house-v3.webp', 'x': 50, 'y': 50, 'scale': round(POSTING[2] * WIDE / 260, 4)}]},
}
f = ROOT + '/content/port_rules.json'
s = open(f, encoding='utf8', newline='').read()
row = '  "stronghold": ' + json.dumps(out) + ',\n'
s = re.sub(r'  "stronghold": .*\n', lambda _: row, s) if '\n  "stronghold": ' in s else s.replace('  "portAt": ', '  "_stronghold": "THE NORTHERN STRONGHOLD (Kong, 2026-12-30): the Crew Hall, Gunwharf and Posting House on one island. Written by tools/stronghold.py; laid over the ports in core/sea_scale.gd, as harbor is.",\n' + row + '  "portAt": ', 1)
json.loads(s)
open(f, 'w', encoding='utf8', newline='').write(s)
print(json.dumps(out, indent=1))
