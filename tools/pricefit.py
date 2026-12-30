"""Finds the numbered blocks of the original's picture on the real map, and compares their price with building tiles."""
import pickle, pathlib, struct, zlib, sys, statistics as st
WORK = pathlib.Path(__file__).parent.parent / "work"
D = pickle.load(open(WORK / "sections.pkl", "rb")); lab, S, W, P = D["lab"], D["S"], D["W"], D["P"]
hdr = pickle.load(open(WORK / "headers.pkl", "rb"))
def png(path, x0, y0, x1, y1, z=1, marks=()):
    bpx = set()
    for (cx, cy), (rooms, _) in hdr.items():
        if (cx + 2) * 256 < x0 or cx * 256 > x1 or (cy + 2) * 256 < y0 or cy * 256 > y1: continue
        for n, lev, rs in rooms:
            if lev == 0 and n.lower() != "emptyoutside":
                for x, y, w, h in rs: bpx.update((xx, yy) for yy in range((y + cy * 256) // P, (y + cy * 256 + h - 1) // P + 1) for xx in range((x + cx * 256) // P, (x + cx * 256 + w - 1) // P + 1))
    mk = {(int(a / P) + i, int(b / P) + j) for a, b in marks for i in (-1, 0, 1) for j in (-1, 0, 1)}
    rows = []
    for y in range(y0 // P, y1 // P):
        r = bytearray()
        for x in range(x0 // P, x1 // P):
            i = lab[y * W + x]; k = S[i]["kind"] if i in S else None
            h = (i * 2654435761) & 0xffffffff; c = [90 + (h >> s & 127) for s in (3, 11, 19)]
            if k == "road": c = [60, 60, 60 + (h & 63)]
            elif k == "wood": c = [20, 60, 20]
            elif k is None: c = [0, 0, 0]
            elif (x, y) in bpx: c = [v // 2 for v in c]
            if (x, y) in mk: c = [255, 0, 0]
            r += bytes(c) * z
        rows += [b"\0" + bytes(r)] * z
    w = len(rows[0]) // 3
    ch = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, len(rows), 8, 2, 0, 0, 0)) + ch(b"IDAT", zlib.compress(b"".join(rows))) + ch(b"IEND", b""))
# label positions in the picture, read by eye, and the original's prices
L = {41:(680,90),39:(830,80),42:(607,125),40:(745,122),38:(1072,208),43:(614,227),37:(900,270),36:(1024,337),44:(430,277),45:(512,290),50:(338,318),49:(433,338),46:(655,322),47:(540,362),51:(367,367),52:(305,397),48:(532,416),57:(823,366),34:(681,428),35:(838,487),33:(595,471),55:(138,434),53:(413,440),54:(327,501),31:(504,514),32:(618,548),30:(412,563),29:(526,593),56:(200,548),28:(313,675),25:(713,622),24:(950,628),23:(1015,675),21:(851,667),22:(893,725),26:(561,731),20:(697,749),19:(602,778),27:(417,796),18:(579,865),17:(517,909),8:(1183,759),9:(1090,797),10:(967,800),11:(880,866),7:(1151,862),1:(1320,858),16:(732,895),15:(658,929),12:(819,929),6:(996,932),13:(738,972),5:(853,990),3:(1106,986),2:(1244,994),4:(998,1034),14:(676,1012)}
PR = dict(zip(range(1, 58), (1560,680,840,560,520,580,1320,3960,2340,3780,1680,880,2640,550,2500,2035,2300,5335,3180,1280,2820,2860,3762,5016,6540,3569,990,15420,4345,3190,1900,3905,2700,2820,2695,2820,2880,2400,3762,4620,4884,1750,3300,2150,1900,2700,660,2860,3200,3050,1750,3650,5150,5300,2580,8000,3652)))
if __name__ == "__main__":
    # the mall building: every room of the building(s) round the map's own label point
    box = None
    for (cx, cy), (rooms, bl) in hdr.items():
        for b in bl:
            r = [(x + cx * 256, y + cy * 256, w, h) for ri in b for x, y, w, h in rooms[ri][2] if rooms[ri][1] == 0]
            if not r: continue
            q = (min(a[0] for a in r), min(a[1] for a in r), max(a[0] + a[2] for a in r), max(a[1] + a[3] for a in r))
            if q[0] <= 13577 <= q[2] and q[1] <= 1332 <= q[3] and (not box or (q[2]-q[0]) * (q[3]-q[1]) > (box[2]-box[0]) * (box[3]-box[1])): box = q
    print("mall building", box, "ratio W:H", round((box[2] - box[0]) / (box[3] - box[1]), 2), "picture 1.15"); mall = lab[box[1] // P * W + box[0] // P + 8]
    mid = lab[(box[1] + box[3]) // 2 // P * W + (box[0] + box[2]) // 2 // P]; print("mall section", mid, {k: v for k, v in S[mid].items() if k != "rooms"})
    # isometric: picture x = a (X - Y) + c, picture y = a/2 (X + Y) + d ; top corner (1283,345) and right corner (1567,487) of the mall
    a = 284 / (box[2] - box[0]); c = 1283 - a * (box[0] - box[1]); d = 345 - a / 2 * (box[0] + box[1]); print("scale", round(a, 3))
    pos = {}
    for n, (px, py) in L.items(): u, v = (px - c) / a, (py - d) / (a / 2); pos[n] = ((u + v) / 2, (v - u) / 2)
    rows = []
    for n in sorted(pos):
        x, y = pos[n]; i = lab[int(y) // P * W + int(x) // P]; s = S.get(i)
        rows.append((n, i, s)); print("%3d $%6d at %5d,%5d -> %s" % (n, PR[n], x, y, s and "%d %s tiles %d area %d rooms %d" % (i, s["kind"], s["tiles"], s["area"], len(s["rooms"]))))
    seen = {}
    for n, i, s in rows:
        if s and s["kind"] in ("block", "lot"): seen.setdefault(i, []).append(n)
    pts = [(sum(PR[n] for n in v), S[i]["tiles"], S[i]["area"], v) for i, v in seen.items() if S[i]["tiles"]]
    for p in sorted(pts, key=lambda p: p[1]): print("   labels %-14s original $%6d  tiles %6d  land %6d  $/tile %.2f" % (p[3], p[0], p[1], p[2], p[0] / p[1]))
    pr, t = [p[0] for p in pts], [p[1] for p in pts]; print("sections matched", len(pts), "correlation price/tiles", round(st.correlation(pr, t), 2), "price/land", round(st.correlation(pr, [p[2] for p in pts]), 2), "total $ per tile", round(sum(pr) / sum(t), 3), "median", round(st.median(p / q for p, q in zip(pr, t)), 3))
    m, b = st.linear_regression(t, pr); print("line: $%.0f + %.3f x tiles" % (b, m))
    print("neighbours of the mall:"); mid = next(i for i, s in S.items() if s["kind"] == "mall")
    for q in S[mid]["nb"]: print("  ", q, S[q]["kind"], "tiles", S[q]["tiles"], "area", S[q]["area"], S[q]["street"])
    xs, ys = [p[0] for p in pos.values()], [p[1] for p in pos.values()]
    png(WORK / "nemap.png", int(min(xs)) - 150, int(min(ys)) - 150, box[2] + 150, int(max(ys)) + 150, 2, pos.values())
