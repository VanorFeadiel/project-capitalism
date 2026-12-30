"""Draws the landed helicopter (isometric, 64x32 pixels per half tile like the game) and the mod's poster."""
import math, struct, zlib, pathlib
SRC = pathlib.Path(__file__).parent.parent / "source"
def save(path, w, h, px):
    path.parent.mkdir(parents=True, exist_ok=True); ch = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    raw = b"".join(b"\0" + bytes(px[y * w * 4:(y + 1) * w * 4]) for y in range(h))
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + ch(b"IDAT", zlib.compress(raw, 9)) + ch(b"IEND", b""))
class Scene:
    def __init__(s, w, h, k, ox, oy): s.w, s.h, s.k, s.ox, s.oy = w, h, k, ox, oy; s.z = [-1e9] * (w * h); s.px = bytearray(w * h * 4)
    def dot(s, x, y, z, c, a=255, solid=True):
        u, v = int(s.ox + (x - y) * 64 * s.k), int(s.oy + (x + y) * 32 * s.k - z * 78 * s.k); d = x + y + z * .8
        if 0 <= u < s.w and 0 <= v < s.h:
            i = v * s.w + u
            if d < s.z[i]: return
            if solid: s.z[i] = d; s.px[i * 4:i * 4 + 4] = bytes((*[max(0, min(255, int(q))) for q in c], a))
            elif s.px[i * 4 + 3] < 255: s.z[i] = d; s.px[i * 4:i * 4 + 4] = bytes((*c, a))
    def blob(s, cx, cy, cz, rx, ry, rz, col, pick=None):
        n = int(max(rx, ry, rz) * 71 * s.k * 4.6)
        for i in range(n):
            t = math.pi * (i + .5) / n; m = max(8, int(2 * n * math.sin(t)))
            for j in range(m):
                p = 2 * math.pi * j / m; a, b, c = math.sin(t) * math.cos(p), math.sin(t) * math.sin(p), math.cos(t); l = .55 + .5 * max(0, a * .25 + b * .45 + c * .85); q = pick(a, b, c) if pick else col
                s.dot(cx + a * rx, cy + b * ry, cz + c * rz, [v * l for v in q])
    def bar(s, p, q, r, col):
        L = math.dist(p, q); n = int(L * 190 * s.k) + 1
        for i in range(n + 1):
            t = i / n; r0 = r[0] + (r[1] - r[0]) * t; c = [p[k] + (q[k] - p[k]) * t for k in range(3)]; m = int(r0 * 80 * s.k * 14) + 6
            for j in range(m): a = 2 * math.pi * j / m; l = .55 + .45 * max(0, math.sin(a)); s.dot(c[0] + (0 if abs(q[0] - p[0]) > abs(q[1] - p[1]) else math.cos(a) * r0), c[1] + (math.cos(a) * r0 if abs(q[0] - p[0]) > abs(q[1] - p[1]) else 0), c[2] + math.sin(a) * r0, [v * l for v in col])
def helicopter(s, x, y):
    red, white, glass, grey = (178, 34, 38), (225, 225, 220), (70, 105, 130), (70, 70, 74)
    for d in (-.75, .75):
        s.bar((x - 1.5, y + d, .08), (x + 1.7, y + d, .08), (.05, .05), grey)
        for q in (-.8, .8): s.bar((x + q, y + d, .08), (x + q, y + d * .6, .55), (.04, .04), grey)
    s.bar((x - 1.2, y, 1.25), (x - 5.0, y, 1.55), (.34, .12), red); s.bar((x - 4.9, y, 1.5), (x - 5.3, y, 2.4), (.13, .08), white); s.bar((x - 4.6, y - .6, 1.6), (x - 4.6, y + .6, 1.6), (.06, .06), white)
    s.blob(x, y, 1.1, 2.0, .85, .78, red, lambda a, b, c: glass if a > .45 and c > -.15 or (abs(a) < .38 and .05 < c < .7 and abs(a) > .05) else white if -.25 < c < -.08 else red)
    s.blob(x - .3, y, 1.9, .75, .38, .3, grey); s.bar((x - .2, y, 2.0), (x - .2, y, 2.55), (.07, .07), grey)
    # flat, see-through layers: worked out for each pixel, so there are no gaps
    def flat(z, inside):
        for v in range(s.h):
            for u in range(s.w):
                m, q = (u + .5 - s.ox) / (64 * s.k), (v + .5 - s.oy + z * 78 * s.k) / (32 * s.k); px, py = (q + m) / 2 - x, (q - m) / 2 - y; a = inside(px, py); i = v * s.w + u
                if not a or px + x + py + y + z * .8 < s.z[i]: continue
                o = s.px[i * 4 + 3]; k = a / 255
                if o == 0: s.px[i * 4:i * 4 + 4] = bytes((30, 30, 34, a))
                else: s.px[i * 4:i * 4 + 3] = bytes(int(c * (1 - k) + 30 * k) for c in s.px[i * 4:i * 4 + 3]); s.px[i * 4 + 3] = int(o + (255 - o) * k)
    def rotor(px, py):
        r = math.hypot(px + .2, py)
        if r > 4 or r < .08: return 0
        a = math.degrees(math.atan2(py, px + .2)) % 180; return 130 if a < 7 else int(95 - a * 1.3) if a < 50 else 26
    flat(0, lambda px, py: int(110 * max(0, 1 - math.hypot(px / 2.3, py / 1.15) ** 3)) if abs(px) < 2.3 else 0); flat(2.6, rotor)
def half(s):                                                                    # drawn at twice the size, then averaged
    w, h = s.w // 2, s.h // 2; out = bytearray(w * h * 4)
    for y in range(h):
        for x in range(w):
            q = [s.px[k:k + 4] for k in ((y * 2 * s.w + x * 2) * 4, (y * 2 * s.w + x * 2 + 1) * 4, ((y * 2 + 1) * s.w + x * 2) * 4, ((y * 2 + 1) * s.w + x * 2 + 1) * 4)]; a = sum(p[3] for p in q)
            if a: out[(y * w + x) * 4:(y * w + x) * 4 + 4] = bytes((*[sum(p[c] * p[3] for p in q) // a for c in range(3)], a // 4))
    return w, h, out
if __name__ == "__main__":
    # the game puts the middle of the lower edge on a square 3,3 from the landing spot: the spot is 192 pixels higher
    s = Scene(820 * 2, 592 * 2, 2, 410 * 2, 400 * 2); helicopter(s, 0, 0); save(SRC / "media/textures/ProjectCapitalism/helicopter.png", *half(s))
    p = Scene(1024, 1024, 1.16, 530, 650); helicopter(p, 0, 0); _, _, q = half(p)
    for y in range(512):
        for x in range(512):
            i = (y * 512 + x) * 4; a = q[i + 3] / 255; u, v = (x - 256) / 64 + (y - 330) / 32, (y - 330) / 32 - (x - 256) / 64
            bg = (24 + y // 12, 26 + y // 14, 44 + y // 10) if y < 210 else ((62, 64, 66) if (int(u // 2) + int(v // 2)) % 2 else (34, 92, 46)) if abs(u % 2 - 1) < .94 and abs(v % 2 - 1) < .94 else (214, 178, 40)
            q[i:i + 4] = bytes((*[int(c * a + b * (1 - a)) for c, b in zip(q[i:i + 3], bg)], 255))
    save(SRC / "poster.png", 512, 512, q)
