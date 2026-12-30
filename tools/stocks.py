"""Which sections belong to a company that has stock certificates in the game. Sources, all from the game's own files:
the named zones of the map (objects.lua), the room names, and the places on the flyers (PrintMediaDefinitions.lua);
and the coordinates on the companies' pages of pzwiki.net (December 2026), each checked against the map: see EXPECT.
Used by make_mod.py. Run alone, it prints the places and how many certificates the county holds."""
import re, pickle, pathlib, collections
G = pathlib.Path(r"C:\Program Files (x86)\Steam\steamapps\common\ProjectZomboid\media"); WORK = pathlib.Path(__file__).parent.parent / "work"
# the game's name for the company (text IGUI_<name>): zones, rooms, flyers
COMPANIES = {
    "Fossoil": (["fossoil"], ["fossoil"], ["fossoil1", "fossoil2", "fossoil3", "fossoil4", "fossoil5", "fossoil6", "fossoil7", "fossoil8", "fossoilfield"]),
    "SpiffoCorp": (["spiffo"], ["spiffo_dining"], ["spiffoshiringdixie", "spiffoshiringlouisville", "spiffoshiringwestpoint"]),
    "GigaMart": (["gigamart"], ["gigamart"], []),
    "Zippee": ([], ["zippeestore"], []),
    "SeahorseCoffeeCorp": (["seahorse", "seahorses"], [], []),
    "MassGenfacCo": (["massgenfac"], [], []),                 # only its car parks are named: the works next to them
    "McCoyLogging": (["mccoys"], [], ["mccoyloggingcorp"]),
    "HavishamHotels": ([], [], ["havishamsuites"]),
    "AmericanTire": ([], [], ["americantire"]),
}
# from the wiki: x, y of each place. A company that is only here has no zone, room or flyer of its own in the files.
WIKI = {
    "Fossoil": "12077x1615 13008x1586", "SpiffoCorp": "12716x1635 13077x1637 881x13059", "GigaMart": "12652x1667", "HavishamHotels": "12619x1335",
    "SeahorseCoffeeCorp": "13907x5812 13082x1598 13110x1582 12422x3695 12704x2318 15508x2896 12505x1446", "Zippee": "12811x1297",
    "MassGenfacCo": "12105x1314 12540x3644 10617x9313 3118x14474", "McCoyLogging": "10324x9594", "AmericanTire": "13100x1761 13278x2964 12258x6931 1937x6407",
    "Pharmahug": "6468x5266 12807x1336 13235x1291 13118x2126 13520x1264 11929x6804 10143x12752 13913x5837 402x9870 2475x14478 15508x2920",
    "ValuInsurance": "13659x5671 13951x3126 12376x1627 10623x10131 12101x2013 12562x3619 11867x6887 10610x10346",
    "PalmTravel": "6424x5267 13513x1384 13917x5789 8082x11561", "UnitedShippingLogistics": "12205x1348 12662x2216 12626x3704 10073x12776",
    "TISConstruction": "12665x2137 10079x9593 13560x1641", "AmeriGlobeInc": "12306x3534", "FunXtremeInc": "12366x1323", "FinneganGroup": "13608x1698",
    "ValuTech": "12545x3699", "Egenerex": "12196x1258", "KittenKnives": "12171x1392", "PerfickPotatoCo": "12278x1355", "YuriDesign": "12807x1211", "ReallyHardSteel": "12580x3646",
}
# a room that must stand within 25 tiles of every wiki place of that company
EXPECT = {"Pharmahug": "pharmacy", "AmericanTire": "carsupply|mechanic", "GigaMart": "office|giga", "SeahorseCoffeeCorp": "cafe|coffee|kitchen", "ValuInsurance": "office", "PalmTravel": "office", "AmeriGlobeInc": "office",
          "UnitedShippingLogistics": "office|warehouse|storage", "ValuTech": "radiofactory", "Egenerex": "batteryfactory", "KittenKnives": "knifefactory", "PerfickPotatoCo": "potatostorage", "YuriDesign": "clothingstore|clothesstore",
          "FunXtremeInc": "lasertag|arcade|bowling", "FinneganGroup": "lab|office", "ReallyHardSteel": "metal|factory", "MassGenfacCo": "factory|warehouse", "Zippee": "zippee|conveniencestore"}
for _c in WIKI: COMPANIES.setdefault(_c, ([], [], []))
def places(D=None):
    """{company: {section: [sources]}}, and the places that are on no section with a building"""
    D = D or pickle.load(open(WORK / "sections.pkl", "rb")); lab, S, W, P = D["lab"], D["S"], D["W"], D["P"]
    ok = lambda i: i in S and S[i]["kind"] in ("mall", "block", "lot") and S[i]["tiles"] > 0
    t = (G / "maps/Muldraugh, KY/objects.lua").read_text("utf8", "replace"); zones = collections.defaultdict(list)
    for m in re.finditer(r'\{ name = "([^"]*)", type = "(ZombiesType|ParkingStall)", x = (\d+), y = (\d+), z = (-?\d+), width = (\d+), height = (\d+)', t):
        n = m[1].strip().lower()
        if m[2] == "ZombiesType" or n == "massgenfac": zones[n].append(tuple(map(int, (m[3], m[4], m[6], m[7]))))
    f = (G / "lua/shared/PrintMedia/PrintMediaDefinitions.lua").read_text("utf8", "replace"); rooms = collections.defaultdict(list)
    for (cx, cy), (rm, _) in pickle.load(open(WORK / "headers.pkl", "rb")).items():
        for n, _, rs in rm: rooms[n.lower()] += [(x + cx * 256, y + cy * 256, w, h) for x, y, w, h in rs]
    out, lost = {}, []
    for c, (zs, rs, fs) in COMPANIES.items():
        got = collections.defaultdict(list); src = [("zone", r) for z in zs for r in zones[z]] + [("room", r) for n in rs for r in rooms[n]]
        for n in fs:
            m = re.search(r"\b%s = \{ location1 = \{ \{\s*x1\s*=\s*(\d+),\s*y1\s*=\s*(\d+),\s*x2\s*=\s*(\d+),\s*y2\s*=\s*(\d+)" % n, f); assert m, n
            a, b, x, y = map(int, m.groups()); src.append(("flyer", (a, b, x - a + 1, y - b + 1)))
        for q in WIKI.get(c, "").split(): x, y = map(int, q.split("x")); src.append(("wiki", (x, y, 1, 1)))
        for how, (x, y, w, h) in src:
            n = collections.Counter(lab[yy * W + xx] for yy in range(y // P, (y + h - 1) // P + 1) for xx in range(x // P, (x + w - 1) // P + 1))
            hit = [i for i, _ in n.most_common() if ok(i)]
            if how == "wiki":
                near = {r for r, rs in rooms.items() for a, b, v, u in rs if a - 25 < x < a + v + 25 and b - 25 < y < b + u + 25}
                if c in EXPECT and not any(re.search(EXPECT[c], r) for r in near): lost.append((c, how, x, y, sorted(near))); continue
                if not hit:                                                    # a point on the pavement: the nearest lot within 16 tiles
                    m = collections.Counter(lab[yy * W + xx] for yy in range(y // P - 4, y // P + 5) for xx in range(x // P - 4, x // P + 5)); hit = [i for i, _ in m.most_common() if ok(i)]
            if c == "MassGenfacCo" and how == "zone": hit = [i for i in hit if any("factory" in r for r in S[i]["rooms"])]      # not a van parked at a police station
            if hit: got[hit[0]].append((how, x, y))
            else: lost.append((c, how, x, y, [(S[i]["kind"], S[i]["tiles"]) for i in n if i in S]))
        out[c] = dict(got)
    return out, lost
if __name__ == "__main__":
    D = pickle.load(open(WORK / "sections.pkl", "rb")); S = D["S"]; out, lost = places(D)
    for c, q in out.items():
        print("%s: %d sections" % (c, len(q)))
        for i, src in q.items(): s = S[i]; print("   %-5s %-14s %6d tiles %-26s %s  %s" % (s["kind"], s["town"], s["tiles"], s["street"], dict(collections.Counter(h for h, _, _ in src)), src[0][1:]))
    print("not used:"); [print("  ", q) for q in lost]
    from money_survey import table
    found = pickle.load(open(WORK / "income.pkl", "rb"))[0]
    PD = table(G / "lua/server/Items/ProceduralDistributions.lua", "ProceduralDistributions.list = "); DD = table(G / "lua/server/Items/Distributions.lua", "local distributionTable = ")
    def count(d):
        c = 0
        for part in (d, d.get("junk")):
            it = part.get("items") if isinstance(part, dict) else None; n = 1; r = part.get("rolls", 0) if isinstance(part, dict) else 0
            while isinstance(it, dict) and n + 1 in it:
                if it[n] == "StockCertificate" and isinstance(r, float): c += r * min(it[n + 1], 100) / 100
                n += 2
        return c
    proc = {k: count(v) for k, v in PD.items() if isinstance(v, dict)}; by, sec = collections.Counter(), collections.Counter()
    for (i, r, t), n in found.items():
        for src in (DD.get(r), DD.get("all")):
            if not isinstance(src, dict): continue
            d = src.get(t) or (src.get("other") if src is DD.get(r) else None)
            if not isinstance(d, dict): continue
            if d.get("procedural"):
                L = [x for x in d.get("procList", {}).values() if isinstance(x, dict)]; L = [x for x in L if not any(k.startswith("forceFor") for k in x)] or L; w = [x.get("weightChance", 100) or 0 for x in L]
                v = sum(proc.get(x["name"], 0) * a for a, x in zip(w, L)) / (sum(w) or 1)
            else: v = count(d)
            by[r] += v * n; sec[i] += v * n; break
    mall = next(i for i, s in S.items() if s["kind"] == "mall")
    print("certificates at loot factor 1: county %.0f, mall %.1f" % (sum(by.values()), sec[mall])); print([(k, round(v)) for k, v in by.most_common(10)])
    inc = pickle.load(open(WORK / "section_income.pkl", "rb")); print("all other sellable loot: county $%d, mall $%d" % (sum(inc.values()), inc[mall]))
