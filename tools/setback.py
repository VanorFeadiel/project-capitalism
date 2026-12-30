"""What the open land costs that is needed to reach the town sections set back from every road, and how many sections
each town has. Works on the finished map data (ProjectCapitalism_Data.lua), like the game does."""
import re, heapq, collections, pack
t = pack.DATA.read_text("utf8"); towns = re.findall(r'"([^"]+)"', re.search(r"towns = \{(.*?)\},\n", t).group(1))
S = {}
for n, m in enumerate(re.finditer(r'^\{(\d),(\d+),(\d+),(\d+),(\d+),(\d+),"([^"]*)",\{[^}]*\},\{([^}]*)\}\},$', t, re.M), 1):
    k, town, tiles, area = map(int, m.group(1, 2, 3, 4)); S[n] = (k, town, tiles, area, [int(q) for q in m.group(8).split(",") if q])
def price(i):
    if i < 0: return 810
    k, _, tiles, area, _ = S[i]
    p = 100 + .05 * area if k == 4 else 150 + .01 * area if k == 5 else 200 + .02 * area if tiles == 0 else 400 + min(tiles, 5000) + .25 * max(0, tiles - 5000)
    return max(10, int(p / 10 + .5) * 10)
back = collections.defaultdict(set)
for i, s in S.items():
    for n in s[4]:
        if n < 0: back[n].add(i)
nb = lambda i: S[i][4] if i > 0 else back[i]
goal = {i for i, s in S.items() if s[1] and s[2] and s[0] <= 3}
own = {1}; q = [1]                                           # everything reachable through buildings and roads
while q:
    for n in nb(q.pop()):
        if n > 0 and n not in own and S[n][0] <= 4: own.add(n); q.append(n)
missing = goal - own; spent = pieces = 0; dear = []
while goal - own:                                            # always the cheapest open land that opens another town section
    best = {i: 0 for i in own}; prev = {}; h = [(0, i) for i in own]; heapq.heapify(h)
    while h:
        c, i = heapq.heappop(h)
        if c > best[i]: continue
        if i in goal and i not in own: break
        for n in nb(i):
            d = c + (0 if n in own else 0 if n in goal else price(n))
            if n not in best or d < best[n]: best[n] = d; prev[n] = i; heapq.heappush(h, (d, n))
    spent += c; dear.append(c)
    while i not in own: pieces += i not in goal; own.add(i); i = prev[i]
print(len(missing), "set-back town sections; open land and roads needed:", pieces, "pieces, $%s" % format(spent, ","), "| dearest single one $%d" % max(dear))
g = sum(price(i) for i in goal); print("all", len(goal), "town sections cost $%s; average $%d" % (format(g, ","), g / len(goal)))
c = collections.Counter(towns[S[i][1] - 1] for i in goal); print(dict(c.most_common()))
