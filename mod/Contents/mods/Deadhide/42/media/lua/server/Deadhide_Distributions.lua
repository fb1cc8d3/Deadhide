-- Deadhide: where the Corpse Tanner's Ledger lies in the world (ProceduralDistributions, game 42.22.2).
-- Each line: { weight, "ListName" }. A weight is about the chance (in %) at each roll of the furniture; these lists
-- roll 4 times per piece of furniture. Rare, like the game's hide-sewing magazines (TailoringMag1 and 3):
--   ButcherLiterature  butcher shops, where the game's butchering books are
--   CampingStoreBooks  camping, fishing and hunting stores
--   TailoringLiterature tailoring workshops and sewing stores
--   BookstoreOutdoors  the outdoors shelf of bookstores
--   LibraryOutdoors    libraries
--   Hunter             a very small chance in homes (attics, closets, garages)
--
-- The option "Ledger loot" (Deadhide.LedgerLoot) multiplies the weights (0: never). The lists are filled while the
-- game loads, before the save's options are known: they are filled again afterwards if the option differs.
-- The server rolls the loot in multiplayer (the game itself in single player): this file is in lua/server, which
-- multiplayer players' games load too; nothing here harms them (the server's lists are the ones rolled).
require "Items/ProceduralDistributions"
local Deadhide = require "Deadhide_Shared"

local LOOT = {
    ["Deadhide.TannersLedger"] = {
        { 2.0, "ButcherLiterature" },
        { 2.0, "CampingStoreBooks" },
        { 1.0, "TailoringLiterature" },
        { 1.0, "BookstoreOutdoors" },
        { 0.5, "LibraryOutdoors" },
        { 0.2, "Hunter" },
    },
}

local PREFIX = "Deadhide."
local touched = {}
local appliedMultiplier

local function lootMultiplier()
    local m = tonumber(Deadhide.option("LedgerLoot")) or 1.0
    if m < 0 then
        m = 0
    end
    return m
end

local function insertLoot(multiplier)
    if multiplier <= 0 then
        return
    end
    for fullType, entries in pairs(LOOT) do
        for _, e in ipairs(entries) do
            local list = ProceduralDistributions.list[e[2]]
            if list and list.items then
                table.insert(list.items, fullType)
                table.insert(list.items, e[1] * multiplier)
                touched[list] = true
            else
                print("[Deadhide] loot list not found: " .. e[2])
            end
        end
    end
end

local function removeLoot()
    for list in pairs(touched) do
        local items = list.items
        for i = #items - 1, 1, -2 do
            if type(items[i]) == "string" and string.sub(items[i], 1, #PREFIX) == PREFIX then
                table.remove(items, i + 1)
                table.remove(items, i)
            end
        end
    end
    touched = {}
end

local function onPreDistributionMerge()
    appliedMultiplier = lootMultiplier()
    insertLoot(appliedMultiplier)
end

local function onInitGlobalModData()
    local m = lootMultiplier()
    if m == appliedMultiplier then
        return
    end
    removeLoot()
    appliedMultiplier = m
    insertLoot(m)
    if not isClient() then
        ItemPickerJava.Parse()
    end
    print("[Deadhide] ledger loot multiplier from the save options: " .. tostring(m))
end

Events.OnPreDistributionMerge.Add(onPreDistributionMerge)
Events.OnInitGlobalModData.Add(onInitGlobalModData)
-- 0.4.0 : l'option changée sur un serveur en marche ne comptait qu'au redémarrage suivant : relue toutes les 10 minutes de jeu
if not isClient() then Events.EveryTenMinutes.Add(onInitGlobalModData) end
