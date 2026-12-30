"""Draws the two piles on the helipad for thumbnail.ps1, seen from the game's own angle, with a clear background and their shadow.
gold: the double pallet of gold bars of the Fort Knox vault (a tile of the game), with the game's coins and loose gold bars; bills: the game's bundles, bills and coins.
usage: render_pile.py gold|bills <out.png> <width> [how many loose gold bars, 0 to 10]"""
import math, random, sys
from pathlib import Path
from render_model import G, mesh, png, save
from tiles import pages

R2 = math.sqrt(0.5); L = (0.45, -0.35, 0.85); n_ = math.sqrt(sum(c * c for c in L)); L = tuple(c / n_ for c in L)
def view(p): x, y, z = p; return (y - x) * R2, (x + y) * R2 * 0.5 - z * 0.866, (x + y) * R2 * 0.866 + z * 0.5       # right, down, towards the eye

def turn(p, a, at):
    c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); return p[0] * c - p[1] * s + at[0], p[0] * s + p[1] * c + at[1], p[2] + at[2]
class Scene:
    def __init__(self): self.tris = []                                       # (corners, their places on the picture or None, picture or colour)
    def model(self, name, tex, a, at, part=0, big=1):
        t, low = MODELS[name][part]
        for tri in t: self.tris.append(([turn((c[0][0] * big, c[0][1] * big, (c[0][2] - low) * big), a, at) for c in tri], [c[1] for c in tri], TEX[tex]))
    def face(self, pts, col):
        for k in range(1, len(pts) - 1): self.tris.append(([pts[0], pts[k], pts[k + 1]], None, col))
    def box(self, a, b, col, at=(0, 0, 0), ang=0, top=0.0):
        """a box from a to b; its top is smaller by `top` on each side"""
        x0, y0, z0 = a; x1, y1, z1 = b; q = lambda *p: turn(p, ang, at)
        lo = [q(x0, y0, z0), q(x1, y0, z0), q(x1, y1, z0), q(x0, y1, z0)]; hi = [q(x0 + top, y0 + top, z1), q(x1 - top, y0 + top, z1), q(x1 - top, y1 - top, z1), q(x0 + top, y1 - top, z1)]
        self.face(hi, col)
        for i in range(4): j = (i + 1) % 4; self.face([lo[i], lo[j], hi[j], hi[i]], col)
    def pallet(self, at, w, d):
        wood = (128, 96, 62)
        for k in range(3): y = (k - 1) * (d / 2 - 1.2); self.box((-w / 2, y - 1, 0), (w / 2, y + 1, 1.9), (96, 70, 46), at)
        for k in range(6): x = -w / 2 + (k + 0.5) * w / 6; self.box((x - w / 13, -d / 2, 1.9), (x + w / 13, d / 2, 2.7), wood, at)

def draw(tris, width, fine=2, scale=None):
    P = [[view(p) for p in t[0]] for t in tris]; shade = [[view((p[0] - L[0] / L[2] * p[2], p[1] - L[1] / L[2] * p[2], 0)) for p in t[0]] for t in tris]
    xs = [p[0] for t in P + shade for p in t]; ys = [p[1] for t in P + shade for p in t]; k = scale * fine if scale else (width - 4) * fine / (max(xs) - min(xs)); x0, y0 = min(xs), min(ys)
    if scale: width = int((max(xs) - x0) * scale) + 5; draw.at = (round(2 - x0 * scale), round(2 - y0 * scale))      # where the scene's 0,0,0 is
    W, H = width * fine, (int((max(ys) - y0) * k) + 4 * fine) // fine * fine; m = 2 * fine
    depth = [[-1e9] * W for _ in range(H)]; col = [[None] * W for _ in range(H)]; dark = [bytearray(W) for _ in range(H)]
    def cover(t):
        (ax, ay, az), (bx, by, bz), (cx, cy, cz) = [((p[0] - x0) * k + m, (p[1] - y0) * k + m, p[2]) for p in t]; area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
        if abs(area) < 1e-9: return
        for y in range(max(0, int(min(ay, by, cy))), min(H, int(max(ay, by, cy)) + 2)):
            Y = y + 0.5
            for x in range(max(0, int(min(ax, bx, cx))), min(W, int(max(ax, bx, cx)) + 2)):
                X = x + 0.5; b = ((cx - X) * (ay - Y) - (cy - Y) * (ax - X)) / area; c = ((ax - X) * (by - Y) - (ay - Y) * (bx - X)) / area; a = 1 - b - c
                if a >= -1e-9 and b >= -1e-9 and c >= -1e-9: yield x, y, a, b, c, a * az + b * bz + c * cz
    for t, s, (w, uv, skin) in zip(P, shade, tris):
        for x, y, *_ in cover(s): dark[y][x] = 1
        u = [w[1][i] - w[0][i] for i in range(3)]; v = [w[2][i] - w[0][i] for i in range(3)]; n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]; ln = math.sqrt(sum(c * c for c in n)) or 1
        if (n[0] + n[1]) * R2 * 0.866 + n[2] * 0.5 < 0: n = [-c for c in n]                          # the side we see
        light = 0.52 + 0.58 * max(0, sum(a * b for a, b in zip(n, L)) / ln)
        for x, y, a, b, c, z in cover(t):
            if z <= depth[y][x]: continue
            depth[y][x] = z
            if uv is None: s = skin
            else:
                tw, th, px = skin; X = (a * uv[0][0] + b * uv[1][0] + c * uv[2][0]) * tw - 0.5; Y = (1 - a * uv[0][1] - b * uv[1][1] - c * uv[2][1]) * th - 0.5; i, j = math.floor(X), math.floor(Y); fx, fy = X - i, Y - j
                q = lambda i, j: px[min(th - 1, max(0, j))][min(tw - 1, max(0, i))]; A, B, C, D = q(i, j), q(i + 1, j), q(i, j + 1), q(i + 1, j + 1)
                s = [(A[o] * (1 - fx) + B[o] * fx) * (1 - fy) + (C[o] * (1 - fx) + D[o] * fx) * fy for o in range(3)]
            col[y][x] = (s[0] * light, s[1] * light, s[2] * light)
    rows = []
    for y in range(0, H, fine):
        o = bytearray()
        for x in range(0, W, fine):
            r = g = b = al = 0.0
            for j in range(fine):
                for i in range(fine):
                    c = col[y + j][x + i]
                    if c: r += min(255, c[0]); g += min(255, c[1]); b += min(255, c[2]); al += 1
                    elif dark[y + j][x + i]: al += 0.5
            o += bytes([int(r / al), int(g / al), int(b / al), int(255 * al / (fine * fine))]) if al else b"\0\0\0\0"
        rows.append(bytes(o))
    return width, H // fine, rows

def stack(s, at, layers, cols, rows, dx, dy, dz, put, base=2.7):
    """only what can be seen: the two sides towards us and the top"""
    for l in range(layers):
        for i in range(cols):
            for j in range(rows):
                if i == cols - 1 or j == rows - 1 or l >= layers - 1: put((at[0] + (i - (cols - 1) / 2) * dx, at[1] + (j - (rows - 1) / 2) * dy, base + l * dz))

GOLD = "location_military_knox_01_2"
def vault(loose):
    """three double pallets on neighbouring squares (128x64 pixels each) round a corner, with the loose things in front"""
    x0, y0, W, H = -132, -104, 322, 212; back = [[(0, 0, 0, 0.0)] * W for _ in range(H)]
    def put(x, y, c, a):
        if 0 <= x - x0 < W and 0 <= y - y0 < H and a > 0:
            r, g, b, o = back[y - y0][x - x0]; n = a + o * (1 - a); back[y - y0][x - x0] = tuple((c[i] * a + (r, g, b)[i] * o * (1 - a)) / n for i in range(3)) + (n,)
    name, tiles, sheet = next(q for q in pages(G / "texturepacks" / "Tiles2x.pack") if GOLD in q[1]); tx, ty, tw, th, ox, oy = tiles[GOLD][:6]
    tmp = Path(sys.argv[2]).with_suffix(".sheet"); tmp.write_bytes(sheet); px = png(tmp, True)[2]; tmp.unlink()
    squares = ((0, 0), (64, 32), (-64, 32)); dark = {(cx + x + k, cy + y - k // 17) for cx, cy in squares for k in range(52) for y in range(-29, 30) for x in range(-60 + 2 * abs(y), 61 - 2 * abs(y))}
    for x, y in dark: put(x, y, (0, 0, 0), 0.5)
    for cx, cy in squares:
        for y in range(th):
            for x in range(tw): c = px[ty + y][tx + x]; put(cx - 64 + ox + x, cy - 224 + oy + y, c, c[3] / 255)
    w, h, rows = draw(loose, 0, 4, 4.41); ax, ay = draw.at
    for y in range(h):
        for x in range(w): c = rows[y][4 * x:4 * x + 4]; put(x - ax, y - ay, c, c[3] / 255)
    return W, H, [bytes(int(min(255, v)) for c in row for v in (*c[:3], c[3] * 255)) for row in back]

random.seed(6); kind, out, width = sys.argv[1], Path(sys.argv[2]), int(sys.argv[3]); s = Scene(); wi = "WorldItems"
def load(n):
    r = []
    for t in mesh(G / "models_X" / wi / f"{n}.fbx"): r.append((t, min(c[0][2] for q in t for c in q)))
    return r
MODELS = {n: load(n) for n in ("Money", "MoneyStack", "Coin", "Ingot_Iron")}; TEX = {n: png(G / "textures" / wi / f"{n}.png") for n in ("Money", "MoneyStack_1Dollar", "MoneyStack_10Dollar", "Coin_Gold", "Coin_Silver", "Ingot_Gold")}
COIN = 1.2 * 0.125 / 0.15        # 1.2 times their size in the game next to the bills (the game shows coins at 0.125, bills at 0.15)
def coins(n, middle, taken):
    """n small stacks and single coins on the ground, closer together near the middle; taken: (x, y, length, width, angle) of what lies there"""
    spots = []
    for _ in range(20000):
        if len(spots) == n: break
        x, y = random.gauss(middle[0], 5.2), random.gauss(middle[1], 5.2)
        if x < 12.5 or y < 12.5 or x + y > 56 + random.uniform(-5, 2) or any(math.hypot(x - a, y - b) < 2.3 for a, b in spots): continue
        if any(abs((x - a) * math.cos(math.radians(t)) + (y - b) * math.sin(math.radians(t))) < l / 2 + 0.7 and abs((y - b) * math.cos(math.radians(t)) - (x - a) * math.sin(math.radians(t))) < w / 2 + 0.7 for a, b, l, w, t in taken): continue
        spots.append((x, y)); near = math.hypot(x - middle[0], y - middle[1]) < 6; c = (g, v, g, g, v)[len(spots) % 5]; lift = random.uniform(0, 0.3)
        for k in range(random.choice((1, 2, 3, 5)) if near else random.choice((1, 1, 1, 2))):
            s.model("Coin", c, random.uniform(0, 360), (x + random.uniform(-0.25, 0.25) * (k > 0), y + random.uniform(-0.25, 0.25) * (k > 0), lift + k * 0.254 * COIN), big=COIN)
    print(len(spots), "spots with coins")
g, v = "Coin_Gold", "Coin_Silver"
if kind == "gold":
    w, h, px = TEX["Ingot_Gold"]; TEX["Ingot_Gold"] = w, h, [[tuple(min(255, c * 1.3) for c in q) for q in row] for row in px]      # its own colour, lit as brightly as its inventory icon
    bars = ((15.5, 20.5, 0, 80), (23.5, 17, 0, 20), (26.5, 26.5, 0, 125), (19, 30, 0, 60), (32, 20, 0, 100), (20.5, 23.5, 0, 150), (15.5, 26, 0, 100), (28.5, 14.5, 0, 75), (24.6, 21.8, 0, 88), (22.6, 22.6, 1.8, 35))[:int(sys.argv[4]) if len(sys.argv) > 4 else 3]
    for x, y, z, a in bars: s.model("Ingot_Iron", "Ingot_Gold", a, (x, y, z), big=0.36)
    coins(60, (21, 21), [(x, y, 8.1, 3.5, a + 90) for x, y, z, a in bars])
    w, h, rows = vault(s.tris); save(out, w, h, rows); print(out, f"{w}x{h}"); sys.exit()
else:
    one = lambda p: s.model("MoneyStack", "MoneyStack_1Dollar", 180, p); ten = lambda p: s.model("MoneyStack", "MoneyStack_10Dollar", 180, p)
    for at, layers, put in (((0, 0), 6, one), ((24, 0), 6, one), ((0, 21), 5, ten)): s.pallet((*at, 0), 23.4, 19.6); stack(s, at, layers, 2, 4, 11.6, 4.85, 2.86, put)
    one((18, 18, 0)); one((19, 23.4, 0)); ten((18.4, 20.6, 2.86)); s.model("MoneyStack", "MoneyStack_10Dollar", 215, (31.5, 16.5, 0))
    for x, y, a in ((30, 26, 200), (17, 32, 165), (39.5, 18, 230)): s.model("Money", "Money", a, (x, y, 0.05))
    coins(50, (24.5, 24), [(18, 18, 11.4, 4.8, 0), (19, 23.4, 11.4, 4.8, 0), (31.5, 16.5, 11.4, 4.8, 35), (30, 26, 9, 3.5, 20), (17, 32, 9, 3.5, 165), (39.5, 18, 9, 3.5, 50)])
w, h, rows = draw(s.tris, width); save(out, w, h, rows); print(out, f"{w}x{h}", len(s.tris), "triangles")
