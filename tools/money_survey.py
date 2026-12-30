"""Expected cash in the world's containers, per 256x256 cell.
Reads every placed tile (lotpack), finds the containers (tile definitions), looks up the game's loot table for that
room and container, and adds up chance x value. Loot rarity setting = 1 here: multiply by the sandbox value.
Not counted: zombies, vehicles, bags inside containers (wallets), random stories, houses turned into loot scenes."""
import re, struct, sys, collections, pathlib, pickle
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from probe_lots import M
G = pathlib.Path(r"C:\Program Files (x86)\Steam\steamapps\common\ProjectZomboid\media")
CACHE = pathlib.Path(__file__).parent.parent / "work"; CACHE.mkdir(exist_ok=True)

# ---- Lua table literals -> python
TOK = re.compile(r'\s+|--\[\[.*?\]\]|--[^\n]*|("(?:[^"\\]|\\.)*")|(-?\d+(?:\.\d+)?)|([A-Za-z_][\w.]*)|(.)', re.S)
def lua(text, start):
    toks = [(m.lastindex, m.group(m.lastindex)) for m in TOK.finditer(text, start) if m.lastindex]
    p = 0
    def val():
        nonlocal p
        k, s = toks[p]; p += 1
        if k == 1: return s[1:-1]
        if k == 2: return float(s)
        if k == 3: return {"true": True, "false": False, "nil": None}.get(s, "@" + s)
        if s == "{":
            d, n = {}, 1
            while toks[p][1] != "}":
                if toks[p][1] in ",;": p += 1; continue
                if toks[p][0] == 3 and toks[p + 1][1] == "=": key = toks[p][1]; p += 2; d[key] = val()
                elif toks[p][1] == "[": p += 1; key = val(); p += 2; d[key] = val()
                else: d[n] = val(); n += 1
            p += 1
            return d
        raise SyntaxError(s)
    return val()
def table(path, marker):
    t = path.read_text("utf8", "replace"); i = t.index(marker); return lua(t, t.index("{", i))

def cash(items):
    n, s = 1, 0.0
    while n + 1 in items:
        if items[n] == "Money": s += min(items[n + 1], 100) / 100
        elif items[n] == "MoneyBundle": s += min(items[n + 1], 100)          # 100 bills x chance%
        n += 2
    return s
def table_cash(d):
    s = d.get("rolls", 0) * cash(d.get("items", {})) if isinstance(d.get("rolls", 0), float) else 0
    j = d.get("junk")
    if isinstance(j, dict): s += j.get("rolls", 0) * cash(j.get("items", {}))
    return s

if __name__ == "__main__":
    PD = table(G / "lua/server/Items/ProceduralDistributions.lua", "ProceduralDistributions.list = ")
    DD = table(G / "lua/server/Items/Distributions.lua", "local distributionTable = ")
    proc = {k: table_cash(v) for k, v in PD.items() if isinstance(v, dict)}
    def room_cash(room, cont):
        """expected dollars, or None when the room has no such container"""
        r = DD.get(room)
        for src in (r, DD.get("all")):
            if not isinstance(src, dict): continue
            d = src.get(cont) or (src.get("other") if src is r else None)
            if not isinstance(d, dict): continue
            if d.get("procedural"):
                L = [x for x in d.get("procList", {}).values() if isinstance(x, dict)]
                free = [x for x in L if "forceForTiles" not in x and "forceForItems" not in x and "forceForZones" not in x and "forceForRooms" not in x] or L
                w = [x.get("weightChance", 100) or 0 for x in free]
                return sum(a * proc.get(x["name"], 0) for a, x in zip(w, free)) / (sum(w) or 1)
            return table_cash(d)
        return None
    # ---- which tiles are containers
    cont = {}
    for f in sys.argv[1:]:
        b = pathlib.Path(f).read_bytes(); o = 4
        def i32():
            global o
            v = struct.unpack_from("<i", b, o)[0]; o += 4; return v
        def line():
            global o
            e = b.index(b"\n", o); s = b[o:e].decode("utf8", "replace").strip(); o = e + 1; return s
        i32()
        for _ in range(i32()):
            name = line(); line(); i32(); i32(); i32()
            for t in range(i32()):
                for _ in range(i32()):
                    k, v = line(), line()
                    if k == "container": cont[f"{name}_{t}"] = v
    print("container tiles defined", len(cont))
    # ---- walk the map
    hdr = {}
    for p in M.glob("*.lotheader"):
        b = p.read_bytes(); o = 8
        def i32():
            global o
            v = struct.unpack_from("<i", b, o)[0]; o += 4; return v
        def line():
            global o
            e = b.index(b"\n", o); s = b[o:e].decode("utf8", "replace").strip(); o = e + 1; return s
        tiles = [line() for _ in range(i32())]; i32(); i32(); lo, hi = i32(), i32(); rm = []
        for _ in range(i32()):
            n = line(); lev = i32(); rects = [(i32(), i32(), i32(), i32()) for _ in range(i32())]
            for _ in range(i32()): i32(), i32(), i32()
            rm.append((n, lev, rects))
        hdr[tuple(map(int, p.stem.split("_")))] = (tiles, lo, hi, rm)
    room_at = {}                                                               # (x, y, z) -> room name, all over the world
    for (cx, cy), (_, _, _, rm) in hdr.items():
        for n, lev, rects in rm:
            for x, y, w, h in rects:
                for xx in range(cx * 256 + x, cx * 256 + x + w):
                    for yy in range(cy * 256 + y, cy * 256 + y + h): room_at[xx, yy, lev] = n
    print("room squares", len(room_at))
    found = collections.defaultdict(collections.Counter)
    for (cx, cy), (tiles, lo, hi, _) in hdr.items():
        mine = {i: cont[t] for i, t in enumerate(tiles) if t in cont}
        if not mine: continue
        b = (M / f"world_{cx}_{cy}.lotpack").read_bytes(); assert b[:4] == b"LOTP"
        ints = memoryview(b)
        for ch in range(1024):
            o = struct.unpack_from("<i", b, 12 + ch * 8)[0]; bx, by = cx * 256 + ch // 32 * 8, cy * 256 + ch % 32 * 8; skip = 0
            for z in range(lo, hi + 1):
                for sq in range(64):
                    if skip: skip -= 1; continue
                    n = struct.unpack_from("<i", b, o)[0]; o += 4
                    if n == -1:
                        skip = struct.unpack_from("<i", b, o)[0]; o += 4
                        if skip > 0: skip -= 1; continue
                    if n > 1:
                        ids = struct.unpack_from("<%di" % n, b, o)[1:]; o += 4 * n
                        for i in ids:
                            if i in mine: found[cx, cy][room_at.get((bx + sq // 8, by + sq % 8, z), ""), mine[i]] += 1
    pickle.dump(dict(found), open(CACHE / "containers.pkl", "wb"))
    money, by = collections.Counter(), collections.Counter(); num = collections.Counter()
    for c, k in found.items():
        for (r, t), n in k.items():
            v = room_cash(r, t) or 0
            money[c] += v * n; by[r, t] += v * n; num[r, t] += n
    pickle.dump(dict(money), open(CACHE / "money.pkl", "wb"))
    print("containers", sum(sum(k.values()) for k in found.values()), "expected cash", round(sum(money.values())))
    for (r, t), v in by.most_common(25): print("  %-22s %-18s x%-5d $%d" % (r, t, num[r, t], v))
    print("mall", {c: round(money[c]) for c in ((54, 22), (54, 23))}, "registers", {c: sum(n for (r, t), n in found[c].items() if t == "cashregister") for c in ((54, 22), (54, 23))})
    print("richest cells", [(c, round(v)) for c, v in money.most_common(15)])
