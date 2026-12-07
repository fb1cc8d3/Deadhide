"""Dessine le dépliage uv d'un modèle .x du jeu par-dessus une texture (étude de la disposition, rien n'est copié).
Python de Blender (numpy) :  python3.13 -I -B uvmap.py <modele.x> <texture.png> <sortie.png> [--k=4] [--mask=out_mask.png]
--mask : écrit aussi un masque (taille de la texture) des pixels couverts par les triangles uv (îles)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import pzimg as I
import xfile as X

args = [a for a in sys.argv[1:] if not a.startswith("--")]
opts = dict((a[2:].split("=", 1) + [""])[:2] for a in sys.argv[1:] if a.startswith("--"))
k = int(opts.get("k", 4))
m = X.parse(args[0])["meshes"][0]
tex = I.load(args[1])
H, W = tex.shape[:2]
big = I.nearest(tex, k)
bg = I.canvas(W * k, H * k, (60, 60, 60, 255))
I.over(bg, big, 0, 0)
uv = np.array(m["uv"], np.float32)


def line(img, p, q, col):
    n = int(max(abs(q[0] - p[0]), abs(q[1] - p[1]))) + 1
    xs = np.linspace(p[0], q[0], n).astype(int); ys = np.linspace(p[1], q[1], n).astype(int)
    ok = (xs >= 0) & (xs < img.shape[1]) & (ys >= 0) & (ys < img.shape[0])
    img[ys[ok], xs[ok], :3] = col


mask = np.zeros((H, W), bool)
for f in m["faces"]:
    pts = [(uv[i][0] * W * k, uv[i][1] * H * k) for i in f]
    for a in range(len(pts)):
        line(bg, pts[a], pts[(a + 1) % len(pts)], (0, 255, 255))
    # remplissage du masque (triangles en éventail)
    P = [(uv[i][0] * W, uv[i][1] * H) for i in f]
    for t in range(1, len(P) - 1):
        a, b, c = np.array(P[0]), np.array(P[t]), np.array(P[t + 1])
        x0, x1 = int(max(0, np.floor(min(a[0], b[0], c[0])))), int(min(W - 1, np.ceil(max(a[0], b[0], c[0]))))
        y0, y1 = int(max(0, np.floor(min(a[1], b[1], c[1])))), int(min(H - 1, np.ceil(max(a[1], b[1], c[1]))))
        yy, xx = np.mgrid[y0:y1 + 1, x0:x1 + 1] + 0.5
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-12:
            continue
        l1 = ((b[1] - c[1]) * (xx - c[0]) + (c[0] - b[0]) * (yy - c[1])) / d
        l2 = ((c[1] - a[1]) * (xx - c[0]) + (a[0] - c[0]) * (yy - c[1])) / d
        l3 = 1 - l1 - l2
        e = -0.02
        mask[y0:y1 + 1, x0:x1 + 1] |= (l1 >= e) & (l2 >= e) & (l3 >= e)
I.save(args[2], bg)
print("uv range u %.3f..%.3f v %.3f..%.3f ; coverage %.1f %%" % (uv[:, 0].min(), uv[:, 0].max(), uv[:, 1].min(),
                                                                   uv[:, 1].max(), 100 * mask.mean()))
if "mask" in opts:
    mm = np.zeros((H, W, 4), np.float32); mm[..., :3] = 255; mm[..., 3] = mask * 255
    I.save(opts["mask"], mm)
