-- Engine test of Project Capitalism: real items, real containers, real player object and the game's real client classes; a pretend clock and screen.
local w = getFileWriter("pcap_test.txt", true, false)
local bad = 0
local PARTS = { ["raven creek"] = "raven", ["station furniture"] = "flight", ["world map"] = "map", ["crate"] = "flight", ["rappel"] = "flight", ["helicopter model"] = "flight", ["helicopter"] = "flight", ["storm"] = "flight", ["challenge"] = "flight", ["trading window"] = "flight", ["right-click menu"] = "flight" }
local ALSO = { ["map"] = true, ["every town can be reached"] = true, ["deeds"] = true, ["world map"] = true }      -- run once more with Raven Creek
local function out(s) w:write(tostring(s) .. "\r\n") end
local function check(name, ok, extra) if not ok then bad = bad + 1 end; out((ok and "PASS " or "FAIL ") .. name .. (extra and ("  " .. tostring(extra)) or "")) end
local function section(name, f)
    if name ~= "setup" and (PARTS[name] or "rules") ~= PART and not (PART == "raven" and ALSO[name]) then return end
    out("--- " .. name); local t = getTimestampMs(); local ok, e = pcall(f); t = getTimestampMs() - t
    if t > 500 then out(string.format("   (%.1f s)", t / 1000)) end
    if not ok then bad = bad + 1; out("FAIL " .. name .. " stopped: " .. tostring(e)) end
end
local D, me, cell, said = PCapData, nil, nil, {}
local clock, minute = 0, 0
local gt = { getWorldAgeHours = function() return clock end, getMinutes = function() return minute end }
getGameTime = function() return gt end
HaloTextHelper = { addGoodText = function(_, t) table.insert(said, "+" .. t) end, addBadText = function(_, t) table.insert(said, "-" .. t) end }
local function last() return said[#said] end
local function fresh() local s = ModData.getOrCreate("ProjectCapitalism"); for _, k in ipairs({ "owned", "balance", "earned", "spent", "version", "station", "heli", "nextCall", "crate", "desk", "oldDesks" }) do s[k] = nil end; return PCap.state() end
local function set(name, v) getSandboxOptions():set("ProjectCapitalism." .. name, v); getSandboxOptions():toLua() end
local function count(t) local n = 0; for _ in pairs(t) do n = n + 1 end return n end

-- the shortcut instanceItem leaves out the step in which the game picks a company; this is that step
local function certificate() local it = instanceItem("Base.StockCertificate"); ItemCodeOnCreate.onCreateStockCertificate(it); return it end

-- the game loads its server folder in single player too (before OnGameStart); this test does not, so it takes the one file it needs
for _, n in ipairs({ "BuildingObjects/ISBuildingObject", "BuildingObjects/ISDestroyCursor", "Traps/BuildingObjects/TrapBO" }) do local ok, e = pcall(reloadLuaFile, "C:/Program Files (x86)/Steam/steamapps/common/ProjectZomboid/media/lua/server/" .. n .. ".lua"); out("   loaded " .. n .. ": " .. tostring(ok) .. " " .. tostring(e)) end
for _, n in ipairs({ "TrapBO", "ISScything", "ISHarvestPlantAction", "ISCheckTrapAction", "ISRemoveTrapAction", "ISPlaceFishingNetAction", "ISCheckFishingNetAction", "Fishing" }) do if not _G[n] then out("FAIL not loaded: " .. n); bad = bad + 1 end end
section("setup", function()
    cell = IsoCell.new(10, 10)
    local desc, c = SurvivorDesc.new(), ImmutableColor.new(0.3, 0.2, 0.1, 1); local v = desc:getHumanVisual()
    v:setHairColor(c); v:setBeardColor(c); v:setNaturalHairColor(c); v:setNaturalBeardColor(c); v:setSkinTextureName("MaleBody01")
    me = IsoPlayer.new(nil, desc, 0, 0, 0)
    getSpecificPlayer = function() return me end; getPlayer = function() return me end
    getSandboxOptions():toLua()
    local n = 0; for k, v in pairs(SandboxVars.ProjectCapitalism or {}) do n = n + 1 end
    check("12 sandbox options", n == 12, n)
    check("single player: the mod is on", PCap.on())
    check("texts are loaded", getText("IGUI_PC_Title") == "Project Capitalism" and getText("IGUI_PC_Tiles", "5") == "5 building tiles", getText("IGUI_PC_Tiles", "5"))
    check("money", PCap.money(1234567) == "$1,234,567" and PCap.money(5) == "$5" and PCap.money(1000) == "$1,000", PCap.money(1234567))
end)

section("raven creek", function()
    local function print_of()                                              -- a fingerprint of all the land
        local a, n, c = 0, 0, 0
        for id, s in ipairs(D.sections) do n = n + 1; a = (a * 31 + id + s[1] * 7 + s[2] * 11 + s[3] + s[4] + s[5] + s[6] + #s[7] + #s[9] * 13) % 1000003; for _, m in ipairs(s[9]) do a = (a * 31 + m) % 1000003 end end
        for k, v in pairs(D.cells) do c = c + 1; a = (a + k * #v[1]) % 1000003 end
        return a .. "/" .. n .. "/" .. c .. "/" .. #D.towns .. "/" .. D.version .. "/" .. tostring(D.box)
    end
    local function wrong(points) local n = 0; for _, p in ipairs(points) do if PCap.sectionAt(p[1], p[2]) ~= p[3] then n = n + 1 end end return n end
    -- the game's own list of the maps, with and without the mod
    local C, active = PCap.Challenge, ActiveMods.getById("currentGame")
    out("   active mods: " .. tostring(active:getMods():toString())); active:setModActive("RavenCreekB42", false)
    local plain, sections = print_of(), #D.sections
    C.chooseMaps(); check("mod off: the challenge has the county only", C.world == "Muldraugh, KY", C.world)
    getWorld():setMap(C.world); triggerEvent("OnInitWorld"); check("mod off: the land is as before", print_of() == plain and wrong(POINTS) == 0, plain)
    check("mod off: nothing for sale south of the county", PCap.sectionAt(5000, 16500) == nil and #D.towns == 12)
    local s = fresh(); s.balance = 1e9; local list = PCap.listForSale(); PCap.buy(list[1].id); PCap.own(s, PCap.sectionAt(10754, 9926)); local kept = {}; for k, p in pairs(s.owned) do kept[k] = p end
    active:setModActive("RavenCreekB42", true); C.chooseMaps(); check("mod on: the challenge has both maps, the city first", C.world == "Raven Creek B42;Muldraugh, KY", C.world)
    for _, world in ipairs({ "DEFAULT", "Raven Creek B42", C.world }) do     -- Sandbox and the other modes use DEFAULT
        PCap.useMaps(ArrayList.new()); getWorld():setMap(world); local dirs = getLotDirectories(); triggerEvent("OnInitWorld")
        check("mod on, world " .. world .. ": the city is there", #D.towns == 13 and D.towns[13] == "Raven Creek" and #D.sections > sections and wrong(RAVEN) == 0, dirs:size() .. " maps; " .. #D.sections - sections .. " more sections, " .. wrong(RAVEN) .. " of " .. #RAVEN .. " places wrong")
    end
    PCap.state(); local n = 0; for k in pairs(kept) do if PCap.isOwned(tonumber(k)) then n = n + 1 end end; check("land bought before is still yours", n == count(kept) and PCap.ownedCount() == n, n)
    local id = PCap.sectionAt(4787, 15453); check("a deed in the city", PCap.info(id).town == "Raven Creek" and PCap.price(id) > 1000 and not PCap.forSale(id), PCap.name(id) .. " " .. PCap.money(PCap.price(id)))
    check("looting there is refused, and allowed once it is yours", not PCap.ownedAt(4787, 15453)); PCap.own(s, id); check("yours", PCap.ownedAt(4787, 15453))
    getWorld():setMap("Muldraugh, KY"); triggerEvent("OnInitWorld"); check("the mod is on but this world was made without the map: the county only", print_of() == plain and wrong(POINTS) == 0)
    local t = getTimestampMs(); getWorld():setMap(C.world); triggerEvent("OnInitWorld"); check("switching it on is quick", getTimestampMs() - t < 1000, (getTimestampMs() - t) .. " ms")
    POINTS = RAVEN                                                         -- the sections below run with the city
end)

section("map", function()
    local wrong = 0
    for _, p in ipairs(POINTS) do if PCap.sectionAt(p[1], p[2]) ~= p[3] then wrong = wrong + 1 end end
    check(#POINTS .. " random places give the surveyed section", wrong == 0, wrong .. " wrong")
    wrong = 0; for id, s in ipairs(D.sections) do if PCap.sectionAt(s[5], s[6]) ~= id then wrong = wrong + 1 end end
    check(#D.sections .. " sections contain their own point", wrong == 0, wrong .. " wrong")
    wrong = 0; for _, p in ipairs(D.spawns) do if PCap.sectionAt(p.posX, p.posY) ~= 1 then wrong = wrong + 1 end end
    check(#D.spawns .. " starting places are in the mall", wrong == 0)
    check("the trading station is on mall land", PCap.sectionAt(D.station[1], D.station[2]) == 1)
    local one, all = 0, 0
    for id = 1, #D.sections do for _, n in ipairs(PCap.neighbours(id)) do all = all + 1; local back = false; for _, m in ipairs(PCap.neighbours(n)) do if m == id then back = true; break end end; if not back then one = one + 1 end end end
    check("neighbours are mutual", one == 0, one .. " one-sided of " .. all)
    check("outside the map", PCap.sectionAt(-5, 10) == nil and PCap.sectionAt(99999, 10) == nil and not PCap.forSale(PCap.sectionAt(-5, 10)))
end)

section("every town can be reached", function()
    for _, way in ipairs({ { "through buildings and roads only", { mall = true, block = true, lot = true, road = true } }, { "through anything", { mall = true, block = true, lot = true, road = true, wood = true } } }) do
        local seen, queue, h = { [1] = true }, { 1 }, 1
        while queue[h] do
            for _, n in ipairs(PCap.neighbours(queue[h])) do if not seen[n] and way[2][PCap.info(n).kind] then seen[n] = true; table.insert(queue, n) end end
            h = h + 1
        end
        local miss, all = {}, 0
        for id, s in ipairs(D.sections) do if s[2] > 0 and s[3] > 0 and s[1] <= 3 then all = all + 1; if not seen[id] then local t = D.towns[s[2]]; miss[t] = (miss[t] or 0) + 1 end end end
        local t, n = "", 0; for k, v in pairs(miss) do t = t .. " " .. k .. " " .. v; n = n + v end
        out(string.format("   %s: %d of %d town sections reached; missing:%s", way[1], all - n, all, t))
        if way[2].wood then check("all reachable when open land may be bought", n == 0)
        elseif PART == "raven" then check("the road leads to Raven Creek", (miss["Raven Creek"] or 0) < 45, (miss["Raven Creek"] or 0) .. " of its sections need open land") end
    end
end)

section("deeds", function()
    local s = fresh()
    check("you start with the mall only", PCap.ownedCount() == 1 and PCap.isOwned(1) and PCap.ownedAt(D.station[1], D.station[2]) and s.balance == 0)
    local list = PCap.listForSale()
    out("   for sale at the start: " .. #list); for _, d in ipairs(list) do out("     " .. PCap.name(d.id) .. "  " .. PCap.money(d.price) .. "  tiles " .. PCap.info(d.id).tiles) end
    check("deeds next to the mall", #list > 3)
    local d = list[#list]
    local ok, why = PCap.buy(d.id); check("no money, no deed", not ok and why == "IGUI_PC_TooPoor" and not PCap.isOwned(d.id))
    s.balance = d.price - 1; check("one dollar short", not PCap.buy(d.id))
    s.balance = d.price + 7; ok = PCap.buy(d.id); check("bought", ok and PCap.isOwned(d.id) and s.balance == 7 and s.spent == d.price)
    check("not twice", not PCap.buy(d.id)); s.balance = 1e9
    local far = #D.sections; ok, why = PCap.buy(far); check("not next to you: not for sale", not ok and why == "IGUI_PC_NotForSale")
    local i = PCap.info(d.id); check("land bought is yours on the map", PCap.ownedAt(i.x, i.y))
    s.version = -1; PCap.state(); check("land is found again after a new map version", PCap.isOwned(d.id) and PCap.isOwned(1) and PCap.ownedCount() == 2)
    local p = PCap.price(5); set("DeedPrices", 200); check("deed price option", math.abs(PCap.price(5) - 2 * p) <= 10, p .. " -> " .. PCap.price(5)); set("DeedPrices", 100)
    local wild = 0; for id = 1, #D.sections do for _, n in ipairs(PCap.neighbours(id)) do if n < 0 then wild = n; break end end; if wild < 0 then break end end
    check("whole cells of woodland", wild < 0 and PCap.price(wild) > 0 and #PCap.neighbours(wild) >= 1, PCap.name(wild) .. " " .. PCap.money(PCap.price(wild)))
    -- buy everything, always the cheapest first: the whole game in one go
    s = fresh(); s.balance = 1e9; local n, t = 0, getTimestampMs()
    local queue, h = { 1 }, 1
    while queue[h] do for _, m in ipairs(PCap.neighbours(queue[h])) do if PCap.buy(m) then n = n + 1; table.insert(queue, m) end end; h = h + 1 end
    local have, all = PCap.towns(); local left = 0; for _, k in ipairs(D.towns) do left = left + all[k] - have[k] end
    out(string.format("   bought %d sections for %s in %.1f s; town sections left %d", n, PCap.money(s.spent), (getTimestampMs() - t) / 1000, left))
    t = getTimestampMs(); PCap.listForSale(); out("   list of deeds with everything owned: " .. (getTimestampMs() - t) .. " ms")
end)

section("selling", function()
    fresh(); local inv = me:getInventory(); inv:clear()
    for name, v in pairs(D.prices) do if v[2] ~= "stock" then
        local it = instanceItem(name)
        if not it then check(name, false, "no such item") else
            local f = v[2] == "drink" and it:getFluidContainer(); if f then f:adjustAmount(f:getCapacity()) end      -- open bottles start partly drunk
            local want = v[1]; if v[2] == "uses" then want = want * it:getCurrentUses() end
            local got = PCap.valueOf(it); if got ~= want then check(name, false, "worth " .. got .. ", price " .. want .. " " .. v[2] .. " " .. v[3]) end
        end
    end end
    out("   checked " .. count(D.prices) .. " prices")
    check("a pack of cigarettes", PCap.valueOf(instanceItem("Base.CigarettePack")) == 40, PCap.valueOf(instanceItem("Base.CigarettePack")))
    check("junk and jewellery", PCap.valueOf(instanceItem("Base.Necklace_Gold")) == 0 and PCap.valueOf(instanceItem("Base.Plank")) == 0)
    check("ten silver coins are a gold one", PCap.valueOf(instanceItem("Base.GoldCoin")) == 10 * PCap.valueOf(instanceItem("Base.SilverCoin")))
    set("SilverCoin", 8); check("silver coin option", PCap.valueOf(instanceItem("Base.SilverCoin")) == 8 and PCap.valueOf(instanceItem("Base.GoldCoin")) == 80); set("SilverCoin", 5)
    local tp = instanceItem("Base.ToiletPaper"); tp:setCurrentUsesFloat(0.5); check("half a roll", PCap.valueOf(tp) == 5, PCap.valueOf(tp))
    local b = instanceItem("Base.Whiskey"); local fc = b:getFluidContainer(); fc:adjustAmount(fc:getCapacity() / 2); check("half a bottle", PCap.valueOf(b) == 25, PCap.valueOf(b))
    fc:Empty(); check("an empty bottle", PCap.valueOf(b) == 0); fc:addFluid(FluidType.Water, 0.5); check("a bottle of water", PCap.valueOf(b) == 0)
    -- a bag with goods, a full wallet, a favourite
    local bag = instanceItem("Base.Bag_Schoolbag"); inv:AddItem(bag); bag:getInventory():AddItem("Base.Spiffo"); bag:getInventory():AddItem("Base.Money")
    local wallet = instanceItem("Base.Wallet"); inv:AddItem(wallet); wallet:getInventory():clear(); wallet:getInventory():AddItem("Base.CreditCard"); wallet:getInventory():AddItem("Base.IDcard")
    local fav = instanceItem("Base.Doll"); fav:setFavorite(true); inv:AddItem(fav); inv:AddItem("Base.Plank")
    local list = PCap.sellable(inv); check("what can be sold", #list == 4, #list)
    local total, n = PCap.sell(me, list); check("sold for 300 + 5 + 15 + 200", total == 520 and n == 4 and PCap.state().balance == 520, total)
    check("the bag, the favourite, the plank and the wallet's papers stay", inv:contains(bag) and inv:contains(fav) and inv:containsType("Plank") and inv:containsType("IDcard") and not inv:contains(wallet) and not inv:containsType("CreditCard") and bag:getInventory():isEmpty())
    check("not sold twice", PCap.sell(me, list) == 0)
    inv:clear()
end)

section("stocks", function()
    local s = fresh(); local base = D.prices["Base.StockCertificate"][1]; local seen, known, ids = {}, {}, 0
    for _ = 1, 3000 do local it = certificate(); seen[it:getName()] = it end
    local n, k, wrong = 0, 0, ""; for name, it in pairs(seen) do n = n + 1; local c = PCap.companyOf(it); if c then k = k + 1; known[c[1]] = it end end
    check("the game's certificates name 63 companies, 23 of them with places here", n == 63 and k == 23 and count(known) == 23 and #D.stocks == 23, n .. ", " .. k)
    for _, c in ipairs(D.stocks) do for _, id in ipairs(c[2]) do ids = ids + 1; local i = PCap.info(id); if not i or i.tiles == 0 then wrong = wrong .. " " .. c[1] .. id end end end; check("all their places can be bought and have a building", wrong == "", ids .. " places" .. wrong)
    local other; for _, it in pairs(seen) do if not PCap.companyOf(it) then other = it end end; check("a company without places: the plain price", PCap.valueOf(other) == base, other:getName() .. " " .. PCap.valueOf(other))
    local function by(key) for _, c in ipairs(D.stocks) do if c[1] == key then return c end end end
    check("the mall has a GigaMart, a Spiffo's, a Pharmahug and a Palm Travel: double from the start", PCap.valueOf(known.GigaMart) == base * 2 and PCap.valueOf(known.SpiffoCorp) == base * 2 and PCap.valueOf(known.Pharmahug) == base * 2 and PCap.valueOf(known.PalmTravel) == base * 2 and PCap.valueOf(known.Fossoil) == base)
    local c, last, rising = by("Fossoil"), base, true; for _, id in ipairs(c[2]) do PCap.own(s, id); local v = PCap.valueOf(known.Fossoil); if v <= last then rising = false end; last = v end; check("dearer with every place, five times with all", rising and last == base * 5, last)
    PCap.own(s, by("HavishamHotels")[2][1]); check("a company with one place: five times at once", PCap.valueOf(known.HavishamHotels) == base * 5); check("others don't move", PCap.valueOf(other) == base and PCap.valueOf(known.AmericanTire) == base); check("AmeriGlobe is where the user found it", PCap.sectionAt(12306, 3534) == by("AmeriGlobeInc")[2][1] and #by("AmeriGlobeInc")[2] == 1)
    check("lots say whose they are", string.find(PCap.name(c[2][1]), "Fossoil", 1, true) ~= nil and string.find(PCap.name(c[2][1], true), "Fossoil", 1, true) ~= nil and PCap.name(1) == "Grand Ohio Mall", PCap.name(c[2][1]))
    local long = 0; for id = 1, #D.sections do local t = PCap.name(id, true); if #PCap.companiesAt(id) > 0 and id > 1 then long = math.max(long, #t) end end; check("and fit the list of deeds", long <= 48, long .. " characters")
    fresh(); local l = PCap.stockList(); check("the list: 23 companies and the rest", #l == 24 and l[4].price == base * 2 and l[5].price == base and l[24].price == base and l[24].id == nil); for _, e in ipairs(l) do out(string.format("     %-24s %s of %s  %s  next: %s", e.name, tostring(e.have), tostring(e.all), PCap.money(e.price), e.id and PCap.name(e.id) or "-")) end
    local inv = me:getInventory(); inv:clear(); inv:AddItem(known.GigaMart); inv:AddItem(other); check("sold", PCap.sell(me, PCap.sellable(inv)) == base * 3 and inv:isEmpty()); inv:clear(); fresh()
end)

section("supplies", function()
    local s = fresh(); clock = 0; check("first-day prices", PCap.supplyPrice(1) == 15 and PCap.supplyFactor() == 1)
    clock = 24 * 35; check("double after 35 days", math.abs(PCap.supplyFactor() - 2) < 0.02, PCap.supplyFactor()); clock = 0
    for i = 2, 71 do PCap.own(s, i) end; check("double with 70 sections", math.abs(PCap.supplyFactor() - 2) < 0.03, PCap.supplyFactor())
    clock = 24 * 365; for i = 2, 800 do PCap.own(s, i) end; out("   a battery after a year with 800 sections: " .. PCap.money(PCap.supplyPrice(1))); clock = 0; s = fresh()
    for k, v in ipairs(PCap.SUPPLIES) do s.balance = 1000; local ok = PCap.buySupply(me, k); if not ok or s.balance ~= 1000 - v[2] or not me:getInventory():containsTypeRecurse(string.sub(v[1], 6)) then check("buy " .. v[1], false, s.balance) end end
    s.balance = 14; check("too poor for a battery", not PCap.buySupply(me, 1) and s.balance == 14); me:getInventory():clear()
    PCap.giveKit(me); local t = me:getInventory():getFirstType("HandTorch"); check("flashlight, charged, and a battery", t ~= nil and t:getCurrentUsesFloat() > 0.99 and me:getInventory():getCountType("Battery") == 1); me:getInventory():clear()
    local regions = { { name = "x", points = {} } }; triggerEvent("OnSpawnRegionsLoaded", regions); local pad = regions[1].points.unemployed; check("the roof is the first starting place, then inside the mall", regions[1].pcap and #pad == 1 and pad[1].posZ == 5 and #regions[2].points.unemployed == #D.spawns and #regions == 3, regions[1].name)
end)

local weather = {}                                                             -- pretend weather
getClimateManager = function() return { getWeatherPeriod = function() return { isRunning = function() return not weather.over end, isThunderStorm = function() return weather.thunder == true end, isTropicalStorm = function() return weather.tropical == true end, isBlizzard = function() return weather.blizzard == true end } end } end
local home, away = { D.station[1], D.station[2], D.station[3] }, { D.station[1], D.station[2] - 1200 }
local function at(x, y, z) me:setX(x); me:setY(y); me:setZ(z or home[3]) end
function CHECK(name, a) return PCap.CHECKS[name](a) end
section("what may be taken", function()
    fresh(); PCap.installRules(); check("away is not ours", not PCap.ownedAt(away[1], away[2]) and PCap.ownedAt(home[1], home[2]))
    local sqH, sqA = IsoGridSquare.new(cell, nil, home[1], home[2], 0), IsoGridSquare.new(cell, nil, away[1], away[2], 0)
    local function crate(sq) return ItemContainer.new("crate", sq, nil) end
    local cH, cA, inv = crate(sqH), crate(sqA), me:getInventory(); inv:clear()
    local a, b, c = cH:AddItem("Base.Money"), cA:AddItem("Base.Money"), inv:AddItem("Base.Money")
    check("from a crate at home", PCap.takeAllowed(me, cH, a)); check("not from a crate away", not PCap.takeAllowed(me, cA, b)); check("own pockets, away", PCap.takeAllowed(me, inv, c))
    local obj = IsoObject.new(cell); obj:setSquare(sqA); check("not from furniture away", not PCap.takeAllowed(me, ItemContainer.new("shelves", sqH, obj), a))
    local bag = cA:AddItem("Base.Bag_Schoolbag"); local x = bag:getInventory():AddItem("Base.Money"); check("not from a bag in a crate away", not PCap.takeAllowed(me, bag:getInventory(), x))
    PCap.mark(bag); check("from your own bag left there", PCap.takeAllowed(me, bag:getInventory(), x))
    local own = inv:AddItem("Base.Bag_Schoolbag"); x = own:getInventory():AddItem("Base.Money"); check("from the bag you carry", PCap.takeAllowed(me, own:getInventory(), x))
    local ground = instanceItem("Base.Money"); local wo = IsoWorldInventoryObject.new(cell); wo:setSquare(sqA); ground:setWorldItem(wo)
    local floor = ItemContainer.new("floor", nil, nil); at(home[1], home[2]); check("not from the ground away", not PCap.takeAllowed(me, floor, ground)); PCap.mark(ground); check("your own thing on the ground away", PCap.takeAllowed(me, floor, ground))
    -- through the game's own actions, wrapped
    local function try(class, fields, sees) said = {}; fields.character = me; local was = PCap.refuse; local no = false; PCap.refuse = function() no = true; return false end
        local ok, r = pcall(class.isValid, setmetatable(fields, { __index = class }), sees); PCap.refuse = was; return no end
    -- the game's own fishing manager, asked to cast: is the line refused, and does it go out otherwise?
    local function cast() local no, went, was = false, false, PCap.refuse; PCap.refuse = function() no = true; return false end
        local idle = { stop = function() end }; local m = setmetatable({ player = me, state = idle, states = { Cast = { start = function() went = true end } } }, { __index = Fishing.FishingManager })
        m:changeState("Cast"); PCap.refuse = was; assert(went ~= no and (m.state == idle) == no); return no end
    local function T(t) t.getSquare = t.getSquare or function() return t.sq end; return t end
    for _, k in ipairs({ { "home", sqH, false }, { "away", sqA, true } }) do
        local q, no = k[2], k[3]; local car = { getModData = function() return {} end, getX = function() return q:getX() end, getY = function() return q:getY() end }
        local item = T({ sq = q, getItem = function() return instanceItem("Base.Money") end })
        local r = {
            ISInventoryTransferAction = try(ISInventoryTransferAction, { item = no and b or a, srcContainer = no and cA or cH, destContainer = inv }),
            ISGrabItemAction = try(ISGrabItemAction, { item = item }), ISGrabCorpseAction = try(ISGrabCorpseAction, { corpseBody = T({ sq = q, isPlayer = function() return false end }) }),
            pickup = try(ISMoveablesAction, { mode = "pickup", square = q }), scrap = try(ISMoveablesAction, { mode = "scrap", square = q }), ISTakeFuel = try(ISTakeFuel, { square = q }),
            ISTakeGasolineFromVehicle = try(ISTakeGasolineFromVehicle, { vehicle = car }), ISTakeEngineParts = try(ISTakeEngineParts, { vehicle = car }), ISUninstallVehiclePart = try(ISUninstallVehiclePart, { vehicle = car }),
            ISEnterVehicle = try(ISEnterVehicle, { vehicle = car }), ISTakeGenerator = try(ISTakeGenerator, { generator = T({ sq = q }) }), ISPickupAnimal = try(ISPickupAnimal, { animal = T({ sq = q }) }),
            ISForageAction = try(ISForageAction, { forageIcon = { square = q } }), ISPickUpGroundCoverItem = try(ISPickUpGroundCoverItem, { square = q }), ISPickAxeGroundCoverItem = try(ISPickAxeGroundCoverItem, { item = T({ sq = q }) }), ISChopTreeAction = try(ISChopTreeAction, { tree = T({ sq = q }) }) }
        at(q:getX(), q:getY()); local spot = { x = q:getX(), y = q:getY(), z = 0 }
        r.ISHarvestPlantAction = try(ISHarvestPlantAction, { plant = spot }); r.ISScything = try(ISScything, { sq = q, radius = 1 }); r.ISCheckTrapAction = try(ISCheckTrapAction, { trap = spot })
        r.ISRemoveTrapAction = try(ISRemoveTrapAction, { trap = { x = spot.x, y = spot.y, z = 0, player = "unknown" } }); r.TrapBO = try(TrapBO, {}, q)
        r.ISPlaceFishingNetAction = try(ISPlaceFishingNetAction, {}); r.ISCheckFishingNetAction = try(ISCheckFishingNetAction, {}); r.rod = cast()
        local wrong = ""; for n, v in pairs(r) do if v ~= no then wrong = wrong .. " " .. n end end
        check("24 ways of taking, " .. k[1] .. ": " .. (no and "all refused" or "none refused"), wrong == "" and count(r) == 24, wrong)
    end
    check("placing furniture away is fine", not try(ISMoveablesAction, { mode = "place", square = sqA })); check("putting something into a crate away is fine", not try(ISInventoryTransferAction, { item = c, srcContainer = inv, destContainer = cA }))
    local far = { x = away[1], y = away[2], z = 0 }; at(away[1], away[2])
    set("BlockGathering", false); check("gathering option", not try(ISChopTreeAction, { tree = T({ sq = sqA }) }) and not try(ISHarvestPlantAction, { plant = far }) and not try(ISCheckTrapAction, { trap = far }) and not try(TrapBO, {}, sqA) and not try(ISCheckFishingNetAction, {}) and not cast()); set("BlockGathering", true)
    far.player = me:getUsername(); check("your own trap away: taken back, not emptied", not try(ISRemoveTrapAction, { trap = far }) and try(ISCheckTrapAction, { trap = far }))
    check("reeling in is never refused", pcall(function() local ok = false; setmetatable({ player = me, state = { stop = function() end }, states = { Wait = { start = function() ok = true end } } }, { __index = Fishing.FishingManager }):changeState("Wait"); assert(ok) end)); at(home[1], home[2])
    set("Enabled", false); check("mod off: nothing refused", not try(ISTakeFuel, { square = sqA })); set("Enabled", true)
    -- marks
    at(home[1], home[2]); PCap.onPlayerUpdate(me); inv:clear(); c = inv:AddItem("Base.Money"); said = {}; at(away[1], away[2]); PCap.onPlayerUpdate(me)
    check("leaving: a message, and what you carry is marked", last() == "-Leaving company land" and PCap.marked(c), last()); at(home[1], home[2]); PCap.onPlayerUpdate(me); check("coming home", last() == "+Company land", last())
    said = {}; PCap.refuse(me); PCap.refuse(me); check("refusals don't flood the screen", #said <= 1, #said)
    local car = { md = {}, getModData = function(s) return s.md end, getX = function() return home[1] end, getY = function() return home[2] end }
    PCap.onEnterVehicle({ getVehicle = function() return car end }); car.getY = function() return away[2] end; check("a car taken at home stays yours away", PCap.vehicleAllowed(car)); car.md = {}; check("another car does not", not PCap.vehicleAllowed(car))
end)

section("warning", function()
    local s = fresh(); s.warnX, s.warnY = nil, nil; at(home[1], home[2]); PCap.syncWarning(); check("nothing at home", PCap.warning == nil and PCap.awayText(home[1], home[2]) == nil)
    at(away[1], away[2]); PCap.syncWarning(); local p = PCap.warning; check("a panel off your land", p ~= nil and p.line == "Not your land: take nothing", p and (p.place .. " | " .. p.line .. " | " .. tostring(p.deed)))
    local n = 0; p.drawTextCentre = function(_, t, x, y) assert(type(t) == "string" and x == x and y == y); n = n + 1 end; p:render(); check("three lines, inside the panel", n == 3 and p.width >= 220 and p.x >= 0 and p.x + p.width <= getCore():getScreenWidth(), p.width .. "x" .. p.height .. " at " .. p.x .. "," .. p.y)
    local d = PCap.listForSale()[1]; local i = PCap.info(d.id); local spot = PCapData.sections[d.id]; at(spot[5], spot[6]); PCap.syncWarning(); check("next door: the price, for sale", p.deed == "Deed: " .. PCap.money(d.price) .. " (for sale)", p.deed)
    PCap.own(s, d.id); local real, t = getTimestampMs, getTimestampMs() + 600; getTimestampMs = function() return t end; PCap.syncWarning(); getTimestampMs = real; check("bought while standing there: gone", PCap.warning == nil)
    at(away[1], away[2]); PCap.syncWarning(); p = PCap.warning; p:setX(300); p:setY(200); p:onMouseUp(5, 5); local mid = p.x + p.width / 2; at(home[1], home[2]); PCap.syncWarning(); check("gone at home", PCap.warning == nil)
    at(away[1], away[2]); PCap.syncWarning(); p = PCap.warning; check("comes back where you dragged it", p and math.abs(p.x + p.width / 2 - mid) <= 1 and p.y == 200, p and (p.x .. "," .. p.y))
    set("ShowWarning", false); PCap.syncWarning(); check("can be turned off", PCap.warning == nil); set("ShowWarning", true); set("Enabled", false); PCap.syncWarning(); check("mod off: none", PCap.warning == nil); set("Enabled", true)
    at(-50, -50); check("off the map", pcall(PCap.syncWarning)); at(away[1], away[2]); PCap.syncWarning(); t = getTimestampMs(); for _ = 1, 20000 do PCap.syncWarning() end; t = (getTimestampMs() - t) / 20000; check("costs next to nothing", t < 0.05, string.format("%.4f ms a tick", t)); at(home[1], home[2]); PCap.syncWarning(); s.warnX, s.warnY = nil, nil
end)

local realLand = PCap.canLand
section("helicopter", function()
    PCap.canLand = function() return true end; check("times in words", PCap.clock(0.75) == "45 min" and PCap.clock(1) == "1 h" and PCap.clock(21.25) == "21 h 15 min" and PCap.clock(0.001) == "1 min", PCap.clock(21.25))
    local s = fresh(); clock = 100; at(home[1] + 3, home[2]); check("near the station", PCap.nearStation(me)); at(home[1] + 13, home[2]); check("too far", not PCap.nearStation(me)); at(home[1], home[2])
    check("called", PCap.callHelicopter() and not PCap.landed()); check("not twice", not PCap.callHelicopter())
    clock = 100.7; check("still coming", PCap.stepHelicopter() == nil); clock = 100.76; check("lands after 45 minutes", PCap.stepHelicopter() == "landed" and PCap.landed())
    clock = 102.7; check("still there", PCap.stepHelicopter() == nil and PCap.landed()); clock = 102.76; check("leaves after 2 hours", PCap.stepHelicopter() == "left" and not PCap.landed())
    local can, why, arg = PCap.canCall(); check("next call must wait", not can and why == "IGUI_PC_TooSoon", getText(why, arg)); clock = 124.1; check("a day later", PCap.canCall() == true)
    -- the same through the game's clock event
    local log = {}; local function note(n) return function(...) table.insert(log, n); return { n } end end
    local real = { getWorldMarkers, addSound, getCell }
    getWorldMarkers = function() return { addGridSquareMarker = note("ring"), removeGridSquareMarker = note("ring gone") } end; addSound = note("noise")
    local wall; getCell = function() return { getGridSquare = function(_, x, y, z) return { getX = function() return x end, getY = function() return y end, getZ = function() return z end, getFloor = function() return true end, isOutside = function() return true end, isFree = function() return wall ~= x end, HasTree = function() return false end, isVehicleIntersecting = function() return CAR == x end, getObjects = function() return ArrayList.new() end } end } end; local move = PCap.Desk.move; PCap.Desk.move = function() end
    PCap.canLand = realLand; said = {}; PCap.callHelicopter(); for m = 1, 180 do clock = clock + 1 / 60; minute = m % 60; PCap.everyMinute() end
    local t = table.concat(log, ","); check("noise and ring, and all gone at the end", string.find(t, "^noise,ring") ~= nil and string.find(t, "ring gone$") ~= nil, t); check("messages", last() == "-The helicopter has left" and #said == 3, table.concat(said, " | "))
    local sq = getCell():getGridSquare(home[1] + 10, home[2], 0); check("the station can move", PCap.setStation(sq) and s.station[1] == home[1] + 10 and s.station[3] == 0); at(home[1] + 10, home[2], 0); check("and is found there", PCap.nearStation(me)); at(home[1] + 10, home[2], 5); check("but not from five floors up", not PCap.nearStation(me))
    wall = home[1] + 12; check("not beside a wall", not PCap.canLand(sq)); wall = nil; CAR = home[1] + 12; check("not beside a car", not PCap.canLand(sq)); CAR = nil; check("not on other land", not PCap.canLand(getCell():getGridSquare(away[1], away[2], 0)))
    getWorldMarkers, addSound, getCell = real[1], real[2], real[3]; PCap.Desk.move = move
    local ok = pcall(function() return getWorldMarkers().addGridSquareMarker end); check("the game has the marker functions", ok and getWorldMarkers().addGridSquareMarker ~= nil and getWorldMarkers().removeGridSquareMarker ~= nil)
end)

section("storm", function()
    PCap.canLand = function() return true end
    local s = fresh(); clock = 1000; at(home[1], home[2]); check("plain weather or rain: no storm", not PCap.storm() and PCap.canCall())
    for _, k in ipairs({ "thunder", "tropical", "blizzard" }) do weather = { [k] = true }; local can, why = PCap.canCall(); check(k .. ": no call", not can and why == "IGUI_PC_Storm" and not PCap.callHelicopter() and s.heli == nil) end
    weather = { thunder = true, over = true }; check("flag left over from a storm that ended", not PCap.storm()); weather = {}
    PCap.callHelicopter(); clock = 1000.5; weather = { thunder = true }; check("storm during the flight, not due yet", PCap.stepHelicopter() == nil); clock = 1000.8; check("due: it waits, and says so once", PCap.stepHelicopter() == "delayed" and PCap.stepHelicopter() == nil and not PCap.landed())
    clock = 1005; weather = {}; check("arrives when the storm is over", PCap.stepHelicopter() == "landed" and PCap.landed()); clock = 1006.9; check("and stays its full two hours", PCap.stepHelicopter() == nil and PCap.landed())
    weather = { blizzard = true }; check("storm during the visit: business stops at once", not PCap.landed()); check("and it leaves", PCap.stepHelicopter() == "storm" and s.heli == nil); weather = {}; check("may be called right after", PCap.canCall() == true)
    s.heli = { phase = "landed", arrive = 1006, leave = 1009 }; local win = PCapWindow.open(me); s.balance = 1000; win:update(); check("window open in fair weather", PCapWindow.instance == win); weather = { thunder = true }; win:update(); check("the storm closes the window, nothing can be bought", PCapWindow.instance == nil and s.balance == 1000)
    said = {}; PCap.everyMinute(); check("message", last() == "-Storm: the helicopter leaves. Call it again when it has passed.", last()); weather = {}; PCap.canLand = realLand
end)

-- a pretend world of real squares around the station
local squares, realCell = {}, getCell
local function world()
    squares = {}
    for x = -3, 3 do for y = -3, 3 do local q = IsoGridSquare.new(cell, nil, home[1] + x, home[2] + y, home[3]); q:addFloor("floors_exterior_street_01_17"); squares[(home[1] + x) .. "," .. (home[2] + y) .. "," .. home[3]] = q end end
    getCell = function() return { getGridSquare = function(_, x, y, z) return squares[x .. "," .. y .. "," .. z] end } end
end
local H = PCap.Heli
H.remove = function(sq, o) sq:getObjects():remove(o) end                    -- the game's own removal needs a loaded piece of map
section("challenge", function()
    ChallengeList = {}; triggerEvent("OnChallengeQuery"); local c, n = nil, 0; for _, v in ipairs(ChallengeList) do if v.id == "ProjectCapitalism" then c, n = v, n + 1 end end
    check("listed once in the Challenge menu, beside the game's own", c ~= nil and n == 1 and #ChallengeList >= 7, #ChallengeList .. " challenges"); check("the text fits its box", #c.description <= 160 and not string.find(c.description, "<LINE>", 1, true), #c.description .. " characters"); check("with a name and a text", c.name == "Project Capitalism" and string.find(c.description, "Grand Ohio Mall", 1, true) ~= nil, c.name)
    check("everything the game asks of a challenge", c.gameMode ~= nil and c.world == "Muldraugh, KY" and c.image ~= nil and c.OnInitWorld ~= nil and c.AddPlayer ~= nil and c.RemovePlayer ~= nil and c.Render ~= nil)
    check("starts on the helipad, where the rappel begins", PCap.onHelipad({ getX = function() return c.x end, getY = function() return c.y end, getZ = function() return c.z end }))
    -- what a new world starts from: is it Apocalypse?
    local o = getSandboxOptions(); o:resetToDefault(); local file = o:newCopy(); check("the game's Apocalypse file can be read", file:loadGameFile("Apocalypse") ~= false)
    local differ, seen = "", 0; for i = 0, o:getNumOptions() - 1 do local x, y = o:getOptionByIndex(i):asConfigOption(), file:getOptionByIndex(i):asConfigOption(); seen = seen + 1; if x:getValueAsString() ~= y:getValueAsString() then differ = differ .. " " .. x:getName() .. ":" .. x:getValueAsString() .. "/" .. y:getValueAsString() end end
    check("a new world starts from the Apocalypse settings", differ == "" and seen > 200, seen .. " options; default/Apocalypse:" .. differ)
    o:toLua(); c.OnInitWorld(); o:resetToDefault(); o:updateFromLua(); o:toLua()                -- as the game does for a new world
    local S, bad = SandboxVars, ""; local function want(name, got, v) if got ~= v then bad = bad .. " " .. name .. "=" .. tostring(got) end end
    local loot = 0; for k, v in pairs(S) do if string.match(k, "LootNew$") or k == "SkillBookLoot" or k == "RecipeResourceLoot" then loot = loot + 1; if math.abs(v - 0.6) > 0.001 then bad = bad .. " " .. k .. "=" .. v end end end
    check("every kind of loot is rare", bad == "" and loot >= 18, loot .. " kinds" .. bad); bad = ""
    want("Zombies", S.Zombies, 1); want("Water", S.WaterShutModifier, -1); want("Power", S.ElecShutModifier, -1); want("LootRespawn", S.HoursForLootRespawn, 0); want("Known", S.Map.MapAllKnown, true); want("MiniMap", S.Map.AllowMiniMap, true)
    local z = S.ZombieConfig; want("RespawnHours", z.RespawnHours, 180); want("PeakDay", z.PopulationPeakDay, 7); if math.abs(z.PopulationMultiplier - 2.5) > 0.001 or math.abs(z.RespawnMultiplier - 0.2) > 0.001 then bad = bad .. " population " .. z.PopulationMultiplier .. " " .. z.RespawnMultiplier end
    check("the game accepts our settings", bad == "", bad); check("the rest is Apocalypse", S.StartMonth == 7 and S.StartDay == 9 and S.DayLength == 4 and S.ZombieLore.Speed == 4 and S.ZombieLore.Mortality == 5)
    check("no free helicopters to find", S.XHangar ~= nil and S.XHangar.WorldSpawns == false)
    -- the lines shown while the world loads
    local usual = { getText("UI_Intro1"), getText("UI_Intro2"), getText("UI_Intro3") }; local function lines() return getText("UI_Intro1") .. " / " .. getText("UI_Intro2") .. " / " .. getText("UI_Intro3") end; local before = lines()
    local real, screen = MainScreen.instance, { selectedItem = { data = { challenge = c, mode = c.name } }, setVisible = function() error("stop here") end }; pcall(NewGameScreen.clickPlay, screen)
    check("our own intro for the challenge", lines() == "THESE ARE THE END-TIMES: EVERYTHING MUST GO / THERE WAS NO HOPE OF A REFUND / THIS IS HOW YOU DIED TRYING TO GET RICH", lines()); pcall(NewGameScreen.clickPlay, screen)
    screen.selectedItem.data = { mode = "Apocalypse" }; pcall(NewGameScreen.clickPlay, screen); check("the game's own for any other new game", lines() == before and usual[3] == "THIS IS HOW YOU DIED", lines())
    check("the mod's own options keep their defaults", S.ProjectCapitalism.Enabled == true and S.ProjectCapitalism.DeedPrices == 100 and S.ProjectCapitalism.SilverCoin == 5 and PCap.on()); 
    o:resetToDefault(); o:toLua()
end)

section("crate", function()
    world(); H.square = function() local st = PCap.state().station; return squares[st[1] .. "," .. st[2] .. "," .. st[3]] end
    local s = fresh(); clock = 400; s.heli = { phase = "landed", arrive = 399, leave = 402 }; H.actor = nil; at(home[1] + 2, home[2]); said = {}
    local function run(sec) for _ = 1, sec * 20 do H.step(0.05) end end
    local function mode() return H.actor and H.actor.mode or "gone" end
    H.step(0.05); check("it flies in", mode() == "arrive"); run(H.FLY_S + 0.2); check("then lowers the crate", mode() == "down" and H.crate() == nil)
    at(home[1], home[2]); run(H.CRATE_S * 0.5); check("a warning to whoever stands under it, once", mode() == "down" and H.crate() == nil and last() == "-Step aside for the crate!" and #said == 1, last())
    local body = me:getBodyDamage(); body:RestoreToFullHealth(); local head = body:getBodyPart(BodyPartType.Head)
    at(home[1] + 2, home[2]); run(H.CRATE_S); check("stepped aside in time: unhurt", mode() == "wait" and H.crate() ~= nil and H.shove == nil and not head:scratched() and #said == 1)
    H.takeCrate(); H.start("down"); at(home[1] + 0.5, home[2] + 0.5); run(H.CRATE_S + 0.2); local health = body:getOverallBodyHealth()
    check("scraped in one or two other places", body:getBodyPart(BodyPartType.Torso_Upper):scratched() or body:getBodyPart(BodyPartType.Torso_Lower):scratched()); check("stayed under it: hit, with a cut on the head", mode() == "wait" and H.crate() ~= nil and H.shove ~= nil and head:scratched() and not head:IsInfected() and head:getHealth() < 90 and last() == "-I told you to step aside!", last()); check("knocked over by the game's own fall", me:isBumpFall() and me:getBumpFallType() == "pushedFront" and me:isBumped())
    local n = 0; while H.shove and n < 100 do H.shoved(0.05); n = n + 1 end; local dx, dy = math.floor(me:getX()) - home[1], math.floor(me:getY()) - home[2]
    check("onto the next square", n < 10 and math.max(math.abs(dx), math.abs(dy)) == 1 and me:getZ() == home[3], dx .. "," .. dy .. " in " .. n .. " steps"); body:calculateOverallHealth(); check("hurt, not killed", body:getOverallBodyHealth() > 50 and body:getOverallBodyHealth() < 100, body:getOverallBodyHealth())
    for _ = 1, 40 do H.injure(me); body:calculateOverallHealth() end; check("not even after forty hits", body:getOverallBodyHealth() > 20, body:getOverallBodyHealth())
    body:RestoreToFullHealth(); me:setBumpFall(false); me:setBumpType(""); at(home[1] + 2, home[2]); local o = H.crate(); check("the crate is on the ground", mode() == "wait" and o ~= nil and s.crate == true)
    local c = o:getContainer(); check("it holds 100 and is empty", c:getCapacity() == 100 and c:getItems():size() == 0 and c:isExplored(), c:getCapacity()); check("only one", H.putCrate() == o)
    check("you may take things out of it", PCap.takeAllowed(me, c, nil)); check("but not carry the crate away", not CHECK("ISMoveablesAction", { mode = "pickup", square = H.square(), object = o }) and CHECK("ISMoveablesAction", { mode = "pickup", square = H.square(), object = IsoObject.new(cell) }))
    local inv = me:getInventory(); inv:clear(); inv:AddItem("Base.Spiffo"); inv:AddItem("Base.Money"); inv:AddItem("Base.Plank"); local fav = inv:AddItem("Base.Doll"); fav:setFavorite(true)
    local n, full = H.load(me); check("load: what sells goes in, the rest stays", n == 2 and full == 0 and c:getItems():size() == 2 and inv:containsType("Plank") and inv:contains(fav), n .. " in, " .. full .. " left")
    c:AddItem("Base.Plank"); local wallet = instanceItem("Base.Wallet"); wallet:getInventory():clear(); wallet:getInventory():AddItem("Base.IDcard"); c:AddItem(wallet)
    local dropped = {}; local add = H.drop; H.drop = function(q, it) table.insert(dropped, it:getType()) end
    local total, sold, left = H.sendUp(me); table.sort(dropped); check("sold: toy, money and wallet", total == 320 or total == 305 + PCap.valueOf(instanceItem("Base.Wallet")), total); check("plank and papers stay on the ground", left == 2 and table.concat(dropped, ",") == "IDcard,Plank", table.concat(dropped, ","))
    check("paid, and the crate is gone", s.balance == total and H.crate() == nil and s.crate == nil and mode() == "up", s.balance)
    run(H.CRATE_S + H.TURN_S + H.CRATE_S + 0.5); check("it comes down again, empty", mode() == "wait" and H.crate() ~= nil and H.crate():getContainer():getItems():size() == 0)
    -- more than fits
    inv:clear(); for _ = 1, 300 do inv:AddItem("Base.Spiffo"):setName("Toy") end; n, full = H.load(me); c = H.crate():getContainer(); check("a full crate takes no more", n > 0 and full > 0 and n + full == 300 and c:getCapacityWeight() <= 100.01, n .. " in, " .. full .. " left, weight " .. c:getCapacityWeight()); inv:clear()
    -- the visit ends with goods in the crate
    local before = s.balance; s.heli = nil; H.step(0.05); check("end of the visit: the load is sold, not lost", s.balance == before + n * 300 and H.crate() == nil and mode() == "up", s.balance - before); run(H.CRATE_S + H.FLY_S + 0.5); check("and it flies away", mode() == "gone")
    -- it left while the player was elsewhere, or the game was saved with the crate on the ground
    H.putCrate():getContainer():AddItem("Base.Money"); before = s.balance; H.lastLoad(); check("a crate left behind is settled", s.balance == before + 5 and H.crate() == nil)
    s.heli = { phase = "landed", arrive = 399, leave = 402, seen = true }; H.actor = nil; H.putCrate(); H.step(0.05); check("after loading a save: it waits above the crate", mode() == "wait"); H.takeCrate(); H.actor = nil; H.step(0.05); check("or brings it", mode() == "down")
    for _, m in ipairs({ "arrive", "down", "wait", "up", "turn", "rope", "leave" }) do for t = 0, 9, 0.5 do local x, y, z, dir, rope = H.where({ mode = m, t = t }); assert(x == x and y == y and z >= home[3] + 3 and (rope == nil or rope >= 0 and rope < 4), m) end end; check("always a sensible place in the air", true)
    local x1, y1 = H.where({ mode = "arrive", t = 0 }); local x2, y2 = H.where({ mode = "arrive", t = H.FLY_S }); check("comes from far, ends above the station", math.abs(x1 - x2) + math.abs(y1 - y2) > 60 and math.abs(x2 - home[1] - 0.5) < 0.01)
    H.drop = add; H.actor = nil
end)

section("rappel", function()
    fresh(); at(home[1], home[2]); me:getModData().PCapRappel = nil; me:getInventory():clear(); said = {}
    local realWorld = getWorld; getWorld = function() return { getMetaGrid = function() return { getBuildingAt = function(_, x, y) return x == D.door[1] and { getKeyId = function() return 4711 end } or nil end } end } end
    triggerEvent("OnNewGame", me); getWorld = realWorld
    local key = me:getInventory():getFirstType("Key1"); check("the mall's key", key ~= nil and key:getKeyId() == 4711, key and key:getName()); check("starting on the helipad: the rappel is due", me:getModData().PCapRappel == true)
    H.actor = nil; H.beginRappel(me); local i = H.intro; check("hangs on the rope", i ~= nil and math.abs(me:getZ() - home[3] - H.ROPE_START) < 0.01 and me:isBlockMovement(), me:getZ()); check("not marked as climbing: the world could not be drawn", not me:isClimbing())
    H.step(0.05); check("the helicopter is above", H.actor.mode == "rope"); local z, falls, t = me:getZ(), false, 0
    local fell, frames, G = false, 0, 5.001041       -- the game's gravity; its longest frame is 5/60 s
    me:setLastFallSpeed(G * 0.5); check("the game does see a fall after half a second", me:isFalling()); H.hold(i); check("and hanging on the rope ends it", not me:isFalling() and me:getLastFallSpeed() == 0)
    while H.intro and t < 30 do me:setLastFallSpeed(me:getLastFallSpeed() + G * 5 / 60); frames = frames + 1; if me:isFalling() or me:isbFalling() or me:isClimbing() then fell = true end; H.rappel(0.05); t = t + 0.05; if me:getZ() > z + 0.001 or z - me:getZ() > 0.1 or me:getFallTime() > 0 then falls = true end; z = me:getZ() end
    check("no fall on the way down, even with the longest frames", not fell and frames > 50 and me:getLastFallSpeed() == 0 and me:getBodyDamage():getOverallBodyHealth() == 100, frames .. " frames")
    check("slides down evenly and lands", not falls and math.abs(me:getZ() - home[3]) < 0.001 and t > 3 and t < 8, string.format("%.1f s", t)); check("free to walk, nothing broken", not me:isClimbing() and not me:isBlockMovement() and me:getModData().PCapRappel == nil and me:getHealth() == 1 and last() == "+The mall is ours. Now sell it!", last())
    H.step(0.05); check("the helicopter leaves", H.actor.mode == "leave"); for _ = 1, 200 do H.step(0.05) end; check("and is gone", H.actor == nil)
    check("the pose is one the game knows", string.find(ANIM, "Bob_ClimbRope", 1, true) ~= nil)
    -- starting inside instead
    me:getModData().PCapRappel = nil; me:setZ(0); getWorld = function() return { getMetaGrid = function() return { getBuildingAt = function() return nil end } end } end; triggerEvent("OnNewGame", me); getWorld = realWorld; check("starting inside: no rappel, and no key needed", me:getModData().PCapRappel == nil); me:getInventory():clear(); getCell = realCell
end)

section("helicopter model", function()
    local sm = getScriptManager(); out("   Bell 206 mod in this test: " .. tostring(H.hasModel())); check("the required Bell 206 mod comes along by itself", H.hasModel() and getActivatedMods():contains("HangarBell206") and getActivatedMods():contains("XHangarCore"))
    if H.hasModel() then
        local lacking, n = "", 0; for _, name in ipairs(HangarJetRanger.MAP_MODELS) do n = n + 1; for k = 0, 5 do local full = k == 0 and name or name .. "_N" .. k; if not sm:getModelScript("Base." .. full) then lacking = lacking .. " " .. full end end end
        check("all its parts are there, by day and by night", n >= 15 and lacking == "", n .. " parts; lacking:" .. lacking); check("and the scene's vehicle", sm:getVehicle("Base.HangarBell206Show") ~= nil)
        check("and its sound", GameSounds == nil or GameSounds.isKnownSound == nil or GameSounds.isKnownSound("XHangarRotorFullOut"))
    end
    -- the layer's drawing, on a pretend screen
    local X, Y, R, G, C = isoToScreenX, isoToScreenY, getRenderer, getTexture, getClimateManager; local polys, pics = 0, 0
    isoToScreenX = function(_, x, y) return (x - y) * 64 end; isoToScreenY = function(_, x, y, z) return (x + y) * 32 - z * 192 end
    getRenderer = function() return { renderPoly = function(_, ...) for _, v in ipairs({ ... }) do assert(v == v) end; assert(#{ ... } == 12); polys = polys + 1 end } end; getClimateManager = function() return { getDayLightStrength = function() return 0.5 end } end
    getTexture = function() return { getWidthOrig = function() return 128 end, getHeightOrig = function() return 256 end, getWidth = function() return 100 end, getHeight = function() return 120 end, getOffsetX = function() return 14 end, getOffsetY = function() return 130 end } end
    local l = setmetatable({ drawTextureScaled = function(_, _, x, y, w, h) assert(x == x and y == y and w > 0 and h > 0); pics = pics + 1 end }, { __index = H.Layer })
    for _, m in ipairs({ "arrive", "down", "wait", "up", "turn", "rope", "leave" }) do H.actor = { mode = m, t = 1 }; local ok, e = pcall(l.draw, l); if not ok then check("draws " .. m, false, e) end end
    check("all seven moments are drawn", polys > 84 and pics == 9, polys .. " shapes, " .. pics .. " pictures"); local turned
    H.actor = { mode = "wait", t = 1 }; l.scene = { night = nil, models = {}, isVisible = function() return true end, setX = function() end, setY = function() end, setWidth = function(_, w) l.size = w end, setHeight = function() end, javaObject = { fromLua3 = function(_, n, a, b, c) turned = n .. " " .. a .. " " .. b .. " " .. c end } }
    local R2 = getRenderer; local wide; getRenderer = function() return { renderPoly = function(_, x1, y1, x2, y2, x3, y3, x4, y4) if y4 - y2 == 0 and x4 < x2 and y3 > y1 and x3 == x1 then wide = math.max(wide or 0, x2 - x4) end end } end
    local sizes = {}; for i = 1, 4 do wide = nil; H.actor = { mode = "down", t = H.CRATE_S * i / 4 - 0.01 }; l:draw(); sizes[i] = wide or 0 end; getRenderer = R2; H.actor = { mode = "wait", t = 1 }
    check("the crate's shadow grows as it comes down", sizes[1] > 20 and sizes[1] < sizes[2] and sizes[2] < sizes[3] and sizes[3] < sizes[4] and sizes[4] < 150, string.format("%d, %d, %d, %d px wide", sizes[1], sizes[2], sizes[3], sizes[4]))
    local ok, e = pcall(l.draw, l); check("the 3D scene is placed and turned", ok and turned ~= nil and l.size > 200, tostring(e) .. " " .. tostring(turned) .. ", " .. tostring(l.size) .. " px")
    H.actor = nil; isoToScreenX, isoToScreenY, getRenderer, getTexture, getClimateManager = X, Y, R, G, C
end)

section("trading window", function()
    local s = fresh(); clock = 200; s.heli = { phase = "landed", arrive = 199, leave = 201 }; world(); H.actor = { mode = "wait", t = 0 }; at(home[1] + 2, home[2]); local inv = me:getInventory(); inv:clear(); inv:AddItem("Base.Spiffo"); inv:AddItem("Base.Money"); inv:AddItem("Base.Money")
    local win = PCapWindow.open(me); check("opens with five tabs", win ~= nil and #win.tabs.viewList == 5); check("no crate, no goods", #win.sellList.items == 0); win:onLoadAll(); check("and it says so", win.messageOk == false, win.message); H.putCrate(); win:onLoadAll(); check("loaded: goods grouped by kind", #win.sellList.items == 2 and win.message == "Loaded: 3", win.message); check("deeds, supplies and towns listed", #win.deedList.items == #PCap.listForSale() and #win.shopList.items == #PCap.SUPPLIES and #win.townList.items == #D.towns)
    win:onSendUp(); check("sent up and sold", s.balance == 310 and #win.sellList.items == 0 and win.message == "Sold for $310", win.message); H.putCrate():getContainer():AddItem("Base.Money"); win:update(); check("something put in by hand shows up", #win.sellList.items == 1); H.takeCrate()
    win.shopList.selected = 1; win:onBuySupply(); check("buy a battery", s.balance == 310 - PCap.supplyPrice(1) and inv:containsType("Battery"), win.message)
    win.deedList.selected = #win.deedList.items; win:onBuyDeed(); check("too dear", win.messageOk == false, win.message); s.balance = 50000; win.deedList.selected = #win.deedList.items; local id = win.deedList.items[#win.deedList.items].item.id; win:onBuyDeed(); check("deed bought", PCap.isOwned(id), win.message)
    local lines = 0; for _, l in ipairs({ win.sellList, win.deedList, win.shopList, win.stockList, win.townList }) do l.drawRect, l.drawRectBorder, l.drawText, l.drawTextRight = function() end, function() end, function(_, t) assert(type(t) == "string"); lines = lines + 1 end, function(_, t) assert(type(t) == "string") end; for _, i in ipairs(l.items) do l:doDrawItem(0, i, false) end end; check("rows can be drawn", lines > 20, lines)
    local before = ISWorldMap.ShowWorldMap; local shown; ISWorldMap.ShowWorldMap = function(n, x, y, z) shown = x end; win.deedList.selected = 1; win:onShowDeed({ title = "the button" }); check("show on the map", shown ~= nil and PCap.highlight == win.deedList.items[1].item.id)
    win.stockList.selected = 1; win:onShowStock(); check("and the nearest place of a company", PCap.highlight == win.stockList.items[1].item.id and not PCap.isOwned(PCap.highlight), PCap.name(PCap.highlight)); PCap.highlight = nil; win.stockList.selected = 24; win:onShowStock(); check("none for the other companies", PCap.highlight == nil); ISWorldMap.ShowWorldMap = before
    local certs, names = {}, 0; H.putCrate(); for _ = 1, 400 do local it = certificate(); if not certs[it:getName()] and names < 5 then certs[it:getName()] = true; names = names + 1; H.crate():getContainer():AddItem(it) end end; win:refresh(); check("certificates: one row per company", #win.sellList.items == 5 and string.find(win.sellList.items[1].item.name, "(", 1, true) ~= nil, win.sellList.items[1].item.name); H.takeCrate()
    win:update(); check("stays open at the station", PCapWindow.instance == win); at(away[1], away[2]); win:update(); check("closes when you walk off", PCapWindow.instance == nil); at(home[1] + 2, home[2])
    -- one town finished
    local real = PCap.towns; local n = 0; PCap.towns = function() n = n + 1; local h, a = {}, {}; for _, t in ipairs(D.towns) do h[t], a[t] = 0, 5 end; h.Louisville = n > 2 and 5 or 4; return h, a end
    s.heli = { phase = "landed", arrive = 199, leave = 201 }; win = PCapWindow.open(me); n = 1; for k, i in ipairs(win.deedList.items) do if PCap.info(i.item.id).town == "Louisville" then win.deedList.selected = k end end; s.balance = 50000; win:onBuyDeed(); check("a whole town is announced", win.message == "All of Louisville is yours!", win.message); win:close(); PCap.towns = real; H.actor = nil
end)

section("right-click menu", function()
    fresh(); world(); clock = 300; at(home[1], home[2])
    local function menu() local top = { subs = {} }; local got = {}; local realNew = ISContextMenu.getNew; ISContextMenu.getNew = function() return { addOption = function(_, t, _, fn) local o = { name = t, fn = fn }; table.insert(got, o); return o end } end
        local tip = ISWorldObjectContextMenu.addToolTip; ISWorldObjectContextMenu.addToolTip = function() return {} end
        PCap.menu(0, { addOption = function(_, t) return { name = t } end, addSubMenu = function() end }, { { getSquare = function() return getCell():getGridSquare(home[1], home[2], 0) end } }, false); ISContextMenu.getNew = realNew; ISWorldObjectContextMenu.addToolTip = tip; return got end
    local m = menu(); local t = ""; for _, o in ipairs(m) do t = t .. " | " .. o.name .. (o.notAvailable and " (no)" or "") end; out("  " .. t); check("call is offered", m[1].name == "Call the helicopter" and not m[1].notAvailable); check("it says when it would arrive", m[1].toolTip.description == "It would arrive in 45 min.", m[1].toolTip.description)
    -- every refusal is said out loud, and nothing is called
    local function no(name, text) said = {}; m = menu(); m[1].fn(); check("refused, and says why: " .. name, not m[1].notAvailable and last() == "-" .. text and m[1].toolTip.description == text and PCap.state().heli == nil and PCap.state().nextCall == nil, last()) end
    weather = { thunder = true }; no("storm", "The helicopter isn't coming: it doesn't fly in a storm."); weather = {}
    local q = squares[(home[1] + 3) .. "," .. home[2] .. "," .. home[3]]; local function block(on) if on then q:getProperties():set(IsoFlagType.solidtrans) else q:getProperties():unset(IsoFlagType.solidtrans) end; q:setCachedIsFree(false) end
    block(true); no("landing zone", "Not coming: landing zone too small (needs 7 by 7 free tiles)"); block(false)
    at(away[1], away[2]); no("too far away", "Go to the trading station first."); at(home[1], home[2])
    said = {}; m = menu(); m[1].fn(); check("and works", PCap.state().heli ~= nil and last() == "+Helicopter called: it arrives in 45 min", last())
    -- blocked while it was on its way
    local s = PCap.state(); clock = 300.8; block(true); PCap.everyMinute(); check("blocked meanwhile: it turns back, and may be called again at once", s.heli == nil and s.nextCall == nil and string.find(last(), "turned back", 1, true) ~= nil, last()); block(false); clock = 300; PCap.callHelicopter()
    m = menu(); m[1].fn(); check("on its way", last() == "-The helicopter is already on its way: it arrives in 45 min." and m[1].toolTip.description == "The helicopter is already on its way: it arrives in 45 min.", m[1].toolTip and m[1].toolTip.description); PCap.state().heli.phase = "landed"; m = menu(); check("trade is offered, the crate not yet", m[1].name == "Trade with the helicopter" and not m[1].notAvailable and m[2].notAvailable and m[3].notAvailable, m[2].name); H.putCrate(); m = menu(); check("then loading and selling", m[2].name == "Load what I carry" and not m[2].notAvailable and not m[3].notAvailable); me:getInventory():clear(); me:getInventory():AddItem("Base.Money"); m[2].fn(); m[3].fn(); check("and both work", PCap.state().balance == 5 and last() == "+Sold for $5", last())
end)

section("memory", function()
    local function used() collectgarbage("collect"); collectgarbage("collect"); return collectgarbage("count") / 1024 end
    local a, n, sum = used(), 0, 0; for key in pairs(D.cells) do local g = PCap.grid(math.floor(key / 100), key % 100); n = n + 1; sum = sum + #g end
    local b = used(); check("looking at the whole county keeps little in memory", b - a < 25 and n > 1200 and sum == n * 4096, string.format("%d cells, %.1f MB", n, b - a))
    local x, y = home[1], home[2]; local id = PCap.sectionAt(x, y); for c = 0, 40 do PCap.sectionAt(c * 256 + 10000, 7000) end; check("and a cell read again is the same", PCap.sectionAt(x, y) == id and id == PCap.MALL)
end)

section("station furniture", function()
    for name, props in pairs(TILES) do local sp = getSprite(name); sp:setName(name); for k, v in pairs(props) do if k == "solidtrans" then sp:getProperties():set(IsoFlagType.solidtrans) else sp:getProperties():set(k, v) end end end
    -- the game's own checks say yes to everything here, so that a refusal can only be ours
    assert(not PCap.rulesOn); local yes = function() return true end; for _, n in ipairs({ "canPickUpMoveableInternal", "canRotateMoveableInternal", "canScrapObjectInternal" }) do assert(ISMoveableSpriteProps[n]); ISMoveableSpriteProps[n] = yes end; assert(ISDestroyCursor.canDestroy); ISDestroyCursor.canDestroy = yes; ISMoveablesAction.isValid = yes; ISDestroyStuffAction.isValid = yes
    world(); PCap.installRules(); local s, K = fresh(), PCap.Desk; at(home[1], home[2]); said = {}
    local function sq(dx, dy) return squares[(home[1] + dx) .. "," .. (home[2] + dy) .. "," .. home[3]] end
    local function total() local n = 0; for _, q in pairs(squares) do n = n + #K.pieces(q) end return n end
    check("the landing spot is free before", PCap.canLand(sq(0, 0))); K.sync(); local list = K.pieces(sq(-3, -3)); check("a table and a radio in the far corner", #list == 2 and total() == 2 and list[1]:getSprite():getName() == K.TABLE and list[2]:getSprite():getName() == K.RADIO and list[2]:getRenderYOffset() == K.LOWER)
    local a, b = TILES[K.TABLE], TILES[K.RADIO]; check("the heights of both tiles fit", tonumber(a.Surface) - tonumber(b.Surface) == K.LOWER and a.IsTable and b.IsTableTop and a.Facing == b.Facing, a.Surface .. " / " .. b.Surface)
    check("nothing to loot, no working radio, nothing for zombies to break", list[1]:getContainer() == nil and list[2]:getContainer() == nil and not instanceof(list[2], "IsoRadio") and not instanceof(list[1], "IsoThumpable")); K.sync(); check("only once", total() == 2)
    check("the crate's square and the eight around it stay free", (function() for x = -1, 1 do for y = -1, 1 do if not sq(x, y):isFree(false) then return false end end end return true end)()); check("you cannot walk through the table", not sq(-3, -3):isFree(false))
    -- hands off
    local why; local was = PCap.refuse; PCap.refuse = function(_, key) why = key; return false end; local q = sq(-3, -3)
    for _, o in ipairs(list) do
        for _, mode in ipairs({ "pickup", "scrap", "rotate", "repair" }) do why = nil; local ok = ISMoveablesAction.isValid(setmetatable({ character = me, mode = mode, square = q, object = o }, { __index = ISMoveablesAction })); check(mode .. " refused: " .. o:getSprite():getName(), not ok and why == "IGUI_PC_Fixed", why) end
        why = nil; check("sledgehammer refused", not ISDestroyStuffAction.isValid(setmetatable({ character = me, item = o }, { __index = ISDestroyStuffAction })) and why == "IGUI_PC_Fixed")
        local props = ISMoveableSpriteProps.fromObject(o); check("the tools show it in red", not props:canPickUpMoveableInternal(me, q, o, false) and not props:canRotateMoveableInternal(q, o) and not props:canScrapObjectInternal({}, o) and not ISDestroyCursor.canDestroy({ player = 0 }, o))
    end
    local other = IsoObject.new(cell, sq(2, 2), K.TABLE); sq(2, 2):AddTileObject(other); local props = ISMoveableSpriteProps.fromObject(other)
    check("a table of your own can still be picked up, turned, taken apart and smashed", props:canPickUpMoveableInternal(me, sq(2, 2), other, false) and props:canRotateMoveableInternal(sq(2, 2), other) and props:canScrapObjectInternal({}, other) and ISDestroyCursor.canDestroy({ player = 0 }, other) and ISDestroyStuffAction.isValid(setmetatable({ character = me, item = other }, { __index = ISDestroyStuffAction })) and ISMoveablesAction.isValid(setmetatable({ character = me, mode = "rotate", square = sq(2, 2), object = other }, { __index = ISMoveablesAction }))); H.remove(sq(2, 2), other); sq(2, 2):RecalcAllWithNeighbours(true); PCap.refuse = was
    -- destroyed after all, by fire or by another mod
    H.remove(q, list[1]); K.sync(); check("comes back whole when something destroyed it", #K.pieces(q) == 2 and total() == 2)
    -- moving the station
    check("its own furniture does not stand in the way of a move", PCap.canLand(sq(0, 0))); check("moved on the same spot", PCap.setStation(sq(0, 0)) and total() == 2 and #s.oldDesks == 0)
    local all = squares; local keepX = home[1]; for x = 7, 13 do for y = -3, 3 do local n = IsoGridSquare.new(cell, nil, home[1] + x, home[2] + y, home[3]); n:addFloor("floors_exterior_street_01_17"); squares[(home[1] + x) .. "," .. (home[2] + y) .. "," .. home[3]] = n end end
    check("moved ten tiles away: the furniture goes along", PCap.setStation(sq(10, 0)) and #K.pieces(sq(7, -3)) == 2 and #K.pieces(q) == 0 and total() == 2)
    local away = sq(7, -3); local key = (home[1] + 7) .. "," .. (home[2] - 3) .. "," .. home[3]; squares[key] = nil; check("moved back while the old place is out of range", PCap.setStation(sq(0, 0)) and #K.pieces(q) == 2 and #K.pieces(away) == 2 and #s.oldDesks == 1); squares[key] = away; K.sync(); check("the old one goes as soon as you come near", #K.pieces(away) == 0 and #s.oldDesks == 0 and total() == 2)
    -- other starts
    K.clear(q); s.desk = nil; local tree = IsoObject.new(cell, q, "furniture_tables_high_01_5"); q:AddTileObject(tree); q:RecalcAllWithNeighbours(true); K.sync(); check("corner taken: the next one", #K.pieces(sq(3, -3)) == 2); K.clear(sq(3, -3)); H.remove(q, tree); q:RecalcAllWithNeighbours(true)
    s.desk = nil; at(home[1] - 3, home[2] - 3); K.sync(); check("never on top of you", #K.pieces(q) == 0 and total() == 2); at(home[1], home[2]); for _, x in pairs(squares) do K.clear(x) end; s.desk = nil
    squares = {}; K.sync(); check("station out of range: nothing happens", s.desk == nil); set("Enabled", false); world(); K.sync(); check("mod off: none", total() == 0); set("Enabled", true)
    H.frames, H.framesMs, H.slowest = 100, 2000, 45; local line; local pr, gc = print, getCell; print = function(x) line = x end; getCell = function() return { getZombieList = function() return ArrayList.new() end } end; PCap.logSpeed("test"); print, getCell = pr, gc; check("the log line", string.find(line, "test: 50 frames a second, slowest 45 ms, 0 zombies near, %d+ MB") ~= nil and H.frames == 0, line)
    fresh(); getCell = realCell
end)
section("world map", function()
    local s = fresh(); s.balance = 3000; PCap.own(s, 2)
    local polys, texts = 0, {}
    local ui = { width = 1600, height = 900, mapAPI = { worldToUIX = function(_, x, y) return (x - 13600) * 0.8 + 800 end, worldToUIY = function(_, x, y) return (y - 1400) * 0.8 + 450 end, uiToWorldX = function() return home[1] end, uiToWorldY = function() return home[2] end },
        isMouseOver = function() return true end, getMouseX = function() return 800 end, getMouseY = function() return 450 end, drawPolygon = function(_, _, ...) for _, v in ipairs({ ... }) do assert(v == v) end; assert(#{ ... } == 12); polys = polys + 1 end, drawRect = function() end, drawTextCentre = function(_, t) table.insert(texts, t) end }
    PCap.drawMap(ui); check("draws", polys > 5 and #texts == 4, polys .. " shapes; " .. table.concat(texts, " | "))
    local area = 0; for _, r in ipairs(PCap.shape(1)) do area = area + (r[3] - r[1]) * (r[4] - r[2]) end; check("the mall's shape has the mall's area", area == PCap.info(1).area, area .. " / " .. PCap.info(1).area)
    -- late game: every building and road but no open land; every second section, scattered, which buying neighbours cannot give (shown, not judged); then everything.
    -- 16 ms is 60 frames a second; 25 ms (40 a second) is accepted for the two views from far away
    local mx, my, z = 13000, 1900, 1
    ui.mapAPI = { worldToUIX = function(_, x) return (x - mx) * z + 800 end, worldToUIY = function(_, x, y) return (y - my) * z + 450 end, uiToWorldX = function(_, x) return (x - 800) / z + mx end, uiToWorldY = function(_, x, y) return (y - 450) / z + my end }
    for _, half in ipairs({ "warm-up", "nearest 300", "all but open land", "scattered", "all" }) do
        s = fresh(); s.balance = 3000; for id = 1, half == "nearest 300" and 300 or #D.sections do if half == "scattered" and id % 2 == 0 or half == "all but open land" and PCap.info(id).kind == "wood" then else PCap.own(s, id) end end
        for _, v in ipairs({ { "close", 0.8, 13000, 1900 }, { "Louisville", 0.38, 13000, 1900 }, { "a third of the county", 0.2, 10000, 8000 }, { "whole county", 0.08, 10000, 8000 }, { "Raven Creek", 0.2, 5000, 16000 } }) do
            z, mx, my = v[2], v[3], v[4]
            local n, worst, late, t = 0, 0, true, 0
            while late and n < 2000 do t = getTimestampMs(); if n == 0 then PCap.drawMap(ui) else late = PCap.drawLand(ui, ui.mapAPI) end; worst = math.max(worst, getTimestampMs() - t); n = n + 1 end
            local best = 1e9; for _ = 1, 3 do polys = 0; t = getTimestampMs(); for _ = 1, 10 do PCap.drawMap(ui) end; best = math.min(best, (getTimestampMs() - t) / 10) end; t = best      -- best of three: other programs share the processor
            local say = (half == "scattered" or half == "warm-up") and function(n, _, x) out("   info " .. n .. "  " .. x) end or check; say("fast enough: " .. half .. " owned, " .. v[1], t < ((v[1] == "whole county" or v[1] == "a third of the county" or v[1] == "Raven Creek") and 25 or 16), string.format("ready after %d frames, slowest %d ms; then %.1f ms a frame, %d shapes", n, worst, t, polys / 10))
        end
    end
    -- the drawing covers exactly the land owned
    s = fresh(); for id = 1, 400, 3 do PCap.own(s, id) end; if PART == "raven" then for id = 4300, #D.sections, 3 do PCap.own(s, id) end end; local want, got = 0, 0; for k in pairs(s.owned) do want = want + PCap.info(tonumber(k)).area end
    z, mx, my, ui.width, ui.height = 1, 800, 450, 24000, 24000
    ui.drawPolygon = function(_, _, x1, y1, _, _, x3, y3, _, _, r, g) if r == 0.15 and g == 0.75 then got = got + (x3 - x1) * (y3 - y1) end end
    PCap.drawMap(ui); while PCap.drawLand(ui, ui.mapAPI, 1000) do end; got = 0; PCap.drawLand(ui, ui.mapAPI); check("green covers the land owned, no more, no less", math.abs(got - want) < 1, got .. " / " .. want); fresh()
    check("the game's map takes polygons", ISUIElement.drawPolygon ~= nil or UIElement.drawPolygon ~= nil)
end)
out("==== failures: " .. bad)
w:close()
