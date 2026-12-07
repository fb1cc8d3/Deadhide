"""Deadhide (images de publication) : écrit les scènes Blender (JSON pour figures.py) de toutes les versions et les
rend sans fenêtre.

  python3 -I -B scenes.py <dossier deadhide-publish> [nom...]      (sans nom : toutes les scènes)

Placement des personnages en coordonnées d'écran de la grille du jeu : u = y - x (vers la droite), v = x + y (vers
le bas) ; une case fait 2 x (u) sur 1 x (v) à l'écran, comme les tuiles du jeu. Sorties : work/renders/<nom>.png."""
import json, os, subprocess, sys

ROOT = os.path.abspath(sys.argv[1])
ONLY = set(sys.argv[2:])
A = os.path.join(os.path.dirname(ROOT), "deadhide-visuals", "A", "textures")
MASK_T, PONCHO_T = os.path.join(A, "Deadhide_Mask_Tanned.png"), os.path.join(A, "Deadhide_Poncho_Tanned.png")
MASK_F, PONCHO_F = os.path.join(A, "Deadhide_Mask_Fresh.png"), os.path.join(A, "Deadhide_Poncho_Fresh.png")
OUT = os.path.join(ROOT, "work", "renders")
os.makedirs(OUT, exist_ok=True)


def at(u, v):
    return {"x": (v - u) / 2.0, "y": (u + v) / 2.0}


def zombie(u, v, face, anim="Zombie/Zombie_Walk.x", key=5, **kw):
    d = {"kind": "zombie", "face": face, "anim": anim, "key": key}
    d.update(at(u, v)); d.update(kw)
    return d


def wearer(u, v, face, fresh=False, anim="Bob/Bob_Idle.x", key=0, **kw):
    d = {"kind": "wearer", "face": face, "anim": anim, "key": key,
         "mask": MASK_F if fresh else MASK_T, "poncho": PONCHO_F if fresh else PONCHO_T}
    d.update(at(u, v)); d.update(kw)
    return d


# tenues de zombies (textures du jeu : peau, T-shirt teint, pantalon, cheveux)
Z = [dict(skin="M_ZedBody01_level2", shirt="Tshirt_White", shirt_tint=[0.50, 0.50, 0.47], trousers="TrousersMesh_Denim",
          hair="Bob_Hair_Grungey", hair_col=[0.30, 0.24, 0.20]),
     dict(skin="M_ZedBody02_level2", shirt="TShirt_ArmyGreen", shirt_tint=[1, 1, 1], trousers="TrousersMesh_DenimBlack",
          hair="Bob_Hair_CrewCut", hair_col=[0.55, 0.45, 0.32]),
     dict(skin="M_ZedBody03_level3", shirt="Tshirt_White", shirt_tint=[0.62, 0.52, 0.42], trousers="TrousersMesh_DenimLight",
          hair="Bob_Hair_Baldspot", hair_col=[0.35, 0.33, 0.31]),
     dict(skin="M_ZedBody04_level2", shirt="Tshirt_White", shirt_tint=[0.40, 0.42, 0.50], trousers="TrousersMesh_Black",
          hair="Bob_Hair_FlatTop", hair_col=[0.22, 0.18, 0.15]),
     dict(skin="M_ZedBody01_level3", shirt="Tshirt_White", shirt_tint=[0.55, 0.30, 0.26], trousers="TrousersMesh_Denim",
          hair="Bob_Hair_Fabian", hair_col=[0.45, 0.36, 0.25])]

S = {}
# --- 1 : bannière, la scène du jeu (1280 x 400, case de 192 px = tuiles 2x agrandies 1,5 fois)
S["s1_banner"] = {"size": [1280, 400], "samples": 96, "light": "game", "shadow_catcher": True,
                  "camera": {"type": "iso", "ppu": 251.4, "target": [0, 0, 0]},
                  "figures": [
                      wearer(3.0, 3.25, 180),                                                     # le tanneur, de dos
                      zombie(2.0, 1.9, 0, "Zombie/Zombie_Idle.x", 0, **Z[0]),                     # il hésite
                      wearer(5.5, 2.3, -90, fresh=True, anim="Bob/Bob_Walk.x", key=6),            # peau fraîche
                      zombie(0.3, 1.2, -90, "Zombie/Zombie_Walk.x", 5, **Z[1]),
                      zombie(4.2, 1.05, 0, "Zombie/Zombie_Walk3.x", 10, **Z[2]),
                      zombie(6.45, 3.75, 180, "Zombie/Zombie_Walk2.x", 3, **Z[3]),
                      zombie(1.0, 3.55, 30, "Zombie/Zombie_Idle_FloorOnBack.x", 0, lie=True, **Z[4]),
                  ]}
# --- 1 : carré 512 (même scène, plus près)
S["s1_square"] = {"size": [512, 512], "samples": 96, "light": "game", "shadow_catcher": True,
                  "camera": {"type": "iso", "ppu": 270.0, "target": [0, 0, 0]},
                  "figures": [
                      zombie(-0.83, 2.76, 0, "Zombie/Zombie_Idle.x", 0, **Z[0]),
                      wearer(0.43, 4.25, 180),
                      wearer(1.75, 2.85, -60, fresh=True, anim="Bob/Bob_Walk.x", key=6),
                      zombie(-1.6, 4.35, 30, "Zombie/Zombie_Idle_FloorOnBack.x", 0, lie=True, **Z[4]),
                  ]}
# --- 1 : icône (tête du tanneur, capuche relevée, 3/4 face, caméra du jeu)
S["s1_icon"] = {"size": [512, 512], "samples": 96, "light": "game", "shadow_catcher": False,
                "camera": {"type": "iso", "ppu": 1750.0, "target": [0, 0, 0.865], "az": 135, "el": 18},
                "figures": [wearer(0, 0, -38)]}

# --- 2 : croquis du registre (traits Freestyle, textures en gris, fond blanc)
S["s2_sketch_tanned"] = {"size": [700, 900], "samples": 24, "light": "sketch", "shadow_catcher": False, "grey": True,
                         "world": [1, 1, 1], "freestyle": True, "line": 2.2, "crease": 130,
                         "camera": {"type": "iso", "ppu": 820.0, "target": [0, 0, 0.5], "az": 135, "el": 12},
                         "figures": [wearer(0, 0, -20)]}
S["s2_sketch_head"] = {"size": [700, 700], "samples": 24, "light": "sketch", "shadow_catcher": False, "grey": True,
                       "world": [1, 1, 1], "freestyle": True, "line": 2.4, "crease": 125,
                       "camera": {"type": "iso", "ppu": 2300.0, "target": [0, 0, 0.86], "az": 135, "el": 6},
                       "figures": [wearer(0, 0, -45, hood="down", hair="Bob_Hair_CrewCut")]}
S["s2_sketch_zombie"] = {"size": [700, 900], "samples": 24, "light": "sketch", "shadow_catcher": False, "grey": True,
                         "world": [1, 1, 1], "freestyle": True, "line": 2.2, "crease": 130,
                         "camera": {"type": "iso", "ppu": 820.0, "target": [0, 0, 0.5], "az": 135, "el": 12},
                         "figures": [zombie(0, 0, -70, "Zombie/Zombie_Idle.x", 0, **Z[0])]}

# --- 3 : jaquette VHS (perspective, lampe torche par en dessous, contre-jour froid ; le tanneur et les zombies en
# deux rendus de même caméra, pour glisser la brume entre eux dans v3.swift)
FG_LIGHTS = [
    {"type": "area", "name": "torch", "loc": [-0.32, 0.42, 0.50], "look": [0, 0, 0.88], "energy": 5.0, "size": 0.10,
     "color": [1.0, 0.80, 0.58]},
    {"type": "area", "name": "rim", "loc": [0.45, -0.55, 1.25], "look": [0, 0, 0.86], "energy": 22.0, "size": 0.4,
     "color": [0.62, 0.72, 0.95]},
    {"type": "area", "name": "rim2", "loc": [-0.5, -0.45, 1.10], "look": [0, 0, 0.82], "energy": 9.0, "size": 0.4,
     "color": [0.62, 0.70, 0.90]},
]
BG_LIGHTS = [
    {"type": "area", "name": "back", "loc": [0.0, -4.5, 2.0], "look": [0, -1.5, 0.7], "energy": 160.0, "size": 3.0,
     "color": [0.58, 0.66, 0.85]},
    {"type": "area", "name": "fill", "loc": [-0.3, 0.6, 0.5], "look": [0, -1.2, 0.8], "energy": 2.5, "size": 0.3,
     "color": [1.0, 0.80, 0.58]},
]
T = 0.54
def zt(wx, wy, face, anim, key, outfit):      # zombie placé en unités du modèle (converties en cases)
    d = zombie(0, 0, face, anim, key, **outfit); d["x"] = wx / T; d["y"] = wy / T
    return d
HORDE = [zt(-0.55, -0.70, -12, "Zombie/Zombie_Idle.x", 0, Z[0]),          # celui qui hésite, juste derrière
         zt(0.62, -1.00, 14, "Zombie/Zombie_Turn00_Alerted.x", 0, Z[1]),
         zt(-1.15, -1.90, -18, "Zombie/Zombie_Walk2.x", 8, Z[3]),
         zt(1.25, -2.30, 20, "Zombie/Zombie_Walk3.x", 10, Z[2]),
         zt(0.15, -3.00, 0, "Zombie/Zombie_Walk.x", 5, Z[4])]
# le tanneur : légère contre-plongée ; la horde : caméra à hauteur des têtes (les deux rendus se superposent dans v3.swift)
CAM_B = {"type": "persp", "loc": [0.12, 0.98, 0.72], "look": [0.03, 0.0, 0.84], "lens": 42, "dof": 1.0, "fstop": 2.0}
CAM_BB = {"type": "persp", "loc": [0.0, 1.0, 0.88], "look": [0.0, 0.0, 0.84], "lens": 40, "dof": 1.0, "fstop": 2.0}
CAM_S = {"type": "persp", "loc": [0.05, 0.80, 0.72], "look": [0.0, 0.0, 0.80], "lens": 44, "dof": 0.82, "fstop": 2.0}
CAM_SB = {"type": "persp", "loc": [0.0, 1.0, 0.88], "look": [0.0, 0.0, 0.84], "lens": 40, "dof": 0.9, "fstop": 2.0}
for nm, cam, camb, size in (("banner", CAM_B, CAM_BB, [1440, 800]), ("square", CAM_S, CAM_SB, [1024, 1024])):
    S["s3_fg_" + nm] = {"size": size, "samples": 128, "light": "vhs", "shadow_catcher": False, "lights": FG_LIGHTS,
                        "ambient": [0.010, 0.010, 0.013], "camera": cam, "figures": [wearer(0, 0, -8)]}
    S["s3_bg_" + nm] = {"size": size, "samples": 96, "light": "vhs", "shadow_catcher": False, "lights": BG_LIGHTS,
                        "ambient": [0.008, 0.008, 0.011], "camera": camb, "figures": HORDE}
S["s3_icon"] = {"size": [512, 512], "samples": 128, "light": "vhs", "shadow_catcher": False, "lights": FG_LIGHTS,
                "ambient": [0.010, 0.010, 0.013],
                "camera": {"type": "persp", "loc": [0.05, 0.62, 0.84], "look": [0.0, 0.0, 0.875], "lens": 62},
                "figures": [wearer(0, 0, -6)]}

for name, sc in S.items():
    if ONLY and name not in ONLY:
        continue
    sc["out"] = os.path.join(OUT, name + ".png")
    path = os.path.join(ROOT, "work", name + ".json")
    json.dump(sc, open(path, "w"), indent=1)
    r = subprocess.run(["blender", "-b", "--factory-startup", "-P", os.path.join(ROOT, "scripts", "figures.py"), "--", path],
                       capture_output=True, text=True)
    ok = "RENDU" in r.stdout
    print(name, "ok" if ok else "ÉCHEC\n" + r.stdout[-1500:] + r.stderr[-1500:])
