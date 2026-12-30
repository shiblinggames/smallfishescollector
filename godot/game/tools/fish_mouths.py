# Where each fish's mouth is in its picture (shares of the whole picture), so
# game/reel_fight.gd can point it the right way and hang it from the line.
# Most face left; the rest are named here. Writes port_rules.json "fishMouth".
#   python tools/fish_mouths.py    (from godot/game)
import glob, json, re
from PIL import Image
RIGHT = """albacore-tuna archerfish atlantic-bluefin-tuna atlantic-halibut atlantic-herring atlantic-salmon barramundi black-marlin
blacktip-shark blue-marlin blue-tang bluegill bonefish bonito brook-trout bull-shark chinook-salmon clownfish european-anchovy fangtooth
flounder flying-fish frilled-shark goliath-grouper goliath-tigerfish great-longbill great-runaway grenadier grouper halibut largemouth-bass
megalodon mudskipper needlefish pacific-halibut pacific-sardine pelican-eel permit pufferfish rainbow-trout smallmouth-bass triggerfish""".split()
# In shares of the painted part: heads that are not at the edge, and those that hang by the top.
AT = {"basilosaurus": (.97, .82), "electric-eel": (.97, .88), "mosasaurus": (.97, .52), "oarfish": (.97, .36), "plesiosaurus": (.97, .15),
      "european-eel": (.1, .12), "snipe-eel": (0, .15), "anglerfish": (.1, .62), "black-dragonfish": (.04, .62), "great-nightlight": (.1, .4),
      "pacific-hagfish": (.08, .74), "sea-lamprey": (.08, .45), "hammerhead-shark": (.2, .9), "gulper-eel": (.02, .28), "lionfish": (.02, .5),
      "chambered-nautilus": (.5, .02), "bigfin-squid": (.88, .02), "firefly-squid": (.95, .02), "giant-squid": (.03, .03), "vampire-squid": (.75, .02),
      "dumbo-octopus": (.36, .02), "vent-octopus": (.63, .02), "manta-ray": (.6, .1), "spotted-eagle-ray": (.5, .01), "stingray": (.5, .01),
      "seahorse": (.4, .01), "yeti-crab": (.5, .1), "atlantic-sailfish": (.9, .01), "sailfish": (.05, .01), "dragonfish": (.04, .7)}
out = {}
for f in sorted(glob.glob("art/fish/*.png")):
    n = re.split(r"[\\/]", f)[-1][:-4]
    im = Image.open(f).convert("RGBA"); a = im.split()[3].point(lambda v: 255 if v > 90 else 0)
    x0, y0, x1, y1 = a.getbbox(); w, h = x1 - x0, y1 - y0
    if n in AT:
        x, y = x0 + AT[n][0] * w, y0 + AT[n][1] * h
    else:
        r = n in RIGHT; band = max(2, int(w * .03))
        c = a.crop((x1 - band, y0, x1, y1) if r else (x0, y0, x0 + band, y1)).getbbox()
        x, y = (x1 - 1 if r else x0), y0 + (c[1] + c[3]) / 2
    out[n] = [round(x / im.width, 3), round(y / im.height, 3)]
p = "content/port_rules.json"; b = open(p, "rb").read(); crlf = b"\r\n" in b; s = b.decode("utf8").replace("\r\n", "\n")
s = re.sub(r'  "_fishMouth".*\n  "fishMouth".*\n', "", s)
k = '  "_fishTricks"'; assert s.count(k) == 1
s = s.replace(k, '  "_fishMouth": "Where each fish\'s mouth is in its picture, as shares of it. Made by tools/fish_mouths.py; run it when a fish is redrawn.",\n  "fishMouth": %s,\n' % json.dumps(out) + k)
json.loads(s); open(p, "wb").write((s.replace("\n", "\r\n") if crlf else s).encode("utf8")); print(len(out), "mouths")
