"""Cuts Knox County into sections that can be bought: town blocks, country lots, roads, woodland.
Works on a grid of 4x4-tile pixels. Result: work/sections.pkl (label grid + facts per section). About half a minute."""
import sys, time, pickle, pathlib, collections, xml.etree.ElementTree as ET
from array import array
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from probe_lots import parse, M
T0 = time.time(); say = lambda *a: print("%5.1fs" % (time.time() - T0), *a, flush=True)
WORK = pathlib.Path(__file__).parent.parent / "work"; WORK.mkdir(exist_ok=True)
P = 4; CPX = 256 // P; NX, NY = 78, 63; W, H = NX * CPX, NY * CPX
BLOCK_MAX = 90000 // (P * P)        # a street-bounded area up to this many tiles is one town block
TINY = 400 // (P * P)               # smaller scraps join a neighbour
LOT_MARGIN = 5                      # country buildings get this many pixels of land around them
CUT_ABOVE = 14000 // (P * P)        # larger blocks and lots are split along the gaps (small streets) between buildings
HALF_MIN = 2200 // (P * P)          # no piece smaller than this
FORCE_ABOVE = None                  # raven.py: larger ones without a gap right across are split between the buildings all the same
MALL = [(13500, 1255, 13680, 1490), (13676, 1340, 13776, 1490)]   # Grand Ohio Mall with its car park, after the original challenge's map
TOWNS = [("Louisville", 13077, 2238, 2600), ("Valley Station", 13447, 5278, 1300), ("West Point", 11654, 6864, 1300), ("Muldraugh", 10754, 9926, 1500),
         ("Riverside", 6450, 5430, 1300), ("Rosewood", 8159, 11661, 1100), ("March Ridge", 10130, 12801, 900), ("Brandenburg", 2056, 6070, 1300), ("Ekron", 634, 9746, 1100),
         ("Irvington", 2427, 14185, 1200), ("Echo Creek", 3589, 10952, 900), ("Fallas Lake", 7253, 8279, 900)]

def load():
    c = WORK / "headers.pkl"
    if c.exists(): return pickle.load(open(c, "rb"))
    out = {}
    for p in M.glob("*.lotheader"):
        r = parse(p); cx, cy = map(int, p.stem.split("_")); out[cx, cy] = (r["rooms"], r["blds"])
    pickle.dump(out, open(c, "wb")); return out

def components(grid, split=False):
    """Connected areas of the 1-pixels, as runs. split: never join across a map cell border."""
    runs, rows, parent = [], [], []
    def find(i):
        while parent[i] != i: parent[i] = parent[parent[i]]; i = parent[i]
        return i
    prev = []
    for y in range(H):
        row = bytes(grid[y * W:(y + 1) * W]); cur = []; x = row.find(1)
        while x >= 0:
            e = row.find(0, x); e = W if e < 0 else e
            while x < e:
                s = min(e, (x // CPX + 1) * CPX) if split else e
                cur.append((x, s, len(parent))); runs.append((y, x, s)); parent.append(len(parent)); x = s
            x = row.find(1, e) if e < W else -1
        if not (split and y % CPX == 0):
            i = j = 0
            while i < len(prev) and j < len(cur):
                a, b = prev[i], cur[j]
                if a[0] < b[1] and b[0] < a[1]:
                    p, q = find(a[2]), find(b[2])
                    if p != q: parent[q] = p
                if a[1] < b[1]: i += 1
                else: j += 1
        prev = cur
    comp = collections.defaultdict(list)
    for i, r in enumerate(runs): comp[find(i)].append(r)
    return list(comp.values())
area = lambda rs: sum(e - s for _, s, e in rs)

def main():
    hdr = load(); say("headers", len(hdr))
    active = bytearray(W * H); road = bytearray(W * H); streets = []
    for s in ET.parse(M / "streets.xml").getroot().iter("street"):
        streets.append((s.get("name") or "Road", float(s.get("width") or 8), [(float(p.get("x")), float(p.get("y"))) for p in s.iter("point")]))
    cells = set(c for c, (rm, _) in hdr.items() if any(n.lower() != "emptyoutside" for n, _, _ in rm)); near = {}
    for si, (_, w, pts) in enumerate(streets):
        rad = max(w / 2, 3.2) / P + 0.35
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            ax, ay, bx, by = ax / P, ay / P, bx / P, by / P; L = max(abs(bx - ax), abs(by - ay)); n = int(L * 2) + 1
            for i in range(n + 1):
                x, y = ax + (bx - ax) * i / n, ay + (by - ay) * i / n
                for yy in range(int(y - rad), int(y + rad) + 1):
                    for xx in range(int(x - rad), int(x + rad) + 1):
                        if (xx + .5 - x) ** 2 + (yy + .5 - y) ** 2 <= rad * rad and 0 <= xx < W and 0 <= yy < H:
                            k = yy * W + xx
                            if not road[k]: road[k] = 1; near[k] = si; cells.add((xx // CPX, yy // CPX))
    say("streets", len(streets), "cells in play", len(cells))
    for cx, cy in cells:
        for y in range(cy * CPX, (cy + 1) * CPX): k = y * W + cx * CPX; active[k:k + CPX] = b"\1" * CPX
    # buildings: list of pixel rects, one list per building
    blds, rects = [], []
    for (cx, cy), (rooms, bl) in hdr.items():
        for b in bl:
            px = set()
            for ri in b:
                n, lev, rs = rooms[ri]
                if n.lower() == "emptyoutside": continue
                for x, y, w, h in rs:
                    x += cx * 256; y += cy * 256; rects.append((x, y, w, h, lev, n))
                    if lev >= 0: px.update(yy * W + xx for yy in range(y // P, (y + h - 1) // P + 1) for xx in range(x // P, (x + w - 1) // P + 1))
            if px: blds.append(px)
    say("buildings", len(blds), "room rects", len(rects))
    lab = array("i", bytes(4 * W * H)); kind = [None]                          # 0 = not decided yet
    def paint(rs, i):
        for y, s, e in rs: lab[y * W + s:y * W + e] = array("i", [i]) * (e - s)
    free = bytearray(a & (r ^ 1) for a, r in zip(active, road)); big = bytearray(W * H); tiny = 0
    for rs in components(free):
        a = area(rs)
        edge = a > BLOCK_MAX or any(s == 0 or e == W or not active[y * W + s - 1] or not active[y * W + e - (e == W)] for y, s, e in rs)
        if edge:
            for y, s, e in rs: big[y * W + s:y * W + e] = b"\1" * (e - s)
        elif a < TINY: tiny += 1
        else: kind.append("block"); paint(rs, len(kind) - 1)
    say("blocks", len(kind) - 1, "scraps", tiny)
    lots = bytearray(W * H)
    for px in blds:
        xs = [k % W for k in px]; ys = [k // W for k in px]; x0, x1 = max(0, min(xs) - LOT_MARGIN), min(W, max(xs) + LOT_MARGIN + 1)
        if not big[ys[0] * W + xs[0]] and not any(big[k] for k in px): continue
        for y in range(max(0, min(ys) - LOT_MARGIN), min(H, max(ys) + LOT_MARGIN + 1)): lots[y * W + x0:y * W + x1] = b"\1" * (x1 - x0)
    lots = bytearray(a & b for a, b in zip(lots, big)); n0 = len(kind)
    for rs in components(lots):
        if area(rs) < TINY: continue
        kind.append("lot"); paint(rs, len(kind) - 1)
    say("country lots", len(kind) - n0)
    for px in blds:                                                            # a building is never cut in two
        c = collections.Counter(lab[k] for k in px); c.pop(0, None)
        if c:
            t = c.most_common(1)[0][0]
            for k in px: lab[k] = t
    # ---- split what is too large
    inside = collections.defaultdict(list)
    for px in blds:
        t = lab[next(iter(px))]
        if t: xs = [k % W for k in px]; ys = [k // W for k in px]; inside[t].append((min(xs), min(ys), max(xs), max(ys)))
    where = collections.defaultdict(list)
    for k in range(W * H):
        if lab[k]: where[lab[k]].append(k)
    def cut(ks, bs):
        """the best straight gap: wide, near the middle, crossing no building"""
        if len(ks) <= CUT_ABOVE or len(bs) < 2: return None
        best = None
        for ax in (0, 1):
            n = collections.Counter((k % W, k // W)[ax] for k in ks); lo, hi = min(n), max(n); busy = set()
            for b in bs: busy.update(range(b[ax], b[ax + 2] + 1))
            left = 0; a = None
            for v in range(lo, hi + 2):
                if v <= hi and v not in busy: a = v if a is None else a
                else:
                    if a is not None and v <= hi and v - a >= 2:
                        m = (a + v) // 2; l = sum(c for q, c in n.items() if q < m)
                        if min(l, len(ks) - l) >= HALF_MIN:
                            score = min(v - a, 6) * (min(l, len(ks) - l) / len(ks)) ** .5
                            if not best or score > best[0]: best = (score, ax, m)
                    a = None
        return best
    of = {k: n for n, px in enumerate(blds) for k in px} if FORCE_ABOVE else {}
    mid = {n: (sum(k % W for k in px) / len(px), sum(k // W for k in px) / len(px)) for n, px in enumerate(blds)} if FORCE_ABOVE else {}
    def force(ks):
        """the line in the middle that crosses the fewest buildings; each building goes whole to the side of its centre"""
        if not FORCE_ABOVE or len(ks) <= FORCE_ABOVE or len({of[k] for k in ks if k in of}) < 2: return None
        best = None
        for ax in (0, 1):
            n = collections.Counter((k % W, k // W)[ax] for k in ks); hit = collections.Counter((k % W, k // W)[ax] for k in ks if k in of); left = 0
            for v in sorted(n):
                if min(left, len(ks) - left) >= .3 * len(ks) and (not best or hit[v] / n[v] < best[0]): best = (hit[v] / n[v], ax, v)
                left += n[v]
        if not best: return None
        _, ax, m = best; far = [k for k in ks if (mid[of[k]][ax] if k in of else (k % W, k // W)[ax]) >= m]
        return (far, None) if HALF_MIN <= len(far) <= len(ks) - HALF_MIN else None
    def halves(ks):
        f = force(ks)
        if not f: return None
        s = set(f[0]); a = [k for k in ks if k not in s]; out = []
        for part in (a, f[0]):
            g = collections.defaultdict(list)
            for k in part:
                if k in of: g[of[k]].append(k)
            out.append((part, [(min(k % W for k in q), min(k // W for k in q), max(k % W for k in q), max(k // W for k in q)) for q in g.values()]))
        return out
    pieces = 0; todo = [(i, where[i], inside[i]) for i in range(1, len(kind))]
    while todo:
        i, ks, bs = todo.pop(); b = cut(ks, bs)
        if not b:
            two = halves(ks)
            if two:
                kind.append(kind[i]); j = len(kind) - 1; pieces += 1
                for k in two[1][0]: lab[k] = j
                todo.append((i, *two[0])); todo.append((j, *two[1]))
            continue
        _, ax, m = b; far = [k for k in ks if (k % W, k // W)[ax] >= m]; kind.append(kind[i]); j = len(kind) - 1; pieces += 1
        for k in far: lab[k] = j
        todo.append((i, [k for k in ks if (k % W, k // W)[ax] < m], [q for q in bs if q[ax] < m])); todo.append((j, far, [q for q in bs if q[ax] >= m]))
    say("splits", pieces)
    kind.append("mall"); mall = len(kind) - 1
    old = {lab[yy * W + xx] for x0, y0, x1, y1 in MALL[:1] for yy in range(y0 // P, 1400 // P) for xx in range(x0 // P, x1 // P)} - {0}
    for k in range(1200 // P * W, 1500 // P * W):
        if lab[k] in old and kind[lab[k]] == "lot": lab[k] = mall
    for x0, y0, x1, y1 in MALL:
        for yy in range(y0 // P, y1 // P):
            for xx in range(x0 // P, x1 // P):
                k = yy * W + xx
                if not road[k] and (lab[k] == 0 or kind[lab[k]] == "lot"): lab[k] = mall
    def spread(src, ok, depth):
        f = src
        for _ in range(depth):
            g = []
            for k in f:
                t = lab[k]
                for q in (k - 1, k + 1, k - W, k + W):
                    if 0 <= q < W * H and lab[q] == 0 and ok(q): lab[q] = t; g.append(q)
            f = g
    isblock = [False] + [k in ("block", "mall") for k in kind[1:]]
    spread([k for k in range(W * H) if active[k] and isblock[lab[k]]], lambda q: road[q] or (active[q] and not big[q]), 7)   # a block owns its half of the street
    say("frontage done")
    left = bytearray(W * H); seeds = [k for k in near if lab[k] == 0]
    for k in seeds: left[k] = 1
    f = seeds
    for _ in range(2):                                                         # verges
        g = []
        for k in f:
            for q in (k - 1, k + 1, k - W, k + W):
                if 0 <= q < W * H and not left[q] and lab[q] == 0 and active[q]: left[q] = 1; g.append(q)
        f = g
    n0 = len(kind); sname = {}
    for rs in components(left, split=True):
        kind.append("road"); i = len(kind) - 1; paint(rs, i)
        c = collections.Counter(near[y * W + x] for y, s, e in rs for x in range(s, e) if y * W + x in near)
        if c: sname[i] = streets[c.most_common(1)[0][0]][0]
    say("road sections", len(kind) - n0)
    wood = {}
    for cx, cy in cells:
        i = 0
        for y in range(cy * CPX, (cy + 1) * CPX):
            for k in range(y * W + cx * CPX, y * W + (cx + 1) * CPX):
                if lab[k] == 0:
                    if not i: kind.append("wood"); i = len(kind) - 1; wood[i] = (cx, cy)
                    lab[k] = i
    say("woodland remainders", len(wood))
    # ---- facts
    tiles = collections.Counter(); names = collections.defaultdict(collections.Counter)
    for x, y, w, h, lev, n in rects:
        for yy in range(y // P, (y + h - 1) // P + 1):
            hh = min(y + h, yy * P + P) - max(y, yy * P)
            for xx in range(x // P, (x + w - 1) // P + 1):
                a = hh * (min(x + w, xx * P + P) - max(x, xx * P)); t = lab[yy * W + xx]; tiles[t] += a; names[t][n] += a
    size = collections.Counter(lab); size.pop(0, None); sx, sy = collections.Counter(), collections.Counter()
    side = collections.defaultdict(collections.Counter)
    for k, si in near.items(): side[lab[k]][streets[si][0]] += 1
    nb = collections.defaultdict(set)
    for y in range(H):
        row = lab[y * W:(y + 1) * W]
        if not any(row): continue
        pairs = set(zip(row, row[1:]))
        if y + 1 < H: pairs |= set(zip(row, lab[(y + 1) * W:(y + 2) * W]))
        for a, b in pairs:
            if a != b and a and b: nb[a].add(b); nb[b].add(a)
        for x, t in enumerate(row):
            if t: sx[t] += x; sy[t] += y
    S = {}
    for i in range(1, len(kind)):
        if not size[i]: continue
        cx, cy = sx[i] / size[i] * P, sy[i] / size[i] * P; town = None
        if kind[i] in ("block", "lot", "mall"):
            d, town = min((((cx - x) ** 2 + (cy - y) ** 2) ** .5 / r, n) for n, x, y, r in TOWNS)
            if d > 1: town = None
        S[i] = dict(kind=kind[i], town=town, x=cx, y=cy, area=size[i] * P * P, tiles=tiles[i], street=sname.get(i) or (side[i].most_common(1)[0][0] if side[i] else None),
                    rooms=names[i], nb=sorted(nb[i]), cell=wood.get(i))
    pickle.dump(dict(lab=lab, S=S, W=W, H=H, P=P, cells=cells), open(WORK / "sections.pkl", "wb"))
    say("saved")
    for k in ("mall", "block", "lot", "road", "wood"):
        v = [s for s in S.values() if s["kind"] == k]; print("%-6s %5d  building tiles %8d  without building %d" % (k, len(v), sum(s["tiles"] for s in v), sum(not s["tiles"] for s in v)))
    c = collections.defaultdict(lambda: [0, 0, 0, 0])
    for s in S.values():
        if s["kind"] in ("block", "lot"): q = c[s["town"]]; q[s["kind"] == "lot"] += 1; q[2] += s["tiles"]; q[3] = max(q[3], s["tiles"])
    for t, q in c.items(): print("  %-15s blocks %4d lots %4d tiles %8d biggest %d" % (t, *q))
if __name__ == "__main__": main()
