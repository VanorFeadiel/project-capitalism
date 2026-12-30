"""What one zombie's pockets are worth to the helicopter: expected value from the game's own tables, before any loot setting.
Wallets and bags are opened one level deep. Clothes, outfits and attached things are not counted (nothing in them sells)."""
import sys, pathlib, collections
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from money_survey import table, G
from income import values
if __name__ == "__main__":
    V = values(); DD = table(G / "lua/server/Items/Distributions.lua", "local distributionTable = "); A = DD["all"]
    def worth(d, deep=True):
        c = collections.Counter(); inner = collections.Counter()
        junk = d.get("junk") if isinstance(d.get("junk"), dict) else {}
        for part, rolls in ((d, d.get("rolls", 0)), (junk, junk.get("rolls", 0))):
            it = part.get("items"); n = 1
            while isinstance(it, dict) and n + 1 in it:
                name, p = it[n], rolls * min(it[n + 1], 100) / 100
                if name in V: c[name] += p * V[name]
                bag = DD.get(name)
                if deep and isinstance(bag, dict) and "rolls" in bag:
                    for k, v in worth(bag, False).items(): inner[k + " in " + name] += p * v
                n += 2
        return c + inner
    for k in ("inventorymale", "inventoryfemale"):
        w = worth(A[k]); print(k, "rolls", A[k].get("rolls"), "= $%.2f" % sum(w.values()), [(a, round(b, 2)) for a, b in w.most_common(12)])
    print("5 rarest-first check, chances:", [(A["inventorymale"]["items"][n], A["inventorymale"]["items"][n + 1]) for n in range(1, 24, 2)])
