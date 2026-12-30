"""The rooftop stairs of the mall, tile by tile, from work/mall_levels.pkl."""
import pickle, pathlib, collections, sys
L = pickle.load(open(pathlib.Path(__file__).parent.parent / "work" / "mall_levels.pkl", "rb"))
x0, x1, y0, y1 = map(int, sys.argv[1:5])
for z in map(int, sys.argv[5].split(",")):
    print("level", z, "x", x0, "to", x1); names = collections.Counter()
    for y in range(y0, y1):
        s = ""
        for x in range(x0, x1):
            v = L.get((x, y, z)); t = v[1] if v else []; names.update(q for q in t)
            s += "S" if any("stairs" in q for q in t) else "E" if any("escal" in q for q in t) else "D" if any("door" in q for q in t) else "#" if any(q.startswith("walls") and "detail" not in q for q in t) else "=" if any("railing" in q or "fencing" in q for q in t) else "*" if any(q.startswith(("industry", "rooftop", "appliances", "lighting")) for q in t) else "r" if v and v[0] else "s" if any("exterior_street" in q for q in t) else "f" if any("floor" in q or "roofs" in q for q in t) else "." if not v else "?"
        print("%6d %s" % (y, s))
    print("  rooms", collections.Counter(v[0] for k, v in L.items() if k[2] == z and x0 <= k[0] < x1 and y0 <= k[1] < y1).most_common(6)); print("  tiles", [(n, c) for n, c in names.most_common(400) if any(w in n for w in ("stairs", "door", "railing", "fencing", "trapdoor", "exterior_street", "ladder"))][:26])
