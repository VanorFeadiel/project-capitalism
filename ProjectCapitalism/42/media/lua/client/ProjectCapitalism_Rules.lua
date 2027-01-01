-- Project Capitalism: no taking things from land you don't own.
-- Each of the game's "take" actions asks one more question before it is allowed.
require "ProjectCapitalism_Core"
require "ProjectCapitalism_Station"
require "TimedActions/ISInventoryTransferAction"
require "TimedActions/ISGrabItemAction"
require "Vehicles/TimedActions/ISEnterVehicle"
require "ISUI/ISInventoryPaneContextMenu"

local lastSaid = 0
function PCap.refuse(player, key)
    local now = getTimestampMs()
    if now - lastSaid > 2500 then
        lastSaid = now
        HaloTextHelper.addBadText(player, getText(key or "IGUI_PC_NotYours"))
    end
    return false
end

-- class name -> what to check. Classes that a game version doesn't have are skipped.
local function sq(o) return o and o:getSquare() end
local gather = function() return PCap.opt("BlockGathering", true) end
-- fishing counts where you stand, not where the line or the net lies: the river beside your land is yours to fish
local function mayFish(player) return not gather() or PCap.ownedAt(player:getX(), player:getY()) end
local CHECKS = {
    ISInventoryTransferAction = function(a) return a.item == nil or PCap.takeAllowed(a.character, a.srcContainer, a.item) end,
    ISGrabItemAction = function(a) return a.item == nil or PCap.marked(a.item:getItem()) or PCap.squareAllowed(sq(a.item)) end,
    ISGrabCorpseAction = function(a) return a.corpseBody == nil or a.corpseBody:isPlayer() or PCap.squareAllowed(sq(a.corpseBody)) end,
    ISMoveablesAction = function(a)
        if a.mode ~= "place" and PCap.fixed(a.object) then return false, "IGUI_PC_Fixed" end
        return (a.mode ~= "pickup" and a.mode ~= "scrap") or PCap.squareAllowed(a.square)
    end,
    ISDestroyStuffAction = function(a) return not PCap.fixed(a.item), "IGUI_PC_Fixed" end,
    ISTakeFuel = function(a) return PCap.squareAllowed(a.square) end,
    ISTakeGasolineFromVehicle = function(a) return PCap.vehicleAllowed(a.vehicle) end,
    ISTakeEngineParts = function(a) return PCap.vehicleAllowed(a.vehicle) end,
    ISUninstallVehiclePart = function(a) return PCap.vehicleAllowed(a.vehicle) end,
    ISEnterVehicle = function(a) return a.started or PCap.vehicleAllowed(a.vehicle) end,
    ISTakeGenerator = function(a) return PCap.squareAllowed(sq(a.generator)) end,
    ISPickupAnimal = function(a) return a.animal == nil or PCap.squareAllowed(sq(a.animal)) end,
    ISForageAction = function(a) return not gather() or a.forageIcon == nil or PCap.squareAllowed(a.forageIcon.square) end,
    ISPickUpGroundCoverItem = function(a) return not gather() or PCap.squareAllowed(a.square) end,
    ISPickAxeGroundCoverItem = function(a) return not gather() or PCap.squareAllowed(sq(a.item)) end,
    ISChopTreeAction = function(a) return not gather() or a.tree == nil or PCap.squareAllowed(sq(a.tree)) end,
    ISHarvestPlantAction = function(a) return not gather() or PCap.ownedAt(a.plant.x, a.plant.y) end,
    ISScything = function(a) return not gather() or a.sq == nil or PCap.squareAllowed(a.sq) and PCap.ownedAt(a.sq:getX() + a.radius - 1, a.sq:getY() + a.radius - 1) end,
    TrapBO = function(a, square) return not gather() or PCap.squareAllowed(square) end,                             -- placing a trap
    ISCheckTrapAction = function(a) return not gather() or PCap.ownedAt(a.trap.x, a.trap.y) end,
    ISRemoveTrapAction = function(a) return not gather() or a.trap.player == a.character:getUsername() or PCap.ownedAt(a.trap.x, a.trap.y) end,      -- your own trap can always be taken back
    ISPlaceFishingNetAction = function(a) return mayFish(a.character) end,
    ISCheckFishingNetAction = function(a) return mayFish(a.character) end,
}
PCap.CHECKS = CHECKS

-- What you leave on someone else's land stays yours: it is marked, and marked things can be taken back.
local function markCarried(player)
    local items = player:getInventory():getItems()
    for i = 0, items:size() - 1 do local it = items:get(i); if not PCap.marked(it) then PCap.mark(it) end end
end

function PCap.installRules()
    if PCap.rulesOn then return end
    PCap.rulesOn = true
    for name, check in pairs(CHECKS) do
        local class = _G[name]
        if class and class.isValid then
            local before = class.isValid
            class.isValid = function(self, ...)
                if PCap.on() then
                    local ok, why = check(self, ...)
                    if not ok then return PCap.refuse(self.character, why) end
                end
                return before(self, ...)
            end
        else
            print("ProjectCapitalism: action not found, not guarded: " .. name)
        end
    end
    -- the station's furniture and the crate: shown in red by the tools that pick up, turn, take apart and smash
    for _, t in ipairs({ { ISMoveableSpriteProps, "canPickUpMoveableInternal", 3 }, { ISMoveableSpriteProps, "canRotateMoveableInternal", 2 }, { ISMoveableSpriteProps, "canScrapObjectInternal", 2 }, { ISDestroyCursor, "canDestroy", 1 } }) do
        local class, name, n = t[1], t[2], t[3]
        local before = class and class[name]
        if before then
            class[name] = function(self, ...)
                if PCap.on() and PCap.fixed((select(n, ...))) then return false end
                return before(self, ...)
            end
        else print("ProjectCapitalism: not found, not guarded: " .. name) end
    end
    -- a fishing rod is no action: refuse the cast, so that no line is out that could not be brought in
    local rod = Fishing and Fishing.FishingManager
    if rod and rod.changeState then
        local change = rod.changeState
        rod.changeState = function(self, name, ...)
            if name == "Cast" and PCap.on() and not mayFish(self.player) then PCap.refuse(self.player); return end
            return change(self, name, ...)
        end
    else
        print("ProjectCapitalism: fishing not found, not guarded")
    end
    local transfer = ISInventoryTransferAction.transferItem
    ISInventoryTransferAction.transferItem = function(self, item, ...)
        if PCap.on() and item and self.destContainer and not self.destContainer:isInCharacterInventory(self.character)
            and not PCap.ownedAt(self.character:getX(), self.character:getY()) then PCap.mark(item) end
        return transfer(self, item, ...)
    end
    -- crafting and building use nearby containers directly: hide those you may not take from
    local containers = ISInventoryPaneContextMenu.getContainers
    ISInventoryPaneContextMenu.getContainers = function(character, ...)
        local list = containers(character, ...)
        if not list or not character or not PCap.on() then return list end
        local out = ArrayList.new()
        for i = 0, list:size() - 1 do local c = list:get(i); if PCap.takeAllowed(character, c, nil) then out:add(c) end end
        return out
    end
end

local wasHome = {}
function PCap.onPlayerUpdate(player)
    if not PCap.on() or not player or player:isDead() then return end
    local n, home = player:getPlayerNum(), PCap.ownedAt(player:getX(), player:getY())
    if wasHome[n] == home then return end
    local first = wasHome[n] == nil
    wasHome[n] = home
    if not home then markCarried(player) end
    if not first then
        if home then HaloTextHelper.addGoodText(player, getText("IGUI_PC_Entering")) else HaloTextHelper.addBadText(player, getText("IGUI_PC_Leaving")) end
    end
end
function PCap.onEnterVehicle(player)
    local v = PCap.on() and player and player:getVehicle()
    if v and PCap.ownedAt(v:getX(), v:getY()) then PCap.mark(v) end
end

Events.OnGameStart.Add(function() PCap.installRules(); wasHome = {} end)
Events.OnPlayerUpdate.Add(PCap.onPlayerUpdate)
Events.OnEnterVehicle.Add(PCap.onEnterVehicle)
