-- Project Capitalism: starting on the roof of the Grand Ohio Mall, with a flashlight and a spare battery.
require "ProjectCapitalism_Core"

Events.OnSpawnRegionsLoaded.Add(function(regions)
    for _, r in ipairs(regions) do if r.pcap then return end end
    local inside = {}
    for _, p in ipairs(PCapData.spawns) do table.insert(inside, { posX = p.posX, posY = p.posY, posZ = p.posZ }) end
    local pad = { { posX = PCapData.station[1], posY = PCapData.station[2], posZ = PCapData.station[3] } }
    -- a job without its own list falls back to "unemployed"
    table.insert(regions, 1, { name = getText("IGUI_PC_StartInside"), pcap = true, points = { unemployed = inside } })
    table.insert(regions, 1, { name = getText("IGUI_PC_StartRoof"), pcap = true, points = { unemployed = pad } })
end)

function PCap.giveKit(player)
    local inv = player:getInventory()
    local torch = inv:AddItem("Base.HandTorch")
    if torch then torch:setCurrentUsesFloat(1) end
    for _ = 1, PCap.opt("SpareBatteries", 1) do inv:AddItem("Base.Battery") end
end
-- the way from the roof into the mall is one outside door, which the game may have locked
function PCap.giveKey(player)
    local def = getWorld():getMetaGrid():getBuildingAt(PCapData.door[1], PCapData.door[2])
    if not def then return nil end
    local key = player:getInventory():AddItem("Base.Key1")
    if key then key:setKeyId(def:getKeyId()); key:setName(getText("IGUI_PC_MallKey")); key:setCustomName(true) end
    return key
end
function PCap.onHelipad(player)
    local st = PCapData.station
    return math.abs(player:getX() - st[1]) < 2 and math.abs(player:getY() - st[2]) < 2 and math.floor(player:getZ() + 0.5) == st[3]
end
Events.OnNewGame.Add(function(player)
    if not PCap.on() then return end
    PCap.state()
    PCap.giveKit(player)
    PCap.giveKey(player)
    if PCap.onHelipad(player) then player:getModData().PCapRappel = true end       -- ProjectCapitalism_Helicopter does the rest
end)
