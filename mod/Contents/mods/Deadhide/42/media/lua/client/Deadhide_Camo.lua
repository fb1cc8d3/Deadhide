-- Deadhide: the camouflage, "the look that hesitates" (runs in single player and in each multiplayer player's game).
--
-- What the game does (42.22.2, read in the jar, line numbers of IsoZombie):
--   * each frame a zombie's update runs, in this order: the OnZombieUpdate event (L3311); then, for about 15 s after
--     each sighting (bonusSpotTime 720), a forced sighting of the last player seen, which puts the target back
--     (spotted(spottedLast, true), L3329); then its state machine; then its memory (L3395);
--   * so setTarget(nil) alone, in OnZombieUpdate, is undone in the same frame for those 15 s. But a zombie that is
--     "useless" has its target AND its last sighting cleared by that forced call (spottedNew, L1961-1965): setting
--     useless for one frame, then putting the old value back, makes the zombie truly drop the player;
--   * a zombie left with no target but already walking toward the player walks on to him (WalkTowardState keeps its
--     path when the target is gone, L73) and, in multiplayer, cannot spot anyone new while it walks
--     (NetworkZombieManager.canSpotted: only an idle, eating, sitting or alerted zombie may; spottedNew L2197). So a
--     hesitating zombie is also stopped where it stands, as the game's smoke does (IsoTrap.smoke: setTarget(nil),
--     then changeState(ZombieIdleState)): it stands, facing the player, looks, then forgets;
--   * a sighting sets the zombie walking (pathToCharacter, L2303-2307) only once its repath delay has run out
--     (allowRepathDelay, 480 after each such walk); a zombie that hesitated has that delay running and stands idle
--     with its target for up to 10 s after it decides to charge. IsoZombie.pathToCharacter skips that delay for a
--     zombie that is not walking (L1020-1023), so this file sets walking a zombie it made hesitate, once it charges
--     (it has looked long enough, it is a witness, or the player is too close) and as long as it stands idle. That
--     call only asks for the walk (IsoGameCharacter.pathToAux: animation variables bPathfind and bMoving): with a
--     clear line the zombie walks at once, but behind a wall, a door or a window it stays idle; so a zombie still
--     idle at the next try is put in the game's path state (PathFindState), which finds the way, thumps the door,
--     climbs the window (seen on the bench, hosted game, player in a house);
--   * the walk a sighting asks for starts a frame later, after this file's event (the state machine reads bPathfind
--     and bMoving): a zombie made to hesitate while still idle has that request cancelled (both variables false);
--     one that starts walking anyway within HOLD_MS is stopped. Stopping a zombie in the path state is the last
--     resort: PathFindState.exit sets allowRepathDelay to 0 (L99), so its next sighting asks for a walk again;
--   * the game reuses zombie objects (VirtualZombieManager.reuseZombie, IsoZombie.resetForReuse, which gives it a
--     new online id and a new persistent outfit id): a look is kept with both ids and dropped when they change
--     (a hat knocked off only sets the outfit id's "no hat" bit: that is not a new zombie).
-- So: each frame a zombie has a camouflaged player as its target, it has just seen that player (the game re-checks
-- its sight every frame). This file adds that time up per zombie ("the look"). Until the look reaches the player's
-- hesitation (Deadhide.settings), the zombie drops the player; after that it charges as usual. The look fades when
-- the zombie no longer sees the player. Closer than the "seen at once" distance, running, sprinting, or a strike or
-- a shot seen by the zombie: no hesitation, and a zombie that saw a give-away gesture remembers the player for a while
-- (a witness). A zombie that is attacking is never touched. At level 10 with a whole set the player is invisible
-- (Deadhide.settings): the hesitation never ends and nothing is "too close"; only running makes witnesses, and the
-- zombie the player hits still turns on him.
--
-- Multiplayer: a zombie's AI runs in the game that owns it (isRemoteZombie() is false there), mostly the game of the
-- player it chases (NetworkZombieManager.updateAuth). This file only touches the zombies this game owns, and only for
-- this game's own players, whose skill level it knows. Single player: no game owns a zombie, isRemoteZombie() is true
-- for all of them, and they are all this game's.
local Deadhide = require "Deadhide_Shared"

local Camo = {}
Deadhide.Camo = Camo

local players = {}    -- [IsoPlayer] = { s = Deadhide.settings or nil, refresh = ms, exposedUntil = ms }
local zombies = {}    -- [IsoZombie] = { target, look, seen, witnessUntil, charged, dropped, kick, restore, wasUseless }
local REFRESH_MS = 500        -- how often a player's settings (pieces worn, level) are read again
local EXPOSE_MS = 1500        -- a strike or a shot gives the player away to the zombies looking during this long
local PURGE_MS = 5000
local STALE_MS = 30000        -- a zombie's look is dropped after this long without a sighting
local LOOK_GAP = 0.25         -- seconds: two sightings closer than this are one continuous look
local KICK_MS = 250           -- a charging zombie still standing idle is set walking again at most this often
local HOLD_MS = 500           -- after a hesitation, a zombie that starts walking without a target is stopped again
local nextPurge = 0
local SLIP_FLUSH_MS = 3000    -- how often this game reports the hesitations it saw (Mimicry XP, Deadhide_Server.lua)
local slipsPending = {}       -- [IsoPlayer] = hesitations not reported yet
local nextSlipFlush = 0

-- Counters for tests and the bench (read with: require("Deadhide_Shared").Camo.stats).
Camo.stats = { hesitations = 0, charges = 0, witnesses = 0, near = 0, kicks = 0, stops = 0 }

-- The game's zombie states (static: ZombieIdleState.instance(), a dot); false if a class is not exposed.
local states = nil
local function gameStates()
    if states == nil then
        local ok, idle, walk, path = pcall(function()
            return ZombieIdleState.instance(), WalkTowardState.instance(), PathFindState.instance()
        end)
        states = ok and idle and { idle = idle, walk = walk, path = path } or false
    end
    return states
end

local function isIdle(zombie)
    local st = gameStates()
    return st and zombie:isCurrentState(st.idle)
end

local function isWalking(zombie)
    local st = gameStates()
    return st and (zombie:isCurrentState(st.walk) or zombie:isCurrentState(st.path))
end

local function newLook(zombie, target, now)
    return { target = target, look = 0, seen = now, witnessUntil = 0, charged = false, dropped = false, kick = 0,
        kicks = 0, restore = false, wasUseless = false, rewarded = false,
        outfit = zombie:getPersistentOutfitID(), online = zombie:getOnlineID() }
end

-- The persistent outfit id gains the game's "no hat" bit (PersistentOutfits.NO_HAT_BIT, 32768) when the zombie's hat
-- falls off, often under a strike: still the same zombie. Kahlua has no bit operators: compare the difference.
local NO_HAT_BIT = 32768
local function sameOutfit(a, b)
    local d = a - b
    return d == 0 or d == NO_HAT_BIT or d == -NO_HAT_BIT
end

-- The same zombie, not a reused object (see the top of this file).
local function sameLife(zombie, zs)
    return sameOutfit(zs.outfit, zombie:getPersistentOutfitID()) and zs.online == zombie:getOnlineID()
end

-- The zombie charges its target. If this file made it hesitate, the game's repath delay is running and the zombie
-- would stand idle with its target until it runs out: set it walking now, until it moves.
local function charge(zombie, zs, target, now)
    if not zs.dropped or now < zs.kick then
        return
    end
    if not isIdle(zombie) then
        zs.dropped = false   -- it moves: the game takes over
        return
    end
    zs.kick = now + KICK_MS
    zs.kicks = zs.kicks + 1
    zombie:pathToCharacter(target)   -- asks for the walk: enough when the way is clear
    if zs.kicks > 1 then
        zombie:changeState(gameStates().path)   -- still idle: the way is not clear, the game's path state finds it
    end
    Camo.stats.kicks = Camo.stats.kicks + 1
end

local function playerState(player, now)
    local st = players[player]
    if st == nil then
        st = { s = nil, refresh = 0, exposedUntil = 0 }
        players[player] = st
    end
    if now >= st.refresh then
        st.s = Deadhide.settings(player)
        st.refresh = now + REFRESH_MS
    end
    return st
end

function Camo.settingsOf(player)
    local st = players[player]
    return st and st.s
end

-- A gesture that gives the player away: the zombies that look at the player during the next EXPOSE_MS become
-- witnesses.
local function expose(player)
    if player == nil or not instanceof(player, "IsoPlayer") then
        return
    end
    local st = playerState(player, getTimestampMs())
    st.exposedUntil = math.max(st.exposedUntil, getTimestampMs() + EXPOSE_MS)
end

-- Mimicry XP: one hesitation per zombie and look, reported in batches. The server gives the XP (multiplayer) and caps
-- it per in-game hour; in single player this game is the server.
local function slipped(player)
    slipsPending[player] = (slipsPending[player] or 0) + 1
end

local function flushSlips(now)
    nextSlipFlush = now + SLIP_FLUSH_MS
    for player, n in pairs(slipsPending) do
        slipsPending[player] = nil
        if isClient() then
            sendClientCommand(player, Deadhide.COMMAND, "slip", { n = n })
        elseif Deadhide.Server then
            Deadhide.Server.slipped(player, n)
        end
    end
end

local function purge(now)
    nextPurge = now + PURGE_MS
    for z, zs in pairs(zombies) do
        if now - zs.seen > STALE_MS and now >= zs.witnessUntil and not zs.restore then
            zombies[z] = nil
        end
    end
    for p, _ in pairs(players) do
        if p:isDead() then
            players[p] = nil
        end
    end
end

local function onZombieUpdate(zombie)
    local zs = zombies[zombie]
    if zs and zs.restore then
        zs.restore = false
        zombie:setUseless(zs.wasUseless)
    end
    if zs and not sameLife(zombie, zs) then
        zombies[zombie] = nil   -- a reused object: another zombie
        zs = nil
    end
    local now = getTimestampMs()
    if now >= nextPurge then
        purge(now)
    end
    if now >= nextSlipFlush then
        flushSlips(now)
    end
    if isClient() and zombie:isRemoteZombie() then
        return   -- another game moves this zombie
    end
    local target = zombie:getTarget()
    if target == nil then
        -- the walk asked for by the sighting this file has just answered with a hesitation may start now
        if zs and zs.dropped and not zs.charged and now - zs.seen < HOLD_MS and isWalking(zombie) then
            zombie:changeState(gameStates().idle)
            Camo.stats.stops = Camo.stats.stops + 1
        end
        return
    end
    if not instanceof(target, "IsoPlayer") or not target:isLocalPlayer() then
        return
    end
    local s = playerState(target, now).s
    if s == nil then
        return   -- not camouflaged
    end
    local frame = getGameTime():getRealworldSecondsSinceLastUpdate()
    if zs == nil or zs.target ~= target then
        zs = newLook(zombie, target, now)
        zombies[zombie] = zs
    end
    -- This frame is a sighting. While it hesitates, the zombie sees the player only every other frame (the frame
    -- after a drop it has no target yet; the game's sight check gives it back the next one), so the time since the
    -- last sighting counts as looking when it is short; after a longer gap the look fades instead.
    local gap = (now - zs.seen) / 1000
    local looked = gap
    if gap > LOOK_GAP then
        zs.look = math.max(0, zs.look - (gap - frame) * Deadhide.option("ForgetPerSecond"))
        looked = frame
    end
    zs.seen = now
    if now < zs.witnessUntil then
        charge(zombie, zs, target, now)
        return   -- it saw the player give himself away: it charges
    end
    local pst = players[target]
    -- a strike or a shot gives a player away, unless he is invisible (level 10): then only running does
    if (now < pst.exposedUntil and not s.invisible) or target:isRunning() or target:isSprinting() then
        zs.witnessUntil = now + Deadhide.option("WitnessSeconds") * 1000
        Camo.stats.witnesses = Camo.stats.witnesses + 1
        charge(zombie, zs, target, now)
        return
    end
    if zombie:isZombieAttacking() then
        return
    end
    if zombie:DistToSquared(target) <= s.near2 then
        Camo.stats.near = Camo.stats.near + 1
        charge(zombie, zs, target, now)
        return   -- too close: seen at once
    end
    local weight = target:isSneaking() and Deadhide.option("SneakFactor") or 1
    zs.look = math.min(zs.look + looked * weight, s.lookCap)
    if zs.look >= s.hesitation then
        if not zs.charged then
            zs.charged = true
            Camo.stats.charges = Camo.stats.charges + 1
        end
        charge(zombie, zs, target, now)
        return   -- it has looked long enough: it charges
    end
    -- it hesitates: drop the player; "useless" for one frame clears the forced sighting of the next 15 s
    if zs.charged then
        zs.charged = false
    end
    zombie:setTarget(nil)
    zs.dropped = true
    if isWalking(zombie) then
        zombie:changeState(gameStates().idle)   -- stop where it stands (see the top of this file)
        Camo.stats.stops = Camo.stats.stops + 1
    elseif isIdle(zombie) then
        -- the walk this sighting asked for has not started yet: cancel the request
        zombie:setVariable("bPathfind", false)
        zombie:setVariable("bMoving", false)
        zombie:setMoving(false)
    end
    zs.wasUseless = zombie:isUseless()
    zombie:setUseless(true)
    zs.restore = true
    Camo.stats.hesitations = Camo.stats.hesitations + 1
    if not zs.rewarded then
        zs.rewarded = true
        slipped(target)
    end
end

local function onPlayerAttackFinished(player, weapon)
    expose(player)
end

local function onWeaponHitCharacter(attacker, target, weapon, damage)
    expose(attacker)
    -- the zombie that was hit charges the one who hit it (the game sets its target, IsoZombie.hitConsequences)
    if target ~= nil and instanceof(target, "IsoZombie") and attacker ~= nil and instanceof(attacker, "IsoPlayer") then
        local zs = zombies[target]
        if zs == nil or zs.target ~= attacker or not sameLife(target, zs) then
            zs = newLook(target, attacker, getTimestampMs())
            zombies[target] = zs
        end
        zs.witnessUntil = getTimestampMs() + Deadhide.option("WitnessSeconds") * 1000
    end
end

local function onZombieDead(zombie)
    local zs = zombies[zombie]
    if zs and zs.restore then
        zombie:setUseless(zs.wasUseless)
    end
    zombies[zombie] = nil
end

-- For tests and the bench: how a zombie sees its camouflaged player (nil if it has no look yet).
function Camo.lookOf(zombie)
    return zombies[zombie]
end

Events.OnZombieUpdate.Add(onZombieUpdate)
Events.OnPlayerAttackFinished.Add(onPlayerAttackFinished)
Events.OnWeaponHitCharacter.Add(onWeaponHitCharacter)
Events.OnZombieDead.Add(onZombieDead)

return Camo
