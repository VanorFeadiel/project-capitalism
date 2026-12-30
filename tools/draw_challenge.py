"""The picture for the Challenge menu (512x256): the helicopter over the mall's roof at dusk, someone on the rope."""
import math
from draw import Scene, helicopter, half, save, SRC
W, H = 512, 256
s = Scene(W * 2, H * 2, .7, 590, 214); helicopter(s, 0, 0); _, _, q = half(s)
hx, hy = 290, 104                                             # where the rope leaves the helicopter
fx, fy = 290, 162                                            # hands of the figure on it
towers = [(0, 40, 104), (44, 34, 132), (84, 52, 92), (142, 28, 146), (176, 44, 118), (330, 40, 126), (374, 30, 98), (408, 48, 140), (462, 50, 110)]
def back(x, y):
    if y >= 206: return (58, 60, 66) if (x + 2 * y) % 64 > 1 and (x - 2 * y) % 64 > 1 else (44, 46, 52)      # the roof
    for a, w, top in towers:
        if a <= x < a + w and y >= top: return (214, 178, 96) if (x - a) % 8 in (3, 4) and (y - top) % 11 in (4, 5, 6) and (x // 8 * 7 + y // 11 * 13) % 9 == 0 else (24, 24, 36)
    t = y / 206; return (int(38 + 190 * t ** 1.6), int(36 + 84 * t ** 1.5), int(66 + 14 * t))
def person(x, y):
    dx, dy = x - fx, y - fy
    if math.hypot(dx - 5, dy - 5) < 4.2: return (196, 150, 118)
    if abs(dx - 5.5) < 4.6 and 9 <= dy < 24: return (52, 74, 120)
    if 9 <= dy < 12 and 0 <= dx < 6 or 0 <= dy < 11 and abs(dx - dy * .25) < 1.6: return (52, 74, 120)
    if 24 <= dy < 40 and (abs(dx - 3.5 + (dy - 24) * .22) < 2 or abs(dx - 7.5 - (dy - 24) * .1) < 2): return (62, 54, 44)
for y in range(H):
    for x in range(W):
        i = (y * W + x) * 4; bg = back(x, y); over = q[i + 3] / 255
        if y > hy and y < 206 and abs(x - hx) < .8: bg = (16, 14, 12)
        p = person(x, y); bg = p or bg
        c = [int(a * over + b * (1 - over)) for a, b in zip(q[i:i + 3], bg)]
        q[i:i + 4] = bytes((*c, 255))
save(SRC / "media/textures/ProjectCapitalism/challenge.png", W, H, q); print("drawn")
