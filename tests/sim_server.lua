-- Deadhide: offline tests of the server side (lua/server/Deadhide_Server.lua) and of the shared corpse rules, without
-- the game.
--
--     lua tests/sim_server.lua        (from the repository folder; any Lua 5.1 to 5.5)
--
-- Fake players, inventories, items and clock stand in for the game: single player (isServer false) and a dedicated
-- server (isServer true), where every change must also be sent to the player's game.

local ROOT = (arg and arg[0] or "tests/sim_server.lua"):gsub("tests/sim_server%.lua$", "")
local LUA = ROOT .. "mod/Contents/mods/Deadhide/42/media/lua/"

local pass, fail = 0, 0
local function check(name, ok, detail)
    if ok then
        pass = pass + 1
        print("PASS " .. name)
    else
        fail = fail + 1
        print("FAIL " .. name .. (detail and (" -- " .. tostring(detail)) or ""))
    end
end

local function list(t)
    return { size = function() return #t end, get = function(_, i) return t[i + 1] end }
end

-- ------------------------------------------------------------------ fake game objects
local PERK = { name = "Deadhide_Mimicry" }
local MAX = { name = "MAX" }

local function item(fullType, opts)
    opts = opts or {}
    local it = { fullType = fullType, md = {}, condition = opts.condition or 10, conditionMax = opts.conditionMax or 10 }
    function it.getFullType() return it.fullType end
    function it.getModData() return it.md end
    function it.getCondition() return it.condition end
    function it.getConditionMax() return it.conditionMax end
    function it.setCondition(_, c) it.condition = c end
    function it.getDisplayName() return it.fullType end
    function it.getBodyLocation() return "loc:" .. it.fullType end
    function it.getContainer() return it.container end
    return it
end

local function player(name, items, worn)
    local p = { name = name, items = {}, worn = {}, xp = 0, dead = false }
    local inv = {}
    function inv.getAllEvalRecurse(_, f)
        local out = {}
        for _, it in ipairs(p.items) do if f(it) then table.insert(out, it) end end
        return list(out)
    end
    function inv.DoRemoveItem(_, it)
        for i, x in ipairs(p.items) do if x == it then table.remove(p.items, i); break end end
        it.container = nil
    end
    p.inv = inv
    for _, it in ipairs(items or {}) do it.container = inv; table.insert(p.items, it) end
    for _, it in ipairs(worn or {}) do p.worn[it] = true end
    function p.getInventory() return inv end
    function p.isDead() return p.dead end
    function p.getUsername() return p.name end
    function p.isEquippedClothing(_, it) return p.worn[it] == true end
    function p.removeWornItem(_, it) p.worn[it] = nil end
    function p.getWornItems()
        local list2 = {}
        for it in pairs(p.worn) do table.insert(list2, { getItem = function() return it end }) end
        return list(list2)
    end
    p.sick, p.defense = 0, 0
    local stats = {}
    function stats.get(_, stat) assert(stat == "FOOD_SICKNESS"); return p.sick end
    function stats.add(_, stat, v) assert(stat == "FOOD_SICKNESS"); p.sick = math.min(100, p.sick + v); return true end
    function p.getStats() return stats end
    function p.getCorpseSicknessDefense() return p.defense end
    return p
end

local function newServer(side, sandbox)
    local g = { side = side, hours = 100, ms = 1000000, handlers = {}, sent = {}, halo = {}, xp = {}, players = {} }
    local env = setmetatable({}, { __index = _G })
    env.SandboxVars = { Deadhide = sandbox or {} }
    env.Perks = { MAX = MAX, FromString = function(id) if id == PERK.name then return PERK end return MAX end }
    env.Events = setmetatable({}, { __index = function(t, k)
        local e = { Add = function(f) g.handlers[k] = g.handlers[k] or {}; table.insert(g.handlers[k], f) end }
        rawset(t, k, e)
        return e
    end })
    env.isClient = function() return false end
    env.isServer = function() return side == "server" end
    env.getGameTime = function() return { getWorldAgeHours = function() return g.hours end } end
    env.getTimestampMs = function() return g.ms end   -- real-time clock (the 2 s limit of the slip messages)
    env.getOnlinePlayers = function() return list(g.players) end
    env.IsoPlayer = { getPlayers = function() return list(g.players) end }
    env.instanceof = function(o, cls) return type(o) == "table" and o.class == cls end
    env.getText = function(key, arg) return key .. (arg and (":" .. tostring(arg)) or "") end
    env.HaloTextHelper = { addBadText = function(p, text) table.insert(g.halo, { p = p, text = text }) end }
    env.getItemNameFromFullType = function(fullType) return "name of " .. fullType end
    local function sent(kind) return function(...) table.insert(g.sent, { kind = kind, args = { ... } }) end end
    env.sendServerCommand = sent("command")
    env.syncItemModData = sent("modData")
    env.syncItemFields = sent("fields")
    env.sendClothing = sent("clothing")
    env.sendRemoveItemFromContainer = sent("remove")
    env.CharacterStat = { FOOD_SICKNESS = "FOOD_SICKNESS" }
    env.syncVisuals = sent("visuals")
    env.addXp = function(p, perk, amount) table.insert(g.xp, { p = p, perk = perk, amount = amount }) end
    env.print = function() end
    local loaded = {}
    env.require = function(name)
        if loaded[name] == nil then
            local path
            for _, dir in ipairs({ "shared/", "server/" }) do
                local f = io.open(LUA .. dir .. name .. ".lua", "r")
                if f then f:close(); path = LUA .. dir .. name .. ".lua"; break end
            end
            assert(path, "no file for require " .. name)
            local chunk = assert(loadfile(path))
            if setfenv then setfenv(chunk, env) else chunk = assert(loadfile(path, "t", env)) end
            loaded[name] = chunk() or true
        end
        return loaded[name]
    end
    g.Deadhide = env.require("Deadhide_Shared")
    g.Server = env.require("Deadhide_Server")
    g.env = env
    return g
end

local function tick(g)
    for _, f in ipairs(g.handlers.EveryTenMinutes or {}) do f() end
end

local function minute(g)
    for _, f in ipairs(g.handlers.EveryOneMinute or {}) do f() end
end

local function count(g, kind)
    local n = 0
    for _, s in ipairs(g.sent) do if s.kind == kind then n = n + 1 end end
    return n
end

local function totalXp(g, p)
    local n = 0
    for _, x in ipairs(g.xp) do if x.p == p then n = n + x.amount end end
    return n
end

-- ------------------------------------------------------------------ fresh pieces rot
for _, side in ipairs({ "solo", "server" }) do
    local g = newServer(side)
    local mask = item("Deadhide.FreshHideMask")
    local poncho = item("Deadhide.FreshHidePoncho")
    local tanned = item("Deadhide.HideMask")
    local p = player("alice", { mask, poncho, tanned }, { mask })
    g.players = { p }
    tick(g)
    check(side .. ": a fresh piece is dated the first time", mask.md.DeadhideMadeAt == 100, mask.md.DeadhideMadeAt)
    check(side .. ": a tanned piece is not dated", tanned.md.DeadhideMadeAt == nil)
    if side == "server" then
        check("server: the dates are sent to the player's game", count(g, "modData") == 2, count(g, "modData"))
    else
        check("solo: nothing is sent", #g.sent == 0, #g.sent)
    end
    g.hours = 100 + 30   -- 30 h of 60 (FreshDays 2.5)
    tick(g)
    check(side .. ": half its life gone, half its condition", mask.condition == 5, mask.condition)
    if side == "server" then
        check("server: the condition is sent", count(g, "fields") == 2, count(g, "fields"))
    end
    g.hours = 100 + 60
    tick(g)
    check(side .. ": rotted away after 2.5 days", #p.items == 1 and p.items[1] == tanned, #p.items)
    check(side .. ": no longer worn", p.worn[mask] == nil)
    if side == "server" then
        check("server: the worn piece is taken off in every game", count(g, "clothing") == 1, count(g, "clothing"))
        check("server: both removals are sent", count(g, "remove") == 2, count(g, "remove"))
        check("server: the player is told (2 messages)", count(g, "command") == 2, count(g, "command"))
        local typed = 0
        for _, e in ipairs(g.sent) do
            local a = e.kind == "command" and e.args[4]
            if a and type(a.item) == "string" and a.item:find("^Deadhide%.") and a.arg == nil then
                typed = typed + 1
            end
        end
        -- a dedicated server has no translations of mods: the player's game names the item
        check("server: the messages carry the item's full type, not its name", typed == 2, typed)
    else
        check("solo: the player is told (2 halo texts)", #g.halo == 2, #g.halo)
        check("solo: the halo text names the item", #g.halo > 0 and g.halo[1].text:find("name of Deadhide.", 1, true) ~= nil,
            g.halo[1] and g.halo[1].text)
    end
end

-- a piece the server sees late starts its life then
do
    local g = newServer("solo", { FreshDays = 1 })
    local mask = item("Deadhide.FreshHideMask")
    local p = player("bob", { mask })
    g.players = { p }
    g.hours = 500
    tick(g)
    check("late piece: dated when first seen", mask.md.DeadhideMadeAt == 500 and mask.condition == 10, mask.condition)
    g.hours = 512
    tick(g)
    check("late piece: FreshDays 1, half gone after 12 h", mask.condition == 5, mask.condition)
end

-- a dead player is skipped
do
    local g = newServer("solo")
    local mask = item("Deadhide.FreshHideMask")
    local p = player("carl", { mask })
    p.dead = true
    g.players = { p }
    tick(g)
    check("dead player: nothing touched", mask.md.DeadhideMadeAt == nil)
end

-- ------------------------------------------------------------------ corpse sickness of worn fresh pieces
do
    local g = newServer("server")
    local mask, poncho = item("Deadhide.FreshHideMask"), item("Deadhide.FreshHidePoncho")
    local p = player("fay", { mask, poncho }, { mask, poncho })
    g.players = { p }
    local perMinute = g.Server.sicknessPerMinute(2)
    check("sickness: 2 pieces x 3 corpses, normal impact: about 0.113 a minute", math.abs(perMinute - 0.1134) < 1e-3, perMinute)
    for _ = 1, 60 do minute(g) end
    check("sickness: after an hour, about 6.8", math.abs(p.sick - 6.8) < 0.1, p.sick)
    -- the game takes 0.27 off each minute when no corpse is around: the next dose gives it back
    local before = p.sick
    p.sick = p.sick - 0.27
    minute(g)
    check("sickness: the game's decrease is given back", math.abs(p.sick - (before + perMinute)) < 1e-6, p.sick - before)
    -- a medicine that takes much more off is not undone (only up to 1.5 x the game's decrease)
    before = p.sick
    p.sick = p.sick - 5
    minute(g)
    check("sickness: a bigger drop is not undone", math.abs(p.sick - (before - 5 + 0.405 + perMinute)) < 1e-6, p.sick)
    -- a mask that protects from corpses
    p.defense = 100
    before = p.sick
    minute(g)
    check("sickness: a gas mask protects", p.sick == before, p.sick - before)
    p.defense = 0
    -- tanned pieces and nothing worn: no dose
    local g2 = newServer("solo")
    local tanned = item("Deadhide.HideMask")
    local p2 = player("gus", { tanned }, { tanned })
    g2.players = { p2 }
    for _ = 1, 10 do minute(g2) end
    check("sickness: tanned pieces give none", p2.sick == 0, p2.sick)
    -- options: off, and the game's corpse option
    local g3 = newServer("solo", { FreshSickness = 0 })
    local p3 = player("hal", { item("Deadhide.FreshHideMask") })
    p3.worn[p3.items[1]] = true
    g3.players = { p3 }
    for _ = 1, 10 do minute(g3) end
    check("sickness: option 0 gives none", p3.sick == 0, p3.sick)
    local g4 = newServer("solo")
    g4.env.SandboxVars.DecayingCorpseHealthImpact = 1
    local p4 = player("ivy", { item("Deadhide.FreshHideMask") })
    p4.worn[p4.items[1]] = true
    g4.players = { p4 }
    for _ = 1, 10 do minute(g4) end
    check("sickness: none with the game's corpse impact off", p4.sick == 0, p4.sick)
    g4.env.SandboxVars.DecayingCorpseHealthImpact = 5
    check("sickness: insane impact, 1 piece: 0.81 a minute", math.abs(g4.Server.sicknessPerMinute(1) - 0.81) < 1e-6,
        g4.Server.sicknessPerMinute(1))
end

-- ------------------------------------------------------------------ Mimicry XP for hesitations
do
    local g = newServer("server")
    local p = player("dana")
    g.players = { p }
    local function command(n, gap)
        g.ms = g.ms + (gap or 3000)   -- an honest game reports every 3 s (SLIP_FLUSH_MS)
        for _, f in ipairs(g.handlers.OnClientCommand) do f("Deadhide", "slip", p, { n = n }) end
    end
    command(3)
    check("slip: 3 hesitations, 6 XP", totalXp(g, p) == 6, totalXp(g, p))
    check("slip: the mod's skill", g.xp[1] and g.xp[1].perk == PERK)
    command(1000)
    check("slip: a message counts 10 at most", totalXp(g, p) == 26, totalXp(g, p))
    for _ = 1, 10 do command(10) end
    check("slip: capped at 60 XP per in-game hour", totalXp(g, p) == 60, totalXp(g, p))
    g.hours = g.hours + 1
    command(2)
    check("slip: the next hour counts again", totalXp(g, p) == 64, totalXp(g, p))
    command(-5)
    g.ms = g.ms + 3000
    for _, f in ipairs(g.handlers.OnClientCommand) do f("Deadhide", "slip", p, "junk") end
    g.ms = g.ms + 3000
    for _, f in ipairs(g.handlers.OnClientCommand) do f("Other", "slip", p, { n = 5 }) end
    check("slip: negative, junk or another module give nothing", totalXp(g, p) == 64, totalXp(g, p))
    g.hours = g.hours + 1
    command(1)
    check("slip: a message 3 s after the last one counts", totalXp(g, p) == 66, totalXp(g, p))
    command(5, 1500)
    check("slip: a message 1.5 s after the last one is refused", totalXp(g, p) == 66, totalXp(g, p))
    for _ = 1, 4 do command(10, 100) end
    check("slip: still refused 1.9 s after the last accepted one", totalXp(g, p) == 66, totalXp(g, p))
    command(2, 100)
    check("slip: 2 s after the last accepted one counts again", totalXp(g, p) == 70, totalXp(g, p))
    for _ = 1, 30 do command(10, 100) end
    check("slip: a loop of 30 messages in 3 s counts once", totalXp(g, p) == 90, totalXp(g, p))
    local q = player("finn")
    g.players = { p, q }
    for _, f in ipairs(g.handlers.OnClientCommand) do f("Deadhide", "slip", q, { n = 1 }) end
    check("slip: the limit is per player", totalXp(g, q) == 2, totalXp(g, q))
    local g2 = newServer("server", { SlipXP = 0 })
    local p2 = player("eve")
    for _, f in ipairs(g2.handlers.OnClientCommand) do f("Deadhide", "slip", p2, { n = 5 }) end
    check("slip: SlipXP 0 gives nothing", totalXp(g2, p2) == 0, totalXp(g2, p2))
end

-- ------------------------------------------------------------------ corpses
do
    local g = newServer("solo")
    local D = g.Deadhide
    local function corpse(o)
        o = o or {}
        local c = { class = "IsoDeadBody", md = {} }
        function c.isAnimal() return o.animal == true end
        function c.isSkeleton() return o.skeleton == true end
        function c.isFakeDead() return o.fake == true end
        function c.isZombie() return o.zombie ~= false end
        function c.getModData() return c.md end
        return c
    end
    check("corpse: a zombie's can be skinned", D.canSkin(corpse()))
    check("corpse: an animal's cannot", not D.canSkin(corpse({ animal = true })))
    check("corpse: a skeleton cannot", not D.canSkin(corpse({ skeleton = true })))
    check("corpse: a zombie playing dead cannot", not D.canSkin(corpse({ fake = true })))
    check("corpse: a player's cannot", not D.canSkin(corpse({ zombie = false })))
    local c = corpse()
    c.md.DeadhideSkinned = true
    check("corpse: not twice", not D.canSkin(c))
    check("corpse: not a corpse", not D.canSkin({ class = "IsoZombie" }) and not D.canSkin(nil))
end

print(string.format("\n%d PASS, %d FAIL", pass, fail))
if fail > 0 then os.exit(1) end
