"""Random places with the section they should give, from the survey itself (not from the built file)."""
import pickle, random, sys, pathlib
W0 = pathlib.Path(__file__).parent.parent / "work"; D = pickle.load(open(W0 / "sections.pkl", "rb")); num = pickle.load(open(W0 / "num.pkl", "rb"))
random.seed(5); cells = sorted(D["cells"]); have = set(cells); out = []
for _ in range(3000):
    cx, cy = random.choice(cells); x, y = cx * 256 + random.randrange(256), cy * 256 + random.randrange(256); out.append((x, y, num[D["lab"][(y // 4) * D["W"] + x // 4]]))
while len(out) < 3200:
    cx, cy = random.randrange(78), random.randrange(63)
    if (cx, cy) not in have: out.append((cx * 256 + random.randrange(256), cy * 256 + random.randrange(256), -(cx * 100 + cy + 1)))
raven = pickle.load(open(W0 / "raven/points.pkl", "rb"))      # the same with the map Raven Creek, from tools/raven.py
open(sys.argv[1], "w").write("".join("local %s = {%s}\n" % (n, ",".join("{%d,%d,%d}" % q for q in v)) for n, v in (("POINTS", out), ("RAVEN", raven))))
