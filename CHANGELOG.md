# Changelog

## 0.3.2 (18 décembre 2026)

**Deux défauts du multijoueur et d'un serveur accéléré**, trouvés pendant la campagne d'essais de la série Knox et de
Deadhide (banc de pz-modkit, jeu 42.23.0). Rien ne change dans le monde ni pour une partie en cours.

- **Une action mise en file pendant le dépeçage était perdue en multijoueur.** Le serveur termine le dépeçage, et
  marque le cadavre, un instant avant que l'action ne finisse dans le jeu du joueur. Ce jeu revérifiait la marque à
  chaque image : il arrêtait alors l'action au lieu de la finir, et l'arrêt vide la file du joueur. Une arme reprise
  depuis l'inventaire pendant le dépeçage n'était donc jamais reprise (vu au banc sur un serveur dédié ; le solo
  n'avait pas ce défaut). Une fois l'action commencée, le jeu du joueur ne vérifie plus que le cadavre est encore là
  et le couteau dans l'inventaire ; le serveur revérifie la marque (`complete()`). Deux joueurs sur le même cadavre :
  toujours une seule peau, pour celui qui a commencé le premier.
- **La maladie d'une pièce fraîche portée était plus faible quand le temps va vite.** Un serveur dont le temps va vite
  (tous les joueurs endormis, ou un administrateur qui l'accélère) saute des appels de la minute de jeu : 94,5 % sur un
  serveur dédié à ×40, environ 97 % en solo à ×40. Chaque minute sautée perdait sa dose et une partie de la baisse du
  jeu qu'elle compense. Mesuré à ×40 : 0,0513 par minute au lieu de 0,0567 pour une pièce. Chaque dose compte
  maintenant les minutes écoulées depuis la précédente (10 au plus) et rend la baisse du jeu sur ces minutes.
- **Serveur** : un joueur parti est oublié à la minute suivante. Jusqu'ici, la limite de 2 s des messages d'hésitation
  gardait une entrée, et l'objet joueur avec elle, par connexion, tant que le serveur tournait. Un joueur qui revient
  repart d'une première dose de maladie, sans rien rendre de l'ancienne.

**Technique** :

- `shared/TimedActions/Deadhide_SkinAction.lua` : `start()` pose `self.begun` ; `isValid()` ne regarde plus la marque
  « dépecé » dans le jeu d'un joueur une fois l'action commencée.
- `server/Deadhide_Server.lua` : `Server.sicken(player, n, now)` multiplie la dose par les minutes écoulées
  (`doseAt`, au millième, de 0 à `Server.MAX_MINUTES_PER_CALL` = 10) et plafonne la baisse rendue à
  (minutes + 0,5) × 0,27 ; `Server.everyMinute` oublie les joueurs absents (`doseAt`, `sickness`, `lastSlip`).
- La leçon est gardée dans pz-modkit 0.5.105 : `lint_mod` (`action-client-recheck`) voit maintenant une clé de données
  de mod écrite entre crochets (`md[Mod.KEY] = true`) et un `isValid()` qui ne teste le côté (`isClient`) qu'après la
  lecture.

**Essais** :

- Hors jeu : `tests/sim_server.lua` 68 cas ✅ (17 nouveaux : minutes sautées, long arrêt compté 10, baisse rendue sur
  2 minutes et pas plus, joueur parti puis revenu, limite de 2 s oubliée au départ, `isValid()` côté joueur, serveur
  et solo) ; les 7 cas des minutes et de l'oubli échouent sur l'ancien code, et 11 mutations sur 11 sont attrapées.
  `tests/sim_deadhide.lua` 98 cas ✅.
- En jeu ✅ (18/12/2026, jeu 42.23.0, banc de pz-modkit avec les 5 mods de la série Knox, filmé) :
  - **Serveur dédié** : avant la correction, la file [dépecer, reprendre l'arme] finissait avec le couteau en main
    (l'action arrêtée par `isValid`, la file vidée) ; après, l'arme est reprise. bob et alice sur le même cadavre :
    une peau pour alice, qui avait commencé, rien pour bob. Maladie du masque frais à ×40 : 0,0582 par minute sur
    48 minutes et 0,0562 sur 70 minutes (93,2 et 93,5 % des appels), contre 0,0513 avant.
  - **Partie hébergée** : l'hôte reprend son arme après le dépeçage ; admin et alice sur le même cadavre : une seule
    peau ; maladie à ×40 : 0,0597 par minute sur 69 minutes (96,1 % des appels).
  - **Solo** : l'arme est reprise ; maladie à ×40 : 0,0556 par minute sur 67 minutes.
  - Aucune erreur Lua du mod (serveur, jeux, hôte).
- Les essais du banc ont aussi montré trois pièges du banc, pas du mod : un cadavre créé par le serveur n'arrive pas
  chez les joueurs ; un zombie se tue dans le jeu qui le tient ; et deux « Dépecer » choisis à la suite dans le menu ne
  se mettent pas en file, puisque le menu remplace la file comme ceux du jeu (`luautils.walkAdj`).

## 0.3.1 (12 décembre 2026)

**Un message de multijoueur mieux gardé.** Le compte d'hésitations que le jeu du joueur envoie au serveur (XP de
Mimétisme) était borné à 10 par message, mais rien ne limitait le rythme des messages : un client modifié pouvait en
envoyer en boucle et atteindre le plafond horaire sans qu'aucun zombie n'ait hésité. Trouvé en relisant le code pendant
l'audit des mods ; le jeu honnête envoie un message toutes les 3 s (`SLIP_FLUSH_MS`), donc une limite à 2 s ne change
rien pour un joueur normal. Rien ne change dans le monde, ni en solo, ni pour une partie en cours.

- **Serveur** : `Deadhide_Server.lua` refuse un message `slip` arrivé moins de 2 s après le précédent du même joueur
  (`lastSlip`, indexé par joueur, donc libéré à sa déconnexion). Le plafond horaire de 60 XP et la borne de 10 par
  message ne changent pas.

**Essais** :

- Hors jeu : `tests/sim_server.lua` s'arrêtait en réalité à la limite de 2 s (l'horloge `getTimestampMs` n'était pas
  simulée), contrairement à ce que disait cette entrée. Réparé le 16/12/2026 sans toucher au mod : horloge simulée et
  6 cas de la limite (message à 3 s compté, à 1,5 s refusé, rafale de 30 messages en 3 s comptée une fois, limite par
  joueur) ; 51 cas ✅, et trois mutations de la limite (0 s, 4 s, heure jamais notée) sont attrapées.
  `tests/sim_deadhide.lua` 98 cas ✅ ; `lint_mod` sans erreur.
- En jeu ✅ (16/12/2026, jeu 42.23.0, banc de pz-modkit avec Knox Parachute et Retro Ray Gun) :
  - **Serveur dédié** : trois messages envoyés à 0, 0,5 et 2,6 s, le serveur en compte deux (celui de 0,5 s est
    refusé) ; masque et poncho frais portés devant 8 zombies : 88 hésitations, 3 messages naturels (30 et 12 s
    d'écart), les 5 hésitations envoyées toutes comptées.
  - **Partie hébergée** (l'invitée) : même rafale, mêmes deux messages comptés ; en jeu, 2 messages à 3,0 s d'écart,
    tous deux comptés.
  - **Solo** : 24 hésitations, l'XP de Mimétisme monte (pas de message en solo, la limite ne s'y applique pas).
  - Aucune erreur Lua du mod (serveur, jeux, hôte).
- `mod/workshop.txt` : la ligne de version annonçait encore 0.3.0 ; elle dit maintenant 0.3.1, essayée sur 42.23.0.

## 0.3.0 (10 décembre 2026)

Un camouflage plus fort : au sommet de la compétence, les zombies ne vous voient plus du tout, sauf si vous courez.

- **Invisible au niveau 10 de Mimétisme** : avec le masque et le poncho, chacun en état correct (30 % ou plus) et non
  trempés, les zombies ne voient plus le joueur du tout, même à côté. Courir ou sprinter le trahit : chaque zombie qui
  le voit charge et s'en souvient 2 minutes. Le zombie que le joueur frappe se retourne contre lui, celui-là seul ; un
  coup dans le vide ne trahit rien. Perdre une pièce (un masque arraché par un zombie, un poncho retiré) y met fin : les
  zombies qui regardaient chargent alors après l'hésitation habituelle, pas tout de suite. Nouvelle option de serveur
  *Invisible au niveau 10* (activée par défaut), dans les 9 langues.
- **Niveaux 1 à 9 plus forts** : l'hésitation au niveau 10 passe de 6 à 12 s (option *Hésitation (secondes), niveau
  10*), donc 6,25 s au niveau 5 et 10,85 s au niveau 9 avec les deux pièces, et 6 s au niveau 10 avec une seule pièce.
  Un monde créé en 0.2 garde ses 6 s enregistrées : sur un serveur, réglez l'option à 12 pour la nouvelle force.
- **Corrigé** : un zombie frappé par le joueur pouvait l'oublier, et hésiter de nouveau, quand le coup faisait tomber
  son chapeau. Le jeu pose alors le bit « sans chapeau » de l'identifiant de tenue persistante du zombie (32768), et le
  mod le prenait pour un autre zombie. Le mod laisse maintenant ce bit de côté quand il reconnaît un objet zombie que le
  jeu réutilise. Trouvé au banc dans une partie hébergée ; gardé dans pz-modkit 0.5.84 (`lint_mod`
  `zombie-outfit-id-hat`).
- Le tableau des hésitations du README est tracé par `dev/publish/hesitation_chart.py` à partir des valeurs par défaut.
- **Essayé au banc de pz-modkit 0.5.84** (jeu 42.22.2), en serveur dédié à deux joueurs, en partie hébergée et en solo,
  sans erreur du mod : l'invisibilité avec des zombies à 2 à 9 cases, la course vue, un coup dans le vide, un coup de
  couteau avec et sans chapeau tombé, le masque retiré au milieu des zombies, le niveau 9 mesuré à 10,9 s, les 12 s
  d'un monde neuf et les 6 s d'un ancien.

## 0.2.2 (10 décembre 2026)

Réessai complet avant le Steam Workshop : aucun bug trouvé dans le comportement du mod ; un message se lit mieux.

- **Message d'une pièce fraîche qui tombe en lambeaux**, en français, en espagnol (aussi Mexique, Chili et Argentine) et
  en portugais du Brésil : le nom de l'objet venait d'abord, sans article (« Masque en peau de mort fraîche est tombé en
  lambeaux. ») ; il vient maintenant après le message (« Pièce tombée en lambeaux : Masque en peau de mort fraîche. »).
  L'anglais, le russe et le chinois ne changent pas.
- **Essayé au banc de pz-modkit 0.5.82** (jeu 42.22.2), dans les trois modes, sans erreur du mod :
  - serveur dédié à deux joueurs : métier, dépeçage, pièce fraîche datée et tombant en lambeaux (aussi sur plus de
    135 heures de jeu accélérées), camouflage (un zombie de niveau 10 hésite 6,0 s, puis charge), un coup et une course
    vus par un zombie qui hésitait le font charger aussitôt, XP de Mimétisme tirée des hésitations et son plafond
    horaire (60), tannage, séchage complet (la peau tannée est sortie après environ 124 heures de jeu), couture d'un
    masque, registre lu par un joueur sans le métier, et métier, XP, recettes et objets des joueurs conservés après un
    redémarrage du serveur ;
  - partie hébergée : métier, dépeçage (cadavre marqué sur le serveur), pièce fraîche datée, usée puis tombant en
    lambeaux avec son message, l'hôte voyant le masque partir, camouflage, un coup vu, tannage, séchage en cours (la
    même progression sur le serveur et dans le jeu du joueur), couture, registre lu par l'hôte ;
  - solo : dépeçage, pièce fraîche datée, usée puis tombant en lambeaux avec son message, camouflage, un coup vu,
    tannage, séchage en cours, couture, registre.

## 0.2.1 (7 décembre 2026)

- **Images de publication** : la version « jaquette VHS de 1993 » partout, comme choisie : la bannière du README
  (anglais et français), la vignette carrée du Steam Workshop et l'icône du mod dans la liste des mods du jeu (le
  visage masqué, éclairé de côté, dans un cadre rouge sang).

## 0.2.0 (7 décembre 2026)

Prêt pour le Steam Workshop : les pièces ont leur propre apparence, le mod parle sept langues de plus, et toute la
chaîne du tannage est essayée en multijoueur.

- **Apparence propre** (version A de la page de comparaison : peau de mort grise, coutures croisées noires et
  grossières) : textures du masque et du poncho, frais et tannés, sur les modèles de masque de hockey et de poncho du
  jeu ; au sol, ils gardent leur texture. Icônes des neuf objets et du métier Tanneur de cadavres. Fabriquées par
  scripts (`dev/visuals/`), à partir des modèles et de la disposition UV du jeu, sans copier ses textures.
- **Langues** : espagnol (aussi Mexique, Chili et Argentine), portugais du Brésil, russe et chinois simplifié, avec les
  mots du jeu pour ses compétences, ses stations et ses objets.
- L'option « Durée des pièces fraîches » dit maintenant ce que fait le code : comptée depuis le dépeçage de la peau.
  Le libellé français du plafond horaire d'XP nomme Mimétisme.
- **Page Steam Workshop** (`mod/workshop.txt`), bannière, vignette carrée et icône.
- **Essayé au banc de pz-modkit** (jeu 42.22.2) : la fin d'un séchage en solo (la peau tannée est sortie après
  129 heures de jeu, partie accélérée), et en multijoueur, sur un serveur dédié, un Tanneur de cadavres tannant au
  baril et séchant sur le séchoir jusqu'à la peau tannée, puis la prenant (le même compte dans le jeu du joueur et sur
  le serveur) ; les textures et les icônes en jeu, portées et au sol.

## 0.1.0 (7 décembre 2026)

Le métier du Tanneur de cadavres : dépecer les morts, porter leur peau fraîche ou la tanner, et l'apprendre aux autres.

- **Dépeçage** : clic droit sur un cadavre de zombie avec un couteau de boucher, « Dépecer le cadavre ». Vous obtenez
  une **Peau de mort fraîche** (deux parfois, plus souvent avec Boucherie) et un **Cerveau de zombie**, et du sang sur
  vos vêtements. Un cadavre se dépèce une fois.
- **Pièces fraîches** : coupez un **Masque en peau de mort fraîche** (1 peau) ou un **Poncho en peau de mort fraîche**
  (2 peaux) avec un couteau affûté ou des ciseaux. Ils camouflent 30 % de mieux que les pièces tannées, mais ils
  pourrissent en 2,5 jours depuis l'âge de la peau (leur état baisse, puis ils tombent en lambeaux), et une pièce
  fraîche portée vous rend malade comme 3 cadavres autour de vous (au prorata de l'option du jeu « impact sanitaire des
  cadavres en décomposition » ; un masque qui filtre les cadavres protège).
- **Tannage** : tannage à la cervelle de la recette du jeu, qui demande un cerveau de zombie ; tannez la peau dans le
  baril de tanin du jeu, séchez-la sur le séchoir moyen (aussi long que le cuir moyen du jeu), puis cousez le **Masque
  en peau de mort** (1 peau tannée) ou le **Poncho en peau de mort** (3 peaux tannées) avec du fil épais et une
  aiguille. Les pièces tannées durent.
- **Pluie** : une pièce trempée, ou la pluie qui tombe sur vous dehors, emporte jusqu'à la moitié du camouflage d'une
  pièce.
- **Métier** : **Tanneur de cadavres** (4 points) : Mimétisme 2, Boucherie 2, Couture 1, et les sept recettes connues
  d'emblée. Tous les autres personnages les apprennent dans **Le registre du tanneur de cadavres**, trouvé chez les
  bouchers, les magasins de chasse, de camping et de pêche, les boutiques de couture, les librairies et les
  bibliothèques, rarement dans les maisons ; un tanneur peut en écrire un dans un carnet ou un journal.
- **XP de Mimétisme** : chaque zombie qui hésite devant vous en donne (2 par défaut, 60 par heure au plus).
- Sept nouvelles options de partie (pièces fraîches, maladie, pluie, XP de Mimétisme, butin du registre).
- Les pièces gardent pour l'instant les modèles et les icônes du jeu : l'apparence propre du mod arrive à la version
  suivante.
- Multijoueur : le serveur décide de ce qui compte (dépeçage, fabrication, pourriture, maladie, XP de Mimétisme,
  plafonnée par heure) ; deux corrections trouvées au banc d'essai : la date d'une pièce fraîche arrive maintenant dans
  le jeu du joueur (elle était envoyée avant la pièce elle-même), et le message « tombée en lambeaux » est nommé dans la
  langue du joueur (un serveur dédié n'a pas les traductions des mods).
- Essais : `tests/sim_deadhide.lua` (67 contrôles) et `tests/sim_server.lua` (45 contrôles), hors jeu ; le banc de
  pz-modkit en solo, en serveur dédié à deux joueurs et en partie hébergée (voir le README, Multijoueur).

## 0.0.1 (prototype, 7 décembre 2026)

Le camouflage seul, pour vérifier qu'il peut marcher en solo et en multijoueur avant de construire le métier, le
dépeçage et le tannage.

- Deux pièces à porter : **Masque en peau de mort** (yeux) et **Poncho en peau de mort** (veste à capuche), avec les
  modèles du jeu pour l'instant. Chaque pièce donne la moitié du camouflage.
- Une nouvelle compétence, **Mimétisme** (Agilité, comme Discrétion), du niveau 0 au niveau 10.
- « Le regard qui hésite » : un zombie qui repère un joueur camouflé le regarde d'abord (0,5 s au niveau 0, 6 s au
  niveau 10, la moitié avec une seule pièce, plus longtemps accroupi) et reste immobile ; puis il charge comme
  d'habitude. Trop près (3 cases au niveau 0, 1,2 au niveau 10), en courant, en sprintant, un coup ou un tir : pas
  d'hésitation, et le zombie qui l'a vu se souvient du joueur 2 minutes. Huit options de partie (page Deadhide).
- Corrections trouvées au banc avant cette version : un zombie qui avait hésité restait immobile jusqu'à 10 s après
  avoir décidé de charger (il est maintenant mis en marche aussitôt, à travers un mur ou une fenêtre aussi) ; en
  multijoueur, un zombie qui marchait déjà vers le joueur continuait vers lui sans cible (il est maintenant arrêté
  pendant qu'il hésite, et sa demande de marche est annulée) ; un objet zombie que le jeu réutilise ne garde plus
  l'apparence du zombie précédent.
- Essais : `tests/sim_deadhide.lua` (50 contrôles, hors jeu) et le banc de pz-modkit : solo, serveur dédié à deux
  joueurs et partie hébergée (voir le README, Multijoueur).
