"""Which ground tiles are used around the mall district? Counts them, to tell streets from car parks."""
import sys, struct, collections, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from probe_lots import M
def tiles(cx, cy):
    b = (M / f"{cx}_{cy}.lotheader").read_bytes(); o = 12; n = struct.unpack_from("<i", b, 8)[0]; T = []
    for _ in range(n): e = b.index(b"\n", o); T.append(b[o:e].decode("utf8", "replace").strip()); o = e + 1
    o += 8; lo, hi = struct.unpack_from("<ii", b, o); return T, lo, hi
def ground(cx, cy, want):
    """yields x, y, [tile names] for level 0; want(name) filters"""
    T, lo, hi = tiles(cx, cy); ok = {i: t for i, t in enumerate(T) if want(t)}
    b = (M / f"world_{cx}_{cy}.lotpack").read_bytes(); up = struct.unpack_from
    for ch in range(1024):
        o = up("<i", b, 12 + ch * 8)[0]; bx, by = cx * 256 + ch // 32 * 8, cy * 256 + ch % 32 * 8; skip = 0
        for z in range(lo, 1):
            for sq in range(64):
                if skip: skip -= 1; continue
                n = up("<i", b, o)[0]; o += 4
                if n == -1:
                    skip = up("<i", b, o)[0]; o += 4
                    if skip > 0: skip -= 1; continue
                if n > 1:
                    if z == 0:
                        r = [ok[i] for i in up("<%di" % n, b, o)[1:] if i in ok]
                        if r: yield bx + sq // 8, by + sq % 8, r
                    o += 4 * n
if __name__ == "__main__":
    c = collections.Counter(); grid = {}
    for cy in (5, 6):
        for cx in (51, 52, 53):
            for x, y, r in ground(cx, cy, lambda t: t.startswith(("street", "blends_street", "floors_exterior_street"))):
                for t in r: c[t] += 1
                grid[x, y] = r
    for t, n in c.most_common(60): print(n, t)
    for y in (1500, 1545):                                                     # a line through the block that is too large
        print(y, " ".join("%d:%s" % (x, ",".join(t.replace("blends_street", "bs").replace("street_", "s_") for t in grid.get((x, y), ["-"]))) for x in range(13290, 13420, 3)))
