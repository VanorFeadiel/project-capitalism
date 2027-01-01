-- Project Capitalism: the helicopter in the air, the rappel at the start, and the crate on a rope.
-- The helicopter is only a picture over the world, never a vehicle: nothing to bump into, to steal or to save.
-- It is the 3D model of the mod "Bell 206 JetRanger" (HangarBell206), which is required; should that fail, our own drawing.
require "ProjectCapitalism_Core"
require "ISUI/ISUIElement"
require "Vehicles/ISUI/ISUI3DScene"

local H = { actor = nil, intro = nil }
PCap.Heli = H
H.LEVEL_M = 2.44949         -- metres in one floor level
H.HOVER = 3.4               -- floor levels above the station
H.FAR, H.HIGH = 75, 8       -- where it comes from: squares away, levels higher
H.FLY_S, H.CRATE_S, H.TURN_S = 9, 4, 2
H.SHOVE_S = 0.3             -- how fast the crate knocks you off its square
H.CRATE = "carpentry_01_16"
H.CAPACITY = 100            -- the most the game allows for a crate
H.ROPE_START, H.ROPE_SPEED, H.ROPE_WAIT = 2.4, 0.65, 1.5      -- the rappel: levels above the roof, levels a second, seconds before it starts

local function smooth(t) t = math.max(0, math.min(1, t)); return t * t * (3 - 2 * t) end
local function station() local st = PCap.state().station; return st[1] + 0.5, st[2] + 0.5, st[3] or 0 end
function H.square() local st = PCap.state().station; return getCell():getGridSquare(st[1], st[2], st[3] or 0) end

-- ---------------------------------------------------------------- the crate, a real container while it stands on the ground
function H.crate()
    local sq = H.square()
    if not sq then return nil end
    local list = sq:getObjects()
    for i = 0, list:size() - 1 do
        local o = list:get(i)
        if o:hasModData() and o:getModData().PCapCrate then return o, sq end
    end
    return nil, sq
end
function H.putCrate()
    local o, sq = H.crate()
    if o or not sq then return o end
    o = IsoObject.new(sq:getCell(), sq, H.CRATE)                           -- with the cell: the game's own tile, which is saved; without: only a picture
    o:getModData().PCapCrate = true
    o:createContainersFromSpriteProperties()
    local c = o:getContainer()
    if not c then c = ItemContainer.new("crate", sq, o); o:setContainer(c) end          -- should a tile lose its container one day
    c:setCapacity(H.CAPACITY)
    c:setExplored(true)                                                    -- the game must not fill it with loot
    sq:AddTileObject(o)
    sq:RecalcAllWithNeighbours(true)
    PCap.state().crate = true
    triggerEvent("OnContainerUpdate")
    return o
end
function H.remove(sq, o) sq:transmitRemoveItemFromSquare(o) end
function H.takeCrate()
    local o, sq = H.crate()
    if not o then return end
    PCap.state().crate = nil
    H.remove(sq, o)
    sq:RecalcAllWithNeighbours(true)
    triggerEvent("OnContainerUpdate")
end
function H.drop(sq, item) sq:AddWorldInventoryItem(item, 0.5, 0.5, 0) end
-- sells what is in the crate and hoists it; what is worth nothing stays on the ground
function H.sendUp(player)
    local o, sq = H.crate()
    if not o then return nil end
    local c = o:getContainer()
    local total, n = PCap.sell(player, PCap.sellable(c), c)                -- its papers stay in the crate, then go on the ground
    local beside = getCell():getGridSquare(sq:getX() + 1, sq:getY(), sq:getZ())
    if not beside or not beside:getFloor() then beside = sq end
    local left = {}
    for i = 0, c:getItems():size() - 1 do table.insert(left, c:getItems():get(i)) end
    for _, it in ipairs(left) do c:Remove(it); H.drop(beside, it) end
    H.takeCrate()
    if H.actor then H.actor.mode, H.actor.t = "up", 0 end
    return total, n, #left
end
-- the visit is over and the crate still stands there: what is in it is sold, nothing is lost
function H.lastLoad()
    local total = H.crate() and H.sendUp(getPlayer()) or 0
    if total > 0 then HaloTextHelper.addGoodText(getPlayer(), getText("IGUI_PC_Sold", PCap.money(total))) end
end
-- puts what the player carries and the buyer wants into the crate, as far as there is room
function H.load(player)
    local o = H.crate()
    if not o then return 0, 0 end
    local c, n, full = o:getContainer(), 0, 0
    for _, e in ipairs(PCap.sellable(player:getInventory())) do
        if c:hasRoomFor(player, e.item) then e.container:Remove(e.item); c:AddItem(e.item); n = n + 1 else full = full + 1 end
    end
    triggerEvent("OnContainerUpdate")
    return n, full
end

-- ---------------------------------------------------------------- its flight, second by second
-- modes: arrive, down (lowers the crate), wait, up, turn (empties it), rope (someone slides down), leave
function H.start(mode) H.actor = { mode = mode, t = 0, load = mode == "down" and 0 or nil } end
-- the player, when standing right under the crate
local function under(sq)
    local p = getPlayer()
    if p and not p:isDead() and math.floor(p:getX()) == sq:getX() and math.floor(p:getY()) == sq:getY() and math.floor(p:getZ()) == sq:getZ() then return p end
    return nil
end
-- the free square beside it that is most nearly behind the player
function H.wayOut(p, sq)
    local fx, fy = p:getForwardDirectionX(), p:getForwardDirectionY()
    local best, most
    for dx = -1, 1 do
        for dy = -1, 1 do
            local s = (dx ~= 0 or dy ~= 0) and getCell():getGridSquare(sq:getX() + dx, sq:getY() + dy, sq:getZ()) or nil
            if s and s:getFloor() and s:isFree(false) and not sq:isBlockedTo(s) then
                local v = -(dx * fx + dy * fy) / math.sqrt(dx * dx + dy * dy)
                if not most or v > most then best, most = s, v end
            end
        end
    end
    return best
end
-- the crate lands on somebody: hurt, but never killed by it, and knocked over backwards onto the next square
function H.injure(p)
    if p:isGodMod() then return end
    local body = p:getBodyDamage()
    local head, chest = body:getBodyPart(BodyPartType.Head), body:getBodyPart(BodyPartType.Torso_Upper)
    if body:getOverallBodyHealth() > 40 then head:AddDamage(15); chest:AddDamage(10) end
    local belly = body:getBodyPart(BodyPartType.Torso_Lower)
    local where = ZombRand(3)                                              -- the head always, and the chest, the belly or both; the fall itself may scrape an arm or a leg
    head:setScratched(true, true)                                          -- the second "true": no zombie infection
    if where ~= 0 then chest:setScratched(true, true) end
    if where ~= 1 then belly:setScratched(true, true) end
    head:setAdditionalPain(math.max(40, head:getAdditionalPain())); chest:setAdditionalPain(math.max(30, chest:getAdditionalPain()))
end
function H.hit(p, sq)
    local out = H.wayOut(p, sq)
    if not out then return false end                                       -- walled in: the crate waits instead
    if p:isAsleep() then p:forceAwake() end
    ISTimedActionQueue.clear(p)
    H.injure(p)
    p:setBumpFallType("pushedFront"); p:setBumpFall(true); p:setBumpType("left")          -- the game's own fall onto the back
    p:playSound("ZombieThumpWood")
    HaloTextHelper.addBadText(p, getText("IGUI_PC_ToldYou"))
    H.shove = { p = p, x0 = p:getX(), y0 = p:getY(), x1 = out:getX() + 0.5, y1 = out:getY() + 0.5, z = sq:getZ(), t = 0 }
    return true
end
function H.shoved(dt)
    local s = H.shove
    if s.p:isDead() then H.shove = nil; return end
    s.t = math.min(1, s.t + dt / H.SHOVE_S)
    local k = 1 - (1 - s.t) ^ 2
    s.x, s.y = s.x0 + (s.x1 - s.x0) * k, s.y0 + (s.y1 - s.y0) * k
    H.hold(s)
    if s.t >= 1 then H.shove = nil end
end
local function normalSpeed()                                               -- fast-forwarding: time to step aside
    local c = UIManager.getSpeedControls()
    if c and c:getCurrentGameSpeed() > 1 then c:SetCurrentGameSpeed(1) end
end
function H.step(dt)
    local s, a = PCap.state(), H.actor
    local sq = H.square()
    if not sq then H.actor = nil; return end                               -- too far away to be seen
    local here = s.heli ~= nil and s.heli.phase == "landed"
    if not a then
        if H.intro then H.start("rope")
        elseif here and s.heli.seen then H.start(H.crate() and "wait" or "down")      -- after loading a game or coming back
        elseif here then s.heli.seen = true; H.start("arrive") end
        return
    end
    a.t = a.t + dt
    if a.mode == "arrive" and a.t >= H.FLY_S then a.mode, a.t = here and "down" or "leave", 0
    elseif a.mode == "down" then
        local p = under(sq)
        if not here then a.told = nil; a.mode, a.t = "up", 0
        elseif p and not a.told then
            a.told = true; normalSpeed()
            HaloTextHelper.addBadText(p, getText("IGUI_PC_StepAside"))
        elseif a.t >= H.CRATE_S then
            if p and not H.hit(p, sq) then a.t = H.CRATE_S * 0.6
            else a.told = nil; H.putCrate(); a.mode, a.t = "wait", 0 end
        end
    elseif a.mode == "wait" and not here then H.lastLoad(); a.mode, a.t = "up", 0
    elseif a.mode == "up" and a.t >= H.CRATE_S then a.mode, a.t = here and "turn" or "leave", 0
    elseif a.mode == "turn" and a.t >= H.TURN_S then a.mode, a.t = here and "down" or "leave", 0
    elseif a.mode == "rope" and not H.intro then a.mode, a.t = "leave", 0
    elseif a.mode == "leave" and a.t >= H.FLY_S then H.actor = nil end
end
-- where it is: x, y, floor level, heading; then how far down the rope hangs (levels) and whether the crate is on it
function H.where(a)
    local x, y, z = station()
    local top, dir = z + H.HOVER, -2.6                                     -- it flies in from the south-east corner of the screen
    local far, sway = 0, math.sin(getTimestampMs() / 900) * 0.05
    if a.mode == "arrive" then far = 1 - smooth(a.t / H.FLY_S) elseif a.mode == "leave" then far = smooth(a.t / H.FLY_S) end
    if a.mode == "leave" then dir = dir + 0.9 * smooth(a.t / 2) end
    local back = a.mode == "leave" and 1 or -1
    local d = far * H.FAR * back
    x, y, top = x + math.cos(dir) * d, y + math.sin(dir) * d, top + far * H.HIGH + sway
    local rope, crate
    if a.mode == "down" then rope, crate = smooth(a.t / H.CRATE_S), true
    elseif a.mode == "up" then rope, crate = 1 - smooth(a.t / H.CRATE_S), true
    elseif a.mode == "wait" or a.mode == "rope" then rope = 1 end
    return x, y, top, dir, rope and rope * (top - z), crate
end

-- ---------------------------------------------------------------- drawing
local Layer = ISUIElement:derive("PCapHelicopterLayer")
H.Layer = Layer
local function inert(el)
    el.javaObject:setConsumeMouseEvents(false)
    for _, k in ipairs({ "onMouseDown", "onMouseUp", "onMouseMove", "onMouseUpOutside", "onMouseMoveOutside", "onMouseWheel", "onRightMouseDown", "onRightMouseUp" }) do el[k] = function() return false end end
end
-- The JetRanger's own still models in a 3D scene, the way its mod shows it over the map.
local SHOW_SCALE, ZOOM = 0.5, 4
local SCENE_M = 1.82 * 1366 / (SHOW_SCALE * 160 * math.exp(0.2 * ZOOM))    -- metres across the scene: from UI3DScene's own projection
function H.hasModel() return HangarJetRanger ~= nil and HangarJetRanger.MAP_MODELS ~= nil and getScriptManager():getModelScript("Base." .. HangarJetRanger.MAP_MODELS[1]) ~= nil end
local function makeScene(layer)
    local sc = ISUI3DScene:new(0, 0, 64, 64)
    sc.background = false
    sc:initialise(); sc:instantiate(); layer:addChild(sc); inert(sc)
    local j = sc.javaObject
    j:fromLua1("setDrawGrid", false); j:fromLua1("setDrawGridAxes", false); j:fromLua1("setGizmoVisible", "none"); j:fromLua1("setMaxZoom", 20)
    j:fromLua1("createVehicle", "plane"); j:fromLua2("setVehicleScript", "plane", "Base.HangarBell206Show")
    sc.models = {}
    for i, name in ipairs(HangarJetRanger.MAP_MODELS) do
        if getScriptManager():getModelScript("Base." .. name) then
            local id = "m" .. i
            j:fromLua2("createModel", id, name)
            j:fromLua2("setModelUseWorldAttachment", id, true)             -- with this scale: mirrored, as the world draws vehicles
            j:fromLua1("getObjectScale", id):set(1 / 1.5, 1 / 1.5, 1 / 1.5)
            table.insert(sc.models, { id = id, name = name, now = name })
        end
    end
    sc:setView("UserDefined"); j:fromLua1("setZoom", ZOOM)
    return sc
end
local function nightModels(sc)
    local k = math.floor((1 - getClimateManager():getDayLightStrength()) * 5 + 0.5)
    if sc.night == k then return end
    sc.night = k
    for _, m in ipairs(sc.models) do
        local name = m.name .. "_N" .. k
        if k < 1 or not getScriptManager():getModelScript("Base." .. name) then name = m.name end
        if name ~= m.now then sc.javaObject:fromLua2("setModelScript", m.id, name); m.now = name end
    end
end
local function at(x, y, z) return isoToScreenX(0, x, y, z), isoToScreenY(0, x, y, z) end
function Layer:quad(x1, y1, x2, y2, w, r, g, b, a)                         -- a line of some width
    local dx, dy = x2 - x1, y2 - y1
    local l = math.max(0.01, math.sqrt(dx * dx + dy * dy)); local nx, ny = -dy / l * w / 2, dx / l * w / 2
    getRenderer():renderPoly(x1 + nx, y1 + ny, x2 + nx, y2 + ny, x2 - nx, y2 - ny, x1 - nx, y1 - ny, r, g, b, a)
end
function Layer:draw()
    local a = H.actor
    if self.scene and self.scene:isVisible() ~= (a ~= nil) then self.scene:setVisible(a ~= nil) end
    if not a then return end
    local x, y, z, dir, rope, crate = H.where(a)
    local _, _, ground = station()
    local cx, cy = at(x, y, z)
    local tile = isoToScreenX(0, x + 1, y, z) - cx                         -- screen pixels for one square to the east: 64 at normal zoom
    local light = 0.35 + 0.65 * getClimateManager():getDayLightStrength()
    for i = 0, 11 do                                                       -- the rotor's shadow
        local p, q = i * math.pi / 6, (i + 1) * math.pi / 6
        local x1, y1 = at(x, y, ground); local x2, y2 = at(x + math.cos(p) * 5, y + math.sin(p) * 5, ground); local x3, y3 = at(x + math.cos(q) * 5, y + math.sin(q) * 5, ground)
        getRenderer():renderPoly(x1, y1, x2, y2, x3, y3, x1, y1, 0, 0, 0, 0.16 * light)
    end
    if crate then                                                          -- the crate's shadow where it will stand: small and faint, then full size and dark
        local k = math.max(0, math.min(1, rope / math.max(0.1, z - ground)))
        for i = 1, 3 do
            local h = (0.15 + 0.35 * k) * (1.24 - 0.12 * i)
            local x1, y1 = at(x - h, y - h, ground); local x2, y2 = at(x + h, y - h, ground); local x3, y3 = at(x + h, y + h, ground); local x4, y4 = at(x - h, y + h, ground)
            getRenderer():renderPoly(x1, y1, x2, y2, x3, y3, x4, y4, 0, 0, 0, 0.1 + 0.17 * k)
        end
    end
    if rope then
        local ex, ey = at(x, y, z - rope)
        local tw = tile / 64
        if crate then
            local tex = getTexture(H.CRATE)
            local hook = ey - 44 * tw
            for _, d in ipairs({ -30, 30 }) do self:quad(cx, hook - 40 * tw, cx + d * tw, hook + 6 * tw, 2.5 * tw, 0.12, 0.11, 0.1, 1) end
            self:quad(cx, cy, cx, hook - 40 * tw, 3 * tw, 0.12, 0.11, 0.1, 1)
            if tex then
                local ow, oh = tex:getWidthOrig() * tw, tex:getHeightOrig() * tw
                self:drawTextureScaled(tex, ex - ow / 2 + tex:getOffsetX() * tw, ey + 32 * tw - oh + tex:getOffsetY() * tw, tex:getWidth() * tw, tex:getHeight() * tw, 1, light, light, light)
            end
        else self:quad(cx, cy, ex, ey - (H.intro and 0 or 40 * tw), 3 * tw, 0.12, 0.11, 0.1, 1) end
    end
    if self.scene then
        local size = math.floor(tile / 0.70711 * SCENE_M)
        local bx, by = math.floor(cx - size / 2), math.floor(cy - size / 2)
        self.scene:setX(bx); self.scene:setY(by); self.scene:setWidth(size); self.scene:setHeight(size)
        self.scene.javaObject:fromLua3("setViewRotation", 30, 45 - math.deg(dir), 0)
        nightModels(self.scene)
    else
        local tex = getTexture("media/textures/ProjectCapitalism/helicopter.png")
        if tex then local k = tile / 64; self:drawTextureScaled(tex, cx - 410 * k, cy - 400 * k, 820 * k, 592 * k, 1, light, light, light) end
    end
end
function Layer:prerender()
    local ok, err = pcall(self.draw, self)
    if not ok and not H.failed then H.failed = true; print("ProjectCapitalism: helicopter drawing: " .. tostring(err)) end
end
function H.makeLayer()
    if H.layer then return end
    local l = ISUIElement.new(Layer, 0, 0, 1, 1)
    l:initialise(); l:instantiate(); inert(l)
    if H.hasModel() then
        local ok, sc = pcall(makeScene, l)
        if ok then l.scene = sc else print("ProjectCapitalism: no 3D helicopter, the drawing is used: " .. tostring(sc)) end
    end
    l:addToUIManager(); l:backMost()
    H.layer = l
end

-- ---------------------------------------------------------------- its sound
function H.sound()
    local a = H.actor
    if not a then
        if H.emitter then H.emitter:stopAll(); H.emitter = nil end
        return
    end
    local x, y, z = H.where(a)
    if not H.emitter then
        H.emitter = getWorld():getFreeEmitter(x, y, z)
        H.emitter:playSound(H.hasModel() and "XHangarRotorFullOut" or "Helicopter")
    end
    H.emitter:setPos(x, y, z)
end

-- ---------------------------------------------------------------- the start: down a rope onto the mall's helipad
function H.beginRappel(p)
    local x, y, z = station()
    H.intro = { p = p, x = x, y = y, ground = z, z = z + H.ROPE_START, wait = H.ROPE_WAIT }
    p:setBlockMovement(true)
    H.hold(H.intro)
end
-- Never setbClimbing(true) here: the game then looks for the ledge climbed to when it draws the world, and fails on every
-- frame. It isn't needed: a frame lasts at most 0.08 s for the game, a fall counts from 0.37 s, and this starts it again each frame.
function H.hold(i)
    local p = i.p
    p:setX(i.x); p:setY(i.y); p:setZ(i.z)
    p:setLastX(i.x); p:setLastY(i.y); p:setLastZ(i.z)
    p:setFallTime(0); p:setLastFallSpeed(0); p:setbFalling(false)
end
function H.endRappel()
    local i = H.intro
    if not i then return end
    H.intro = nil
    i.z = i.ground
    H.hold(i)
    i.p:setBlockMovement(false)
    i.p:setVariable("EmotePlaying", false)
    i.p:getModData().PCapRappel = nil
end
function H.rappel(dt)
    local i = H.intro
    if i.p:isDead() then return H.endRappel() end
    normalSpeed()                                                          -- fast-forward would make a frame long enough for a fall
    if not i.posed then i.posed = true; i.p:playEmote("pcaprappel") end
    i.wait = i.wait - dt
    if i.wait <= 0 then i.z = i.z - H.ROPE_SPEED * dt end
    if i.z <= i.ground then
        H.endRappel()
        HaloTextHelper.addGoodText(i.p, getText("IGUI_PC_Welcome"))
        return
    end
    H.hold(i)
end

H.frames, H.framesMs, H.slowest = 0, 0, 0    -- since the last line in the log, pauses left out
local lastMs
function H.tick()
    local now = getTimestampMs()
    local dt = lastMs and math.max(0, math.min(0.1, (now - lastMs) / 1000)) or 0
    if lastMs and now - lastMs < 2000 then H.frames, H.framesMs, H.slowest = H.frames + 1, H.framesMs + now - lastMs, math.max(H.slowest, now - lastMs) end
    lastMs = now
    if not PCap.on() or not getPlayer() then return end
    if isGamePaused() then return end
    dt = dt * math.max(1, math.min(20, getGameTime():getTrueMultiplier()))
    if H.intro then H.rappel(dt) end
    if H.shove then H.shoved(dt) end
    local s = PCap.state()
    if s.crate and not s.heli and not H.actor and H.crate() then H.lastLoad() end       -- it left while you were away
    if H.actor or H.intro or s.heli then
        H.makeLayer()
        H.step(dt)
    end
    H.sound()
end
Events.OnTick.Add(H.tick)
Events.OnGameStart.Add(function()
    H.actor, H.intro, H.shove = nil, nil, nil
    if not PCap.on() then return end
    local p = getPlayer()
    if p and p:getModData().PCapRappel then
        local x, y = station()
        if math.abs(p:getX() - x) < 6 and math.abs(p:getY() - y) < 6 then H.beginRappel(p) else p:getModData().PCapRappel = nil end
    end
end)
