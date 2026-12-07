"""Deadhide : incrustations sur un sol du jeu et planches d'icônes. Python de Blender (numpy) :

  python3.13 -I -B composite.py <root>

Sol : tuiles d'herbe vanilla blends_natural_01_{16,21,22,23,37,38} lues dans Tiles2x.floor.pack (étude visuelle
seulement, rien n'est copié dans le mod), agrandies x2 (zoom du jeu), disposées en losanges ; même sol pour A, B, C.
Personnages : rendus Blender de scene_worn.py (même caméra), même échelle (un personnage ≈ 1,2 largeur de tuile,
style-pz.md § 7), ombre ronde au sol. De gauche à droite : zombie du jeu (repère), peau fraîche, peau tannée,
peau tannée vue de dos.
Sorties : <V>/renders/scene_ingame.png ; <V>/icon_sheet.png (icônes à 1x en haut, puis x4 au plus proche voisin)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import pzimg as I
import pz_style as P
from pixelize import box_matrix

root = sys.argv[1]
TILES = ["blends_natural_01_%d" % i for i in (16, 21, 22, 23, 37, 38)]


def load_tiles():
    pages = P.read_pack(os.path.join(P.GAME_MEDIA, "texturepacks", "Tiles2x.floor.pack"))
    out = {}
    for name, ents, png in pages:
        hits = [(e, v) for e, v in ents if e in TILES]
        if not hits:
            continue
        pw, ph, rgba = P.read_png(png)
        for e, v in hits:
            x, y, w, h = v[:4]
            _, _, sub = P.crop(pw, ph, rgba, x, y, x + w, y + h)
            out[e] = np.frombuffer(bytes(sub), np.uint8).reshape(h, w, 4).astype(np.float32)
    return out


def resize(img, oh, ow):
    h, w = img.shape[:2]
    Ry, Rx = box_matrix(h, oh), box_matrix(w, ow)
    a = img[..., 3] / 255.0
    out = np.zeros((oh, ow, 4), np.float32); A = Ry @ a @ Rx.T
    for c in range(3):
        out[..., c] = (Ry @ (img[..., c] * a) @ Rx.T) / np.maximum(A, 1e-4)
    out[..., 3] = A * 255
    return out


def ground(W, H, tiles, seed=7):
    g = I.canvas(W, H, (52, 60, 38, 255))
    r = np.random.default_rng(seed)
    keys = sorted(tiles)
    weights = np.array([3, 3, 3, 3, 1, 1], np.float32); weights /= weights.sum()
    tw, th = 252, 128                                   # tuile 126 x 64 agrandie x2
    for j in range(-2, H // (th // 2) + 3):
        for i in range(-2, W // tw + 3):
            x = i * tw + (tw // 2 if j % 2 else 0) - tw // 2
            y = j * (th // 2) - th // 2
            t = tiles[keys[r.choice(len(keys), p=weights)]]
            I.over(g, I.nearest(t, 2), x, y)
    return g


def shadow(img, cx, cy, rx, ry):
    yy, xx = np.mgrid[0:img.shape[0], 0:img.shape[1]].astype(np.float32)
    d = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2
    a = np.clip(1 - d, 0, 1) ** 0.7 * 0.38
    img[..., :3] *= (1 - a)[..., None]


def bbox(a):
    ys, xs = np.nonzero(a[..., 3] > 10)
    return ys.min(), ys.max(), xs.min(), xs.max()


tiles = load_tiles()
zom = I.load(os.path.join(root, "work", "ref_renders", "zombie_front.png"))
y0, y1, _, _ = bbox(zom)
k = 300.0 / (y1 - y0 + 1)                               # même facteur pour tous les rendus (même caméra)
for V in "ABC":
    W, H = 1200, 520
    g = ground(W, H, tiles)
    figs = [zom] + [I.load(os.path.join(root, V, "renders", n + ".png"))
                    for n in ("worn_fresh_front", "worn_tanned_front", "worn_tanned_back")]
    xs = [170, 470, 770, 1040]
    for f, cx in zip(figs, xs):
        sm = resize(f, int(round(f.shape[0] * k)), int(round(f.shape[1] * k)))
        a0, a1, b0, b1 = bbox(sm)
        foot = 440
        shadow(g, cx, foot - 4, 70, 26)
        I.over(g, sm, int(cx - (b0 + b1) / 2), int(foot - a1))
    g[..., 3] = 255
    I.save(os.path.join(root, V, "renders", "scene_ingame.png"), g)

    # planche d'icônes
    names = ["ZombieHide", "ZombieHide_TanWet", "ZombieHide_Tan", "ZombieBrain", "FreshHideMask", "FreshHidePoncho",
             "HideMask", "HidePoncho", "TannersLedger"]
    ic = [I.load(os.path.join(root, V, "icons", "Item_Deadhide_%s.png" % n)) for n in names]
    prof = I.load(os.path.join(root, V, "icons", "profession_deadhide_corpsetanner.png"))
    pad = 12
    Wc = pad + len(ic) * (128 + pad) + 256 + pad
    Hc = pad + 64 + pad + 256 + pad
    c = I.canvas(Wc, Hc, (0, 0, 0, 0))                   # fond transparent : la page choisit le sien
    x = pad
    for t in ic:                                         # 1x
        I.over(c, t, x + 48, pad + 16); x += 128 + pad
    I.over(c, prof, x + 96, pad)
    x = pad
    for t in ic:                                         # x4
        I.over(c, I.nearest(t, 4), x, pad + 64 + pad + 64); x += 128 + pad
    I.over(c, I.nearest(prof, 4), x, pad + 64 + pad)
    I.save(os.path.join(root, V, "icon_sheet.png"), c)
    print("planches", V)
