"""Draws one of the game's own item models (binary .fbx with its .png texture) as a picture with a clear background.
No libraries needed. thumbnail.ps1 uses the results in art\\money.
usage: render_model.py info <model>            sizes and parts of a model
       render_model.py <model> <texture> <out.png> <size> <tilt> <turn> <roll> [part,part...]
tilt: 90 seen from straight above, 0 from the side; turn: around its upright axis; roll: in the picture. In degrees."""
import math, struct, sys, zlib
from pathlib import Path

G = Path(r"C:\Program Files (x86)\Steam\steamapps\common\ProjectZomboid\media")

def fbx(path):
    b = path.read_bytes(); assert b[:18] == b"Kaydara FBX Binary"
    assert struct.unpack_from("<I", b, 23)[0] < 7500, "newer file layout"
    def prop(p):
        t = chr(b[p]); p += 1
        if t in "YCIFDL": f = {"Y": "<h", "C": "<?", "I": "<i", "F": "<f", "D": "<d", "L": "<q"}[t]; return struct.unpack_from(f, b, p)[0], p + struct.calcsize(f)
        if t in "SR": n = struct.unpack_from("<I", b, p)[0]; return b[p + 4:p + 4 + n], p + 4 + n
        n, enc, size = struct.unpack_from("<III", b, p); raw = b[p + 12:p + 12 + size]
        return list(struct.unpack("<%d%s" % (n, t if t != "b" else "?"), zlib.decompress(raw) if enc else raw)), p + 12 + size
    def nodes(p, end):
        out = []
        while p < end:
            stop, count, _, n = struct.unpack_from("<IIIB", b, p)
            if stop == 0: break
            name = b[p + 13:p + 13 + n].decode(); q = p + 13 + n; props = []
            for _ in range(count): v, q = prop(q); props.append(v)
            out.append((name, props, nodes(q, stop))); p = stop
        return out
    return nodes(27, len(b))
def kids(n, name): return [k for k in n[2] if k[0] == name]

def mesh(path):
    """Triangles as ((x, y, z), (u, v)) corners, in separate parts (pieces that share no corner)."""
    objects = next(n for n in fbx(path) if n[0] == "Objects"); parts = []
    for g in kids(objects, "Geometry"):
        if not kids(g, "Vertices"): continue
        v = kids(g, "Vertices")[0][1][0]; pts = [tuple(v[i:i + 3]) for i in range(0, len(v), 3)]
        idx = kids(g, "PolygonVertexIndex")[0][1][0]; layer = kids(g, "LayerElementUV")[0]
        uv = kids(layer, "UV")[0][1][0]; ref = kids(layer, "UVIndex"); ref = ref[0][1][0] if ref else None
        assert kids(layer, "MappingInformationType")[0][1][0] == b"ByPolygonVertex"
        polys, cur = [], []
        for k, i in enumerate(idx):
            j = ref[k] if ref else k; last = i < 0; cur.append((~i if last else i, (uv[2 * j], uv[2 * j + 1])))
            if last: polys.append(cur); cur = []
        root = list(range(len(pts)))
        def find(a):
            while root[a] != a: root[a] = root[root[a]]; a = root[a]
            return a
        same = {}
        for i, p in enumerate(pts): root[find(i)] = find(same.setdefault(tuple(round(c, 5) for c in p), i))
        for p in polys:
            for c in p[1:]: root[find(c[0])] = find(p[0][0])
        group = {}
        for p in polys: group.setdefault(find(p[0][0]), []).extend([[(pts[c[0]], c[1]) for c in (p[0], p[k], p[k + 1])] for k in range(1, len(p) - 1)])
        parts += list(group.values())
    return parts

def png(path, alpha=False):
    b = path.read_bytes(); p, data, pal, trns = 8, b"", None, None
    while p < len(b):
        n = struct.unpack_from(">I", b, p)[0]; t = b[p + 4:p + 8]; d = b[p + 8:p + 8 + n]; p += 12 + n
        if t == b"IHDR": w, h, depth, kind, _, _, lace = struct.unpack(">IIBBBBB", d)
        elif t == b"PLTE": pal = d
        elif t == b"tRNS": trns = d
        elif t == b"IDAT": data += d
    assert depth == 8 and not lace; ch = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[kind]; raw = zlib.decompress(data); line = w * ch; prev = bytearray(line); rows = []
    for y in range(h):
        f = raw[y * (line + 1)]; r = bytearray(raw[y * (line + 1) + 1:(y + 1) * (line + 1)])
        for i in range(line):
            a = r[i - ch] if i >= ch else 0; u = prev[i]; c = prev[i - ch] if i >= ch else 0
            if f == 1: r[i] = (r[i] + a) & 255
            elif f == 2: r[i] = (r[i] + u) & 255
            elif f == 3: r[i] = (r[i] + (a + u) // 2) & 255
            elif f == 4:
                e = a + u - c; pa, pb, pc = abs(e - a), abs(e - u), abs(e - c)
                r[i] = (r[i] + (a if pa <= pb and pa <= pc else u if pb <= pc else c)) & 255
        rows.append(r); prev = r
    def px(x, y):
        o = rows[y]; i = x * ch
        if alpha: assert kind == 6; return o[i], o[i + 1], o[i + 2], o[i + 3]
        if kind == 3: j = o[i] * 3; return pal[j], pal[j + 1], pal[j + 2]
        return (o[i], o[i], o[i]) if kind in (0, 4) else (o[i], o[i + 1], o[i + 2])
    return w, h, [[px(x, y) for x in range(w)] for y in range(h)]
def save(path, w, h, rows):
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(b"".join(b"\0" + r for r in rows), 9)) + chunk(b"IEND", b""))

def draw(tris, tex, size, tilt, turn, roll, fine=2):
    tw, th, px = tex; ct, st = math.cos(math.radians(turn)), math.sin(math.radians(turn)); a = math.radians(tilt); ca, sa = math.cos(a), math.sin(a); cr, sr = math.cos(math.radians(roll)), math.sin(math.radians(roll))
    pts = [c[0] for t in tris for c in t]; mid = [(min(p[i] for p in pts) + max(p[i] for p in pts)) / 2 for i in range(3)]
    span = [max(p[i] for p in pts) - min(p[i] for p in pts) for i in range(3)]; up = span.index(min(span)); e, f = [i for i in range(3) if i != up]   # the thinnest way is up
    swap = span[e] < span[f]; e, f = (f, e) if swap else (e, f); side = -1 if swap != (up == 1) else 1     # side: or it would be mirrored
    def view(p):
        x, y, z = p[e] - mid[e], side * (p[f] - mid[f]), p[up] - mid[up]
        x, y = x * ct - y * st, x * st + y * ct
        y, d = y * sa + z * ca, z * sa - y * ca                                    # d: towards the eye
        return x * cr - y * sr, x * sr + y * cr, d
    T = [[(view(c[0]), c[1]) for c in t] for t in tris]; xs = [c[0][0] for t in T for c in t]; ys = [c[0][1] for t in T for c in t]
    k = (size * fine - 4 * fine) / max(max(xs) - min(xs), max(ys) - min(ys)); W = int((max(xs) - min(xs)) * k + 4 * fine) // fine * fine; H = int((max(ys) - min(ys)) * k + 4 * fine) // fine * fine
    x0, y0 = min(xs), max(ys); depth = [[-1e9] * W for _ in range(H)]; col = [[None] * W for _ in range(H)]
    def sample(u, v):
        x, y = u * tw - 0.5, (1 - v) * th - 0.5; i, j = math.floor(x), math.floor(y); fx, fy = x - i, y - j
        q = lambda i, j: px[min(th - 1, max(0, j))][min(tw - 1, max(0, i))]
        A, B, C, D = q(i, j), q(i + 1, j), q(i, j + 1), q(i + 1, j + 1)
        return [(A[n] * (1 - fx) + B[n] * fx) * (1 - fy) + (C[n] * (1 - fx) + D[n] * fx) * fy for n in range(3)]
    for t in T:
        (p, q, r) = [((c[0][0] - x0) * k + 2 * fine, (y0 - c[0][1]) * k + 2 * fine, c[0][2] * k) for c in t]
        n = [(q[1] - p[1]) * (r[2] - p[2]) - (q[2] - p[2]) * (r[1] - p[1]), (q[2] - p[2]) * (r[0] - p[0]) - (q[0] - p[0]) * (r[2] - p[2]), (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])]
        area = n[2]; ln = math.sqrt(sum(c * c for c in n))
        if abs(area) < 1e-6: continue
        if area < 0: n = [-c for c in n]
        light = 0.62 + 0.5 * max(0, (-0.35 * n[0] - 0.55 * n[1] + 0.76 * n[2]) / ln)       # from the upper left
        for y in range(max(0, int(min(p[1], q[1], r[1]))), min(H, int(max(p[1], q[1], r[1])) + 2)):
            for x in range(max(0, int(min(p[0], q[0], r[0]))), min(W, int(max(p[0], q[0], r[0])) + 2)):
                X, Y = x + 0.5, y + 0.5
                b = ((r[0] - X) * (p[1] - Y) - (r[1] - Y) * (p[0] - X)) / area; c = ((p[0] - X) * (q[1] - Y) - (p[1] - Y) * (q[0] - X)) / area; a_ = 1 - b - c
                if a_ < -1e-9 or b < -1e-9 or c < -1e-9: continue
                z = a_ * p[2] + b * q[2] + c * r[2]
                if z > depth[y][x]:
                    depth[y][x] = z; s = sample(*[a_ * t[0][1][i] + b * t[1][1][i] + c * t[2][1][i] for i in (0, 1)]); col[y][x] = [min(255, v * light) for v in s]
    rows = []
    for y in range(0, H, fine):
        o = bytearray()
        for x in range(0, W, fine):
            hit = [col[y + j][x + i] for j in range(fine) for i in range(fine) if col[y + j][x + i]]
            o += bytes([int(sum(h[n] for h in hit) / len(hit)) for n in range(3)] + [255 * len(hit) // (fine * fine)]) if hit else b"\0\0\0\0"
        rows.append(bytes(o))
    return W // fine, H // fine, rows

if __name__ == "__main__":
    where = lambda n: G / "models_X" / "WorldItems" / f"{n}.fbx"
    if sys.argv[1] == "info":
        for i, t in enumerate(mesh(where(sys.argv[2]))):
            p = [c[0] for q in t for c in q]; u = [c[1] for q in t for c in q]
            print(i, len(t), "triangles; size", *["%.3f..%.3f" % (min(c[k] for c in p), max(c[k] for c in p)) for k in range(3)], "| texture", *["%.2f..%.2f" % (min(c[k] for c in u), max(c[k] for c in u)) for k in range(2)])
    else:
        name, tex, out, size, tilt, turn, roll = sys.argv[1:8]; parts = mesh(where(name)); pick = [int(i) for i in sys.argv[8].split(",")] if len(sys.argv) > 8 else range(len(parts))
        w, h, rows = draw([t for i in pick for t in parts[i]], png(G / "textures" / "WorldItems" / f"{tex}.png"), int(size), float(tilt), float(turn), float(roll))
        save(Path(out), w, h, rows); print(out, f"{w}x{h}")
