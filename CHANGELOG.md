# Changelog

## 0.3.1 (12 December 2026)

**Un message de multijoueur mieux gardé.** Le compte d'hésitations que le jeu du joueur envoie au serveur (XP de
Mimétisme) était borné à 10 par message, mais rien ne limitait le rythme des messages : un client modifié pouvait en
envoyer en boucle et atteindre le plafond horaire sans qu'aucun zombie n'ait hésité. Trouvé en relisant le code pendant
l'audit des mods ; le jeu honnête envoie un message toutes les 3 s (`SLIP_FLUSH_MS`), donc une limite à 2 s ne change
rien pour un joueur normal. Rien ne change dans le monde, ni en solo, ni pour une partie en cours.

*Les entrées précédentes de ce journal restent en anglais ; celle-ci est en français, comme le veut la règle du
dossier.*

- **Serveur** : `Deadhide_Server.lua` refuse un message `slip` arrivé moins de 2 s après le précédent du même joueur
  (`lastSlip`, indexé par joueur, donc libéré à sa déconnexion). Le plafond horaire de 60 XP et la borne de 10 par
  message ne changent pas.

**Essais** :

- Hors jeu ✅ : `tests/` du dépôt, inchangés ; `lint_mod` et `check_kahlua` sans erreur.
- En jeu ⏳ : à refaire au banc (serveur dédié, deux joueurs) pour voir l'XP de Mimétisme monter au rythme habituel.

## 0.3.0 (10 December 2026)

A stronger camouflage: at the top of the skill, zombies no longer see you at all unless you run.

- **Invisible at Mimicry 10**: with the mask and the poncho, each in fair condition (30 % or more) and not soaked,
  zombies no longer see the player at all, even next to them. Running or sprinting gives the player away: every zombie
  that sees it charges and remembers for 2 minutes. The zombie the player hits turns on them, that one only; a strike
  that hits nothing gives nothing away. Losing a piece (a mask knocked off by a zombie, a poncho taken off) ends it:
  the zombies watching then charge after the usual hesitation, not at once. New server option *Invisible at level 10*
  (on by default), in the 9 languages.
- **Levels 1 to 9 stronger**: the hesitation at level 10 is now 12 s instead of 6 (option *Hesitation (seconds),
  level 10*), so 6.25 s at level 5 and 10.85 s at level 9 with both pieces, and 6 s at level 10 with one piece. A world
  made with 0.2 keeps its saved 6 s: on a server, set the option to 12 for the new strength.
- **Fixed**: a zombie the player hit could forget it, and hesitate again, when the hit knocked its hat off. The game
  then sets the "no hat" bit of the zombie's persistent outfit id (32768), and the mod took it for another zombie. The
  mod now leaves that bit out when it tells a zombie object the game reuses. Found on the bench in a hosted game; kept
  in pz-modkit 0.5.84 (`lint_mod` `zombie-outfit-id-hat`).
- The hesitation chart of the README is drawn by `dev/publish/hesitation_chart.py` from the defaults.
- **Tried on the pz-modkit 0.5.84 bench** (game 42.22.2), in a dedicated server with two players, a hosted game and
  single player, with no error from the mod: invisibility with zombies 2 to 9 tiles away, running seen, a strike in the
  air, a knife hit with and without a fallen hat, the mask taken off among the zombies, level 9 measured at 10.9 s,
  a new world's 12 s and an old world's 6 s.

## 0.2.2 (10 December 2026)

Tried again in full before the Steam Workshop: no bug found in the mod's behaviour; one message reads better.

- **Message of a fresh piece that rots away**, in French, Spanish (also Mexico, Chile and Argentina) and Brazilian
  Portuguese: the item's name came first with no article ("Masque en peau de mort fraîche est tombé en lambeaux.");
  it now comes after the message ("Pièce tombée en lambeaux : Masque en peau de mort fraîche."). English, Russian and
  Chinese are unchanged.
- **Tried on the pz-modkit 0.5.82 bench** (game 42.22.2), in the three modes, with no error from the mod:
  - dedicated server with two players: profession, skinning, fresh piece dated and rotting away (also over 135 hours
    of game sped up), camouflage (a level 10 zombie hesitates 6.0 s, then charges), a strike and a run seen by a
    hesitating zombie make it charge at once, Mimicry XP from hesitations and its hourly cap (60), tanning, a full
    drying (the tanned hide came out after about 124 in-game hours), sewing a mask, the ledger read by a player
    without the profession, and the players' profession, XP, recipes and items kept across a server restart;
  - hosted game: profession, skinning (corpse marked on the server), fresh piece dated, worn down and rotting away
    with its message, the host seeing the mask leave, camouflage, a strike seen, tanning, drying under way (the same
    progress on the server and in the player's game), sewing, the ledger read by the host;
  - single player: skinning, fresh piece dated, worn down and rotting away with its message, camouflage, a strike
    seen, tanning, drying under way, sewing, the ledger.

## 0.2.1 (7 December 2026)

- **Publication pictures**: the "1993 VHS cover" version everywhere, as chosen: the README banner (English and
  French), the Steam Workshop square and the mod's icon in the game's mod list (the masked face, lit from the side,
  in a blood-red frame).

## 0.2.0 (7 December 2026)

Ready for the Steam Workshop: the pieces get their own look, the mod speaks seven more languages, and the whole
tanning line is tried in multiplayer.

- **Own look** (version A of the comparison page: grey dead skin, crude black cross stitches): textures of the fresh
  and tanned mask and poncho, on the game's hockey mask and poncho models; on the ground they keep their texture.
  Icons of the nine items and of the Corpse Tanner profession. Made by scripts (`dev/visuals/`), from the game's
  models and UV layout, without copying the game's textures.
- **Languages**: Spanish (also Mexico, Chile and Argentina), Brazilian Portuguese, Russian and Simplified Chinese,
  with the game's own words for its skills, stations and items.
- The "Fresh pieces last" option now says what the code does: counted from the skinning of the hide. The French
  label of the hourly XP cap names Mimicry.
- **Steam Workshop** page (`mod/workshop.txt`), banner, square picture and icon.
- **Tried on the pz-modkit bench** (game 42.22.2): the end of a drying in single player (the tanned hide came out
  after 129 in-game hours, game sped up), and in multiplayer, on a dedicated server, a Corpse Tanner tanning at the
  barrel and drying on the rack until the tanned hide comes out, then taking it (the same count in the player's game
  and on the server); the textures and icons in game, worn and on the ground.

## 0.1.0 (7 December 2026)

The trade of the Corpse Tanner: skin the dead, wear their hide fresh or tan it, and teach it to others.

- **Skinning**: right-click a zombie corpse with a butchering knife, "Skin the Corpse". You get a **Fresh Dead Hide**
  (two at times, more often with Butchering) and a **Zombie Brain**, and some blood on your clothes. A corpse is
  skinned once.
- **Fresh pieces**: cut a **Fresh Dead Hide Mask** (1 hide) or **Fresh Dead Hide Poncho** (2 hides) with a sharp
  knife or scissors. They camouflage 30 % better than tanned pieces, but they rot in 2.5 days from the hide's own age
  (their condition drops, then they fall apart), and a worn fresh piece makes you sick like 3 corpses around you
  (scaled by the game's "decaying corpse health impact" option; a mask that filters corpses protects).
- **Tanning**: brain tan from the game's recipe, which takes a zombie brain; tan the hide in the game's tannin barrel,
  dry it on the medium drying rack (as long as the game's medium leather), then sew the **Dead Hide Mask** (1 tanned
  hide) or **Dead Hide Poncho** (3 tanned hides) with heavy thread and a needle. Tanned pieces last.
- **Rain**: a wet piece, or rain falling on you outside, takes up to half of a piece's camouflage away.
- **Profession**: **Corpse Tanner** (costs 4 points): Mimicry 2, Butchering 2, Tailoring 1, and the seven recipes
  known from the start. Every other character learns them from **The Corpse Tanner's Ledger**, found in butcher
  shops, hunting, camping and fishing stores, tailoring shops, bookstores and libraries, rarely in homes; a tanner can
  write one in a notebook or a journal.
- **Mimicry XP**: each zombie that hesitates before you gives some (2 by default, 60 an hour at most).
- Seven new sandbox options (fresh pieces, sickness, rain, Mimicry XP, ledger loot).
- The pieces keep the game's models and icons for now: the mod's own look comes in the next version.
- Multiplayer: the server decides what matters (skinning, crafting, rot, sickness, Mimicry XP, capped per hour); two
  fixes found on the test bench: the date of a fresh piece now reaches the player's game (it was sent before the piece
  itself), and the "fell apart" message is named in the player's language (a dedicated server has no translations of
  mods).
- Tests: `tests/sim_deadhide.lua` (67 checks) and `tests/sim_server.lua` (45 checks), offline; the pz-modkit bench in
  single player, on a dedicated server with two players and in a hosted game (see README, Multiplayer).

## 0.0.1 (prototype, 7 December 2026)

The camouflage alone, to check that it can work in solo and in multiplayer before the profession, the skinning and
the tanning are built.

- Two pieces to wear: **Dead Hide Mask** (eyes) and **Dead Hide Poncho** (jacket with hood), with the game's own
  models for now. Each piece gives half the camouflage.
- A new skill, **Mimicry** (Agility, like Sneaking), from level 0 to 10.
- "The look that hesitates": a zombie that spots a camouflaged player first looks at them (0.5 s at level 0, 6 s at
  level 10, half with one piece, longer crouched) and stands still; then it charges as usual. Too close (3 tiles at
  level 0, 1.2 at level 10), running, sprinting, a strike or a shot: no hesitation, and the zombie that saw it
  remembers the player for 2 minutes. Eight sandbox options (page Deadhide).
- Fixes found on the test bench before this version: a zombie that hesitated stood idle up to 10 s after it decided
  to charge (it is now set walking at once, through a wall or a window too); in multiplayer a zombie already walking
  toward the player walked on to him without a target (it is now stopped while it hesitates, and its walk request is
  cancelled); a zombie object the game reuses no longer keeps the previous zombie's look.
- Tests: `tests/sim_deadhide.lua` (50 checks, offline) and the pz-modkit bench: single player, dedicated server with
  two players and hosted game (see README, Multiplayer).
