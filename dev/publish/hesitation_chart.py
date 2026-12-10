"""Draw docs/images/hesitation.svg and hesitation.fr.svg from the mod's default options.

    python3 -I -B dev/publish/hesitation_chart.py

Hesitation at a level = (Hesitation0 + (Hesitation10 - Hesitation0) * level / 10) * power, with power 1 for the mask
and the poncho and 0.5 for one piece (Deadhide.settings in Deadhide_Shared.lua). At level 10 a whole set in good
shape makes the player invisible instead (option InvisibleAt10).
"""

import os

HES0, HES10 = 0.5, 12.0
W, H = 720, 320
X0, X1 = 64, 560        # plot left and right (levels 0 and 10)
Y0, Y1 = 276, 84        # plot bottom (0 s) and top (TOP s)
TOP, STEP = 12, 3
BLUE, ORANGE, INK, MUTED, GRID = "#257de0", "#f47230", "#191919", "#666666", "#e6e6e6"

TEXTS = {
    "en": {
        "title": "How long a zombie hesitates",
        "sub": "Seconds of look before it charges, by Mimicry level (crouched: ×1/0.6)",
        "axis": "Mimicry level",
        "whole": "Mask and poncho",
        "one": "One piece",
        "inv1": "level 10:",
        "inv2": "invisible",
        "dec": ".",
    },
    "fr": {
        "title": "Combien de temps un zombie hésite",
        "sub": "Secondes de regard avant la charge, selon le niveau de Mimétisme (accroupi : ×1/0,6)",
        "axis": "Niveau de Mimétisme",
        "whole": "Masque et poncho",
        "one": "Une seule pièce",
        "inv1": "niveau 10 :",
        "inv2": "invisible",
        "dec": ",",
    },
}


def hesitation(level, power):
    return (HES0 + (HES10 - HES0) * level / 10) * power


def x(level):
    return X0 + (X1 - X0) * level / 10


def y(seconds):
    return Y0 - (Y0 - Y1) * seconds / TOP


def num(v, dec):
    s = f"{v:.2f}".rstrip("0").rstrip(".")
    if len(s.split(".")[-1]) > 1 and "." in s and v < 10:
        s = f"{v:.2f}".rstrip("0")
    return s.replace(".", dec) + " s"


def label(v, dec):
    # the README's table rounds 3.125 to 3.1; the chart says the same
    if abs(v - 3.125) < 1e-9:
        v = 3.1
    return num(v, dec)


def series(lines, power, colour, name, t, legend_y, below):
    pts = " ".join(f"{x(lv):.1f},{y(hesitation(lv, power)):.1f}" for lv in range(11))
    lines.append(f'<polyline points="{pts}" fill="none" stroke="{colour}" stroke-width="2" stroke-linejoin="round"/>')
    for lv in (0, 5, 10):
        v = hesitation(lv, power)
        cx, cy = x(lv), y(v)
        lines.append(f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="4" fill="{colour}" stroke="#ffffff" stroke-width="2"/>')
        if lv == 0:
            ty = cy + 18 if below else cy - 10
            lines.append(f'<text x="{cx + 8:.1f}" y="{ty:.1f}" font-size="12" fill="{INK}" text-anchor="start">'
                         f'{label(v, t["dec"])}</text>')
        else:
            lines.append(f'<text x="{cx:.1f}" y="{cy - 10:.1f}" font-size="12" fill="{INK}" text-anchor="middle">'
                         f'{label(v, t["dec"])}</text>')
    lines.append(f'<circle cx="582" cy="{legend_y:.1f}" r="4" fill="{colour}"/>')
    lines.append(f'<text x="592" y="{legend_y + 4:.1f}" font-size="13" fill="{INK}">{name}</text>')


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
        out.append(f'<text x="{x(lv):.1f}" y="294" font-size="12" fill="{MUTED}" text-anchor="middle">{lv}</text>')
    out.append(f'<text x="{(X0 + X1) / 2:.1f}" y="314" font-size="12" fill="{MUTED}" text-anchor="middle">'
               f'{t["axis"]}</text>')
    series(out, 1.0, BLUE, t["whole"], t, y(HES10), below=False)
    # at level 10 the whole set makes the player invisible: said under the legend of that line
    out.append(f'<text x="592" y="{y(HES10) + 22:.1f}" font-size="12" fill="{MUTED}">{t["inv1"]}</text>')
    out.append(f'<text x="592" y="{y(HES10) + 38:.1f}" font-size="12" fill="{MUTED}">{t["inv2"]}</text>')
    series(out, 0.5, ORANGE, t["one"], t, y(HES10 * 0.5), below=True)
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
