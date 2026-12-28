# Deadhide : comment ça marche, et ce qui a été essayé

Pour qui fait des mods, ou par curiosité. Pour jouer, le [README](../README.fr.md) suffit. *[English version](technical.md)*

## Les zombies et leur vue

En Build 42, les zombies voient avec `IsoZombie.spottedNew` : lumière, angle, mouvement, position accroupie, traits.
Aucun vêtement n'y entre et Lua ne peut pas modifier ce calcul : le camouflage agit donc après le repérage. Le détail,
avec les numéros de ligne du code du jeu, est en tête de `lua/client/Deadhide_Camo.lua` :

- Le camouflage additionne le regard de chaque zombie sur un joueur camouflé. Tant que ce regard n'atteint pas le
  temps d'hésitation, le zombie lâche sa cible et oublie qu'il vous a vu : le mod le rend « inutile » le temps d'un
  seul appel à la fonction de vue du jeu, qui efface alors les deux. Sinon, le jeu lui rendrait la cible de force
  pendant environ 15 secondes.
- Un zombie qui hésite est arrêté sur place, comme le fait le piège à fumée du jeu, même s'il se jetait déjà sur le
  joueur ou le frappait (0.4.0), et la marche demandée par son repérage est annulée.
- Quand il charge, le zombie se met en marche aussitôt. Derrière un mur, une porte ou une fenêtre, il passe dans
  l'état de recherche de chemin du jeu, qui enfonce la porte et enjambe la fenêtre.
- La façon de bouger du joueur règle ce que compte chaque seconde de regard, et raccourcit la distance où il est « vu
  tout de suite » (à moins d'un étage d'écart : la distance donnée par le jeu ignore l'étage).
- Invisible au niveau 10, les regards s'effacent au lieu de s'additionner et rien n'est « vu tout de suite » : le
  zombie lâche le joueur chaque fois qu'il le repère, sauf s'il est témoin (le joueur a couru, ou l'a frappé). Un
  regard est gardé pour chaque zombie, avec son numéro en ligne et son numéro de tenue persistant pour reconnaître un
  objet zombie réutilisé ; le bit « sans chapeau » (32768) de ce numéro, que le jeu pose quand le chapeau du zombie
  tombe sous un coup, est laissé hors de la comparaison.

## Le reste

Le reste passe par les mécanismes du jeu :

- la démarche de zombie joue les animations des zombies du jeu, que son squelette humain charge aussi, par six nœuds
  d'animation du mod (`media/AnimSets/player`) ; l'animation déplace le joueur, sa vitesse est donc celle de la marche.
  Une charge, la fatigue ou une jambe blessée la ralentissent, et elle n'est jamais plus rapide que la marche normale de ce joueur ;
- le dépeçage est une action chronométrée comme la boucherie des animaux ;
- le tannage et le séchage sont des recettes de leurs stations (`Tags = TanLeather` et `DryLeatherMedium`) ;
- la maladie est la maladie des cadavres du jeu (`CharacterStat.FOOD_SICKNESS`) ;
- le métier est un `character_profession_definition` avec ses recettes (`GrantedRecipes`), et le registre est un
  livre qui enseigne des recettes (`LearnedRecipes`). Les recettes faites à la main sont dans `module Base`, où le jeu cherche
  les recettes d'un livre ; les deux recettes de station gardent leur module et leur texte, sinon une peau en train de tanner
  ou de sécher serait annulée ;
- les pièces sont les modèles du masque de hockey et du poncho du jeu, avec les textures du mod. Chaque pièce a son
  propre vêtement (`media/clothing/clothingItems`, listé dans `media/fileGuidTable.xml`) : le masque en peau et le
  poncho en bâche du jeu restent intacts. Les scripts qui ont peint les textures et les icônes sont dans
  `dev/visuals/`.

## Multijoueur

- **Qui fait quoi** :
  - Le serveur décide de tout ce qui compte. Il exécute le dépeçage, qui marque le cadavre pour tous et crée les
    objets, et les recettes. Il fait pourrir les pièces fraîches toutes les 10 minutes de jeu et donne la maladie
    pour chaque minute de jeu, même quand le serveur accélère le temps (0.3.2). Il donne l'expérience de Mimétisme,
    plafonnée par heure.
  - Une action mise en file pendant le dépeçage (une arme reprise dans l'inventaire) se fait ensuite (0.3.2).
  - Un cadavre déjà dépecé, puis traîné ou sorti d'un coffre, perd sa marque chez les joueurs : le serveur la renvoie
    dès que quelqu'un essaie de le dépecer (0.3.3).
  - Le camouflage tourne dans le jeu de chaque joueur (`lua/client`). Il ne change que les zombies que ce jeu
    conduit, et seulement pour ses propres joueurs. Le jeu signale au serveur les hésitations toutes les 3 secondes
    pour l'expérience, et le serveur vérifie ce qu'il reçoit. Après un gel de quelques secondes, il compte tous les
    messages de ce temps (0.4.0).
  - Les messages du serveur nomment l'objet dans la langue du joueur : un serveur dédié n'a pas les traductions des
    mods.
  - Le jeu n'envoie pas les variables d'animation aux autres joueurs : chaque jeu dit au serveur quand son joueur
    commence ou cesse de marcher comme un zombie, et les autres l'affichent (0.4.0).
- Un zombie ne peut repérer un joueur que dans le jeu de ce joueur (`IsoPlayer.updateLOS`). Si le jeu d'un autre
  joueur prend le zombie pendant qu'il hésite, le zombie perd de vue le joueur camouflé. Il devient alors plus
  difficile à trouver, jamais plus facile.

## Essais dans le jeu

Sur le banc de pz-modkit, en décembre 2026.

- **Essayé sur le banc de pz-modkit** (7 décembre 2026, jeu 42.22.2), sans aucune erreur Lua :
  - en solo : dépeçage, les cinq recettes faites à la main, tannage au baril, séchage lancé au séchoir, lecture et
    écriture du registre, pourriture, maladie, pluie, butin du registre ;
  - sur serveur dédié à deux joueurs : métier choisi à la création, dépeçage par le second joueur (cadavre marqué
    chez tous), masque frais daté chez le joueur, camouflage et expérience, maladie, pourriture et retrait du masque
    vu par l'autre joueur ;
  - en partie hébergée : métier de l'hôte, pourriture avec le message traduit, camouflage et expérience de l'hôte.
- **Le tannage complet** (banc de pz-modkit 0.4.7, jeu accéléré 40 fois) : la fin d'un séchage en solo (la peau tannée
  est sortie après 129 heures de jeu), et sur serveur dédié un Tanneur de cadavres qui tanne une peau au baril (peau
  et tanin consommés, peau humide et bol rendus, le même inventaire dans son jeu et sur le serveur) puis la sèche au
  séchoir jusqu'à la peau tannée, puis la retire (une peau tannée dans son jeu et sur le serveur).
- **Réessayé avant la publication** (10 décembre 2026, banc de pz-modkit 0.5.82, jeu 42.22.2), dans les trois modes
  (serveur dédié à deux joueurs, partie hébergée, solo), sans aucune erreur venant du mod : métier, dépeçage, pièce
  fraîche datée, usée puis tombée en lambeaux avec son message, camouflage (au niveau 10, un zombie hésite 6,0 s puis
  charge), un coup ou une course vus par un zombie qui hésite le font charger aussitôt, expérience de Mimétisme et son
  plafond horaire, tout le tannage (tannage, séchage complet sur serveur dédié, couture), le registre, et la
  progression du joueur gardée après un redémarrage du serveur.
- **L'invisibilité au niveau 10** (0.3.0, 10 décembre 2026, banc de pz-modkit 0.5.84, jeu 42.22.2), dans les trois
  modes, sans aucune erreur venant du mod :
  - des zombies à 2 à 9 cases, tournés vers le joueur, n'ont jamais chargé en 20 à 25 s, même celui tout près ;
  - la course a fait charger chaque zombie qui la voyait ; un coup dans le vide n'a rien trahi ;
  - un coup de couteau a fait charger le zombie touché et pas les autres, aussi une fois son chapeau tombé (partie
    hébergée : la chute du jeu lui-même ; solo et partie hébergée : le bit « sans chapeau » posé juste après le coup) ;
  - le masque retiré au milieu des zombies : ils ont chargé après l'hésitation d'une seule pièce (6 s en solo), pas
    aussitôt ;
  - niveau 9 mesuré à 10,9 s ; un monde neuf a 12 s au niveau 10, sur un serveur, un monde créé avant garde
    ses 6 s enregistrées.
- En jeu, 0.3.2 (18 décembre 2026, jeu 42.23.0, serveur dédié, partie hébergée et solo, filmé) : une arme mise en
  file pendant le dépeçage est reprise ensuite ; deux joueurs sur le même cadavre : une seule peau ; la maladie d'un
  masque frais à vitesse ×40 : 0,056 à 0,060 par minute (0,0567 attendu).
- En jeu, 0.3.3 (26 décembre 2026, jeu 42.23.0, les trois modes, filmé) : une pause de 28 s en solo ne retire rien à la
  mémoire des témoins ; un cadavre dépecé qu'on a traîné ne se dépèce pas une deuxième fois.
- En jeu, 0.4.0 (27 décembre 2026, jeu 42.23.0, les trois modes, filmé), 12 zombies autour du joueur :
  - niveau 10, en démarche de zombie : aller et retour à travers le groupe, jusqu'à 0,4 case d'eux, aucune charge en 16
    à 25 s ; accroupi ou immobile, aucune non plus ; en marche normale, ils ont chargé après 8,5 à 8,8 s (8 attendues) ;
    en courant, aussitôt ; un coup de batte n'a retourné que le zombie frappé ;
  - en démarche de zombie : 5,4 et 5,8 s au niveau 3 (6,3 attendues), 12 s au niveau 5 (11,7), 18,6 s au niveau 7
    (22,5 : les arrêts à chaque demi-tour comptent plus) ;
  - l'autre joueur voit la démarche commencer et cesser (touche, menu), et un nouveau personnage après une mort marche
    normalement ; une jambe cassée la ralentit (0,83 case par seconde au lieu de 1,5) ;
  - un zombie qui se jetait déjà s'arrête une fois qu'il a oublié le joueur.
- En jeu, 0.4.0 (28 décembre 2026, serveur dédié sauf mention, filmé) : une horde appelée par un bruit dépasse un joueur
  immobile ; un zombie touché pendant qu'il hésite part après 3,6 s ; dernière pièce retirée, 0,7 s ; course enclenchée sur
  place, aucune charge ; la pluie ne compte pas en voiture ; menu des recettes du registre. En solo : le temps ×5 raccourcit
  l'hésitation comme il faut (12 s deviennent 3,2 s) ; à cheval (Horse Mod), marche normale, et course au galop. Un monde
  commencé en 0.3.2 garde les pièces portées et les peaux.
- Hors du jeu seulement, avec ses propres classes (42.23.0), au niveau 10 avec les deux pièces : un faux mort se réveille à
  moins de 1,3 case environ, un zombie assis contre un mur se lève, et un zombie qui mange un cadavre s'arrête et se
  relève ; aucun n'a frappé. Le jeu rend la cible et la lit
  dans la même image, avant que le mod puisse l'enlever. ⏳ À voir en jeu.

## Essais hors du jeu

- `lua tests/sim_deadhide.lua` : une partie simulée dans l'ordre réel des images. Ses 287 vérifications couvrent :
  - les niveaux, les pièces, la distance ; marcher, s'accroupir, rester immobile, marcher comme un zombie (0.4.0) ;
  - la démarche de zombie : touche, menu, blessures, les autres joueurs, un nouveau personnage après une mort (0.4.0) ;
  - les témoins et l'oubli, une partie en pause (0.3.3) ;
  - le zombie possédé en multijoueur, les murs et les zombies réutilisés ;
  - les pièces fraîches, la pluie (aucune en voiture), l'expérience par hésitation ;
  - les options aux extrêmes : un regard qui s'efface à peine, une hésitation de 0 (0.4.0) ;
  - 20 zombies à la fois ;
  - l'invisibilité au niveau 10 : la course, les coups dans le vide et sur un zombie, l'état des pièces et la pluie,
    une pièce retirée, le chapeau d'un zombie qui tombe.
- `lua tests/sim_server.lua` (131 vérifications) : la pourriture (aussi d'une pièce taillée dans une vieille peau, 0.4.2), la maladie (aussi avec des minutes sautées, et pour des jours de 15 minutes à 24 heures),
  l'expérience et son plafond, les cadavres qui se dépècent et les contrôles de l'action, en solo, sur serveur et
  dans le jeu d'un joueur ; le menu des recettes du registre (0.4.0) ; l'horloge du serveur reculée d'une heure (0.4.1).
- `lua tests/sim_settings.lua` (0.4.1) : la touche retrouvée dans un `ModOptions.ini` que le jeu a collé sur une seule ligne, ce
  qu'il fait quand on accepte les Options alors que le mod n'est pas actif.
- pz-modkit 0.5.142 : `lint_mod`, `check_translations`, `translation_coverage` et `check_kahlua` ne signalent aucune
  erreur.

## Sources

Lu dans le jeu installé (42.22.2), seulement les noms (aucun code du jeu n'est copié dans ce dépôt) :

- le repérage : `IsoZombie.spottedNew`, `IsoPlayer.updateLOS`, `IsoZombie.pathToCharacter` ;
- le multijoueur : `NetworkZombieManager.canSpotted` et `updateAuth` (qui possède un zombie, qui peut repérer qui) ;
- l'arrêt et la marche : `IsoTrap` (piège à fumée), `ZombieIdleState`, `WalkTowardState`, `PathFindState` ;
- les zombies réutilisés : `VirtualZombieManager.reuseZombie`, `IsoZombie.resetForReuse` ;
- les chapeaux de zombie qui tombent : `IsoGameCharacter.helmetFallFromWornItems` (le masque de peau n'a pas de
  `ChanceToFall` : un trou le casse, `addHole`, essayé avec les classes du jeu, 42.23.0) ;
- la maladie des cadavres : `BodyDamage.UpdateIllness` ; le tannage et le séchage : les stations
  `TanninBarrel` et `DryingRackMedium` (`entity_leather_prep.txt`) ; l'artisanat : `ISHandcraftAction.lua`.

Outils : [pz-modkit](https://github.com/fb1cc8d3) 0.4.7 (`lua_api`, `find_recipe`, `where_to_find`, `lint_mod`,
`check_translations`, `check_kahlua`, le banc multijoueur, sa page web).
