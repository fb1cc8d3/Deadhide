-- Deadhide: offline simulation of the camouflage, without the game.
--
--     lua tests/sim_deadhide.lua        (from the repository folder; any Lua 5.1 to 5.5)
--
-- Fake players, zombies, clock and events stand in for the game, which does this each frame (42.22.2, IsoZombie):
--   1. each zombie's update: the OnZombieUpdate event (the mod), then the forced sighting of the last player seen
--      while bonusSpotTime lasts (about 15 s; a "useless" zombie has its target and last sighting cleared instead),
--      then its state machine: a zombie with a target at that point ACTS on it (chases it);
--   2. the players' sight checks: a zombie that sees a player (and is not useless) gets it as its target again, with
--      a new bonusSpotTime, and starts walking to it unless it did less than 10 s ago (allowRepathDelay); a useless
--      one is cleared. In a multiplayer game a walking zombie cannot spot a player who is not its target
--      (NetworkZombieManager.canSpotted);
--   3. a walking zombie moves toward the player, target or not (WalkTowardState keeps its path). A walk the
--      sighting asks for starts on the next frame's state machine, after the event (the mod's chance to stop it).
--      pathToCharacter on an idle zombie starts the walk only when the way is clear; a "blocked" zombie needs the
--      path state (changeState(PathFindState)).
-- The scenarios measure how long a zombie looking at a camouflaged player takes to act, and the rules around it.

local ROOT = (arg and arg[0] or "tests/sim_deadhide.lua"):gsub("tests/sim_deadhide%.lua$", "")
local LUA = ROOT .. "mod/Contents/mods/Deadhide/42/media/lua/"
local FPS = 60
local BONUS_SPOT = 15        -- seconds of forced sighting after each sighting (bonusSpotTime 720)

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
local function near(a, b, tol) return a ~= nil and math.abs(a - b) <= tol end

-- ------------------------------------------------------------------ fake game objects
local PERK = { name = "Deadhide_Mimicry" }
local MAX = { name = "MAX" }

local Player = {}
Player.__index = Player
local function player(x, y, opts)
    opts = opts or {}
    return setmetatable({ class = "IsoPlayer", x = x, y = y, worn = opts.worn or {}, level = opts.level or 0,
        running = false, sprinting = false, sneaking = false, isLocal = opts.isLocal ~= false, dead = false,
        outside = opts.outside, wet = opts.wet or 0, cond = opts.cond or {} }, Player)
end
-- worn items: full type names; they are "Clothing" with the player's `wet` (0 to 100) as their wetness, and the
-- condition given for their type in `cond` (out of 10; 10 when not given)
function Player:getWornItems()
    local worn, wet, cond = self.worn, self.wet, self.cond
    return { size = function() return #worn end,
        get = function(_, i)
            local t = worn[i + 1]
            local item = { class = "Clothing", getFullType = function() return t end,
                getWetness = function() return wet end, getCondition = function() return cond[t] or 10 end,
                getConditionMax = function() return 10 end }
            return { getItem = function() return item end }
        end }
end
function Player:getCurrentSquare()
    local outside = self.outside == true
    return { isOutside = function() return outside end }
end
function Player:getPerkLevel(p) if p == PERK then return self.level end return 0 end
function Player:isLocalPlayer() return self.isLocal end
function Player:isRunning() return self.running end
function Player:isSprinting() return self.sprinting end
function Player:isSneaking() return self.sneaking end
function Player:isDead() return self.dead end

local Zombie = {}
Zombie.__index = Zombie
local function zombie(x, y, opts)
    opts = opts or {}
    return setmetatable({ class = "IsoZombie", x = x, y = y, target = nil, spottedLast = nil, bonus = 0,
        useless = opts.useless or false, remote = opts.remote, attacking = false, sees = opts.sees ~= false,
        acted = 0, firstAct = nil, walking = false, repath = 0, kicks = 0, kickedAt = nil, stops = 0, closest = nil },
        Zombie)
end
local IDLE = { name = "ZombieIdleState" }
local WALK = { name = "WalkTowardState" }
local PATH = { name = "PathFindState" }
function Zombie:getTarget() return self.target end
function Zombie:setTarget(t) self.target = t end
function Zombie:isUseless() return self.useless end
function Zombie:setUseless(b) self.useless = b end
function Zombie:isRemoteZombie() return self.remote == true end
function Zombie:isZombieAttacking() return self.attacking end
function Zombie:DistToSquared(o) return (self.x - o.x) ^ 2 + (self.y - o.y) ^ 2 end
local nextOutfit = 1000
function Zombie:getPersistentOutfitID()
    if self.outfit == nil then nextOutfit = nextOutfit + 7; self.outfit = nextOutfit end
    return self.outfit
end
function Zombie:getOnlineID() return self.online or -1 end
-- The game keeps a zombie that has just hesitated standing idle until its repath delay runs out; only a walk started
-- by the mod (pathToCharacter on an idle zombie) moves it sooner. The sim only records when that walk starts.
function Zombie:isCurrentState(st)
    if st == IDLE then return not self.walking end
    if st == PATH then return self.walking and self.inPath == true end
    return st == WALK and self.walking and not self.inPath
end
function Zombie:changeState(st)
    if st == IDLE and self.walking then
        self.walking = false
        self.stops = self.stops + 1
        if self.inPath then self.repath = 0 end   -- PathFindState.exit: allowRepathDelay = 0
        self.inPath = false
    end
    if st == PATH then self.walking, self.inPath = true, true; self.forced = (self.forced or 0) + 1 end
end
-- The walk a sighting asks for (animation variables), cancelled before the state machine reads it.
function Zombie:setVariable(name, value)
    if (name == "bPathfind" or name == "bMoving") and value == false then self.pending = false end
end
function Zombie:setMoving(b) if not b then self.pending = false end end
function Zombie:pathToCharacter(t)
    if not self.blocked then self.walking = true end
    self.kicks = self.kicks + 1
    if self.kickedAt == nil then self.kickedAt = self.t end
end

-- ------------------------------------------------------------------ a game: one Lua environment
-- side: "solo" (every zombie is remote, as in the real game) or "client" (a multiplayer client)
local function newGame(side, sandbox)
    local g = { side = side, time = 1000000, handlers = {}, zombies = {}, players = {}, t = 0 }
    local env = setmetatable({}, { __index = _G })
    env.SandboxVars = { Deadhide = sandbox or {} }
    env.Perks = { MAX = MAX, FromString = function(id) if id == PERK.name then return PERK end return MAX end }
    local function addHandler(name)
        return { Add = function(f) g.handlers[name] = g.handlers[name] or {}; table.insert(g.handlers[name], f) end }
    end
    env.Events = setmetatable({}, { __index = function(t, k) local e = addHandler(k); rawset(t, k, e); return e end })
    env.isClient = function() return side == "client" end
    env.isServer = function() return false end
    env.getTimestampMs = function() return g.time end
    g.rain = 0
    env.getClimateManager = function() return { getRainIntensity = function() return g.rain end } end
    g.sent = {}
    env.sendClientCommand = function(pl, module, command, args)
        table.insert(g.sent, { player = pl, module = module, command = command, args = args })
    end
    local gameTime = { getRealworldSecondsSinceLastUpdate = function() return 1 / FPS end }
    env.getGameTime = function() return gameTime end
    env.instanceof = function(o, cls) return type(o) == "table" and o.class == cls end
    env.ZombieIdleState = { instance = function() return IDLE end }
    env.WalkTowardState = { instance = function() return WALK end }
    env.PathFindState = { instance = function() return PATH end }
    env.print = function() end
    local loaded = {}
    env.require = function(name)
        if loaded[name] == nil then
            local path
            for _, dir in ipairs({ "shared/", "client/" }) do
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
    local chunk = assert(loadfile(LUA .. "client/Deadhide_Camo.lua"))
    if setfenv then setfenv(chunk, env) else chunk = assert(loadfile(LUA .. "client/Deadhide_Camo.lua", "t", env)) end
    g.Camo = chunk()
    g.env = env
    return g
end

local function fire(g, name, ...)
    for _, f in ipairs(g.handlers[name] or {}) do f(...) end
end

local function addZombie(g, z)
    if g.side == "solo" then z.remote = true end   -- single player: no game owns a zombie
    table.insert(g.zombies, z)
    return z
end

-- One frame, in the game's order. A zombie "acts" when it still has a target after the event and the forced sighting.
local function frame(g, p)
    local dt = 1 / FPS
    g.time = g.time + 1000 / FPS
    g.t = g.t + dt
    for _, z in ipairs(g.zombies) do
        z.t = g.t
        fire(g, "OnZombieUpdate", z)
        if z.bonus > 0 and z.spottedLast then
            if z.useless then
                z.target, z.spottedLast, z.bonus = nil, nil, 0
            else
                z.target = z.spottedLast
            end
        end
        z.bonus = math.max(0, z.bonus - dt)
        z.repath = math.max(0, z.repath - dt)
        if z.pending then   -- the state machine starts the walk asked for: walk, or path state behind a wall
            z.walking, z.inPath, z.pending = true, z.blocked == true, false
        end
        if z.target ~= nil then
            z.acted = z.acted + 1
            if z.firstAct == nil then z.firstAct = g.t end
        end
        if z.walking and p then   -- one tile a second toward the player, target or not
            local d = math.sqrt(z:DistToSquared(p))
            if d > 0.5 then
                z.x, z.y = z.x + (p.x - z.x) / d * dt, z.y + (p.y - z.y) / d * dt
            end
        end
        if p then
            local d = math.sqrt(z:DistToSquared(p))
            if z.closest == nil or d < z.closest then z.closest = d end
        end
    end
    for _, z in ipairs(g.zombies) do
        local canSpot = g.side ~= "client" or z.remote or z.target == p or not z.walking
        if z.sees and p and canSpot then
            if z.useless then
                z.target, z.spottedLast = nil, nil
            else
                z.target, z.spottedLast, z.bonus = p, p, BONUS_SPOT
                if not z.walking and z.repath <= 0 then z.pending, z.repath = true, 10 end
            end
        end
    end
end

local function run(g, p, seconds)
    for _ = 1, math.floor(seconds * FPS + 0.5) do frame(g, p) end
end

local BOTH = { "Deadhide.HideMask", "Deadhide.HidePoncho" }

-- The options before 0.3.0 (6 s at level 10, no invisibility): the scenarios that measure the hesitation itself use
-- them, so that level 10 hesitates; the new defaults have scenarios of their own (22 and after).
local function classic(t)
    local o = { Hesitation10 = 6.0, InvisibleAt10 = false }
    for k, v in pairs(t or {}) do o[k] = v end
    return o
end

-- ------------------------------------------------------------------ scenarios
-- 1. no hide: the zombie acts from the first frame after it sees you
do
    local g = newGame("solo")
    local p = player(0, 0)
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 2)
    check("no hide: the zombie acts at once", z.firstAct ~= nil and z.firstAct <= 3 / FPS, z.firstAct)
end

-- 2. mask and poncho, level 0: it hesitates about 0.5 s, then acts and keeps acting
do
    local g = newGame("solo")
    local p = player(0, 0, { worn = BOTH, level = 0 })
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 3)
    check("level 0: hesitates about 0.5 s", near(z.firstAct, 0.5, 0.1), z.firstAct)
    check("level 0: then chases without a break", z.acted >= (3 - 0.6) * FPS, z.acted)
    check("level 0: a charge counted once", g.Camo.stats.charges == 1, g.Camo.stats.charges)
end

-- 3. level 10: about 6 s, never acting before
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 5.8)
    check("level 10: still hesitating at 5.8 s", z.firstAct == nil, z.firstAct)
    run(g, p, 1)
    check("level 10: charges at about 6 s", near(z.firstAct, 6.0, 0.15), z.firstAct)
end

-- 4. level 5 is in between (0.5 + 0.55 * 5 = 3.25 s)
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = BOTH, level = 5 })
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 5)
    check("level 5: about 3.25 s", near(z.firstAct, 3.25, 0.15), z.firstAct)
end

-- 4b. the charge sets the zombie walking at once (not when the game's repath delay runs out), and only once
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = BOTH, level = 5 })
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 3.1)
    check("charge: no walk while it hesitates", z.kicks == 0, z.kicks)
    run(g, p, 2)
    check("charge: walk started the frame it charges", z.kickedAt ~= nil and near(z.kickedAt, z.firstAct, 1.5 / FPS),
        tostring(z.kickedAt) .. " / " .. tostring(z.firstAct))
    check("charge: walk started once", z.kicks == 1 and g.Camo.stats.kicks == 1, z.kicks)
end

-- 4c. a witness that was hesitating is set walking at once too; a zombie that never hesitated is left to the game
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 1)
    fire(g, "OnWeaponHitCharacter", p, z, nil, 0)
    run(g, p, 0.1)
    check("witness: walk started right after the hit", z.kickedAt ~= nil and z.kickedAt <= 1 + 3 / FPS, z.kickedAt)
    local z2 = addZombie(g, zombie(1.0, 0))
    run(g, p, 0.5)
    check("too close and never hesitated: no walk forced", z2.kicks == 0, z2.kicks)
end

-- 4d. multiplayer, the zombie owned by this game: it stands while it hesitates (a walking zombie could not spot the
-- player again and would walk on to him), then charges on time
do
    local g = newGame("client", classic())
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 5.8)
    check("multiplayer: still hesitating at 5.8 s", z.firstAct == nil, z.firstAct)
    check("multiplayer: it stood still while it hesitated", z.closest > 7.9, z.closest)
    check("multiplayer: at most one stop (its walk request is cancelled first)", z.stops <= 1, z.stops)
    run(g, p, 1)
    check("multiplayer: charges at about 6 s", near(z.firstAct, 6.0, 0.15), z.firstAct)
    check("multiplayer: and walks", z.walking and z.kicks == 1, z.kicks)
end

-- 4e. a wall or a door between them: pathToCharacter is not enough, the zombie is put in the path state
do
    local g = newGame("client", classic())
    local p = player(0, 0, { worn = BOTH, level = 0 })
    local z = addZombie(g, zombie(8, 0))
    z.blocked = true
    local walkAfter
    for _ = 1, 2 * FPS do
        frame(g, p)
        if z.firstAct and z.walking and not walkAfter then walkAfter = g.t end
    end
    check("way not clear: the zombie moves soon after it charges", z.firstAct ~= nil and walkAfter ~= nil
        and walkAfter - z.firstAct < 0.35, tostring(z.firstAct) .. " / " .. tostring(walkAfter))
    check("way not clear: the path state was used once", z.forced == 1, z.forced)
    check("way not clear: no stop-and-go while it hesitated", z.stops <= 1, z.stops)
end

-- 4f. a zombie object the game reuses for another zombie (new outfit id) starts with no look
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 6.5)
    check("reuse: the first zombie charged", z.firstAct ~= nil, z.firstAct)
    z.sees, z.target, z.spottedLast, z.bonus = false, nil, nil, 0
    run(g, p, 2)
    -- reused: a new life, out there again
    z.outfit, z.walking, z.x, z.y, z.firstAct, z.sees = nil, false, 8, 0, nil, true
    run(g, p, 3)
    check("reuse: the new zombie hesitates from zero", z.firstAct == nil, z.firstAct)
end

-- 5. one piece only: half the hesitation
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = { "Deadhide.HidePoncho" }, level = 10 })
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 5)
    check("poncho only: half the hesitation (3 s)", near(z.firstAct, 3.0, 0.15), z.firstAct)
end

-- 6. too close: seen at once (level 10, both pieces: 1.2 tiles; level 0: 3 tiles)
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z1 = addZombie(g, zombie(1.0, 0))
    local z2 = addZombie(g, zombie(2.0, 0))
    run(g, p, 1)
    check("level 10: seen at once at 1 tile", z1.firstAct ~= nil and z1.firstAct <= 3 / FPS, z1.firstAct)
    check("level 10: hesitates at 2 tiles", z2.firstAct == nil, z2.firstAct)
    local g0 = newGame("solo", classic())
    local p0 = player(0, 0, { worn = BOTH, level = 0 })
    local z3 = addZombie(g0, zombie(2.5, 0))
    run(g0, p0, 0.3)
    check("level 0: seen at once at 2.5 tiles", z3.firstAct ~= nil and z3.firstAct <= 3 / FPS, z3.firstAct)
end

-- 7. crouched: the look counts 0.6, so 6 / 0.6 = 10 s at level 10
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = BOTH, level = 10 })
    p.sneaking = true
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 12)
    check("crouched, level 10: about 10 s", near(z.firstAct, 10.0, 0.25), z.firstAct)
end

-- 8. running: every zombie that sees it is a witness and acts at once, and keeps seeing through the hide afterwards
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z = addZombie(g, zombie(8, 0))
    p.running = true
    run(g, p, 0.5)
    check("running: seen at once", z.firstAct ~= nil and z.firstAct <= 3 / FPS, z.firstAct)
    p.running = false
    local before = z.acted
    run(g, p, 3)
    check("running: the witness keeps chasing after the run", z.acted - before >= 3 * FPS - 2, z.acted - before)
    check("running: one witness counted", g.Camo.stats.witnesses == 1, g.Camo.stats.witnesses)
end

-- 9. a strike seen by a zombie: it becomes a witness; a zombie that did not see it still hesitates
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z1 = addZombie(g, zombie(8, 0))
    local z2 = addZombie(g, zombie(-8, 0, { sees = false }))
    run(g, p, 1)
    fire(g, "OnPlayerAttackFinished", p, nil)
    run(g, p, 0.5)
    check("strike seen: the zombie looking charges", z1.firstAct ~= nil and z1.firstAct < 1.2, z1.firstAct)
    run(g, p, 1.5)   -- the strike's give-away window (1.5 s) is over before z2 turns round
    z2.sees = true
    run(g, p, 2)
    check("strike not seen: a zombie arriving later hesitates", z2.firstAct == nil, z2.firstAct)
end

-- 10. the zombie you hit: a witness, even if it was not looking at you
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z = addZombie(g, zombie(4, 0, { sees = false }))
    run(g, p, 1)
    fire(g, "OnWeaponHitCharacter", p, z, nil, 0.5)
    z.sees = true
    g.time = g.time + 2000   -- the strike's give-away window is over
    run(g, p, 0.5)
    check("hit zombie: charges at once", z.firstAct ~= nil and z.firstAct < 1.1, z.firstAct)
end

-- 11. forgetting: after it charged and lost you for long, a zombie hesitates again; after a short break it does not
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 6.5)
    check("forget: charged first", z.firstAct ~= nil, z.firstAct)
    z.sees, z.target, z.spottedLast, z.bonus = false, nil, nil, 0
    run(g, p, 1)
    z.sees = true
    z.firstAct = nil
    run(g, p, 0.3)
    check("forget: 1 s out of sight, still charges", z.firstAct ~= nil, z.firstAct)
    z.sees, z.target, z.spottedLast, z.bonus = false, nil, nil, 0
    z.walking, z.x, z.y = false, 8, 0   -- lost you: it stops, out there
    run(g, p, 20)
    z.sees = true
    z.firstAct = nil
    run(g, p, 2)
    check("forget: 20 s out of sight, hesitates again", z.firstAct == nil, z.firstAct)
end

-- 12. the useless flag: set for one frame only, and a zombie that was already useless stays useless
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z = addZombie(g, zombie(8, 0))
    local maxRun, runLen = 0, 0
    for _ = 1, 2 * FPS do
        frame(g, p)
        if z.useless then runLen = runLen + 1 else runLen = 0 end
        maxRun = math.max(maxRun, runLen)
    end
    check("useless: never more than one frame in a row", maxRun <= 1, maxRun)
    local g2 = newGame("solo", classic())
    local z2 = addZombie(g2, zombie(8, 0, { useless = true }))
    z2.target = player(0, 0, { worn = BOTH, level = 10 })
    frame(g2, nil)
    frame(g2, nil)
    check("useless: a zombie useless before stays useless", z2.useless == true)
    local g3 = newGame("solo", classic())
    local p3 = player(0, 0, { worn = BOTH, level = 10 })
    local z3 = addZombie(g3, zombie(8, 0))
    run(g3, p3, 1)
    fire(g3, "OnZombieDead", z3)
    check("useless: put back when the zombie dies", z3.useless == false)
end

-- 13. multiplayer client: a zombie another game moves, and another game's player, are left alone
do
    local g = newGame("client", classic())
    local mine = player(0, 0, { worn = BOTH, level = 10 })
    local other = player(0, 0, { worn = BOTH, level = 10, isLocal = false })
    local zr = addZombie(g, zombie(8, 0, { remote = true }))
    run(g, mine, 1)
    check("client: a remote zombie is not touched", zr.firstAct ~= nil and zr.firstAct <= 3 / FPS, zr.firstAct)
    local g2 = newGame("client", classic())
    local zo = addZombie(g2, zombie(8, 0))
    run(g2, other, 1)
    check("client: another game's player is not handled here", zo.firstAct ~= nil and zo.firstAct <= 3 / FPS, zo.firstAct)
    local g3 = newGame("client", classic())
    local zl = addZombie(g3, zombie(8, 0))
    run(g3, mine, 1)
    check("client: its own zombie hesitates", zl.firstAct == nil, zl.firstAct)
end

-- 14. a zombie that is attacking is never dropped
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z = addZombie(g, zombie(8, 0))
    z.attacking = true
    run(g, p, 0.5)
    check("attacking: never dropped", z.firstAct ~= nil and z.firstAct <= 3 / FPS, z.firstAct)
end

-- 15. options: camouflage off, and other values
do
    local g = newGame("solo", classic({ Enabled = false }))
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 0.5)
    check("option off: the zombie acts at once", z.firstAct ~= nil and z.firstAct <= 3 / FPS, z.firstAct)
    local g2 = newGame("solo", classic({ Hesitation10 = 2.0, NearTiles10 = 5.0 }))
    local p2 = player(0, 0, { worn = BOTH, level = 10 })
    local zfar = addZombie(g2, zombie(8, 0))
    local zclose = addZombie(g2, zombie(4, 0))
    run(g2, p2, 3)
    check("options: hesitation 2 s", near(zfar.firstAct, 2.0, 0.15), zfar.firstAct)
    check("options: seen at once within 5 tiles", zclose.firstAct ~= nil and zclose.firstAct <= 3 / FPS, zclose.firstAct)
end

-- 16. taking the hide off: the next sighting is a plain one
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 1)
    check("hide on: hesitating", z.firstAct == nil, z.firstAct)
    p.worn = {}
    run(g, p, 1)
    check("hide off: charges within the settings refresh (0.5 s)", z.firstAct ~= nil and z.firstAct <= 1.6, z.firstAct)
end

-- 17. many zombies: each has its own look
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = BOTH, level = 5 })
    local zs = {}
    for i = 1, 20 do zs[i] = addZombie(g, zombie(4 + i, 0)) end
    run(g, p, 1)
    zs[21] = addZombie(g, zombie(30, 0))
    run(g, p, 3)
    local early, late = 0, zs[21].firstAct
    for i = 1, 20 do if near(zs[i].firstAct, 3.25, 0.15) then early = early + 1 end end
    check("20 zombies: each charges at its own 3.25 s", early == 20, early)
    check("a latecomer counts from its own first look", late == nil, late)
end

-- 18. fresh pieces: a longer hesitation (FreshBonus 1.3), a shorter "seen at once" distance
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = { "Deadhide.FreshHideMask", "Deadhide.FreshHidePoncho" }, level = 10 })
    local s = g.Deadhide.settings(p)
    check("fresh: power 1.3", near(s.power, 1.3, 1e-6), s.power)
    check("fresh: hesitation 7.8 s at level 10", near(s.hesitation, 7.8, 1e-6), s.hesitation)
    check("fresh: seen at once under 1.2 tiles", s.near < 1.2 and s.near >= 0.5, s.near)
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 7.6)
    check("fresh: still hesitating at 7.6 s", z.firstAct == nil, z.firstAct)
    run(g, p, 0.5)
    check("fresh: charges at about 7.8 s", near(z.firstAct, 7.8, 0.15), z.firstAct)
    local mixed = g.Deadhide.settings(player(0, 0, { worn = { "Deadhide.FreshHideMask", "Deadhide.HidePoncho" } }))
    check("fresh mask + tanned poncho: power 1.15", near(mixed.power, 1.15, 1e-6), mixed.power)
end

-- 19. one mask and one poncho count, even with more pieces worn; the hood down counts the same
do
    local g = newGame("solo", classic())
    local two = g.Deadhide.settings(player(0, 0, { worn = { "Deadhide.HideMask", "Deadhide.HidePonchoDOWN",
        "Deadhide.HidePoncho" } }))
    check("two ponchos: power still 1", near(two.power, 1.0, 1e-6), two.power)
    local down = g.Deadhide.settings(player(0, 0, { worn = { "Deadhide.HidePonchoDOWN" } }))
    check("hood down: half", near(down.power, 0.5, 1e-6), down.power)
    local best = g.Deadhide.settings(player(0, 0, { worn = { "Deadhide.HidePoncho", "Deadhide.FreshHidePonchoDOWN" } }))
    check("two ponchos: the better one counts", near(best.power, 0.65, 1e-6), best.power)
end

-- 20. rain: a soaked piece loses half its share (RainWeakening 0.5); rain counts outdoors only
do
    local g = newGame("solo", classic())
    g.rain = 1
    local out = g.Deadhide.settings(player(0, 0, { worn = BOTH, level = 10, outside = true }))
    check("rain outdoors: power 0.5", near(out.power, 0.5, 1e-6), out.power)
    check("rain outdoors: hesitation 3 s", near(out.hesitation, 3.0, 1e-6), out.hesitation)
    local inside = g.Deadhide.settings(player(0, 0, { worn = BOTH, level = 10, outside = false }))
    check("rain, indoors and dry: full power", near(inside.power, 1.0, 1e-6), inside.power)
    local wetInside = g.Deadhide.settings(player(0, 0, { worn = BOTH, level = 10, outside = false, wet = 50 }))
    check("indoors, pieces half wet: power 0.75", near(wetInside.power, 0.75, 1e-6), wetInside.power)
    g.rain = 0.2
    local drizzle = g.Deadhide.settings(player(0, 0, { worn = BOTH, outside = true, wet = 60 }))
    check("drizzle on pieces 60 % wet: the wetter counts (0.7)", near(drizzle.power, 0.7, 1e-6), drizzle.power)
    local g2 = newGame("solo", classic({ RainWeakening = 0 }))
    g2.rain = 1
    local off = g2.Deadhide.settings(player(0, 0, { worn = BOTH, outside = true }))
    check("rain weakening 0: no effect", near(off.power, 1.0, 1e-6), off.power)
end

-- 21. Mimicry XP: one hesitation per zombie, reported in batches (multiplayer: to the server)
do
    local g = newGame("client", classic())
    local p = player(0, 0, { worn = BOTH, level = 10 })
    for i = 1, 3 do addZombie(g, zombie(8 + i, 0)) end
    run(g, p, 4)
    local n = 0
    for _, m in ipairs(g.sent) do
        if m.module == "Deadhide" and m.command == "slip" and m.player == p then n = n + m.args.n end
    end
    check("slip XP: one report per hesitating zombie (3)", n == 3, n)
    check("slip XP: batched (at most 2 messages in 4 s)", #g.sent <= 2, #g.sent)
end

-- 22. the new defaults (0.3.0): the hesitation grows to 12 s at level 10, so about 10.85 s at level 9
do
    local g = newGame("solo")
    local p = player(0, 0, { worn = BOTH, level = 9 })
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 10.6)
    check("level 9: still hesitating at 10.6 s", z.firstAct == nil, z.firstAct)
    run(g, p, 1)
    check("level 9: charges at about 10.85 s", near(z.firstAct, 10.85, 0.15), z.firstAct)
    local s5 = g.Deadhide.settings(player(0, 0, { worn = BOTH, level = 5 }))
    check("level 5: 6.25 s", near(s5.hesitation, 6.25, 1e-6), s5.hesitation)
    check("level 9: not invisible", s5.invisible == false and
        g.Deadhide.settings(player(0, 0, { worn = BOTH, level = 9 })).invisible == false)
end

-- 23. level 10 with mask and poncho: invisible. A zombie looking for a minute never charges, even next to the player,
-- crouched or not; it is never left walking toward the player
do
    local g = newGame("solo")
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local s = g.Deadhide.settings(p)
    check("level 10: invisible", s.invisible == true, s.invisible)
    local zfar = addZombie(g, zombie(8, 0))
    local zclose = addZombie(g, zombie(0.8, 0))
    run(g, p, 60)
    check("invisible: a zombie at 8 tiles never charges in a minute", zfar.firstAct == nil, zfar.firstAct)
    check("invisible: a zombie next to the player never charges", zclose.firstAct == nil, zclose.firstAct)
    check("invisible: the far zombie did not come closer", zfar.closest > 7.9, zfar.closest)
    p.sneaking = true
    run(g, p, 5)
    check("invisible, crouched: still nothing", zfar.firstAct == nil and zclose.firstAct == nil)
end

-- 24. invisible: running gives the player away (every zombie that sees it charges and remembers)
do
    local g = newGame("client")
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 3)
    check("invisible: hesitating before the run", z.firstAct == nil, z.firstAct)
    p.running = true
    run(g, p, 0.3)
    check("invisible, running: seen at once", z.firstAct ~= nil and z.firstAct <= 3 + 3 / FPS, z.firstAct)
    p.running = false
    local before = z.acted
    run(g, p, 3)
    check("invisible: the witness keeps chasing after the run", z.acted - before >= 3 * FPS - 2, z.acted - before)
    local g2 = newGame("solo")
    local p2 = player(0, 0, { worn = BOTH, level = 10 })
    local z2 = addZombie(g2, zombie(8, 0))
    run(g2, p2, 1)
    p2.sprinting = true
    run(g2, p2, 0.2)
    check("invisible, sprinting: seen at once", z2.firstAct ~= nil, z2.firstAct)
end

-- 25. invisible: a strike makes no witness, but the zombie the player hits turns on him
do
    local g = newGame("solo")
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local zlook = addZombie(g, zombie(8, 0))
    local zhit = addZombie(g, zombie(1, 0, { sees = false }))
    run(g, p, 2)
    fire(g, "OnPlayerAttackFinished", p, nil)
    fire(g, "OnWeaponHitCharacter", p, zhit, nil, 0.5)
    zhit.sees = true
    run(g, p, 3)
    check("invisible, strike seen: the zombie looking still does not charge", zlook.firstAct == nil, zlook.firstAct)
    check("invisible: the zombie hit charges", zhit.firstAct ~= nil and zhit.firstAct < 2.2, zhit.firstAct)
    check("invisible: no witness from the strike alone", g.Camo.stats.witnesses == 0, g.Camo.stats.witnesses)
end

-- 26. invisibility needs the whole set, dry enough, in fair condition, and the option
do
    local g = newGame("solo")
    local one = g.Deadhide.settings(player(0, 0, { worn = { "Deadhide.HidePoncho" }, level = 10 }))
    check("one piece at level 10: not invisible, 6 s", one.invisible == false and near(one.hesitation, 6.0, 1e-6),
        one.hesitation)
    local zone = addZombie(g, zombie(8, 0))
    run(g, player(0, 0, { worn = { "Deadhide.HideMask" }, level = 10 }), 7)
    check("mask only at level 10: charges at about 6 s", near(zone.firstAct, 6.0, 0.15), zone.firstAct)
    g.rain = 1
    local soaked = g.Deadhide.settings(player(0, 0, { worn = BOTH, level = 10, outside = true }))
    check("heavy rain outdoors: not invisible, 6 s", soaked.invisible == false and near(soaked.hesitation, 6.0, 1e-6),
        soaked.hesitation)
    local half = g.Deadhide.settings(player(0, 0, { worn = BOTH, level = 10, outside = false, wet = 50 }))
    check("pieces half wet, indoors: still invisible", half.invisible == true, half.power)
    g.rain = 0
    local torn = g.Deadhide.settings(player(0, 0, { worn = BOTH, level = 10, cond = { ["Deadhide.HidePoncho"] = 2 } }))
    check("poncho in poor condition (2/10): not invisible", torn.invisible == false, torn.invisible)
    local fair = g.Deadhide.settings(player(0, 0, { worn = BOTH, level = 10, cond = { ["Deadhide.HidePoncho"] = 3 } }))
    check("poncho at 3/10: invisible", fair.invisible == true, fair.invisible)
    local fresh = g.Deadhide.settings(player(0, 0, { worn = { "Deadhide.FreshHideMask", "Deadhide.FreshHidePonchoDOWN" },
        level = 10 }))
    check("fresh set, hood down: invisible", fresh.invisible == true, fresh.invisible)
    local g2 = newGame("solo", { InvisibleAt10 = false })
    local off = g2.Deadhide.settings(player(0, 0, { worn = BOTH, level = 10 }))
    check("option off: not invisible, 12 s", off.invisible == false and near(off.hesitation, 12.0, 1e-6), off.hesitation)
end

-- 27. losing invisibility (the poncho taken off): the zombies watching charge after the usual hesitation, not at once
do
    local g = newGame("solo")
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 30)
    check("invisible for 30 s: no charge", z.firstAct == nil, z.firstAct)
    p.worn = { "Deadhide.HideMask" }
    run(g, p, 1)
    check("poncho off: not at once (no look gathered while invisible)", z.firstAct == nil, z.firstAct)
    run(g, p, 6.5)
    check("poncho off: charges after its own hesitation (about 6 s)", z.firstAct ~= nil and z.firstAct > 35.5
        and z.firstAct < 37, z.firstAct)
end

-- 28. the zombie you hit loses its hat: the game sets the "no hat" bit of its outfit id (NO_HAT_BIT, 32768). Still the
-- same zombie: it stays a witness (seen on the bench, hosted game: a knife strike knocked the hat off, and the hit
-- zombie went back to hesitating)
do
    local g = newGame("solo")
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z = addZombie(g, zombie(1.2, 0))
    run(g, p, 2)
    check("hat: invisible, the zombie next to the player does not charge", z.firstAct == nil, z.firstAct)
    fire(g, "OnWeaponHitCharacter", p, z, nil, 0.5)
    z.outfit = z:getPersistentOutfitID() + 32768   -- the hat falls off
    g.time = g.time + 2000
    run(g, p, 0.5)
    check("hat knocked off: the hit zombie still charges", z.firstAct ~= nil, z.firstAct)
    local look = g.Camo.lookOf(z)
    check("hat knocked off: still a witness", look ~= nil and look.witnessUntil > g.time, look and look.witnessUntil)
    -- another zombie reusing the object (another outfit) is still a new zombie (set up as in 4f)
    z.sees, z.target, z.spottedLast, z.bonus = false, nil, nil, 0
    run(g, p, 2)
    z.outfit, z.walking, z.x, z.y, z.firstAct, z.sees = z.outfit + 7, false, 1.2, 0, nil, true
    run(g, p, 3)
    check("reused object (another outfit): a new zombie, no charge while invisible", z.firstAct == nil, z.firstAct)
end

print(string.format("\n%d PASS, %d FAIL", pass, fail))
if fail > 0 then os.exit(1) end
