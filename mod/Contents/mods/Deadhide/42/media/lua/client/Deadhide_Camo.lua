-- Deadhide: the camouflage, "the look that hesitates" (runs in single player and in each multiplayer player's game).
--
-- What the game does (42.22.2, read in the jar, line numbers of IsoZombie):
--   * each frame a zombie's update runs, in this order: the OnZombieUpdate event (L3311); then, for about 15 s after
--     each sighting (bonusSpotTime 720), a forced sighting of the last player seen, which puts the target back
--     (spotted(spottedLast, true), L3329); then its state machine; then its memory (L3395);
--   * so setTarget(nil) alone, in OnZombieUpdate, is undone in the same frame for those 15 s. But a zombie that is
--     "useless" has its target AND its last sighting cleared by that forced call (spottedNew, L1961-1965): this file
--     sets useless, makes that call itself (zombie:spotted(player, true)) and puts the old value back at once, so the
--     zombie truly drops the player. Until 0.3.2 the zombie stayed useless until its next frame: in multiplayer the
--     flag is part of the zombie's packets, sent before OnTick, so a zombie that changed owner at that moment kept it
--     and ignored everyone for good (5 zombies of 20 on the bench, 42.23.0);
--   * a zombie left with no target but already walking toward the player walks on to him (WalkTowardState keeps its
--     path when the target is gone, L73) and, in multiplayer, cannot spot anyone new while it walks
--     (NetworkZombieManager.canSpotted: only an idle, eating, sitting or alerted zombie may; spottedNew L2197). So a
--     hesitating zombie is also stopped where it stands, as the game's smoke does (IsoTrap.smoke: setTarget(nil),
--     then changeState(ZombieIdleState)): it stands, facing the player, looks, then forgets;
--   * a lunging zombie (LungeState: arms out, a few tiles away) leaves that state only while it has no target
--     (media/actiongroups/zombie/lunge: bHasTarget false), and the game's sight check gives the target back every other
--     frame. So it is stopped too. Until 0.4.0 it was not: a zombie already lunging when it forgot the player followed
--     him and hit him for as long as it saw him, even invisible at level 10 (single player bench, 42.23.0). Stopped
--     that way it keeps the rest of its lunge (IsoZombie.lungeTimer, out of Lua's reach): each time the sight check
--     gives the target back it lunges for a frame, and strikes if the player is within reach. So the strike of a
--     zombie that hesitates is stopped as well, before it lands; one that has charged keeps its strikes;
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
--   * a zombie on its way to a noise, or wandering with its group, that sees an invisible player is not coming for him:
--     it keeps walking (0.4.0; until then it was stopped, and a horde drawn by a noise froze around the player). In
--     single player its sighting may have turned the walk toward the player (pathToCharacter, once the repath delay has
--     run out): the place it was going to, noted while it had no target (noteErrand), is given back to it;
--   * the game reuses zombie objects (VirtualZombieManager.reuseZombie, IsoZombie.resetForReuse, which gives it a
--     new online id and a new persistent outfit id): a look is kept with both ids and dropped when they change
--     (a hat knocked off only sets the outfit id's "no hat" bit: that is not a new zombie).
-- So: each frame a zombie has a camouflaged player as its target, it has just seen that player (the game re-checks
-- its sight every frame). This file adds that time up per zombie ("the look"). Until the look reaches the player's
-- hesitation (Deadhide.settings), the zombie drops the player; after that it charges as usual. The look fades when
-- the zombie no longer sees the player. How the player moves (Deadhide_Gait.lua, Deadhide.view) sets how much each
-- second of look counts and how close is too close: more for one who walks like the living, less for one who crouches,
-- stands still or walks like the dead. Closer than the "seen at once" distance, running, sprinting, or a strike or a
-- shot seen by the zombie: no hesitation, and a zombie that saw a give-away gesture remembers the player for a while
-- (a witness). A zombie that has started to charge keeps the longest look: it has to lose sight of the player to
-- forget. The strike of a zombie that has charged is never touched.
-- At level 10 with a whole set, a player who acts dead (still, crouched or walking like the dead) is invisible: the
-- looks fade instead of adding up and nothing is "too close". Walking like the living, he is looked at like another
-- (and a zombie that charges then needs its look to fade under his hesitation before it forgets him, even if he stops
-- at once); only running makes witnesses, and the zombie the player hits still turns on him.
--
-- Multiplayer: a zombie's AI runs in the game that owns it (isRemoteZombie() is false there), mostly the game of the
-- player it chases (NetworkZombieManager.updateAuth). This file only touches the zombies this game owns, and only for
-- this game's own players, whose skill level it knows. Single player: no game owns a zombie, isRemoteZombie() is true
-- for all of them, and they are all this game's.
local Deadhide = require "Deadhide_Shared"
local Gait = require "Deadhide_Gait"

local Camo = {}
Deadhide.Camo = Camo

local players = {}    -- [IsoPlayer] = { s = Deadhide.settings or nil, refresh = ms, exposedUntil = ms, posture }
local zombies = {}    -- [IsoZombie] = { target, look, seen, witnessUntil, charged, dropped, kick }
local REFRESH_MS = 500        -- how often a player's settings (pieces worn, level) are read again
local EXPOSE_MS = 1500        -- a strike or a shot gives the player away to the zombies looking during this long
local PURGE_MS = 5000
local STALE_MS = 30000        -- a zombie's look is dropped after this long without a sighting, once it has faded to 0
local KEEP_MS = 1800000       -- and at the latest after this long (ForgetPerSecond at 0: a look never fades)
local LOOK_GAP = 0.25         -- seconds: two sightings closer than this are one continuous look
local MAX_LOOK = 2            -- seconds: and further apart than this, never
local KICK_MS = 250           -- a charging zombie still standing idle is set walking again at most this often
local HOLD_MS = 500           -- after a hesitation, a zombie that starts walking without a target is stopped again
local MAX_STEP_MS = 1000      -- the most one frame adds to this file's clock (below)
local ERRAND_EVERY_MS = 500   -- while a local player can be invisible, where the walking zombies go is noted this often,
local ERRAND_WINDOW_MS = 100  -- during this long and this many frames: the game updates far zombies every 16 frames only,
local ERRAND_FRAMES = 16      -- which a slow computer takes half a second to draw
local ERRAND_MS = 1500        -- a noted errand is still the zombie's this long after (longer when few frames are drawn)
local errandLife = ERRAND_MS
local errands = {}            -- [IsoZombie] = { x, y, z, at = ms }: where it was walking to before it saw the player
local canVanish = false       -- a local player is able to be invisible now (level 10, whole set)
local nextErrands = 0         -- when the next noting begins; it is under way from then on, until onTick moves it on
local errandFrames = 0
local nextPurge = 0
local SLIP_FLUSH_MS = 3000    -- how often this game reports the hesitations it saw (Mimicry XP, Deadhide_Server.lua)
local SLIPS_PER_REPORT = 10   -- Deadhide_Server.lua counts no more (MAX_PER_MESSAGE)
local slipsPending = {}       -- [IsoPlayer] = hesitations not reported yet, by posture (Deadhide.SLIP_SHARE)
local nextSlipFlush = 0

-- This file's clock, in milliseconds. Until 0.3.2 it was the computer's time, which runs on while a single player game
-- is paused: after a pause longer than WitnessSeconds, the zombies that had seen the player give himself away had
-- forgotten him. The clock now moves only with the game's frames (OnTick, which a paused game does not fire), by the
-- real time since the last one and at most MAX_STEP_MS: a pause, or the computer asleep, adds one step.
local clock = 0
local lastTick = nil
local speed = 1     -- single player: how fast time runs. Read here, once a frame: during the update of a zombie that the game
                    -- updates every 2 to 16 frames only, getTrueMultiplier() gives the speed times that number
local jumpAt = -1   -- the clock after its last whole step (a pause, a frozen game): that step is no look

local function onTick()
    local t = getTimestampMs()
    if lastTick then
        clock = clock + math.max(0, math.min(MAX_STEP_MS, t - lastTick))
        if t - lastTick >= MAX_STEP_MS then
            jumpAt = clock
        end
    end
    lastTick = t
    speed = isClient() and 1 or getGameTime():getTrueMultiplier()
    errandFrames = clock >= nextErrands and errandFrames + 1 or 0
    if errandFrames > ERRAND_FRAMES and clock >= nextErrands + ERRAND_WINDOW_MS then
        errandFrames = 0
        errandLife = math.max(ERRAND_MS, 2 * (clock - nextErrands) + ERRAND_EVERY_MS)
        nextErrands = clock + ERRAND_EVERY_MS - ERRAND_WINDOW_MS
        canVanish = false
        for i = 0, getNumActivePlayers() - 1 do
            local p = getSpecificPlayer(i)
            local s = p and not p:isDead() and Deadhide.settings(p)
            canVanish = canVanish or (s and s.canVanish) or false
        end
    end
end

-- Counters for tests and the bench (read with: require("Deadhide_Shared").Camo.stats).
Camo.stats = { hesitations = 0, charges = 0, witnesses = 0, near = 0, kicks = 0, stops = 0, errands = 0 }

-- The game's zombie states (static: ZombieIdleState.instance(), a dot); false if a class is not exposed.
local states = nil
local function gameStates()
    if states == nil then
        local ok, idle, walk, path, lunge, attack = pcall(function()
            return ZombieIdleState.instance(), WalkTowardState.instance(), PathFindState.instance(),
                LungeState.instance(), AttackState.instance()
        end)
        states = ok and idle and { idle = idle, walk = walk, path = path, lunge = lunge, attack = attack } or false
    end
    return states
end

local function isIdle(zombie)
    local st = gameStates()
    return st and zombie:isCurrentState(st.idle)
end

-- Coming for the player: walking, lunging (arms out, the last steps) or striking.
local function isComing(zombie)
    local st = gameStates()
    return st and (zombie:isCurrentState(st.walk) or zombie:isCurrentState(st.path)
        or zombie:isCurrentState(st.lunge) or zombie:isCurrentState(st.attack))
end

-- The last walk asked for goes to a noise or a place, not to a character.
local function toPlace(zombie)
    local path = zombie:getPathFindBehavior2()
    return path:isGoalSound() or path:isGoalLocation()
end

local function hasErrand(zombie)
    local st = gameStates()
    return st and (zombie:isCurrentState(st.walk) or zombie:isCurrentState(st.path)) and toPlace(zombie)
end

-- Notes where a zombie is walking to, when that is a noise or a place.
local function noteErrand(zombie, now)
    if hasErrand(zombie) then
        local path = zombie:getPathFindBehavior2()
        local e = errands[zombie] or {}
        e.x, e.y, e.z, e.at = path:getTargetX(), path:getTargetY(), path:getTargetZ(), now
        errands[zombie] = e
    end
end

-- A zombie that has just dropped an invisible player goes on with its errand. False: it had none, it came for him.
local function resumeErrand(zombie, now)
    noteErrand(zombie, now)   -- still on its way: held up by a fence or a door, its note may be too old
    local e = errands[zombie]
    local st = gameStates()
    if not e or now - e.at > errandLife or not isComing(zombie) then
        return false
    end
    e.at = now
    local lunging = zombie:isCurrentState(st.lunge) or zombie:isCurrentState(st.attack)
    if lunging then
        zombie:changeState(st.idle)   -- arms out toward the player: that is not its errand
    end
    if lunging or zombie:getPathFindBehavior2():isGoalCharacter() then
        zombie:pathToSound(math.floor(e.x), math.floor(e.y), math.floor(e.z))
    end
    return true
end

local function newLook(zombie, target, now)
    return { target = target, look = 0, seen = now, witnessUntil = 0, charged = false, dropped = false,
        unseen = false, cap = 0, missed = 0, kick = 0, kicks = 0, rewarded = false,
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

-- The zombie turns from one player of this game to another (split screen): it keeps a look for each of them. With a
-- single one, two players in hides who walked past each other were looked at from the start again and again.
local function lookAt(zombie, zs, target, now)
    local looks = zs and (zs.looks or {}) or nil   -- none while it has only seen one player
    if zs then
        looks[zs.target] = zs
    end
    local new = looks and looks[target] or newLook(zombie, target, now)
    new.looks = looks
    if zs and zs ~= new then
        -- held up, walking elsewhere, called back by a noise: that is the zombie's, whoever it looks at now
        new.dropped, new.errand, new.back, new.unseen = zs.dropped, zs.errand, zs.back, zs.unseen
    end
    zombies[zombie] = new
    return new
end

-- An update of this zombie without one of its players in sight.
local function countMissed(zs, target)
    if zs.looks == nil then
        zs.missed = zs.missed + (target == zs.target and 0 or 1)
        return
    end
    zs.looks[zs.target] = zs
    for player, look in pairs(zs.looks) do
        if player ~= target then
            look.missed = look.missed + 1
        end
    end
end

-- The zombie charges its target. If this file made it hesitate, the game's repath delay is running and the zombie
-- would stand idle with its target until it runs out: set it walking now, until it moves.
local function charge(zombie, zs, target, now)
    zs.back = nil   -- the noise it was going to is forgotten
    if zs.errand then
        if not (isComing(zombie) or isIdle(zombie)) then
            return   -- climbing a fence, on the ground...: cut there it could stay stuck; once it walks again
        end
        zs.errand, zs.dropped = false, true   -- it was walking elsewhere: turned toward the player like an idle one
        errands[zombie] = nil
        zombie:changeState(gameStates().idle)
    end
    if not zs.dropped or now < zs.kick then
        return
    end
    if not isIdle(zombie) then
        if isComing(zombie) then
            zs.dropped = false   -- it moves: the game takes over
        end
        return   -- staggered by a hit, turning round, getting up...: set walking once it stands idle again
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
    if st.postureAt ~= now then   -- once a frame, whatever the number of zombies
        st.posture, st.postureAt = Gait.posture(player), now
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
    local st = playerState(player, clock)
    st.exposedUntil = math.max(st.exposedUntil, clock + EXPOSE_MS)
end

-- Mimicry XP: one hesitation per zombie and look, reported in batches. The server gives the XP (multiplayer) and caps
-- it per in-game hour; in single player this game is the server.
local function slipped(player, posture)
    local pending = slipsPending[player]
    if pending == nil then
        pending = {}
        slipsPending[player] = pending
    end
    pending[posture] = (pending[posture] or 0) + 1
end

local function flushSlips(now)
    nextSlipFlush = now + SLIP_FLUSH_MS
    for player, pending in pairs(slipsPending) do
        -- as many as the server takes from one report; a horde's other hesitations go with the next ones
        local counts, left = {}, isClient() and SLIPS_PER_REPORT or 1000
        for posture, n in pairs(pending) do
            counts[posture] = math.min(n, left)
            left = left - counts[posture]
            pending[posture] = n > counts[posture] and n - counts[posture] or nil
        end
        if left > 0 or player:isDead() then
            slipsPending[player] = nil
        end
        if isClient() then
            sendClientCommand(player, Deadhide.COMMAND, "slip", counts)
        elseif Deadhide.Server then
            Deadhide.Server.slipped(player, counts)
        end
    end
end

-- Nothing left of this look: out of sight long enough, no longer a witness, faded to 0.
local function isOver(look, now, forget)
    local gone = now - look.seen
    return gone > STALE_MS and now >= look.witnessUntil and (look.look <= gone / 1000 * forget or gone > KEEP_MS)
end

local function purge(now)
    nextPurge = now + PURGE_MS
    local forget = Deadhide.option("ForgetPerSecond")
    for z, zs in pairs(zombies) do
        local over = isOver(zs, now, forget)
        for _, look in pairs(zs.looks or {}) do
            over = over and isOver(look, now, forget)   -- split screen: it may still remember the other player
        end
        if over then
            zombies[z] = nil
        end
    end
    for z, e in pairs(errands) do
        if now - e.at > errandLife then
            errands[z] = nil
        end
    end
    for p, _ in pairs(players) do
        if p:isDead() then
            players[p] = nil
        end
    end
end

-- The zombie drops the player and its last sighting of him, which the game would force on it for the next 15 s: the
-- game's own forced sighting clears both when the zombie is "useless" (see the top of this file).
local function dropPlayer(zombie, target)
    local was = zombie:isUseless()
    zombie:setUseless(true)
    zombie:spotted(target, true)
    zombie:setUseless(was)
    zombie:setTarget(nil)
end

local function onZombieUpdate(zombie)
    local zs = zombies[zombie]
    if zs and not sameLife(zombie, zs) then
        zombies[zombie] = nil   -- a reused object: another zombie
        zs = nil
    end
    local now = clock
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
    if zs then
        countMissed(zs, target)
    end
    if target == nil then
        if zs and zs.dropped and zs.unseen and hasErrand(zombie) then
            zs.dropped, zs.errand = false, true   -- a noise calls a zombie that stood before an invisible player: it goes
            noteErrand(zombie, now)
            return
        end
        -- the walk asked for by the sighting this file has just answered with a hesitation may start now
        if zs and zs.dropped and not zs.charged and now - zs.seen < HOLD_MS and isComing(zombie) then
            zombie:changeState(gameStates().idle)
            Camo.stats.stops = Camo.stats.stops + 1
        elseif canVanish and now >= nextErrands then
            noteErrand(zombie, now)
        end
        return
    end
    if not instanceof(target, "IsoPlayer") or not target:isLocalPlayer() then
        return
    end
    local pst = playerState(target, now)
    local s, posture = pst.s, pst.posture
    if s == nil then   -- not camouflaged
        if zs and (zs.dropped or zs.errand) then
            -- the last piece came off while this zombie was held up: without a nudge it would stand there until the game's
            -- own delay runs out
            charge(zombie, zs.target == target and zs or lookAt(zombie, zs, target, now), target, now)
        end
        return
    end
    local factor, near2, invisible = Deadhide.view(s, posture)
    local frame = getGameTime():getRealworldSecondsSinceLastUpdate()
    if zs == nil or zs.target ~= target then
        zs = lookAt(zombie, zs, target, now)
    end
    -- This frame is a sighting. While it hesitates, the zombie sees the player only every other frame (the frame
    -- after a drop it has no target yet; the game's sight check gives it back the next one), so the time since the
    -- last sighting counts as looking when it is short, or when the zombie missed one update at most: the game updates
    -- some zombies every 2 to 16 frames, and a slow computer draws few. After a longer gap the look fades instead.
    local gap = (now - zs.seen) / 1000
    local looked = gap
    if gap > LOOK_GAP and (zs.missed > 1 or gap > MAX_LOOK or zs.seen < jumpAt) then
        zs.look = math.max(0, zs.look - (gap - frame) * Deadhide.option("ForgetPerSecond"))
        looked = frame
    end
    zs.seen, zs.missed = now, 0
    if zs.charged and zs.cap ~= s.lookCap and zs.cap > 0 then
        zs.look = zs.look * s.lookCap / zs.cap   -- out of the rain, a second piece put on...: its charge goes on
    end
    zs.cap = s.lookCap
    if now < zs.witnessUntil then
        zs.look, zs.charged = s.lookCap, true   -- its time over, it does not stop short while it sees the player
        charge(zombie, zs, target, now)
        return   -- it saw the player give himself away: it charges
    end
    -- a strike or a shot gives a player away, except at level 10 with a whole set: then only running does
    if (now < pst.exposedUntil and not s.canVanish) or posture == "run" then
        zs.witnessUntil = now + Deadhide.option("WitnessSeconds") * 1000
        Camo.stats.witnesses = Camo.stats.witnesses + 1
        zs.look, zs.charged = s.lookCap, true   -- even with WitnessSeconds at 0, it does not stop short
        charge(zombie, zs, target, now)
        return
    end
    if zombie:isZombieAttacking() and (zs.charged or not (zs.dropped or zs.errand)) then
        return   -- it had charged, or came before the player put the hide on: its strike is its own
    end
    -- (DistToSquared leaves the floor out: a player on a roof is not close to the zombie at the foot of the wall)
    if not invisible and zombie:DistToSquared(target) <= near2 and math.abs(target:getZ() - zombie:getZ()) < 1 then
        Camo.stats.near = Camo.stats.near + 1
        zs.look, zs.charged = s.lookCap, true
        charge(zombie, zs, target, now)
        return   -- too close: seen at once
    end
    looked = looked * speed   -- single player, time sped up: zombies walk faster too
    if invisible then
        zs.look = math.max(0, zs.look - looked * Deadhide.option("ForgetPerSecond"))
    else
        zs.look = math.min(zs.look + looked * factor, s.lookCap)
    end
    -- (a look faded to 0 always frees the zombie: with a hesitation set to 0, 0 >= 0 had it charge an unseen player)
    if zs.look >= s.hesitation and (not invisible or (zs.charged and zs.look > 0)) then
        if not zs.charged then
            zs.charged = true
            zs.look = s.lookCap
            Camo.stats.charges = Camo.stats.charges + 1
        end
        charge(zombie, zs, target, now)
        return   -- it has looked long enough: it charges
    end
    -- it hesitates: drop the player
    if zs.charged then
        zs.charged = false
    end
    dropPlayer(zombie, target)
    zs.dropped, zs.unseen = true, invisible
    zs.errand = invisible and resumeErrand(zombie, now)
    if not invisible then
        noteErrand(zombie, now)
        local e = errands[zombie]
        if e and now - e.at <= errandLife then
            zs.back = { x = e.x, y = e.y, z = e.z }   -- stops to look: where it goes on to if he acts dead in time
        end
    elseif zs.errand then
        zs.back = nil
    elseif zs.back and isIdle(zombie) then
        zombie:pathToSound(math.floor(zs.back.x), math.floor(zs.back.y), math.floor(zs.back.z))
        zs.errand, zs.back = true, nil
    end
    if zs.errand then
        zs.dropped = false   -- nothing to hold: it walks on
        Camo.stats.errands = Camo.stats.errands + 1
    elseif isComing(zombie) then
        zombie:changeState(gameStates().idle)   -- stop where it stands (see the top of this file)
        Camo.stats.stops = Camo.stats.stops + 1
    elseif isIdle(zombie) and not (invisible and toPlace(zombie)) then
        -- the walk this sighting asked for has not started yet: cancel the request (not one asked for by a noise)
        zombie:setVariable("bPathfind", false)
        zombie:setVariable("bMoving", false)
        zombie:setMoving(false)
    end
    Camo.stats.hesitations = Camo.stats.hesitations + 1
    if not zs.rewarded then
        zs.rewarded = true
        slipped(target, posture)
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
        if zs and not sameLife(target, zs) then
            zs = nil
        end
        if zs == nil or zs.target ~= attacker then
            zs = lookAt(target, zs, attacker, clock)
        end
        -- at least as long as a strike shows: with WitnessSeconds at 0, a zombie hit by an unseen player never turned round
        zs.witnessUntil = clock + math.max(EXPOSE_MS, Deadhide.option("WitnessSeconds") * 1000)
    end
end

local function onZombieDead(zombie)
    zombies[zombie] = nil
end

-- For tests and the bench: this file's clock (witnessUntil, seen... are times on it).
function Camo.now()
    return clock
end

-- For tests and the bench: how a zombie sees its camouflaged player (nil if it has no look yet).
function Camo.lookOf(zombie)
    return zombies[zombie]
end

Events.OnTick.Add(onTick)
Events.OnZombieUpdate.Add(onZombieUpdate)
Events.OnPlayerAttackFinished.Add(onPlayerAttackFinished)
Events.OnWeaponHitCharacter.Add(onWeaponHitCharacter)
Events.OnZombieDead.Add(onZombieDead)

return Camo
