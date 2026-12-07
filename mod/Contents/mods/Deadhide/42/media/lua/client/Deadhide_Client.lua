-- Deadhide: messages from the server to a player's game (multiplayer); in single player Deadhide_Server.lua shows them
-- itself. The server sends an item's full type, named here in the player's language (a dedicated server has none of
-- the mod's translations).
local Deadhide = require "Deadhide_Shared"

local function onServerCommand(module, command, args)
    if module ~= Deadhide.COMMAND or command ~= "tell" or type(args) ~= "table" or type(args.key) ~= "string" then
        return
    end
    local player = getPlayer()
    if player then
        local name = type(args.item) == "string" and getItemNameFromFullType(args.item) or nil
        HaloTextHelper.addBadText(player, getText(args.key, name))
    end
end

Events.OnServerCommand.Add(onServerCommand)
