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
Deadhide.VERSION = "0.3.0"
Deadhide.PERK_ID = "Deadhide_Mimicry"   -- media/perks.txt

-- The worn pieces and their share of the camouflage: mask and poncho together give all of it, one piece half. A
-- fresh piece (cut from a fresh hide, it rots) counts FreshBonus times its share; a wet piece loses up to RainWeakening
-- of it (Deadhide.pieceShare). The poncho has two items, hood up and hood down (ClothingItemExtra).
Deadhide.PIECES = {
    ["Deadhide.HideMask"] = { slot = "mask", share = 0.5 },
    ["Deadhide.HidePoncho"] = { slot = "poncho", share = 0.5 },
    ["Deadhide.HidePonchoDOWN"] = { slot = "poncho", share = 0.5 },
    ["Deadhide.FreshHideMask"] = { slot = "mask", share = 0.5, fresh = true },
    ["Deadhide.FreshHidePoncho"] = { slot = "poncho", share = 0.5, fresh = true },
    ["Deadhide.FreshHidePonchoDOWN"] = { slot = "poncho", share = 0.5, fresh = true },
}

Deadhide.MADE_AT = "DeadhideMadeAt"      -- modData of a fresh piece: world age (hours) when the server first saw it
Deadhide.SKINNED = "DeadhideSkinned"     -- modData of a corpse already skinned
Deadhide.COMMAND = "Deadhide"            -- module of the mod's client and server commands

-- Defaults of media/sandbox-options.txt, used until the world's options are loaded.
local DEFAULTS = {
    Enabled = true,
    NearTiles0 = 3.0,         -- seen at once closer than this many tiles, at level 0...
    NearTiles10 = 1.2,        -- ... and at level 10
    Hesitation0 = 0.5,        -- seconds a zombie must look at you before it charges, at level 0...
    Hesitation10 = 12.0,      -- ... and at level 10 when the player is not invisible
    InvisibleAt10 = true,     -- at level 10, a whole set makes the player invisible (Deadhide.settings)
    ForgetPerSecond = 0.5,    -- seconds of that look a zombie forgets for each second it does not see you
    SneakFactor = 0.6,        -- crouched, a zombie's look counts this much
    WitnessSeconds = 120,     -- a zombie that saw you give yourself away (run, strike, shoot) remembers you this long
    FreshBonus = 1.3,         -- a fresh piece counts this many times its share
    FreshDays = 2.5,          -- days before a fresh piece falls apart
    FreshSickness = 3.0,      -- a worn fresh piece makes you as sick as this many corpses (0: not at all)
    RainWeakening = 0.5,      -- share a soaked piece loses
    SlipXP = 2.0,             -- Mimicry XP for each zombie that hesitates before you (at most SlipXPPerHour per hour)
    SlipXPPerHour = 60.0,
    LedgerLoot = 1.0,         -- multiplies the chance of finding the ledger in the world (0: never)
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
-- How wet a worn piece is, 0 to 1: its own wetness (the game soaks clothes in the rain), or the rain falling on the
-- wearer right now when outside. In multiplayer a game may not know the wetness of another player's clothes; the rain
-- it knows, so the camouflage weakens the same way in every game while it rains.
function Deadhide.wetness(item, player)
    local wet = 0
    if item and instanceof(item, "Clothing") then
        local ok, w = pcall(function() return item:getWetness() end)
        if ok and type(w) == "number" then
            wet = w / 100
        end
    end
    local square = player and player:getCurrentSquare()
    if square and square:isOutside() then
        local climate = getClimateManager and getClimateManager()
        local rain = climate and climate:getRainIntensity() or 0
        if rain > wet then
            wet = rain
        end
    end
    return math.max(0, math.min(1, wet))
end

-- The share of one worn item in the camouflage (0 if it is not a piece of the mod).
function Deadhide.pieceShare(item, player)
    local piece = item and Deadhide.PIECES[item:getFullType()]
    if not piece then
        return 0
    end
    local share = piece.share
    if piece.fresh then
        share = share * Deadhide.option("FreshBonus")
    end
    return share * (1 - Deadhide.option("RainWeakening") * Deadhide.wetness(item, player))
end

-- 0 (nothing worn) to FreshBonus (fresh mask and fresh poncho, dry): the shares of one mask and one poncho (the best
-- of each if several are worn), at most 1 for tanned pieces.
function Deadhide.power(player)
    local worn = player and player:getWornItems()
    if not worn then
        return 0
    end
    local best = {}
    for i = 0, worn:size() - 1 do
        local item = worn:get(i):getItem()
        local piece = item and Deadhide.PIECES[item:getFullType()]
        if piece then
            local share = Deadhide.pieceShare(item, player)
            if share > (best[piece.slot] or 0) then
                best[piece.slot] = share
            end
        end
    end
    local power = 0
    for _, share in pairs(best) do
        power = power + share
    end
    return math.min(math.max(1, Deadhide.option("FreshBonus")), power)
end

-- ---------------------------------------------------------------- level 10: invisible
-- At level 10 a whole set (a mask and a poncho, each in fair condition) dry enough makes the player invisible to the
-- zombies: a zombie that sees the player hesitates for good, even next to him. Running still gives the player away,
-- and the zombie the player hits still turns on him (Deadhide_Camo.lua).
Deadhide.INVISIBLE_POWER = 0.75       -- the set's power it needs, rain counted (pieces at most half wet by default)
Deadhide.INVISIBLE_CONDITION = 0.3    -- the condition each piece needs, as a share of its maximum
Deadhide.NEVER = 1e9                  -- the hesitation of an invisible player, in seconds

local function conditionShare(item)
    local ok, c, m = pcall(function() return item:getCondition(), item:getConditionMax() end)
    if not ok or type(c) ~= "number" or type(m) ~= "number" or m <= 0 then
        return 1
    end
    return c / m
end

-- True if the player wears a mask and a poncho of the mod, each in fair condition (INVISIBLE_CONDITION).
function Deadhide.wholeSet(player)
    local worn = player and player:getWornItems()
    if not worn then
        return false
    end
    local fair = {}
    for i = 0, worn:size() - 1 do
        local item = worn:get(i):getItem()
        local piece = item and Deadhide.PIECES[item:getFullType()]
        if piece and conditionShare(item) >= Deadhide.INVISIBLE_CONDITION then
            fair[piece.slot] = true
        end
    end
    return fair.mask == true and fair.poncho == true
end

-- What a camouflaged player gets, or nil if the player is not camouflaged (or the mod is off):
--   near2       squared distance under which a zombie sees the player at once (no hesitation)
--   hesitation  seconds a zombie must look at the player before it charges (NEVER when invisible)
--   lookCap     the most look a zombie keeps: one and a half times the hesitation; 0 when invisible (a zombie that
--               cannot see the player gathers nothing, so losing the set starts its look from zero)
--   invisible   true at level 10 with a whole, dry enough set (see above)
-- The level moves both from their level-0 value to their level-10 value; one piece instead of two halves the
-- hesitation and puts the "seen at once" distance halfway back to its level-0 value. Fresh pieces (power above 1)
-- lengthen the hesitation and shorten that distance further (never under half a tile).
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
    near = math.max(0.5, near + (near0 - near) * (1 - power))
    local hesitation = (hes0 + (hes10 - hes0) * k) * power
    local s = { power = power, level = level, near = near, near2 = near * near, hesitation = hesitation,
        lookCap = hesitation * 1.5, invisible = false }
    if level >= 10 and Deadhide.option("InvisibleAt10") ~= false and power >= Deadhide.INVISIBLE_POWER
            and Deadhide.wholeSet(player) then
        s.invisible = true
        s.hesitation = Deadhide.NEVER
        s.lookCap = 0
        s.near, s.near2 = 0, -1   -- never "seen at once", even next to the player
    end
    return s
end

-- ---------------------------------------------------------------- corpses and fresh pieces
-- A zombie's corpse that can be skinned: not an animal, not a skeleton, not a zombie playing dead, not done before.
function Deadhide.canSkin(corpse)
    if corpse == nil or not instanceof(corpse, "IsoDeadBody") then
        return false
    end
    if corpse:isAnimal() or corpse:isSkeleton() or corpse:isFakeDead() or not corpse:isZombie() then
        return false
    end
    return not Deadhide.isSkinned(corpse)
end

function Deadhide.isSkinned(corpse)
    local md = corpse and corpse:getModData()
    return md ~= nil and md[Deadhide.SKINNED] == true
end

-- How much of a fresh piece's life is left, 1 (just made) to 0 (falls apart); 1 for a piece not dated yet.
function Deadhide.freshLeft(item, now)
    local made = item and item:getModData()[Deadhide.MADE_AT]
    if type(made) ~= "number" then
        return 1
    end
    local hours = Deadhide.option("FreshDays") * 24
    if hours <= 0 then
        return 0
    end
    return math.max(0, math.min(1, 1 - (now - made) / hours))
end

function Deadhide.isFresh(item)
    local piece = item and Deadhide.PIECES[item:getFullType()]
    return piece ~= nil and piece.fresh == true
end

return Deadhide
