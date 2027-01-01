-- Project Capitalism: the trading station, the helicopter's visits and the trading window.
require "ProjectCapitalism_Core"
require "ProjectCapitalism_Helicopter"
require "ProjectCapitalism_Station"
require "ISUI/ISCollapsableWindow"
require "ISUI/ISTabPanel"
require "ISUI/ISScrollingListBox"
require "ISUI/ISButton"
require "ISUI/ISLabel"

local REACH = 12                    -- how close to the landing spot you must be to call and to trade
local function hours() return getGameTime():getWorldAgeHours() end
-- 0.75 -> "45 min", 21.25 -> "21 h 15 min"; the same in both languages. Rounded up: never "0 min" while there is still time
local function clock(h)
    local m = math.max(0, math.ceil(h * 60 - 0.001))
    if m < 60 then return m .. " min" end
    return math.floor(m / 60) .. " h" .. (m % 60 > 0 and (" " .. m % 60 .. " min") or "")
end
PCap.clock = clock
function PCap.money(n)
    local s, out = tostring(math.floor(n)), ""
    while #s > 3 do out = "," .. string.sub(s, -3) .. out; s = string.sub(s, 1, -4) end
    return "$" .. s .. out
end

-- ---------------------------------------------------------------- the station
function PCap.nearStation(player)
    local st = PCap.state().station
    return st ~= nil and math.floor(player:getZ()) == (st[3] or 0) and (player:getX() - st[1]) ^ 2 + (player:getY() - st[2]) ^ 2 <= REACH * REACH
end
-- a landing spot: your land, on the ground or on a roof, open sky, 7x7 tiles without walls, trees, furniture or cars
function PCap.canLand(sq)
    if not sq then return false end
    for dx = -3, 3 do
        for dy = -3, 3 do
            local s = getCell():getGridSquare(sq:getX() + dx, sq:getY() + dy, sq:getZ())
            if not s or not s:getFloor() or not PCap.ownedAt(s:getX(), s:getY()) or not s:isOutside() or not (s:isFree(false) or PCap.Desk.on(s)) or s:HasTree() or s:isVehicleIntersecting() then return false end
        end
    end
    return true
end
function PCap.setStation(sq)
    local s = PCap.state()
    if s.heli or not PCap.canLand(sq) then return false end
    s.station = { sq:getX(), sq:getY(), sq:getZ() }
    PCap.Desk.move()
    return true
end

-- ---------------------------------------------------------------- the helicopter: coming, landed, gone
-- thunderstorm, tropical storm or blizzard, only while it rages: plain rain doesn't keep the helicopter away
function PCap.storm()
    local w = getClimateManager():getWeatherPeriod()
    return w ~= nil and w:isRunning() and (w:isThunderStorm() or w:isTropicalStorm() or w:isBlizzard())
end
function PCap.canCall()
    local s = PCap.state()
    if PCap.storm() then return false, "IGUI_PC_Storm" end
    if s.heli then
        if s.heli.phase == "landed" then return false, "IGUI_PC_Landed" end
        if s.heli.delayed then return false, "IGUI_PC_StormDelay" end
        return false, "IGUI_PC_OnItsWay", clock(s.heli.arrive - hours())
    end
    if s.nextCall and hours() < s.nextCall then return false, "IGUI_PC_TooSoon", clock(s.nextCall - hours()) end
    if not PCap.canLand(PCap.Heli.square()) then return false, "IGUI_PC_NoRoom" end
    return true
end
-- returns: on its way, and what to tell the player either way
function PCap.callHelicopter()
    local can, why, arg = PCap.canCall()
    if not can then return false, why, arg end
    local s, now = PCap.state(), hours()
    local arrive = now + PCap.opt("FlightMinutes", 45) / 60
    s.heli = { phase = "coming", arrive = arrive, leave = arrive + PCap.opt("StayMinutes", 120) / 60 }
    s.nextCall = now + PCap.opt("HoursBetweenVisits", 24)
    return true, "IGUI_PC_Called", clock(arrive - now)
end
-- here and open for business: a storm ends that at once, before the helicopter is gone
function PCap.landed() local h = PCap.state().heli; return h ~= nil and h.phase == "landed" and not PCap.storm() end

local shown = {}                    -- the green ring on the ground: never saved, made again after loading
local function clearShown()
    if shown.ring then getWorldMarkers():removeGridSquareMarker(shown.ring) end
    shown = {}
end
local function tell(key, good, arg)
    local p = getPlayer()
    if not p then return end
    if good then HaloTextHelper.addGoodText(p, getText(key, arg)) else HaloTextHelper.addBadText(p, getText(key, arg)) end
end
local function noise(st)
    local r = PCap.opt("HelicopterNoise", 100)
    if r > 0 and getPlayer() then addSound(getPlayer(), st[1], st[2], st[3] or 0, r, r) end
end
local function show(s)
    if not s.heli or s.heli.phase ~= "landed" then return end
    local sq = PCap.Heli.square()
    if not sq then clearShown()                                            -- walked out of range
    elseif not shown.ring then shown.ring = getWorldMarkers():addGridSquareMarker(sq, 0.2, 0.9, 0.3, true, 4) end
end
-- One line in the game's log every hour, and every ten minutes during a visit: tells whether slowness comes with the
-- helicopter, with zombies, or with the game's memory running full.
function PCap.logSpeed(what)
    local H, used = PCap.Heli, collectgarbage("count")
    print(string.format("ProjectCapitalism: %s: %.0f frames a second, slowest %d ms, %d zombies near, %.0f MB of memory in use", what, H.frames * 1000 / math.max(1, H.framesMs), H.slowest, getCell():getZombieList():size(), used / 1024))
    H.frames, H.framesMs, H.slowest = 0, 0, 0
end
-- the logic alone, so it can be tested: returns what happened
function PCap.stepHelicopter()
    local s = PCap.state()
    if not s.heli then return nil end
    local storm = PCap.storm()
    if s.heli.phase == "coming" and hours() >= s.heli.arrive then
        if storm then                                                      -- waits until it is over, then stays its full time
            if s.heli.delayed then return nil end
            s.heli.delayed = true
            return "delayed"
        end
        -- something was put there meanwhile; only judged when you are there, since far away the place isn't loaded
        if PCap.nearStation(getPlayer()) and not PCap.canLand(PCap.Heli.square()) then s.heli, s.nextCall = nil, nil; return "blocked" end
        if s.heli.delayed then s.heli.leave = hours() + PCap.opt("StayMinutes", 120) / 60 end
        s.heli.phase = "landed"
        return "landed"
    end
    if s.heli.phase == "landed" and storm then s.heli, s.nextCall = nil, nil; return "storm" end      -- cut short: it may be called again right after
    if s.heli.phase == "landed" and hours() >= s.heli.leave then s.heli = nil; return "left" end
    return nil
end
function PCap.everyMinute()
    if not PCap.on() or not getPlayer() then return end
    local s = PCap.state()
    local what = PCap.stepHelicopter()
    local m = getGameTime():getMinutes()
    if what or m == 0 or PCap.landed() and m % 10 == 0 then pcall(PCap.logSpeed, "helicopter " .. (what or s.heli and s.heli.phase or "away")) end
    if what == "landed" then tell("IGUI_PC_Landed", true); noise(s.station)
    elseif what == "delayed" then tell("IGUI_PC_StormDelay", false)
    elseif what == "blocked" then tell("IGUI_PC_Blocked", false)
    elseif what == "left" or what == "storm" then
        tell(what == "storm" and "IGUI_PC_StormLeft" or "IGUI_PC_Left", false); clearShown()
        if PCapWindow.instance then PCapWindow.instance:close() end
    elseif s.heli and s.heli.phase == "landed" and not s.heli.warned and s.heli.leave - hours() < 0.34 then
        s.heli.warned = true; tell("IGUI_PC_LeavingSoon", false)
    end
    if s.heli then
        show(s)
        if s.heli.phase == "landed" and getGameTime():getMinutes() % 10 == 0 then noise(s.station) end
    end
end
Events.EveryOneMinute.Add(PCap.everyMinute)
Events.OnGameStart.Add(clearShown)

-- ---------------------------------------------------------------- the window
PCapWindow = ISCollapsableWindow:derive("PCapWindow")
local FH = getTextManager():getFontHeight(UIFont.Small)
local PAD = 10

local function row(list, y, item, left, mid, right, dim)
    local a = dim and 0.45 or 0.95
    if list.selected == item.index then list:drawRect(0, y, list:getWidth(), item.height - 1, 0.3, 0.3, 0.6, 0.3) end
    list:drawRectBorder(0, y, list:getWidth(), item.height, 0.25, 0.5, 0.5, 0.5)
    list:drawText(left, 8, y + 4, 1, 1, 1, a, UIFont.Small)
    if mid then list:drawText(mid, list:getWidth() * 0.62, y + 4, 0.8, 0.8, 0.8, a, UIFont.Small) end
    list:drawTextRight(right, list:getWidth() - 20, y + 4, 0.6, 1, 0.6, a, UIFont.Small)
    return y + item.height
end

function PCapWindow:page(title)
    local p = ISPanel:new(0, 0, self.tabs:getWidth(), self.tabs:getHeight() - self.tabs.tabHeight)
    p:initialise(); p.background = false
    self.tabs:addView(getText(title), p)
    local l = ISScrollingListBox:new(PAD, PAD, p:getWidth() - PAD * 2, p:getHeight() - PAD * 3 - FH - 10)
    l:initialise(); l:instantiate()
    l.itemheight, l.font, l.drawBorder = FH + 8, UIFont.Small, true
    p:addChild(l)
    return p, l
end
function PCapWindow:button(p, n, title, fn)
    local w = 190
    local b = ISButton:new(PAD + (n - 1) * (w + PAD), p:getHeight() - PAD - FH - 8, w, FH + 8, getText(title), self, fn)
    b:initialise(); b:instantiate()
    p:addChild(b)
    return b
end
function PCapWindow:createChildren()
    ISCollapsableWindow.createChildren(self)
    local top = self:titleBarHeight() + FH * 2 + PAD * 2
    self.tabs = ISTabPanel:new(0, top, self.width, self.height - top - self:resizeWidgetHeight())
    self.tabs:initialise(); self.tabs:instantiate(); self.tabs.equalTabWidth = false
    self:addChild(self.tabs)
    local p
    p, self.sellList = self:page("IGUI_PC_TabSell")
    self:button(p, 1, "IGUI_PC_LoadAll", PCapWindow.onLoadAll); self:button(p, 2, "IGUI_PC_SendUp", PCapWindow.onSendUp)
    self.sellList.doDrawItem = function(l, y, item) local e = item.item; return row(l, y, item, e.name, "x" .. #e.list, PCap.money(e.total)) end
    p, self.deedList = self:page("IGUI_PC_TabDeeds")
    self:button(p, 1, "IGUI_PC_Buy", PCapWindow.onBuyDeed); self:button(p, 2, "IGUI_PC_ShowOnMap", PCapWindow.onShowDeed)
    self.deedList.doDrawItem = function(l, y, item)
        local e = item.item
        return row(l, y, item, e.name, e.note, PCap.money(e.price), e.price > PCap.state().balance)
    end
    p, self.shopList = self:page("IGUI_PC_TabSupplies")
    self:button(p, 1, "IGUI_PC_Buy", PCapWindow.onBuySupply)
    self.shopList.doDrawItem = function(l, y, item) local e = item.item; return row(l, y, item, e.name, nil, PCap.money(e.price), e.price > PCap.state().balance) end
    p, self.stockList = self:page("IGUI_PC_TabStocks")
    self:button(p, 1, "IGUI_PC_ShowOnMap", PCapWindow.onShowStock)
    local rule = ISLabel:new(PAD * 2 + 190, p:getHeight() - PAD - FH - 4, FH, getText("IGUI_PC_StockRule", tostring(PCap.STOCK_FIRST), tostring(PCap.STOCK_ALL)), 0.8, 0.8, 0.8, 1, UIFont.Small, true)
    rule:initialise(); p:addChild(rule)
    self.stockList.doDrawItem = function(l, y, item) local e = item.item; return row(l, y, item, e.name, e.all and (e.have .. " / " .. e.all), PCap.money(e.price), e.have == 0) end
    p, self.townList = self:page("IGUI_PC_TabTowns")
    self.townList.doDrawItem = function(l, y, item) local e = item.item; return row(l, y, item, e.name, nil, e.have .. " / " .. e.all, e.have < e.all) end
    self:refresh()
end
function PCapWindow:refresh()
    local keep = { self.sellList.selected, self.deedList.selected, self.shopList.selected, self.stockList.selected }
    self.sellList:clear()
    local by, order = {}, {}
    local crate = PCap.Heli.crate()                                        -- what is in the crate is what will be sold
    for _, e in ipairs(crate and PCap.sellable(crate:getContainer()) or {}) do
        local k = e.item:getFullType()
        if k == "Base.StockCertificate" then k = k .. e.item:getDisplayName() end      -- one row per company
        if not by[k] then by[k] = { name = e.item:getDisplayName(), list = {}, total = 0 }; table.insert(order, by[k]) end
        table.insert(by[k].list, e); by[k].total = by[k].total + e.value
    end
    table.sort(order, function(a, b) return a.total > b.total end)
    for _, e in ipairs(order) do self.sellList:addItem(e.name, e) end
    self.deedList:clear()
    for _, d in ipairs(PCap.listForSale()) do
        local i = PCap.info(d.id)
        d.name = PCap.name(d.id, true)
        d.note = (i.town or "") .. (i.tiles > 0 and ("  " .. getText("IGUI_PC_Tiles", tostring(i.tiles))) or "")
        self.deedList:addItem(d.name, d)
    end
    self.shopList:clear()
    for k, v in ipairs(PCap.SUPPLIES) do
        local n = getItemNameFromFullType(v[1])
        self.shopList:addItem(n, { k = k, name = n, price = PCap.supplyPrice(k) })
    end
    self.stockList:clear()
    for _, e in ipairs(PCap.stockList()) do self.stockList:addItem(e.name, e) end
    self.townList:clear()
    local have, all = PCap.towns()
    for _, t in ipairs(PCapData.towns) do self.townList:addItem(t, { name = t, have = have[t], all = all[t] }) end
    for n, l in ipairs({ self.sellList, self.deedList, self.shopList, self.stockList }) do l.selected = math.max(1, math.min(keep[n] or 1, #l.items)) end
end
local function chosen(list) local i = list.items[list.selected]; return i and i.item end
function PCapWindow:say(key, ok, arg)
    self.message, self.messageOk = getText(key, arg), ok
    self:refresh()
end
-- both return: message, went well, amount. Also used by the right-click menu.
function PCap.loadCrate(player)
    if not PCap.Heli.crate() then return "IGUI_PC_NoCrate", false end
    local n, full = PCap.Heli.load(player)
    if full > 0 then return "IGUI_PC_CrateFull", false, tostring(full) end
    return "IGUI_PC_Loaded", n > 0, tostring(n)
end
function PCap.sendCrate(player)
    if not PCap.Heli.crate() then return "IGUI_PC_NoCrate", false end
    local total = PCap.Heli.sendUp(player)
    return "IGUI_PC_Sold", total > 0, PCap.money(total)
end
function PCapWindow:onLoadAll() self:say(PCap.loadCrate(self.player)) end
function PCapWindow:onSendUp() self:say(PCap.sendCrate(self.player)) end
function PCapWindow:onBuyDeed()
    local e = chosen(self.deedList)
    if not e then return end
    local before = PCap.towns()
    local ok, why = PCap.buy(e.id)
    if not ok then return self:say(why, false) end
    self:say("IGUI_PC_Bought", true, e.name)
    local have, all = PCap.towns()
    local town, left = PCap.info(e.id).town, 0
    for _, t in ipairs(PCapData.towns) do left = left + all[t] - have[t] end
    if town and have[town] == all[town] and before[town] < all[town] then
        self:say(left == 0 and "IGUI_PC_Won" or "IGUI_PC_TownDone", true, town)
        HaloTextHelper.addGoodText(self.player, self.message)
    end
end
function PCapWindow:onShowStock() self:onShowDeed(chosen(self.stockList)) end
function PCapWindow:onShowDeed(e)
    e = e and e.price and e or chosen(self.deedList)                       -- the button passes itself
    if not e or not e.id then return end
    local i = PCap.info(e.id)
    PCap.highlight = e.id
    ISWorldMap.ShowWorldMap(self.player:getPlayerNum(), i.x, i.y, 17)
end
function PCapWindow:onBuySupply()
    local e = chosen(self.shopList)
    if not e then return end
    local ok, why = PCap.buySupply(self.player, e.k)
    self:say(ok and "IGUI_PC_Bought" or why, ok, e.name)
end
function PCapWindow:prerender()
    ISCollapsableWindow.prerender(self)
    if self.isCollapsed then return end
    local s, y = PCap.state(), self:titleBarHeight() + PAD
    self:drawText(getText("IGUI_PC_Balance", PCap.money(s.balance)), PAD, y, 0.6, 1, 0.6, 1, UIFont.Small)
    if s.heli then self:drawTextRight(getText("IGUI_PC_LeavesIn", clock(math.max(0, s.heli.leave - hours()))), self.width - PAD, y, 1, 0.9, 0.5, 1, UIFont.Small) end
    if self.message then self:drawText(self.message, PAD, y + FH + 2, self.messageOk and 0.6 or 1, self.messageOk and 1 or 0.5, 0.5, 1, UIFont.Small) end
end
function PCapWindow:update()
    ISCollapsableWindow.update(self)
    local crate = PCap.Heli.crate()                                        -- loaded by hand, or up and down again: show it
    local now = crate and crate:getContainer():getItems():size() or -1
    if self.crateHad ~= now then self.crateHad = now; self:refresh() end
    if not PCap.landed() or self.player:isDead() or not PCap.nearStation(self.player) then self:close() end
end
function PCapWindow:close()
    self:setVisible(false); self:removeFromUIManager(); PCapWindow.instance = nil
end
function PCapWindow.open(player)
    if PCapWindow.instance then PCapWindow.instance:close() end
    local w, h = 640, 480
    local o = ISCollapsableWindow.new(PCapWindow, (getCore():getScreenWidth() - w) / 2, (getCore():getScreenHeight() - h) / 2, w, h)
    o.player, o.title, o.resizable = player, getText("IGUI_PC_Title"), false
    o:initialise(); o:instantiate(); o:addToUIManager()
    PCapWindow.instance = o
    return o
end

-- ---------------------------------------------------------------- right-click menu
function PCap.menu(playerNum, context, objects, test)
    if test or not PCap.on() then return end
    local player = getSpecificPlayer(playerNum)
    if not player or player:isDead() or player:getVehicle() then return end
    local sq
    for _, o in ipairs(objects) do sq = sq or (o.getSquare and o:getSquare()) end
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(context:addOption(getText("IGUI_PC_Title")), sub)
    local function option(key, fn, ok, why)
        local o = sub:addOption(getText(key), nil, fn)
        if not ok then
            o.notAvailable = true
            if why then local t = ISWorldObjectContextMenu.addToolTip(); t.description = why; o.toolTip = t end
        end
        return o
    end
    local st, near = PCap.state().station, PCap.nearStation(player)
    if PCap.landed() then
        option("IGUI_PC_Trade", function() PCapWindow.open(player) end, near, getText("IGUI_PC_GoToStation"))
        local crate = PCap.Heli.crate() ~= nil
        local why = getText(near and "IGUI_PC_NoCrate" or "IGUI_PC_GoToStation")
        local function report(key, good, arg) if good then HaloTextHelper.addGoodText(player, getText(key, arg)) else HaloTextHelper.addBadText(player, getText(key, arg)) end end
        option("IGUI_PC_LoadAll", function() report(PCap.loadCrate(player)) end, near and crate, why)
        option("IGUI_PC_SendUp", function() report(PCap.sendCrate(player)) end, near and crate, why)
    else
        local can, why, arg = PCap.canCall()
        -- can always be clicked, and always answers: when it arrives, or why it isn't coming. The same stands in the tooltip.
        local o = option("IGUI_PC_Call", function()
            if not PCap.nearStation(player) then return tell("IGUI_PC_GoToStation", false) end
            local ok, key, a = PCap.callHelicopter()
            tell(key, ok, a)
        end, true)
        local t = ISWorldObjectContextMenu.addToolTip()
        if not near then t.description = getText("IGUI_PC_GoToStation")
        elseif can then t.description = getText("IGUI_PC_ArrivesIn", clock(PCap.opt("FlightMinutes", 45) / 60))
        else t.description = getText(why, arg) end
        o.toolTip = t
    end
    option("IGUI_PC_FindStation", function() PCap.highlight = nil; ISWorldMap.ShowWorldMap(playerNum, st[1], st[2], 18) end, true)
    if sq then
        local good = not PCap.state().heli and PCap.canLand(sq)
        option("IGUI_PC_MoveStation", function() if PCap.setStation(sq) then tell("IGUI_PC_StationMoved", true) end end, good, getText("IGUI_PC_NeedsRoom"))
        local id = PCap.sectionAt(sq:getX(), sq:getY())
        if id then
            local text = PCap.name(id) .. "  " .. (PCap.isOwned(id) and getText("IGUI_PC_Yours") or PCap.money(PCap.price(id)))
            local o = sub:addOption(text)
            o.notAvailable = true
        end
    end
end
Events.OnFillWorldObjectContextMenu.Add(PCap.menu)
