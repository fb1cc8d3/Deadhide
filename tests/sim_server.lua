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
    function p.getModData() p.md = p.md or {}; return p.md end
    function p.isEquippedClothing(_, it) return p.worn[it] == true end
    function p.removeWornItem(_, it) p.worn[it] = nil end
    function p.isPrimaryHandItem(_, it) return p.primary == it end
    function p.isSecondaryHandItem(_, it) return p.secondary == it end
    function p.removeFromHands(_, it)
        assert(it.container ~= nil, "removeFromHands after the item left the inventory")
        if p.primary == it then p.primary = nil end
        if p.secondary == it then p.secondary = nil end
        return true
    end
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
    p.level, p.boost, p.reader, p.id = 0, 2, false, 0   -- a tanner's head start unless a test says so
    function p.getPerkLevel(_, perk) assert(perk == PERK); return p.level end
    function p.getXp() return { getPerkBoost = function(_, perk) assert(perk == PERK); return p.boost end } end
    function p.isRecipeActuallyKnown(_, name) return p.reader and name == "Deadhide_CutFreshHideMask" end
    function p.getOnlineID() return p.id end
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
    env.getGameTime = function()
        return { getWorldAgeHours = function() return g.hours end, getMinutesPerDay = function() return g.day or 90 end }
    end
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
    env.sendEquip = sent("equip")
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

-- One in-game minute: the clock moves, then the game calls EveryOneMinute (skip: the clock moves, no call, as on a
-- server whose time runs fast).
local function minute(g, skip)
    g.hours = g.hours + 1 / 60
    if skip then return end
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

-- a piece held in the hands leaves them when it falls apart (0.3.3: it stayed in the player's hands on the server)
for _, side in ipairs({ "solo", "server" }) do
    local g = newServer(side)
    local mask, poncho = item("Deadhide.FreshHideMask"), item("Deadhide.FreshHidePoncho")
    local axe = item("Base.Axe")
    local p = player("dora", { mask, poncho, axe })
    p.primary, p.secondary = axe, mask
    g.players = { p }
    tick(g)
    g.hours = 100 + 60
    tick(g)
    check(side .. ": a held piece that falls apart leaves the hands", p.secondary == nil and #p.items == 1, #p.items)
    check(side .. ": the other hand keeps its item", p.primary == axe)
    check(side .. ": the hands are sent once, by the server only", count(g, "equip") == (side == "server" and 1 or 0),
        count(g, "equip"))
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
    local gOff = newServer("solo", { Enabled = false })   -- 0.4.0: "the pieces are only clothes"
    local pOff = player("gail", { item("Deadhide.FreshHideMask") })
    pOff.worn[pOff.items[1]] = true
    gOff.players = { pOff }
    for _ = 1, 10 do minute(gOff) end
    check("sickness: none with the camouflage switched off", pOff.sick == 0, pOff.sick)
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

-- 0.4.1: the length of the day. The game takes 0.072 a second off, whatever the day (0.0015 x 48), so 0.27 a minute with
-- a day of 1 h 30 and 4.32 with a day in real time; a fresh piece adds the same in a second for every day.
do
    for _, day in ipairs({ 15, 60, 90, 180, 240, 1440 }) do
        local g = newServer("server")
        g.day = day
        local p = player("lou", { item("Deadhide.FreshHideMask") })
        p.worn[p.items[1]] = true
        g.players = { p }
        local seconds = day * 60 / 1440
        for _ = 1, 20 do
            p.sick = math.max(0, p.sick - 0.072 * seconds)   -- no corpse around
            minute(g)
        end
        local expected = 20 * seconds * 0.0567 / 3.75
        check("sickness: a day of " .. day .. " minutes, 20 in-game minutes", math.abs(p.sick - expected) < 1e-6,
            p.sick .. " instead of " .. expected)
    end
end

-- 0.3.2: a fast server skips calls of EveryOneMinute; the doses count the minutes since the last one
do
    local g = newServer("server")
    local mask = item("Deadhide.FreshHideMask")
    local p = player("kim", { mask }, { mask })
    g.players = { p }
    local perMinute = g.Server.sicknessPerMinute(1)
    -- an hour with one call in three skipped, the game taking 0.27 off each minute (no corpse around)
    for i = 1, 60 do
        p.sick = math.max(0, p.sick - g.Server.gameDecay())
        minute(g, i % 3 == 0 and i < 60)
    end
    check("skipped minutes: an hour gives 60 minutes of sickness", math.abs(p.sick - 60 * perMinute) < 1e-6,
        p.sick - 60 * perMinute)
    -- a long stall counts 10 minutes at most
    local before = p.sick
    for _ = 1, 19 do minute(g, true) end
    minute(g)
    check("skipped minutes: 20 minutes without a call count 10", math.abs(p.sick - before - 10 * perMinute) < 1e-6,
        (p.sick - before) / perMinute)
    -- the game's decrease is given back over the minutes skipped, not past them
    for _ = 1, 3 do minute(g) end
    before = p.sick
    p.sick = p.sick - 2 * g.Server.gameDecay()
    minute(g, true)
    minute(g)
    check("skipped minutes: the decrease of 2 minutes is given back", math.abs(p.sick - before - 2 * perMinute) < 1e-6,
        p.sick - before)
    before = p.sick
    p.sick = p.sick - 5
    minute(g, true)
    minute(g)
    check("skipped minutes: no more than 2.5 minutes of the game's decrease",
        math.abs(p.sick - (before - 5 + 2.5 * g.Server.gameDecay() + 2 * perMinute)) < 1e-6, p.sick - before)
    -- a player who leaves and comes back hours later starts from a first dose (one minute, nothing given back)
    p.sick = 3
    minute(g)
    g.players = {}
    minute(g)
    g.hours = g.hours + 5
    p.sick = 0.5
    g.players = { p }
    minute(g)
    check("skipped minutes: back after leaving, one minute and nothing given back",
        math.abs(p.sick - (0.5 + perMinute)) < 1e-6, p.sick)
    -- the same in single player
    local g2 = newServer("solo")
    local m2 = item("Deadhide.FreshHideMask")
    local p2 = player("lou", { m2 }, { m2 })
    g2.players = { p2 }
    for i = 1, 30 do minute(g2, i % 4 == 0 and i < 30) end
    check("skipped minutes: single player, 30 minutes", math.abs(p2.sick - 30 * perMinute) < 1e-6, p2.sick)
end

-- ------------------------------------------------------------------ Mimicry XP for hesitations
do
    local g = newServer("server", { SlipXPPerHour = 60 })
    local p = player("dana")
    g.players = { p }
    local function command(n, gap)
        g.ms = g.ms + (gap or 3000)   -- an honest game reports every 3 s (SLIP_FLUSH_MS)
        for _, f in ipairs(g.handlers.OnClientCommand) do f("Deadhide", "slip", p, { still = n }) end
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
    for _, f in ipairs(g.handlers.OnClientCommand) do f("Other", "slip", p, { still = 5 }) end
    check("slip: negative, junk or another module give nothing", totalXp(g, p) == 64, totalXp(g, p))
    g.hours = g.hours + 1
    command(1)
    check("slip: a message 3 s after the last one counts", totalXp(g, p) == 66, totalXp(g, p))
    -- the server stood still for 9 s: the three reports of that time are read in the same frame
    command(1, 9000)
    command(1, 0)
    command(1, 0)
    check("slip: the reports of a server that stood still all count", totalXp(g, p) == 72, totalXp(g, p))
    g.ms = g.ms + 20000
    for _ = 1, 60 do command(1, 50) end
    check("slip: a loop of 60 messages in 3 s counts six times", totalXp(g, p) == 84, totalXp(g, p))
    for _ = 1, 40 do command(1, 50) end
    check("slip: ... then once every 2 s", totalXp(g, p) == 86, totalXp(g, p))
    local q = player("finn")
    g.players = { p, q }
    for _, f in ipairs(g.handlers.OnClientCommand) do f("Deadhide", "slip", q, { still = 1 }) end
    check("slip: the limit is per player", totalXp(g, q) == 2, totalXp(g, q))
    local g2 = newServer("server", { SlipXP = 0 })
    local p2 = player("eve")
    for _, f in ipairs(g2.handlers.OnClientCommand) do f("Deadhide", "slip", p2, { still = 5 }) end
    check("slip: SlipXP 0 gives nothing", totalXp(g2, p2) == 0, totalXp(g2, p2))
    -- 0.3.2: a player who left is forgotten at the next minute (the limit starts again, no player object kept)
    g.hours = g.hours + 1
    for _ = 1, 8 do command(1, 0) end
    local xp = totalXp(g, p)
    g.players = { q }
    minute(g)
    g.players = { p, q }
    command(1, 0)
    check("slip: a player who left is forgotten the next minute", totalXp(g, p) == xp + 2, totalXp(g, p) - xp)
    for _ = 1, 10 do command(1, 0) end
    check("slip: still limited once back", totalXp(g, p) == xp + 10, totalXp(g, p) - xp)
    -- 0.4.1: the server's clock is set back an hour (g.ms), with the messages already ahead of it
    g.hours, xp = g.hours + 1, totalXp(g, p)
    g.ms = g.ms - 3600000
    for _ = 1, 5 do command(1) end
    check("slip: the server's clock set back an hour, the XP still comes", totalXp(g, p) >= xp + 8, totalXp(g, p) - xp)
end

-- 0.4.0: the ledger is not written over a notebook the player wrote in (OnTest sees each item of the recipe)
do
    local env = setmetatable({ require = function() return {} end, isServer = function() return true end,
        Events = { OnTick = { Add = function() end } }, instanceof = function(o, c) return o.class == c end },
        { __index = _G })
    local chunk
    if setfenv then chunk = setfenv(assert(loadfile(LUA .. "shared/Deadhide_Recipes.lua")), env)
    else chunk = assert(loadfile(LUA .. "shared/Deadhide_Recipes.lua", "t", env)) end
    local test = chunk().isBlank
    local function book(empty)
        return { class = "Literature", canBeWrite = function() return true end, isEmptyPages = function() return empty end }
    end
    check("ledger: a blank notebook will do", test(book(true), nil) == true)
    check("ledger: a notebook with something written is left alone", test(book(false), nil) == false)
    check("ledger: the pen is not looked at", test({ class = "DrainableComboItem" }, nil) == true)
    local f = assert(io.open(LUA .. "../scripts/Deadhide_Recipes.txt")); local text = f:read("*a"); f:close()
    local block = text:match("craftRecipe Deadhide_WriteTannersLedger(.-)outputs")
    check("ledger: the recipe asks", block and block:find("OnTest = DeadhideRecipe.isBlank,", 1, true) ~= nil)
end

-- 0.4.2: read once, the ledger says "Reread" and its mood effects do not come again: the game knows a text by the title that
-- this function writes on it (ISReadABook). Its 85 recipe magazines all name it.
do
    local f = assert(io.open(LUA .. "../scripts/Deadhide_Items.txt")); local text = f:read("*a"); f:close()
    local book = text:match("item TannersLedger%s*(%b{})") or ""
    check("ledger: titled like the game's recipe magazines", book:find("OnCreate = ItemCodeOnCreate.onCreateRecipeMagazine,", 1, true) ~= nil)
    local down = text:match("item FreshHidePonchoDOWN%s*(%b{})") or ""
    check("fresh poncho, hood down: half of the neck's protection, like the tanned one", down:find("NeckProtectionModifier = 0.5,", 1, true) ~= nil)
end

-- 0.4.0: a book gives short names, and the game looks for them in module Base only. The two station recipes keep their
-- module and their text: the game cancels a hide that is tanning or drying when its recipe has changed.
do
    local f = assert(io.open(LUA .. "../scripts/Deadhide_Recipes.txt")); local text = f:read("*a"); f:close()
    local where, module = {}, nil
    for line in text:gmatch("[^\r\n]+") do
        module = line:match("^module (%w+)") or module
        local name = line:match("^%s+craftRecipe ([%w_]+)")
        if name then where[name] = module end
    end
    local station = { Deadhide_TanZombieHide = true, Deadhide_DryZombieHide = true }
    local wrong, n = {}, 0
    for name, m in pairs(where) do
        n = n + 1
        if m ~= (station[name] and "Deadhide" or "Base") then table.insert(wrong, m .. "." .. name) end
    end
    check("recipes: made by hand in Base, the two station recipes in Deadhide", n == 7 and #wrong == 0,
        n .. " " .. table.concat(wrong, " "))

    -- the ledger's "Show Recipes" menu: the game's part lists what it finds in Base, the mod adds the station recipes
    local function shown(book, taught, dark)
        local env = setmetatable({ Events = { OnFillWorldObjectContextMenu = { Add = function() end } } }, { __index = _G })
        env.require = function() return {} end
        env.Translator = { getRecipeName = function(name) return name end }
        env.ISEntityUI = { OpenHandcraftWindow = function() end }
        env.getScriptManager = function()
            return { getCraftRecipe = function(_, full)
                local m, name = full:match("^(%w+)%.(.+)$")
                return where[name] == m and { getIconTexture = function() return "icon" end } or nil
            end }
        end
        local function menu()
            local m = { options = {}, numOptions = 1 }
            function m:addOption(name, target, onSelect, ...)
                local o = { name = name, onSelect = onSelect, args = { ... } }
                self.options[self.numOptions] = o
                self.numOptions = self.numOptions + 1
                return o
            end
            return m
        end
        local sub, context = menu(), menu()
        function context:getSubMenu(id) return id == 7 and sub or nil end
        env.ISInventoryPaneContextMenu = { doRecipeList = function(c, text2, _, recipes, _, more)
            local option = c:addOption(text2)
            if dark then return end
            option.subOption = 7
            assert(more == "more", "the game's own arguments are passed on")
            for i = 0, recipes:size() - 1 do
                if where[recipes:get(i)] == "Base" then sub:addOption(recipes:get(i)) end
            end
        end }
        local path, chunk = LUA .. "client/Deadhide_Menu.lua", nil
        if setfenv then chunk = setfenv(assert(loadfile(path)), env) else chunk = assert(loadfile(path, "t", env)) end
        chunk()
        local recipes = list(taught)
        function recipes.contains(_, name)
            for _, x in ipairs(taught) do if x == name then return true end end
            return false
        end
        env.ISInventoryPaneContextMenu.doRecipeList(context, "Show Recipes", item(book), recipes,
            { isRecipeActuallyKnown = function() return false end }, "more")
        return sub
    end
    local all = {}
    for name in pairs(where) do table.insert(all, name) end
    local sub = shown("Deadhide.TannersLedger", all)
    local last = sub.options[7]
    check("ledger's menu: the seven recipes", sub.numOptions - 1 == 7, sub.numOptions - 1)
    check("ledger's menu: a station recipe opens the crafting window on it", last and last.onSelect ~= nil and
        last.args[4] ~= nil and last.badColor == true and last.iconTexture == "icon")
    check("ledger's menu: nothing in the dark", shown("Deadhide.TannersLedger", all, true).numOptions == 1)
    check("another book's menu: left alone", shown("Base.HerbalistMag", all).numOptions - 1 == 5)
end

-- ------------------------------------------------------------------ 0.4.0: XP by posture, and for a reader
do
    local function given(counts, setup, sandbox)
        local g = newServer("server", sandbox)
        local p = player("hal")
        if setup then setup(p) end
        for _, f in ipairs(g.handlers.OnClientCommand) do f("Deadhide", "slip", p, counts) end
        return totalXp(g, p)
    end
    local function level(n) return function(p) p.level = n end end
    check("posture: walking like the living, half (1 XP)", given({ walk = 1 }) == 1, given({ walk = 1 }))
    check("posture: crouched, 2 XP", given({ crouch = 1 }) == 2)
    check("posture: still, 2 XP", given({ still = 1 }) == 2)
    check("posture: the walk of the dead, 3 XP", given({ shuffle = 1 }, level(3)) == 3)
    check("posture: not before it is learned", given({ shuffle = 1 }, level(2)) == 0)
    check("posture: added up", given({ walk = 2, still = 1, shuffle = 2 }, level(5)) == 10)
    check("posture: 10 zombies a message in all", given({ walk = 8, still = 8, shuffle = 8 }, level(5)) == 12)
    check("posture: an unknown one gives nothing", given({ n = 5, fly = 9 }) == 0)
    check("posture: text or a fraction", given({ still = "2.9" }) == 4, given({ still = "2.9" }))
    check("cap: 40 XP an hour by default", given({ shuffle = 10 }, level(5), { SlipXP = 5 }) == 40)
    local function novice(reader) return function(p) p.boost, p.reader = 0, reader end end
    check("no head start: the same count", given({ still = 1 }, novice(false)) == 2)
    check("no head start, ledger read: twice", given({ still = 1 }, novice(true)) == 4)
    check("no head start, ledger read: twice the cap too", given({ still = 10 }, novice(true), { SlipXP = 5 }) == 80)
    check("a tanner knows the recipes: no bonus", given({ still = 1 }, function(p) p.reader = true end) == 2)
    check("option 1: no bonus", given({ still = 1 }, novice(true), { ReaderBonus = 1 }) == 2)
end

-- ------------------------------------------------------------------ 0.4.0: who walks like the dead
do
    local g = newServer("server")
    local a, b = player("ann"), player("ben")
    a.id, b.id = 4, 7
    g.players = { a, b }
    local function command(name, p, args) for _, f in ipairs(g.handlers.OnClientCommand) do f("Deadhide", name, p, args) end end
    local function last() local m = g.sent[#g.sent]; return m.args end
    command("gait", a, { on = true, style = "2", speed = 0.9 })
    local m = last()
    check("gait: passed on to everyone", m[1] == "Deadhide" and m[2] == "gait" and m[3].id == 4 and m[3].on == true
        and m[3].style == "2" and m[3].speed == 0.9)
    command("gait", a, { on = true, style = "evil", speed = 50 })
    m = last()
    check("gait: an unknown walk and a wild speed are brought back", m[3].style == "1" and m[3].speed == 1.5, m[3].speed)
    command("choice", a, { off = true, told = true })
    check("choice: kept with the player's data", a:getModData().DeadhideNoShuffle == true
        and a:getModData().DeadhideShuffleTold == true)
    command("choice", a, { off = "yes", told = true })
    check("choice: walking like the dead again, junk is no choice", a:getModData().DeadhideNoShuffle == nil)
    command("gait", a, "junk")
    check("gait: junk is a walk like the living", last()[3].on == false)
    command("gait", a, { on = true, style = "1", speed = 1 })
    local n = #g.sent
    command("gaits", b, {})
    check("newcomer: the others forget the id's last walk", g.sent[n + 1].args[2] == "gait"
        and g.sent[n + 1].args[3].id == 7 and g.sent[n + 1].args[3].on == false)
    m = last()
    check("newcomer: told how the others walk", m[1] == b and m[3] == "gaits" and #m[4].list == 1 and m[4].list[1].id == 4)
    command("gaits", a, {})
    check("back after a cut: starts again as one who walks like the living", #last()[4].list == 0, #last()[4].list)
    command("gait", a, { on = true, style = "1", speed = 1 })
    g.players = { b }
    minute(g)
    command("gaits", b, {})
    check("a player who left is forgotten the next minute", #last()[4].list == 0, #last()[4].list)
    -- an id given to somebody else within that minute: the one who has it now walks like the living
    command("gait", a, { on = true, style = "1", speed = 1 })
    local c = player("cat")
    b.id = a.id
    g.players = { b, c }
    command("gaits", b, {})
    command("gaits", c, {})
    check("an id given to a new player at once: not seen walking like the dead", #last()[4].list == 0, #last()[4].list)
    -- 0.4.4: every walk sent has a number that grows, in the list too: the games keep the newest one
    local top, grows = 0, true
    for _, one in ipairs(g.sent) do
        if one.args[2] == "gait" then
            local number = one.args[3].n
            grows = grows and number ~= nil and number > top
            top = number or top
        end
    end
    check("gait: numbers that grow", grows and top > 5, top)
    g.players = { a, b, c }
    command("gait", c, { on = true, style = "3", speed = 1 })
    local told = last()[3].n
    command("gaits", b, {})
    check("gaits: the list keeps the numbers", last()[4].list[1].n == told, last()[4].list[1].n)
end

-- ------------------------------------------------------------------ a fresh piece from an old hide (0.4.2)
do
    local days, now = 2.5, 1000
    local piece = { md = {} }
    function piece:getModData() return self.md end
    local shared = {
        MADE_AT = "DeadhideMadeAt",
        option = function() return days end,
        isFresh = function() return true end,
        ms = function() return 0 end,
    }
    local env = setmetatable({
        require = function() return shared end, isServer = function() return false end,
        instanceof = function() return true end,
        getGameTime = function() return { getWorldAgeHours = function() return now end } end,
    }, { __index = _G })
    assert(loadfile(LUA .. "shared/Deadhide_Recipes.lua", "t", env))()
    local function list(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end
    local function hide(age)
        return { getFullType = function() return "Deadhide.ZombieHide" end, getAge = function() return age end }
    end
    -- the share of its life a piece starts with, cut from hides of these ages (days)
    local function left(...)
        local hides = {}
        for _, age in ipairs({ ... }) do table.insert(hides, hide(age)) end
        env.DeadhideRecipe.onCreateFresh({ getAllConsumedItems = function() return list(hides) end,
            getAllCreatedItems = function() return list({ piece }) end }, nil)
        return 1 - (now - piece.md[shared.MADE_AT]) / (days * 24)
    end
    local function near(a, b) return math.abs(a - b) < 1e-9 end
    check("fresh piece: a new hide gives its whole life", near(left(0), 1), left(0))
    check("fresh piece: the oldest hide counts", near(left(0.5, 1.25), 0.5), left(0.5, 1.25))
    check("fresh piece: a hide about to rot still gives a tenth", near(left(2.6), 0.1) and near(left(2.99), 0.1), left(2.99))
    days = 0.5
    check("fresh piece: also with the shortest life", near(left(1), 0.1), left(1))
    days = 30
    check("fresh piece: a long life is left alone", near(left(2.99), 1 - 2.99 / 30), left(2.99))
end

-- ------------------------------------------------------------------ the server's messages, in split screen
do
    local g = newServer("server")
    local a, b = player("ann", {}), player("bob", { item("Deadhide.FreshHideMask") })
    a.id, b.id = 4, 5
    b.items[1].md[g.Deadhide.MADE_AT] = -100000
    g.Deadhide.Server.rot(b, g.hours)
    local message
    for _, e in ipairs(g.sent) do if e.args[3] == "tell" then message = e.args end end
    check("message: says whose it is", message and message[1] == b and message[4].id == 5)

    local handler, shown = nil, {}
    local env = setmetatable({
        require = function() return g.Deadhide end,
        Events = { OnServerCommand = { Add = function(f) handler = f end } },
        getNumActivePlayers = function() return 2 end,
        getSpecificPlayer = function(i) return ({ [0] = a, b })[i] end,
        getPlayer = function() return a end,
        getItemNameFromFullType = function(t) return t end,
        getText = function(key, arg) return key .. ":" .. tostring(arg) end,
        HaloTextHelper = { addBadText = function(p, text) table.insert(shown, { p, text }) end },
    }, { __index = _G })
    local path = LUA .. "client/Deadhide_Client.lua"
    local file = assert(io.open(path))
    local text = file:read("a")
    file:close()
    assert(load(text, "@" .. path, "t", env))()
    handler("Deadhide", "tell", message and message[4] or {})
    check("message: shown over the second player of a split screen", #shown == 1 and shown[1][1] == b
        and shown[1][2] == "IGUI_Deadhide_FellApart:Deadhide.FreshHideMask", shown[1] and shown[1][2])
    handler("Deadhide", "tell", { key = "K", item = "x" })
    check("message: without an id, over the first player", #shown == 2 and shown[2][1] == a)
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

-- ------------------------------------------------------------------ the skinning action's isValid (0.3.2)
-- In multiplayer the server's complete() marks the corpse before the action ends in the player's game: once started,
-- the player's game must not check the mark again (it would stop the action and empty the queue).
do
    local function setup(side)
        local g = newServer(side == "solo" and "solo" or "server")
        local env = g.env
        env.isClient = function() return side == "client" end
        env.isServer = function() return side == "server" end
        local base = env.require
        env.require = function(name)
            if name == "TimedActions/ISBaseTimedAction" then return true end
            return base(name)
        end
        env.Perks.Butchering = "Butchering"
        env.ISBaseTimedAction = {
            derive = function(self, name) return setmetatable({ Type = name }, { __index = self }) end,
            new = function(self, character) return setmetatable({ character = character }, { __index = self }) end,
            setActionAnim = function() end, perform = function() end, stop = function() end,
            getJobDelta = function(self) return self.delta or 0 end,
        }
        local path = LUA .. "shared/TimedActions/Deadhide_SkinAction.lua"
        local chunk = assert(loadfile(path))
        if setfenv then setfenv(chunk, env) else chunk = assert(loadfile(path, "t", env)) end
        chunk()
        local knife = { id = 7 }
        function knife.getID() return knife.id end
        function knife.setJobType() end
        function knife.setJobDelta() end
        local carried = { [knife] = true }
        local inv = {}
        function inv.containsID(_, id) for it in pairs(carried) do if it.id == id then return true end end return false end
        function inv.contains(_, it) return carried[it] == true end
        function inv.getItemById(_, id) for it in pairs(carried) do if it.id == id then return it end end end
        local ch = {}
        function ch.getInventory() return inv end
        function ch.isTimedActionInstant() return false end
        function ch.getPerkLevel() return 0 end
        function ch.SetVariable() end
        function ch.reportEvent() end
        function ch.playSound() return 0 end
        local corpse = { class = "IsoDeadBody", md = {}, idx = 0 }
        function corpse.isAnimal() return false end
        function corpse.isSkeleton() return false end
        function corpse.isFakeDead() return false end
        function corpse.isZombie() return true end
        function corpse.getModData() return corpse.md end
        function corpse.getStaticMovingObjectIndex() return corpse.idx end
        corpse.sent = 0
        function corpse.transmitModData() corpse.sent = corpse.sent + 1 end
        local a = env.Deadhide_SkinAction:new(ch, corpse, knife)
        return a, corpse, carried, knife
    end
    local a, corpse, carried, knife = setup("client")
    check("action, player's game: valid before it starts", a:isValid())
    corpse.md.DeadhideSkinned = true
    check("action, player's game: a corpse already skinned is refused before it starts", not a:isValid())
    corpse.md.DeadhideSkinned = nil
    a:start()
    a.delta = 0.98
    corpse.md.DeadhideSkinned = true   -- the server's complete() marked it, a moment before the end here
    check("action, player's game: once started, the server's mark does not stop it", a:isValid())
    -- 0.3.3: a mark that comes early is not this action's own (skinned before and moved since, or a faster player)
    a.delta = 0.1
    check("action, player's game: a mark that comes early stops it", not a:isValid())
    a.delta = 0.98
    corpse.idx = -1
    check("action, player's game: a corpse taken away stops it", not a:isValid())
    corpse.idx = 0
    carried[knife] = nil
    check("action, player's game: a blade no longer carried stops it", not a:isValid())
    do
        local b, c2 = setup("server")
        b:serverStart()
        check("action, server: nothing sent again for a corpse not skinned", c2.sent == 0, c2.sent)
        c2.md.DeadhideSkinned = true
        b:serverStart()
        check("action, server: the mark sent again at the start of an action on a skinned corpse", c2.sent == 1, c2.sent)
    end
    do   -- 0.4.0: taken away or burnt at the last moment, after the last isValid()
        local b, c2 = setup("server")
        c2.idx = -1
        check("action, server: a corpse taken away at the last moment gives nothing", b:complete() == false and
            c2.md.DeadhideSkinned == nil)
    end
    for _, side in ipairs({ "server", "solo" }) do
        local b, c2 = setup(side)
        b:start()
        check("action, " .. side .. ": valid once started", b:isValid())
        c2.md.DeadhideSkinned = true
        check("action, " .. side .. ": the mark still stops it (skinned by another player)", not b:isValid())
    end
end

-- 0.4.0: single player, split screen: both characters can have the same name ("Bob"); each one falls sick on his own and
-- has his own XP cap
do
    local g = newServer("solo", {})
    g.players = {}
    for i = 1, 2 do
        local mask = item("Deadhide.FreshHideMask")
        mask.md.DeadhideMadeAt = 100
        g.players[i] = player("Bob", { mask }, { mask })
        g.players[i].level = 5
    end
    for _ = 1, 300 do
        for _, p in ipairs(g.players) do p.sick = math.max(0, p.sick - g.Server.gameDecay()) end
        minute(g)
    end
    check("two players of one name: both are sick from their fresh pieces", g.players[1].sick > 10 and
        math.abs(g.players[1].sick - g.players[2].sick) < 0.01, g.players[1].sick .. ", " .. g.players[2].sick)
    for _, p in ipairs(g.players) do g.Server.slipped(p, { still = 50 }) end
    check("two players of one name: an XP cap each", totalXp(g, g.players[1]) == 40 and totalXp(g, g.players[2]) == 40,
        totalXp(g, g.players[1]) .. ", " .. totalXp(g, g.players[2]))
end

print(string.format("\n%d PASS, %d FAIL", pass, fail))
if fail > 0 then os.exit(1) end
