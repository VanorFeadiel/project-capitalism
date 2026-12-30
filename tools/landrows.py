"""Turns a survey (label grid + facts per section) into the rows of the mod's data files. Used by make_mod.py and raven.py."""
import collections
TOWNS = ["Louisville", "Valley Station", "West Point", "Muldraugh", "Riverside", "Rosewood", "March Ridge", "Brandenburg", "Ekron", "Irvington", "Echo Creek", "Fallas Lake"]
KIND = {"mall": 1, "block": 2, "lot": 3, "road": 4, "wood": 5}
CH = [c for c in range(35, 127) if c != 92]                 # printable, without quote and backslash
wild = lambda cx, cy: -(cx * 100 + cy + 1)                  # a cell without buildings or roads is one woodland section
def facts(lab, S, W, P, cells, there):
    """there: all cells of the map. For each section: a point inside it, the map cells it spans, and the woodland cells it touches"""
    inside, span, outer = {}, {}, collections.defaultdict(set)
    for cx, cy in cells:
        for y in range(cy * 64, cy * 64 + 64):
            for x in range(cx * 64, cx * 64 + 64):
                i = lab[y * W + x]; s = S[i]; d = (x * P + 2 - s["x"]) ** 2 + (y * P + 2 - s["y"]) ** 2
                if i not in inside or d < inside[i][0]: inside[i] = (d, x * P + 2, y * P + 2)
                a = span.get(i); span[i] = (cx, cy, cx, cy) if not a else (min(a[0], cx), min(a[1], cy), max(a[2], cx), max(a[3], cy))
        for dx, dy, line in ((-1, 0, [(0, t) for t in range(64)]), (1, 0, [(63, t) for t in range(64)]), (0, -1, [(t, 0) for t in range(64)]), (0, 1, [(t, 63) for t in range(64)])):
            o = (cx + dx, cy + dy)
            if o not in cells and o in there:
                for x, y in line: outer[lab[(cy * 64 + y) * W + cx * 64 + x]].add(wild(*o))
    return inside, span, outer
def cell_row(lab, W, num, cx, cy):
    """64x64 squares, run-length coded; also how many sections there are in the cell"""
    flat = [lab[y * W + x] for y in range(cy * 64, cy * 64 + 64) for x in range(cx * 64, cx * 64 + 64)]
    pal = list(dict.fromkeys(flat)); at = {v: k for k, v in enumerate(pal)}; out = []; k = 0
    assert len(pal) <= len(CH), "too many sections in one cell"
    while k < 4096:
        e = k
        while e < 4096 and flat[e] == flat[k] and e - k < len(CH): e += 1
        out.append(chr(CH[at[flat[k]]]) + chr(CH[e - k - 1])); k = e
    return "[%d]={\"%s\",{%s}}," % (cx * 100 + cy, "".join(out), ",".join(str(num[v]) for v in pal)), len(pal)
def section_row(i, s, num, towns, inside, span, outer):
    name = (s["street"] or "").replace('"', "'").replace("\\", ""); _, x, y = inside[i]
    return "{%d,%d,%d,%d,%d,%d,\"%s\",{%s},{%s}}," % (KIND[s["kind"]], towns.index(s["town"]) + 1 if s["town"] else 0, s["tiles"], s["area"], x, y, name, ",".join(map(str, span[i])), ",".join(map(str, sorted(num[n] for n in s["nb"]) + sorted(outer.get(i, ())))))
