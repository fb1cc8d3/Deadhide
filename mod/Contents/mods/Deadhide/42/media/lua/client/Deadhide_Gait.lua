-- Deadhide: the walk of the dead (runs in single player and in each multiplayer player's game).
--
-- From ShuffleLevel on, a player who wears a piece of the mod walks and stands like a zombie: the game's own zombie
-- animations, which its human skeleton also loads (scripts/generated/animations_meshes.txt, mesh "Human"). The nodes
-- are media/AnimSets/player/movement/Deadhide_Shuffle*.xml and idle/Deadhide_ShuffleStand.xml; they play while these
-- variables are set, before the game's own walks (m_ConditionPriority 5, under a parachute's canopy or a rider's seat):
--   DeadhideShuffle    true while the player walks like the dead
--   DeadhideGait       which walk (Gait.STYLES), "" for none
--   DeadhideGaitSpeed  speed of the animation, and so of the player: the animation moves the player
-- Running, sprinting, crouching and aiming keep the game's animations. The footsteps of these nodes are the game's
-- quiet ones ("sneak_walk"). A key (mod options, 9 by default: K, the last free letter, opens Knox Parachute's canopy)
-- and the menu of a worn piece turn the walk on and off; the choice is kept in the player's data and is on at first. On
-- a server that data is the server's copy, which comes back at each connection: the choice is sent (command "choice").
--
-- Multiplayer: the game does not send animation variables (setVariable stays in the game that calls it). Each game
-- tells the server how its players walk when that changes (command "gait"), the server passes it on
-- (Deadhide_Server.lua), and each game sets the variables on its copies of the other players, again every half second:
-- a copy taken out of the world and put back has lost them.
require "PZAPI/ModOptions"
local Deadhide = require "Deadhide_Shared"

local Gait = {}
Deadhide.Gait = Gait

Gait.STYLES = { "1", "2", "3", "4", "5" }
Gait.STYLE = "3"               -- the staggering one (chosen on film)
Gait.OFF = "DeadhideNoShuffle"     -- modData of a player who chose to walk like the living
Gait.TOLD = "DeadhideShuffleTold"  -- modData: the player was told once how to do it
local REFRESH_MS = 250
local JOIN_MS = 500
local OTHERS_MS = 500
local SEND_MS = 500                -- a game sends a player's walk at most this often (the last state always goes)
-- Tiles a second, at ShuffleLevel and at level 10. The game's own shambling zombies do about 1, a healthy player's walk
-- 2 (measured, 42.23.0).
local PACE_FIRST, PACE_BEST = 0.8, 1.25
-- WALK: the pace never passes this player's own walk. MIN: it never drops to nothing.
local PACE_WALK, PACE_MIN = 2.0, 0.5
-- Tiles a second of each walk with its animation at speed 1 (measured): they are brought to the same pace.
local STRIDE = { ["1"] = 1.12, ["2"] = 0.92, ["3"] = 1.34, ["4"] = 2.13, ["5"] = 0.51 }
local SPEED_MAX = 1.5         -- an animation played faster than this no longer looks like a dead man's
local WALK_SPEED = 0.8        -- the game's WalkSpeed when nothing slows the player

local mine = {}      -- [IsoPlayer] = { on, speed }
local said = {}      -- [online id] = { on, speed, at }: what this game last told the server; by id and not by player:
                     -- a new character after a death keeps the id, and the others would keep the old one's walk
local others = {}    -- [online id] = { on, style, speed, n }
local owed = {}      -- [IsoPlayer] = when to send its choice to the server
local nextRefresh, nextOthers = 0, 0
local asked = false

-- 0.4.1: the game (42.23) loses the settings of the mods that are not active when its Options are accepted. ModOptions.ini is
-- emptied if no active mod has settings (MainOptions has not read it then); else their lines are glued into one, which it
-- cannot read any more. So the mod keeps its own copy. It reads both before the game does; a sound line, which the game
-- reads afterwards, wins.
local OWN_FILE = "Deadhide_options.ini"

local function optionHead(options, option)
    return option.type .. "|" .. options.modOptionsID .. "|" .. option.id .. "|"
end

local function readOptions(options)
    for _, name in ipairs({ "ModOptions.ini", OWN_FILE }) do
        local file = getFileReader(name, false)
        local line = file and file:readLine()
        local found = {}
        while line do
            for _, option in ipairs(options.data or {}) do
                local _, last = string.find(line, optionHead(options, option), 1, true)
                local digits = last and not found[option.id] and string.match(string.sub(line, last + 1), "^%d+")
                if digits then
                    found[option.id] = true
                    option.key = tonumber(digits)
                end
            end
            line = file:readLine()
        end
        if file then file:close() end
    end
end

-- The copy: at each "Accept", and when a game or the main menu starts, once the game has read ModOptions.ini.
local function keepOptions(options)
    local file = getFileWriter(OWN_FILE, true, false)
    if not file then return end
    for _, option in ipairs(options.data or {}) do
        local value = option.element and option.element.keyCode or option.key
        file:write(optionHead(options, option) .. tostring(value) .. "\r\n")
    end
    file:close()
end

local options = PZAPI.ModOptions:create("Deadhide", "Deadhide")
Gait.key = options:addKeyBind("shuffle", getText("UI_Deadhide_ShuffleKey"), Keyboard.KEY_9,
    getText("UI_Deadhide_ShuffleKey_tooltip"))
readOptions(options)
options.apply = keepOptions
local function keepNow() keepOptions(options) end
Events.OnMainMenuEnter.Add(keepNow)
Events.OnGameStart.Add(keepNow)

-- ---------------------------------------------------------------- this game's players
-- True if this player could walk like the dead now: a piece worn and the level.
function Gait.able(player)
    local s = Deadhide.settings(player)
    return s ~= nil and Deadhide.knowsShuffle(s.level), s and s.level or 0
end

function Gait.wanted(player)
    return player:getModData()[Gait.OFF] ~= true
end

function Gait.isOn(player)
    local m = mine[player]
    return m ~= nil and m.on
end

-- The animation's speed: better at each level, slower when the game slows the player's own walk (load, tiredness:
-- WalkSpeed, WALK_SPEED when nothing does; wounded legs: WalkInjury, 0 when unhurt, up to 1 either side).
function Gait.speed(player, level)
    local first = math.min(9, Deadhide.option("ShuffleLevel"))
    local k = math.max(0, math.min(1, (level - first) / (10 - first)))
    local walk = math.max(0, math.min(1, player:getVariableFloat("WalkSpeed", WALK_SPEED) / WALK_SPEED))
    local hurt = math.max(0, math.min(1, math.abs(player:getVariableFloat("WalkInjury", 0))))
    local pace = (PACE_FIRST + (PACE_BEST - PACE_FIRST) * k) * (0.6 + 0.4 * walk)
    pace = math.min(pace, math.max(PACE_MIN, PACE_WALK * walk)) * (1 - 0.4 * hurt)
    return math.floor(math.min(SPEED_MAX, pace / STRIDE[Gait.STYLE]) * 20 + 0.5) / 20
end

-- How a player of this game moves right now (Deadhide.view).
function Gait.posture(player)
    local vehicle = player:getVehicle()
    if vehicle then
        return vehicle:isEngineRunning() and "walk" or "still"
    end
    if player:getVariableBoolean("HorseRiding") then
        -- Horse Mod: its rider is carried, the game does not see them move. The dead do not ride.
        return player:getVariableBoolean("HorseGallop") and "run" or "walk"
    end
    if not player:isPlayerMoving() then
        return "still"     -- first: the run key held, or the run toggled on, keeps isRunning() true on the spot
    end
    if player:isRunning() or player:isSprinting() then
        return "run"
    end
    if player:isDraggingCorpse() then
        return "walk"      -- backwards, bent over a body: no zombie does that, and the walk of the dead is not played
    end
    if player:isSneaking() then
        return "crouch"
    end
    if player:getVariableBoolean("inTrees") then
        return "walk"      -- the game's own walk through the branches (the nodes above need this variable false)
    end
    if Gait.isOn(player) and not player:isAiming() then
        return "shuffle"
    end
    return "walk"
end

local function setVariables(player, on, style, speed)
    if player:getVariableBoolean("DeadhideShuffle") ~= on then
        player:setVariable("DeadhideShuffle", on)
    end
    local gait = on and style or ""
    if (player:getVariableString("DeadhideGait") or "") ~= gait then
        player:setVariable("DeadhideGait", gait)
    end
    if on and math.abs(player:getVariableFloat("DeadhideGaitSpeed", 0) - speed) > 0.01 then
        player:setVariable("DeadhideGaitSpeed", speed)
    end
end

local function tell(player, m, now)
    if not isClient() then
        return
    end
    local id = player:getOnlineID()
    local last = said[id]
    if last == nil and not m.on and player:getPlayerNum() == 0 then
        return   -- the server has cleared this id ("gaits", first player only) and the others take a player they know nothing about for one who walks like the living
    end
    if last and (now < last.at + SEND_MS or last.on == m.on and (not m.on or last.speed == m.speed)) then
        return
    end
    said[id] = { on = m.on, speed = m.speed, at = now }
    sendClientCommand(player, Deadhide.COMMAND, "gait", { on = m.on, style = Gait.STYLE, speed = m.speed })
end

-- The choice and the message already shown, kept by the server with the player's data. 0.4.4: sent once, half a second
-- after the last change: two of them in a row, read the wrong way round, left the first one on the server.
local function keep(player)
    if isClient() then
        owed[player] = Deadhide.ms() + SEND_MS
    end
end

local function sendChoice(player, now)
    if owed[player] and now >= owed[player] then
        owed[player] = nil
        local md = player:getModData()
        sendClientCommand(player, Deadhide.COMMAND, "choice", { off = md[Gait.OFF] == true, told = md[Gait.TOLD] == true })
    end
end

function Gait.refresh(player, now)
    local m = mine[player]
    if m == nil then
        m = { on = false, speed = 1 }
        mine[player] = m
    end
    local able, level = Gait.able(player)
    m.on = able and Gait.wanted(player)
    if m.on then
        m.speed = Gait.speed(player, level)
        local md = player:getModData()
        if not md[Gait.TOLD] then
            md[Gait.TOLD] = true
            keep(player)
            HaloTextHelper.addGoodText(player, getText("IGUI_Deadhide_ShuffleLearned"))
        end
    end
    setVariables(player, m.on, Gait.STYLE, m.speed)
    tell(player, m, now)
end

-- Turns the walk on or off. Nothing happens for a player who cannot do it (no piece worn, level too low).
function Gait.toggle(player)
    if not player or player:isDead() or not Gait.able(player) then
        return
    end
    local on = not Gait.wanted(player)
    player:getModData()[Gait.OFF] = not on or nil
    keep(player)
    HaloTextHelper.addText(player, getText(on and "IGUI_Deadhide_ShuffleOn" or "IGUI_Deadhide_ShuffleOff"))
    Gait.refresh(player, Deadhide.ms())
end

-- ---------------------------------------------------------------- the other players (multiplayer)
function Gait.received(args)
    local id = tonumber(args.id)
    local n = tonumber(args.n) or 0
    -- 0.4.4: a list ("gaits") read after a newer "gait" does not bring an old walk back
    if id and n >= (others[id] and others[id].n or 0) then
        others[id] = { on = args.on == true, style = tostring(args.style), speed = tonumber(args.speed) or 1, n = n }
    end
end

local function applyOthers()
    local online = getOnlinePlayers()
    if not online then
        return
    end
    for i = 0, online:size() - 1 do
        local p = online:get(i)
        local o = others[p:getOnlineID()]
        if o and not p:isLocalPlayer() then
            setVariables(p, o.on, o.style, o.speed)
        end
    end
end

local function onTick()
    local now = Deadhide.ms()
    -- before this game says how its own players walk: the server forgets the asking player's walk when it answers
    if isClient() and not asked and getPlayer() then
        asked = true
        sendClientCommand(getPlayer(), Deadhide.COMMAND, "gaits", {})
        -- 0.4.3: half a second later only, as the game does not keep the order of its messages: with "gait" read first, the
        -- server forgot it at "gaits" and the others saw this player walk like the living
        nextRefresh = now + JOIN_MS
    end
    if now >= nextRefresh then
        nextRefresh = now + REFRESH_MS
        for i = 0, getNumActivePlayers() - 1 do
            local p = getSpecificPlayer(i)
            if p and not p:isDead() then
                Gait.refresh(p, now)
                sendChoice(p, now)
            end
        end
        for p in pairs(mine) do
            if p:isDead() then
                mine[p], owed[p] = nil, nil
            end
        end
    end
    if isClient() and now >= nextOthers then
        nextOthers = now + OTHERS_MS
        applyOthers()
    end
end

local function onServerCommand(module, command, args)
    if module ~= Deadhide.COMMAND or type(args) ~= "table" then
        return
    end
    if command == "gait" then
        Gait.received(args)
    elseif command == "gaits" and type(args.list) == "table" then
        for _, one in pairs(args.list) do
            Gait.received(one)
        end
    end
end

local function onKeyPressed(key)
    if key ~= 0 and key == Gait.key:getValue() then
        Gait.toggle(getSpecificPlayer(0))
    end
end

-- The menu of a worn mask or poncho (also the way for a gamepad).
local function onFillInventory(playerNum, context, items)
    local player = getSpecificPlayer(playerNum)
    if not player or not Gait.able(player) then
        return
    end
    for _, entry in ipairs(items) do
        local item = instanceof(entry, "InventoryItem") and entry or entry.items and entry.items[1]
        if item and Deadhide.PIECES[item:getFullType()] and player:isEquippedClothing(item) then
            context:addOption(getText(Gait.wanted(player) and "ContextMenu_Deadhide_WalkLiving"
                or "ContextMenu_Deadhide_WalkDead"), player, Gait.toggle)
            return
        end
    end
end

Events.OnTick.Add(onTick)
Events.OnServerCommand.Add(onServerCommand)
Events.OnKeyPressed.Add(onKeyPressed)
Events.OnFillInventoryObjectContextMenu.Add(onFillInventory)

return Gait
