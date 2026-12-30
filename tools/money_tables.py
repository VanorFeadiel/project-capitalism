"""Lists the loot tables that contain Money or MoneyBundle, with rolls and weights."""
import re
G = r"C:\Program Files (x86)\Steam\steamapps\common\ProjectZomboid\media\lua\server\Items\\"
def scan(name, ind):
    cur, out = None, {}
    for l in open(G + name, encoding="utf8", errors="replace"):
        l = l.expandtabs(4)
        m = re.match(r"^ {%d}[\[\"']*(\w+)[\"'\]]*\s*=\s*\{" % ind, l)
        if m: cur = m.group(1); out.setdefault(cur, [0, []])
        m = re.search(r"\brolls\s*=\s*(\d+)", l)
        if m and cur and not out[cur][0]: out[cur][0] = int(m.group(1))
        for a, w in re.findall(r"\"(Money|MoneyBundle)\"\s*,\s*([\d.]+)", l):
            if cur: out[cur][1].append((a, float(w)))
    return {k: v for k, v in out.items() if v[1]}
if __name__ == "__main__":
    for f, i in (("ProceduralDistributions.lua", 4), ("Distributions.lua", 8), ("Distribution_BagsAndContainers.lua", 4)):
        r = scan(f, i); print("==", f, len(r))
        for k, (rolls, v) in r.items():
            c = {}
            for a, w in v: c.setdefault(a, []).append(w)
            print("  ", k, "rolls", rolls, c)
