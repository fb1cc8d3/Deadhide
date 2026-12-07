-- Deadhide: server code (runs on the server and in single player; multiplayer clients load it too).
-- A client sends a command with: sendClientCommand(getPlayer(), "Deadhide", "hello", {})
if isClient() then
    return
end

local function onClientCommand(module, command, player, args)
    if module ~= "Deadhide" then
        return
    end
    if command == "hello" then
        print("Deadhide: hello from " .. tostring(player:getUsername()))
    end
end

Events.OnClientCommand.Add(onClientCommand)
