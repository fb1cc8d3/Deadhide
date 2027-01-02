# Deadhide (Peau-Morte)

<img src="docs/images/banniere.fr.png" width="100%" alt="Deadhide, comme une jaquette de cassette VHS d'horreur de 1993 : un Tanneur de cadavres en masque de peau morte à la lueur d'une torche, la horde derrière. Ils s'arrêtent. Ils fixent. Puis ils chargent.">

Version 0.4.4 - un mod Project Zomboid **Build 42** · Workshop Steam : [3854025981](https://steamcommunity.com/sharedfiles/filedetails/?id=3854025981) · *[English version](README.md)*

Dépecez les morts, tannez leur peau et portez-la : les zombies hésitent avant de charger. Apprenez à marcher comme eux,
et au sommet de la compétence vous traversez une horde sans être vu. Un nouveau métier et une compétence à part.

![Dans le jeu : un zombie s'arrête à quelques pas d'un Tanneur de cadavres en masque et poncho de peau morte](docs/images/in-game-hesitation.png)

| Pièces tannées | Pièces fraîches | Les objets |
|---|---|---|
| ![Un personnage en masque et poncho tannés, dans le jeu](docs/images/in-game-tanned.png) | ![Un personnage en masque et poncho frais, dans le jeu](docs/images/in-game-fresh.png) | ![Les icônes des objets du mod et du Tanneur de cadavres](docs/images/icons.png) |

## Ce que fait le mod

Portez un masque et un poncho taillés dans la peau des morts. Un zombie qui vous repère ne charge pas tout de suite :
il s'arrête et vous regarde. S'il vous regarde assez longtemps, il charge comme d'habitude. Si vous sortez de sa vue,
il vous oublie, d'une demi-seconde de regard par seconde.

**Faites le mort.** Votre façon de bouger décide de la durée du regard, avec le masque et le poncho :

![Combien de temps un zombie regarde avant de charger, selon le niveau de Mimétisme et l'allure](docs/images/hesitation.fr.svg)

| Niveau de Mimétisme | Marche normale | Accroupi | Immobile | Démarche de zombie |
|---|---|---|---|---|
| 0 | 1,3 s | 3,3 s | 4 s | pas encore apprise |
| 3 | 3,3 s | 8,3 s | 10 s | 6,3 s |
| 5 | 4,7 s | 11,7 s | 14 s | 11,7 s |
| 7 | 6 s | 15 s | 18 s | 22,5 s |
| 9 | 7,3 s | 18,3 s | 22 s | 55 s |
| 10 | 8 s | **invisible** | **invisible** | **invisible** |

Une seule pièce donne la moitié de ces durées. Un zombie à moins de 3 cases au niveau 0, de 1,4 au niveau 9, vous voit
tout de suite si vous marchez normalement. Faites le mort et il peut approcher davantage : la moitié de cette distance
si vous êtes immobile, jusqu'à une demi-case avec la démarche de zombie à haut niveau.

**La démarche de zombie** : dès le niveau 3 de Mimétisme, et dès que vous portez une pièce, votre personnage titube et
se tient comme un zombie, avec les vraies animations des zombies du jeu et des pas discrets. Elle est plus lente que la
marche normale (environ les deux tiers au niveau 10), et devient plus rapide et plus trompeuse à chaque niveau. La
touche **9** (options des mods), ou le menu de la pièce portée, rend la marche normale. Courir, s'accroupir et viser ne
changent pas d'allure.

**Niveau 10** : avec le masque et le poncho, les zombies ne vous voient plus du tout, même tout près, **tant que vous
faites le mort** : en marchant comme eux, accroupi ou immobile. Une horde attirée par un bruit vous dépasse. Marchez
normalement et ils vous regardent de nouveau ; courez et vous êtes trahi. Le zombie que vous frappez se retourne
contre vous, lui seul ; un coup qui ne touche rien ne vous trahit pas. Chaque pièce doit être en état correct (30 % ou
plus) et pas trempée ; sinon les zombies vous regardent avant de charger : 8 s en marche normale, 24 s immobile,
jusqu'à deux fois moins si les pièces sont trempées. Le serveur peut couper l'invisibilité (*Invisible au niveau 10*).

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
   pièce a l'âge de la peau : une peau vieille d'un jour donne une pièce qui pourrit un jour plus tôt. Même taillée dans
   une vieille peau, elle dure au moins 6 heures. Au réfrigérateur du jeu, une peau vieillit cinq fois moins vite.
3. **Pièces tannées** :
   - le **Bol de tannin de cerveau** se fait avec la recette du jeu, qui accepte le cerveau de zombie ;
   - *Tanner une peau de mort* au **Baril de tanin** du jeu donne une **Peau de mort tannée humide** (et le bol
     revient) ;
   - *Sécher une peau de mort* sur le **séchoir moyen** du jeu en fait une **Peau de mort tannée**, aussi longtemps
     que le cuir moyen du jeu ;
   - avec du fil épais, une aiguille et des ciseaux ou un couteau, *Coudre un masque en peau de mort* (1 peau tannée)
     ou *Coudre un poncho en peau de mort* (3 peaux tannées).

Ces sept recettes s'apprennent. Le métier de **Tanneur de cadavres** les connaît dès le départ. Les autres
personnages les apprennent dans **Le registre du tanneur de cadavres** :

| Où | Chance par meuble (1) |
|---|---|
| Merceries et ateliers de couture (dessertes) | ≈ 2,4 % |
| Librairies (étagère plein air, une par magasin) | ≈ 2,4 % |
| Boucheries (étagères) | ≈ 1,5 % |
| Bibliothèques (étagère plein air, une par bibliothèque) | ≈ 1,2 % |
| Magasins de chasse, de camping et de pêche (comptoirs, étagères) | ≈ 1 % |
| Maisons : greniers, placards, garages, salons | moins de 0,01 % |

(1) Avec le préréglage *Apocalypse* du jeu (butin des recettes : 0,6). L'option *Registre dans le butin* multiplie ces chances.

Un tanneur peut aussi en écrire un, *Écrire le registre du tanneur de cadavres*, avec un crayon ou un stylo, dans un
objet « Calepin » ou « Notes » où rien n'est écrit.

## Dans le jeu

- **Tanneur de cadavres** : coûte 4 points (comme mécanicien). Mimétisme 2, Boucherie 2, Couture 1 et les sept
  recettes.
- Portez les deux pièces pour l'hésitation complète ; une seule pièce en donne la moitié. Les pièces fraîches
  comptent 30 % de plus.
- **Conduire** moteur allumé, viser en marchant, traîner un corps ou traverser des arbres compte comme une marche
  normale. Monter à cheval (Horse Mod) aussi ; le galop compte comme une course.
- **Pièces fraîches** : leur état baisse avec le temps, puis elles tombent en lambeaux (« Pièce tombée en lambeaux : … »).
  Portées, chacune rend malade comme 3 cadavres autour de vous, selon l'option du jeu « Impact des cadavres en
  décomposition sur la santé » (rien si elle est sur « Aucun »). Un masque qui filtre l'odeur des cadavres en
  protège.
- **Pluie** : une pièce mouillée, ou la pluie qui vous tombe dessus dehors, perd jusqu'à la moitié de son camouflage.
  En voiture ou sous un parapluie ouvert, la pluie ne compte pas.
- **Pas d'hésitation** si vous courez, sprintez, frappez ou tirez pendant qu'il vous regarde, ni si vous êtes trop
  près. Un zombie qui vous a vu vous trahir, ou que vous avez frappé, devient un **témoin** : il charge aussitôt et
  voit à travers la peau pendant 2 minutes. Au niveau 10, avec une tenue qui vous rend invisible, seule la course vous
  trahit, et seul le zombie que vous frappez se retourne contre vous.
- Un zombie qui a commencé à charger ne s'arrête pas parce que vous vous arrêtez : sortez de sa vue.
- Chaque zombie qui hésite devant vous donne de l'expérience de **Mimétisme** : 1 en marche normale, 2 accroupi ou
  immobile, 3 avec la démarche de zombie, 40 par heure au plus, avant le multiplicateur de compétence du jeu (un
  personnage sans point de départ en Mimétisme en reçoit le quart, le Tanneur de cadavres davantage). Avoir lu le
  registre du tanneur de cadavres double l'expérience d'un personnage sans point de départ.
- Le coup d'un zombie qui a chargé n'est jamais annulé. Un coup à la tête peut **déchirer le masque** : il quitte votre
  visage et reste, cassé, dans votre inventaire tant que vous ne l'avez pas réparé (*Inspecter* : aiguille, fil, tissu
  ou cuir). Au niveau 10, l'invisibilité s'arrête alors : les zombies qui vous regardent chargent après l'hésitation
  d'une seule pièce, pas aussitôt.

Options du serveur (page *Deadhide*) :
- *Camouflage*, *Vitesse d'oubli*, *Mémoire des témoins (secondes)*, *Multiplicateur d'XP de Mimétisme* ;
- ce que compte un regard : *Marcher comme un vivant*, *Accroupi*, *Immobile*, *Démarche de zombie, niveau 10* ;
- *Démarche de zombie, niveau requis* (3 ; 11 : jamais) ;
- *Vu d'office à moins de (cases), niveau 0*, *Vu d'office à moins de (cases), niveau 10* ;
- *Hésitation (secondes), niveau 0*, *Hésitation (secondes), niveau 10* ;
- *Invisible au niveau 10* (activé par défaut) ;
- *Bonus des pièces fraîches*, *Durée des pièces fraîches (jours)*, *Les pièces fraîches rendent malade (cadavres)* ;
- *Effet de la pluie* ;
- *XP de Mimétisme par hésitation*, *XP de Mimétisme par heure, au plus* et *XP de qui a lu le registre* ;
- *Registre dans le butin* (0 : jamais trouvé), lu au démarrage du jeu ou du serveur.

**Un monde créé avant la 0.4.0** : en solo, rien à faire, il suit le nouvel équilibre (sauf une valeur que vous aviez
changée). Dans un préréglage de bac à sable enregistré avec une version d'avant, remettez les deux valeurs ci-dessous. Un serveur garde ses valeurs enregistrées : 0,5 s au lieu de 2 pour *Hésitation (secondes), niveau 0*, 60 au
lieu de 40 pour *XP de Mimétisme par heure, au plus*.
Changez-les dans les options du serveur pour obtenir les durées ci-dessus.

## Comment ça marche

Les vêtements ne comptent pas dans la vue des zombies du jeu : le mod agit donc juste après. Quand un zombie repère un
joueur camouflé, le mod l'arrête et le fait oublier, jusqu'à ce qu'il ait regardé assez longtemps. Aucun fichier du jeu
n'est remplacé. Le détail, qui fait quoi en multijoueur, et tous les essais :
[docs/technical.fr.md](docs/technical.fr.md).

## Multijoueur

- Marche en solo, sur serveur dédié et en partie hébergée. Le serveur crée les objets, fait pourrir les pièces
  fraîches et donne la maladie et l'expérience ; le jeu de chaque joueur fait hésiter ses propres zombies.
- Les autres joueurs voient votre démarche de zombie. Si le serveur a activé l'option *Username Disguises* du jeu, le masque
  leur cache aussi votre nom.
- **Essayé** en jeu dans les trois modes, sur un seul ordinateur (serveur dédié à deux joueurs), pas encore par des
  joueurs sur des ordinateurs séparés.
- **Bon à savoir** : comme les masques du jeu, le masque tombait souvent quand un zombie frappait le joueur, ce qui
  met fin à l'invisibilité (vu dans chaque mode).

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

Les parties du jeu installé dont ce mod dépend sont nommées dans [docs/technical.fr.md](docs/technical.fr.md#sources) ;
aucun code du jeu n'est copié. Outil : [pz-modkit](https://github.com/fb1cc8d3) (vérification de l'API, lint, banc
multijoueur).

<!-- SAME-AUTHOR:START -->
<!-- generated by auteur_sync.py from the skill pz-mod-docs: do not edit by hand -->
## Du même auteur

**[La série Knox](https://steamcommunity.com/sharedfiles/filedetails/?id=3851413692)** : cinq mods, une même histoire, la nuit du 4 juillet 1993 dans le comté de Knox · **[Dragon Bloodline](https://steamcommunity.com/sharedfiles/filedetails/?id=3868167774)** : votre propre dragon, à monter au-dessus du comté de Knox · tous les mods sur [GitHub](https://github.com/fb1cc8d3)
<!-- SAME-AUTHOR:END -->

## Signaler un bug

Ouvrez une « issue » sur ce dépôt avec la version du jeu, solo ou serveur, et les lignes de la console qui suivent
`Deadhide`.

## Crédits et droits

- fb1cc8d3 : code et conception.
- Bannière, image du Workshop et icône (une jaquette VHS de 1993) : rendues avec les modèles et animations du jeu ;
  lettres en Eater, Bebas Neue et Oswald (SIL Open Font License 1.1).
- Tous droits réservés. Project Zomboid et ses ressources appartiennent à The Indie Stone.
