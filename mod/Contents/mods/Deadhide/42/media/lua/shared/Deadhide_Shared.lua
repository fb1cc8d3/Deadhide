-- Deadhide: what every game shares (lua/shared is loaded first, everywhere).
-- Other files of the mod get this table with: local Deadhide = require "Deadhide_Shared"
--
-- How zombies see a player in Build 42 (42.22.2; IsoZombie.spottedNew, the game's "new stealth" logic): light, angle,
-- floor, movement, crouching (Sneaking), the Inconspicuous and Conspicuous traits, cars and cover. No clothing, blood
-- or smell counts, and Lua cannot change that sum. So the camouflage works after the fact: a zombie that has just
-- spotted a camouflaged player "hesitates" (its target is dropped) until it has looked at the player long enough;
-- see Deadhide_Camo.lua (lua/client) for the how and why.
local Deadhide = {}

Deadhide.MOD_ID = "Deadhide"
Deadhide.VERSION = "0.0.1"
Deadhide.PERK_ID = "Deadhide_Mimicry"   -- media/perks.txt

-- The worn pieces and their share of the camouflage: mask and poncho together give all of it, one piece half.
Deadhide.PIECES = {
    ["Deadhide.HideMask"] = 0.5,
    ["Deadhide.HidePoncho"] = 0.5,
}

-- Defaults of media/sandbox-options.txt, used until the world's options are loaded.
local DEFAULTS = {
    Enabled = true,
    NearTiles0 = 3.0,         -- seen at once closer than this many tiles, at level 0...
    NearTiles10 = 1.2,        -- ... and at level 10
    Hesitation0 = 0.5,        -- seconds a zombie must look at you before it charges, at level 0...
    Hesitation10 = 6.0,       -- ... and at level 10
    ForgetPerSecond = 0.5,    -- seconds of that look a zombie forgets for each second it does not see you
    SneakFactor = 0.6,        -- crouched, a zombie's look counts this much
    WitnessSeconds = 120,     -- a zombie that saw you give yourself away (run, strike, shoot) remembers you this long
}
Deadhide.DEFAULTS = DEFAULTS

function Deadhide.option(name)
    local options = SandboxVars and SandboxVars.Deadhide
    local value = options and options[name]
    if value == nil then
        return DEFAULTS[name]
    end
    return value
end

-- ---------------------------------------------------------------- the skill
local perkCache = nil

-- The game's perk object, or nil if media/perks.txt was not read. Perks.FromString gives Perks.MAX for an unknown
-- name (static method: Perks.FromString(...), never Perks:FromString(...)).
function Deadhide.perk()
    if perkCache == nil then
        local ok, p = pcall(function() return Perks.FromString(Deadhide.PERK_ID) end)
        if ok and p ~= nil and p ~= Perks.MAX then
            perkCache = p
        else
            perkCache = false
            print("[Deadhide] skill " .. Deadhide.PERK_ID .. " not found (media/perks.txt): camouflage at level 0")
        end
    end
    return perkCache or nil
end

-- Level 0 to 10. In a multiplayer game it is the copy the server sends to its own player once a second: a mod's
-- skill is not sent to the other players' games (only Sneaking, Strength and Fitness are).
function Deadhide.level(player)
    local p = Deadhide.perk()
    if not p or not player then
        return 0
    end
    local ok, level = pcall(function() return player:getPerkLevel(p) end)
    if not ok or type(level) ~= "number" then
        return 0
    end
    return math.max(0, math.min(10, level))
end

-- ---------------------------------------------------------------- the camouflage of a player
-- 0 (nothing worn) to 1 (mask and poncho): the sum of the worn pieces' shares.
function Deadhide.power(player)
    local worn = player and player:getWornItems()
    if not worn then
        return 0
    end
    local power = 0
    for i = 0, worn:size() - 1 do
        local item = worn:get(i):getItem()
        local share = item and Deadhide.PIECES[item:getFullType()]
        if share then
            power = power + share
        end
    end
    return math.min(1, power)
end

-- What a camouflaged player gets, or nil if the player is not camouflaged (or the mod is off):
--   near2       squared distance under which a zombie sees the player at once (no hesitation)
--   hesitation  seconds a zombie must look at the player before it charges
-- The level moves both from their level-0 value to their level-10 value; one piece instead of two halves the
-- hesitation and puts the "seen at once" distance halfway back to its level-0 value.
function Deadhide.settings(player)
    if Deadhide.option("Enabled") == false then
        return nil
    end
    local power = Deadhide.power(player)
    if power <= 0 then
        return nil
    end
    local level = Deadhide.level(player)
    local k = level / 10
    local near0, near10 = Deadhide.option("NearTiles0"), Deadhide.option("NearTiles10")
    local hes0, hes10 = Deadhide.option("Hesitation0"), Deadhide.option("Hesitation10")
    local near = near0 + (near10 - near0) * k
    near = near + (near0 - near) * (1 - power)
    local hesitation = (hes0 + (hes10 - hes0) * k) * power
    return { power = power, level = level, near = near, near2 = near * near, hesitation = hesitation }
end

return Deadhide
