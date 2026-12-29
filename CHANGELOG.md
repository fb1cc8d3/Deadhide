# Changelog

## 0.4.4 (28 décembre 2026)

- **Corrigé : sur un serveur, avec une mauvaise connexion, on pouvait voir tituber un joueur qui marchait normalement**, en arrivant
  juste au moment où il changeait de démarche.
- **Corrigé : la touche 9 pressée plusieurs fois de suite pouvait faire retenir le mauvais choix** pour la connexion suivante.
- Technique : le jeu ne garde pas l'ordre de ses messages. Chaque démarche envoyée par le serveur a un numéro, et la plus récente
  reste. Le choix du joueur part une seule fois, une demi-seconde après le dernier changement.
- Essayé en jeu en 42.23.0, en solo, sur serveur dédié et en partie hébergée : trois appuis sur la touche 9 coup sur coup, un seul choix retenu, le
  dernier ; une vieille annonce rejouée chez l'autre joueur est ignorée. Aucune erreur Lua du mod.

## 0.4.3 (28 décembre 2026)

- **Corrigé : sur un serveur, avec une mauvaise connexion, les autres pouvaient vous voir marcher comme un vivant** quand vous arriviez
  déjà en tenue. Le camouflage, lui, n'était pas touché.
- Technique : le jeu ne garde pas l'ordre de ses messages. La demande « gaits » et la première annonce « gait » partaient dans la même
  image ; lues à l'envers, la seconde effaçait la première. L'annonce attend maintenant une demi-seconde.
- Essayé en jeu en 42.23.0, en solo, sur serveur dédié et en partie hébergée : une reconnexion en tenue, la demande puis l'annonce une
  demi-seconde après, et l'autre joueur voit la démarche de mort. Les messages lus à l'envers n'ont été reproduits que hors jeu.

## 0.4.2 (28 décembre 2026)

- **Corrigé : immobile en démarche de mort, le personnage finissait par faire un geste de vivant.** Au bout d'une minute environ, il
  se redressait et croisait les bras quelques secondes. Il reste maintenant courbé tant que la démarche est active. Le
  camouflage, lui, n'était pas touché.
- **Corrigé : le masque ne cachait pas votre nom** sur un serveur qui active l'option du jeu *Username Disguises* (éteinte
  d'origine). Il le cache maintenant, frais ou tanné, comme les masques du jeu.
- **Corrigé : une pièce taillée dans une vieille peau tombait aussitôt en lambeaux.** Une peau pourrit en 3 jours, une pièce fraîche en 2,5 :
  pendant les douze dernières heures, le menu acceptait la peau et vous perdiez tout. La pièce dure maintenant au moins un dixième
  de sa durée (6 heures de jeu aux réglages d'origine).
- **Corrigé : relire *Le registre du tanneur de cadavres* changeait votre humeur à chaque fois** (moins d'ennui, plus de stress). Le menu
  dit maintenant « Relire », et une relecture ne fait plus rien, comme pour les revues du jeu. Vaut pour les registres créés après cette
  version. Sur un serveur, le jeu redonne l'effet de toutes ses revues à chaque lecture : le registre fait comme elles.
- **Corrigé : les chances de trouver ce registre étaient très surestimées** dans le README et sur la page du Workshop (7,8 % par étagère de
  boucherie : c'est 1,5 %). Les chances elles-mêmes n'ont pas changé.
- **Corrigé : sans lame, le menu conseillait une hache**, qui ne sert pas à dépecer. Il cite maintenant le couteau, le couperet, la
  machette et la hachette.
- **Corrigé : en espagnol et en portugais**, l'option d'invisibilité demandait une tenue « en bon état ». Un état correct (30 %) suffit.
- Textes : phrases sans accord au masculin en français ; négations que la police chinoise du jeu effaçait.
- Le poncho frais, capuche baissée, protège le cou à moitié, comme le poncho tanné.
- Technique : `OnCreate = ItemCodeOnCreate.onCreateRecipeMagazine` écrit sur le registre le titre que le jeu reconnaît.
- Technique : le jeu joue les gestes d'ennui par-dessus toute animation dont le nom contient « Idle ». `Deadhide_ShuffleIdle` s'appelle
  maintenant `Deadhide_ShuffleStand`. Essai hors jeu ajouté pour les six animations.
- Essayé en jeu en 42.23.0, en solo, sur serveur dédié et en partie hébergée : aucun geste en presque trois minutes. Le
  masque : sur serveur dédié, l'autre joueur lit « Personne mystérieuse », puis de nouveau le nom une fois le masque retiré. Vieille
  peau (2,6 et 2,9 jours) : dans les trois modes, le masque est fait, passe à 1 sur 10 et tient ses 6 heures.
  Registre lu deux fois dans les trois modes ; en solo, la relecture ne touche plus ni l'ennui ni le stress.

## 0.4.1 (28 décembre 2026)

- **Corrigé : la touche choisie pour la démarche de zombie se perdait.** Il suffisait d'ouvrir les Options du jeu quand le
  mod n'était pas actif (au menu principal, dans une partie ou sur un serveur sans lui) et de cliquer sur *Accepter* : elle
  revenait au 9. C'est un défaut du jeu, qui touche tous les mods ; Deadhide garde maintenant sa propre copie.
- **Corrigé : avec un jour de 3 heures ou plus, les peaux fraîches ne rendaient plus malade.** Le jeu fait baisser cette maladie
  en temps réel ; le mod comptait la sienne pour un jour de 1 h 30. Avec un jour de 15 minutes, elle montait 6 fois trop
  vite. Une peau fraîche rend maintenant malade comme les cadavres du jeu, quelle que soit la durée du jour. Rien ne change au
  réglage d'origine.
- **Corrigé : l'horloge de l'ordinateur remise en arrière pendant une partie** arrêtait la démarche de zombie, ou l'expérience
  de Mimétisme sur un serveur, le temps du recul. Rare.
- **Corrigé : sous un parapluie ouvert, la pluie affaiblissait quand même le camouflage**, alors que le parapluie garde vos
  vêtements au sec. Il ne compte plus que l'humidité des pièces.
- **Texte de *Mémoire des témoins*** : « au niveau 10, seule la course vous trahit » ne vaut que si vous êtes invisible (les deux
  pièces, en bon état et sèches, option cochée). L'infobulle et le README le disent.

Technique :
- Quand on accepte les Options sans le mod, le jeu (42.23) vide `ModOptions.ini` si aucun mod actif n'a de réglages
  (`MainOptions` ne l'a alors pas lu) ; sinon il y recolle les lignes des mods inactifs sans fin de ligne, et ne sait plus les
  relire. `Deadhide_Gait.lua` (`readOptions`, `keepOptions`) garde sa propre copie, `Deadhide_options.ini`, et relit les deux avant le jeu.
- `Deadhide_Shared.lua` (`Deadhide.ms`) : une heure qui ne recule pas, prise par tous les délais du mod.
- `Deadhide_Shared.lua` (`Deadhide.underUmbrella`) : un objet tenu dont `isProtectFromRainWhileEquipped()` est vrai.
- `Deadhide_Server.lua` (`Server.gameDecay`) : 2 × `getMinutesPerDay()` au lieu de 180.
- Essais hors du jeu : `sim_server.lua` (124 vérifications), `sim_settings.lua` (nouveau).

Essais en jeu (28 décembre 2026, jeu 42.23.0). Solo : la touche choisie, puis les Options acceptées dans une partie sans le mod
(`ModOptions.ini` tombe à 0 octet), puis retour avec le mod : elle est là. Horloge reculée d'une heure : la démarche s'arrête bien
quand on retire les pièces. Maladie des peaux fraîches avec un jour en temps réel, masque et poncho frais : elle monte de 1,8 par
minute en solo, sur serveur dédié et en partie hébergée, autant par seconde réelle qu'avec un jour de 1 h 30. Averse et parapluie,
dans les trois modes : camouflage entier parapluie ouvert, 60 % une fois rangé, pareil vu par l'autre joueur (avec la 0.4.0, 60 %
dans les deux cas).

## 0.4.0 (28 décembre 2026)

**Faites le mort : la démarche de zombie, et un équilibre revu.** Porter la peau des morts ne suffit plus, il faut aussi
bouger comme eux. Au sommet de la compétence, vous traversez une horde en marchant, sans être vu.

- **La démarche de zombie.** Dès le niveau 3 de Mimétisme, avec au moins une pièce, le personnage titube et se tient
  comme un zombie, avec les vraies animations des zombies du jeu et des pas discrets. Elle devient plus rapide et plus
  trompeuse à chaque niveau. La touche 9 (options des mods) ou le menu de la pièce portée rend la marche normale. En
  multijoueur, les autres joueurs la voient.
- **Votre façon de bouger compte.** Le regard d'un zombie avance plus vite si vous marchez normalement (×1,5), moins si
  vous êtes accroupi (×0,6), immobile (×0,5) ou en démarche de zombie (×0,8 au niveau 3, ×0,2 au niveau 9). Conduire
  moteur allumé ou monter à cheval (Horse Mod) compte comme une marche normale, le galop comme une course. La distance où un zombie vous voit tout de suite raccourcit de même.
- **Invisible au niveau 10, si vous faites le mort** : en démarche de zombie, accroupi ou immobile. En marche normale,
  les zombies vous regardent de nouveau et chargent après 8 s. Courir trahit toujours, et le zombie frappé se retourne
  toujours contre vous, lui seul.
- **Un zombie qui charge ne s'arrête plus** parce que vous vous arrêtez : il faut sortir de sa vue.
- **Corrigé : un zombie qui se jetait déjà sur vous ne vous oubliait jamais.** Même invisible au niveau 10, il vous
  suivait et vous frappait tant qu'il vous voyait. Il s'arrête maintenant comme les autres.
- **Corrigé : une horde attirée par un bruit se figeait autour d'un joueur invisible.** Elle continue maintenant vers le
  bruit et vous dépasse, comme elle dépasse un autre mort. Un zombie arrêté devant vous part aussi quand un bruit
  l'appelle : un réveil posé plus loin vide la rue. Un zombie qui venait vers vous s'arrête toujours. Et si vous visez ou
  traversez un arbre un instant, elle s'arrête pour regarder, puis repart vers le bruit dès que vous refaites le mort.
- **Corrigé : immobile, mais la course enclenchée** (option du jeu *Basculer la course*, ou touche gardée enfoncée), vous
  étiez trahi comme si vous couriez.
- **Corrigé : un zombie qui chargeait s'arrêtait** quand votre camouflage s'améliorait sous ses yeux : à l'abri de la pluie, ou
  une deuxième pièce enfilée.
- **Corrigé : sur un ordinateur qui rame (moins de 8 images par seconde)**, les zombies ne vous démasquaient presque plus.
  Pareil pour un zombie que le jeu met à jour moins souvent que les autres.
- **Corrigé : un zombie touché de loin pendant qu'il hésitait** titubait, puis restait planté jusqu'à 9 s. Il charge dès
  qu'il est remis.
- **Corrigé : retirer sa dernière pièce pendant qu'un zombie hésitait** le laissait planté jusqu'à 9 s devant vous.
- **Corrigé : à moins de 45 images par seconde, une partie d'une horde s'arrêtait encore** devant un joueur invisible au
  lieu de continuer vers le bruit.
- **Corrigé : en multijoueur, tromper plus de 10 zombies d'un coup** ne rapportait que l'XP de 10.
- **Corrigé : en écran partagé en solo, deux personnages du même nom** partageaient la maladie des pièces fraîches et le
  plafond d'XP par heure.
- **Corrigé : avec *Mémoire des témoins* à 0, un zombie frappé au niveau 10** ne se retournait jamais.
- **Corrigé : un témoin s'arrêtait net au bout de 2 minutes**, en pleine poursuite et vous bien en vue. Il faut sortir de sa
  vue, comme pour tout zombie qui charge. De même avec *Mémoire des témoins* à 0.
- **Corrigé : en solo, le temps accéléré laissait passer devant les zombies.** Ils marchaient plus vite, mais regardaient
  toujours aussi longtemps.
- **Corrigé : en écran partagé, deux joueurs camouflés qui se croisaient devant un zombie** n'étaient jamais démasqués, et
  gagnaient de l'XP sans fin. Et un zombie arrêté devant l'un restait planté 8 s devant l'autre, même en pleine course.
- **Corrigé : un cadavre emporté ou brûlé par un autre joueur au dernier moment du dépeçage** pouvait encore donner sa
  peau.
- **Corrigé : un zombie au pied du mur vous démasquait sur un toit**, comme si vous étiez tout près de lui. Il faut
  maintenant être au même étage, ou dans l'escalier.
- **Corrigé : en écran partagé sur un serveur, « votre pièce est tombée en morceaux » s'affichait toujours au-dessus du
  premier joueur**, même quand la pièce était celle du deuxième.
- **Corrigé : au volant sous la pluie, le camouflage s'affaiblissait** comme à pied, jusqu'à perdre l'invisibilité du
  niveau 10. En voiture, la pluie ne compte plus ; des vêtements déjà mouillés comptent toujours.
- **Corrigé : *Vitesse d'oubli* réglée bas ne servait plus après 30 s hors de vue.** Le zombie repartait de zéro.
- **Corrigé : avec *Hésitation, niveau 10* à 0, un zombie qui avait chargé n'oubliait jamais** un joueur redevenu
  invisible.
- **Corrigé : écrire le registre pouvait consommer un calepin où vous aviez écrit.** La recette ne prend plus que des
  calepins et des notes vides.
- **Corrigé : *Afficher les recettes*, dans le menu du registre, ouvrait une liste vide**, et un clic sur ces recettes dans
  l'écran Littérature ne faisait rien pour celles qui se font à la main. Les sept recettes y sont.
- **Corrigé : *Camouflage* décoché, les pièces fraîches rendaient encore malade.** Ce ne sont plus que des vêtements,
  comme le dit l'option.
- **Corrigé : après un gel de quelques secondes du serveur, une partie de l'XP de Mimétisme était perdue.**
- **Corrigé : *Registre dans le butin*, changé sur un serveur en marche**, ne comptait qu'au redémarrage suivant. L'option est
  prise en compte en 10 minutes de jeu, pour les meubles pas encore ouverts.
- **Corrigé : les infobulles des peaux et du cerveau** avaient des lignes trop longues, qui sortaient de l'écran. Elles sont
  coupées, dans les 9 langues.
- **Débuts moins durs** : au niveau 0, l'hésitation passe de 0,5 à 2 s.
- **Progression** : tromper un zombie rapporte 1 XP en marche normale, 2 accroupi ou immobile, 3 en démarche de zombie
  (2 partout avant). Plafond de 40 XP par heure de jeu au lieu de 60 : le Tanneur de cadavres montait trop vite. Un
  personnage sans point de départ en Mimétisme qui a lu le registre gagne deux fois plus d'XP.
- **Nouvelles options de serveur**, dans les 9 langues : *Marcher comme un vivant*, *Immobile*, *Démarche de zombie,
  niveau 10*, *Démarche de zombie, niveau requis*, *XP de qui a lu le registre*.
- **Mondes déjà créés** : en solo, le jeu n'a pas d'écran pour changer les options ensuite ; un monde resté aux anciennes
  valeurs par défaut suit donc le nouvel équilibre, et une valeur changée à la main est gardée. Un serveur garde ses valeurs
  enregistrées : mettez *Hésitation (secondes), niveau 0* à 2 et *XP de Mimétisme par heure, au plus* à 40. Faites de même dans
  un préréglage de bac à sable enregistré avant. Les nouvelles options, elles, prennent partout leur valeur par défaut.

**Technique** :

- `Deadhide.checkWorld` (`shared/Deadhide_Shared.lua`, `OnInitGlobalModData`) : une partie solo neuve note `rev` dans son
  ModData global ; sans cette note, les anciennes valeurs par défaut (0,5 s ; 60 XP) sont lues comme les nouvelles. Le personnage
  porte la même note (`Deadhide.checkCharacter`) : après un plantage, le ModData global de la première séance est perdu.
- `client/Deadhide_Gait.lua` (nouveau) et six nœuds `media/AnimSets/player` : le squelette humain du jeu charge aussi
  les animations des zombies ; les nœuds passent avant la marche du jeu tant que `DeadhideShuffle` est vrai. L'animation
  déplace le joueur : sa vitesse suit le niveau, la charge et les jambes blessées, sans dépasser sa marche normale.
- Ces nœuds ont la priorité 5 : au-dessus de la marche du jeu (0), sous la voile de Knox Parachute (10). À égalité, un
  parachutiste masqué pouvait apparaître debout, en zombie, sous sa voile. `mod_conflicts` de pz-modkit 0.5.141 le voit.
- La touche par défaut est le 9, pas le K : le K ouvre la voile de Knox Parachute, et chaque ouverture aurait changé la
  démarche. Le choix « marcher comme un vivant » est gardé par le serveur (commande `choice`) : écrit dans le seul jeu du
  joueur, il était perdu à chaque connexion.
- `noteErrand` et `resumeErrand` (`client/Deadhide_Camo.lua`) : la vue du jeu peut tourner vers le joueur un zombie qui
  allait vers un bruit ; l'endroit où il allait, noté avant, lui est rendu (`pathToSound`). Un zombie arrêté qu'un bruit
  appelle n'est plus retenu (`hasErrand`), et le coup qu'il lancerait en passant est annulé comme les autres.
- Traîner un corps ou traverser les arbres compte comme une marche normale : le jeu y joue ses propres animations.
- Le jeu n'envoie pas les variables d'animation : commandes `gait` et `gaits` (`Deadhide_Server.lua`). L'état annoncé
  est gardé par numéro en ligne, pour qu'un nouveau personnage après une mort ne garde pas la démarche de l'ancien ; un
  numéro redonné à un autre joueur dans la même minute ne la garde pas non plus.
- `client/Deadhide_Camo.lua` (`isComing`) : l'état `LungeState` du jeu est arrêté comme la marche. Le jeu ne le quitte
  que sans cible, et sa vue rend la cible une image sur deux. Un zombie arrêté garde un reste d'élan : le coup qu'il
  lancerait en hésitant (`AttackState`) est arrêté aussi.
- `purge` ne jette plus un regard qui n'est pas retombé à 0 (au plus tard après 30 minutes de jeu réel), et un regard à 0
  libère toujours le zombie. `Deadhide.wetness` : la case d'une voiture est dehors, son conducteur non.
- `Gait.posture` : `isPlayerMoving()` d'abord, comme le Lua du jeu ; `isRunning()` seul peut rester vrai à l'arrêt.
- `zs.back` (`client/Deadhide_Camo.lua`) : l'endroit où allait un zombie arrêté par un regard, rendu au premier regard
  invisible. `charge` n'arrête plus un zombie de passage en plein franchissement, ni au sol : il est tourné vers le joueur
  une fois qu'il remarche.
- `client/Deadhide_Camo.lua` : `charge` ne croit le zombie en route que s'il marche (`isComing`), et oublie `zs.back` ;
  `lookAt` garde un regard par joueur du même jeu ; `zs.missed` compte les mises à jour sans le joueur, à la place du seul
  temps écoulé ; le regard avance avec la vitesse du temps en solo (`getTrueMultiplier()`, lue dans `OnTick` : pendant la mise à jour d'un
  zombie, le jeu la multiplie par sa cadence) ; les branches du témoin et de la course marquent `zs.charged`.
- `lookAt` : ce que ce fichier a fait à la marche du zombie (`dropped`, `errand`, `back`) suit le zombie quand il change de
  joueur ; sans camouflage, un zombie retenu passe par `charge`. `ERRAND_FRAMES` : les destinations sont notées pendant au
  moins 16 images, la cadence du jeu pour un zombie lointain. `flushSlips` : 10 par message, le reste au suivant.
  `keyOf` (`Deadhide_Server.lua`) : le nom sur un serveur, le personnage en solo.
- `client/Deadhide_Menu.lua` : à la manette, `ISWorldObjectContextMenu.setTest()` quand un cadavre a une entrée à montrer.
- `OnTest = DeadhideRecipe.isBlank` sur la recette du registre (`Literature.isEmptyPages`).
- `scripts/Deadhide_Recipes.txt` : un livre donne le nom court d'une recette, et le jeu ne le cherche que dans `module Base`.
  Les cinq recettes faites à la main y passent. Tannage et séchage restent dans `module Deadhide`, mot pour mot : le jeu garde
  l'empreinte de la recette avec une peau en cours et annule le travail si elle change. `client/Deadhide_Menu.lua`
  (`Menu.addStationRecipes`) les ajoute au menu du registre.
- « Trop près » (`client/Deadhide_Camo.lua`) : `DistToSquared` du jeu ignore l'étage ; moins d'un étage d'écart est demandé.
- Commande `slip` : un message toutes les 2 s en moyenne, quatre d'avance au plus, au lieu d'un refus pour deux messages
  trop proches.
- README : le détail technique et les essais sont dans `docs/technical.md` et `docs/technical.fr.md`. Le masque ne tombe pas
  sous un coup à la tête, comme il le disait : il se déchire, quitte le visage et reste, cassé, dans l'inventaire.
- `Deadhide.view(réglages, allure)` : ce que compte un regard, la distance « vu tout de suite », l'invisibilité.
- Essayé sur le banc de pz-modkit (jeu 42.23.0), filmé : voir le README.
- Hors jeu : `tests/sim_deadhide.lua` 274 cas ✅, `tests/sim_server.lua` 117 cas ✅. 
- En jeu ✅ (28/12/2026, douze zombies) : serveur dédié, partie hébergée et solo : au niveau 10, aucune charge en démarche de
  zombie, charge à 8 s environ en marche normale ; au niveau 3, charge à 5 s environ en démarche de zombie. Sur un serveur, courir
  au niveau 10 : 11 ou 12 zombies sur 12 chargent aussitôt.
- En jeu ✅, serveur dédié : horde appelée par un bruit, elle dépasse le joueur immobile ; zombie touché pendant qu'il hésite,
  parti après 3,6 s ; dernière pièce retirée, 0,7 s ; course enclenchée sur place, aucune charge ; pluie sans effet en voiture ;
  menu du registre. En solo : temps accéléré (12 s d'hésitation deviennent 3,2 s) ; à cheval avec Horse Mod.
- En jeu ✅, monde commencé en 0.3.2 : la tenue portée et les peaux sont gardées.
- ⏳ Essayés hors jeu seulement : le témoin après 2 minutes, l'écran partagé (il faut une manette), un faux mort frôlé, un zombie
  assis et un zombie qui mange au niveau 10, une peau en train de sécher pendant la mise à jour.

## 0.3.3 (27 décembre 2026)

**Des zombies devenaient inoffensifs pour toujours en multijoueur ; la pause ne fait plus oublier les témoins ; un
cadavre déjà dépecé le reste chez tous les joueurs.** Trouvé en relisant le mod par situations de jeu, puis vérifié sur
le banc de pz-modkit (jeu 42.23.0). Rien ne change dans le monde ni pour une partie en cours.

- **En multijoueur, des zombies devenaient inoffensifs pour toujours.** Une personne camouflée partait, mourait ou se
  déconnectait pendant que des zombies hésitaient : environ un sur quatre n'attaquait plus jamais personne. Frapper un
  zombie qui hésite devant quelqu'un d'autre pouvait faire pareil. Ils redeviennent dangereux tout de suite.
- **En solo, mettre la partie en pause faisait oublier les témoins.** Un zombie qui vous a vu courir ou frapper s'en
  souvient 2 minutes. Le mod comptait avec l'heure de l'ordinateur, qui continue pendant la pause : après 2 minutes de
  pause, tous vous avaient oublié. Seul le temps joué compte maintenant.
- **En multijoueur, un cadavre dépecé puis déplacé semblait intact.** Traîné ou sorti d'un coffre, il devient un nouvel
  objet dans le jeu des joueurs, sans la marque que le serveur garde. Le menu proposait de le dépecer encore, et
  l'action allait au bout (6 s) sans rien donner. Le serveur renvoie la marque dès qu'une telle action commence :
  elle s'arrête aussitôt et le menu ne la propose plus.
- **En multijoueur, une pièce fraîche tenue en main restait en main pour le serveur** après être tombée en morceaux :
  disparue de l'inventaire et de l'écran du joueur, mais toujours tenue côté serveur.

**Technique** :

- `client/Deadhide_Camo.lua` (`dropPlayer`) : pour lâcher le joueur, le zombie restait `useless` jusqu'à son image
  suivante, et l'ancienne valeur n'était gardée que par le jeu qui le bougeait. Or ce drapeau est dans les paquets du
  zombie, envoyés avant `OnTick` : un zombie qui changeait de propriétaire à ce moment le gardait. Le mod appelle
  maintenant lui-même la vue forcée du jeu (`zombie:spotted(joueur, true)`) et rend le drapeau aussitôt.
- `client/Deadhide_Camo.lua` : horloge du fichier (`Camo.now()`), avancée à chaque `OnTick` du temps réel écoulé, une
  seconde au plus par image. Une partie en pause ne lance pas `OnTick`. Elle remplace tous les `getTimestampMs()`.
- `shared/TimedActions/Deadhide_SkinAction.lua` : `serverStart()` renvoie la marque (`transmitModData`) si le cadavre
  est déjà dépecé ; une fois l'action commencée, `isValid()` s'arrête, dans le jeu d'un joueur, sur une marque reçue
  dans la première moitié (`EARLY`). Celle de sa propre fin arrive au bout : la correction de la 0.3.2 reste.
- `server/Deadhide_Server.lua` (`fallApart`) : une pièce tenue quitte les mains avant l'inventaire (`removeFromHands`,
  puis `sendEquip` sur un serveur).

**Essais** (filmés) :

- Hors jeu : `tests/sim_deadhide.lua` 109 cas ✅ (pause, horloge reculée, image très longue, drapeau
  jamais laissé) et
  `tests/sim_server.lua` 77 cas ✅ (6 nouveaux : pièce tenue en main) ; 17 mutations sur 17 attrapées ; l'ancien code échoue aux cas de la pause.
- Solo ✅ : 28 s de pause, l'horloge du mod n'a pas bougé et les témoins gardent leurs 9 s. Cadavre dépecé, traîné,
  mis dans la benne d'un pick-up puis ressorti : toujours marqué.
- Serveur dédié et partie hébergée ✅ : un dépeçage normal finit en 6 s et donne sa peau ; le même cadavre traîné puis
  redépecé : l'action s'arrête en 0,05 s et la marque revient chez les deux joueurs. Avant : 6 s pour rien.
- Zombies inoffensifs, 20 zombies devant un joueur camouflé qui s'en va. Avant, sur un serveur dédié : 5 ignorent pour
  toujours l'autre joueur, même à côté d'eux. Maintenant, dédié et partie hébergée ✅ : ni le serveur ni l'autre jeu ne
  voient plus jamais le drapeau, et les zombies attaquent. L'hésitation ne change pas (solo ✅ : 6,2 à 6,7 s mesurées
  pour 6,25 s attendues).
- Pièce fraîche tenue en main et trop vieille : mains vides sur le serveur et chez le joueur dans les trois modes ✅.
  Avant, sur un serveur dédié : encore en main côté serveur.
- Aucune erreur Lua du mod dans les trois modes.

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
