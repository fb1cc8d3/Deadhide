"""Deadhide : rendu Blender d'une icône -> icône pixel art du jeu (style-pz.md § 6).
Python de Blender (numpy) :  python3.13 -I -B pixelize.py <root> <V>...

Étapes : rognage sur l'alpha ; réduction par moyenne de surface (couleurs prémultipliées) pour tenir dans 30 x 30
(métier : 60 x 60) ; alpha tout ou rien (seuil 50 %) ; accentuation douce ; lumière haut-gauche (+6 / −6 niveaux) ;
contour sombre de 1 px autour de la silhouette (couleur du voisin × 0,26, jamais noir pur) ; centrage dans 32 x 32
(métier : 64 x 64). Métier : niveaux de gris comme les icônes de métier du jeu, mais sans blanc pur (≤ 222).
Entrées : work/icons_raw/<V>_<nom>.png ; sorties : <V>/icons/Item_Deadhide_<nom>.png et
<V>/icons/profession_deadhide_corpsetanner.png."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import pzimg as I


def box_matrix(n_in, n_out):
    """Matrice de moyenne de surface (n_out x n_in)."""
    M = np.zeros((n_out, n_in), np.float32)
    s = n_in / n_out
    for o in range(n_out):
        a, b = o * s, (o + 1) * s
        for i in range(int(np.floor(a)), int(np.ceil(b))):
            w = min(b, i + 1) - max(a, i)
            if w > 0 and i < n_in:
                M[o, i] = w
        M[o] /= M[o].sum()
    return M


def reduce(img, fit):
    a = img[..., 3] / 255.0
    ys, xs = np.nonzero(a > 0.02)
    img = img[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    h, w = img.shape[:2]
    k = fit / max(h, w)
    oh, ow = max(1, int(round(h * k))), max(1, int(round(w * k)))
    Ry, Rx = box_matrix(h, oh), box_matrix(w, ow)
    a = img[..., 3] / 255.0
    pre = img[..., :3] * a[..., None]
    out = np.zeros((oh, ow, 4), np.float32)
    A = Ry @ a @ Rx.T
    for c in range(3):
        out[..., c] = (Ry @ pre[..., c] @ Rx.T) / np.maximum(A, 1e-4)
    out[..., 3] = A * 255
    return out


def cleanup(small, size, grey=False, sharpen=0.55, seed=0):
    h, w = small.shape[:2]
    can = np.zeros((size, size, 4), np.float32)
    y0, x0 = (size - h) // 2, (size - w) // 2
    can[y0:y0 + h, x0:x0 + w] = small
    op = can[..., 3] > 127
    rgb = can[..., :3]
    # accentuation (dans la silhouette seulement)
    bl = rgb.copy(); cnt = np.ones((size, size, 1), np.float32)
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        sh = np.roll(np.roll(rgb, dy, 0), dx, 1); so = np.roll(np.roll(op, dy, 0), dx, 1)
        bl += sh * so[..., None]; cnt += so[..., None]
    bl /= cnt
    rgb = rgb + sharpen * (rgb - bl)
    # lumière peinte en haut à gauche
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    rgb += (6 - 12 * (xx + yy) / (2 * size))[..., None]
    # grain fin ±3
    rgb += np.random.default_rng(seed).normal(0, 2.0, (size, size))[..., None]
    if grey:
        # tons répartis par rang (les gris de l'objet restent lisibles), sans blanc pur ni noir pur
        L = I.lum(rgb)
        vals = np.sort(L[op])
        rank = np.searchsorted(vals, L) / max(1, len(vals) - 1)
        L = 30 + (rank ** 0.8) * (222 - 30)
        # encre : le côté sombre d'un fort contraste devient un trait (dessin au trait des icônes de métier)
        Lp = np.pad(L, 1, mode="edge"); opp = np.pad(op, 1)
        ink = np.zeros_like(op)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nb = Lp[1 + dy:1 + dy + size, 1 + dx:1 + dx + size]
            nbo = opp[1 + dy:1 + dy + size, 1 + dx:1 + dx + size]
            ink |= op & nbo & (nb - L > 70)
        L = np.where(ink, np.minimum(L, 40), L)
        rgb = np.repeat(np.clip(L, 30, 222)[..., None], 3, 2)
    # contour : pixels transparents qui touchent la silhouette (4 voisins)
    ring = np.zeros_like(op); src = np.zeros_like(rgb); n = np.zeros((size, size), np.float32)
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        so = np.roll(np.roll(op, dy, 0), dx, 1); sc = np.roll(np.roll(rgb, dy, 0), dx, 1)
        ring |= so; src += sc * so[..., None]; n += so
    ring &= ~op
    col = src / np.maximum(n, 1)[..., None] * 0.26
    col = np.maximum(col, 14)
    if grey:
        col = np.full_like(col, 22)
    out = np.zeros((size, size, 4), np.float32)
    out[..., :3] = np.where(op[..., None], rgb, np.where(ring[..., None], col, 0))
    out[..., 3] = np.where(op | ring, 255, 0)
    out[..., :3] = np.clip(out[..., :3], 0, 232)
    return out


NAMES = ["ZombieHide", "ZombieHide_TanWet", "ZombieHide_Tan", "ZombieBrain", "FreshHideMask", "FreshHidePoncho",
         "HideMask", "HidePoncho", "TannersLedger"]
FIT = {"ZombieHide": 30, "ZombieHide_TanWet": 30, "ZombieHide_Tan": 30, "ZombieBrain": 28, "FreshHideMask": 29,
       "FreshHidePoncho": 30, "HideMask": 29, "HidePoncho": 30, "TannersLedger": 29}

if __name__ == "__main__":
    root = sys.argv[1]
    for V in sys.argv[2:]:
        od = os.path.join(root, V, "icons"); os.makedirs(od, exist_ok=True)
        for k, n in enumerate(NAMES):
            raw = I.load(os.path.join(root, "work", "icons_raw", "%s_%s.png" % (V, n)))
            I.save(os.path.join(od, "Item_Deadhide_%s.png" % n), cleanup(reduce(raw, FIT[n]), 32, seed=k))
        raw = I.load(os.path.join(root, "work", "icons_raw", "%s_profession.png" % V))
        I.save(os.path.join(od, "profession_deadhide_corpsetanner.png"),
               cleanup(reduce(raw, 58), 64, grey=True, sharpen=0.8, seed=99))
        print("icônes", V)
