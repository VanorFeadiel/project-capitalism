-- Project Capitalism: who owns what, what it costs, and what may be taken.
-- Everything here is plain logic without a screen, so it can be tested in the game's engine.
require "ProjectCapitalism_Data"
require "ProjectCapitalism_RavenCreek"
PCap = PCap or {}
local D = PCapData
PCap.MALL = 1
PCap.rev = 0                        -- goes up when land changes hands, so the map knows
PCap.KINDS = { "mall", "block", "lot", "road", "wood" }

function PCap.opt(name, default)
    local o = SandboxVars and SandboxVars.ProjectCapitalism
    local v = o and o[name]
    if v == nil then return default end
    return v
end
-- single player only for now: a server would have to own the money and the deeds
function PCap.on() return PCap.opt("Enabled", true) and not isClient() and not isServer() end

-- ---------------------------------------------------------------- the map
-- Decoded cells take 236 KB each and there are 1,256 of them, in a game that has 3 GB for everything: only the 32 to 64 used last are kept.
local grids, older, kept = {}, {}, 0
local function keep(key, g)
    if kept >= 32 then older, grids, kept = grids, {}, 0 end
    grids[key], kept = g, kept + 1
    return g
end
local function code(b) if b > 92 then return b - 36 end return b - 35 end
function PCap.grid(cx, cy)
    local key = cx * 100 + cy
    local g = grids[key]
    if g then return g end
    if older[key] then return keep(key, older[key]) end
    local c = D.cells[key]
    if not c then return false end
    g = {}
    local s, pal, n = c[1], c[2], 0
    for i = 1, #s, 2 do
        local id = pal[code(string.byte(s, i)) + 1]
        for _ = 0, code(string.byte(s, i + 1)) do n = n + 1; g[n] = id end
    end
    return keep(key, g)
end

-- is there land in this cell: the county, and what a map mod adds beyond its border
function PCap.onMap(cx, cy)
    if cx >= 0 and cy >= 0 and cx <= 77 and cy <= 62 then return true end
    local b = D.box
    return b ~= nil and cx >= b[1] and cy >= b[2] and cx <= b[3] and cy <= b[4]
end

-- Land of map mods (PCapMaps, made by tools/raven.py), only in a world that has the map. dirs: the maps of this world.
-- Each world starts again from the county alone, so leaving one world for another works too.
local undo = {}
local function put(t, k, v) table.insert(undo, { t, k, t[k] }); t[k] = v end
function PCap.useMaps(dirs)
    for i = #undo, 1, -1 do local u = undo[i]; u[1][u[2]] = u[3] end
    undo = {}
    local have, found = {}, nil
    for i = 0, dirs:size() - 1 do have[string.lower(dirs:get(i))] = true end
    for name, m in pairs(PCapMaps) do
        if have[string.lower(name)] then
            found = name
            put(D, "version", D.version .. "+" .. m.version)               -- another version: a save finds its land again by position
            put(D, "box", m.box)
            for _, t in ipairs(m.towns) do put(D.towns, #D.towns + 1, t) end
            for id, s in pairs(m.sections) do put(D.sections, id, s) end
            for key, c in pairs(m.cells) do put(D.cells, key, c or nil) end
        end
    end
    grids, older, kept = {}, {}, 0
    PCap.rev = PCap.rev + 1
    if PCap.forgetMap then PCap.forgetMap() end
    return found
end
-- before the saved data of the mod is read, for a new world and for a loaded one
Events.OnInitWorld.Add(function()
    local ok, found = pcall(function() return PCap.useMaps(getLotDirectories()) end)
    if not ok then print("ProjectCapitalism: maps not read: " .. tostring(found))
    elseif found then print("ProjectCapitalism: land of the map " .. found .. " added") end
end)

-- the section at a place in the world; negative numbers are whole cells of woodland
function PCap.sectionAt(x, y)
    if not x or not y then return nil end
    x, y = math.floor(x), math.floor(y)
    local cx, cy = math.floor(x / 256), math.floor(y / 256)
    if not PCap.onMap(cx, cy) then return nil end
    local g = PCap.grid(cx, cy)
    if not g then return -(cx * 100 + cy + 1) end
    return g[math.floor((y - cy * 256) / 4) * 64 + math.floor((x - cx * 256) / 4) + 1]
end
local function wildCell(id) local k = -id - 1; return math.floor(k / 100), k % 100 end

function PCap.info(id)
    if id < 0 then
        local cx, cy = wildCell(id)
        return { kind = "wood", town = nil, tiles = 0, area = 65536, x = cx * 256 + 128, y = cy * 256 + 128, street = "", span = { cx, cy, cx, cy } }
    end
    local s = D.sections[id]
    if not s then return nil end
    return { kind = PCap.KINDS[s[1]], town = D.towns[s[2]], tiles = s[3], area = s[4], x = s[5], y = s[6], street = s[7], span = s[8] }
end

function PCap.neighbours(id)
    if id > 0 then return D.sections[id][9] end
    local cx, cy = wildCell(id)
    local out, seen = {}, {}
    local function add(n) if n and not seen[n] then seen[n] = true; table.insert(out, n) end end
    for _, d in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }) do
        if PCap.grid(cx + d[1], cy + d[2]) then
            for t = 2, 254, 4 do
                add(PCap.sectionAt(cx * 256 + (d[1] == 0 and t or d[1] < 0 and -2 or 258), cy * 256 + (d[2] == 0 and t or d[2] < 0 and -2 or 258)))
            end
        else
            add(PCap.sectionAt((cx + d[1]) * 256 + 128, (cy + d[2]) * 256 + 128))
        end
    end
    return out
end

-- ---------------------------------------------------------------- the company (kept in the save)
function PCap.own(s, id) local i = PCap.info(id); s.owned[tostring(id)] = { i.x, i.y }; PCap.rev = PCap.rev + 1 end
function PCap.state()
    local s = ModData.getOrCreate("ProjectCapitalism")
    if not s.owned then
        s.owned, s.balance, s.earned, s.spent, s.version = {}, 0, 0, 0, D.version
        s.station = { D.station[1], D.station[2], D.station[3] }
        PCap.own(s, PCap.MALL)
    elseif s.version ~= D.version then
        -- the sections were redrawn by an update of the mod: find the land again by position
        local old = s.owned
        s.owned, s.version = {}, D.version
        PCap.own(s, PCap.MALL)
        for _, p in pairs(old) do local id = PCap.sectionAt(p[1], p[2]); if id then PCap.own(s, id) end end
    end
    return s
end
function PCap.isOwned(id) return id ~= nil and PCap.state().owned[tostring(id)] ~= nil end
function PCap.ownedAt(x, y) return PCap.isOwned(PCap.sectionAt(x, y)) end
function PCap.ownedCount() local n = 0; for _ in pairs(PCap.state().owned) do n = n + 1 end return n end

-- ---------------------------------------------------------------- deeds
-- $400 plus $1 for each building tile on every floor, and 25 cents for each one above 5,000:
-- fitted to the prices of the original challenge.
function PCap.price(id)
    local i = PCap.info(id)
    local p
    if i.kind == "road" then p = 100 + 0.05 * i.area
    elseif i.kind == "wood" then p = 150 + 0.01 * i.area
    elseif i.tiles == 0 then p = 200 + 0.02 * i.area
    else p = 400 + math.min(i.tiles, 5000) + 0.25 * math.max(0, i.tiles - 5000) end
    return math.max(10, math.floor(p * PCap.opt("DeedPrices", 100) / 1000 + 0.5) * 10)
end
function PCap.forSale(id)
    if not id or PCap.isOwned(id) then return false end
    for _, n in ipairs(PCap.neighbours(id)) do if PCap.isOwned(n) then return true end end
    return false
end
function PCap.listForSale()
    local out, seen = {}, {}
    for k in pairs(PCap.state().owned) do
        for _, n in ipairs(PCap.neighbours(tonumber(k))) do
            if not seen[n] and not PCap.isOwned(n) then seen[n] = true; table.insert(out, { id = n, price = PCap.price(n) }) end
        end
    end
    table.sort(out, function(a, b) if a.price ~= b.price then return a.price < b.price end return a.id < b.id end)
    return out
end
function PCap.buy(id)
    local s = PCap.state()
    if not PCap.forSale(id) then return false, "IGUI_PC_NotForSale" end
    local p = PCap.price(id)
    if s.balance < p then return false, "IGUI_PC_TooPoor" end
    s.balance, s.spent = s.balance - p, s.spent + p
    PCap.own(s, id)
    return true
end
-- how much of each town is yours: only sections with a building in them count
function PCap.towns()
    local have, all = {}, {}
    for _, t in ipairs(D.towns) do have[t], all[t] = 0, 0 end
    for id, s in ipairs(D.sections) do
        if s[2] > 0 and s[3] > 0 and s[1] <= 3 then
            local t = D.towns[s[2]]
            all[t] = all[t] + 1
            if PCap.isOwned(id) then have[t] = have[t] + 1 end
        end
    end
    return have, all
end
-- short: the companies there instead of the street, for the narrow list of deeds
function PCap.name(id, short)
    local i = PCap.info(id)
    local what = getText("IGUI_PC_Kind_" .. i.kind)
    if i.kind == "mall" then return what end
    if i.street ~= "" then what = what .. ", " .. i.street end
    local all = PCap.companiesAt(id)                                       -- companies whose shares gain with this land
    local here = table.concat(all, ", ")
    if short and #here > 40 then                                           -- as many as fit, then how many more
        local n = 1
        here = all[1]
        while n < #all and #here + #all[n + 1] <= 34 do n = n + 1; here = here .. ", " .. all[n] end
        here = here .. " +" .. (#all - n)
    end
    if here ~= "" then what = short and here or what .. " (" .. here .. ")" end
    return "#" .. (id > 0 and tostring(id) or ("W" .. tostring(-id - 1))) .. " " .. what
end

-- ---------------------------------------------------------------- stock certificates
-- 23 of the 63 companies on them have places on the map. Owning those makes their shares dearer:
-- double with the first place, five times the price with all of them. There is no other rise or fall.
PCap.STOCK_FIRST, PCap.STOCK_ALL = 2, 5
local function company(k) return getText("IGUI_" .. k) end                 -- the game's own texts
local at
function PCap.companiesAt(id)
    if not at then
        at = {}
        for _, c in ipairs(D.stocks) do for _, n in ipairs(c[2]) do at[n] = at[n] or {}; table.insert(at[n], c[1]) end end
    end
    local out = {}
    for _, k in ipairs(at[id] or {}) do table.insert(out, company(k)) end
    return out
end
function PCap.stockFactor(c)
    local have, all = 0, #c[2]
    for _, id in ipairs(c[2]) do if PCap.isOwned(id) then have = have + 1 end end
    if have == 0 then return 1, 0, all end
    if have == all then return PCap.STOCK_ALL, have, all end
    return PCap.STOCK_FIRST + (PCap.STOCK_ALL - PCap.STOCK_FIRST) * (have - 1) / (all - 1), have, all
end
-- the game writes the company only into the item's name: "Stock Certificate (Fossoil)"
function PCap.companyOf(item)
    local name = item:getName()
    for _, c in ipairs(D.stocks) do if string.find(name, "(" .. company(c[1]) .. ")", 1, true) then return c end end
    return nil
end
-- for the trading window: company, share price, places owned and in all, nearest place still to buy
function PCap.stockList()
    local out, base, st = {}, D.prices["Base.StockCertificate"][1], PCap.state().station
    for _, c in ipairs(D.stocks) do
        local f, have, all = PCap.stockFactor(c)
        local best, near
        for _, id in ipairs(c[2]) do
            local i = PCap.info(id)
            local d = (i.x - st[1]) ^ 2 + (i.y - st[2]) ^ 2 + (PCap.isOwned(id) and 1e12 or 0)
            if not best or d < best then best, near = d, id end
        end
        table.insert(out, { name = company(c[1]), price = math.floor(base * f + 0.5), have = have, all = all, id = near })
    end
    table.sort(out, function(a, b) if a.price ~= b.price then return a.price > b.price end return a.name < b.name end)
    table.insert(out, { name = getText("IGUI_PC_OtherStocks"), price = base })
    return out
end

-- ---------------------------------------------------------------- what the helicopter pays
function PCap.valueOf(item)
    local v = D.prices[item:getFullType()]
    if not v then return 0 end
    local p, how = v[1], v[2]
    if item:getFullType() == "Base.SilverCoin" then p = PCap.opt("SilverCoin", 5)
    elseif item:getFullType() == "Base.GoldCoin" then p = PCap.opt("SilverCoin", 5) * 10
    elseif how == "stock" then local c = PCap.companyOf(item); if c then p = p * PCap.stockFactor(c) end
    elseif how == "uses" then p = p * item:getCurrentUses()
    elseif how == "full" then p = p * item:getCurrentUsesFloat()
    elseif how == "drink" then
        local f = item:getFluidContainer()
        if not f or f:isEmpty() or not f:getPrimaryFluid() or f:getPrimaryFluid():getFluidTypeString() ~= v[3] then return 0 end
        p = p * f:getFilledRatio()
    end
    return math.floor(p + 0.5)
end
-- everything the player carries that is worth something: bags too, but nothing worn, held or marked as favourite
function PCap.sellable(container, out)
    out = out or {}
    local items = container:getItems()
    for i = 0, items:size() - 1 do
        local it = items:get(i)
        if not it:isFavorite() and not it:isEquipped() then
            local v = PCap.valueOf(it)
            if v > 0 then table.insert(out, { item = it, value = v, container = container }) end
        end
        if instanceof(it, "InventoryContainer") and not it:isFavorite() then PCap.sellable(it:getInventory(), out) end
    end
    return out
end
-- keepIn: where the papers of a sold wallet go (default: the player's pockets)
function PCap.sell(player, list, keepIn)
    local s, total, n = PCap.state(), 0, 0
    local mine, order = keepIn or player:getInventory(), {}
    for _, bags in ipairs({ false, true }) do                              -- wallets last: what is in them is sold first
        for _, e in ipairs(list) do if instanceof(e.item, "InventoryContainer") == bags then table.insert(order, e) end end
    end
    for _, e in ipairs(order) do
        if e.container:contains(e.item) then
            if instanceof(e.item, "InventoryContainer") then              -- a wallet: keep what is in it
                local inside = e.item:getInventory()
                local keep = {}
                for i = 0, inside:getItems():size() - 1 do table.insert(keep, inside:getItems():get(i)) end
                for _, k in ipairs(keep) do inside:Remove(k); mine:AddItem(k) end
            end
            e.container:Remove(e.item)
            total, n = total + e.value, n + 1
        end
    end
    s.balance, s.earned = s.balance + total, s.earned + total
    return total, n
end

-- ---------------------------------------------------------------- what the helicopter sells
PCap.SUPPLIES = {
    { "Base.Battery", 15 }, { "Base.HandTorch", 40 }, { "Base.WaterBottle", 15 }, { "Base.TinnedBeans", 15 }, { "Base.TinnedSoup", 15 },
    { "Base.CannedChili", 20 }, { "Base.CannedCornedBeef", 25 }, { "Base.CannedFruitCocktail", 20 }, { "Base.CannedPeas", 15 }, { "Base.TinOpener", 20 },
}
-- dearer every day and with every section you own, both compounding
function PCap.supplyFactor()
    local days = getGameTime():getWorldAgeHours() / 24
    return (1 + PCap.opt("SupplyDaily", 2) / 100) ^ days * (1 + PCap.opt("SupplyPerSection", 1) / 100) ^ (PCap.ownedCount() - 1)
end
function PCap.supplyPrice(k) return math.min(99999999, math.floor(PCap.SUPPLIES[k][2] * PCap.supplyFactor() + 0.5)) end
function PCap.buySupply(player, k)
    local s, p = PCap.state(), PCap.supplyPrice(k)
    if s.balance < p then return false, "IGUI_PC_TooPoor" end
    local it = player:getInventory():AddItem(PCap.SUPPLIES[k][1])
    if not it then return false, "IGUI_PC_NotForSale" end
    s.balance, s.spent = s.balance - p, s.spent + p
    return true
end

-- ---------------------------------------------------------------- what may be taken
local FLAG = "PCapMine"
function PCap.mark(thing) thing:getModData()[FLAG] = true end
function PCap.marked(thing) return thing:hasModData() and thing:getModData()[FLAG] == true end
function PCap.squareAllowed(sq) return sq == nil or PCap.ownedAt(sq:getX(), sq:getY()) end
-- a car is yours once you sat in it on your own land; it stays yours wherever you drive it
function PCap.vehicleAllowed(v) return v == nil or v:getModData()[FLAG] == true or PCap.ownedAt(v:getX(), v:getY()) end

-- may this item leave this container? item can be nil to ask about the container itself
function PCap.takeAllowed(player, container, item)
    if not container or container:isInCharacterInventory(player) then return true end
    if item and PCap.marked(item) then return true end
    local outer, world = container, item and item:getWorldItem()
    for _ = 1, 8 do                                                        -- bags inside bags, up to what stands in the world
        local bag = outer:getContainingItem()
        if not bag then break end
        if PCap.marked(bag) then return true end
        world = bag:getWorldItem() or world
        if not bag:getContainer() then break end
        outer = bag:getContainer()
    end
    if outer:isInCharacterInventory(player) then return true end
    local part = outer:getVehiclePart()
    if part then return PCap.vehicleAllowed(part:getVehicle()) end
    if world and world:getSquare() then return PCap.squareAllowed(world:getSquare()) end
    local parent = outer:getParent()
    if parent and instanceof(parent, "IsoDeadBody") and parent:isPlayer() then return true end      -- what an earlier character of yours carried
    if parent and parent:getSquare() then return PCap.squareAllowed(parent:getSquare()) end
    return PCap.squareAllowed(outer:getSourceGrid() or player:getCurrentSquare())
end
