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
    local now = Deadhide.ms()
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
-- The food age already holds the game's rot speed option (FoodRotSpeed) and the cold the hide was kept in.
-- 0.4.2: a hide rots away at 3 days (Deadhide_Items.txt) but a piece lives 2.5 by default: cut in the last 12 hours
-- from a hide the game did not call rotten, it fell apart at the next check. It now keeps a tenth of its life.
local LEAST_LIFE = 0.1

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
    age = math.min(age, Deadhide.option("FreshDays") * (1 - LEAST_LIFE))
    local created = craftRecipeData:getAllCreatedItems()
    for i = 0, created:size() - 1 do
        local item = created:get(i)
        if Deadhide.isFresh(item) then
            item:getModData()[Deadhide.MADE_AT] = now - age * 24
            if isServer() and character then
                table.insert(pending, { character = character, item = item, at = Deadhide.ms() + SYNC_DELAY_MS })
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
