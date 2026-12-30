-- Project Capitalism in the Challenge menu, with its own world settings. In the other game modes the mod works
-- too, with the settings chosen there.
require "ProjectCapitalism_Core"
require "OptionScreens/ChallengeList"
require "OptionScreens/NewGameScreen"

local C = {}
PCap.Challenge = C
C.id = "ProjectCapitalism"
C.gameMode = "Project Capitalism"                       -- also the name of the folder for its saves: never translated
C.image = "media/textures/ProjectCapitalism/challenge.png"
C.BASE = "Muldraugh, KY"
C.world = C.BASE                                        -- the county, and the maps there are deeds for: see C.chooseMaps
C.x, C.y, C.z = PCapData.station[1], PCapData.station[2], PCapData.station[3]
C.hourOfDay = 9

-- A new world starts from the game's Apocalypse settings; these are the differences. After the original challenge: most loot rare and none coming
-- back, very many zombies that do come back, no power and no water, the whole map known.
C.RARE = 0.6                                            -- what the game calls "Rare"
C.SETTINGS = {
    Zombies = 1,                                        -- Insane
    ZombieRespawn = 2,                                  -- Normal
    ZombieConfig = {
        PopulationMultiplier = 2.5,                     -- Insane in Build 42 (the original: 3.0 in Build 41)
        PopulationPeakDay = 7,
        RespawnHours = 180.0, RespawnUnseenHours = 24.0, RespawnMultiplier = 0.2,       -- a fifth of them every seven and a half days
        RedistributeHours = 7.0,
    },
    HoursForLootRespawn = 0,
    WaterShut = 1, ElecShut = 1, WaterShutModifier = -1, ElecShutModifier = -1,         -- off from the start
    Map = { AllowMiniMap = true, AllowWorldMap = true, MapAllKnown = true },
}
local function copy(from, to)
    for k, v in pairs(from) do
        if type(v) == "table" then
            if type(to[k]) ~= "table" then to[k] = {} end
            copy(v, to[k])
        else to[k] = v end
    end
end
function C.applySettings(vars)
    for k in pairs(vars) do
        if string.match(k, "LootNew$") or k == "SkillBookLoot" or k == "RecipeResourceLoot" then vars[k] = C.RARE end
    end
    copy(C.SETTINGS, vars)
    if vars.XHangar then vars.XHangar.WorldSpawns = false end              -- the Bell 206 mod is here for its model: no free helicopters to find
end

-- The county and, when their mod is switched on, the maps there are deeds for (Raven Creek). Other map mods are left out:
-- the deeds were cut from the game's own map.
function C.worldFor(dirs)
    local world = C.BASE
    for i = 0, dirs:size() - 1 do if PCapMaps[dirs:get(i)] then world = dirs:get(i) .. ";" .. world end end
    return world
end
function C.chooseMaps()
    local ok, world = pcall(function()
        local groups = MapGroups.new()
        groups:createGroups()
        return C.worldFor(groups:getAllMapsInOrder())
    end)
    if not ok then print("ProjectCapitalism: maps not read: " .. tostring(world)) end
    C.world = ok and world or C.BASE
end

function C.Add() addChallenge(C) end

-- The three lines shown while a new world loads ("These are the end-times" and so on): ours for this challenge only.
-- The game's own are kept beside them in its table of texts, and put back for any other new game.
function C.useIntro(ours)
    local ui = Translator.getUI()
    for i = 1, 3 do
        local key, kept = "UI_Intro" .. i, "UI_PCapUsualIntro" .. i
        if not ui:get(kept) then ui:put(kept, ui:get(key)) end
        ui:put(key, ours and getText("Challenge_ProjectCapitalism_intro" .. i) or ui:get(kept))
    end
end
local clickPlay = NewGameScreen.clickPlay
function NewGameScreen:clickPlay(...)
    local data = self.selectedItem and self.selectedItem.data
    pcall(C.useIntro, data ~= nil and data.challenge == C)
    if data and data.challenge == C then C.chooseMaps() end
    return clickPlay(self, ...)
end

function C.OnInitWorld() C.applySettings(SandboxVars) end
function C.AddPlayer(playerNum, player) end             -- the rappel, the flashlight and the key come from ProjectCapitalism_Start
function C.RemovePlayer(player) end
function C.Render() end
Events.OnChallengeQuery.Add(C.Add)
