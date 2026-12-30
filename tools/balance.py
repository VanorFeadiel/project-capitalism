"""Compares price formulas with the original's prices and with what the sections hold; lists free squares at the mall."""
import pickle, sys, pathlib, statistics as st, collections
sys.path.insert(0, str(pathlib.Path(__file__).parent))
WORK = pathlib.Path(__file__).parent.parent / "work"
D = pickle.load(open(WORK / "sections.pkl", "rb")); S = D["S"]; inc = pickle.load(open(WORK / "section_income.pkl", "rb"))
import pricefit as F
box = (13515, 1261); a = 284 / 159; c = 1283 - a * (box[0] - box[1]); d = 345 - a / 2 * (box[0] + box[1])
seen = collections.defaultdict(int)
for n, (px, py) in F.L.items():
    u, v = (px - c) / a, (py - d) / (a / 2); i = F.lab[int((v - u) / 2) // 4 * F.W + int((u + v) / 2) // 4]
    if i in S and S[i]["kind"] in ("block", "lot"): seen[i] += F.PR[n]
def price(t, base, r1, knee, r2): return base + r1 * min(t, knee) + r2 * max(0, t - knee)
town = [s for s in S.values() if s["kind"] in ("block", "lot") and s["town"]]; allb = [(i, s) for i, s in S.items() if s["kind"] in ("block", "lot")]
for f in ((400, 1.5, 5000, .4), (400, 1.0, 5000, .25), (500, 0.8, 5000, .2), (400, 1.2, 4000, .15), (300, 1.0, 4000, .1)):
    pr = {i: price(s["tiles"], *f) for i, s in allb}; m = [(pr[i], v) for i, v in seen.items()]
    can = [i for i, _ in allb]; prof = [inc.get(i, 0) / pr[i] for i in can]
    print(f, "matched area: formula $%d original $%d, corr %.2f | all towns $%d, everything $%d, held $%d | median price $%d max $%d | sections that pay for themselves %d%%" % (
        sum(p for p, _ in m), sum(v for _, v in m), st.correlation([p for p, _ in m], [v for _, v in m]), sum(price(s["tiles"], *f) for s in town), sum(pr.values()), sum(inc.get(i, 0) for i in can), st.median(pr.values()), max(pr.values()), 100 * sum(p >= 1 for p in prof) / len(prof)))
print("original list: 824 sections, 57 known add up to", sum(F.PR.values()), "median", st.median(F.PR.values()))
mall = next(i for i, s in S.items() if s["kind"] == "mall")
print("round the mall:", [(i, S[i]["kind"], S[i]["tiles"], round(price(S[i]["tiles"], 400, 1.0, 5000, .25)), round(inc.get(i, 0))) for i in S[mall]["nb"]])
found, bare = pickle.load(open(WORK / "income.pkl", "rb"))
g = {(x, y): (r, t) for x, y, r, t in bare}
street = lambda q: q in g and not g[q][0] and all(t.startswith(("blends_street", "street_trafficlines", "street_decoration", "overlay_grime", "d_streetcracks", "blends_natural")) for t in g[q][1])
spots = [(x, y) for x in range(13520, 13770) for y in range(1395, 1488) if all(street((x + i, y + j)) for i in range(-7, 8) for j in range(-7, 8))]
print("landing spots 15x15 clear", len(spots), spots[:: max(1, len(spots) // 12)][:14])
hall = [(x, y, r) for (x, y), (r, t) in g.items() if r in ("hall", "foodcourt", "mallhall") and len(t) == 1 and 13515 < x < 13674 and 1261 < y < 1406]
print("mall rooms", collections.Counter(r for r, _ in [g[q] for q in g if 13515 < q[0] < 13674 and 1261 < q[1] < 1406]).most_common(12))
clear = [(x, y) for x, y, _ in hall if all((x + i, y + j) in g and g[x + i, y + j][0] == g[x, y][0] and len(g[x + i, y + j][1]) == 1 for i in (-1, 0, 1) for j in (-1, 0, 1))]
print("spawn squares", len(clear), clear[:: max(1, len(clear) // 14)][:16])
