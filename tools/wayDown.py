"""Can a player walk from the helipad on the mall's roof down into the mall? Walls, doors, windows and stairs of the
game's own map (work/mall_levels.pkl, made by roof.py). Fewest doors first, then shortest."""
import struct, pathlib, pickle, heapq, collections, sys
ROOT = pathlib.Path(__file__).parent.parent
D = pathlib.Path(r"C:\Program Files (x86)\Steam\steamapps\common\ProjectZomboid\media")
def tiles():
    props = {}
    for f in ("newtiledefinitions.tiles",):
        p = next(D.rglob(f)); b = p.read_bytes(); o = 8; up = struct.unpack_from
        def line():
            nonlocal o
            e = b.index(b"\n", o); s = b[o:e].decode("utf8", "replace").strip(); o = e + 1; return s
        n = up("<i", b, o)[0]; o += 4
        for _ in range(n):
            name = line(); line(); o += 12; m = up("<i", b, o)[0]; o += 4
            for t in range(m):
                q = up("<i", b, o)[0]; o += 4; d = {}
                for _ in range(q): k = line(); d[k] = line()
                props["%s_%d" % (name, t)] = d
    return props
P = tiles(); L = pickle.load(open(ROOT / "work" / "mall_levels.pkl", "rb"))
low = {k: {a.lower() for a in v} for k, v in P.items()}
F = {}
for q, (room, ts) in L.items():
    f = set()
    for t in ts: f |= low.get(t, set())
    F[q] = (room, f, ts)
def edge(q, d):                                              # the north or west side of a square: open, door or shut
    if q not in F: return 0
    f = F[q][1]
    if d == "n":
        if f & {"doorn"}: return 1
        if f & {"doorwalln"}: return 0
        if f & {"walln", "wallnw", "collidern", "collidn", "collinden", "collideN".lower(), "hoppablen", "tallhoppablen", "windown", "wallntrans", "wallnwtrans"}: return None
    else:
        if f & {"doorw"}: return 1
        if f & {"doorwallw"}: return 0
        if f & {"wallw", "wallnw", "collidew", "hoppablew", "tallhoppablew", "windoww", "wallwtrans", "wallnwtrans"}: return None
    return 0
STAIR = {"stairsbn", "stairsmn", "stairstn", "stairsbw", "stairsmw", "stairstw"}
def stand(q):
    if q not in F: return False
    _, f, ts = F[q]
    if "solid" in f or "solidtrans" in f: return False
    return "solidfloor" in f or bool(f & STAIR)
def steps(q):
    x, y, z = q; f = F[q][1]
    for dx, dy, e in ((0, -1, edge(q, "n")), (0, 1, edge((x, y + 1, z), "n")), (-1, 0, edge(q, "w")), (1, 0, edge((x + 1, y, z), "w"))):
        n = (x + dx, y + dy, z)
        if e is None or not stand(n): continue
        g = F[n][1] | f
        if any(s.endswith("n") for s in g & STAIR) and dx and (f & STAIR) != (F[n][1] & STAIR): continue      # not over the side of a flight
        if any(s.endswith("w") for s in g & STAIR) and dy and (f & STAIR) != (F[n][1] & STAIR): continue
        if "stairstn" in f and dy == -1 or "stairstw" in f and dx == -1 or "stairstn" in F[n][1] and dy == 1 or "stairstw" in F[n][1] and dx == 1: continue
        yield n, e
    if "stairstn" in f and stand((x, y - 1, z + 1)): yield (x, y - 1, z + 1), 0
    if "stairstw" in f and stand((x - 1, y, z + 1)): yield (x - 1, y, z + 1), 0
    b = (x, y + 1, z - 1)
    if b in F and "stairstn" in F[b][1]: yield b, 0
    b = (x + 1, y, z - 1)
    if b in F and "stairstw" in F[b][1]: yield b, 0
start = tuple(map(int, sys.argv[1:4])) if len(sys.argv) > 3 else (13617, 1344, 5)
assert stand(start), F.get(start)
best = {start: (0, 0)}; prev = {}; h = [((0, 0), start)]
while h:
    c, q = heapq.heappop(h)
    if best[q] < c: continue
    for n, e in steps(q):
        k = (c[0] + e, c[1] + 1)
        if n not in best or k < best[n]: best[n] = k; prev[n] = q; heapq.heappush(h, (k, n))
print("start", start, "reached", len(best), "squares; per level", dict(sorted(collections.Counter(q[2] for q in best).items(), reverse=True)))
for z in range(5, -1, -1):
    for doors in range(4):
        n = sum(1 for q, c in best.items() if q[2] == z and c[0] == doors)
        if n: print("  level", z, "through", doors, "doors:", n)
goals = [q for q in best if q[2] == 0 and F[q][0] in ("hall", "foodcourt")]
if goals:
    g = min(goals, key=lambda q: best[q]); print("nearest mall hall", g, "doors, steps", best[g]); way = [g]
    while way[-1] in prev: way.append(prev[way[-1]])
    way.reverse(); last = None
    for a, b in zip(way, way[1:]):
        e = next(e for n, e in steps(a) if n == b)
        if e or a[2] != b[2] or F[b][0] != F[a][0]: print("  ", a, "->", b, "door" if e else "", F[a][0] or "outside", ">", F[b][0] or "outside", [t for t in F[a][2] + F[b][2] if "door" in t][:4] if e else "")
