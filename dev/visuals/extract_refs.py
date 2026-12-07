"""Extrait (pour étude seulement, jamais pour le mod) des icônes vanilla de UI2.pack dans ref/.
python3 -I -B extract_refs.py <dossier_sortie> <regex>...
Les sprites d'un .pack sont rognés : on les replace dans leur cadre complet (fw x fh) avec leur décalage."""
import os, re, sys
sys.path.insert(0, os.path.expanduser("~/.claude/skills/pz-mod-docs/scripts"))
import pz_style as P

MEDIA = P.GAME_MEDIA
out = sys.argv[1]
pats = [re.compile(a) for a in sys.argv[2:]]
os.makedirs(out, exist_ok=True)
for packname in ("UI2.pack", "UI.pack"):
    for name, ents, png in P.read_pack(os.path.join(MEDIA, "texturepacks", packname)):
        hits = [(en, v) for en, v in ents if any(p.search(en) for p in pats)]
        if not hits:
            continue
        pw, ph, prgba = P.read_png(png)
        for en, v in hits:
            x, y, w, h, ox, oy, fw, fh = v
            _, _, sub = P.crop(pw, ph, prgba, x, y, x + w, y + h)
            full = bytearray(fw * fh * 4)
            for j in range(h):
                for i in range(w):
                    s = (j * w + i) * 4; d = ((j + oy) * fw + (i + ox)) * 4
                    if 0 <= j + oy < fh and 0 <= i + ox < fw:
                        full[d:d + 4] = sub[s:s + 4]
            P.write_png(os.path.join(out, en + ".png"), fw, fh, full)
            print(packname, en, "sprite %dx%d at %d,%d in frame %dx%d" % (w, h, ox, oy, fw, fh))
