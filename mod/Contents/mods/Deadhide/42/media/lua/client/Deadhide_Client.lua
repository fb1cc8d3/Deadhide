-- Deadhide: messages from the server to a player's game (multiplayer); in single player Deadhide_Server.lua shows them
-- itself. The server sends an item's full type, named here in the player's language (a dedicated server has none of
-- the mod's translations).
local Deadhide = require "Deadhide_Shared"

-- In split screen one connection carries several players and gets the message once: the server says whose it is.
local function whose(id)
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        if player and player:getOnlineID() == id then
            return player
        end
    end
    return getPlayer()
end

local function onServerCommand(module, command, args)
    if module ~= Deadhide.COMMAND or command ~= "tell" or type(args) ~= "table" or type(args.key) ~= "string" then
        return
    end
    local player = whose(args.id)
    if player then
        local name = type(args.item) == "string" and getItemNameFromFullType(args.item) or nil
        HaloTextHelper.addBadText(player, getText(args.key, name))
    end
end

Events.OnServerCommand.Add(onServerCommand)
