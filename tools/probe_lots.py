"""Looks at the raw layout of one lotheader, to confirm the format before counting tiles."""
import struct, sys, pathlib
M = pathlib.Path(r"C:\Program Files (x86)\Steam\steamapps\common\ProjectZomboid\media\maps\Muldraugh, KY")
def parse(p):
    b = p.read_bytes(); o = 0
    def i32():
        nonlocal o
        v = struct.unpack_from("<i", b, o)[0]; o += 4; return v
    def line():
        nonlocal o
        e = b.index(b"\n", o); s = b[o:e].decode("utf8", "replace").strip(); o = e + 1; return s
    magic = b[:4] == b"LOTH"
    if magic: o = 4
    ver = i32(); n = i32(); tiles = [line() for _ in range(n)]
    if ver == 0: o += 1
    w, h = i32(), i32()
    lo, hi = (0, i32()) if ver == 0 else (i32(), i32())
    rooms = []
    for _ in range(i32()):
        name = line(); lev = i32(); rects = [(i32(), i32(), i32(), i32()) for _ in range(i32())]
        for _ in range(i32()): i32(), i32(), i32()
        rooms.append((name, lev, rects))
    blds = [[i32() for _ in range(i32())] for _ in range(i32())]
    return dict(magic=magic, ver=ver, tiles=n, w=w, h=h, lo=lo, hi=hi, rooms=rooms, blds=blds, left=len(b) - o)
if __name__ == "__main__":
    for a in sys.argv[1:]:
        r = parse(M / f"{a}.lotheader")
        print(a, {k: v for k, v in r.items() if k not in ("rooms", "blds")}, "rooms", len(r["rooms"]), "buildings", len(r["blds"]))
        for q in r["rooms"][:8]: print("   ", q)
