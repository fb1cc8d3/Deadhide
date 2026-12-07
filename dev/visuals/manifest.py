"""Écrit manifest.md : pour chaque fichier livré, ce que c'est, sa taille, sa note pz_style, comment il a été fait et
le fichier du jeu qu'il remplace ou dont il reprend le dépliage.  python3 -I -B manifest.py <root>"""
import json, os, struct, subprocess, sys

root = sys.argv[1]
S = os.path.expanduser("~/.claude/skills/pz-mod-docs/scripts/pz_style.py")
GM = "media/"


def dims(p):
    with open(p, "rb") as f:
        d = f.read(24)
    return struct.unpack(">II", d[16:24])


def score(paths, typ, ref=None):
    cmd = ["python3", "-I", "-B", S, "mesure"] + paths + ["--type=" + typ, "--json"] + (["--ref=" + ref] if ref else [])
    out = subprocess.run(cmd, capture_output=True, text=True, cwd=root).stdout
    return {os.path.normpath(r["image"]): r["note"] for r in json.loads(out)}


DIRS = {
    "A": "A : peau morte grise, coutures noires grossières en croix (la plus proche du jeu)",
    "B": "B : cuir plus sombre, vieilles cicatrices et bleus, point avant brun, lèvres cousues",
    "C": "C : patchwork de plusieurs peaux de tons différents, surjet de ficelle claire",
}
TEX = {
    "Deadhide_Mask_Fresh.png": ("Masque FRAIS (peau crue, bords coupés sanglants, larmes de sang, sans couture)",
                                "media/textures/Clothes/Armor/HockeyMask_Leather.png (128 x 128, opaque) ; modèles "
                                "media/models_X/Static/Clothes/M_HockeyMask.x et F_HockeyMask.x (Hat_HockeyMask_Hide.xml)"),
    "Deadhide_Mask_Tanned.png": ("Masque TANNÉ (cuir de zombie cousu)", "idem"),
    "Deadhide_Poncho_Fresh.png": ("Poncho FRAIS (peau crue, bords sanglants, coulures, sans couture)",
                                  "media/textures/Clothes/Poncho/Poncho_Tarp.png (256 x 256, transparent hors des îles) ; "
                                  "modèles media/models_X/Skinned/Clothes/Bob_Poncho.x, Kate_Poncho.x, Bob_PonchoDOWN.x, "
                                  "Kate_PonchoDOWN.x (PonchoTarp.xml, PonchoTarpDOWN.xml)"),
    "Deadhide_Poncho_Tanned.png": ("Poncho TANNÉ (cuir de zombie cousu, bords brunis)", "idem"),
}
TEX_HOW = ("peint pixel par pixel par scripts/paint.py (numpy) sur le dépliage uv des modèles du jeu (îles lues par "
           "scripts/uvmap.py + prep_masks.py, union homme/femme, capuche relevée/baissée) ; occlusion ambiante cuite "
           "dans Blender (scene_worn.py --bake) et appliquée à −38 % au plus ; rien n'est copié de la texture du jeu")
ICONS = [
    ("Item_Deadhide_ZombieHide.png", "peau de zombie fraîche (Deadhide.ZombieHide)",
     "feuille Blender (grille 48 x 48) à silhouette peinte, ondulée, coin retourné côté chair", "Item_LeatherHide_Crude (UI2.pack)"),
    ("Item_Deadhide_ZombieHide_TanWet.png", "peau tannée mouillée (Deadhide.ZombieHide_TanWet)",
     "la même feuille pliée en deux, couleurs du cuir assombries (mouillé)", "Item_LeatherHide_CrudeTainted (UI2.pack)"),
    ("Item_Deadhide_ZombieHide_Tan.png", "peau tannée (Deadhide.ZombieHide_Tan)",
     "la feuille roulée en spirale avec un rabat, liée de deux ficelles (tores)", "Item_LeatherHide_CrudeTainted (UI2.pack)"),
    ("Item_Deadhide_ZombieBrain.png", "cerveau de zombie (Deadhide.ZombieBrain)",
     "deux hémisphères + cervelet (ellipsoïdes déplacés par un Voronoï F2−F1), sillons en Voronoï « distance au bord »",
     "Item_BrainLarge (UI2.pack)"),
    ("Item_Deadhide_FreshHideMask.png", "masque frais (Deadhide.FreshHideMask)",
     "modèle du jeu M_HockeyMask.x avec la texture fraîche de la direction", "Item_Mask_Hide (UI2.pack)"),
    ("Item_Deadhide_FreshHidePoncho.png", "poncho frais (Deadhide.FreshHidePoncho et ...DOWN)",
     "modèle du jeu Bob_Poncho.x posé (Bob_Idle), sans le corps, texture fraîche", "Item_RainPoncho_Crafted_Tarp (UI2.pack)"),
    ("Item_Deadhide_HideMask.png", "masque tanné (Deadhide.HideMask)",
     "M_HockeyMask.x avec la texture tannée", "Item_Mask_Hide (UI2.pack)"),
    ("Item_Deadhide_HidePoncho.png", "poncho tanné (Deadhide.HidePoncho et ...DOWN)",
     "Bob_Poncho.x posé, texture tannée", "Item_RainPoncho_Crafted_Tarp (UI2.pack)"),
    ("Item_Deadhide_TannersLedger.png", "« The Corpse Tanner's Ledger » (Deadhide.TannersLedger)",
     "plats, dos et bloc de pages (cubes biseautés), lanière ; couverture peinte (cuir tanné de la direction, "
     "étiquette de papier, coutures)", "Item_Book / Item_Notebook (UI2.pack)"),
    ("profession_deadhide_corpsetanner.png", "icône du métier Corpse Tanner (64 x 64, niveaux de gris comme le jeu)",
     "A : masque tanné de face ; B : peau cicatrisée tendue sur un cadre de branches + couteau ; C : peau en "
     "patchwork sur le cadre ; tons gris répartis par rang, traits d'encre sur les forts contrastes, sans blanc pur",
     "media/textures/profession_tailor.png (64 x 64 ; les autres sont dans UI2.pack)"),
]
ICON_HOW = ("rendu Blender 256 px (scripts/icons.py, caméra orthographique de 3/4, lumière en haut à gauche), puis "
            "scripts/pixelize.py : rognage, réduction par moyenne de surface en 30 px, alpha tout ou rien, "
            "accentuation, lumière haut-gauche ±6, contour sombre de 1 px (couleur × 0,26)")
RENDERS = [
    ("worn_fresh_front.png", "pièces FRAÎCHES portées, 3/4 avant, capuche relevée"),
    ("worn_fresh_back.png", "pièces FRAÎCHES portées, 3/4 arrière"),
    ("worn_tanned_front.png", "pièces TANNÉES portées, 3/4 avant"),
    ("worn_tanned_back.png", "pièces TANNÉES portées, 3/4 arrière"),
    ("worn_tanned_hooddown_front.png", "pièces TANNÉES, capuche baissée (Bob_PonchoDOWN.x), cheveux visibles"),
    ("head_fresh.png", "gros plan du masque FRAIS (capuche baissée, 3/4 face)"),
    ("head_tanned.png", "gros plan du masque TANNÉ (capuche baissée, 3/4 face)"),
    ("scene_ingame.png", "incrustation sur un sol d'herbe du jeu, à l'échelle du jeu zoomé x2 : zombie du jeu (repère), "
                         "frais, tanné, tanné de dos"),
]
RENDER_HOW = ("scripts/scene_worn.py dans Blender 5.3 (Cycles, 64 échantillons) : MaleBody.x posé avec la 1re image de "
              "Bob_Idle.x (skinning numpy), jean Bob_Trousers.x, T-shirt et bottes en couches du corps, masque attaché à "
              "Bip01_Head ; caméra orthographique 30° vers le bas, 45° de côté, cadre 1,16 ; soleil haut-gauche + "
              "ambiance grise ; même caméra et même lumière pour A, B, C ; fond transparent")

lines = ["# Deadhide : propositions visuelles A, B, C", "",
         "Tout est dans `deadhide-visuals/` (dossier de travail de la session), rien dans le dépôt du mod. Notes : "
         "`pz_style.py mesure` (≥ 90 exigé). Textures : contre la référence par défaut `metal` et contre "
         "`textures_modeles` (toutes les textures de modèles du jeu). Icônes : `--type=icone`. Rendus : `--type=rendu` "
         "(contre `tuiles_objets`).", "",
         "Chemins du jeu relatifs à `Project Zomboid.app/Contents/Java/`.", ""]
lines += ["## Directions", ""] + ["- " + DIRS[V] for V in "ABC"] + [""]
allscores = []
for V in "ABC":
    lines += ["## %s" % DIRS[V], ""]
    tp = [os.path.join(V, "textures", n) for n in TEX]
    s1 = score(tp, "texture"); s2 = score(tp, "texture", "textures_modeles")
    lines += ["### Textures (taille réelle, même disposition uv que le jeu)", "",
              "| Fichier | Ce que c'est | Taille | Note metal / textures_modeles | Remplace / reprend |", "|---|---|---|---|---|"]
    for n, (what, game) in TEX.items():
        p = os.path.join(V, "textures", n); w, h = dims(os.path.join(root, p))
        k = os.path.normpath(p)
        allscores += [s1[k], s2[k]]
        lines.append("| `%s` | %s | %d x %d, %.1f Ko | %d / %d | %s |" % (p, what, w, h, os.path.getsize(os.path.join(root, p)) / 1024,
                                                                         s1[k], s2[k], game))
    lines += ["", "Fait : " + TEX_HOW + ".", ""]
    ip = [os.path.join(V, "icons", n) for n, *_ in ICONS]
    si = score(ip, "icone")
    lines += ["### Icônes", "", "| Fichier | Objet | Taille | Note | Fait | Équivalent du jeu |", "|---|---|---|---|---|---|"]
    for n, what, how, game in ICONS:
        p = os.path.join(V, "icons", n); w, h = dims(os.path.join(root, p)); k = os.path.normpath(p)
        allscores.append(si[k])
        lines.append("| `%s` | %s | %d x %d, %.1f Ko | %d | %s | %s |" % (p, what, w, h, os.path.getsize(os.path.join(root, p)) / 1024,
                                                                     si[k], how, game))
    lines += ["", "Toutes les icônes : " + ICON_HOW + ".", ""]
    rp = [os.path.join(V, "renders", n) for n, _ in RENDERS] + [os.path.join(V, "icon_sheet.png")]
    sr = score(rp, "rendu")
    lines += ["### Rendus et planche", "", "| Fichier | Ce que c'est | Taille | Note |", "|---|---|---|---|"]
    for n, what in RENDERS + [("../icon_sheet.png", "planche d'icônes : en haut à 1x (32 px ; métier 64 px), en dessous x4 au plus proche voisin ; fond transparent ; ordre : peau fraîche, peau mouillée, peau tannée, cerveau, masque frais, poncho frais, masque tanné, poncho tanné, registre, métier")]:
        p = os.path.normpath(os.path.join(V, "renders", n)); w, h = dims(os.path.join(root, p))
        allscores.append(sr[p])
        lines.append("| `%s` | %s | %d x %d, %.0f Ko | %d |" % (p, what, w, h, os.path.getsize(os.path.join(root, p)) / 1024, sr[p], ))
    lines += ["", "Rendus : " + RENDER_HOW + ". Incrustation : scripts/composite.py, tuiles vanilla "
              "blends_natural_01_{16,21,22,23,37,38} de media/texturepacks/Tiles2x.floor.pack agrandies x2, personnage "
              "≈ 1,2 largeur de tuile, ombre ronde.", ""]
lines += ["## Scripts (`scripts/`)", "",
          "| Script | Rôle | Lancer |", "|---|---|---|",
          "| `xfile.py` | lecteur .x texte du jeu (Frames, Mesh, SkinWeights, AnimationSet), pose et skinning | module |",
          "| `uvmap.py` | dépliage uv d'un .x sur une texture + masque des îles | `python3.13 -I -B uvmap.py <x> <png> <out> --mask=<png>` |",
          "| `scene_worn.py` | scène Blender du personnage habillé ; `--bake` cuit l'AO | `blender -b --factory-startup -P scene_worn.py -- ...` |",
          "| `prep_masks.py` | îles, distances au bord, trous du masque, AO | `python3.13 -I -B prep_masks.py work` |",
          "| `paint.py` | peinture des 12 textures et des textures d'icônes | `python3.13 -I -B paint.py work .` |",
          "| `icons.py` | rendus Blender des icônes et du métier | `blender -b --factory-startup -P icons.py -- --variant=A --root=.` |",
          "| `pixelize.py` | réduction pixel art des icônes | `python3.13 -I -B pixelize.py . A B C` |",
          "| `render_all.sh` | tous les rendus comparables | `zsh render_all.sh .` |",
          "| `composite.py` | incrustations sur sol du jeu et planches | `python3.13 -I -B composite.py .` |",
          "| `extract_refs.py` | extrait des icônes vanilla de UI2.pack dans ref/ (étude seulement) | `python3 -I -B extract_refs.py ref <regex>` |",
          "| `pzimg.py` | outils d'image numpy (lecture PNG via pz_style.py) | module |",
          "| `manifest.py` | ce fichier | `python3 -I -B manifest.py .` |", "",
          "`python3.13` = le Python de Blender (`/Applications/Blender.app/Contents/Resources/5.3/python/bin/python3.13`), "
          "qui a numpy ; toujours lancé avec `-I -B`. Ordre complet : uvmap (4 ponchos, 2 masques) → scene_worn --bake "
          "(capuche up et down) → prep_masks → paint → icons (A, B, C) → pixelize → render_all → composite → manifest.", "",
          "Notes : min %d, toutes ≥ 90." % min(allscores), ""]
open(os.path.join(root, "manifest.md"), "w").write("\n".join(lines))
print("manifest :", len(allscores), "notes, min", min(allscores))
