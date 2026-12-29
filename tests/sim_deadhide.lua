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
local FPS = 60   -- changed by scenario 39h only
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
function Player:getZ() return self.z or 0 end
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
-- 0.4.0: how the player moves; still unless a scenario says so
-- (running and sprinting are moves; onSpot: the run key held, or the run toggled on, standing still)
function Player:isPlayerMoving() return self.moving == true or (self.running or self.sprinting) and not self.onSpot end
function Player:isAiming() return self.aiming == true end
function Player:isDraggingCorpse() return self.dragging == true end
function Player:getPlayerNum() return self.num or 0 end
function Player:getVehicle() return self.vehicle end
function Player:getPrimaryHandItem() return self.hand1 end
function Player:getSecondaryHandItem() return self.hand2 end
function Player:getModData() self.md = self.md or {}; return self.md end
function Player:getOnlineID() return self.id or 0 end
function Player:isEquippedClothing() return true end
function Player:setVariable(name, v) self.vars = self.vars or {}; self.vars[name] = v; self.sets = (self.sets or 0) + 1 end
function Player:getVariableBoolean(name) return self.vars ~= nil and self.vars[name] == true end
function Player:getVariableString(name) return self.vars and self.vars[name] end
function Player:getVariableFloat(name, default) return self.vars and self.vars[name] or default end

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
local ATTACK = { name = "AttackState" }
local LUNGE = { name = "LungeState" }   -- a zombie walking with lunging = true: arms out, the last steps
function Zombie:getTarget() return self.target end
function Zombie:getZ() return self.z or 0 end
-- blinks: a zombie that drops its target sees it again two frames later, not the next one (as measured in the game)
function Zombie:setTarget(t) self.target = t; if t == nil then self.skip = self.blinks end end
function Zombie:isUseless() return self.useless end
function Zombie:setUseless(b) self.useless = b end
-- The game's sighting: a "useless" zombie has its target and last sighting cleared instead (spottedNew).
function Zombie:spotted(o, forced)
    if self.useless then self.target, self.spottedLast, self.bonus = nil, nil, 0
    else self.target, self.spottedLast, self.bonus = o, o, BONUS_SPOT end
end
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
    if st == ATTACK then return self.attacking end
    if st == IDLE then return not self.walking and not self.attacking end
    if st == PATH then return self.walking and self.inPath == true end
    if st == LUNGE then return self.walking and self.lunging == true end
    return st == WALK and self.walking and not self.inPath and not self.lunging
end
function Zombie:changeState(st)
    if st == IDLE and self.attacking then self.attacking = false; self.cancelled = (self.cancelled or 0) + 1 end
    if st == IDLE and self.walking then
        self.walking, self.lunging = false, false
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
-- Where a zombie walks to: z.goal = { x, y, z } for a noise, nil for the player (the sighting's walk).
function Zombie:getPathFindBehavior2()
    local z = self
    return { isGoalSound = function() return z.goal ~= nil end, isGoalLocation = function() return false end,
        isGoalCharacter = function() return z.goal == nil end, getTargetX = function() return z.goal.x end,
        getTargetY = function() return z.goal.y end, getTargetZ = function() return 0 end }
end
function Zombie:pathToSound(x, y)
    self.goal, self.walking, self.inPath, self.sounds = { x = x, y = y }, true, true, (self.sounds or 0) + 1
end
-- A noise heard while idle: the walk to it starts when the state machine reads the request, later in the frame.
function Zombie:hears(x, y)
    self.goal, self.pending = { x = x, y = y }, true
end
function Zombie:pathToCharacter(t)
    if self.goal and not self.walking then self.goal = nil end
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
    g.speed = 1
    local gameTime = { getRealworldSecondsSinceLastUpdate = function() return 1 / FPS end,
        -- the game's: during the update of an object it updates one frame in N, N times the speed (perObjectMultiplier)
        getTrueMultiplier = function() return g.speed * (g.updating and g.every or 1) end }
    env.getGameTime = function() return gameTime end
    env.instanceof = function(o, cls) return type(o) == "table" and o.class == cls end
    env.ZombieIdleState = { instance = function() return IDLE end }
    env.WalkTowardState = { instance = function() return WALK end }
    env.PathFindState = { instance = function() return PATH end }
    env.LungeState = { instance = function() return LUNGE end }
    env.AttackState = { instance = function() return ATTACK end }
    env.print = function() end
    env.getText = function(key) return key end
    g.halo = {}
    env.HaloTextHelper = { addText = function(_, t) table.insert(g.halo, t) end,
        addGoodText = function(_, t) table.insert(g.halo, t) end }
    env.Keyboard = { KEY_9 = 10 }
    g.modData = {}
    env.ModData = { getOrCreate = function(name) g.modData[name] = g.modData[name] or {}; return g.modData[name] end }
    env.getFileReader = function() return nil end   -- ModOptions.ini : voir sim_settings.lua
    env.getFileWriter = function() return nil end
    env.PZAPI = { ModOptions = { create = function() return { addKeyBind = function(_, _, _, key)
        return { getValue = function() return key end } end } end } }
    env.getNumActivePlayers = function() return #g.players end
    env.getSpecificPlayer = function(i) return g.players[i + 1] end
    env.getPlayer = function() return g.players[1] end
    g.online = {}
    env.getOnlinePlayers = function()
        return { size = function() return #g.online end, get = function(_, i) return g.online[i + 1] end }
    end
    local loaded = {}
    env.require = function(name)
        if name == "PZAPI/ModOptions" then return true end   -- the game's file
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
    fire(g, "OnTick", 0)
    for _, z in ipairs(g.zombies) do
        z.t = g.t
        g.updating = true
        fire(g, "OnZombieUpdate", z)
        g.updating = false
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
            local to = z.goal or p
            local d = math.sqrt(z:DistToSquared(to))
            if d > 0.5 then
                z.x, z.y = z.x + (to.x - z.x) / d * dt, z.y + (to.y - z.y) / d * dt
            elseif z.goal then
                z.walking, z.inPath, z.goal = false, false, nil   -- there: idle again
            end
        end
        if p then
            local d = math.sqrt(z:DistToSquared(p))
            if z.closest == nil or d < z.closest then z.closest = d end
        end
    end
    for _, z in ipairs(g.zombies) do
        local canSpot = g.side ~= "client" or z.remote or z.target == p or not z.walking
        if z.skip then
            z.skip = nil
        elseif z.sees and p and canSpot then
            if z.useless then
                z.target, z.spottedLast = nil, nil
            else
                z.target, z.spottedLast, z.bonus = p, p, BONUS_SPOT
                if not z.walking and z.repath <= 0 then z.pending, z.repath, z.goal = true, 10, nil end
                if z.walking and z.goal and z.repath <= 0 then z.goal, z.repath = nil, 8 end   -- turned to the player
            end
        end
    end
end

local function run(g, p, seconds)
    for _ = 1, math.floor(seconds * FPS + 0.5) do frame(g, p) end
end

-- Time that passes in the game without a zombie looking.
local function idle(g, seconds)
    for _ = 1, math.floor(seconds * FPS + 0.5) do
        g.time = g.time + 1000 / FPS
        fire(g, "OnTick", 0)
    end
end

-- A single player game paused: the computer's time runs on, the game fires no OnTick and updates no zombie.
local function pause(g, seconds) g.time = g.time + seconds * 1000 end

local BOTH = { "Deadhide.HideMask", "Deadhide.HidePoncho" }

-- The options before 0.3.0 (6 s at level 10, no invisibility): the scenarios that measure the hesitation itself use
-- them, so that level 10 hesitates, and leave out the posture of the player (0.4.0: standing still would halve the
-- look); the new defaults have scenarios of their own (22 and after).
local function classic(t)
    local o = { Hesitation0 = 0.5, Hesitation10 = 6.0, InvisibleAt10 = false, StillFactor = 1.0, WalkFactor = 1.0 }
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
    local g = newGame("solo", classic())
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
    -- one floor apart (a roof, the foot of the wall): not close, it hesitates; half-way up the stairs: close
    for _, how in ipairs({ { z = 1, name = "one floor up" }, { z = -1, name = "one floor down" }, { z = 0.5, name = "on the stairs" } }) do
        local gz = newGame("solo", classic())
        local pz = player(0, 0, { worn = BOTH, level = 0 })
        pz.z = how.z
        local z = addZombie(gz, zombie(1.0, 0))
        run(gz, pz, 0.3)
        local seen = z.firstAct ~= nil and z.firstAct <= 3 / FPS
        check("level 0, " .. how.name .. ": " .. (how.z == 0.5 and "seen at once" or "not too close"), seen == (how.z == 0.5), z.firstAct)
    end
    check("level 0: seen at once at 2.5 tiles", z3.firstAct ~= nil and z3.firstAct <= 3 / FPS, z3.firstAct)
end

-- 7. crouched: the look counts 0.6, so 6 / 0.6 = 10 s at level 10
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = BOTH, level = 10 })
    p.sneaking, p.moving = true, true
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
    idle(g, 2)   -- the strike's give-away window is over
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

-- 12. the useless flag: never left set after the mod's event (0.3.3: it is part of the zombie's packets), and a zombie
-- that was already useless stays useless
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z = addZombie(g, zombie(8, 0))
    local left, dropped = 0, 0
    g.handlers.OnZombieUpdate[2] = function(who)
        if who.useless then left = left + 1 end
        if who.target == nil and who.spottedLast == nil then dropped = dropped + 1 end
    end
    run(g, p, 2)
    check("useless: never left set after the event", left == 0, left)
    check("useless: the zombie forgot its last sighting", dropped > FPS, dropped)
    local g2 = newGame("solo", classic())
    local z2 = addZombie(g2, zombie(8, 0, { useless = true }))
    z2.target = player(0, 0, { worn = BOTH, level = 10 })
    frame(g2, nil)
    frame(g2, nil)
    check("useless: a zombie useless before stays useless", z2.useless == true)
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
    -- an open umbrella in either hand keeps the rain off (0.4.1); a wet piece still counts, a closed umbrella does nothing
    g.rain = 1
    local function thing(open) return { isProtectFromRainWhileEquipped = function() return open end } end
    for _, case in ipairs({ { "right hand", thing(true), nil, 1 }, { "left hand", thing(false), thing(true), 1 },
                            { "closed", thing(false), thing(false), 0.5 }, { "wet piece", thing(true), nil, 0.75, 50 } }) do
        local p = player(0, 0, { worn = BOTH, level = 10, outside = true, wet = case[5] })
        p.hand1, p.hand2 = case[2], case[3]
        local s = g.Deadhide.settings(p)
        check("umbrella, " .. case[1] .. ": power " .. case[4], near(s.power, case[4], 1e-6), s.power)
    end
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
        if m.module == "Deadhide" and m.command == "slip" and m.player == p then
            for _, k in pairs(m.args) do n = n + k end
        end
    end
    check("slip XP: one report per hesitating zombie (3)", n == 3, n)
    check("slip XP: batched (at most 2 messages in 4 s)", #g.sent <= 2, #g.sent)
end

-- 22. the defaults (0.4.0): 2 s at level 0, 12 s at level 10, so 11 s at level 9; walking like the living, a look counts
-- 1.5 times: 7.33 s
do
    local g = newGame("solo")
    local p = player(0, 0, { worn = BOTH, level = 9 })
    p.moving = true
    p.md = { DeadhideNoShuffle = true }
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 7.1)
    check("level 9, walking like the living: still hesitating at 7.1 s", z.firstAct == nil, z.firstAct)
    run(g, p, 1)
    check("level 9, walking like the living: charges at about 7.33 s", near(z.firstAct, 7.33, 0.15), z.firstAct)
    local s5 = g.Deadhide.settings(player(0, 0, { worn = BOTH, level = 5 }))
    check("level 5: 7 s", near(s5.hesitation, 7, 1e-6), s5.hesitation)
    check("level 9: cannot vanish", s5.canVanish == false and
        g.Deadhide.settings(player(0, 0, { worn = BOTH, level = 9 })).canVanish == false)
end

-- 23. level 10 with mask and poncho: invisible. A zombie looking for a minute never charges, even next to the player,
-- crouched or not; it is never left walking toward the player
do
    local g = newGame("solo")
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local s = g.Deadhide.settings(p)
    check("level 10: invisible", s.canVanish == true, s.canVanish)
    local zfar = addZombie(g, zombie(8, 0))
    local zclose = addZombie(g, zombie(0.8, 0))
    run(g, p, 60)
    check("invisible: a zombie at 8 tiles never charges in a minute", zfar.firstAct == nil, zfar.firstAct)
    check("invisible: a zombie next to the player never charges", zclose.firstAct == nil, zclose.firstAct)
    check("invisible: the far zombie did not come closer", zfar.closest > 7.9, zfar.closest)
    p.sneaking, p.moving = true, true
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
    check("one piece at level 10: not invisible, 6 s", one.canVanish == false and near(one.hesitation, 6.0, 1e-6),
        one.hesitation)
    local zone = addZombie(g, zombie(8, 0))
    run(g, player(0, 0, { worn = { "Deadhide.HideMask" }, level = 10 }), 13)
    check("mask only at level 10, still: charges at about 12 s", near(zone.firstAct, 12.0, 0.2), zone.firstAct)
    g.rain = 1
    local soaked = g.Deadhide.settings(player(0, 0, { worn = BOTH, level = 10, outside = true }))
    check("heavy rain outdoors: not invisible, 6 s", soaked.canVanish == false and near(soaked.hesitation, 6.0, 1e-6),
        soaked.hesitation)
    local half = g.Deadhide.settings(player(0, 0, { worn = BOTH, level = 10, outside = false, wet = 50 }))
    check("pieces half wet, indoors: still invisible", half.canVanish == true, half.power)
    g.rain = 0
    local torn = g.Deadhide.settings(player(0, 0, { worn = BOTH, level = 10, cond = { ["Deadhide.HidePoncho"] = 2 } }))
    check("poncho in poor condition (2/10): not invisible", torn.canVanish == false, torn.canVanish)
    local fair = g.Deadhide.settings(player(0, 0, { worn = BOTH, level = 10, cond = { ["Deadhide.HidePoncho"] = 3 } }))
    check("poncho at 3/10: invisible", fair.canVanish == true, fair.canVanish)
    local fresh = g.Deadhide.settings(player(0, 0, { worn = { "Deadhide.FreshHideMask", "Deadhide.FreshHidePonchoDOWN" },
        level = 10 }))
    check("fresh set, hood down: invisible", fresh.canVanish == true, fresh.canVanish)
    local g2 = newGame("solo", { InvisibleAt10 = false })
    local off = g2.Deadhide.settings(player(0, 0, { worn = BOTH, level = 10 }))
    check("option off: not invisible, 12 s", off.canVanish == false and near(off.hesitation, 12.0, 1e-6), off.hesitation)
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
    run(g, p, 12.5)
    check("poncho off, still: charges after its own hesitation (about 12 s)", z.firstAct ~= nil and z.firstAct > 41.5
        and z.firstAct < 43, z.firstAct)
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
    idle(g, 2)
    run(g, p, 0.5)
    check("hat knocked off: the hit zombie still charges", z.firstAct ~= nil, z.firstAct)
    local look = g.Camo.lookOf(z)
    check("hat knocked off: still a witness", look ~= nil and look.witnessUntil > g.Camo.now(), look and look.witnessUntil)
    -- another zombie reusing the object (another outfit) is still a new zombie (set up as in 4f)
    z.sees, z.target, z.spottedLast, z.bonus = false, nil, nil, 0
    run(g, p, 2)
    z.outfit, z.walking, z.x, z.y, z.firstAct, z.sees = z.outfit + 7, false, 1.2, 0, nil, true
    run(g, p, 3)
    check("reused object (another outfit): a new zombie, no charge while invisible", z.firstAct == nil, z.firstAct)
end

-- 29. a pause does not count (0.3.3): a witness is still one after a long pause, and still forgets once the witness
-- time has been played
do
    local g = newGame("solo", classic({ WitnessSeconds = 20 }))
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 1)
    fire(g, "OnWeaponHitCharacter", p, z, nil, 0.5)
    idle(g, 2)
    pause(g, 600)
    z.sees, z.target, z.spottedLast, z.bonus = true, nil, nil, 0
    z.firstAct = nil
    local at = g.t
    run(g, p, 0.5)
    check("pause: the witness still charges at once", z.firstAct ~= nil and z.firstAct - at < 0.1, z.firstAct)
    z.sees, z.target, z.spottedLast, z.bonus = false, nil, nil, 0
    run(g, p, 1)
    idle(g, 20)
    z.sees, z.walking, z.x, z.y, z.firstAct = true, false, 8, 0, nil
    run(g, p, 1)
    check("pause: the witness forgets once its time is played", z.firstAct == nil, z.firstAct)
end

-- 30. a pause while a zombie hesitates neither ends the hesitation nor makes the zombie forget its look
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 5)
    pause(g, 600)
    run(g, p, 0.5)
    check("pause: the hesitation is not cut short", z.firstAct == nil, z.firstAct)
    run(g, p, 1.5)
    check("pause: nor started again (one step at most)", near(z.firstAct, 6.0, 0.6), z.firstAct)
end

-- 31. the computer's clock set back: the mod's clock never goes back, and the hesitation still ends
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 3)
    local before = g.Camo.now()
    pause(g, -3600)
    run(g, p, 0.5)
    check("clock set back: the mod's clock goes on", near(g.Camo.now() - before, 500, 40), g.Camo.now() - before)
    run(g, p, 3.5)
    check("clock set back: the zombie still charges on time", near(z.firstAct, 6.0, 0.2), z.firstAct)
end

-- 32. a very long frame counts one second at most, a normal one its own length
do
    local g = newGame("solo")
    idle(g, 1)
    local a = g.Camo.now()
    idle(g, 2)
    local b = g.Camo.now()
    pause(g, 30)
    fire(g, "OnTick", 0)
    check("clock: 2 s of frames are 2 s", near(b - a, 2000, 1), b - a)
    check("clock: a frame of 30 s counts 1 s", near(g.Camo.now() - b, 1000, 1), g.Camo.now() - b)
end

-- 33. a strike before any zombie looked: the pieces put on afterwards are still read (the player's state is dated on
-- the mod's clock)
do
    local g = newGame("solo", classic())
    local p = player(0, 0, { level = 10 })
    run(g, p, 1)
    fire(g, "OnPlayerAttackFinished", p, nil)
    idle(g, 2)
    p.worn = BOTH
    idle(g, 1)
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 2)
    check("strike, then dressed: the zombie hesitates", z.firstAct == nil, z.firstAct)
end

-- 34. a zombie hit before it ever looked, whose witness time is over: it hesitates, then charges, on time
do
    local g = newGame("solo", classic({ WitnessSeconds = 1 }))
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z = addZombie(g, zombie(8, 0, { sees = false }))
    run(g, p, 1)
    fire(g, "OnWeaponHitCharacter", p, z, nil, 0.5)
    idle(g, 3)
    z.sees = true
    local at = g.t
    run(g, p, 5)
    check("old hit: hesitates again", z.firstAct == nil, z.firstAct)
    run(g, p, 2)
    check("old hit: charges on time", z.firstAct ~= nil and near(z.firstAct - at, 6.0, 0.4), z.firstAct and z.firstAct - at)
end

-- ------------------------------------------------------------------ 0.4.0: how the player moves
-- the time a zombie at 8 tiles takes to charge a player who moves this way (nil: never within `seconds`)
local function timeToCharge(level, seconds, setup, opts)
    opts = opts or {}
    local g = newGame(opts.side or "solo", opts.sandbox)
    local p = player(0, 0, { worn = opts.worn or BOTH, level = level })
    g.players[1] = p
    setup(p)
    fire(g, "OnTick", 0)   -- the walk of the dead is taken on before any zombie looks
    local z = addZombie(g, zombie(opts.at or 8, 0))
    run(g, p, seconds)
    return z.firstAct, g, p, z
end
local function walking(p) p.moving = true; p.md = { DeadhideNoShuffle = true } end
local function shuffling(p) p.moving = true end
local function standing() end

-- 33. the walk of the dead, by level: learned at 3, longer and longer, never seen at 10
do
    for _, c in ipairs({ { 3, 6.25 }, { 5, 11.67 }, { 7, 22.5 }, { 9, 55 } }) do
        local t = timeToCharge(c[1], c[2] + 2, shuffling)
        check("walk of the dead, level " .. c[1] .. ": " .. c[2] .. " s", near(t, c[2], 0.4), t)
    end
    check("walk of the dead, level 10: never", timeToCharge(10, 90, shuffling) == nil)
    check("walk of the dead, level 10, next to a zombie: never", timeToCharge(10, 30, shuffling, { at = 0.6 }) == nil)
    local t = timeToCharge(2, 5, shuffling)
    check("level 2: not learned, a walk like the living (4 / 1.5 s)", near(t, 2.67, 0.15), t)
    t = timeToCharge(10, 40, shuffling, { worn = { "Deadhide.HidePoncho" } })
    check("level 10, one piece: 6 / 0.1 s, not seen in 40 s", t == nil, t)
end

-- 34. level 10, walking like the living: a camouflaged player like another (12 / 1.5 = 8 s), and stopping once a
-- zombie charges does not make it forget at once
do
    local t, g, p, z = timeToCharge(10, 9, walking)
    check("level 10, walking like the living: charges at about 8 s", near(t, 8, 0.2), t)
    p.moving = false
    local before = z.acted
    run(g, p, 5)
    check("level 10: stopping does not end the charge at once", z.acted - before >= 5 * FPS - 5, z.acted - before)
    run(g, p, 10)
    before = z.acted
    run(g, p, 3)
    check("level 10: acting dead long enough does (its look has faded)", z.acted == before, z.acted - before)
    local near1 = timeToCharge(10, 1, walking, { at = 1 })
    check("level 10, walking like the living: seen at once at 1 tile", near1 ~= nil and near1 <= 3 / FPS, near1)
    local _, g2, p2, z2 = timeToCharge(10, 0.5, walking, { at = 1 })
    p2.moving = false
    before = z2.acted
    run(g2, p2, 5)
    check("level 10, bumped into a zombie, then still: it keeps charging", z2.acted - before >= 5 * FPS - 5,
        z2.acted - before)
end

-- 35. standing still, and the distance at which a zombie sees at once
do
    local t = timeToCharge(5, 15, standing)
    check("level 5, still: 14 s", near(t, 14, 0.3), t)
    check("level 0, still, at 2 tiles: hesitates", timeToCharge(0, 2, standing, { at = 2 }) == nil)
    t = timeToCharge(0, 1, walking, { at = 2 })
    check("level 0, walking, at 2 tiles: seen at once", t ~= nil and t <= 3 / FPS, t)
    check("level 9, walk of the dead, at 0.7 tile: hesitates", timeToCharge(9, 5, shuffling, { at = 0.7 }) == nil)
end

-- 36. what else is a posture: driving is a walk of the living, sitting in a stopped car is not; aiming on the move too
do
    local g = newGame("solo")
    local G = g.Deadhide.Gait
    local p = player(0, 0, { worn = BOTH, level = 10 })
    G.refresh(p, g.time)
    p.vehicle = { isEngineRunning = function() return true end }
    check("driving: walk", G.posture(p) == "walk", G.posture(p))
    p.vehicle = { isEngineRunning = function() return false end }
    check("engine off: still", G.posture(p) == "still", G.posture(p))
    p.vehicle = nil
    p:setVariable("HorseRiding", true)         -- Horse Mod: the rider is carried, isPlayerMoving() is false
    check("on a horse: walk", G.posture(p) == "walk", G.posture(p))
    p:setVariable("HorseGallop", true)
    check("on a galloping horse: run", G.posture(p) == "run", G.posture(p))
    p:setVariable("HorseRiding", false)
    check("off the horse: still", G.posture(p) == "still", G.posture(p))
    p:setVariable("HorseGallop", false)
    p.moving = true
    check("on the move: shuffle", G.posture(p) == "shuffle", G.posture(p))
    p.aiming = true
    check("on the move, aiming: walk", G.posture(p) == "walk", G.posture(p))
    p.aiming, p.sneaking = false, true
    check("on the move, crouched: crouch", G.posture(p) == "crouch", G.posture(p))
    p.running = true
    check("running: run", G.posture(p) == "run", G.posture(p))
end

-- 37. the animation variables, the key, the menu and the message of the first time
do
    local g = newGame("solo")
    local G = g.Deadhide.Gait
    local p = player(0, 0, { worn = {}, level = 5 })
    g.players[1] = p
    local function second() for _ = 1, 60 do g.time = g.time + 1000 / FPS; fire(g, "OnTick", 0) end end
    second()
    check("no piece worn: the game's walk", not p:getVariableBoolean("DeadhideShuffle") and #g.halo == 0)
    p.worn = BOTH
    second()
    check("piece worn, level 5: the walk of the dead", p.vars.DeadhideShuffle == true and p.vars.DeadhideGait == G.STYLE)
    check("told once", #g.halo == 1 and g.halo[1] == "IGUI_Deadhide_ShuffleLearned", #g.halo)
    local sets = p.sets
    second()
    check("variables set only when they change", p.sets == sets, p.sets - sets)
    local slow = p.vars.DeadhideGaitSpeed
    p.vars.WalkInjury = -1
    second()
    check("a wounded leg slows it", p.vars.DeadhideGaitSpeed < slow, p.vars.DeadhideGaitSpeed)
    p.vars.WalkInjury = 0
    p.level = 10
    second()
    do   -- overloaded: the game's walk slows down, and the dead do not go faster than that
        local at = {}
        for i, w in ipairs({ 0.8, 0.4, 0.28, 0 }) do
            at[i] = G.speed({ getVariableFloat = function(_, n, d) return n == "WalkSpeed" and w or d end }, 10) * 1.34
        end
        check("level 10, unloaded: 1.25 tiles a second", near(at[1], 1.25, 0.04), at[1])
        check("half the walk (1 tile a second): not faster", at[2] <= 1.04 and at[2] > 0.9, at[2])
        check("heavily loaded (0.7 tile a second): not faster", at[3] <= 0.74 and at[3] > 0.6, at[3])
        check("never stopped", at[4] > 0.4, at[4])
    end
    check("faster at level 10", p.vars.DeadhideGaitSpeed > slow, p.vars.DeadhideGaitSpeed)
    fire(g, "OnKeyPressed", 99)
    check("another key: nothing", p.vars.DeadhideShuffle == true)
    fire(g, "OnKeyPressed", 10)
    check("the key: off at once", p.vars.DeadhideShuffle == false and p.vars.DeadhideGait == "")
    second()
    check("off stays off", p.vars.DeadhideShuffle == false)
    local added = {}
    local context = { addOption = function(_, text, target, fn) table.insert(added, { text, target, fn }) end }
    local worn = { class = "InventoryItem", getFullType = function() return "Deadhide.HideMask" end }
    fire(g, "OnFillInventoryObjectContextMenu", 0, context, { worn })
    fire(g, "OnFillInventoryObjectContextMenu", 0, context, { { items = { worn, worn } } })
    check("menu of a worn piece", #added == 2 and added[1][1] == "ContextMenu_Deadhide_WalkDead", #added)
    added[1][3](added[1][2])
    check("menu: on again", p.vars.DeadhideShuffle == true)
    p.level = 2
    second()
    added = {}
    fire(g, "OnFillInventoryObjectContextMenu", 0, context, { worn })
    check("level 2: no menu, the game's walk", #added == 0 and p.vars.DeadhideShuffle == false)
    local halo = #g.halo
    fire(g, "OnKeyPressed", 10)
    check("level 2: the key does nothing", #g.halo == halo and p.md.DeadhideNoShuffle == nil)
end

-- 38. multiplayer: this game says how its player walks when that changes, and shows the others as the server says
do
    local g = newGame("client")
    local p = player(0, 0, { worn = {}, level = 5 })
    p.id = 1
    local other = player(5, 0, { worn = {}, isLocal = false })
    other.id = 2
    g.players[1], g.online = p, { p, other }
    local function second() for _ = 1, 60 do g.time = g.time + 1000 / FPS; fire(g, "OnTick", 0) end end
    local function count(command) local n, last = 0, nil
        for _, m in ipairs(g.sent) do if m.command == command then n, last = n + 1, m.args end end
        return n, last end
    second()
    check("asks once how the others walk", count("gaits") == 1, count("gaits"))
    check("asks before it says anything of its own", g.sent[1].command == "gaits", g.sent[1].command)
    check("nothing to say while it walks like the living", count("gait") == 0, count("gait"))
    p.worn = BOTH
    second() second()
    local n, last = count("gait")
    check("says it walks like the dead, once", n == 1 and last.on == true and last.style == g.Deadhide.Gait.STYLE, n)
    n, last = count("choice")
    check("the server keeps that the walk was learned", n == 1 and last.told == true and last.off == false, n)
    fire(g, "OnKeyPressed", 10)
    second()
    n, last = count("choice")
    check("the server keeps the choice to walk like the living", n == 2 and last.off == true and last.told == true, n)
    fire(g, "OnKeyPressed", 10)
    second()
    n, last = count("choice")
    check("and the choice to walk like the dead", n == 3 and last.off == false, n)
    -- 0.4.4: the game may deliver two messages the other way round: two presses in a row send the last choice alone
    fire(g, "OnKeyPressed", 10)
    fire(g, "OnKeyPressed", 10)
    fire(g, "OnKeyPressed", 10)
    second()
    second()
    n, last = count("choice")
    check("three presses in a row: one message, the last choice", n == 4 and last.off == true, n)
    fire(g, "OnKeyPressed", 10)
    second()
    g.sent = {}
    p.level = 10
    second()
    n, last = count("gait")
    check("says its new speed at a higher level", n == 1 and last.on == true and near(last.speed, 0.95, 1e-6), n)
    local reborn = player(0, 0, { worn = {}, level = 0 })   -- a new character, the same connection
    reborn.id, g.players[1], g.online[1] = 1, reborn, reborn
    second()
    n, last = count("gait")
    check("says when it stops, even for a new character after a death", n == 2 and last.on == false, n)
    fire(g, "OnServerCommand", "Deadhide", "gaits", { list = { { id = 2, on = true, style = "3", speed = 0.9 } } })
    second()
    check("the other player walks like the dead here", other.vars.DeadhideShuffle == true and other.vars.DeadhideGait == "3"
        and near(other.vars.DeadhideGaitSpeed, 0.9, 1e-6))
    other.vars = nil   -- the copy taken out of the world and put back
    second()
    check("a copy put back gets it again", other.vars ~= nil and other.vars.DeadhideShuffle == true)
    fire(g, "OnServerCommand", "Deadhide", "gait", { id = 2, on = false, style = "3", speed = 0.9 })
    second()
    check("and stops when the server says so", other.vars.DeadhideShuffle == false)
    fire(g, "OnServerCommand", "Deadhide", "gait", { id = 1, on = true, style = "1", speed = 1 })
    second()
    check("this game's own player is not moved by a message", reborn:getVariableBoolean("DeadhideShuffle") == false)
end

-- 38e. 0.4.4: the list of the walks read after a newer walk: the newer one stays
do
    local g = newGame("client")
    local p, other = player(0, 0, { worn = {}, level = 5 }), player(5, 0, { worn = {}, isLocal = false })
    p.id, other.id = 1, 2
    g.players[1], g.online = p, { p, other }
    local function second() for _ = 1, 60 do g.time = g.time + 1000 / FPS; fire(g, "OnTick", 0) end end
    second()
    fire(g, "OnServerCommand", "Deadhide", "gait", { id = 2, on = false, style = "3", speed = 0.9, n = 8 })
    fire(g, "OnServerCommand", "Deadhide", "gaits", { list = { { id = 2, on = true, style = "3", speed = 0.9, n = 7 } } })
    second()
    check("an old list does not bring an old walk back", not (other.vars and other.vars.DeadhideShuffle))
    fire(g, "OnServerCommand", "Deadhide", "gait", { id = 2, on = true, style = "3", speed = 0.9, n = 9 })
    second()
    check("a newer walk is shown", other.vars ~= nil and other.vars.DeadhideShuffle == true)
end

-- 38b. already dressed when the game joins: the server forgets its walk when it answers "gaits", so it must hear of it after
do
    local g = newGame("client")
    local p = player(0, 0, { worn = BOTH, level = 5 })
    p.id = 1
    g.players[1], g.online = p, { p }
    for _ = 1, 60 do g.time = g.time + 1000 / FPS; fire(g, "OnTick", 0) end
    local order = {}
    for _, m in ipairs(g.sent) do if m.command == "gait" or m.command == "gaits" then order[#order + 1] = m.command end end
    check("joining already dressed: asks, then says how it walks", table.concat(order, " ") == "gaits gait",
        table.concat(order, " "))
    -- 0.4.3: not in the same tick: the game may deliver the two messages the other way round
    g = newGame("client")
    p = player(0, 0, { worn = BOTH, level = 5 })
    p.id = 1
    g.players[1], g.online = p, { p }
    local at = {}
    for _ = 1, 60 do
        g.time = g.time + 1000 / FPS
        fire(g, "OnTick", 0)
        for _, m in ipairs(g.sent) do at[m.command] = at[m.command] or g.time end
    end
    check("joining already dressed: half a second between the two", at.gait and at.gait - at.gaits >= 500,
        tostring(at.gait and at.gait - at.gaits))
end

-- 38d. the second player of a split screen: the server clears the first one's id only, so this one is always said
do
    local g = newGame("client")
    local p, q = player(0, 0, { worn = {}, level = 0 }), player(1, 0, { worn = {}, level = 0 })
    p.id, q.id, q.num = 1, 2, 1
    g.players[1], g.players[2], g.online = p, q, { p, q }
    for _ = 1, 120 do g.time = g.time + 1000 / FPS; fire(g, "OnTick", 0) end
    local n = 0
    for _, m in ipairs(g.sent) do if m.command == "gait" and m.args.on == false then n = n + 1 end end
    check("second local player walking like the living: said once", n == 1, n)
end

-- 38c. walking like the dead, but the walk played is another one: seen like the living
do
    local g = newGame("solo")
    local G = g.Deadhide.Gait
    local p = player(0, 0, { worn = BOTH, level = 10 })
    g.players[1] = p
    for _ = 1, 60 do g.time = g.time + 1000 / FPS; fire(g, "OnTick", 0) end
    p.moving = true
    check("level 10, walking like the dead", G.posture(p) == "shuffle", G.posture(p))
    p.dragging = true
    check("dragging a body: walks like the living", G.posture(p) == "walk", G.posture(p))
    p.dragging, p.vars.inTrees = nil, true
    check("through the trees: walks like the living", G.posture(p) == "walk", G.posture(p))
    p.moving = false
    check("standing still in the trees: still", G.posture(p) == "still", G.posture(p))
end

-- 39. a zombie already lunging when the player acts dead at level 10: stopped like a walking one, and forgets him
for _, side in ipairs({ "solo", "client" }) do
    local g = newGame(side)
    local p = player(0, 0, { worn = BOTH, level = 10 })
    local z = addZombie(g, zombie(3, 0))
    z.walking, z.lunging, z.target, z.spottedLast, z.bonus = true, true, p, p, BONUS_SPOT
    run(g, p, 3)
    check(side .. ": a lunging zombie stops for an invisible player", not z.walking and z.closest > 2.8, z.closest)
    z.attacking = true   -- the rest of its lunge brought it to strike
    run(g, p, 0.1)
    check(side .. ": the strike of a zombie that hesitates is stopped", not z.attacking and z.cancelled == 1, z.cancelled)
    p.running = true
    run(g, p, 1)
    check(side .. ": and charges again if he runs", z.walking, z.closest)
    p.running, z.attacking = false, true
    run(g, p, 0.1)
    check(side .. ": the strike of a zombie that charges is its own", z.attacking and z.cancelled == 1, z.cancelled)
    local a = addZombie(g, zombie(2, 0))   -- already striking when it first meets the hide
    a.attacking, a.target = true, p
    run(g, p, 0.1)
    check(side .. ": a strike begun before the hide is left alone", a.attacking, a.cancelled)
end

-- 39b. a zombie on its way to a noise passes an invisible player: it walks on to the noise, even when its sighting has
-- turned it toward him; one that came for him is stopped, and it turns on him if he runs
do
    local g = newGame("solo")
    local p = player(0, 0, { worn = BOTH, level = 10 })
    g.players[1] = p
    local early, late = addZombie(g, zombie(6, 1)), addZombie(g, zombie(6, 2))
    local comes = addZombie(g, zombie(6, -1))
    for _, z in ipairs({ early, late }) do
        z.walking, z.goal, z.sees = true, { x = -6, y = z.y }, false
    end
    late.repath = 3   -- its sighting turns it toward the player 3 s later only
    comes.walking, comes.target, comes.spottedLast, comes.bonus = true, p, p, BONUS_SPOT
    run(g, p, 0.7)    -- they walk to the noise, the player is not in sight yet
    early.sees, late.sees = true, true
    run(g, p, 5)
    check("drawn by a noise, sees an invisible player: walks on", early.walking and early.x < 1, early.x)
    check("the same when the sighting comes back later", late.walking and late.x < 1, late.x)
    check("its way is given back once per turn, not each frame", early.sounds <= 2 and late.sounds <= 2,
        early.sounds .. "/" .. late.sounds)
    check("one that came for the player is stopped", not comes.walking and comes.x > 5, comes.x)
    p.running = true
    run(g, p, 0.6)
    check("he runs: the ones that see him leave the noise for him", early.goal == nil and early.walking and late.goal == nil
        and late.walking, tostring(early.goal) .. "/" .. tostring(late.goal))
end
do
    local g = newGame("solo")
    local p = player(0, 0, { worn = BOTH, level = 5 })
    g.players[1] = p
    local z = addZombie(g, zombie(6, 1))
    z.walking, z.goal = true, { x = -6, y = 1 }
    run(g, p, 1.5)
    check("level 5: a zombie drawn by a noise still stops and looks", not z.walking and g.Camo.stats.errands == 0, z.x)
end

-- 39c. zombies standing before an invisible player, then a noise calls them: they go. One held up on its way (a fence, a
-- door) for longer than its note lasts goes on. One that strikes at the player in passing is stopped like the others.
for _, side in ipairs({ "solo", "client" }) do
    local g = newGame(side)
    local p = player(0, 0, { worn = BOTH, level = 10 })
    g.players[1] = p
    -- called on a frame when it sees the player, and on one when it has just dropped him; the walk started or only asked
    local all = {}
    for i = 1, 4 do all[i] = addZombie(g, zombie(4, i - 2.5)) end
    run(g, p, 3)
    all[1]:pathToSound(14, all[1].y)
    all[2]:hears(14, all[2].y)
    frame(g, p)
    all[3]:pathToSound(14, all[3].y)
    all[4]:hears(14, all[4].y)
    run(g, p, 2)
    for i, z in ipairs(all) do
        check(side .. ": a noise calls a zombie that stood before an invisible player: it goes (" .. i .. ")", z.x > 5, z.x)
    end
end
do
    local g = newGame("solo")
    local p = player(0, 0, { worn = BOTH, level = 10 })
    g.players[1] = p
    local z = addZombie(g, zombie(4, 1))
    z.walking, z.goal, z.sees = true, { x = -10, y = 1 }, false
    run(g, p, 0.7)
    z.sees = true
    run(g, p, 1)
    local isState, x = z.isCurrentState, z.x
    z.isCurrentState = function() return false end   -- climbing a fence: none of the states looked at
    run(g, p, 2.5)
    z.isCurrentState, z.x = isState, x
    run(g, p, 3)
    check("held up 2.5 s on its way to a noise: goes on", z.walking and z.x < x - 1, z.x)
    z.attacking, z.target = true, p
    run(g, p, 0.3)
    check("drawn by a noise, strikes at an invisible player in passing: stopped", not z.attacking, z.cancelled)
end
for _, side in ipairs({ "solo", "client" }) do
    local g = newGame(side)   -- level 10, but walking like the living: seen, so a noise does not free the zombie
    local p = player(0, 0, { worn = BOTH, level = 10 })
    p.moving, p.md = true, { DeadhideNoShuffle = true }
    g.players[1] = p
    local a, b = addZombie(g, zombie(6, 1)), addZombie(g, zombie(6, 2))
    run(g, p, 1)
    a:pathToSound(14, 1)
    frame(g, p)
    b:pathToSound(14, 2)
    run(g, p, 2)
    check(side .. ": a zombie that looks at a visible player does not leave for a noise", a.x < 6.5 and b.x < 6.5, a.x .. "/" .. b.x)
end

-- 39d. options at their ends: a look set to fade slowly lasts longer than 30 s out of sight; with a hesitation of 0, a
-- zombie that charged still loses a player who becomes invisible; in the rain, a vehicle keeps the pieces dry
for _, forget in ipairs({ 0, 0.1 }) do
    local g = newGame("solo", { ForgetPerSecond = forget })
    local p = player(0, 0, { worn = BOTH, level = 5 })
    p.moving, p.md = true, { DeadhideNoShuffle = true }
    g.players[1] = p
    local z = addZombie(g, zombie(8, 0))
    addZombie(g, zombie(500, 500, { sees = false }))   -- another zombie of the world: the purge runs
    run(g, p, 6)
    check("forget " .. forget .. ": it has charged", z.firstAct ~= nil, z.firstAct)
    z.sees, z.target, z.spottedLast, z.bonus, z.walking, z.firstAct, z.x = false, nil, nil, 0, false, nil, 8
    run(g, p, 36)
    z.sees = true
    local back = g.t
    run(g, p, 8)
    local after = z.firstAct and z.firstAct - back
    check("forget " .. forget .. ": seen again 36 s later, it has not started from nothing", after and after < 2, after)
end
do
    local g = newGame("solo")
    local p = player(0, 0, { worn = BOTH, level = 5 })
    g.players[1] = p
    local z = addZombie(g, zombie(8, 0))
    addZombie(g, zombie(500, 500, { sees = false }))
    p.moving, p.md = true, { DeadhideNoShuffle = true }
    run(g, p, 6)
    z.sees, z.target, z.spottedLast, z.bonus, z.walking, z.firstAct, z.x = false, nil, nil, 0, false, nil, 8
    run(g, p, 40)
    z.sees = true
    local back = g.t
    run(g, p, 8)
    local after = z.firstAct and z.firstAct - back
    check("forget 0.5: 40 s later, it starts again from nothing", after and after > 4, after)
end
do
    local g = newGame("solo", { Hesitation0 = 0, Hesitation10 = 0 })
    local p = player(0, 0, { worn = BOTH, level = 10 })
    p.moving, p.md = true, { DeadhideNoShuffle = true }
    g.players[1] = p
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 1)
    check("hesitation 0: charges the one it sees at once", z.firstAct ~= nil and z.firstAct < 0.2, z.firstAct)
    p.moving, z.x, z.walking = false, 8, false
    run(g, p, 2)
    local acted = z.acted
    run(g, p, 3)
    check("hesitation 0: loses the player once he is invisible", z.acted == acted, z.acted - acted)
end
do
    local g = newGame("solo")
    g.rain = 1
    local p = player(0, 0, { worn = BOTH, level = 10 })
    p.outside, p.vehicle = true, {}
    local inside = g.Deadhide.settings(p)
    check("rain on the vehicle he sits in: full power, invisible", near(inside.power, 1.0, 1e-6) and inside.canVanish,
        inside.power)
end

-- 39e. a horde on its way to a noise; the player, level 10 and walking like the dead, aims or crosses a tree for half a
-- second: the zombies stop to look, and go on to the noise once he acts dead again
for _, what in ipairs({ "aims", "crosses a tree" }) do
    local g = newGame("solo")
    local p = player(0, 0, { worn = BOTH, level = 10 })
    g.players[1], p.moving, p.vars = p, true, {}
    local horde = {}
    for i = 1, 6 do
        local z = addZombie(g, zombie(5 + i * 0.3, i - 3.5))
        z.walking, z.goal, z.sees = true, { x = -12, y = i - 3.5 }, false
        horde[i] = z
    end
    run(g, p, 0.7)
    for _, z in ipairs(horde) do z.sees = true end
    run(g, p, 2)
    p.aiming, p.vars.inTrees = what == "aims", what ~= "aims"
    run(g, p, 0.5)
    local stopped = 0
    for _, z in ipairs(horde) do if not z.walking then stopped = stopped + 1 end end
    check(what .. " for half a second: the horde stops to look", stopped == 6, stopped)
    p.aiming, p.vars.inTrees = false, false
    run(g, p, 30)
    local there = 0
    for _, z in ipairs(horde) do if z.x < -10 then there = there + 1 end end
    check(what .. " for half a second: then the horde goes on to the noise", there == 6, there)
end

-- 39f. a zombie that walked past an invisible player climbs a fence, or lies on the ground, when he runs: it is not cut
-- there (it could stay stuck), and turns on him once it walks again
do
    local g = newGame("solo")
    local p = player(0, 0, { worn = BOTH, level = 10 })
    g.players[1] = p
    local z = addZombie(g, zombie(4, 1))
    z.walking, z.goal, z.sees = true, { x = -30, y = 1 }, false
    run(g, p, 0.7)
    z.sees = true
    run(g, p, 5)
    z.sees = false                                   -- its back to him
    run(g, p, 5)
    local cut = 0
    local isState, change = z.isCurrentState, z.changeState
    z.isCurrentState = function() return false end   -- on the fence: none of the states looked at
    z.changeState = function(self, st) cut = cut + 1; return change(self, st) end
    p.running, z.sees = true, true
    run(g, p, 1)
    check("he runs while it climbs a fence: not cut", cut == 0, cut)
    z.isCurrentState, z.changeState = isState, nil
    local x = z.x
    run(g, p, 2)
    check("he runs while it climbs a fence: it comes for him afterwards", z.goal == nil and z.walking and z.x > x, z.x)
end

-- 39g. a zombie that charges goes on when the hide gets better under its eyes: out of the rain, a second piece put on
do
    local cases = {
        { "out of the rain, into a house", 5, function(g, p) g.rain, p.outside = 1, true end,
            function(_, p) p.outside = false end },
        { "out of the rain, into a car", 10, function(g, p) g.rain, p.outside = 1, true end,
            function(_, p) p.vehicle = { isEngineRunning = function() return false end } end },
        { "the poncho put on after the mask", 5, function(_, p) p.worn = { "Deadhide.HideMask" } end,
            function(_, p) p.worn = BOTH end },
    }
    for _, c in ipairs(cases) do
        local g = newGame("solo")
        local p = player(0, 0, { worn = BOTH, level = c[2] })
        g.players[1], p.moving, p.md = p, true, { DeadhideNoShuffle = true }
        c[3](g, p)
        local z = addZombie(g, zombie(20, 0))
        run(g, p, 9)
        local stops = z.stops
        check(c[1] .. ": it had charged", z.walking and z.firstAct ~= nil, z.firstAct)
        c[4](g, p)
        run(g, p, 3)
        check(c[1] .. ": its charge goes on", z.walking and z.stops == stops, z.stops - stops)
    end
end

-- 39h. a slow computer: at 5 to 7 frames a second a look still adds up, though a zombie that hesitates sees the player
-- every other frame only
for _, fps in ipairs({ 60, 7, 5 }) do
    FPS = fps
    local g = newGame("solo")
    local p = player(0, 0, { worn = BOTH, level = 5 })
    g.players[1], p.moving, p.md = p, true, { DeadhideNoShuffle = true }
    fire(g, "OnTick", 0)
    local z = addZombie(g, zombie(40, 0))
    z.blinks = true
    run(g, p, 12)
    check(fps .. " frames a second: level 5, walking, charged after about 4.7 s", near(z.firstAct, 4.7, 0.6), z.firstAct)
end
FPS = 60

-- 39i. standing still with the run toggled on, or its key held: a player who does not move does not run
do
    local g = newGame("solo")
    local p = player(0, 0, { worn = BOTH, level = 10 })
    g.players[1] = p
    local z = addZombie(g, zombie(8, 0))
    run(g, p, 1)
    p.running, p.onSpot = true, true
    run(g, p, 5)
    check("still, the run toggled on: not given away", z.firstAct == nil and g.Camo.stats.witnesses == 0, z.firstAct)
    p.onSpot = false
    run(g, p, 0.5)
    check("and given away once he runs", z.firstAct ~= nil and g.Camo.stats.witnesses == 1, z.firstAct)
end

-- 39j. a zombie that was hesitating is shot from afar: it staggers, then charges (it used to stand still for 9 s: set
-- walking while it staggered, it was believed to be on its way)
for _, level in ipairs({ 5, 10 }) do
    local g = newGame("solo")
    local p = player(0, 0, { worn = BOTH, level = level })
    g.players[1] = p
    local z = addZombie(g, zombie(9, 0))
    local isState = z.isCurrentState
    z.isCurrentState = function(self, st) return not self.staggers and isState(self, st) end
    run(g, p, 1)
    fire(g, "OnWeaponHitCharacter", p, z, nil, 0.5)
    z.staggers = true
    for _ = 1, math.floor(0.8 * FPS) do
        frame(g, p)
        z.walking, z.pending = false, false
    end
    z.staggers = false
    run(g, p, 0.3)
    check("level " .. level .. ": shot while it hesitated, it charges once it stands again", z.walking, z.kicks)
end

-- 39k. split screen: two players in hides walk past each other before a zombie, which turns to the nearer one. Its look
-- at each of them adds up, and it remembers which one struck it
do
    local function frame2(g, z, a, b)   -- the game's sight: the nearest player seen
        g.time, g.t = g.time + 1000 / FPS, g.t + 1 / FPS
        fire(g, "OnTick", 0)
        z.t = g.t
        fire(g, "OnZombieUpdate", z)
        if z.target then z.acted, z.firstAct, z.on = z.acted + 1, z.firstAct or g.t, z.target end
        z.pending = false
        z.target = z:DistToSquared(a) <= z:DistToSquared(b) and a or b
        z.spottedLast, z.bonus = z.target, BONUS_SPOT
    end
    local g = newGame("solo")
    local paid = 0
    g.Deadhide.Server = { slipped = function(_, c) for _, n in pairs(c) do paid = paid + n end end }
    local a, b = player(0, -0.5, { worn = BOTH, level = 5 }), player(0, 0.5, { worn = BOTH, level = 5 })
    for _, p in ipairs({ a, b }) do p.moving, p.md = true, { DeadhideNoShuffle = true } end
    g.players = { a, b }
    local z = addZombie(g, zombie(8, 0))
    for _ = 1, 30 * FPS do
        a.x = math.sin(2 * math.pi * g.t / 6) * 0.6   -- one in front, then the other, every 3 s
        b.x = -a.x
        frame2(g, z, a, b)
    end
    check("two players walk past each other: charged all the same", near(z.firstAct, 8.7, 1.5), z.firstAct)
    check("and one hesitation each pays", paid == 2, paid)

    g = newGame("solo")
    a, b = player(0, 0, { worn = BOTH, level = 10 }), player(-6, 0, { worn = BOTH, level = 10 })
    g.players = { a, b }
    z = addZombie(g, zombie(3, 0))
    frame2(g, z, a, b)
    fire(g, "OnWeaponHitCharacter", a, z, nil, 0.5)
    for _ = 1, 2 * FPS do frame2(g, z, a, b) end
    b.x = 2
    for _ = 1, FPS / 2 do frame2(g, z, a, b) end
    b.x = -6
    z.on = nil
    for _ = 1, 3 * FPS do frame2(g, z, a, b) end
    check("it still charges the one who struck it after the other walked between them", z.on == a)
    fire(g, "OnWeaponHitCharacter", b, z, nil, 0.5)
    z.on = nil
    for _ = 1, FPS do frame2(g, z, a, b) end
    check("struck by both, it charges either", z.on == a)

    -- the time spent looking at one is not time spent looking at the other
    g = newGame("solo")
    a, b = player(0, 0, { worn = BOTH, level = 9 }), player(-6, 0, { worn = BOTH, level = 9 })
    for _, p in ipairs({ a, b }) do p.moving, p.md = true, { DeadhideNoShuffle = true } end
    g.players = { a, b }
    z = addZombie(g, zombie(15, 0))
    for _ = 1, FPS / 2 do frame2(g, z, a, b) end
    local before = g.Camo.lookOf(z)
    local was = before.look
    b.x = 6
    for _ = 1, 1.8 * FPS do frame2(g, z, a, b) end
    b.x = -6
    for _ = 1, 3 do frame2(g, z, a, b) end
    check("back to the first player: his look has not grown meanwhile", before.target == a
        and g.Camo.lookOf(z) == before and was > 0.5 and before.look <= was + 0.1, was .. " -> " .. before.look)
end

-- 39k2. split screen: a zombie saw one of them run, looks at the other for a moment, then loses sight of both for 45 s: it
-- still remembers the one who ran
for _, other in ipairs({ false, true }) do
    local g = newGame("solo")
    local a, b = player(0, 0, { worn = BOTH, level = 5 }), player(0, 2, { worn = BOTH, level = 5 })
    g.players = { a, b }
    local z = addZombie(g, zombie(15, 0))
    a.running = true
    run(g, a, 1)
    a.running, z.sees = false, false
    for _ = 1, other and FPS / 2 or 0 do
        z.target, z.spottedLast, z.bonus = b, nil, 0
        frame(g, a)
    end
    for _ = 1, 45 * FPS do
        z.target, z.spottedLast, z.bonus = nil, nil, 0
        frame(g, a)
    end
    z.target = a
    fire(g, "OnZombieUpdate", z)
    check("a witness that " .. (other and "looked at the other player since" or "saw nobody since")
        .. ": it charges the one who ran", z.target == a)
end

-- 39l. a charge makes it forget the noise it was going to: a player who acts dead a minute later does not send it back
for _, how in ipairs({ "too close", "running" }) do
    local g = newGame("solo")
    local p = player(0, 0, { worn = BOTH, level = 10 })
    g.players[1], p.md = p, {}
    local z = addZombie(g, zombie(6, 0))
    z.blinks, z.goal, z.walking, z.inPath, z.sees = true, { x = 6, y = -80 }, true, true, false
    run(g, p, 1)
    z.sees = true
    run(g, p, 1)
    p.moving, p.md.DeadhideNoShuffle = true, true
    run(g, p, 1)                                    -- it stops to look
    check(how .. ": where it was going is kept", g.Camo.lookOf(z).back ~= nil)
    p.running = how == "running"
    for _ = 1, 10 * FPS do
        z.x, z.y = how == "running" and 6 or 1, 0
        frame(g, p)
    end
    p.running, p.moving, p.md.DeadhideNoShuffle = false, false, nil
    local back = false
    for _ = 1, 150 * FPS do
        frame(g, p)
        back = back or z.goal ~= nil and z.goal.y == -80
    end
    check(how .. ": after the charge it does not go back to the old noise", not back)
end

-- 39m. a zombie the game updates every 8 or 16 frames only: its look adds up like the others'
for _, every in ipairs({ 1, 2, 4, 8, 16 }) do
    local g = newGame("solo")
    local p = player(0, 0, { worn = BOTH, level = 5 })
    g.players[1], p.moving, p.md = p, true, { DeadhideNoShuffle = true }
    local z = addZombie(g, zombie(40, 0))
    z.blinks, g.every = true, every
    fire(g, "OnTick", 0)
    local from, charged = g.Camo.now(), nil
    for _ = 1, 12 * FPS / every do
        idle(g, (every - 1) / FPS)
        frame(g, p)
        charged = charged or z.firstAct and (g.Camo.now() - from) / 1000
    end
    check("updated every " .. every .. " frames: level 5, walking, charged after about 4.7 s", near(charged, 4.9, 0.5), charged)
end

-- 39n. a player who gave himself away and stays in sight: the zombie does not stop short when WitnessSeconds are over
do
    local g = newGame("solo", { WitnessSeconds = 5 })
    local p = player(0, 0, { worn = BOTH, level = 5 })
    g.players[1] = p
    local z = addZombie(g, zombie(40, 0))
    p.running = true
    run(g, p, 0.5)
    p.running = false
    local stops = z.stops
    run(g, p, 15)
    check("witness, still in sight after WitnessSeconds: its charge goes on", z.walking and z.stops == stops, z.stops - stops)

    g = newGame("solo", { WitnessSeconds = 5 })
    p = player(0, 0, { worn = BOTH, level = 5 })
    g.players[1] = p
    z = addZombie(g, zombie(40, 0))
    run(g, p, 0.5)
    fire(g, "OnWeaponHitCharacter", p, z, nil, 0.5)
    run(g, p, 1)
    stops = z.stops
    run(g, p, 15)
    check("struck, still in sight after WitnessSeconds: its charge goes on", z.walking and z.stops == stops, z.stops - stops)

    g = newGame("solo", { WitnessSeconds = 0 })
    p = player(0, 0, { worn = BOTH, level = 5 })
    g.players[1] = p
    z = addZombie(g, zombie(40, 0))
    p.running = true
    run(g, p, 0.5)
    p.running, stops = false, z.stops
    run(g, p, 5)
    check("WitnessSeconds at 0: the same", z.walking and z.stops == stops, z.stops - stops)
end

-- 39o. single player, time sped up: the look follows the game's speed, like the zombies' steps
do
    local g = newGame("solo")
    local p = player(0, 0, { worn = BOTH, level = 5 })
    g.players[1], p.moving, p.md = p, true, { DeadhideNoShuffle = true }
    g.speed = 5
    local z = addZombie(g, zombie(40, 0))
    run(g, p, 3)
    check("time at x5: charged five times sooner", near(z.firstAct, 0.95, 0.2), z.firstAct)
end

-- 39p. the last piece comes off while a zombie is held up: it sets off at once, not when the game's own delay ends
for _, how in ipairs({ "the hide taken off", "the other player, in no hide", "the other player, running" }) do
    local g = newGame("solo")
    local a, b = player(0, 0, { worn = BOTH, level = 9 }), player(0, 1, { worn = BOTH, level = 9 })
    g.players = { a, b }
    a.moving, a.sneaking = true, true
    local z = addZombie(g, zombie(8, 0))
    run(g, a, 2)
    check(how .. ": held up before", not z.walking)
    if how == "the hide taken off" then
        a.worn, b = {}, a
    elseif how == "the other player, in no hide" then
        b.worn = {}
    else
        b.running = true
    end
    run(g, b, 1)
    check(how .. ": the zombie sets off within a second", z.walking)
end

-- 39q. few frames a second, a zombie the game updates one frame in 16: on its way to a noise, it does not stop before
-- an invisible player
for _, fps in ipairs({ 10, 30 }) do
    local stopped = 0
    for phase = 1, 24 do
        local g = newGame("solo")
        local p = player(0, 0, { worn = BOTH, level = 10 })
        g.players[1], g.every = p, 16
        local z = addZombie(g, zombie(20, 0))
        z.blinks, z.goal, z.walking, z.inPath, z.sees = true, { x = 20, y = -80 }, true, true, false
        local function turn(n)
            for _ = 1, n do
                for _ = 1, 15 do
                    g.time = g.time + 1000 / fps
                    fire(g, "OnTick", 0)
                end
                g.time = g.time + 1000 / fps - 1000 / FPS
                frame(g, p)
            end
        end
        g.time = g.time + phase * 37
        fire(g, "OnTick", 0)
        turn(phase)
        z.sees = true
        turn(8)
        stopped = stopped + (z.walking and z.goal and 0 or 1)
    end
    check(fps .. " frames a second, updated one frame in 16: none stops before an invisible player", stopped == 0, stopped)
end

-- 39r. a horde fooled at once: the server takes 10 hesitations from one report, the others go with the next ones
do
    local g = newGame("client")
    local p = player(0, 0, { worn = BOTH, level = 5 })
    g.players[1] = p
    for i = 1, 34 do addZombie(g, zombie(20 + i, 0)) end
    run(g, p, 16)
    local most, all = 0, 0
    for _, m in ipairs(g.sent) do
        if m.command == "slip" then
            local n = 0
            for _, c in pairs(m.args) do n = n + c end
            most, all = math.max(most, n), all + n
        end
    end
    check("34 zombies fooled: reports of 10 at most, all of them told", most == 10 and all == 34, most .. ", " .. all)
end

-- 39s. WitnessSeconds at 0, invisible at level 10: the zombie that is struck still turns on the player
do
    local g = newGame("solo", { WitnessSeconds = 0 })
    local p = player(0, 0, { worn = BOTH, level = 10 })
    g.players[1] = p
    local z = addZombie(g, zombie(3, 0))
    run(g, p, 1)
    check("level 10: not seen before the strike", not z.walking)
    fire(g, "OnWeaponHitCharacter", p, z, nil, 0.5)
    run(g, p, 1)
    check("level 10, WitnessSeconds at 0: the zombie struck charges", z.walking and z.goal == nil)
end

-- 39t. a single-player world made before 0.4.0 follows the new balance; a value changed by hand, a new world and a server
-- keep what they hold
do
    local OLD = { Hesitation0 = 0.5, Hesitation10 = 6.0, SlipXPPerHour = 60.0 }
    local function world(side, options, isNew, data)
        local g = newGame(side, options)
        g.modData = data or {}
        fire(g, "OnInitGlobalModData", isNew)
        local D = g.Deadhide
        return string.format("%g %g %g", D.option("Hesitation0"), D.option("Hesitation10"), D.option("SlipXPPerHour")), g
    end
    check("old world, single player: the new balance", world("solo", OLD, false) == "2 6 40", world("solo", OLD, false))
    check("old world, values changed by hand: kept", world("solo", { Hesitation0 = 1, Hesitation10 = 8, SlipXPPerHour = 0 },
        false) == "1 8 0")
    local first, g = world("solo", OLD, true)
    check("new world set to the old values on purpose: kept", first == "0.5 6 60", first)
    local again = world("solo", OLD, false, g.modData)
    check("... and at each later start", again == "0.5 6 60", again)
    -- a crash in the first session: global mod data is lost, the character comes back with its mark
    local fresh = player(0, 0, {})
    fire(g, "OnCreatePlayer", 0, fresh)
    local _, back = world("solo", OLD, false)
    fire(back, "OnCreatePlayer", 0, fresh)
    local D = back.Deadhide
    check("new world after a crash in its first session: kept", D.option("Hesitation0") == 0.5 and
        D.option("SlipXPPerHour") == 60 and back.modData.Deadhide.rev == D.OPTIONS_REV, D.option("Hesitation0"))
    local _, o = world("solo", OLD, false)
    local veteran = player(0, 0, {})
    for _ = 1, 2 do fire(o, "OnCreatePlayer", 0, veteran) end
    check("old world: its characters do not turn it into a new one", o.Deadhide.option("Hesitation0") == 2 and
        veteran:getModData().DeadhideRev == nil)
    check("a server's world: kept, its admin panel can change it", world("client", OLD, false) == "0.5 6 60")
    -- walking at level 0, both pieces: 2 / 1.5 s, never less than the 0.5 s of 0.3.2
    local _, old = world("solo", OLD, false)
    local p = player(0, 0, { worn = BOTH, level = 0 })
    p.moving = true
    old.players[1] = p
    local z = addZombie(old, zombie(8, 0))
    run(old, p, 5)
    check("old world: walking at level 0, charged after 1.3 s", near(z.firstAct, 1.33, 0.15), z.firstAct)
end

-- 40. the walk's animation nodes: above the game's (0 in idle and movement), under a parachute's canopy (Knox
-- Parachute, 10) and under a rider's seat (9), which the same player may show at the same time
local nodes = { "idle/Deadhide_ShuffleStand" }
for i = 1, 5 do
    nodes[#nodes + 1] = "movement/Deadhide_Shuffle" .. i
end
for _, node in ipairs(nodes) do
    local f = io.open(LUA .. "../AnimSets/player/" .. node .. ".xml", "r")
    local text = f and f:read("a") or ""
    if f then f:close() end
    local priority = tonumber(text:match("<m_ConditionPriority>(%d+)<"))
    check(node .. ": gives way to a canopy or a seat", priority and priority > 0 and priority < 9, priority)
    -- 0.4.2: the game plays a bored human's gestures (arms crossed, a stretch) over any node with "Idle" in its name
    local name = text:match("<m_Name>([^<]+)<")
    check(node .. ": no human gesture over it", name and not name:lower():find("idle", 1, true), name)
end

-- 41. 0.4.2: with the server option UsernameDisguises, a mask hides the name over its wearer's head (the game's masks carry
-- this tag); the game reads it on the item, nothing else does
do
    local f = io.open(LUA .. "../scripts/Deadhide_Items.txt", "r")
    local text = f and f:read("a") or ""
    if f then f:close() end
    for _, id in ipairs({ "FreshHideMask", "HideMask" }) do
        local block = text:match("item " .. id .. "\n(.-)\n    }")
        check(id .. ": hides the wearer's name", block and block:find("Tags = base:isdisguise,", 1, true) ~= nil)
    end
end

print(string.format("\n%d PASS, %d FAIL", pass, fail))
if fail > 0 then os.exit(1) end
