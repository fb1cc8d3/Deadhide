-- Deadhide: what the server decides (single player: the game itself). lua/server also loads in multiplayer players'
-- games, hence the first line.
--   * fresh pieces rot: every ten in-game minutes, each fresh mask or poncho a player carries or wears loses
--     condition as it ages (FreshDays), then falls apart; the server dates a piece the first time it sees it;
--   * a worn fresh piece gives corpse sickness, like corpses nearby (FreshSickness), every in-game minute;
--   * Mimicry XP for the zombies that hesitate before a player, asked for by that player's game (Deadhide_Camo.lua)
--     and capped per in-game hour here, where the client cannot raise it.
if isClient() then
    return
end

local Deadhide = require "Deadhide_Shared"

local Server = {}
Deadhide.Server = Server

-- ---------------------------------------------------------------- players
local function eachPlayer(fn)
    local list = isServer() and getOnlinePlayers() or IsoPlayer.getPlayers()
    for i = 0, list:size() - 1 do
        local player = list:get(i)
        if player and not player:isDead() then
            fn(player)
        end
    end
end

-- A message about an item, named in the player's language where it is shown: a dedicated server has no translations
-- of mods (there getDisplayName() gives "Deadhide.FreshHideMask", seen on the bench, 42.22.2).
local function tell(player, key, fullType)
    if isServer() then
        sendServerCommand(player, Deadhide.COMMAND, "tell", { key = key, item = fullType })
    else
        HaloTextHelper.addBadText(player, getText(key, getItemNameFromFullType(fullType)))
    end
end

-- ---------------------------------------------------------------- fresh pieces
local function freshPieces(player)
    return player:getInventory():getAllEvalRecurse(function(item)
        return Deadhide.isFresh(item)
    end)
end

local function fallApart(player, item)
    local fullType = item:getFullType()
    if player:isEquippedClothing(item) then
        local location = item:getBodyLocation()
        player:removeWornItem(item, false)
        if isServer() then
            sendClothing(player, location, nil)
            syncVisuals(player)
        end
    end
    local container = item:getContainer()
    if container then
        container:DoRemoveItem(item)
        if isServer() then
            sendRemoveItemFromContainer(container, item)
        end
    end
    tell(player, "IGUI_Deadhide_FellApart", fullType)
end

-- One pass over a player's fresh pieces: date the new ones, wear the old ones down, drop the rotten ones.
function Server.rot(player, now)
    local items = freshPieces(player)
    for i = items:size() - 1, 0, -1 do
        local item = items:get(i)
        local md = item:getModData()
        if type(md[Deadhide.MADE_AT]) ~= "number" then
            md[Deadhide.MADE_AT] = now
            if isServer() then
                syncItemModData(player, item)
            end
        end
        local left = Deadhide.freshLeft(item, now)
        if left <= 0 then
            fallApart(player, item)
        else
            local condition = math.max(1, math.ceil(item:getConditionMax() * left))
            if condition < item:getCondition() then
                item:setCondition(condition)
                if isServer() then
                    syncItemFields(player, item)
                end
            end
        end
    end
end

-- ---------------------------------------------------------------- corpse sickness
-- The game's corpse sickness (42.22.2, BodyDamage.UpdateIllness, on the server and in single player only): more than 5
-- corpses nearby add to CharacterStat.FOOD_SICKNESS (0 to 100, the Sick moodle), each frame
-- 0.0015 x the factor of the "decaying corpse health impact" option x min(corpses - 5, 20) x the frame's time
-- multiplier; with no corpse around (and no poison) the game takes 0.0015 x multiplier off each frame instead. The
-- multipliers of one in-game minute add up to about 180 (measured on the bench: 0.27 taken off a minute). A worn fresh
-- piece counts as FreshSickness corpses above those 5: each in-game minute the server adds what they would, and gives
-- back what the game took off since its last dose (no more than the game's own decrease), so the piece makes its
-- wearer sick with or without corpses around. A mask that protects from corpses (CorpseSicknessDefense) protects from
-- the piece too.
local IMPACT = { [1] = 0, [2] = 0.01, [3] = 0.07, [4] = 0.11, [5] = 1.0 }   -- SandboxVars.DecayingCorpseHealthImpact
local FRAME_RATE = 0.0015         -- ZomboidGlobals.FoodSicknessDecrease (shared/defines.lua)
local MULTIPLIER_PER_MINUTE = 180
local GAME_DECAY = FRAME_RATE * MULTIPLIER_PER_MINUTE
Server.GAME_DECAY = GAME_DECAY

local sickness = {}   -- [username or player] = FOOD_SICKNESS right after the last dose

-- What fresh pieces add in one in-game minute, before a mask's defense.
function Server.sicknessPerMinute(freshWorn)
    local corpses = Deadhide.option("FreshSickness") * freshWorn
    local impact = IMPACT[SandboxVars and SandboxVars.DecayingCorpseHealthImpact or 3] or IMPACT[3]
    return FRAME_RATE * impact * math.min(corpses, 20) * MULTIPLIER_PER_MINUTE
end

function Server.sicken(player, freshWorn)
    local key = player:getUsername() or player
    local dose = Server.sicknessPerMinute(freshWorn)
    if dose <= 0 then
        sickness[key] = nil
        return 0
    end
    local defense = player:getCorpseSicknessDefense() or 0   -- without argument: does not wear a gas mask's filter
    dose = dose * math.max(0, 1 - defense / 100)
    local stats = player:getStats()
    local now = stats:get(CharacterStat.FOOD_SICKNESS)
    local last = sickness[key]
    if last and now < last then
        dose = dose + math.min(last - now, GAME_DECAY * 1.5)   -- the game's own decrease since the last dose
    end
    stats:add(CharacterStat.FOOD_SICKNESS, dose)
    sickness[key] = stats:get(CharacterStat.FOOD_SICKNESS)
    return dose
end

local function wornFresh(player)
    local worn = player:getWornItems()
    local n = 0
    for i = 0, worn:size() - 1 do
        if Deadhide.isFresh(worn:get(i):getItem()) then
            n = n + 1
        end
    end
    return n
end

function Server.everyMinute()
    if Deadhide.option("FreshSickness") <= 0 then
        return
    end
    eachPlayer(function(player)
        local n = wornFresh(player)
        if n > 0 then
            Server.sicken(player, n)
        else
            sickness[player:getUsername() or player] = nil
        end
    end)
end

function Server.everyTenMinutes()
    local now = getGameTime():getWorldAgeHours()
    eachPlayer(function(player)
        Server.rot(player, now)
    end)
end

-- ---------------------------------------------------------------- Mimicry XP for hesitations
local slips = {}   -- [username or player] = { hour = in-game hour, xp = given this hour }

-- Gives `count` hesitations' worth of Mimicry XP to a player, within the hourly cap.
function Server.slipped(player, count)
    local perk = Deadhide.perk()
    local each = Deadhide.option("SlipXP")
    if not perk or each <= 0 or count <= 0 then
        return 0
    end
    local key = player:getUsername() or player
    local hour = math.floor(getGameTime():getWorldAgeHours())
    local st = slips[key]
    if not st or st.hour ~= hour then
        st = { hour = hour, xp = 0 }
        slips[key] = st
    end
    local xp = math.min(count * each, Deadhide.option("SlipXPPerHour") - st.xp)
    if xp <= 0 then
        return 0
    end
    st.xp = st.xp + xp
    addXp(player, perk, xp)
    return xp
end

local MAX_PER_MESSAGE = 10   -- a game sends its count every few seconds: more than this is not a real count
local SLIP_MIN_MS = 2000     -- a game reports every 3 s (SLIP_FLUSH_MS): a message closer than this is not a real
                             -- count, and a modified client sending in a loop waits like everyone else
local lastSlip = {}          -- [IsoPlayer] = ms of the last accepted message (freed with the player)

local function onClientCommand(module, command, player, args)
    if module ~= Deadhide.COMMAND or command ~= "slip" or not player then
        return
    end
    local now = getTimestampMs()
    if now - (lastSlip[player] or -SLIP_MIN_MS) < SLIP_MIN_MS then
        return
    end
    lastSlip[player] = now
    local n = type(args) == "table" and tonumber(args.n) or 0
    n = math.max(0, math.min(MAX_PER_MESSAGE, math.floor(n or 0)))
    Server.slipped(player, n)
end

Events.EveryOneMinute.Add(Server.everyMinute)
Events.EveryTenMinutes.Add(Server.everyTenMinutes)
Events.OnClientCommand.Add(onClientCommand)

return Server
