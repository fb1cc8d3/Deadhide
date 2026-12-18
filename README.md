# Deadhide

<img src="docs/images/banniere.png" width="100%" alt="Deadhide, like a 1993 horror VHS cover: a Corpse Tanner in a dead hide mask by torchlight, the horde behind. They stop. They stare. Then they charge.">

Version 0.3.2 - a Project Zomboid **Build 42** mod · Steam Workshop: [3854025981](https://steamcommunity.com/sharedfiles/filedetails/?id=3854025981) · *[Version française](README.fr.md)*

Skin the dead, tan their hide and wear it: zombies hesitate before they charge, and at the top of the skill they no
longer see you at all unless you run. A new profession and a skill of its own.

![In game: a zombie stops a few steps away from a Corpse Tanner in a dead hide mask and poncho](docs/images/in-game-hesitation.png)

| Tanned pieces | Fresh pieces | The items |
|---|---|---|
| ![A character in the tanned mask and poncho, in game](docs/images/in-game-tanned.png) | ![A character in the fresh mask and poncho, in game](docs/images/in-game-fresh.png) | ![The icons of the mod's items and of the Corpse Tanner](docs/images/icons.png) |

## What it does

Wear a mask and a poncho cut from the hide of the dead. A zombie that spots you does not charge at once: it stops and
looks at you. If it looks long enough, it charges as usual. If you leave its sight, it forgets you, half a second of
its look for each second.

![How long a zombie hesitates, by Mimicry level](docs/images/hesitation.svg)

| Mimicry level | Mask and poncho | One piece | Seen at once closer than |
|---|---|---|---|
| 0 | 0.5 s | 0.25 s | 3 tiles |
| 5 | 6.25 s | 3.1 s | 2.1 tiles (one piece: 2.55) |
| 9 | 10.85 s | 5.4 s | 1.38 tiles (one piece: 2.19) |
| 10 | **invisible** | 6 s | never (one piece: 2.1) |

**Level 10**: with the mask and the poncho, zombies no longer see you at all, even next to you. Running or sprinting
gives you away, and the zombie you hit turns on you, that one only; a strike that hits nothing gives nothing away. Each
piece must be in fair condition (30 % or more) and not soaked; otherwise level 10 gives a 12 s hesitation, like one
piece gives 6 s. The server can turn invisibility off (*Invisible at level 10*).

Two ways to dress:

- **Fresh hide**, quick to make: 30 % more camouflage. But the piece rots in two and a half days and makes you sick
  while you wear it.
- **Tanned hide**, longer to make: the piece lasts.

## How to get the pieces

1. **Skin**: right-click a zombie corpse with a butchering knife (kitchen knife, hunting knife…), "Skin the Corpse".
   You get a **Fresh Dead Hide** (two at times, more often with Butchering) and a **Zombie Brain**, and some blood on
   your clothes. A corpse is skinned once.
2. **Fresh pieces** (crafting menu, next to a work surface): with a sharp knife or scissors, *Cut Fresh Dead Hide
   Mask* (1 hide) or *Cut Fresh Dead Hide Poncho* (2 hides). The piece is as old as its hide: a hide one day old makes
   a piece that rots one day sooner.
3. **Tanned pieces**:
   - brain tan comes from the game's recipe, which takes the zombie brain;
   - *Tan Dead Hide* in the game's **tannin barrel** gives a **Wet Tanned Dead Hide** (and the bowl back);
   - *Dry Dead Hide* on the game's **medium drying rack** turns it into a **Tanned Dead Hide**, as long as the game's
     medium leather;
   - with heavy thread, a needle and scissors or a knife, *Sew Dead Hide Mask* (1 tanned hide) or *Sew Dead Hide
     Poncho* (3 tanned hides).

These seven recipes must be learnt. The **Corpse Tanner** profession knows them from the start. Other characters learn
them from **The Corpse Tanner's Ledger**:

| Where | Chance per piece of furniture |
|---|---|
| Butcher shops (shelves) | ≈ 7.8 % |
| Hunting, camping and fishing stores (counters, shelves) | ≈ 7.8 % |
| Sewing stores and tailoring workshops | ≈ 3.9 % |
| Bookstores (outdoors shelf) | ≈ 3.9 % |
| Libraries | ≈ 2 % |
| Homes: attics, closets, garages, living rooms | ≈ 0.8 % |

A tanner can also write one, *Write the Corpse Tanner's Ledger*, with a pencil or a pen, in a notebook or a journal.

## In game

- **Corpse Tanner**: costs 4 points (like the mechanic). Mimicry 2, Butchering 2, Tailoring 1 and the seven recipes.
- Wear both pieces for the full hesitation; one piece gives half of it. Fresh pieces count 30 % more.
- **Fresh pieces**: their condition drops with time, then they fall apart ("… has rotted away"). While worn, each one
  makes you sick like 3 corpses around you, scaled by the game's "Decaying corpse health impact" option (nothing when
  it is "None"). A mask that filters the smell of corpses protects from it.
- **Rain**: a wet piece, or rain falling on you outside, loses up to half of its camouflage.
- **Crouched**, a zombie's look counts 0.6: 18 s instead of 10.85 at level 9.
- **No hesitation** if you run, sprint, strike or shoot while it looks at you, or if you are too close. A zombie that
  saw you give yourself away, or that you hit, becomes a **witness**: it charges at once and sees through the hide for
  2 minutes. Invisible at level 10, only running gives you away, and only the zombie you hit turns on you.
- Each zombie that hesitates before you gives **Mimicry** XP (2 by default, 60 an hour at most, before the game's
  skill multiplier: a character with no starting points in Mimicry gets a quarter of it, the Corpse Tanner more).
- A zombie already attacking is never touched. Like any mask in the game, the mask can **fall off** when a zombie hits
  your head. At level 10 that ends the invisibility: the zombies looking at you charge after the one-piece hesitation
  (6 s), not at once.

Server options (page *Deadhide*):
- *Camouflage*, *Forgetting speed*, *Crouched*, *Witnesses remember (seconds)*, *Mimicry XP multiplier*;
- *Seen at once within (tiles), level 0*, *Seen at once within (tiles), level 10*;
- *Hesitation (seconds), level 0*, *Hesitation (seconds), level 10* (12 s since 0.3.0: a world made before keeps its
  saved 6 s; set it to 12 in the server's options for the new strength);
- *Invisible at level 10* (on by default);
- *Fresh piece bonus*, *Fresh pieces last (days)*, *Fresh pieces make you sick (corpses)*;
- *Rain weakening*;
- *Mimicry XP per hesitation* and *Mimicry XP per hour, at most*;
- *Ledger loot* (0: never found).

## How it works

In Build 42, zombies see with `IsoZombie.spottedNew`: light, angle, movement, crouching, traits. No clothing counts
there, and Lua cannot change that computation: the camouflage acts after the sighting. The details, with line numbers
in the game's code, are at the top of `lua/client/Deadhide_Camo.lua`:

- The camouflage adds up each zombie's look at a camouflaged player. Until that look reaches the hesitation time, the
  zombie drops its target and is made "useless" for one frame. Without that frame, the game would force the target
  back for about 15 seconds.
- A hesitating zombie is stopped where it stands, as the game's smoke trap does, and the walk its sighting asked for
  is cancelled.
- When it charges, the zombie starts walking at once. Behind a wall, a door or a window, it goes into the game's
  path-finding state, which breaks the door and climbs the window.
- Invisible at level 10, the hesitation never ends and nothing is "seen at once": the zombie drops the player each time
  it spots them, unless it is a witness (the player ran, or hit it). A look is kept for each zombie, with its online id
  and its persistent outfit id to tell a reused zombie object; the outfit id's "no hat" bit (32768), which the game sets
  when the zombie's hat falls off under a hit, is left out of that comparison.

The rest goes through the game's own mechanisms:

- skinning is a timed action like butchering animals;
- tanning and drying are recipes of their stations (`Tags = TanLeather` and `DryLeatherMedium`);
- the sickness is the game's corpse sickness (`CharacterStat.FOOD_SICKNESS`);
- the profession is a `character_profession_definition` with its recipes (`GrantedRecipes`), and the ledger is a book
  that teaches recipes (`LearnedRecipes`);
- the pieces are the game's hockey mask and poncho models with the mod's own textures. Each piece has its own clothing
  item (`media/clothing/clothingItems`, listed in `media/fileGuidTable.xml`), so the game's hide mask and tarp poncho
  stay untouched. The scripts that painted the textures and icons are in `dev/visuals/`.

## Multiplayer

- **Who does what**:
  - The server decides everything that matters. It runs the skinning, which marks the corpse for everyone and creates
    the items, and the recipes. It rots fresh pieces every 10 in-game minutes and gives the sickness for each in-game
    minute, also when the server speeds up time (0.3.2). It gives the Mimicry XP, capped per hour.
  - An action queued during the skinning (a weapon taken back from the inventory) runs after it (0.3.2).
  - The camouflage runs in each player's game (`lua/client`). It only changes the zombies that game drives, and only
    for its own players. The game reports hesitations to the server every 3 seconds for the XP, and the server checks
    what it receives.
  - The server's messages name the item in the player's language: a dedicated server has no translations of mods.
- A zombie can spot a player only in that player's game (`IsoPlayer.updateLOS`). If another player's game takes the
  zombie while it hesitates, the zombie loses sight of the camouflaged player. That makes the player harder to find,
  never easier.
- **Tried** in single player, on a dedicated server with two players and in a hosted game (details below).
- **Good to know**: like the game's own masks, the mask often fell off when a zombie hit the player, which ends the
  invisibility (seen in every mode).

<details>
<summary>The tests on the pz-modkit bench (7 and 10 December 2026)</summary>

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
  - level 9 measured 10.9 s; a new world gets 12 s at level 10, a world made before keeps its saved 6 s.

</details>

## Tests

- `lua tests/sim_deadhide.lua`: a simulated game in the real order of frames. Its 98 checks cover:
  - levels, pieces, distance, crouching;
  - witnesses and forgetting;
  - the owned zombie in multiplayer, walls and reused zombies;
  - fresh pieces, rain, XP per hesitation;
  - 20 zombies at once;
  - invisibility at level 10: running, strikes and hits, the set's condition and rain, a piece taken off, a zombie's
    hat knocked off.
- `lua tests/sim_server.lua` (68 checks): rot, sickness (also with skipped minutes), the XP and its cap, which corpses
  can be skinned and the skinning action's checks, in single player, on a server and in a player's game.
- pz-modkit 0.5.105: `lint_mod`, `check_translations`, `translation_coverage` and `check_kahlua` report no error.
- In game, 0.3.2 (18 December 2026, game 42.23.0, dedicated server, hosted game and single player, filmed): a weapon
  queued during the skinning is equipped afterwards; two players skinning the same corpse get one hide; the sickness
  of a fresh mask at 40 times speed: 0.056 to 0.060 a minute (0.0567 expected).

## Installation

- **Steam Workshop**: subscribe to [Deadhide](https://steamcommunity.com/sharedfiles/filedetails/?id=3854025981), then enable
  **Deadhide** in the game's Mods menu. On a server, add `3854025981` to `WorkshopItems=` and `Deadhide` to `Mods=`.
- **By hand**: copy the folder `mod/Contents/mods/Deadhide` into your `Zomboid/mods/` folder (`~/Zomboid/mods/` on
  Linux and macOS, `C:\Users\<you>\Zomboid\mods\` on Windows).

## Compatibility

- Game version: Build 42 (42.22 or newer).
- Mod ID: `Deadhide`. No required mod.
- Languages: English, French, Spanish (also Mexico, Chile and Argentina), Brazilian Portuguese, Russian, Simplified
  Chinese.
- Mods that change zombie targeting or their "useless" flag may conflict.
- Bandits (NPC mod): not tried yet.

## Sources

Read in the installed game (42.22.2), names only (no game code is copied into this repository):

- sighting: `IsoZombie.spottedNew`, `IsoPlayer.updateLOS`, `IsoZombie.pathToCharacter`;
- multiplayer: `NetworkZombieManager.canSpotted` and `updateAuth` (who owns a zombie, who can spot whom);
- stopping and walking: `IsoTrap` (smoke trap), `ZombieIdleState`, `WalkTowardState`, `PathFindState`;
- reused zombies: `VirtualZombieManager.reuseZombie`, `IsoZombie.resetForReuse`;
- masks that fall: `IsoGameCharacter.helmetFallFromWornItems`;
- corpse sickness: `BodyDamage.UpdateIllness`; tanning and drying: the `TanninBarrel` and `DryingRackMedium`
  stations (`entity_leather_prep.txt`); crafting: `ISHandcraftAction.lua`.

Tools: [pz-modkit](https://github.com/fb1cc8d3) 0.4.7 (`lua_api`, `find_recipe`, `where_to_find`, `lint_mod`,
`check_translations`, `check_kahlua`, the multiplayer bench, its web page).

## Report a bug

Open an issue on this repository with the game version, single player or server, and the console lines after
`Deadhide`.

## Credits and rights

- fb1cc8d3: code and design. Made with pz-modkit 0.4.7 (API checks, lint, multiplayer bench).
- Banner, Workshop picture and icon (a 1993 VHS cover): rendered from the game's own models and animations;
  lettering in Eater, Bebas Neue and Oswald (SIL Open Font License 1.1).
- All rights reserved. Project Zomboid and its assets belong to The Indie Stone.
