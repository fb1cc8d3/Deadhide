"""Petits outils d'image (numpy) pour les visuels de Deadhide. Tourne avec le Python de Blender
(/Applications/Blender.app/Contents/Resources/5.3/python/bin/python3.13 -I -B), qui a numpy.
Lecture PNG : pz_style.read_png (Python standard) ; écriture PNG : zlib."""
import os, struct, sys, zlib
import numpy as np

sys.path.insert(0, os.path.expanduser("~/.claude/skills/pz-mod-docs/scripts"))
import pz_style as P  # noqa: E402

MEDIA = P.GAME_MEDIA


def load(path):
    """PNG -> tableau float32 (h, w, 4) en 0..255."""
    w, h, rgba = P.read_png(path)
    return np.frombuffer(bytes(rgba), dtype=np.uint8).reshape(h, w, 4).astype(np.float32)


def save(path, img):
    a = np.clip(np.rint(img), 0, 255).astype(np.uint8)
    h, w = a.shape[:2]
    if a.shape[2] == 3:
        a = np.concatenate([a, np.full((h, w, 1), 255, np.uint8)], 2)
    raw = b"".join(b"\x00" + a[y].tobytes() for y in range(h))

    def chunk(t, b):
        c = struct.pack(">I", len(b)) + t + b
        return c + struct.pack(">I", zlib.crc32(t + b) & 0xFFFFFFFF)
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def nearest(img, k):
    return np.repeat(np.repeat(img, k, 0), k, 1)


def over(dst, src, x, y):
    """Colle src (RGBA) sur dst en (x, y) avec l'alpha."""
    h, w = src.shape[:2]
    H, W = dst.shape[:2]
    x0, y0 = max(0, x), max(0, y); x1, y1 = min(W, x + w), min(H, y + h)
    if x1 <= x0 or y1 <= y0:
        return dst
    s = src[y0 - y:y1 - y, x0 - x:x1 - x]
    a = s[..., 3:4] / 255.0
    d = dst[y0:y1, x0:x1]
    out = d.copy()
    out[..., :3] = s[..., :3] * a + d[..., :3] * (1 - a)
    out[..., 3:4] = np.maximum(d[..., 3:4], s[..., 3:4]) if dst.shape[2] == 4 else 255
    dst[y0:y1, x0:x1] = out
    return dst


def canvas(w, h, color=(43, 43, 43, 255)):
    c = np.zeros((h, w, 4), np.float32)
    c[...] = color
    return c


# ---------------------------------------------------------------- bruit (grain, taches) reproductible
def rng(seed):
    return np.random.default_rng(seed)


def value_noise(h, w, cell, seed, octaves=1):
    """Bruit de valeur lissé (0..1), cellules de `cell` px, plusieurs octaves."""
    r = rng(seed)
    out = np.zeros((h, w), np.float32); amp = 1.0; tot = 0.0
    for o in range(octaves):
        c = max(1, int(cell / (2 ** o)))
        gh, gw = h // c + 2, w // c + 2
        g = r.random((gh, gw)).astype(np.float32)
        yy = np.arange(h) / c; xx = np.arange(w) / c
        y0 = np.floor(yy).astype(int); x0 = np.floor(xx).astype(int)
        fy = (yy - y0)[:, None]; fx = (xx - x0)[None, :]
        fy = fy * fy * (3 - 2 * fy); fx = fx * fx * (3 - 2 * fx)
        a = g[y0][:, x0]; b = g[y0][:, x0 + 1]; cc = g[y0 + 1][:, x0]; d = g[y0 + 1][:, x0 + 1]
        v = (a * (1 - fx) + b * fx) * (1 - fy) + (cc * (1 - fx) + d * fx) * fy
        out += v * amp; tot += amp; amp *= 0.5
    return out / tot


def blur(m, r=1, passes=1):
    """Flou boîte séparable (2D ou 3D)."""
    for _ in range(passes):
        for ax in (0, 1):
            acc = np.zeros_like(m)
            for k in range(-r, r + 1):
                acc += np.roll(m, k, axis=ax)
            m = acc / (2 * r + 1)
    return m


def lum(img):
    return 0.2126 * img[..., 0] + 0.7152 * img[..., 1] + 0.0722 * img[..., 2]


def hexrgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32)
