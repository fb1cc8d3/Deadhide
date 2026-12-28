-- Deadhide: "Skin the corpse" in the right-click menu of a zombie's corpse (player's game only).
-- The game finds the clicked corpse before this event (ISWorldObjectContextMenu.fetchVars.body, IsoObjectPicker); the
-- option walks the player next to it, puts a butchering blade in hand and queues Deadhide_SkinAction, which the
-- server checks and completes in multiplayer.
require "ISUI/ISInventoryPaneContextMenu"
require "TimedActions/Deadhide_SkinAction"
local Deadhide = require "Deadhide_Shared"

local Menu = {}

-- A butchering blade the player carries, preferring the one in hand (tag base:butcheranimal).
function Menu.findKnife(player)
    local hand = player:getPrimaryHandItem()
    if hand and hand:hasTag(ItemTag.BUTCHER_ANIMAL) and not hand:isBroken() then
        return hand
    end
    return player:getInventory():getFirstTagEvalRecurse(ItemTag.BUTCHER_ANIMAL, function(item)
        return not item:isBroken()
    end)
end

function Menu.onSkin(worldobjects, playerNum, corpse)
    local player = getSpecificPlayer(playerNum)
    local knife = Menu.findKnife(player)
    if not knife or not corpse:getSquare() then
        return
    end
    if luautils.walkAdj(player, corpse:getSquare()) then
        knife = ISWorldObjectContextMenu.equip(player, player:getPrimaryHandItem(), knife, true, false)
        if knife then
            ISTimedActionQueue.add(Deadhide_SkinAction:new(player, corpse, knife))
        end
    end
end

function Menu.onFill(playerNum, context, worldobjects, test)
    local fetch = ISWorldObjectContextMenu.fetchVars
    local corpse = fetch and fetch.body
    if not corpse or not instanceof(corpse, "IsoDeadBody") or corpse:isAnimal() then
        return
    end
    local player = getSpecificPlayer(playerNum)
    if not player or player:getVehicle() then
        return
    end
    if not corpse:isZombie() or corpse:isSkeleton() or corpse:isFakeDead() then
        return
    end
    if test then
        return ISWorldObjectContextMenu.setTest()   -- a controller asks whether there is anything to show
    end
    local option = context:addOption(getText("ContextMenu_Deadhide_Skin"), worldobjects, Menu.onSkin, playerNum,
        corpse)
    if Deadhide.isSkinned(corpse) then
        option.notAvailable = true
        local tooltip = ISWorldObjectContextMenu.addToolTip()
        tooltip.description = getText("Tooltip_Deadhide_AlreadySkinned")
        option.toolTip = tooltip
    elseif not Menu.findKnife(player) then
        option.notAvailable = true
        local tooltip = ISWorldObjectContextMenu.addToolTip()
        tooltip.description = getText("Tooltip_Deadhide_NeedBlade")
        option.toolTip = tooltip
    end
end

Events.OnFillWorldObjectContextMenu.Add(Menu.onFill)

-- The ledger's "Show Recipes": the game finds the recipes by their short names, in module Base only. The two station
-- recipes are in module Deadhide (scripts/Deadhide_Recipes.txt says why) and are added at the end of the list.
local STATION_RECIPES = { "Deadhide_TanZombieHide", "Deadhide_DryZombieHide" }

function Menu.addStationRecipes(context, item, recipes, player)
    local option = context.options[context.numOptions - 1]
    local list = option and option.subOption and context:getSubMenu(option.subOption)
    if not list or item:getFullType() ~= "Deadhide.TannersLedger" then
        return   -- too dark to read, or another book
    end
    for _, name in ipairs(STATION_RECIPES) do
        local recipe = recipes:contains(name) and getScriptManager():getCraftRecipe("Deadhide." .. name)
        if recipe then
            local line = list:addOption(Translator.getRecipeName(name), player, ISEntityUI.OpenHandcraftWindow, nil, "*",
                false, recipe)
            line.iconTexture = recipe:getIconTexture()
            line.badColor = not player:isRecipeActuallyKnown(recipe)
        end
    end
end

local doRecipeList = ISInventoryPaneContextMenu.doRecipeList
function ISInventoryPaneContextMenu.doRecipeList(context, text, item, recipes, player, ...)
    doRecipeList(context, text, item, recipes, player, ...)
    Menu.addStationRecipes(context, item, recipes, player)
end

Deadhide.Menu = Menu
return Menu
