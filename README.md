# Deadhide

Version 0.0.1 (prototype) - a Project Zomboid **Build 42** mod. *[Version française](README.fr.md)*

Skin the dead, tan their hide and wear it: zombies hesitate before they charge. A new profession and a skill of its
own.

![How long a zombie hesitates, by Mimicry level](docs/images/hesitation.svg)

> **Prototype.** This version holds the camouflage only: the two pieces, the Mimicry skill and the zombies'
> hesitation. The Corpse Tanner profession, skinning, tanning, the skill book and the pieces' own looks come in the
> next version.

## What it does

Wear the **Dead Hide Mask** and the **Dead Hide Poncho**. A zombie that spots you does not charge at once: it stops
and looks at you. If it looks long enough, it charges as usual. If you leave its sight, it forgets you, half a second
of its look for each second.

| Mimicry level | Mask and poncho | One piece | Seen at once closer than |
|---|---|---|---|
| 0 | 0.5 s | 0.25 s | 3 tiles |
| 5 | 3.25 s | 1.6 s | 2.1 tiles (one piece: 2.55) |
| 10 | 6 s | 3 s | 1.2 tiles (one piece: 2.1) |

## How to get the pieces

The pieces have no recipe nor loot yet: skinning and tanning come in the next version.

- **Single player**: start the game in debug mode, spawn `Deadhide.HideMask` and `Deadhide.HidePoncho` from the
  items list and set the Mimicry level in the player's skills panel.
- **On a server**, an admin types the game's own commands: `/additem "name" Deadhide.HideMask`,
  `/additem "name" Deadhide.HidePoncho` and `/addxp "name" Deadhide_Mimicry=11000`.

## In game

- Wear both pieces for the full hesitation; one piece gives half.
- **Crouched**, a zombie's look counts 0.6: 10 s instead of 6 at level 10.
- **No hesitation** when you run, sprint, strike or shoot while it looks, or when you are too close. A zombie that saw
  you give yourself away, or that you hit, is a **witness**: it charges at once and keeps seeing through the hide for
  2 minutes.
- A zombie that is already attacking is never touched.
- Like any mask or hat in the game, the mask can be **knocked off** when a zombie hits your head.

Server options (page *Deadhide*): on/off, the "seen at once" distance and the hesitation at levels 0 and 10, how fast
a zombie forgets, the crouched factor and how long a witness remembers.

## How it works

Build 42 zombies see with `IsoZombie.spottedNew`: light, angle, movement, crouching, traits. No clothing counts and
Lua cannot change that sum, so the camouflage works after the sighting. The details and the line numbers of the
game's code are at the top of `lua/client/Deadhide_Camo.lua`:

- the camouflage adds up each zombie's look at a camouflaged player; until it reaches the hesitation time, the zombie
  drops its target and is made "useless" for one frame. Without that frame, the game's forced re-sighting would put
  the target back for about 15 seconds;
- a hesitating zombie is stopped where it stands, as the game's smoke trap does, and the walk its sighting asked for
  is cancelled;
- when it charges, the zombie is set walking at once. Behind a wall, a door or a window, it is put in the game's path
  state, which thumps the door and climbs the window.

## Multiplayer

- **Who does what**: a zombie's brain runs in the game of the player it chases (the server hands it over). The
  camouflage runs in each player's own game (`lua/client`). It only changes the zombies that game owns, and only for
  that game's own players, whose Mimicry level it knows. Nothing is sent over the network. The server keeps the skill
  (XP given with `addXp` reaches the player).
- A zombie can only spot a player in that player's own game (`IsoPlayer.updateLOS`). If another player's game takes
  the zombie while it hesitates, the zombie loses sight of the camouflaged player. That makes them harder to find,
  never easier.
- **Tested on the pz-modkit bench** (7 December 2026, game 42.22.2):
  - single player: levels 0, 5 and 10, witnesses;
  - dedicated server with two players (levels 2 and 10; a second player next to the zombie, then hidden behind it);
  - hosted game (player in a house, zombie behind a window).

  Every hesitation was within 0.03 s of the table, and no Lua error showed up.

## Tests

- `lua tests/sim_deadhide.lua`: a simulated game in the real frame order (50 checks: levels, pieces, distance,
  crouching, witnesses, forgetting, multiplayer ownership, walls, reused zombies, 20 zombies at once).
- pz-modkit: `lint_mod`, `check_translations`, `check_kahlua` (no error).

## Installation

- **Manual**: copy the folder `mod/Contents/mods/Deadhide` into your `Zomboid/mods/` folder (`~/Zomboid/mods/` on
  Linux and macOS, `C:\Users\<you>\Zomboid\mods\` on Windows).
- Not on the Steam Workshop yet.

## Compatibility

- Game version: Build 42 (42.22 or later).
- Mod ID: `Deadhide`. Required mods: none.
- Mods that change zombie targeting or the "useless" flag may clash.

## Sources

Read in the installed game (42.22.2), names only (no game code is copied in this repository):

- sighting: `IsoZombie.spottedNew`, `IsoPlayer.updateLOS`, `IsoZombie.pathToCharacter`;
- multiplayer: `NetworkZombieManager.canSpotted` and `updateAuth` (who owns a zombie, who may spot whom);
- stopping and walking: `IsoTrap` (smoke trap), `ZombieIdleState`, `WalkTowardState`, `PathFindState`;
- reused zombies: `VirtualZombieManager.reuseZombie`, `IsoZombie.resetForReuse`;
- falling masks: `IsoGameCharacter.helmetFallFromWornItems`.

Tools: [pz-modkit](https://github.com/fb1cc8d3) 0.4.5 (`lua_api`, `lint_mod`, `check_translations`, `check_kahlua`,
the multiplayer bench). The two pieces use the game's own models and icons until the next version.

## Report a bug

Open an issue on this repository with the game version, single player or server, and the console lines that follow
`Deadhide`.

## Credits and rights

- fb1cc8d3: code and design. Made with pz-modkit 0.4.5 (skeleton, API checks, lint, multiplayer bench).
- All rights reserved. Project Zomboid and its assets belong to The Indie Stone.
