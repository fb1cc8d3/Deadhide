"""Draw docs/images/hesitation.svg and hesitation.fr.svg from the mod's default options.

    python3 -I -B dev/publish/hesitation_chart.py

Seconds of look before a zombie charges = (Hesitation0 + (Hesitation10 - Hesitation0) * level / 10) / factor, with the
mask and the poncho; the factor depends on how the player moves (Deadhide.settings, Deadhide.postureFactor and
Deadhide.shuffleFactor in Deadhide_Shared.lua). At level 10 a player who acts dead is invisible (option InvisibleAt10):
those lines stop at level 9. Crouched is between standing still and walking normally: in the README's table only.
"""

import os

HES0, HES10 = 2.0, 12.0
WALK, STILL = 1.5, 0.5
SHUFFLE_LEVEL, SHUFFLE_START, SHUFFLE_BEST = 3, 0.8, 0.1
W, H = 720, 340
X0, X1 = 64, 540        # plot left and right (levels 0 and 10)
Y0, Y1 = 292, 84        # plot bottom (0 s) and top (TOP s)
TOP, STEP = 60, 10
BLUE, ORANGE, AQUA, INK, MUTED, GRID = "#257de0", "#f47230", "#00b894", "#191919", "#666666", "#e6e6e6"

TEXTS = {
    "en": {
        "title": "How long a zombie looks before it charges",
        "sub": "Seconds of look with the mask and the poncho, by Mimicry level",
        "axis": "Mimicry level",
        "shuffle": "Walking like the dead",
        "still": "Standing still",
        "walk": "Walking normally",
        "inv": "level 10: invisible",
        "dec": ".",
    },
    "fr": {
        "title": "Combien de temps un zombie regarde avant de charger",
        "sub": "Secondes de regard avec le masque et le poncho, selon le niveau de Mimétisme",
        "axis": "Niveau de Mimétisme",
        "shuffle": "Démarche de zombie",
        "still": "Immobile",
        "walk": "Marche normale",
        "inv": "niveau 10 : invisible",
        "dec": ",",
    },
}


def hesitation(level):
    return HES0 + (HES10 - HES0) * level / 10


def shuffle_factor(level):
    return SHUFFLE_START + (SHUFFLE_BEST - SHUFFLE_START) * (level - SHUFFLE_LEVEL) / (10 - SHUFFLE_LEVEL)


def x(level):
    return X0 + (X1 - X0) * level / 10


def y(seconds):
    return Y0 - (Y0 - Y1) * seconds / TOP


def num(v, dec):
    return f"{v:.1f}".rstrip("0").rstrip(".").replace(".", dec) + " s"


def series(out, points, colour, name, note, t, first):
    """One line, a dot at both ends, the value at the end (and at the start if first), its name on the right."""
    pts = " ".join(f"{x(lv):.1f},{y(v):.1f}" for lv, v in points)
    out.append(f'<polyline points="{pts}" fill="none" stroke="{colour}" stroke-width="2" stroke-linejoin="round"/>')
    for lv, v in (points[0], points[-1]):
        cx, cy = x(lv), y(v)
        out.append(f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="4" fill="{colour}" stroke="#ffffff" stroke-width="2"/>')
        last = lv == points[-1][0]
        if last or first:
            tx, anchor = (cx - 8, "end") if last else (cx + 8, "start")
            out.append(f'<text x="{tx:.1f}" y="{cy - 9:.1f}" font-size="12" fill="{INK}" text-anchor="{anchor}">'
                       f'{num(v, t["dec"])}</text>')
    ly = y(points[-1][1])
    out.append(f'<circle cx="566" cy="{ly:.1f}" r="4" fill="{colour}"/>')
    out.append(f'<text x="576" y="{ly + 4:.1f}" font-size="13" fill="{INK}">{name}</text>')
    if note:
        out.append(f'<text x="576" y="{ly + 21:.1f}" font-size="12" fill="{MUTED}">{note}</text>')


def svg(t):
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" role="img" '
           f'aria-label="{t["title"]}">',
           '<rect width="100%" height="100%" rx="8" fill="#ffffff"/>',
           '<g font-family="-apple-system,Segoe UI,Helvetica,Arial,sans-serif">',
           f'<text x="24" y="34" font-size="18" font-weight="600" fill="{INK}">{t["title"]}</text>',
           f'<text x="24" y="56" font-size="13" fill="{MUTED}">{t["sub"]}</text>']
    for s in range(0, TOP + 1, STEP):
        out.append(f'<line x1="{X0}" x2="{X1}" y1="{y(s):.1f}" y2="{y(s):.1f}" stroke="{GRID}" stroke-width="1"/>')
        out.append(f'<text x="56" y="{y(s) + 4:.1f}" font-size="12" fill="{MUTED}" text-anchor="end">{s} s</text>')
    for lv in range(11):
        out.append(f'<text x="{x(lv):.1f}" y="310" font-size="12" fill="{MUTED}" text-anchor="middle">{lv}</text>')
    out.append(f'<text x="{(X0 + X1) / 2:.1f}" y="330" font-size="12" fill="{MUTED}" text-anchor="middle">'
               f'{t["axis"]}</text>')
    series(out, [(lv, hesitation(lv) / WALK) for lv in range(11)], ORANGE, t["walk"], None, t, first=False)
    series(out, [(lv, hesitation(lv) / STILL) for lv in range(10)], AQUA, t["still"], t["inv"], t, first=True)
    series(out, [(lv, hesitation(lv) / shuffle_factor(lv)) for lv in range(SHUFFLE_LEVEL, 10)], BLUE, t["shuffle"],
           t["inv"], t, first=False)
    out += ["</g>", "</svg>", ""]
    return "\n".join(out)


def main():
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    for lang, name in (("en", "hesitation.svg"), ("fr", "hesitation.fr.svg")):
        path = os.path.join(root, "docs", "images", name)
        with open(path, "w", encoding="utf-8") as f:
            f.write(svg(TEXTS[lang]))
        print(path)


if __name__ == "__main__":
    main()
