"""Deadhide (images de publication) : extrait des sprites du jeu dans work/tiles/ pour les incrustations.
Étude et composition seulement : ces fichiers ne sont jamais livrés (ni dans le mod, ni à côté des images).

  python3.13 -I -B extract_tiles.py <dossier de sortie> <regex> [<regex>...] [--pack=Tiles2x.floor.pack] [--list]

Chaque sprite est replacé dans son cadre entier (décalage ox, oy ; taille totale fw x fh) : un sol de 2x fait
128 x 64 px de losange au bas d'un cadre de 128 x 256... selon l'entrée. --list : noms et tailles seulement."""
import os, re, sys
sys.path.insert(0, os.path.expanduser("~/.claude/skills/pz-mod-docs/scripts"))
import pz_style as P

args = [a for a in sys.argv[1:] if not a.startswith("--")]
opts = dict((a[2:].split("=", 1) + [""])[:2] for a in sys.argv[1:] if a.startswith("--"))
out = args[0]; rx = [re.compile(r) for r in args[1:]]
os.makedirs(out, exist_ok=True)
pages = P.read_pack(os.path.join(P.GAME_MEDIA, "texturepacks", opts.get("pack", "Tiles2x.floor.pack")))
n = 0
for name, ents, png in pages:
    hits = [(e, v) for e, v in ents if any(r.search(e) for r in rx)]
    if not hits:
        continue
    if "list" in opts:
        for e, v in hits:
            print(e, v)
        continue
    pw, ph, rgba = P.read_png(png)
    for e, v in hits:
        x, y, w, h, ox, oy, fw, fh = v
        _, _, sub = P.crop(pw, ph, rgba, x, y, x + w, y + h)
        full = bytearray(fw * fh * 4)
        for j in range(h):
            yy = oy + j
            if 0 <= yy < fh:
                full[(yy * fw + ox) * 4:(yy * fw + ox + w) * 4] = sub[j * w * 4:(j + 1) * w * 4]
        P.write_png(os.path.join(out, e + ".png"), fw, fh, full)
        n += 1
print("sprites", n)
