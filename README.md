# Deadhide

<img src="docs/images/banniere.png" width="100%" alt="Deadhide, like a 1993 horror VHS cover: a Corpse Tanner in a dead hide mask by torchlight, the horde behind. They stop. They stare. Then they charge.">

Version 0.4.4 - a Project Zomboid **Build 42** mod · Steam Workshop: [3854025981](https://steamcommunity.com/sharedfiles/filedetails/?id=3854025981) · *[Version française](README.fr.md)*

Skin the dead, tan their hide and wear it: zombies hesitate before they charge. Learn to walk like one of them, and at
the top of the skill you can cross a horde unseen. A new profession and a skill of its own.

![In game: a zombie stops a few steps away from a Corpse Tanner in a dead hide mask and poncho](docs/images/in-game-hesitation.png)

| Tanned pieces | Fresh pieces | The items |
|---|---|---|
| ![A character in the tanned mask and poncho, in game](docs/images/in-game-tanned.png) | ![A character in the fresh mask and poncho, in game](docs/images/in-game-fresh.png) | ![The icons of the mod's items and of the Corpse Tanner](docs/images/icons.png) |

## What it does

Wear a mask and a poncho cut from the hide of the dead. A zombie that spots you does not charge at once: it stops and
looks at you. If it looks long enough, it charges as usual. If you leave its sight, it forgets you, half a second of
its look for each second.

**Act dead.** How you move decides how long the look lasts, with the mask and the poncho:

![How long a zombie looks before it charges, by Mimicry level and by the way you move](docs/images/hesitation.svg)

| Mimicry level | Walking normally | Crouched | Standing still | Walking like the dead |
|---|---|---|---|---|
| 0 | 1.3 s | 3.3 s | 4 s | not learnt yet |
| 3 | 3.3 s | 8.3 s | 10 s | 6.3 s |
| 5 | 4.7 s | 11.7 s | 14 s | 11.7 s |
| 7 | 6 s | 15 s | 18 s | 22.5 s |
| 9 | 7.3 s | 18.3 s | 22 s | 55 s |
| 10 | 8 s | **invisible** | **invisible** | **invisible** |

One piece alone gives half of these times. A zombie closer than 3 tiles at level 0, 1.4 at level 9, sees you at once
when you walk normally. Act dead and it can come closer: half that distance when you stand still, down to half a tile
when you walk like the dead at high level.

**The walk of the dead**: from Mimicry level 3, as soon as you wear a piece, your character staggers and stands like a
zombie, with the game's own zombie animations, quiet footsteps included. It is slower than a normal walk (about two
thirds of its speed at level 10) and gets faster and more convincing at each level. The **9** key (mod options), or the
menu of the worn piece, goes back to a normal walk. Running, crouching and aiming look as usual.

**Level 10**: with the mask and the poncho, zombies no longer see you at all, even next to you, **as long as you act
dead**: walking like them, crouched or standing still. A horde drawn by a noise walks past you. Walk normally and
they look at you again; run and you are given away. The zombie you hit turns on you, that one only; a strike that hits
nothing gives nothing away. Each piece must be in fair condition (30 % or more) and not soaked; otherwise the zombies
look at you before they charge: 8 s walking normally, 24 s standing still, down to half of that when the pieces are
soaked. The server can turn invisibility off (*Invisible at level 10*).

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
   a piece that rots one day sooner. Even from an old hide, it lasts at least 6 hours. The game's fridge keeps a hide
   fresh five times longer.
3. **Tanned pieces**:
   - brain tan comes from the game's recipe, which takes the zombie brain;
   - *Tan Dead Hide* in the game's **tannin barrel** gives a **Wet Tanned Dead Hide** (and the bowl back);
   - *Dry Dead Hide* on the game's **medium drying rack** turns it into a **Tanned Dead Hide**, as long as the game's
     medium leather;
   - with heavy thread, a needle and scissors or a knife, *Sew Dead Hide Mask* (1 tanned hide) or *Sew Dead Hide
     Poncho* (3 tanned hides).

These seven recipes must be learnt. The **Corpse Tanner** profession knows them from the start. Other characters learn
them from **The Corpse Tanner's Ledger**:

| Where | Chance per piece of furniture (1) |
|---|---|
| Sewing stores and tailoring workshops (side tables) | ≈ 2.4 % |
| Bookstores (outdoors shelf, one per store) | ≈ 2.4 % |
| Butcher shops (shelves) | ≈ 1.5 % |
| Libraries (outdoors shelf, one per library) | ≈ 1.2 % |
| Hunting, camping and fishing stores (counters, shelves) | ≈ 1 % |
| Homes: attics, closets, garages, living rooms | less than 0.01 % |

(1) With the game's *Apocalypse* preset (recipe loot: 0.6). The option *Ledger loot* multiplies these chances.

A tanner can also write one, *Write the Corpse Tanner's Ledger*, with a pencil or a pen, in a notebook or a journal with
nothing written in it.

## In game

- **Corpse Tanner**: costs 4 points (like the mechanic). Mimicry 2, Butchering 2, Tailoring 1 and the seven recipes.
- Wear both pieces for the full hesitation; one piece gives half of it. Fresh pieces count 30 % more.
- **Driving** with the engine on, aiming on the move, dragging a corpse or pushing through trees counts as walking
  normally. So does riding a horse (Horse Mod); a gallop counts as running.
- **Fresh pieces**: their condition drops with time, then they fall apart ("… has rotted away"). While worn, each one
  makes you sick like 3 corpses around you, scaled by the game's "Decaying corpse health impact" option (nothing when
  it is "None"). A mask that filters the smell of corpses protects from it.
- **Rain**: a wet piece, or rain falling on you outside, loses up to half of its camouflage. In a vehicle or under
  an open umbrella, the rain does not count.
- **No hesitation** if you run, sprint, strike or shoot while it looks at you, or if you are too close. A zombie that
  saw you give yourself away, or that you hit, becomes a **witness**: it charges at once and sees through the hide for
  2 minutes. At level 10, in an outfit that makes you invisible, only running gives you away, and only the zombie you
  hit turns on you.
- A zombie that has started to charge does not stop because you do: get out of its sight.
- Each zombie that hesitates before you gives **Mimicry** XP: 1 if you walk normally, 2 if you crouch or stand still, 3
  if you walk like the dead, 40 an hour at most, before the game's skill multiplier (a character with no starting points
  in Mimicry gets a quarter of it, the Corpse Tanner more). Having read the Corpse Tanner's Ledger doubles the XP of a
  character with no starting points.
- The strike of a zombie that has charged is never touched. A blow to the head can **tear the mask**: it leaves your face
  and stays, broken, in your inventory until you mend it (*Inspect*: needle, thread, cloth or leather). At level 10 that
  ends the invisibility: the zombies looking at you charge after the one-piece hesitation, not at once.

Server options (page *Deadhide*):
- *Camouflage*, *Forgetting speed*, *Witnesses remember (seconds)*, *Mimicry XP multiplier*;
- how much a look counts: *Walking like the living*, *Crouched*, *Standing still*, *Walk of the dead, level 10*;
- *Walk of the dead, level needed* (3; 11: never);
- *Seen at once within (tiles), level 0*, *Seen at once within (tiles), level 10*;
- *Hesitation (seconds), level 0*, *Hesitation (seconds), level 10*;
- *Invisible at level 10* (on by default);
- *Fresh piece bonus*, *Fresh pieces last (days)*, *Fresh pieces make you sick (corpses)*;
- *Rain weakening*;
- *Mimicry XP per hesitation*, *Mimicry XP per hour, at most* and *Ledger reader's XP*;
- *Ledger loot* (0: never found), read when the game or the server starts.

**A world made before 0.4.0**: in single player there is nothing to do, it follows the new balance (except a value you had
changed). In a sandbox preset saved with an older version, set the two values below again. A server keeps its saved values: 0.5 s instead of 2 for *Hesitation (seconds), level 0*, 60 instead of 40 for
*Mimicry XP per hour, at most*. Set them in the server's
options for the times above.

## How it works

Clothes do not count in the game's own sight, so the mod acts right after it: when a zombie spots a camouflaged player,
the mod makes it stop and forget, until it has looked long enough. Nothing in the game's files is replaced. The details,
who does what in multiplayer, and all the tests: [docs/technical.md](docs/technical.md).

## Multiplayer

- Works in single player, on a dedicated server and in a hosted game. The server creates the items, rots the fresh pieces
  and gives the sickness and the XP; each player's game makes its own zombies hesitate.
- The other players see you walk like the dead. With the game's *Username Disguises* server option on, the mask also hides
  your name from them.
- **Tried** in game in the three modes, on one computer (dedicated server with two players), not yet by players on
  separate computers.
- **Good to know**: like the game's own masks, the mask often fell off when a zombie hit the player, which ends the
  invisibility (seen in every mode).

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

The parts of the installed game this mod relies on are named in [docs/technical.md](docs/technical.md#sources); no game
code is copied. Tool: [pz-modkit](https://github.com/fb1cc8d3) (API checks, lint, multiplayer bench).

<!-- SAME-AUTHOR:START -->
<!-- generated by auteur_sync.py from the skill pz-mod-docs: do not edit by hand -->
## By the same author

**[The Knox series](https://steamcommunity.com/sharedfiles/filedetails/?id=3851413692)**: five mods, one story, the night of 4 July 1993 in Knox County · **[Dragon Bloodline](https://steamcommunity.com/sharedfiles/filedetails/?id=3868167774)**: a dragon of your own, to ride over Knox County · every mod on [GitHub](https://github.com/fb1cc8d3)
<!-- SAME-AUTHOR:END -->

## Report a bug

Open an issue on this repository with the game version, single player or server, and the console lines after
`Deadhide`.

## Credits and rights

- fb1cc8d3: code and design.
- Banner, Workshop picture and icon (a 1993 VHS cover): rendered from the game's own models and animations;
  lettering in Eater, Bebas Neue and Oswald (SIL Open Font License 1.1).
- All rights reserved. Project Zomboid and its assets belong to The Indie Stone.
