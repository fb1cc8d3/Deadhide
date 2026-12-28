# Deadhide: how it works, and what was tested

For modders and the curious. To play, the [README](../README.md) is enough. *[Version française](technical.fr.md)*

## Zombies and sight

In Build 42, zombies see with `IsoZombie.spottedNew`: light, angle, movement, crouching, traits. No clothing counts
there, and Lua cannot change that computation: the camouflage acts after the sighting. The details, with line numbers
in the game's code, are at the top of `lua/client/Deadhide_Camo.lua`:

- The camouflage adds up each zombie's look at a camouflaged player. Until that look reaches the hesitation time, the
  zombie drops its target and forgets it saw you: the mod makes it "useless" just for the game's own sighting call,
  which then clears both. Otherwise the game would force the target back for about 15 seconds.
- A hesitating zombie is stopped where it stands, as the game's smoke trap does, even while it lunges or strikes
  at the player (0.4.0), and the walk its sighting asked for is cancelled.
- When it charges, the zombie starts walking at once. Behind a wall, a door or a window, it goes into the game's
  path-finding state, which breaks the door and climbs the window.
- The way the player moves sets how much each second of look counts, and shortens the "seen at once" distance
  (less than one floor apart: the game's distance leaves the floor out).
- Invisible at level 10, the looks fade instead of adding up and nothing is "seen at once": the zombie drops the
  player each time it spots them, unless it is a witness (the player ran, or hit it). A look is kept for each zombie,
  with its online id and its persistent outfit id to tell a reused zombie object; the outfit id's "no hat" bit
  (32768), which the game sets when the zombie's hat falls off under a hit, is left out of that comparison.

## Everything else

The rest goes through the game's own mechanisms:

- the walk of the dead plays the game's zombie animations, which its human skeleton also loads, through six animation
  nodes of the mod (`media/AnimSets/player`); the animation moves the player, so its speed is the walking speed. A load,
  tiredness or a wounded leg slow it, and it is never faster than this player's normal walk;
- skinning is a timed action like butchering animals;
- tanning and drying are recipes of their stations (`Tags = TanLeather` and `DryLeatherMedium`);
- the sickness is the game's corpse sickness (`CharacterStat.FOOD_SICKNESS`);
- the profession is a `character_profession_definition` with its recipes (`GrantedRecipes`), and the ledger is a book
  that teaches recipes (`LearnedRecipes`). The recipes made by hand are in `module Base`, where the game looks for a book's
  recipes; the two station recipes keep their module and text, or a hide being tanned or dried would be cancelled;
- the pieces are the game's hockey mask and poncho models with the mod's own textures. Each piece has its own clothing
  item (`media/clothing/clothingItems`, listed in `media/fileGuidTable.xml`), so the game's hide mask and tarp poncho
  stay untouched. The scripts that painted the textures and icons are in `dev/visuals/`.

## Multiplayer

- **Who does what**:
  - The server decides everything that matters. It runs the skinning, which marks the corpse for everyone and creates
    the items, and the recipes. It rots fresh pieces every 10 in-game minutes and gives the sickness for each in-game
    minute, also when the server speeds up time (0.3.2). It gives the Mimicry XP, capped per hour.
  - An action queued during the skinning (a weapon taken back from the inventory) runs after it (0.3.2).
  - A corpse already skinned, then dragged or taken out of a trunk, loses its mark in the players' games: the server
    sends it again as soon as someone tries to skin it (0.3.3).
  - The camouflage runs in each player's game (`lua/client`). It only changes the zombies that game drives, and only
    for its own players. The game reports hesitations to the server every 3 seconds for the XP, and the server checks
    what it receives. After a freeze of a few seconds it counts all the reports of that time (0.4.0).
  - The server's messages name the item in the player's language: a dedicated server has no translations of mods.
  - The game does not send animation variables to the other players: each game tells the server when its player starts
    or stops walking like the dead, and the others show it (0.4.0).
- A zombie can spot a player only in that player's game (`IsoPlayer.updateLOS`). If another player's game takes the
  zombie while it hesitates, the zombie loses sight of the camouflaged player. That makes the player harder to find,
  never easier.

## Tests in game

On the pz-modkit bench, December 2026.

- **Tried on the pz-modkit bench** (7 December 2026, game 42.22.2), with no Lua error:
  - single player: skinning, the five hand recipes, tanning at the barrel, drying started on the rack, reading and
    writing the ledger, rot, sickness, rain, the ledger's loot;
  - dedicated server with two players: profession picked at creation, skinning by the second player (corpse marked
    for all), fresh mask dated in the player's game, camouflage and XP, sickness, rot and the mask's removal seen by
    the other player;
  - hosted game: the host's profession, rot with the translated message, the host's camouflage and XP.
- **Tanning line** (pz-modkit 0.4.7 bench, game sped up 40 times): the end of a drying in single player (the tanned hide
  came out after 129 in-game hours), and on a dedicated server a Corpse Tanner who tans a hide at the barrel (hide and
  brain tan used, wet hide and bowl back, the same inventory in the player's game and on the server) and dries it on the
  rack until the tanned hide comes out, then takes it (one tanned hide in the player's game and on the server).
- **Tried again before publication** (10 December 2026, pz-modkit 0.5.82 bench, game 42.22.2), in the three modes
  (dedicated server with two players, hosted game, single player), with no error from the mod: profession, skinning,
  fresh piece dated, worn down and rotting away with its message, camouflage (a level 10 zombie hesitates 6.0 s, then
  charges), a strike or a run seen by a hesitating zombie makes it charge at once, Mimicry XP and its hourly cap,
  the whole tanning line (tanning, a full drying on a dedicated server, sewing), the ledger, and the player's
  progress kept across a server restart.
- **Invisibility at level 10** (0.3.0, 10 December 2026, pz-modkit 0.5.84 bench, game 42.22.2), in the three modes,
  with no error from the mod:
  - zombies 2 to 9 tiles away, turned towards the player, never charged in 20 to 25 s, even the one next to them;
  - running made every zombie that saw it charge; a strike in the air gave nothing away;
  - a knife hit made the zombie hit charge and not the others, also once its hat fell off (hosted game: the game's own
    fall; single player and hosted game: the "no hat" bit set right after the hit);
  - the mask taken off among the zombies: they charged after the one-piece hesitation (6 s in single player), not at
    once;
  - level 9 measured 10.9 s; a new world gets 12 s at level 10; on a server, a world made before keeps its saved
    6 s.
- In game, 0.3.2 (18 December 2026, game 42.23.0, dedicated server, hosted game and single player, filmed): a weapon
  queued during the skinning is equipped afterwards; two players skinning the same corpse get one hide; the sickness
  of a fresh mask at 40 times speed: 0.056 to 0.060 a minute (0.0567 expected).
- In game, 0.3.3 (26 December 2026, game 42.23.0, the three modes, filmed): a 28 s pause in single player takes nothing
  off the witnesses' memory; a skinned corpse that was dragged can't be skinned again.
- In game, 0.4.0 (27 December 2026, game 42.23.0, the three modes, filmed), 12 zombies around the player:
  - level 10, walking like the dead: across the group and back, down to 0.4 tile from them, no charge in 16 to 25 s;
    crouched or standing still, none either; walking normally, they charged after 8.5 to 8.8 s (8 expected); running, at
    once; a bat blow turned only the zombie hit;
  - walking like the dead: 5.4 and 5.8 s at level 3 (6.3 expected), 12 s at level 5 (11.7), 18.6 s at level 7 (22.5: the
    halts at each half-turn count more);
  - the other player sees the walk start and stop (key, menu) and a new character after a death walks normally; a broken
    leg slows it (0.83 tile a second instead of 1.5);
  - a zombie already lunging stops once it has forgotten the player.
- In game, 0.4.0 (28 December 2026, dedicated server unless noted, filmed): a horde called by a noise walks past a player standing
  still; a zombie hit while it hesitates starts after 3.6 s; the last piece taken off, 0.7 s; the run key locked on while
  standing still, no charge; rain does not count in a car; the ledger's recipe menu. Single player: game time ×5 shortens the
  hesitation as it should (12 s become 3.2 s); on a horse (Horse Mod), a normal walk, and a gallop counts as running. A world
  begun in 0.3.2 keeps the pieces worn and the hides.
- Outside the game only, with its own classes (42.23.0), at level 10 with both pieces: a zombie that plays dead wakes within
  about 1.3 tile, one sitting against a wall stands up, and one eating a corpse stops and stands up; none struck. The
  game gives the target back and reads it in the same frame, before the mod can take it away. ⏳ To be seen in game.

## Tests without the game

- `lua tests/sim_deadhide.lua`: a simulated game in the real order of frames. Its 287 checks cover:
  - levels, pieces, distance; walking, crouching, standing still, walking like the dead (0.4.0);
  - the walk of the dead: key, menu, wounds, the other players, a new character after a death (0.4.0);
  - witnesses and forgetting, a paused game (0.3.3);
  - the owned zombie in multiplayer, walls and reused zombies;
  - fresh pieces, rain (none in a vehicle), XP per hesitation;
  - options at their ends: a look that hardly fades, a hesitation of 0 (0.4.0);
  - 20 zombies at once;
  - invisibility at level 10: running, strikes and hits, the set's condition and rain, a piece taken off, a zombie's
    hat knocked off.
- `lua tests/sim_server.lua` (131 checks): rot (also of a piece cut from an old hide, 0.4.2), sickness (also with skipped minutes, and for days of 15 minutes to 24 hours), the XP and its cap, which corpses
  can be skinned and the skinning action's checks, in single player, on a server and in a player's game; the ledger's
  recipe menu (0.4.0); the server's clock set back an hour (0.4.1).
- `lua tests/sim_settings.lua` (0.4.1): the key found again in a `ModOptions.ini` that the game glued into one line, which it does
  when the Options are accepted while the mod is not active.
- pz-modkit 0.5.142: `lint_mod`, `check_translations`, `translation_coverage` and `check_kahlua` report no error.

## Sources

Read in the installed game (42.22.2), names only (no game code is copied into this repository):

- sighting: `IsoZombie.spottedNew`, `IsoPlayer.updateLOS`, `IsoZombie.pathToCharacter`;
- multiplayer: `NetworkZombieManager.canSpotted` and `updateAuth` (who owns a zombie, who can spot whom);
- stopping and walking: `IsoTrap` (smoke trap), `ZombieIdleState`, `WalkTowardState`, `PathFindState`;
- reused zombies: `VirtualZombieManager.reuseZombie`, `IsoZombie.resetForReuse`;
- zombies' hats that fall: `IsoGameCharacter.helmetFallFromWornItems` (the hide mask has no `ChanceToFall`: a hole
  breaks it instead, `addHole`, run with the game's own classes, 42.23.0);
- corpse sickness: `BodyDamage.UpdateIllness`; tanning and drying: the `TanninBarrel` and `DryingRackMedium`
  stations (`entity_leather_prep.txt`); crafting: `ISHandcraftAction.lua`.

Tools: [pz-modkit](https://github.com/fb1cc8d3) 0.4.7 (`lua_api`, `find_recipe`, `where_to_find`, `lint_mod`,
`check_translations`, `check_kahlua`, the multiplayer bench, its web page).
