"""The land of the map mod Raven Creek (Workshop 3484263516), as an addition to the county: source/lua/shared/ProjectCapitalism_RavenCreek.lua.
The mod uses it only in a world that has this map. Sections of the county keep their numbers; the few that change are given again.
Run after make_mod.py, or when Raven Creek is updated (then delete work/raven and raise VERSION). usage: raven.py cut | raven.py"""
import sys, pathlib, pickle, collections, random
from array import array
sys.path.insert(0, str(pathlib.Path(__file__).parent))
import mapcut, floors
from landrows import TOWNS, facts, cell_row, section_row
ROOT = pathlib.Path(__file__).parent.parent; WORK = ROOT / "work"; RW = WORK / "raven"; OUT = ROOT / "source/lua/shared/ProjectCapitalism_RavenCreek.lua"
MAP = "Raven Creek B42"                                     # the folder of the map: this is what the game lists for a world that has it
M = pathlib.Path(r"C:\Program Files (x86)\Steam\steamapps\workshop\content\108600\3484263516\mods\Raven Creek B42\common\media\maps") / MAP
TOWN, VERSION, NX, NY = "Raven Creek", "RC2", 78, 70        # the city lies further south than the county: 70 rows of cells instead of 63
def cut():
    RW.mkdir(exist_ok=True); mapcut.M, mapcut.WORK, mapcut.NY, mapcut.H = M, RW, NY, NY * mapcut.CPX
    mapcut.MALL, mapcut.TOWNS, mapcut.FORCE_ABOVE = [], [(TOWN, 5336, 16100, 1e6)], 20000 // 16
    mapcut.main()
def build():
    B, R = pickle.load(open(WORK / "sections.pkl", "rb")), pickle.load(open(RW / "sections.pkl", "rb")); num = dict(pickle.load(open(WORK / "num.pkl", "rb")))
    W, P = B["W"], B["P"]; assert (R["W"], R["P"], R["H"]) == (W, P, NY * 64)
    theirs = {tuple(map(int, p.stem.split("_"))) for p in M.glob("*.lotheader")}; assert R["cells"] <= theirs, sorted(R["cells"] - theirs)
    cells = B["cells"] | R["cells"]; off = max(B["S"]) + 1; lab = B["lab"]; there = {(x, y) for x in range(NX) for y in range(63)} | theirs; lab.extend(array("i", bytes(4 * W * (NY * 64 - B["H"]))))
    under = {v for cx, cy in B["cells"] & theirs for y in range(cy * 64, cy * 64 + 64) for v in lab[y * W + cx * 64:y * W + cx * 64 + 64]}   # county sections that lose land
    # Cells of both: the game puts the ground of Raven Creek first and fills what it leaves empty from the county (CellLoader.LoadCellBinaryChunk).
    # KY-79 runs through them on either map, so they keep the sections of the county, except where Raven Creek has a road or a building of its own.
    floors.M = M
    for c in B["cells"] & theirs:
        full = {(y // P) * W + x // P for x, y, _ in floors.ground(*c, lambda t: True)}
        for k in full:
            v = R["lab"][k]
            if v and R["S"][v]["kind"] != "wood": lab[k] = v + off
    for cx, cy in theirs - B["cells"]:
        for y in range(cy * 64, cy * 64 + 64):
            a = y * W + cx * 64; lab[a:a + 64] = array("i", [v + off if v else 0 for v in R["lab"][a:a + 64]] if (cx, cy) in R["cells"] else [0] * 64)
    # facts of the joined map, counted again for every section
    size, nb = collections.Counter(), collections.defaultdict(set)
    for cx, cy in cells:
        for y in range(cy * 64, cy * 64 + 64):
            a = y * W + cx * 64; row = lab[a:a + 64]; size.update(row)
            pairs = set(zip(row, row[1:])) | ({(row[-1], lab[a + 64])} if cx + 1 < NX else set()) | (set(zip(row, lab[a + W:a + W + 64])) if y + 1 < NY * 64 else set())
            for p, q in pairs:
                if p != q and p and q: nb[p].add(q); nb[q].add(p)
    assert 0 not in size
    S = {}
    for i, s in list(B["S"].items()) + [(i + off, s) for i, s in R["S"].items()]:
        if i in under: assert not s["tiles"], "a building of the county would disappear"
        if size[i]: S[i] = dict(s, area=size[i] * P * P if i >= off or i in under else s["area"], nb=sorted(nb[i] | (set() if i >= off or i in under else set(s["nb"]) - under)))
    free = sorted(num[i] for i in B["S"] if i not in S); n = len(num); new = [i for i in S if i >= off]
    order = {"block": 1, "lot": 1, "road": 2, "wood": 3}; new.sort(key=lambda i: (order[S[i]["kind"]], (S[i]["x"] - 13617) ** 2 + (S[i]["y"] - 1344) ** 2))
    spare = free + list(range(n + 1, n + 1 + len(new)))                         # numbers of sections that are gone are used again: no holes in the list
    assert len(new) >= len(free)
    for i, k in zip(new, spare): num[i] = k
    towns = TOWNS + [TOWN]; f = facts(lab, S, W, P, cells, there)
    old = (ROOT / "ProjectCapitalism/42/media/lua/shared/ProjectCapitalism_Data.lua").read_text("utf8").split("PCapData.sections = {\n")[1].split("\n}")[0].split("\n"); assert len(old) == n
    rows, changed = [], 0; same = lambda a, b: a.split(",")[:4] + a.split(",")[6:] == b.split(",")[:4] + b.split(",")[6:]      # the point inside may differ
    for i in sorted(S, key=num.get):
        r = section_row(i, S[i], num, towns, *f)
        if i >= off or not same(r, old[num[i] - 1]): rows.append("[%d]=%s" % (num[i], r)); changed += i < off
    crow = ["[%d]=false," % (x * 100 + y) for x, y in sorted((B["cells"] & theirs) - R["cells"])]; most = 0
    for x, y in sorted(cells):
        r, k = cell_row(lab, W, num, x, y)
        if (x, y) in theirs: crow.append(r); most = max(most, k)
    OUT.write_text("\n".join(["-- Generated by tools/raven.py from the map mod Raven Creek. Do not edit by hand. See PCap.useMaps.", "PCapMaps = PCapMaps or {}",
        'PCapMaps["%s"] = { version = "%s", towns = { "%s" }, box = { %d, %d, %d, %d },' % (MAP, VERSION, TOWN, min(x for x, _ in theirs), min(y for _, y in theirs), max(x for x, _ in theirs), max(y for _, y in theirs)), "sections = {"] + rows + ["},", "cells = {"] + crow + ["} }", ""]), "utf8", newline="\n")
    random.seed(7); pts = []; mine = sorted(theirs); rest = sorted(cells - theirs)   # for the test: where, and which section it must be
    for k in range(3000):
        cx, cy = random.choice(mine if k < 2000 else rest); x, y = cx * 256 + random.randrange(256), cy * 256 + random.randrange(256); v = lab[(y // 4) * W + x // 4]
        pts.append((x, y, num[v] if v else -(cx * 100 + cy + 1)))
    pickle.dump(pts, open(RW / "points.pkl", "wb"))
    tn = [S[i] for i in new if S[i]["kind"] in ("block", "lot") and S[i]["tiles"]]
    price = lambda s: 400 + min(s["tiles"], 5000) + 0.25 * max(0, s["tiles"] - 5000)
    print("new sections", len(new), collections.Counter(S[i]["kind"] for i in new), "| numbers used again", free, "| county sections given again", changed)
    print("town sections with buildings", len(tn), "tiles", sum(s["tiles"] for s in tn), "deeds together $%d" % sum(map(price, tn)), "dearest $%d" % max(map(price, tn)), "| most in one cell", most, "| KB", OUT.stat().st_size // 1024)
if __name__ == "__main__": cut() if sys.argv[1:] == ["cut"] else build()
