-- Project Capitalism: the trading station's furniture, a table with an army ham radio at the edge of the landing spot.
-- It cannot be picked up, turned, taken apart or smashed: it moves only when the station is moved with the right-click menu.
-- Both pieces are plain tiles without a container or a working radio: nothing to loot, nothing zombies attack.
require "ProjectCapitalism_Core"
require "ProjectCapitalism_Helicopter"

local T = { TABLE = "furniture_tables_high_01_4", RADIO = "appliances_com_01_8", LOWER = -4 }      -- LOWER: the radio is drawn for a height of 34, this table is 30 high
PCap.Desk = T

-- the station's own things: this furniture, and the helicopter's crate
function PCap.fixed(o)
    if not o or not o.hasModData or not o:hasModData() then return false end
    local md = o:getModData()
    return (md.PCapDesk or md.PCapCrate) and true or false
end
function T.pieces(sq)
    local out, list = {}, sq:getObjects()
    for i = 0, list:size() - 1 do
        local o = list:get(i)
        if o:hasModData() and o:getModData().PCapDesk then table.insert(out, o) end
    end
    return out
end
function T.on(sq) return #T.pieces(sq) > 0 end
function T.clear(sq)
    local list = T.pieces(sq)
    for _, o in ipairs(list) do PCap.Heli.remove(sq, o) end
    if #list > 0 then sq:RecalcAllWithNeighbours(true) end
end
function T.put(sq)
    for _, tile in ipairs({ T.TABLE, T.RADIO }) do
        local o = IsoObject.new(sq:getCell(), sq, tile)
        o:getModData().PCapDesk = true
        if tile == T.RADIO then o:setRenderYOffset(T.LOWER) end
        sq:AddTileObject(o)
    end
    sq:RecalcAllWithNeighbours(true)
end
-- at the edge of the 7x7 landing spot, out of the way of the crate: the far corner first, then the others, then anywhere along the edge
local EDGE = { { -3, -3 }, { 3, -3 }, { -3, 3 }, { 3, 3 } }
for i = -2, 2 do for _, d in ipairs({ { i, -3 }, { -3, i }, { 3, i }, { i, 3 } }) do table.insert(EDGE, d) end end
function T.spot()
    local st, p = PCap.state().station, getPlayer()
    for _, d in ipairs(EDGE) do
        local sq = getCell():getGridSquare(st[1] + d[1], st[2] + d[2], st[3] or 0)
        if sq and sq:getFloor() and sq:isFree(false) and not sq:HasTree() and not sq:HasStairs()
            and not (math.floor(p:getX()) == sq:getX() and math.floor(p:getY()) == sq:getY()) then return sq end
    end
    return nil
end
-- Puts it where it belongs: at the start, in games from before it existed, after a move, and again if anything destroyed it.
-- Places too far away to be loaded are left for later.
function T.sync()
    if not PCap.on() or not getPlayer() then return end
    local s = PCap.state()
    local function at(d) return getCell():getGridSquare(d[1], d[2], d[3]) end
    for i = #(s.oldDesks or {}), 1, -1 do
        local sq = at(s.oldDesks[i])
        if sq then T.clear(sq); table.remove(s.oldDesks, i) end
    end
    if s.desk then
        local sq = at(s.desk)
        if not sq or #T.pieces(sq) == 2 then return end
        T.clear(sq)
        if sq:getFloor() then T.put(sq); return end
        s.desk = nil
    end
    local sq = PCap.Heli.square() and T.spot()
    if sq then T.put(sq); s.desk = { sq:getX(), sq:getY(), sq:getZ() } end
end
-- the station has moved
function T.move()
    local s = PCap.state()
    if s.desk then s.oldDesks = s.oldDesks or {}; table.insert(s.oldDesks, s.desk); s.desk = nil end
    T.sync()
end
Events.OnGameStart.Add(T.sync)
Events.EveryOneMinute.Add(T.sync)
