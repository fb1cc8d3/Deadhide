# Images de publication (bannière, carré du Workshop, icône du mod)

Scripts qui ont fait les trois versions proposées le 07/12/2026 (version 1 : scène dans le jeu, 2 : registre du
tanneur, 3 : jaquette VHS 1993). Retenue par l'utilisateur (0.2.1) : la **version 3, jaquette VHS 1993**, partout : bannière
(`docs/images/banniere.png` et `banniere.fr.png`), carré (`mod/preview.png` et `42/poster.png`), icône (`42/icon.png`).

Polices : Oswald, Noto Sans, IM FELL English, Caveat, Eater, Bebas Neue, toutes sous SIL Open Font License 1.1,
téléchargées depuis le dépôt Google Fonts (`ofl/<famille>/`) dans `fonts/` du dossier de travail ; elles ne sont pas
dans ce dépôt. Le dossier `work/` (sprites et modèles extraits du jeu, rendus) ne se versionne jamais.

## Matière utilisée

- **Jeu (Project Zomboid, lu sur place, jamais copié dans les livrables)** : modèles `MaleBody.x`, `Bob_Trousers.x`,
  `Bob_Poncho.x`, `Bob_PonchoDOWN.x`, `M_HockeyMask.x`, coiffures `Bob_Hair_*` ; animations `Zombie/Zombie_Walk.x`,
  `Zombie/Zombie_Idle.x`, `Zombie/Zombie_Idle_FloorOnBack.x`, `Bob/Bob_Walk.x`, `Bob/Bob_Idle.x` ; textures de peau
  `M_ZedBody0*_level*`, `MaleBody02a`, T-shirts, pantalons, bottes ; sprites de sol et de décor des packs
  `Tiles2x.floor.pack` et `Tiles2x.pack` (extraits dans `work/tiles/` pour la composition seulement).
- **Version A** (`deadhide-visuals/A/`) : `textures/Deadhide_{Mask,Poncho}_{Tanned,Fresh}.png`,
  `icons/Item_Deadhide_{ZombieHide,HideMask,HidePoncho,TannersLedger}.png`.
- **Fait ici** : peau et cuir, papier, coutures, coches, tampons, brume, usure, pastille (procédural, Swift).
- Aucune image de tiers, aucun nom d'auteur ni donnée personnelle dans les images ou les scripts.
- `work/` (sprites extraits, rendus Blender, JSON des scènes, essais) est une entrée de travail : à ne jamais livrer.

## Comment c'est fait (scripts/)

| Script | Rôle |
|---|---|
| `extract_tiles.py` | Extrait des sprites des packs du jeu vers `work/tiles/` (cadre entier avec ses décalages). Lit les packs avec `pz_style.py` du skill. |
| `xfile.py` | Lecteur des modèles et animations `.x` du jeu (os, poids, poses), skinning numpy. |
| `figures.py` | Script Blender (sans fenêtre) : pose les personnages du jeu, habille le porteur (masque + poncho de la version A), lumière « game » / « sketch » / « vhs », caméra iso du jeu ou perspective avec profondeur de champ, Freestyle pour les croquis. |
| `scenes.py` | Décrit toutes les scènes (placement sur la grille du jeu) et lance Blender pour chacune ; sorties dans `work/renders/`. |
| `lib.swift` | Outils 2D communs : surfaces, bruit, polices, texte (avec contrôle des bords et des chevauchements), pixel art, grain, PNG. |
| `v1.swift`, `v2.swift`, `v3.swift` | Composition des trois versions (bannière EN/FR, carré, icône). |
| `sheets.swift` | Planches de comparaison. |
| `main.swift` | Textes EN et FR, écriture des 12 images, contrôles (texte dans le cadre, preview < 1 Mo), planches. |

Commandes (depuis un dossier de travail hors du dépôt, avec `scripts/` = ce dossier) :

```sh
# 1. sprites du jeu (python3.13 de Blender, qui a numpy)
python3.13 -I -B scripts/extract_tiles.py work/tiles '^blends_natural_01_'
python3.13 -I -B scripts/extract_tiles.py work/tiles '^e_newgrass_1_' '^f_bushes_1_' '^blood_floor_' --pack=Tiles2x.pack
# 2. rendus Blender (blender -b --factory-startup -P scripts/figures.py -- work/<scène>.json, pour chaque scène)
python3 -I -B scripts/scenes.py .
# 3. composition des 12 images et des 3 planches
(cd scripts && swiftc -O lib.swift v1.swift v2.swift v3.swift sheets.swift main.swift -o ../work/publish)
./work/publish .                    # ONLY=banner2,square2 ./work/publish .  pour n'en refaire que certaines
# 4. contrôle
for f in [123]/*.png; do python3 -I -B ~/.claude/skills/pz-mod-docs/scripts/pz_style.py mesure "$f"; done
```

Outils : Blender 5.3.0 (Cycles, CPU), Swift 6.4.2 (CoreGraphics, CoreText, ImageIO), python3 avec `-I -B`.
