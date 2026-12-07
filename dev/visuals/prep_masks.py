"""Prépare, pour le peintre, les masques des îles uv des modèles du jeu (union homme / femme, capuche relevée /
baissée), la distance au bord en pixels, et l'occlusion ambiante cuite par Blender (scene_worn.py --bake).
Python de Blender (numpy) : python3.13 -I -B prep_masks.py <work>
Sorties (work/) : prep_poncho.npz, prep_mask.npz."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import pzimg as I

work = sys.argv[1]


def dist_inside(m, maxd=24):
    """Distance (px, 8-voisins approchée) de chaque pixel de l'île à son bord ; 0 hors île."""
    d = np.zeros(m.shape, np.float32)
    cur = m.copy()
    for k in range(1, maxd + 1):
        d[cur] = k
        er = cur.copy()
        er[1:, :] &= cur[:-1, :]; er[:-1, :] &= cur[1:, :]; er[:, 1:] &= cur[:, :-1]; er[:, :-1] &= cur[:, 1:]
        diag = cur.copy()
        diag[1:, 1:] &= cur[:-1, :-1]; diag[:-1, :-1] &= cur[1:, 1:]; diag[1:, :-1] &= cur[:-1, 1:]; diag[:-1, 1:] &= cur[1:, :-1]
        cur = er & diag if k % 2 else er
        if not cur.any():
            break
    return d


def dist_outside(m, maxd=12):
    d = np.full(m.shape, maxd + 1, np.float32); d[m] = 0
    cur = m.copy()
    for k in range(1, maxd + 1):
        dl = cur.copy()
        dl[1:, :] |= cur[:-1, :]; dl[:-1, :] |= cur[1:, :]; dl[:, 1:] |= cur[:, :-1]; dl[:, :-1] |= cur[:, 1:]
        new = dl & ~cur
        d[new] = k
        cur = dl
    return d


def load_mask(p):
    return I.load(p)[..., 3] > 127


# ---------------------------------------------------------------- poncho (256)
pm = np.zeros((256, 256), bool)
for n in ("Bob_Poncho", "Bob_PonchoDOWN", "Kate_Poncho", "Kate_PonchoDOWN"):
    pm |= load_mask(os.path.join(work, "uvmask_%s.png" % n))
ao = (I.load(os.path.join(work, "ao_poncho_up.png"))[..., 0] + I.load(os.path.join(work, "ao_poncho_down.png"))[..., 0]) / 510.0
np.savez_compressed(os.path.join(work, "prep_poncho.npz"), island=pm, din=dist_inside(pm), dout=dist_outside(pm), ao=ao)
print("poncho : îles %.1f %%" % (100 * pm.mean()))

# ---------------------------------------------------------------- masque (128)
mm = load_mask(os.path.join(work, "uvmask_mask_M.png")) | load_mask(os.path.join(work, "uvmask_mask_F.png"))
yy, xx = np.mgrid[0:128, 0:128]
strip = xx < 12                                   # sangles : colonne u 0.02..0.08
plate = mm & ~strip
# trous (yeux, bouche) : pixels non couverts à l'intérieur du disque du visage
free = ~mm
outside = np.zeros_like(free); outside[0, :] = outside[-1, :] = outside[:, 0] = outside[:, -1] = True
outside &= free
while True:                                       # remplissage depuis le bord de l'image
    g = outside.copy()
    g[1:, :] |= outside[:-1, :]; g[:-1, :] |= outside[1:, :]; g[:, 1:] |= outside[:, :-1]; g[:, :-1] |= outside[:, 1:]
    g &= free
    if (g == outside).all():
        break
    outside = g
holes = free & ~outside
ao_m = I.load(os.path.join(work, "ao_mask.png"))[..., 0] / 255.0
np.savez_compressed(os.path.join(work, "prep_mask.npz"), island=mm, plate=plate, strip=strip & mm, holes=holes,
                    din=dist_inside(mm), dplate=dist_inside(plate), dhole=dist_outside(holes), dout=dist_outside(mm),
                    ao=ao_m)
print("masque : îles %.1f %%, trous %d px" % (100 * mm.mean(), holes.sum()))
