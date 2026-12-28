-- Deadhide: skin a zombie's corpse with a butchering blade (tag base:butcheranimal: knives, cleavers, machetes, hatchets).
-- A fresh hide (two with luck and Butchering), a zombie brain, Butchering and Mimicry XP, blood on the skinner.
--
-- Build 42 timed action, shared: in multiplayer the player's game runs it (animation, sound, progress bar) and the
-- server runs it too, from the same new() arguments (their names must be the fields new() sets: character, corpse,
-- knife). Items, XP, blood and the corpse's mark are made in complete(), which only the server runs (or the game in
-- single player), as the game's ISBurnCorpseAction and ISRemoveMeatFromAnimal do.
require "TimedActions/ISBaseTimedAction"
local Deadhide = require "Deadhide_Shared"

Deadhide_SkinAction = ISBaseTimedAction:derive("Deadhide_SkinAction")

-- In multiplayer the server completes the action (complete() marks the corpse skinned and sends the mark) a moment
-- before it ends in the player's game, where isValid() runs every frame: checking the mark there would stop the action
-- instead of letting it finish, and stop() empties the player's queue (0.3.2; bench, 18/12/2026, game 42.23.0: a
-- weapon equipped from the inventory during the skinning was never equipped). So once the action has started, the
-- player's game only checks that the corpse is still there and the blade carried; the server's complete() checks the
-- mark again (another player skinned it first: nothing is given).
-- 0.3.3: a corpse dragged, or taken out of a container, is a new object in the players' games, without the mark the
-- server kept: the menu offered to skin it again, and the action ran to its end for nothing (bench, 26/12/2026, game
-- 42.23.0). The server now sends the mark again when such an action starts; the player's game, which gets it early in
-- the action (its own mark only comes at the end), stops at once and no longer offers to skin that corpse.
Deadhide_SkinAction.EARLY = 0.5       -- share of the action before which a mark is not this action's own

function Deadhide_SkinAction:isValid()
    if not self.corpse or self.corpse:getStaticMovingObjectIndex() < 0 or not self.knife then
        return false
    end
    if isClient() and self.begun then
        if self:getJobDelta() < Deadhide_SkinAction.EARLY and Deadhide.isSkinned(self.corpse) then
            return false   -- skinned before, or by another player who was faster
        end
    elseif not Deadhide.canSkin(self.corpse) then
        return false
    end
    if isClient() then
        return self.character:getInventory():containsID(self.knife:getID())
    end
    return self.character:getInventory():contains(self.knife)
end

-- On the server only (single player does not call it): see EARLY above.
function Deadhide_SkinAction:serverStart()
    if self.corpse and Deadhide.isSkinned(self.corpse) then
        self.corpse:transmitModData()
    end
end

function Deadhide_SkinAction:waitToStart()
    self.character:faceThisObject(self.corpse)
    return self.character:shouldBeTurning()
end

function Deadhide_SkinAction:update()
    self.knife:setJobDelta(self:getJobDelta())
    self.character:faceThisObject(self.corpse)
    self.character:setMetabolicTarget(Metabolics.LightWork)
end

function Deadhide_SkinAction:start()
    self.begun = true
    if isClient() and self.knife then
        self.knife = self.character:getInventory():getItemById(self.knife:getID())
    end
    self.knife:setJobType(getText("IGUI_Deadhide_Skinning"))
    self.knife:setJobDelta(0.0)
    self:setActionAnim("Loot")
    self.character:SetVariable("LootPosition", "Low")
    self.character:reportEvent("EventLootItem")
    self.sound = self.character:playSound("ButcheringGatherMeatLarge")
end

function Deadhide_SkinAction:stopSound()
    if self.sound and self.sound ~= 0 and self.character:getEmitter():isPlaying(self.sound) then
        self.character:stopOrTriggerSound(self.sound)
    end
end

function Deadhide_SkinAction:stop()
    self:stopSound()
    if self.knife then
        self.knife:setJobDelta(0.0)
    end
    ISBaseTimedAction.stop(self)
end

function Deadhide_SkinAction:perform()
    self:stopSound()
    self.knife:setJobDelta(0.0)
    -- needed to remove from queue / start next.
    ISBaseTimedAction.perform(self)
end

-- How many hides a corpse gives: one, and a second with a chance of Butchering level x 8 % (80 % at level 10).
function Deadhide_SkinAction.hideCount(level)
    if ZombRand(100) < level * 8 then
        return 2
    end
    return 1
end

function Deadhide_SkinAction:complete()
    if not self.corpse or self.corpse:getStaticMovingObjectIndex() < 0 or not Deadhide.canSkin(self.corpse) then
        return false   -- another player skinned it first, or took it away at the last moment
    end
    local md = self.corpse:getModData()
    md[Deadhide.SKINNED] = true
    self.corpse:transmitModData()

    local inv = self.character:getInventory()
    local level = self.character:getPerkLevel(Perks.Butchering)
    for _ = 1, Deadhide_SkinAction.hideCount(level) do
        local hide = inv:AddItem("Deadhide.ZombieHide")
        if hide then
            sendAddItemToContainer(inv, hide)
        end
    end
    local brain = inv:AddItem("Deadhide.ZombieBrain")
    if brain then
        sendAddItemToContainer(inv, brain)
    end

    addXp(self.character, Perks.Butchering, 4)
    local mimicry = Deadhide.perk()
    if mimicry then
        addXp(self.character, mimicry, 3)
    end

    for _ = 0, ZombRand(12 - level) do
        self.character:addBlood(nil, true, false, false)
    end
    syncVisuals(self.character)
    syncClothingFields(self.character)
    sendHumanVisual(self.character)
    local square = self.corpse:getSquare()
    if square then
        for _ = 1, 3 do
            addBloodSplat(square, 2, ZombRandFloat(-0.3, 0.3), ZombRandFloat(-0.3, 0.3))
        end
    end
    return true
end

function Deadhide_SkinAction:getDuration()
    if self.character:isTimedActionInstant() then
        return 1
    end
    return 300 - self.character:getPerkLevel(Perks.Butchering) * 15
end

function Deadhide_SkinAction:new(character, corpse, knife)
    local o = ISBaseTimedAction.new(self, character)
    o.corpse = corpse
    o.knife = knife
    o.maxTime = o:getDuration()
    return o
end

return Deadhide_SkinAction
