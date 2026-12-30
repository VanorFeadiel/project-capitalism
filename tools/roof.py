"""The mall floor by floor: where there is roof to land on, and which stairs reach it. Writes work/mall_levels.pkl."""
import sys, struct, pickle, pathlib, collections
from multiprocessing import Pool
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from probe_lots import M
WORK = pathlib.Path(__file__).parent.parent / "work"; X0, X1, Y0, Y1 = 13500, 13690, 1245, 1425
def cell(c):
    cx, cy, rooms = c; b = (M / f"{cx}_{cy}.lotheader").read_bytes(); o = 12; T = []; up = struct.unpack_from
    for _ in range(up("<i", b, 8)[0]): e = b.index(b"\n", o); T.append(b[o:e].decode("utf8", "replace").strip()); o = e + 1
    lo, hi = up("<ii", b, o + 8); at = {}; out = {}
    for n, lev, rs in rooms:
        for x, y, w, h in rs:
            for xx in range(x, x + w):
                for yy in range(y, y + h): at[xx, yy, lev] = n
    b = (M / f"world_{cx}_{cy}.lotpack").read_bytes()
    for ch in range(1024):
        o = up("<i", b, 12 + ch * 8)[0]; bx, by = ch // 32 * 8, ch % 32 * 8; skip = 0
        for z in range(lo, hi + 1):
            for sq in range(64):
                if skip: skip -= 1; continue
                n = up("<i", b, o)[0]; o += 4
                if n == -1:
                    skip = up("<i", b, o)[0]; o += 4
                    if skip > 0: skip -= 1; continue
                if n > 1:
                    x, y = bx + sq // 8, by + sq % 8; ids = up("<%di" % (n - 1), b, o + 4); o += 4 * n
                    wx, wy = cx * 256 + x, cy * 256 + y
                    if X0 <= wx < X1 and Y0 <= wy < Y1: out[wx, wy, z] = (at.get((x, y, z), ""), [T[i] for i in ids])
    return out
if __name__ == "__main__":
    hdr = pickle.load(open(WORK / "headers.pkl", "rb")); L = {}
    ext = collections.defaultdict(list)
    for (cx, cy), (rooms, _) in hdr.items():
        if 50 <= cx <= 54 and 3 <= cy <= 6:
            for n, lev, rs in rooms:
                for x, y, w, h in rs:
                    for dx in range(x // 256, (x + w - 1) // 256 + 1):
                        for dy in range(y // 256, (y + h - 1) // 256 + 1): ext[cx + dx, cy + dy].append((n, lev, [(x - dx * 256, y - dy * 256, w, h)]))
    with Pool(4) as p:
        for o in p.map(cell, [(cx, cy, ext[cx, cy]) for cx in (52, 53) for cy in (4, 5)]): L.update(o)
    pickle.dump(L, open(WORK / "mall_levels.pkl", "wb")); zs = sorted({k[2] for k in L}); print("levels", zs)
    isfloor = lambda t: "floor" in t or "roofs" in t or t.startswith("blends")
    for z in zs:
        q = {k: v for k, v in L.items() if k[2] == z}; r = sum(1 for v in q.values() if v[0]); f = sum(1 for v in q.values() if not v[0] and any(isfloor(t) for t in v[1]))
        st = collections.Counter(t for v in q.values() for t in v[1] if "stair" in t.lower() or "ladder" in t.lower() or "escalat" in t.lower())
        print("z", z, "squares", len(q), "in rooms", r, "floor outside rooms", f, "stairs/ladders", dict(st.most_common(8)))
        if z:
            print("  tiles outside rooms", collections.Counter(t.rsplit("_", 1)[0] for v in q.values() if not v[0] for t in v[1]).most_common(12))
            print("  stairs at", sorted({(k[0] // 4 * 4, k[1] // 4 * 4) for k, v in q.items() if any("stair" in t.lower() for t in v[1])})[:30])
    for z in zs:
        if z < 1: continue
        print("level", z)                                                       # one letter for 4x4 tiles: r room, F floor without a room, S stairs
        for y in range(Y0, Y1, 5):
            s = ""
            for x in range(X0, X1, 3):
                g = [L.get((x + i, y + j, z)) for i in range(3) for j in range(5)]; g = [v for v in g if v]
                s += "S" if any("stair" in t.lower() for v in g for t in v[1]) else "." if not g else "r" if sum(1 for v in g if v[0]) * 2 >= len(g) else "F" if any(isfloor(t) for v in g for t in v[1]) else "?"
            print(s, y)
