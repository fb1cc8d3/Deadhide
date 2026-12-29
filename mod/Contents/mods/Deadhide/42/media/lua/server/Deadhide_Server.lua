-- Deadhide: what the server decides (single player: the game itself). lua/server also loads in multiplayer players'
-- games, hence the first line.
--   * fresh pieces rot: every ten in-game minutes, each fresh mask or poncho a player carries or wears loses
--     condition as it ages (FreshDays), then falls apart; the server dates a piece the first time it sees it;
--   * a worn fresh piece gives corpse sickness, like corpses nearby (FreshSickness), for each in-game minute worn;
--   * Mimicry XP for the zombies that hesitate before a player, asked for by that player's game (Deadhide_Camo.lua)
--     and capped per in-game hour here, where the client cannot raise it;
--   * who walks like the dead (Deadhide_Gait.lua), kept here and passed on to the other players' games.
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
        sendServerCommand(player, Deadhide.COMMAND, "tell", { key = key, item = fullType, id = player:getOnlineID() })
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
    -- 0.3.3: a piece held in the hands leaves them too; without this the server kept the vanished piece in the player's
    -- hands (bench, 42.23.0: gone from the inventory and from the player's own game, still in hand on the server).
    if player:isPrimaryHandItem(item) or player:isSecondaryHandItem(item) then
        player:removeFromHands(item)
        if isServer() then
            sendEquip(player)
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
-- multipliers of one in-game minute add up to about 180 with a day of 1 h 30 (measured on the bench: 0.27 taken off a
-- minute), and follow the length of the day: the game counts this sickness in real time. A worn fresh piece counts as
-- FreshSickness corpses above those 5: each in-game minute the server adds what they would, and gives back what the
-- game took off since its last dose (no more than the game's own decrease), so the piece makes its wearer sick with or
-- without corpses around. A mask that protects from corpses (CorpseSicknessDefense) protects from the piece too.
-- 0.3.2: a server whose time runs fast (all players asleep, an admin speeding it up) skips calls of EveryOneMinute
-- (bench, 18/12/2026, game 42.23.0: 94.5 % of the minutes on a dedicated server at x40, about 97 % in single player
-- at x40). Each dose now counts the in-game minutes since the last one (at most MAX_MINUTES_PER_CALL), and gives back
-- the game's decrease over those minutes; before, a skipped call lost its dose and part of that decrease (measured:
-- 0.0513 a minute instead of 0.0567 for one fresh piece).
-- 0.4.1: 180 was used for every length of day. From a day of 3 h on, the game took off more in a minute than was given
-- back and added: a fresh piece no longer made anybody sick; with a day of 15 minutes it did 6 times too fast.
local IMPACT = { [1] = 0, [2] = 0.01, [3] = 0.07, [4] = 0.11, [5] = 1.0 }   -- SandboxVars.DecayingCorpseHealthImpact
local FRAME_RATE = 0.0015         -- ZomboidGlobals.FoodSicknessDecrease (shared/defines.lua)

-- The time multipliers of one in-game minute, added up: 48 a second, for a minute of (length of the day / 1440).
local function multiplierPerMinute()
    return 2 * getGameTime():getMinutesPerDay()
end

-- What the game takes off the sickness in one in-game minute.
function Server.gameDecay()
    return FRAME_RATE * multiplierPerMinute()
end

-- A player's key in this file's tables. On a server the name, kept when the player object changes. In single player both
-- players of a split screen can have the same name.
local function keyOf(player)
    return isServer() and player:getUsername() or player
end

local sickness = {}   -- [keyOf(player)] = FOOD_SICKNESS right after the last dose
local doseAt = {}     -- [keyOf(player)] = world age (hours) of the last dose
Server.MAX_MINUTES_PER_CALL = 10

-- What fresh pieces add in one in-game minute, before a mask's defense.
function Server.sicknessPerMinute(freshWorn)
    local corpses = Deadhide.option("FreshSickness") * freshWorn
    local impact = IMPACT[SandboxVars and SandboxVars.DecayingCorpseHealthImpact or 3] or IMPACT[3]
    return FRAME_RATE * impact * math.min(corpses, 20) * multiplierPerMinute()
end

-- In-game minutes since a player's last dose, to the thousandth (1 for the first dose), from 0 to
-- MAX_MINUTES_PER_CALL.
local function elapsed(key, now)
    local last = doseAt[key]
    doseAt[key] = now
    if last == nil then
        return 1
    end
    local m = math.floor((now - last) * 60 * 1000 + 0.5) / 1000
    return math.max(0, math.min(Server.MAX_MINUTES_PER_CALL, m))
end

function Server.sicken(player, freshWorn, now)
    local key = keyOf(player)
    local dose = Server.sicknessPerMinute(freshWorn)
    if dose <= 0 then
        sickness[key], doseAt[key] = nil, nil
        return 0
    end
    local minutes = elapsed(key, now or getGameTime():getWorldAgeHours())
    local defense = player:getCorpseSicknessDefense() or 0   -- without argument: does not wear a gas mask's filter
    dose = dose * minutes * math.max(0, 1 - defense / 100)
    local stats = player:getStats()
    local current = stats:get(CharacterStat.FOOD_SICKNESS)
    local last = sickness[key]
    if last and current < last then
        -- the game's own decrease since the last dose, never more than it takes off in those minutes
        dose = dose + math.min(last - current, Server.gameDecay() * (minutes + 0.5))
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

local lastSlip = {}          -- [IsoPlayer] = ms from which its next message is on time (see onClientCommand)

-- Forgets the players not seen in this pass (gone, dead): a player who comes back starts again from a first dose, and
-- no player object stays held by this file's tables.
local function forgetOthers(seen, seenPlayers)
    for key in pairs(doseAt) do
        if not seen[key] then doseAt[key] = nil end
    end
    for key in pairs(sickness) do
        if not seen[key] then sickness[key] = nil end
    end
    for player in pairs(lastSlip) do
        if not seenPlayers[player] then lastSlip[player] = nil end
    end
    Server.forgetGaits(seenPlayers)
end

function Server.everyMinute()
    local now = getGameTime():getWorldAgeHours()
    local seen, seenPlayers = {}, {}
    -- 0.4.0: with the camouflage switched off the pieces are only clothes, as the option says: no sickness either
    local on = Deadhide.option("FreshSickness") > 0 and Deadhide.option("Enabled") ~= false
    eachPlayer(function(player)
        local key = keyOf(player)
        seenPlayers[player] = true
        local n = on and wornFresh(player) or 0
        if n > 0 then
            seen[key] = true
            Server.sicken(player, n, now)
        end
    end)
    forgetOthers(seen, seenPlayers)
end

function Server.everyTenMinutes()
    local now = getGameTime():getWorldAgeHours()
    eachPlayer(function(player)
        Server.rot(player, now)
    end)
end

-- ---------------------------------------------------------------- Mimicry XP for hesitations
local slips = {}   -- [keyOf(player)] = { hour = in-game hour, xp = given this hour }

-- A character with no head start in Mimicry gets a quarter of its XP (the game's rule for every skill), and no book
-- of the game makes up for it: one who has read the ledger gets ReaderBonus times more (0.4.0).
local LEDGER_RECIPE = "Deadhide_CutFreshHideMask"
function Server.readerBonus(player, perk)
    if player:getXp():getPerkBoost(perk) == 0 and player:isRecipeActuallyKnown(LEDGER_RECIPE) then
        return math.max(1, Deadhide.option("ReaderBonus"))
    end
    return 1
end

-- Gives a player the Mimicry XP of the zombies that hesitated (counts: how many, by the player's posture), within the
-- hourly cap. A zombie fooled by one who acts dead teaches more than one that let a walker pass (SLIP_SHARE).
function Server.slipped(player, counts)
    local perk = Deadhide.perk()
    local each = Deadhide.option("SlipXP")
    local shares = 0
    for posture, share in pairs(Deadhide.SLIP_SHARE) do
        if posture ~= "shuffle" or Deadhide.knowsShuffle(Deadhide.level(player)) then
            shares = shares + math.max(0, counts[posture] or 0) * share
        end
    end
    if not perk or each <= 0 or shares <= 0 then
        return 0
    end
    local key = keyOf(player)
    local hour = math.floor(getGameTime():getWorldAgeHours())
    local st = slips[key]
    if not st or st.hour ~= hour then
        st = { hour = hour, xp = 0 }
        slips[key] = st
    end
    local xp = math.min(shares * each, Deadhide.option("SlipXPPerHour") - st.xp)
    if xp <= 0 then
        return 0
    end
    st.xp = st.xp + xp
    xp = xp * Server.readerBonus(player, perk)
    addXp(player, perk, xp)
    return xp
end

local MAX_PER_MESSAGE = 10   -- a game sends its count every few seconds: more than this is not a real count
local SLIP_MIN_MS = 2000     -- a game reports every 3 s (SLIP_FLUSH_MS): on average, one message in this long counts
local SLIP_BURST_MS = 8000   -- 0.4.0: a server that stood still for a few seconds (a save, the map loading) reads the
                             -- reports of that time all at once: up to four in advance count. Until 0.3.3 only the
                             -- first did. A modified client sending in a loop still waits like everyone else.
-- lastSlip (above Server.everyMinute) is emptied of the players who left each minute (0.3.2: until then a player's
-- entry, and the player object with it, stayed for as long as the server ran, one per connection).

-- The counts of a "slip" message, by posture: whole numbers, MAX_PER_MESSAGE in all.
local function readCounts(args)
    local counts, left = {}, MAX_PER_MESSAGE
    for _, posture in ipairs({ "walk", "crouch", "still", "shuffle" }) do
        local n = math.floor(tonumber(args[posture]) or 0)
        n = math.max(0, math.min(left, n))
        counts[posture] = n
        left = left - n
    end
    return counts
end

-- ---------------------------------------------------------------- the walk of the dead (multiplayer)
local gaits = {}     -- [username] = { id = online id, on, style, speed, n }
local gaitN = 0      -- 0.4.4: a number that grows with each walk sent: the games keep the newest, whatever the order they come in
local STYLES = { ["1"] = true, ["2"] = true, ["3"] = true, ["4"] = true, ["5"] = true }

-- Keeps how a player walks and tells the other games.
function Server.gait(player, args)
    local speed = tonumber(args.speed) or 1
    local g = { id = player:getOnlineID(), on = args.on == true, style = STYLES[args.style] and args.style or "1",
        speed = math.max(0.2, math.min(1.5, speed)) }
    if not isServer() then
        return   -- single player: nobody else to tell
    end
    gaitN = gaitN + 1
    g.n = gaitN
    gaits[player:getUsername()] = g
    sendServerCommand(Deadhide.COMMAND, "gait", g)
end

-- What a player chose, written in the server's copy of the player's data: the one that comes back at the next connection.
function Server.choice(player, args)
    local md = player:getModData()
    md.DeadhideNoShuffle = args.off == true or nil
    md.DeadhideShuffleTold = args.told == true or nil
end

-- Forgets the players who left (each minute, forgetOthers).
function Server.forgetGaits(seenPlayers)
    local names = {}
    for player in pairs(seenPlayers) do
        names[player:getUsername() or ""] = true
    end
    for name in pairs(gaits) do
        if not names[name] then gaits[name] = nil end
    end
end

-- A game that has just joined asks how the others walk. Its own player starts as one who walks like the living: its
-- online id may have been that of a player who left while walking like the dead.
function Server.gaitsFor(player)
    if not isServer() then
        return
    end
    gaits[player:getUsername()] = nil
    for name, g in pairs(gaits) do
        if g.id == player:getOnlineID() then gaits[name] = nil end   -- gone less than a minute ago: told to nobody else
    end
    gaitN = gaitN + 1
    sendServerCommand(Deadhide.COMMAND, "gait", { id = player:getOnlineID(), on = false, style = "1", speed = 1, n = gaitN })
    local list = {}
    for _, g in pairs(gaits) do
        list[#list + 1] = g
    end
    sendServerCommand(player, Deadhide.COMMAND, "gaits", { list = list })
end

local function onClientCommand(module, command, player, args)
    if module ~= Deadhide.COMMAND or not player then
        return
    end
    args = type(args) == "table" and args or {}
    if command == "gait" then
        Server.gait(player, args)
    elseif command == "gaits" then
        Server.gaitsFor(player)
    elseif command == "choice" then
        Server.choice(player, args)
    elseif command == "slip" then
        local now = Deadhide.ms()
        local due = math.max(lastSlip[player] or now, now)
        if due - now > SLIP_BURST_MS then
            return
        end
        lastSlip[player] = due + SLIP_MIN_MS
        Server.slipped(player, readCounts(args))
    end
end

Events.EveryOneMinute.Add(Server.everyMinute)
Events.EveryTenMinutes.Add(Server.everyTenMinutes)
Events.OnClientCommand.Add(onClientCommand)

return Server
