# Deadhide (Peau-Morte)

Version 0.0.1 (prototype) - un mod Project Zomboid **Build 42**. *[English version](README.md)*

Dépecez les morts, tannez leur peau et portez-la : les zombies hésitent avant de charger. Un nouveau métier et une
compétence à part.

![Combien de temps un zombie hésite, selon le niveau de Mimétisme](docs/images/hesitation.fr.svg)

> **Prototype.** Cette version ne contient que le camouflage : les deux pièces, la compétence Mimétisme et
> l'hésitation des zombies. Le métier de Tanneur de cadavres, le dépeçage, le tannage, le livre de compétence et
> l'aspect propre des pièces arrivent dans la prochaine version.

## Ce que fait le mod

Portez le **Masque en peau de mort** et le **Poncho en peau de mort**. Un zombie qui vous repère ne charge pas tout de
suite : il s'arrête et vous regarde. S'il vous regarde assez longtemps, il charge comme d'habitude. Si vous sortez de
sa vue, il vous oublie, d'une demi-seconde de regard par seconde.

| Niveau de Mimétisme | Masque et poncho | Une seule pièce | Vu tout de suite à moins de |
|---|---|---|---|
| 0 | 0,5 s | 0,25 s | 3 cases |
| 5 | 3,25 s | 1,6 s | 2,1 cases (une pièce : 2,55) |
| 10 | 6 s | 3 s | 1,2 case (une pièce : 2,1) |

## Comment obtenir les pièces

Les pièces n'ont encore ni recette ni butin : le dépeçage et le tannage arrivent dans la prochaine version.

- **En solo** : lancez le jeu en mode debug, faites apparaître `Deadhide.HideMask` et `Deadhide.HidePoncho` depuis la
  liste des objets, puis réglez le niveau de Mimétisme dans le panneau des compétences.
- **Sur un serveur**, un administrateur tape les commandes du jeu : `/additem "nom" Deadhide.HideMask`,
  `/additem "nom" Deadhide.HidePoncho` et `/addxp "nom" Deadhide_Mimicry=11000`.

## Dans le jeu

- Portez les deux pièces pour l'hésitation complète ; une seule pièce en donne la moitié.
- **Accroupi**, le regard d'un zombie compte pour 0,6 : 10 s au lieu de 6 au niveau 10.
- **Pas d'hésitation** si vous courez, sprintez, frappez ou tirez pendant qu'il vous regarde, ni si vous êtes trop
  près. Un zombie qui vous a vu vous trahir, ou que vous avez frappé, devient un **témoin** : il charge aussitôt et
  voit à travers la peau pendant 2 minutes.
- Un zombie déjà en train d'attaquer n'est jamais touché.
- Comme tout masque ou chapeau du jeu, le masque peut **tomber** quand un zombie vous frappe à la tête.

Options du serveur (page *Deadhide*) :
- activer ou non le mod ;
- la distance « vu tout de suite » et l'hésitation aux niveaux 0 et 10 ;
- la vitesse d'oubli ;
- le facteur accroupi ;
- la durée de mémoire d'un témoin.

## Comment ça marche

En Build 42, les zombies voient avec `IsoZombie.spottedNew` : lumière, angle, mouvement, position accroupie, traits.
Aucun vêtement n'y entre et Lua ne peut pas modifier ce calcul : le camouflage agit donc après le repérage. Le détail,
avec les numéros de ligne du code du jeu, est en tête de `lua/client/Deadhide_Camo.lua` :

- Le camouflage additionne le regard de chaque zombie sur un joueur camouflé. Tant que ce regard n'atteint pas le
  temps d'hésitation, le zombie lâche sa cible et devient « inutile » pendant une image. Sans cette image, le jeu lui
  rendrait la cible de force pendant environ 15 secondes.
- Un zombie qui hésite est arrêté sur place, comme le fait le piège à fumée du jeu, et la marche demandée par son
  repérage est annulée.
- Quand il charge, le zombie se met en marche aussitôt. Derrière un mur, une porte ou une fenêtre, il passe dans
  l'état de recherche de chemin du jeu, qui enfonce la porte et enjambe la fenêtre.

## Multijoueur

- **Qui fait quoi** : le cerveau d'un zombie tourne dans le jeu du joueur qu'il poursuit (le serveur le lui confie).
  - Le camouflage tourne dans le jeu de chaque joueur (`lua/client`). Il ne change que les zombies de ce jeu, et
    seulement pour ses propres joueurs, dont il connaît le niveau.
  - Rien ne passe par le réseau.
  - Le serveur garde la compétence : l'expérience donnée avec `addXp` arrive bien chez le joueur.
- Un zombie ne peut repérer un joueur que dans le jeu de ce joueur (`IsoPlayer.updateLOS`). Si le jeu d'un autre
  joueur prend le zombie pendant qu'il hésite, le zombie perd de vue le joueur camouflé. Il devient alors plus
  difficile à trouver, jamais plus facile.
- **Essayé sur le banc de pz-modkit** (7 décembre 2026, jeu 42.22.2) :
  - en solo : niveaux 0, 5 et 10, témoins ;
  - sur serveur dédié à deux joueurs : niveaux 2 et 10, avec le second joueur à côté du zombie, puis caché derrière
    lui ;
  - en partie hébergée : joueur dans une maison, zombie derrière une fenêtre.

  Chaque hésitation est tombée à 0,03 s près du tableau, sans aucune erreur Lua.

## Tests

- `lua tests/sim_deadhide.lua` : une partie simulée dans l'ordre réel des images. Ses 50 vérifications couvrent :
  - les niveaux, les pièces, la distance, la position accroupie ;
  - les témoins et l'oubli ;
  - le zombie possédé en multijoueur, les murs et les zombies réutilisés ;
  - 20 zombies à la fois.
- pz-modkit : `lint_mod`, `check_translations`, `check_kahlua` ne signalent aucune erreur.

## Installation

- **À la main** : copiez le dossier `mod/Contents/mods/Deadhide` dans votre dossier `Zomboid/mods/`
  (`~/Zomboid/mods/` sous Linux et macOS, `C:\Users\<vous>\Zomboid\mods\` sous Windows).
- Pas encore sur le Workshop Steam.

## Compatibilité

- Version du jeu : Build 42 (42.22 ou plus récent).
- Identifiant (Mod ID) : `Deadhide`. Aucun mod requis.
- Les mods qui changent le ciblage des zombies ou leur drapeau « inutile » peuvent entrer en conflit.

## Sources

Lu dans le jeu installé (42.22.2), seulement les noms (aucun code du jeu n'est copié dans ce dépôt) :

- le repérage : `IsoZombie.spottedNew`, `IsoPlayer.updateLOS`, `IsoZombie.pathToCharacter` ;
- le multijoueur : `NetworkZombieManager.canSpotted` et `updateAuth` (qui possède un zombie, qui peut repérer qui) ;
- l'arrêt et la marche : `IsoTrap` (piège à fumée), `ZombieIdleState`, `WalkTowardState`, `PathFindState` ;
- les zombies réutilisés : `VirtualZombieManager.reuseZombie`, `IsoZombie.resetForReuse` ;
- les masques qui tombent : `IsoGameCharacter.helmetFallFromWornItems`.

Outils : [pz-modkit](https://github.com/fb1cc8d3) 0.4.5 (`lua_api`, `lint_mod`, `check_translations`,
`check_kahlua`, le banc multijoueur). Les deux pièces gardent les modèles et les icônes du jeu jusqu'à la prochaine
version.

## Signaler un bug

Ouvrez une « issue » sur ce dépôt avec la version du jeu, solo ou serveur, et les lignes de la console qui suivent
`Deadhide`.

## Crédits et droits

- fb1cc8d3 : code et conception. Fait avec pz-modkit 0.4.5 (squelette, vérification de l'API, lint, banc multijoueur).
- Tous droits réservés. Project Zomboid et ses ressources appartiennent à The Indie Stone.
