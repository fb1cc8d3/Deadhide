-- Deadhide: Lua called by the mod's craft recipes (OnCreate = DeadhideRecipe.x in scripts/Deadhide_Recipes.txt).
-- The game calls OnCreate with (craftRecipeData, character) where the recipe is made: on the server in multiplayer,
-- in the game itself in single player, never in a multiplayer player's game. The created items are already in the
-- server's inventory then, but not yet in the player's game: a syncItemModData sent from OnCreate reaches the game
-- before the item and is dropped (seen on the bench, 42.22.2). The server sends the modData again a second later.
-- character is nil for a recipe made by a station (drying rack, barrel).
local Deadhide = require "Deadhide_Shared"

DeadhideRecipe = DeadhideRecipe or {}

local SYNC_DELAY_MS = 1000
local pending = {}   -- { character, item, at }: modData to send once the player's game has the item

local function sendPending()
    if #pending == 0 then
        return
    end
    local now = getTimestampMs()
    for i = #pending, 1, -1 do
        local p = pending[i]
        if now >= p.at then
            table.remove(pending, i)
            if p.item:getOutermostContainer() == p.character:getInventory() then
                syncItemModData(p.character, p.item)
            end
        end
    end
end

if isServer() then
    Events.OnTick.Add(sendPending)
end

-- A fresh piece is as old as the oldest hide it was cut from (food age, in days): its life (FreshDays) starts then.
function DeadhideRecipe.onCreateFresh(craftRecipeData, character)
    local now = getGameTime():getWorldAgeHours()
    local age = 0
    local consumed = craftRecipeData:getAllConsumedItems()
    for i = 0, consumed:size() - 1 do
        local item = consumed:get(i)
        if item and item:getFullType() == "Deadhide.ZombieHide" and instanceof(item, "Food") then
            age = math.max(age, item:getAge())
        end
    end
    local created = craftRecipeData:getAllCreatedItems()
    for i = 0, created:size() - 1 do
        local item = created:get(i)
        if Deadhide.isFresh(item) then
            item:getModData()[Deadhide.MADE_AT] = now - age * 24
            if isServer() and character then
                table.insert(pending, { character = character, item = item, at = getTimestampMs() + SYNC_DELAY_MS })
            end
        end
    end
end

-- OnTest of the ledger's recipe (0.4.0): a notebook or a journal the player has written in is left alone. The game asks
-- for each item, the pen too.
function DeadhideRecipe.isBlank(item, character)
    if item and instanceof(item, "Literature") and item:canBeWrite() then
        return item:isEmptyPages()
    end
    return true
end

return DeadhideRecipe
