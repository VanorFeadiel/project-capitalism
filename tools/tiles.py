"""Reads pictures out of the game's texture packs (only read). No libraries needed: thumbnail.ps1 cuts them with Windows' own tools.
usage: tiles.py find <words,...>                 names of tiles whose name or properties hold one of the words
       tiles.py page <tile,...> <out folder>     saves the sheets these tiles are on, and prints where each one is"""
import json, re, struct, sys
from pathlib import Path
G = Path(r"C:\Program Files (x86)\Steam\steamapps\common\ProjectZomboid\media")

def pages(path):
    """(page name, {tile: (x, y, w, h, offset x, offset y, full w, full h)}, png bytes)"""
    b = path.read_bytes(); p = 0
    def i4():
        nonlocal p
        v = struct.unpack_from("<i", b, p)[0]; p += 4; return v
    def text():
        nonlocal p
        n = i4(); s = b[p:p + n].decode("latin-1"); p += n; return s
    new = b[:4] == b"PZPK"
    if new: p = 4; i4()
    for _ in range(i4()):
        name, n, _mask = text(), i4(), i4(); tiles = {}
        for _ in range(n): t = text(); tiles[t] = struct.unpack_from("<8i", b, p); p += 32
        if new: size = i4(); png = b[p:p + size]; p += size
        else: e = b.index(b"\xef\xbe\xad\xde", p); png = b[p:e]; p = e + 4
        yield name, tiles, png

def properties():
    """tile name: its properties, from the game's tile definitions"""
    for path in G.glob("tile_definitions/*.tiles"):
        b = path.read_bytes(); p = 0
        if b[:4] != b"tdef": continue
        def i4():
            nonlocal p
            v = struct.unpack_from("<i", b, p)[0]; p += 4; return v
        def line():
            nonlocal p
            e = b.index(b"\n", p); s = b[p:e].decode("latin-1").strip(); p = e + 1; return s
        p = 4; i4()
        for _ in range(i4()):
            name = line(); line(); i4(); i4(); i4()
            for k in range(i4()): yield f"{name}_{k}", {line(): line() for _ in range(i4())}

if __name__ == "__main__":
    packs = sorted((G / "texturepacks").glob("Tiles2x*.pack"))
    if sys.argv[1] == "find":
        words = [w.lower() for w in sys.argv[2].split(",")]
        for t, d in properties():
            s = (t + " " + " ".join(f"{k}={v}" for k, v in d.items())).lower()
            if any(w in s for w in words): print(t, {k: v for k, v in d.items() if k in ("CustomName", "GroupName", "Facing", "SpriteGridPos", "container")})
    else:
        want = sys.argv[2].split(","); out = Path(sys.argv[3]); out.mkdir(parents=True, exist_ok=True); found = {}
        for path in packs:
            for name, tiles, png in pages(path):
                hit = [t for t in want if t in tiles]
                if hit: (out / f"{name}.png").write_bytes(png); found.update({t: [f"{name}.png", *tiles[t]] for t in hit})
        (out / "where.json").write_text(json.dumps(found, indent=1)); print(json.dumps(found)); print("not found:", [t for t in want if t not in found])
