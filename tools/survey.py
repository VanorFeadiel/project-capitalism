"""Counts building floor tiles (all floors) per 256x256 cell, and road length per cell. Prints a survey; writes nothing."""
import sys, collections, xml.etree.ElementTree as ET, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from probe_lots import parse, M
C = 256
OUT = {"emptyoutside", "emptyOutside"}
tiles, rooms, names, levels = collections.Counter(), collections.Counter(), collections.Counter(), collections.Counter()
allcells = set()
for p in M.glob("*.lotheader"):
    cx, cy = map(int, p.stem.split("_")); allcells.add((cx, cy)); r = parse(p)
    for n, lev, rects in r["rooms"]:
        names[n] += 1
        if n.lower() == "emptyoutside": continue
        for x, y, w, h in rects:
            x0, y0 = cx * C + x, cy * C + y
            for gx in range(x0 // C, (x0 + w - 1) // C + 1):
                for gy in range(y0 // C, (y0 + h - 1) // C + 1):
                    a = (min(x0 + w, gx * C + C) - max(x0, gx * C)) * (min(y0 + h, gy * C + C) - max(y0, gy * C))
                    tiles[gx, gy] += a; levels[lev] += a
print("cells", len(allcells), "built cells", len(tiles), "total tiles", sum(tiles.values()))
print("levels", sorted(levels.items()))
v = sorted(tiles.values()); q = lambda f: v[int(f * (len(v) - 1))]
print("tiles per built cell: min %d, 25%% %d, median %d, 75%% %d, 90%% %d, max %d" % (v[0], q(.25), q(.5), q(.75), q(.9), v[-1]))
print("top", tiles.most_common(12))
print("mall cells", {k: tiles[k] for k in [(54, 22), (54, 23), (53, 22), (55, 22), (54, 21)]})
print("odd rooms", [(n, c) for n, c in names.items() if "outside" in n.lower() or n.lower() in ("empty", "")])
root = ET.parse(M / "streets.xml").getroot(); road = collections.Counter(); who = collections.defaultdict(collections.Counter)
for s in root.iter("street"):
    pts = [(float(p.get("x")), float(p.get("y"))) for p in s.iter("point")]
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        L = ((bx - ax) ** 2 + (by - ay) ** 2) ** .5; n = max(1, int(L / 4))
        for i in range(n):
            t = (i + .5) / n; k = (int((ax + (bx - ax) * t) // C), int((ay + (by - ay) * t) // C)); road[k] += L / n; who[k][s.get("name")] += L / n
print("streets", len(list(root.iter("street"))), "cells with a street", len(road), "built and street", len(set(road) & set(tiles)), "built without street", len(set(tiles) - set(road)))
print("mall roads", who[54, 22].most_common(5), who[54, 23].most_common(5))
xs = [k[0] for k in allcells]; ys = [k[1] for k in allcells]
for y in range(min(ys), max(ys) + 1):
    print("%3d " % y + "".join((" " if (x, y) not in allcells else "." if not tiles[x, y] and not road[x, y] else "-" if not tiles[x, y] else "o" if tiles[x, y] < 500 else "O" if tiles[x, y] < 4000 else "#") for x in range(min(xs), max(xs) + 1)))
