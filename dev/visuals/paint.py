"""Deadhide : peinture des textures (masque 128 x 128, poncho 256 x 256) sur le dépliage uv des modèles du jeu,
pour les 3 directions (A, B, C) et les 2 états (frais, tanné). Python de Blender (numpy) :

  python3.13 -I -B paint.py <work> <sortie>

Rien n'est copié de la texture du jeu : on lit seulement où sont les îles uv (prep_masks.py) et l'occlusion ambiante
cuite par Blender (scene_worn.py --bake). Chaque pixel est peint ici : couleur de base dans une palette sourde,
taches à moyenne échelle, veines, bleus, grain ±5, plis, bords (coupe crue et sang pour le frais ; bord bruni et
coutures pour le tanné), AO (−25 à −38 % dans les creux). Règles : style-pz.md § 5.
Sorties : <sortie>/<V>/textures/Deadhide_{Mask,Poncho}_{Fresh,Tanned}.png et work/swatch_<V>_<état>.png
(pièce carrée de la matière, pour les icônes)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import pzimg as I

H = I.hexrgb

# ======================================================================================= palettes
PAL = {
    # A : peau morte grise, coutures noires grossières (la plus proche du jeu)
    ("A", "fresh"): dict(base=H("#a3a28e"), base2=H("#8c8d7b"), vein=H("#7b6f80"), bruise=H("#857b80"),
                         light=H("#b1b29f"), flesh=H("#8a4a43"), blood=H("#5a221c"), clot=H("#3d1a16"),
                         dark=H("#4f4d43")),
    ("A", "tanned"): dict(base=H("#7d7264"), base2=H("#6b6255"), vein=H("#5e554b"), bruise=H("#6a5f57"),
                          light=H("#91877a"), edge=H("#544a40"), thread=H("#1e1b19"), thread_hi=H("#3b3733"),
                          dark=H("#3f3831")),
    # B : cuir plus sombre, vieilles cicatrices, bleus
    ("B", "fresh"): dict(base=H("#7c7a67"), base2=H("#666553"), vein=H("#5a5263"), bruise=H("#655463"),
                         bruise2=H("#878253"), light=H("#97957f"), flesh=H("#7c3d36"), blood=H("#521f19"),
                         clot=H("#371713"), scar=H("#b0a790"), scar_dk=H("#5c584b"), dark=H("#45433a")),
    ("B", "tanned"): dict(base=H("#614f3f"), base2=H("#4f4134"), vein=H("#43382f"), bruise=H("#4d3b3e"),
                          bruise2=H("#665c42"), light=H("#7a6854"), edge=H("#3c3129"), scar=H("#86735c"),
                          scar_dk=H("#352b24"), thread=H("#2a1d13"), thread_hi=H("#5a4632"), dark=H("#2f2721")),
    # C : patchwork de plusieurs peaux de tons différents
    ("C", "fresh"): dict(tones=[H("#afaa93"), H("#919480"), H("#a2997a"), H("#8b8282"), H("#9b9d8c")],
                         vein=H("#776c7c"), bruise=H("#827880"), light=H("#b3b09d"), flesh=H("#874741"),
                         blood=H("#57211b"), clot=H("#3b1915"), tattoo=H("#5d6670"), dark=H("#4b4940")),
    ("C", "tanned"): dict(tones=[H("#887b67"), H("#6e6455"), H("#968466"), H("#5f544a"), H("#7b786a")],
                          vein=H("#554c43"), bruise=H("#5e544e"), light=H("#988a76"), edge=H("#4c4339"),
                          thread=H("#968869"), thread_hi=H("#aea084"), thread_sh=H("#352e27"), tattoo=H("#4d545a"),
                          dark=H("#383129")),
}
PAL[("B", "fresh")]["bruise_k"] = 2.0
PAL[("B", "tanned")]["bruise_k"] = 1.8
# état « mouillé » (peau tannée encore humide) : seulement pour l'icône
for V in "ABC":
    t = dict(PAL[(V, "tanned")])
    for k in list(t):
        if k == "tones":
            t[k] = [c * 0.80 + np.array([2, 0, -3]) for c in t[k]]
        elif k not in ("thread", "thread_hi", "thread_sh", "bruise_k"):
            t[k] = t[k] * 0.80 + np.array([2, 0, -3])
    PAL[(V, "wet")] = t


# ======================================================================================= bruit
def noise2(h, w, cx, cy, seed, octaves=3):
    """Bruit de valeur anisotrope (cellules cx x cy px), 0..1."""
    r = np.random.default_rng(seed)
    out = np.zeros((h, w), np.float32); amp = 1.0; tot = 0.0
    for o in range(octaves):
        ex, ey = max(1.0, cx / 2 ** o), max(1.0, cy / 2 ** o)
        gh, gw = int(h / ey) + 3, int(w / ex) + 3
        g = r.random((gh, gw)).astype(np.float32)
        yy = np.arange(h) / ey; xx = np.arange(w) / ex
        y0 = np.floor(yy).astype(int); x0 = np.floor(xx).astype(int)
        fy = (yy - y0)[:, None]; fx = (xx - x0)[None, :]
        fy = fy * fy * (3 - 2 * fy); fx = fx * fx * (3 - 2 * fx)
        a = g[y0][:, x0]; b = g[y0][:, x0 + 1]; c = g[y0 + 1][:, x0]; d = g[y0 + 1][:, x0 + 1]
        out += ((a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy) * amp
        tot += amp; amp *= 0.5
    return out / tot


def ridge(n):
    return 1.0 - np.abs(2.0 * n - 1.0)


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0 + 1e-9), 0, 1)
    return t * t * (3 - 2 * t)


def voronoi(h, w, cell, seed):
    """Distance au point le plus proche et au second (cellules de ~cell px) : grain de cuir, pièces."""
    r = np.random.default_rng(seed)
    n = max(4, int(h * w / (cell * cell)))
    pts = r.random((n, 2)) * [h, w]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d1 = np.full((h, w), 1e9, np.float32); d2 = np.full((h, w), 1e9, np.float32); idx = np.zeros((h, w), int)
    for k, (py, px) in enumerate(pts):
        d = np.hypot(yy - py, xx - px)
        closer = d < d1
        d2 = np.where(closer, d1, np.minimum(d2, d))
        idx = np.where(closer, k, idx)
        d1 = np.where(closer, d, d1)
    return d1, d2, idx


def mix(img, col, t):
    t = np.clip(t, 0, 1)[..., None]
    return img * (1 - t) + col * t


# ======================================================================================= dessin
def put(img, y, x, col, a=1.0, region=None):
    y = int(round(y)); x = int(round(x))
    if 0 <= y < img.shape[0] and 0 <= x < img.shape[1] and (region is None or region[y, x]):
        img[y, x] = img[y, x] * (1 - a) + col * a


def line(img, p, q, col, a=1.0, region=None):
    n = int(max(abs(q[0] - p[0]), abs(q[1] - p[1]))) + 1
    for t in np.linspace(0, 1, n + 1):
        put(img, p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t, col, a, region)


def grad(d):
    gy = np.zeros_like(d); gx = np.zeros_like(d)
    gy[1:-1] = (d[2:] - d[:-2]) / 2; gx[:, 1:-1] = (d[:, 2:] - d[:, :-2]) / 2
    return gy, gx


def spaced_points(cand, spacing, seed):
    """Points espacés d'au moins `spacing` px parmi les pixels candidats (tirage reproductible)."""
    ys, xs = np.nonzero(cand)
    order = np.random.default_rng(seed).permutation(len(ys))
    taken = []
    occ = {}
    cs = max(1, int(spacing))
    for i in order:
        y, x = ys[i], xs[i]
        cy, cx = y // cs, x // cs
        ok = True
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                for (ty, tx) in occ.get((cy + dy, cx + dx), ()):
                    if (ty - y) ** 2 + (tx - x) ** 2 < spacing * spacing:
                        ok = False; break
                if not ok:
                    break
            if not ok:
                break
        if ok:
            taken.append((y, x)); occ.setdefault((cy, cx), []).append((y, x))
    return taken


def stitches(img, d, band, spacing, style, P, seed, region):
    """Coutures le long d'un contour de la carte de distance d (px du bord) : x (croix), dash (point avant),
    bar (surjet qui passe par-dessus le bord)."""
    gy, gx = grad(d)
    pts = spaced_points((d >= band[0]) & (d <= band[1]) & region, spacing, seed)
    r = np.random.default_rng(seed + 1)
    th, hi, sh = P["thread"], P.get("thread_hi", P["thread"]), P.get("thread_sh", P["dark"])
    for (y, x) in pts:
        ny, nx = gy[y, x], gx[y, x]
        n = np.hypot(ny, nx)
        if n < 1e-3:
            continue
        ny, nx = ny / n, nx / n                       # vers l'intérieur
        ty, tx = -nx, ny                              # le long du bord
        j = r.uniform(-0.35, 0.35)
        if style == "x":
            s = 1.6
            line(img, (y + (ty + ny) * s, x + (tx + nx) * s), (y - (ty + ny) * s, x - (tx + nx) * s), th, 1.0, region)
            line(img, (y + (ty - ny) * s, x + (tx - nx) * s), (y - (ty - ny) * s, x - (tx - nx) * s), th, 1.0, region)
            put(img, y - 1, x - 1, hi, 0.5, region)
        elif style == "dash":
            s = 1.3
            line(img, (y - ty * s + j, x - tx * s), (y + ty * s, x + tx * s + j), th, 1.0, region)
            put(img, y - ty * s - ny, x - tx * s - nx, hi, 0.35, region)
        elif style == "bar":
            a0, a1 = -1.6, 1.8
            # ombre du fil puis fil clair (fil de tendon / ficelle)
            line(img, (y + ny * a0 + ty + 0.5, x + nx * a0 + tx + 0.5), (y + ny * a1 + ty + 0.5, x + nx * a1 + tx + 0.5), sh, 0.7, region)
            line(img, (y + ny * a0, x + nx * a0), (y + ny * a1, x + nx * a1), th, 1.0, region)
            put(img, y + ny * a0, x + nx * a0, hi, 0.6, region)
    return len(pts)


def drips(img, din, island, P, seed, n_spacing=11, maxlen=9):
    """Coulures de sang qui partent du bord vers l'intérieur (vers le bas de la texture)."""
    gy, gx = grad(din)
    pts = spaced_points((din >= 1) & (din <= 2) & island & (gy > 0.35), n_spacing, seed)
    r = np.random.default_rng(seed + 7)
    for (y, x) in pts:
        if r.random() < 0.45:
            continue
        L = int(r.integers(3, maxlen))
        put(img, y - 1, x, P["clot"], 0.7, island); put(img, y - 1, x + 1, P["blood"], 0.6, island)
        put(img, y, x + 1, P["blood"], 0.6, island); put(img, y, x - 1, P["blood"], 0.4, island)
        for k in range(L):
            a = 0.75 * (1 - 0.6 * k / L)
            put(img, y + k, x, P["blood"], a, island)
        put(img, y + L, x, P["clot"], 0.5, island)


# ======================================================================================= peau
def skin_base(h, w, P, seed, state, tones=None, patch_idx=None):
    """Couleur de base de la peau morte (fraîche) ou du cuir de zombie (tanné)."""
    lo = noise2(h, w, h / 3, h / 3, seed, 3)
    mid = noise2(h, w, h / 14, h / 14, seed + 1, 2)
    if tones is not None:
        img = np.zeros((h, w, 3), np.float32)
        for k, c in enumerate(tones):
            img[patch_idx % len(tones) == k] = c
        img = img * (0.94 + 0.12 * lo[..., None])
    else:
        img = mix(np.broadcast_to(P["base"], (h, w, 3)).copy(), P["base2"], smooth(0.35, 0.75, lo))
    img = img * (0.95 + 0.10 * mid[..., None])
    # veines (frais : violacées, nettes ; tanné : à peine visibles)
    vn = ridge(noise2(h, w, h / 7, h / 7, seed + 2, 3))
    vmask = smooth(0.45, 0.7, noise2(h, w, h / 4, h / 4, seed + 3, 2))
    vk = 0.55 if state == "fresh" else 0.25
    img = mix(img, P["vein"], smooth(0.90, 0.985, vn) * vmask * vk)
    # bleus / lividités : grandes taches douces
    bl = noise2(h, w, h / 6, h / 6, seed + 4, 3)
    bk = P.get("bruise_k", 1.0)
    img = mix(img, P["bruise"], smooth(0.62, 0.85, bl) * (0.55 if state == "fresh" else 0.35) * bk)
    if "bruise2" in P:
        b2 = noise2(h, w, h / 8, h / 8, seed + 5, 2)
        img = mix(img, P["bruise2"], smooth(0.66, 0.86, b2) * 0.55)
    # grain de cuir (tanné) : réseau de rides fines
    if state != "fresh":
        d1, d2, _ = voronoi(h, w, max(4, h // 40), seed + 6)
        crack = smooth(1.6, 0.2, d2 - d1)
        img = img * (1 - 0.13 * crack[..., None])
        # plus clair sur les bosses (vieux cuir lustré)
        img = mix(img, P["light"], smooth(0.62, 0.9, noise2(h, w, h / 20, h / 20, seed + 8, 2)) * 0.30)
    else:
        # reflets humides doux (pas de blanc) et pores
        wet = smooth(0.70, 0.92, noise2(h, w, h / 18, h / 18, seed + 9, 2))
        img = mix(img, P["light"], wet * 0.45)
    # grain fin ±5 niveaux
    g = np.random.default_rng(seed + 10).normal(0, 3.2, (h, w)).astype(np.float32)
    img = img + g[..., None]
    return img


def folds(h, w, seed, strength=0.07):
    """Plis verticaux du poncho (lumière peinte douce : clair / sombre)."""
    f = noise2(h, w, 7, 48, seed, 2)
    return 1.0 + strength * (2 * f - 1)


def scars(img, region, P, seed, n, h):
    """Vieilles cicatrices : traits clairs bordés de sombre, un peu tordus."""
    r = np.random.default_rng(seed)
    ys, xs = np.nonzero(region)
    for _ in range(n):
        i = r.integers(len(ys)); y, x = ys[i], xs[i]
        ang = r.uniform(0, np.pi); L = r.uniform(h * 0.05, h * 0.12)
        pts = []
        for t in np.linspace(-L / 2, L / 2, int(2 * L) + 1):
            wob = 1.2 * np.sin(t * 0.6 + r.uniform(0, 6))
            pts.append((y + np.sin(ang) * t + np.cos(ang) * wob, x + np.cos(ang) * t - np.sin(ang) * wob))
        for (py, px) in pts:
            put(img, py + 1, px + 0.5, P["scar_dk"], 0.35, region)
        for (py, px) in pts:
            put(img, py, px, P["scar"], 0.5, region)
        # points de suture anciens
        for k in range(0, len(pts), 6):
            py, px = pts[k]
            put(img, py - np.cos(ang) * 1.5, px + np.sin(ang) * 1.5, P["scar_dk"], 0.6, region)
            put(img, py + np.cos(ang) * 1.5, px - np.sin(ang) * 1.5, P["scar_dk"], 0.6, region)


def tattoo(img, region, P, cy, cx, s):
    """Tatouage délavé (cœur percé d'une flèche, très simple) sur une des peaux du patchwork C."""
    c = P["tattoo"]
    for t in np.linspace(0, 2 * np.pi, 60):
        y = cy - s * (13 * np.cos(t) - 5 * np.cos(2 * t) - 2 * np.cos(3 * t) - np.cos(4 * t)) / 16
        x = cx + s * (16 * np.sin(t) ** 3) / 16
        put(img, y, x, c, 0.55, region)
    line(img, (cy + s * 0.9, cx - s * 1.3), (cy - s * 0.7, cx + s * 1.3), c, 0.5, region)


# ======================================================================================= surface complète
def paint_surface(variant, state, island, din, ao, seed, kind, extra=None):
    """Peint une texture entière : peau, bords, coutures, AO. Renvoie RGB (h, w, 3) float."""
    h, w = island.shape
    P = PAL[(variant, state)]
    tones = P.get("tones")
    patch_idx = None; pdist = None
    if tones is not None:
        # pièces du patchwork : grandes cellules de Voronoï tordues
        d1, d2, patch_idx = voronoi(h, w, h // 3.2 if kind != "mask" else h // 2.6, seed + 20)
        pdist = (d2 - d1) / 2.0                          # demi-distance à la couture entre deux pièces
        jit = (noise2(h, w, 6, 6, seed + 21, 2) - 0.5) * 3
        pdist = pdist + jit
    img = skin_base(h, w, P, seed, "fresh" if state == "fresh" else "tanned", tones, patch_idx)
    if kind == "poncho":
        img = img * folds(h, w, seed + 30)[..., None]
    base = img.copy()

    edge_jit = noise2(h, w, 3, 3, seed + 31, 2)
    if state == "fresh":
        # coupe crue au couteau : bande de chair rouge sombre, irrégulière, sans couture
        rag = noise2(h, w, 5, 5, seed + 34, 2)
        cut = island & (din <= 0.5 + 1.8 * edge_jit) & (rag > 0.5)
        img = mix(img, P["flesh"], cut * 0.75)
        img = mix(img, P["dark"], (island & (din <= 1.0) & ~cut) * 0.45)
        # sang qui imbibe depuis le bord, par plaques
        soak = np.exp(-din / 2.6) * smooth(0.5, 0.85, noise2(h, w, 7, 7, seed + 32, 2))
        img = mix(img, P["blood"], soak * island * 0.85)
        clots = smooth(0.80, 0.95, noise2(h, w, 3, 3, seed + 35, 1)) * np.exp(-din / 3.0)
        img = mix(img, P["clot"], clots * island * 0.8)
        if pdist is not None:
            # pièces posées l'une sur l'autre : bord cru, ombre et sang sur la jointure
            j = (pdist < 0.8) & island
            img = mix(img, P["dark"], j * 0.55)
            img = mix(img, P["flesh"], ((pdist >= 0.8) & (pdist < 1.6) & island) * 0.45 * (rag > 0.45))
            img = mix(img, P["blood"], ((pdist < 3.5) & island) * smooth(0.55, 0.8, edge_jit) * 0.5)
        drips(img, din, island, P, seed + 33, maxlen=9 if kind == "poncho" else 6)
    else:
        # bord bruni (plus sombre), puis coutures
        img = mix(img, P["edge"], island * smooth(2.5, 0.5, din) * 0.7)
        if pdist is not None:
            seam = (pdist < 1.0) & island
            img = mix(img, P["edge"], seam * 0.85)
            img = mix(img, P["dark"], ((pdist >= 1.0) & (pdist < 2.2) & island) * 0.25)

    if variant == "B":
        scars(img, island & (din > 5), P, seed + 40, {"poncho": 10, "profhide": 7}.get(kind, 3), h)

    if variant == "C" and kind == "poncho":
        tattoo(img, island & (din > 3), P, 0.40 * h, 0.40 * w, 7)

    if extra:
        img = extra(img, P)

    # occlusion ambiante cuite par Blender : −38 % au plus dans les creux
    if ao is not None:
        a = I.blur(ao.astype(np.float32), 1, 2)
        img = img * (1 - 0.38 * (1 - np.clip(a, 0, 1)))[..., None]

    if state != "fresh":
        style = {"A": "x", "B": "dash", "C": "bar"}[variant]
        sp = {"A": 4.6, "B": 3.6, "C": 4.2}[variant]
        stitches(img, din, (2.0, 3.0), sp, style, P, seed + 50, island)
        if pdist is not None:
            stitches(img, pdist + 3.0, (3.0, 3.6), 5.0, "bar", P, seed + 51, island & (din > 3))
    return img, base


def finish(img, island, dout, bleed, alpha_outside, base=None):
    """Marge : couleurs du bord étirées sur `bleed` px ; au-delà, la peau de base (masque, opaque comme
    HockeyMask_Leather.png) ou transparent (poncho, comme Poncho_Tarp.png). Alpha tout ou rien."""
    h, w = island.shape
    out = img.copy()
    have = island.copy()
    for _ in range(bleed):
        acc = np.zeros_like(out); cnt = np.zeros((h, w), np.float32)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            sh = np.roll(np.roll(have, dy, 0), dx, 1); sc = np.roll(np.roll(out, dy, 0), dx, 1)
            acc += sc * sh[..., None]; cnt += sh
        grow = (~have) & (cnt > 0)
        out[grow] = acc[grow] / cnt[grow][:, None]
        have |= grow
        if have.all():
            break
    if alpha_outside and base is not None:
        out[~have] = base[~have]
    a = np.full((h, w), 255.0, np.float32)
    if not alpha_outside:
        a[dout > bleed] = 0
    rgba = np.concatenate([np.clip(out, 0, 255), a[..., None]], 2)
    if not alpha_outside:
        rgba[dout > bleed, :3] = 0
    return rgba


# ======================================================================================= masque : traits du visage
def mask_features(prep, variant, state):
    holes, dhole, plate, strip, dplate = prep["holes"], prep["dhole"], prep["plate"], prep["strip"], prep["dplate"]
    h, w = holes.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)

    def extra(img, P):
        # orbites creuses et lèvres autour de la fente : bord sombre de 1 à 2 px
        rim = plate & (dhole <= 4)
        img = mix(img, P["dark"], rim * smooth(4.2, 0.8, dhole) * 0.6)
        if state == "fresh":
            img = mix(img, P["flesh"], (plate & (dhole <= 1.1)) * smooth(0.4, 0.7, noise2(h, w, 3, 3, 9, 1)) * 0.7)
            # larmes de sang sous les yeux, sang autour de la bouche
            for (ty, tx, L) in ((0.52, 0.42, 6), (0.52, 0.66, 4), (0.53, 0.70, 7)):
                for k in range(L):
                    put(img, ty * h + k, tx * w, P["blood"], 0.7 * (1 - 0.5 * k / L), plate)
            img = mix(img, P["blood"], (plate & (dhole <= 2.5) & (yy > 0.6 * h)) * 0.5)
        # nez peint (léger) : arête claire à gauche, ombre à droite, entre les yeux et la bouche
        cx = 0.53 * w
        nose = (yy > 0.49 * h) & (yy < 0.62 * h)
        img = mix(img, P["light"], (nose & (np.abs(xx - (cx - 1.5)) < 1.0) & plate) * 0.35)
        img = mix(img, P["dark"], (nose & (np.abs(xx - (cx + 2.0)) < 1.0) & plate) * 0.35)
        # narines
        for dx in (-2.5, 2.5):
            img = mix(img, P["dark"], (plate & ((yy - 0.625 * h) ** 2 + (xx - cx - dx) ** 2 < 1.6)) * 0.6)
        # rides du front
        for k, y0 in enumerate((0.33, 0.37, 0.405)):
            wob = 1.2 * np.sin(xx * 0.21 + k)
            band = (np.abs(yy - (y0 * h + wob)) < 0.55) & (np.abs(xx - cx) < 0.15 * w + 3 * k) & plate
            img = mix(img, P["dark"], band * 0.28)
        # sangles : bandes de peau (frais, bords crus) ou lanière de cuir (tanné)
        sx = np.where(strip.any(0))[0]
        if len(sx):
            x0, x1 = sx.min(), sx.max()
            e = strip & ((xx <= x0 + 0.6) | (xx >= x1 - 0.6))
            img = mix(img, P["flesh"] if state == "fresh" else P["edge"], e * 0.85)
            if state != "fresh":
                for y in range(2, h, 5):
                    put(img, y, (x0 + x1) / 2, P["thread"], 1.0, strip)
                    put(img, y + 1, (x0 + x1) / 2, P["thread"], 1.0, strip)
        if state != "fresh":
            # ourlet cousu autour des yeux (A : croix, B : point avant, C : surjet clair)
            if variant == "B":
                stitches(img, dhole, (2.0, 2.9), 3.4, "dash", P, 77, plate & (yy < 0.56 * h))
            # A : couture en croix verticale au milieu du front (comme une peau rapiécée)
            if variant == "A":
                seam = plate & (np.abs(xx - cx) < 0.7) & (yy < 0.42 * h) & (yy > 0.06 * h)
                img = mix(img, P["edge"], seam * 0.8)
                for y in range(int(0.08 * h), int(0.41 * h), 4):
                    line(img, (y - 1.5, cx - 1.5), (y + 1.5, cx + 1.5), P["thread"], 1.0, plate)
                    line(img, (y - 1.5, cx + 1.5), (y + 1.5, cx - 1.5), P["thread"], 1.0, plate)
            if variant == "B":
                # lèvres cousues
                ys, xs = np.nonzero(holes & (yy > 0.6 * h))
                if len(ys):
                    my = ys.mean()
                    for x in range(xs.min() + 1, xs.max(), 3):
                        line(img, (my - 2.5, x), (my + 2.5, x), P["thread"], 1.0, None)
        return img
    return extra


# ======================================================================================= textures des icônes
def dist_in(m, maxd=24):
    d = np.zeros(m.shape, np.float32); cur = m.copy()
    for k in range(1, maxd + 1):
        d[cur] = k
        er = cur.copy()
        er[1:, :] &= cur[:-1, :]; er[:-1, :] &= cur[1:, :]; er[:, 1:] &= cur[:, :-1]; er[:, :-1] &= cur[:, 1:]
        cur = er
        if not cur.any():
            break
    return d


def hide_shape(n, seed):
    """Silhouette d'une peau découpée : ovale irrégulier, quatre lobes (bras, jambes) aux coins, bord dentelé."""
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    cy, cx = n / 2, n / 2
    ang = np.arctan2(yy - cy, xx - cx); rad = np.hypot((yy - cy) / 0.80, (xx - cx) / 1.0)
    r0 = 0.34 * n * (1 + 0.30 * np.maximum(np.cos(4 * (ang - np.pi / 4)), 0) ** 4)   # lobes en diagonale
    wob = (noise2(n, n, 18, 18, seed, 2) - 0.5) * 0.10 * n
    jag = (noise2(n, n, 3, 3, seed + 1, 1) - 0.5) * 0.025 * n
    return rad < r0 + wob + jag


def icon_textures(work, V, seed):
    n = 128
    for st in ("fresh", "wet", "tanned"):
        isl = hide_shape(n, seed + 3)
        din = dist_in(isl) / 2.5                  # bords 2,5 fois plus larges : lisibles une fois réduits en 32 px
        img, base = paint_surface(V, st, isl, din, None, seed + 70, "hide")
        a = np.where(isl, 255.0, 0.0)
        out = finish(img, isl, np.where(isl, 0, 99), 2, False)
        out[..., 3] = np.where(isl, 255, 0)
        I.save(os.path.join(work, "hide_%s_%s.png" % (V, st)), out)
    # peau de l'icône de métier (rendue en gris ensuite) : tons très écartés pour rester lisibles
    if V in "BC":
        P2 = dict(PAL[(V, "tanned")])
        if V == "C":
            P2["tones"] = [H("#c2b59a"), H("#6a5f52"), H("#9a8d77"), H("#4f463d"), H("#b0a48c")]
            P2["thread"] = H("#e0d6bf")
        else:
            P2["scar"] = H("#c9b796"); P2["scar_dk"] = H("#1f1813"); P2["base"] = H("#8a755f")
            P2["base2"] = H("#7a6652")
        PAL[(V, "prof")] = P2
        isl = hide_shape(n, seed + 3)
        img, _ = paint_surface(V, "prof", isl, dist_in(isl) / 1.6, None, seed + 75, "profhide")
        out = finish(img, isl, np.where(isl, 0, 99), 2, False); out[..., 3] = np.where(isl, 255, 0)
        I.save(os.path.join(work, "profhide_%s.png" % V), out)
    # couverture du registre : cuir tanné, bord sombre, coutures, étiquette de papier
    isl = np.ones((n, n), bool)
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    din = np.minimum(np.minimum(yy, n - 1 - yy), np.minimum(xx, n - 1 - xx)) + 1
    img, _ = paint_surface(V, "tanned", isl, din.astype(np.float32), None, seed + 80, "ledger")
    P = PAL[(V, "tanned")]
    img = mix(img, P["dark"], smooth(10, 2, din) * 0.35)                    # coins et bords usés
    if V == "B":
        img = mix(img, H("#2c231d"), smooth(0.55, 0.75, noise2(n, n, 20, 20, seed + 82, 2)) * 0.45)
    lab = (np.abs(yy - 0.40 * n) < 0.13 * n) & (np.abs(xx - 0.5 * n) < 0.25 * n)
    paper = H("#c9c3b1")
    pn = noise2(n, n, 8, 8, seed + 81, 2)
    img = mix(img, paper * (0.92 + 0.12 * pn[..., None]), lab * 1.0)
    for k, y in enumerate((0.34, 0.40, 0.46)):
        ln = (np.abs(yy - y * n) < 1.0) & (np.abs(xx - 0.5 * n) < (0.19 - 0.05 * k) * n)
        img = mix(img, H("#3a3530"), ln * 0.85)
    img = mix(img, H("#6e5a3c"), (lab & (smooth(0.62, 0.8, pn) > 0)) * smooth(0.62, 0.8, pn) * 0.5)  # tache
    img = np.rot90(img, 1)                                   # étiquette dans le sens du plat (projection en boîte)
    I.save(os.path.join(work, "ledger_%s.png" % V), np.concatenate([np.clip(img, 0, 255), np.full((n, n, 1), 255.0)], 2))


# ======================================================================================= principal
def main(work, outroot):
    pp = np.load(os.path.join(work, "prep_poncho.npz"))
    pm = np.load(os.path.join(work, "prep_mask.npz"))
    seeds = {"A": 101, "B": 202, "C": 303}
    for V in "ABC":
        od = os.path.join(outroot, V, "textures"); os.makedirs(od, exist_ok=True)
        for st, name in (("fresh", "Fresh"), ("tanned", "Tanned")):
            s = seeds[V] + (0 if st == "fresh" else 5)
            img, base = paint_surface(V, st, pp["island"], pp["din"], pp["ao"], s, "poncho")
            I.save(os.path.join(od, "Deadhide_Poncho_%s.png" % name), finish(img, pp["island"], pp["dout"], 4, False))
            img, base = paint_surface(V, st, pm["island"], pm["dplate"] + (pm["din"] * pm["strip"]), pm["ao"], s + 1,
                                      "mask", mask_features(pm, V, st))
            I.save(os.path.join(od, "Deadhide_Mask_%s.png" % name), finish(img, pm["island"], pm["dout"], 3, True, base))
        # pièces carrées de matière pour les icônes (frais, mouillé, tanné), avec un bord découpé irrégulier
        for st in ("fresh", "wet", "tanned"):
            n = 128
            yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
            isl = np.ones((n, n), bool)
            img, _ = paint_surface(V, st, isl, np.full((n, n), 99.0, np.float32), None, seeds[V] + 60, "swatch")
            I.save(os.path.join(work, "swatch_%s_%s.png" % (V, st)),
                   np.concatenate([np.clip(img, 0, 255), np.full((n, n, 1), 255.0)], 2))
        icon_textures(work, V, seeds[V])
        print("peint", V)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
