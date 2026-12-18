# Deadhide (Peau-Morte)

<img src="docs/images/banniere.fr.png" width="100%" alt="Deadhide, comme une jaquette de cassette VHS d'horreur de 1993 : un Tanneur de cadavres en masque de peau morte à la lueur d'une torche, la horde derrière. Ils s'arrêtent. Ils fixent. Puis ils chargent.">

Version 0.3.2 - un mod Project Zomboid **Build 42** · Workshop Steam : [3854025981](https://steamcommunity.com/sharedfiles/filedetails/?id=3854025981) · *[English version](README.md)*

Dépecez les morts, tannez leur peau et portez-la : les zombies hésitent avant de charger, et au sommet de la
compétence ils ne vous voient plus du tout, sauf si vous courez. Un nouveau métier et une compétence à part.

![Dans le jeu : un zombie s'arrête à quelques pas d'un Tanneur de cadavres en masque et poncho de peau morte](docs/images/in-game-hesitation.png)

| Pièces tannées | Pièces fraîches | Les objets |
|---|---|---|
| ![Un personnage en masque et poncho tannés, dans le jeu](docs/images/in-game-tanned.png) | ![Un personnage en masque et poncho frais, dans le jeu](docs/images/in-game-fresh.png) | ![Les icônes des objets du mod et du Tanneur de cadavres](docs/images/icons.png) |

## Ce que fait le mod

Portez un masque et un poncho taillés dans la peau des morts. Un zombie qui vous repère ne charge pas tout de suite :
il s'arrête et vous regarde. S'il vous regarde assez longtemps, il charge comme d'habitude. Si vous sortez de sa vue,
il vous oublie, d'une demi-seconde de regard par seconde.

![Combien de temps un zombie hésite, selon le niveau de Mimétisme](docs/images/hesitation.fr.svg)

| Niveau de Mimétisme | Masque et poncho | Une seule pièce | Vu tout de suite à moins de |
|---|---|---|---|
| 0 | 0,5 s | 0,25 s | 3 cases |
| 5 | 6,25 s | 3,1 s | 2,1 cases (une pièce : 2,55) |
| 9 | 10,85 s | 5,4 s | 1,38 case (une pièce : 2,19) |
| 10 | **invisible** | 6 s | jamais (une pièce : 2,1) |

**Niveau 10** : avec le masque et le poncho, les zombies ne vous voient plus du tout, même tout près. Courir ou
sprinter vous trahit, et le zombie que vous frappez se retourne contre vous, lui seul ; un coup qui ne touche rien ne
vous trahit pas. Chaque pièce doit être en état correct (30 % ou plus) et pas trempée ; sinon le niveau 10 donne une
hésitation de 12 s, comme une seule pièce donne 6 s. Le serveur peut couper l'invisibilité (*Invisible au niveau 10*).

Deux façons de s'habiller :

- **En peau fraîche**, vite fait : 30 % de camouflage en plus. Mais la pièce pourrit en 2 jours et demi et vous rend
  malade tant que vous la portez.
- **En peau tannée**, plus long à faire : la pièce dure.

## Comment obtenir les pièces

1. **Dépecer** : clic droit sur un cadavre de zombie avec un couteau de boucherie (couteau de cuisine, de chasse…),
   « Dépecer le cadavre ». Vous gagnez une **Peau de mort fraîche** (parfois deux, plus souvent avec la Boucherie) et
   un **Cerveau de zombie**, et un peu de sang sur vos vêtements. Un cadavre ne se dépèce qu'une fois.
2. **Pièces fraîches** (menu d'artisanat, près d'un plan de travail) : avec un couteau tranchant ou des ciseaux,
   *Tailler un masque en peau de mort fraîche* (1 peau) ou *Tailler un poncho en peau de mort fraîche* (2 peaux). La
   pièce a l'âge de la peau : une peau vieille d'un jour donne une pièce qui pourrit un jour plus tôt.
3. **Pièces tannées** :
   - le tanin de cervelle se fait avec la recette du jeu, qui accepte le cerveau de zombie ;
   - *Tanner une peau de mort* au **tonneau de tanin** du jeu donne une **Peau de mort tannée humide** (et le bol
     revient) ;
   - *Sécher une peau de mort* sur le **séchoir moyen** du jeu en fait une **Peau de mort tannée**, aussi longtemps
     que le cuir moyen du jeu ;
   - avec du fil épais, une aiguille et des ciseaux ou un couteau, *Coudre un masque en peau de mort* (1 peau tannée)
     ou *Coudre un poncho en peau de mort* (3 peaux tannées).

Ces sept recettes s'apprennent. Le métier de **Tanneur de cadavres** les connaît dès le départ. Les autres
personnages les apprennent dans **Le registre du tanneur de cadavres** :

| Où | Chance par meuble |
|---|---|
| Boucheries (étagères) | ≈ 7,8 % |
| Magasins de chasse, de camping et de pêche (comptoirs, étagères) | ≈ 7,8 % |
| Merceries et ateliers de couture | ≈ 3,9 % |
| Librairies (rayon plein air) | ≈ 3,9 % |
| Bibliothèques | ≈ 2 % |
| Maisons : greniers, placards, garages, salons | ≈ 0,8 % |

Un tanneur peut aussi en écrire un, *Écrire le registre du tanneur de cadavres*, avec un crayon ou un stylo, dans un
carnet ou un journal.

## Dans le jeu

- **Tanneur de cadavres** : coûte 4 points (comme mécanicien). Mimétisme 2, Boucherie 2, Couture 1 et les sept
  recettes.
- Portez les deux pièces pour l'hésitation complète ; une seule pièce en donne la moitié. Les pièces fraîches
  comptent 30 % de plus.
- **Pièces fraîches** : leur état baisse avec le temps, puis elles tombent en lambeaux (« Pièce tombée en lambeaux : … »).
  Portées, chacune rend malade comme 3 cadavres autour de vous, selon l'option du jeu « Impact des cadavres en
  décomposition sur la santé » (rien si elle est sur « Aucun »). Un masque qui filtre l'odeur des cadavres en
  protège.
- **Pluie** : une pièce mouillée, ou la pluie qui vous tombe dessus dehors, perd jusqu'à la moitié de son camouflage.
- **Accroupi**, le regard d'un zombie compte pour 0,6 : 18 s au lieu de 10,85 au niveau 9.
- **Pas d'hésitation** si vous courez, sprintez, frappez ou tirez pendant qu'il vous regarde, ni si vous êtes trop
  près. Un zombie qui vous a vu vous trahir, ou que vous avez frappé, devient un **témoin** : il charge aussitôt et
  voit à travers la peau pendant 2 minutes. Invisible au niveau 10, seule la course vous trahit, et seul le zombie
  que vous frappez se retourne contre vous.
- Chaque zombie qui hésite devant vous donne de l'expérience de **Mimétisme** (2 par défaut, 60 par heure au plus,
  avant le multiplicateur de compétence du jeu : un personnage sans point de départ en Mimétisme en reçoit le quart, le
  Tanneur de cadavres davantage).
- Un zombie déjà en train d'attaquer n'est jamais touché. Comme tout masque du jeu, le masque peut **tomber** quand un
  zombie vous frappe à la tête. Au niveau 10, l'invisibilité s'arrête alors : les zombies qui vous regardent chargent
  après l'hésitation d'une seule pièce (6 s), pas aussitôt.

Options du serveur (page *Deadhide*) :
- *Camouflage*, *Vitesse d'oubli*, *Accroupi*, *Mémoire des témoins (secondes)*, *Multiplicateur d'XP de Mimétisme* ;
- *Vu d'office à moins de (cases), niveau 0*, *Vu d'office à moins de (cases), niveau 10* ;
- *Hésitation (secondes), niveau 0*, *Hésitation (secondes), niveau 10* (12 s depuis la 0.3.0 : un monde créé avant
  garde ses 6 s enregistrées ; mettez 12 dans les options du serveur pour la nouvelle force) ;
- *Invisible au niveau 10* (activé par défaut) ;
- *Bonus des pièces fraîches*, *Durée des pièces fraîches (jours)*, *Les pièces fraîches rendent malade (cadavres)* ;
- *Effet de la pluie* ;
- *XP de Mimétisme par hésitation* et *XP de Mimétisme par heure, au plus* ;
- *Registre dans le butin* (0 : jamais trouvé).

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
- Invisible au niveau 10, l'hésitation ne finit jamais et rien n'est « vu tout de suite » : le zombie lâche le joueur
  chaque fois qu'il le repère, sauf s'il est témoin (le joueur a couru, ou l'a frappé). Un regard est gardé pour chaque
  zombie, avec son numéro en ligne et son numéro de tenue persistant pour reconnaître un objet zombie réutilisé ; le
  bit « sans chapeau » (32768) de ce numéro, que le jeu pose quand le chapeau du zombie tombe sous un coup, est laissé
  hors de la comparaison.

Le reste passe par les mécanismes du jeu :

- le dépeçage est une action chronométrée comme la boucherie des animaux ;
- le tannage et le séchage sont des recettes de leurs stations (`Tags = TanLeather` et `DryLeatherMedium`) ;
- la maladie est la maladie des cadavres du jeu (`CharacterStat.FOOD_SICKNESS`) ;
- le métier est un `character_profession_definition` avec ses recettes (`GrantedRecipes`), et le registre est un
  livre qui enseigne des recettes (`LearnedRecipes`) ;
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
  - Le camouflage tourne dans le jeu de chaque joueur (`lua/client`). Il ne change que les zombies que ce jeu
    conduit, et seulement pour ses propres joueurs. Le jeu signale au serveur les hésitations toutes les 3 secondes
    pour l'expérience, et le serveur vérifie ce qu'il reçoit.
  - Les messages du serveur nomment l'objet dans la langue du joueur : un serveur dédié n'a pas les traductions des
    mods.
- Un zombie ne peut repérer un joueur que dans le jeu de ce joueur (`IsoPlayer.updateLOS`). Si le jeu d'un autre
  joueur prend le zombie pendant qu'il hésite, le zombie perd de vue le joueur camouflé. Il devient alors plus
  difficile à trouver, jamais plus facile.
- **Essayé** en solo, sur serveur dédié à deux joueurs et en partie hébergée (détail ci-dessous).
- **Bon à savoir** : comme les masques du jeu, le masque tombait souvent quand un zombie frappait le joueur, ce qui
  met fin à l'invisibilité (vu dans chaque mode).

<details>
<summary>Les essais sur le banc de pz-modkit (7 et 10 décembre 2026)</summary>

- **Essayé sur le banc de pz-modkit** (7 décembre 2026, jeu 42.22.2), sans aucune erreur Lua :
  - en solo : dépeçage, les cinq recettes faites à la main, tannage au tonneau, séchage lancé au séchoir, lecture et
    écriture du registre, pourriture, maladie, pluie, butin du registre ;
  - sur serveur dédié à deux joueurs : métier choisi à la création, dépeçage par le second joueur (cadavre marqué
    chez tous), masque frais daté chez le joueur, camouflage et expérience, maladie, pourriture et retrait du masque
    vu par l'autre joueur ;
  - en partie hébergée : métier de l'hôte, pourriture avec le message traduit, camouflage et expérience de l'hôte.
- **Le tannage complet** (banc de pz-modkit 0.4.7, jeu accéléré 40 fois) : la fin d'un séchage en solo (la peau tannée
  est sortie après 129 heures de jeu), et sur serveur dédié un Tanneur de cadavres qui tanne une peau au tonneau (peau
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
  - niveau 9 mesuré à 10,9 s ; un monde neuf a 12 s au niveau 10, un monde créé avant garde ses 6 s enregistrées.

</details>

## Tests

- `lua tests/sim_deadhide.lua` : une partie simulée dans l'ordre réel des images. Ses 98 vérifications couvrent :
  - les niveaux, les pièces, la distance, la position accroupie ;
  - les témoins et l'oubli ;
  - le zombie possédé en multijoueur, les murs et les zombies réutilisés ;
  - les pièces fraîches, la pluie, l'expérience par hésitation ;
  - 20 zombies à la fois ;
  - l'invisibilité au niveau 10 : la course, les coups dans le vide et sur un zombie, l'état des pièces et la pluie,
    une pièce retirée, le chapeau d'un zombie qui tombe.
- `lua tests/sim_server.lua` (68 vérifications) : la pourriture, la maladie (aussi avec des minutes sautées),
  l'expérience et son plafond, les cadavres qui se dépècent et les contrôles de l'action, en solo, sur serveur et
  dans le jeu d'un joueur.
- pz-modkit 0.5.105 : `lint_mod`, `check_translations`, `translation_coverage` et `check_kahlua` ne signalent aucune
  erreur.
- En jeu, 0.3.2 (18 décembre 2026, jeu 42.23.0, serveur dédié, partie hébergée et solo, filmé) : une arme mise en
  file pendant le dépeçage est reprise ensuite ; deux joueurs sur le même cadavre : une seule peau ; la maladie d'un
  masque frais à vitesse ×40 : 0,056 à 0,060 par minute (0,0567 attendu).

## Installation

- **Workshop Steam** : abonnez-vous à [Deadhide](https://steamcommunity.com/sharedfiles/filedetails/?id=3854025981), puis activez
  **Deadhide** dans le menu Mods du jeu. Sur un serveur, ajoutez `3854025981` à `WorkshopItems=` et `Deadhide` à
  `Mods=`.
- **À la main** : copiez le dossier `mod/Contents/mods/Deadhide` dans votre dossier `Zomboid/mods/`
  (`~/Zomboid/mods/` sous Linux et macOS, `C:\Users\<vous>\Zomboid\mods\` sous Windows).

## Compatibilité

- Version du jeu : Build 42 (42.22 ou plus récent).
- Identifiant (Mod ID) : `Deadhide`. Aucun mod requis.
- Langues : anglais, français, espagnol (aussi Mexique, Chili et Argentine), portugais du Brésil, russe, chinois
  simplifié.
- Les mods qui changent le ciblage des zombies ou leur drapeau « inutile » peuvent entrer en conflit.
- Bandits (mod de PNJ) : pas encore essayé.

## Sources

Lu dans le jeu installé (42.22.2), seulement les noms (aucun code du jeu n'est copié dans ce dépôt) :

- le repérage : `IsoZombie.spottedNew`, `IsoPlayer.updateLOS`, `IsoZombie.pathToCharacter` ;
- le multijoueur : `NetworkZombieManager.canSpotted` et `updateAuth` (qui possède un zombie, qui peut repérer qui) ;
- l'arrêt et la marche : `IsoTrap` (piège à fumée), `ZombieIdleState`, `WalkTowardState`, `PathFindState` ;
- les zombies réutilisés : `VirtualZombieManager.reuseZombie`, `IsoZombie.resetForReuse` ;
- les masques qui tombent : `IsoGameCharacter.helmetFallFromWornItems` ;
- la maladie des cadavres : `BodyDamage.UpdateIllness` ; le tannage et le séchage : les stations
  `TanninBarrel` et `DryingRackMedium` (`entity_leather_prep.txt`) ; l'artisanat : `ISHandcraftAction.lua`.

Outils : [pz-modkit](https://github.com/fb1cc8d3) 0.4.7 (`lua_api`, `find_recipe`, `where_to_find`, `lint_mod`,
`check_translations`, `check_kahlua`, le banc multijoueur, sa page web).

## Signaler un bug

Ouvrez une « issue » sur ce dépôt avec la version du jeu, solo ou serveur, et les lignes de la console qui suivent
`Deadhide`.

## Crédits et droits

- fb1cc8d3 : code et conception. Fait avec pz-modkit 0.4.7 (vérification de l'API, lint, banc multijoueur).
- Bannière, image du Workshop et icône (une jaquette VHS de 1993) : rendues avec les modèles et animations du jeu ;
  lettres en Eater, Bebas Neue et Oswald (SIL Open Font License 1.1).
- Tous droits réservés. Project Zomboid et ses ressources appartiennent à The Indie Stone.
