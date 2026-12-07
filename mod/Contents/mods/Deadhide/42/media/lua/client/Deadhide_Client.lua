-- Deadhide: client code (runs in each player's game).
local Deadhide = require "Deadhide_Shared"

local function onGameStart()
    local options = SandboxVars.Deadhide or {}
    if options.Enabled == false then
        return
    end
    -- the text is in common/media/lua/shared/Translate/EN/IG_UI.json
    local text = getText("IGUI_Deadhide_Hello") .. " " .. Deadhide.VERSION
    print(text)   -- in console.txt
    local player = getPlayer()
    if player then
        HaloTextHelper.addText(player, text)   -- above the character's head, for a few seconds
    end
end

Events.OnGameStart.Add(onGameStart)
