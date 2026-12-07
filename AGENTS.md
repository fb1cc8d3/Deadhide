# AGENTS.md - Deadhide

Notes for AI coding agents working on this Project Zomboid **Build 42** mod (mod id `Deadhide`).

## Layout

- `mod/Contents/mods/Deadhide/42/`: what Build 42 loads: `mod.info`, `poster.png`, `icon.png` and `media/` (Lua in `lua/client`, `lua/shared`, `lua/server`; item and recipe scripts in `scripts/`).
- `mod/Contents/mods/Deadhide/common/`: translations (`media/lua/shared/Translate/<LANG>/*.json`) and files shared by every game version. The game does not load the mod without this folder, even empty.
- `mod/` is the Workshop upload folder: `workshop.txt` (title, description, tags) and `preview.png`.

## Rules

- The game's Lua is Kahlua, a Lua 5.1 subset. Check new Lua with pz-modkit's `check_kahlua`.
- `lua/client` runs on players' machines only; `lua/shared` everywhere; `lua/server` on the server, in single player, **and also on multiplayer clients**: start server-only files with `if isClient() then return end`.
- In multiplayer the server decides: create items, change the world and hurt players or zombies in server code. A client asks with `sendClientCommand(player, module, command, args)`, handled in `Events.OnClientCommand`; the server answers with `sendServerCommand`, handled in `Events.OnServerCommand`. Check what a client sends.
- Never invent item properties, tags, recipe fields or Lua functions: look them up in the installed game with pz-modkit (`find_item`, `find_recipe`, `find_tag`, `find_script`, `lua_api`) and copy the shape of a vanilla example.
- Every text a player sees goes through `getText` with a key in `Translate/EN`; the other languages fall back to English.
- For each release: raise `modversion` in `mod.info` and add an entry to `CHANGELOG.md`.

## Check before you finish

- `pz-modkit lint-mod mod/Contents/mods/Deadhide` (MCP tool `lint_mod`): fix every error.
- `pz-modkit check-translations mod/Contents/mods/Deadhide`, and `pz-modkit check-kahlua mod/Contents/mods/Deadhide` when `luac` is installed.
- Before a release: `check_version`, `check_workshop` and `check_readme` on this folder.
- Multiplayer: `mp_setup`, `mp_server` and `mp_client` start a local dedicated server and game clients on this machine (pz-modkit's mp-test skill explains the steps).
- Nothing is uploaded by these tools: the author publishes from the game's Workshop menu.
