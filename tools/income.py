"""Expected value of the currency items in each section's containers (loot rarity setting = 1, zombies and bags not counted).
Walks the map with 8 processes; also collects free squares for spawning and landing round the mall."""
import sys, struct, pickle, pathlib, collections, time
from multiprocessing import Pool
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from probe_lots import M
from money_survey import table, G
HERE = pathlib.Path(__file__).parent; WORK = HERE.parent / "work"
def values():
    v = {}
    for l in open(HERE.parent / "source" / "currency.txt", encoding="utf8"):
        l = l.split("#")[0].split()
        if len(l) >= 2: v[l[0]] = float(l[1]) * (20 if l[0] == "CigarettePack" else 1)
    return v
def tiledefs():
    c = {}; D = G / "tile_definitions"
    for f in ("newtiledefinitions.tiles", "tiledefinitions_erosion.tiles", "tiledefinitions_overlays.tiles", "tiledefinitions_noiseworks.patch.tiles"):
        b = (D / f).read_bytes(); o = 8; up = struct.unpack_from
        def line():
            nonlocal o
            e = b.index(b"\n", o); s = b[o:e].decode("utf8", "replace").strip(); o = e + 1; return s
        n = up("<i", b, o)[0]; o += 4
        for _ in range(n):
            name = line(); line(); o += 12; m = up("<i", b, o)[0]; o += 4
            for t in range(m):
                q = up("<i", b, o)[0]; o += 4
                for _ in range(q):
                    k, v = line(), line()
                    if k == "container": c[f"{name}_{t}"] = v
    return c
def cell(job):
    cx, cy, cont, rooms, lab64 = job                                           # lab64: the 64x64 labels of this cell
    b = (M / f"{cx}_{cy}.lotheader").read_bytes(); o = 12; T = []
    for _ in range(struct.unpack_from("<i", b, 8)[0]): e = b.index(b"\n", o); T.append(b[o:e].decode("utf8", "replace").strip()); o = e + 1
    lo, hi = struct.unpack_from("<ii", b, o + 8); mine = {i: cont[t] for i, t in enumerate(T) if t in cont}
    at = {}
    for n, lev, rs in rooms:
        for x, y, w, h in rs:
            for xx in range(x, x + w):
                for yy in range(y, y + h): at[xx, yy, lev] = n
    out = collections.Counter(); b = (M / f"world_{cx}_{cy}.lotpack").read_bytes(); up = struct.unpack_from; bare = []
    want = cx in (52, 53) and cy in (4, 5)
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
                    for i in ids:
                        if i in mine: out[lab64[y // 4 * 64 + x // 4], at.get((x, y, z), ""), mine[i]] += 1
                    if want and z == 0: bare.append((cx * 256 + x, cy * 256 + y, at.get((x, y, 0), ""), [T[i] for i in ids]))
    return out, bare
if __name__ == "__main__":
    t0 = time.time(); V = values(); D = pickle.load(open(WORK / "sections.pkl", "rb")); lab, S, W = D["lab"], D["S"], D["W"]
    hdr = pickle.load(open(WORK / "headers.pkl", "rb")); cont = tiledefs(); jobs = []; print("container tiles", len(cont), "currency items", len(V))
    ext = collections.defaultdict(list)                                         # rooms reach into the next cells
    for (cx, cy), (rooms, _) in hdr.items():
        for n, lev, rs in rooms:
            for x, y, w, h in rs:
                for dx in range(x // 256, (x + w - 1) // 256 + 1):
                    for dy in range(y // 256, (y + h - 1) // 256 + 1): ext[cx + dx, cy + dy].append((n, lev, [(x - dx * 256, y - dy * 256, w, h)]))
    for (cx, cy) in D["cells"]:
        if (cx, cy) in hdr and ext.get((cx, cy)): jobs.append((cx, cy, cont, ext[cx, cy], [t for y in range(cy * 64, cy * 64 + 64) for t in lab[y * W + cx * 64:y * W + cx * 64 + 64]]))
    found = collections.Counter(); bare = []
    with Pool(8) as p:
        for o, b in p.imap_unordered(cell, jobs, 4): found.update(o); bare += b
    pickle.dump((found, bare), open(WORK / "income.pkl", "wb")); print("walked %d cells in %.0f s" % (len(jobs), time.time() - t0))
    PD = table(G / "lua/server/Items/ProceduralDistributions.lua", "ProceduralDistributions.list = "); DD = table(G / "lua/server/Items/Distributions.lua", "local distributionTable = ")
    def worth(d):
        c = collections.Counter()
        for part, rolls in ((d, d.get("rolls", 0)), (d.get("junk"), (d.get("junk") or {}).get("rolls", 0) if isinstance(d.get("junk"), dict) else 0)):
            it = part.get("items") if isinstance(part, dict) else None; n = 1
            while isinstance(it, dict) and n + 1 in it:
                if it[n] in V and isinstance(rolls, float): c[it[n]] += rolls * min(it[n + 1], 100) / 100 * V[it[n]]
                n += 2
        return c
    proc = {k: worth(v) for k, v in PD.items() if isinstance(v, dict)}; memo = {}
    def room(r, t):
        if (r, t) in memo: return memo[r, t]
        res = collections.Counter()
        for src in (DD.get(r), DD.get("all")):
            if not isinstance(src, dict): continue
            d = src.get(t) or (src.get("other") if src is DD.get(r) else None)
            if not isinstance(d, dict): continue
            if d.get("procedural"):
                L = [x for x in d.get("procList", {}).values() if isinstance(x, dict)]; free = [x for x in L if not any(k.startswith("forceFor") for k in x)] or L; w = [x.get("weightChance", 100) or 0 for x in free]; s = sum(w) or 1
                for a, x in zip(w, free):
                    for k, v in proc.get(x["name"], {}).items(): res[k] += v * a / s
            else: res = worth(d)
            break
        memo[r, t] = res; return res
    inc, item, by = collections.Counter(), collections.Counter(), collections.Counter()
    mall = next(i for i, s in S.items() if s["kind"] == "mall"); mi = collections.Counter()
    for (i, r, t), n in found.items():
        for k, v in room(r, t).items():
            inc[i] += v * n; item[k] += v * n; by[r] += v * n
            if i == mall: mi[k] += v * n
    pickle.dump(dict(inc), open(WORK / "section_income.pkl", "wb"))
    print("whole county $%d; mall $%d" % (sum(inc.values()), inc[mall])); print("mall by item", [(k, round(v)) for k, v in mi.most_common(14)]); print("all by item", [(k, round(v)) for k, v in item.most_common(20)]); print("by room", [(k, round(v)) for k, v in by.most_common(15)])
