"""Draws the mod's icon for the Mods menu (64x64): the game's own dollar bill and gold coin, from its item icons, on a green
tile with a gold edge. Run tools\\pack.py afterwards. usage: icon.py [out.png]"""
import sys, tempfile
from pathlib import Path
from render_model import G, png, save
from tiles import pages

def items(*names):
    """the game's 32x32 item icons, cut to what is drawn"""
    got = {}
    for pack in ("UI.pack", "UI2.pack"):
        for _, tiles, sheet in pages(G / "texturepacks" / pack):
            for t in set(names) & set(tiles):
                with tempfile.TemporaryDirectory() as d: f = Path(d) / "sheet.png"; f.write_bytes(sheet); px = png(f, True)[2]
                x, y, w, h = tiles[t][:4]; got[t] = [[px[y + j][x + i] for i in range(w)] for j in range(h)]
    return [got[n] for n in names]
def trim(p):
    ys = [y for y, r in enumerate(p) if any(c[3] > 20 for c in r)]; xs = [x for x in range(len(p[0])) if any(r[x][3] > 20 for r in p)]
    return [r[min(xs):max(xs) + 1] for r in p[min(ys):max(ys) + 1]]
def bill_only(p):
    """the bill without the loose change drawn around it: the red cent at its right, the two silver coins below it on the left"""
    red = [(x, y) for y, r in enumerate(p) for x, c in enumerate(r) if c[3] > 40 and c[0] > c[1] * 1.6]
    near = lambda x, y: any(abs(x - a) <= 1 and abs(y - b) <= 1 for a, b in red); p = [[(0, 0, 0, 0) if near(x, y) else c for x, c in enumerate(r)] for y, r in enumerate(p)]
    todo = [(len(p[0]) // 2, len(p) // 2)]; keep = set(todo)
    while todo:
        x, y = todo.pop()
        for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= q[0] < len(p[0]) and 0 <= q[1] < len(p) and q not in keep and p[q[1]][q[0]][3] >= 40: keep.add(q); todo.append(q)
    return trim([[c if (x, y) in keep else (0, 0, 0, 0) for x, c in enumerate(r)] for y, r in enumerate(p)])
def mean(c):
    a = sum(q[3] for q in c); return tuple(sum(q[n] * q[3] for q in c) // a for n in range(3)) + (a // len(c),) if a else (0, 0, 0, 0)
def size(p, w, h):
    W, H = len(p[0]), len(p); return [[mean([p[int((y + (j + .5) / 4) * H / h)][int((x + (i + .5) / 4) * W / w)] for j in range(4) for i in range(4)]) for x in range(w)] for y in range(h)]
def put(b, p, X, Y):
    for y, r in enumerate(p):
        for x, c in enumerate(r): a = c[3] / 255; o = b[Y + y][X + x]; b[Y + y][X + x] = tuple(int(c[i] * a + o[i] * (1 - a)) for i in range(3)) + (max(o[3], c[3]),)
def tile(n=64, round_=9, edge=3, top=(38, 74, 46), low=(14, 32, 20), k=4):
    def at(x, y):
        dx, dy = max(round_ - x, x - (n - round_), 0), max(round_ - y, y - (n - round_), 0); e = (dx * dx + dy * dy) ** .5; f = y / n
        if e > round_: return 0, 0, 0, 0
        if e > round_ - edge or min(x, y, n - x, n - y) < edge: return int(222 - 50 * f), int(176 - 60 * f), int(60 - 30 * f), 255
        return tuple(int(a + (b - a) * f) for a, b in zip(top, low)) + (255,)
    return [[mean([at(x + (i + .5) / k, y + (j + .5) / k) for j in range(k) for i in range(k)]) for x in range(n)] for y in range(n)]

if __name__ == "__main__":
    bill, coin = items("Item_Money", "Item_Coin_Gold"); bill, coin = bill_only(bill), trim(coin)
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).parent.parent / "source" / "icon.png"
    t = tile(); put(t, size(bill, 54, 54 * len(bill) // len(bill[0])), 5, 7); put(t, size(coin, 26, 26), 7, 33)
    save(out, 64, 64, [bytes(v for c in r for v in c) for r in t]); print(out, "64x64")
