// v2.swift : version 2, « le registre du tanneur ». Un carnet relié dans la peau de mort tannée de la version A
// (gris, cellules, points de croix noirs grossiers), ouvert : titre tamponné, accroche, bâtons des zombies qui ont
// hésité, croquis à l'encre (rendus Freestyle de Blender : figures.py, scènes s2_sketch_*) et notes à la main qui
// reprennent les vrais chiffres du mod (README). Carré : la couverture avec son étiquette de papier ; icône : le
// visage cousu, à plat. Polices : IM FELL English (titre, accroche), Caveat (écriture).
import CoreGraphics
import CoreText
import Foundation

let hideBase = C3(122, 116, 104), thread = C3(30, 26, 23), ink = C3(56, 43, 36), oxblood = C3(112, 48, 42)
let paperC = C3(194, 184, 162)   // papier vieilli (médiane de luminance dans la plage du jeu)

/// Peau de mort tannée : cellules (Voronoï), taches, grain ; même palette que la texture A tannée.
func hideSurface(_ W: Int, _ H: Int, seed: Int, base: C3 = hideBase, cell: Float = 24) -> Surface {
    // Cuir grenu : petits grains bombés (Voronoï fin), plis souples (fbm « ridged »), taches anciennes.
    let s = Surface(W, H, base)
    let g = max(5, cell * 0.42)
    s.shade { x, y, r, g0, b in
        let fx = Float(x), fy = Float(y)
        let wx = fx + fbm(fx / 40, fy / 40, seed + 3) * 9, wy = fy + fbm(fx / 40 + 7, fy / 40, seed + 4) * 9
        let (f1, f2) = voronoi(wx / g, wy / (g * 0.9), seed)
        let groove = 1 - sstep(0.0, 0.10, f2 - f1)              // sillon entre les grains
        let dome = 1 - sstep(0.15, 0.75, f1)                      // grain bombé, plus clair au centre
        let ridge = 1 - abs(fbm(fx / 70, fy / 26, seed + 8) * 2 - 1)   // plis longs
        let fold = sstep(0.80, 0.97, ridge)
        let blotch = fbm(fx / 110, fy / 110, seed + 1)
        let fine = fbm(fx / 3, fy / 3, seed + 2) - 0.5
        let k = (0.82 + 0.28 * blotch) * (1 - 0.10 * groove) * (0.95 + 0.07 * dome) * (1 - 0.16 * fold) * (1 + 0.08 * fine)
        r = base.r * k; g0 = base.g * k; b = base.b * k * 0.98
        let dark = sstep(0.62, 0.78, fbm(fx / 45 + 9, fy / 45, seed + 5))   // vieilles taches brunes
        r *= 1 - 0.18 * dark; g0 *= 1 - 0.22 * dark; b *= 1 - 0.24 * dark
    }
    return s
}
/// Points de croix grossiers le long d'un segment (fil noir épais, trous, léger relief).
func crossStitches(_ s: Surface, _ a: CGPoint, _ b: CGPoint, step: CGFloat, size: CGFloat, width: CGFloat, seed: Int,
                   col: C3 = thread) {
    let c = s.ctx
    let dx = b.x - a.x, dy = b.y - a.y, len = (dx * dx + dy * dy).squareRoot()
    let n = max(1, Int(len / step))
    let ux = dx / len, uy = dy / len, nx = -uy, ny = ux
    c.setLineCap(.round)
    for i in 0...n {
        let t = CGFloat(i) / CGFloat(n)
        let j1 = CGFloat(hsh(i, 1, seed) - 0.5) * size * 0.35, j2 = CGFloat(hsh(i, 2, seed) - 0.5) * size * 0.35
        let px = a.x + dx * t, py = a.y + dy * t
        let h = size / 2
        let p1 = CGPoint(x: px - ux * h - nx * h + j1, y: py - uy * h - ny * h + j2)
        let p2 = CGPoint(x: px + ux * h + nx * h - j2, y: py + uy * h + ny * h + j1)
        let p3 = CGPoint(x: px - ux * h + nx * h + j2, y: py - uy * h + ny * h - j1)
        let p4 = CGPoint(x: px + ux * h - nx * h - j1, y: py + uy * h - ny * h + j2)
        for (u, v) in [(p1, p2), (p3, p4)] {
            c.setStrokeColor(C3(0, 0, 0).cg(0.25)); c.setLineWidth(width + 1.5)
            c.move(to: CGPoint(x: u.x + 0.8, y: u.y + 1.2)); c.addLine(to: CGPoint(x: v.x + 0.8, y: v.y + 1.2)); c.strokePath()
            c.setStrokeColor(col.cg()); c.setLineWidth(width)
            c.move(to: u); c.addLine(to: v); c.strokePath()
        }
        c.setStrokeColor(col.mix(WHITE, 0.25).cg(0.45)); c.setLineWidth(max(0.8, width * 0.3))
        c.move(to: p3); c.addLine(to: CGPoint(x: (p3.x + p4.x) / 2, y: (p3.y + p4.y) / 2)); c.strokePath()
    }
}
/// Page de papier vieilli : bords plus sombres, rousseurs, lignes grises, marge rouille pâle.
func paperPage(_ s: Surface, _ r: CGRect, seed: Int, ruled: CGFloat = 30, margin: CGFloat? = 60, gutterLeft: Bool? = nil) {
    let x0 = Int(r.minX), y0 = Int(r.minY), x1 = Int(r.maxX), y1 = Int(r.maxY)
    for y in y0..<y1 {
        let row = s.px + y * s.bpr
        for x in x0..<x1 {
            let p = row + x * 4
            let fx = Float(x), fy = Float(y)
            let ex = min(fx - Float(x0), Float(x1) - fx), ey = min(fy - Float(y0), Float(y1) - fy)
            let edge = 1 - sstep(0, 26, min(ex, ey))
            var k: Float = 1 - 0.16 * edge - 0.05 * fbm(fx / 140, fy / 140, seed)
            if let gl = gutterLeft {
                let gd = gl ? fx - Float(x0) : Float(x1) - fx
                k *= 1 - 0.22 * (1 - sstep(0, 46, gd))
            }
            let fox = sstep(0.70, 0.80, fbm(fx / 22, fy / 22, seed + 4)) * 0.10
            let n = (hsh(x, y, seed + 9) - 0.5) * 6
            p[0] = u8(paperC.r * k * (1 - fox * 0.6) + n)
            p[1] = u8(paperC.g * k * (1 - fox * 0.9) + n)
            p[2] = u8(paperC.b * k * (1 - fox * 1.2) + n)
            p[3] = 255
        }
    }
    let c = s.ctx
    c.setFillColor(C3(120, 128, 132).cg(0.30))
    var y = r.minY + 64
    while y < r.maxY - 14 { c.fill(R(r.minX + 10, y, r.width - 20, 1)); y += ruled }
    if let m = margin { c.setFillColor(C3(150, 96, 86).cg(0.40)); c.fill(R(r.minX + m, r.minY + 8, 1.2, r.height - 16)) }
}
/// Croquis à l'encre depuis un rendu Freestyle (fond blanc) : traits pleins, lavis et hachures dans les ombres.
func inkSketch(_ path: String, flip: Bool = false, fadeBottom: Float = 0) -> CGImage {
    var p = loadPix(path)
    // rogner au dessin (luminance < 245)
    var bx0 = p.w, by0 = p.h, bx1 = 0, by1 = 0
    for y in 0..<p.h { for x in 0..<p.w {
        let i = (y * p.w + x) * 4
        if lum(Float(p.d[i]), Float(p.d[i + 1]), Float(p.d[i + 2])) < 245 { bx0 = min(bx0, x); bx1 = max(bx1, x); by0 = min(by0, y); by1 = max(by1, y) }
    } }
    p = crop(p, bx0 - 4, by0 - 4, bx1 - bx0 + 9, by1 - by0 + 9)
    var o = Pix(w: p.w, h: p.h, d: [UInt8](repeating: 0, count: p.w * p.h * 4))
    for y in 0..<p.h { for x in 0..<p.w {
        let sx = flip ? p.w - 1 - x : x
        let i = (y * p.w + sx) * 4, j = (y * p.w + x) * 4
        let r = Float(p.d[i]), g = Float(p.d[i + 1]), b = Float(p.d[i + 2])
        let L = lum(r, g, b)
        let line: Float = (r - b > 14 && L < 150) || L < 60 ? 0.95 : 0           // traits Freestyle (bruns) et noirs
        let wash = (1 - L / 255) * 0.26
        let hatch: Float = (L < 120 && (x + y) % 6 < 2) ? 0.35 + 0.3 * sstep(120, 50, L) : 0
        let fade = fadeBottom > 0 ? sstep(1, 1 - fadeBottom, Float(y) / Float(p.h)) : 1
        let a = max(line, max(wash, hatch)) * fade
        o.d[j] = u8(ink.r); o.d[j + 1] = u8(ink.g); o.d[j + 2] = u8(ink.b); o.d[j + 3] = u8(a * 255)
    } }
    return cgImg(o)
}
func drawSketch(_ s: Surface, _ img: CGImage, x: CGFloat, bottom: CGFloat, h: CGFloat) -> CGRect {
    let w = h * CGFloat(img.width) / CGFloat(img.height)
    let r = R(x, bottom - h, w, h)
    s.ctx.saveGState(); s.ctx.setBlendMode(.multiply); s.draw(img, r); s.ctx.restoreGState()
    return r
}
/// Bâtons de comptage à la main : groupes de quatre barrés d'un cinquième.
func tally(_ s: Surface, x: CGFloat, base: CGFloat, count: Int, h: CGFloat, gap: CGFloat, seed: Int, width: CGFloat = 2.6) {
    let c = s.ctx
    c.setStrokeColor(ink.cg(0.92)); c.setLineWidth(width); c.setLineCap(.round)
    var cx = x
    for g in 0..<((count + 4) / 5) {
        let n = min(5, count - g * 5)
        for k in 0..<min(4, n) {
            let j = CGFloat(hsh(g, k, seed) - 0.5) * 3
            c.move(to: CGPoint(x: cx + CGFloat(k) * gap + j, y: base - h)); c.addLine(to: CGPoint(x: cx + CGFloat(k) * gap - j * 0.6 + 1, y: base))
            c.strokePath()
        }
        if n == 5 {
            c.move(to: CGPoint(x: cx - gap * 0.6, y: base - h * 0.25)); c.addLine(to: CGPoint(x: cx + gap * 3.6, y: base - h * 0.78)); c.strokePath()
        }
        cx += gap * 5.4
    }
}
/// Texte tamponné : encre irrégulière, manques, léger flou d'encre.
func stamp(_ s: Surface, _ text: String, _ f: CTFont, x: CGFloat, base: CGFloat, deg: CGFloat, col: C3, seed: Int, kern: CGFloat = 0) {
    let keep = TEXT_BOXES
    var m = textMask(s.w, s.h, text, f, x, base, kern: kern, deg: deg)
    TEXT_BOXES = keep
    m = blurM(m, s.w, s.h, 1)
    for i in 0..<m.count where m[i] > 0 {
        let xx = i % s.w, yy = i / s.w
        let holes = sstep(0.58, 0.70, fbm(Float(xx) / 7, Float(yy) / 7, seed))
        let thin = 0.80 + 0.2 * fbm(Float(xx) / 40, Float(yy) / 40, seed + 1)
        m[i] = min(1, m[i] * 1.1) * (1 - 0.75 * holes) * thin
    }
    s.multiply(m, col, 0.95)
    TEXT_BOXES.append((text, inkBox(text, f, x, base, kern: kern)))
}
/// Écriture à la main (Caveat), légèrement penchée, réduite si elle dépasse maxW.
func hand(_ s: Surface, _ t: String, x: CGFloat, base: CGFloat, size: CGFloat, maxW: CGFloat = 10000, deg: CGFloat = -1,
          col: C3 = ink, bold: Bool = true) {
    var sz = size
    var f = font(bold ? "CaveatRoman-Bold" : "Caveat-Regular", sz)
    while textW(t, f) > maxW && sz > 12 { sz -= 0.5; f = font(bold ? "CaveatRoman-Bold" : "Caveat-Regular", sz) }
    drawTR(s.ctx, t, f, col.cg(0.93), x, base, deg: deg)
    let b = inkBox(t, f, x, base)
    TEXT_BOXES.append((t, b.insetBy(dx: 0, dy: -abs(deg) * b.width / 114)))
}
func arrow(_ s: Surface, _ a: CGPoint, _ b: CGPoint, bend: CGFloat = 18) {
    let c = s.ctx
    c.setStrokeColor(ink.cg(0.85)); c.setLineWidth(1.8); c.setLineCap(.round)
    let mid = CGPoint(x: (a.x + b.x) / 2 - (b.y - a.y) * bend / 100, y: (a.y + b.y) / 2 + (b.x - a.x) * bend / 100)
    c.move(to: a); c.addQuadCurve(to: b, control: mid); c.strokePath()
    let ang = atan2(b.y - mid.y, b.x - mid.x)
    for d in [-0.5, 0.5] as [CGFloat] {
        c.move(to: b); c.addLine(to: CGPoint(x: b.x - 9 * cos(ang + d), y: b.y - 9 * sin(ang + d))); c.strokePath()
    }
}
func dotted(_ s: Surface, _ a: CGPoint, _ b: CGPoint) {
    let c = s.ctx
    c.setStrokeColor(ink.cg(0.7)); c.setLineWidth(2); c.setLineCap(.round); c.setLineDash(phase: 0, lengths: [1, 7])
    c.move(to: a); c.addLine(to: b); c.strokePath(); c.setLineDash(phase: 0, lengths: [])
}
func smudge(_ s: Surface, _ c: CGPoint, _ r: CGFloat, seed: Int, op: Float) {
    let m = drawMask(s.w, s.h) { k in k.fillEllipse(in: R(c.x - r, c.y - r * 0.8, 2 * r, 1.6 * r)) }
    var mm = blurM(m, s.w, s.h, Int(r / 3))
    for i in 0..<mm.count where mm[i] > 0 {
        mm[i] *= 0.4 + 0.6 * fbm(Float(i % s.w) / 9, Float(i / s.w) / 9, seed)
        let ring = abs(sin(((Float(i % s.w) - Float(c.x)) * 0.9 + (Float(i / s.w) - Float(c.y)) * 1.3) * 0.9))
        mm[i] *= 0.65 + 0.35 * ring
    }
    s.multiply(mm, C3(120, 66, 56), op)
}

// ------------------------------------------------------------------------------------------------ 2 : bannière
func banner2(_ L: Lang) -> Surface {
    let W = 1280, H = 400
    let s = hideSurface(W, H, seed: 71)
    // ombre du bloc de pages sur la couverture
    let left = R(36, 20, 600, 360), right = R(644, 20, 600, 360)
    let sh = drawMask(W, H) { k in k.fill(R(40, 28, 1208, 360)) }
    s.multiply(blurM(sh, W, H, 14), C3(40, 36, 32), 0.75)
    paperPage(s, left, seed: 3, margin: 64, gutterLeft: false)
    paperPage(s, right, seed: 5, margin: nil, gutterLeft: true)
    s.ctx.setFillColor(C3(60, 52, 44).cg(0.55)); s.ctx.fill(R(636, 20, 8, 360))
    // couture du dos (points de croix sur la peau, en haut et en bas de la reliure)
    crossStitches(s, CGPoint(x: 640, y: 4), CGPoint(x: 640, y: 16), step: 12, size: 10, width: 2.6, seed: 2)
    crossStitches(s, CGPoint(x: 640, y: 384), CGPoint(x: 640, y: 396), step: 12, size: 10, width: 2.6, seed: 3)
    crossStitches(s, CGPoint(x: 20, y: 6), CGPoint(x: 1260, y: 6), step: 22, size: 9, width: 2.4, seed: 4)
    crossStitches(s, CGPoint(x: 20, y: 394), CGPoint(x: 1260, y: 394), step: 22, size: 9, width: 2.4, seed: 5)

    // --- page de gauche : titre tamponné, accroche, bâtons
    hand(s, L.ledger, x: 112, base: 60, size: 29, maxW: 330, deg: -1.2)
    hand(s, L.date, x: 462, base: 58, size: 21, maxW: 158, deg: 1.2, bold: false)
    let tf = fitCap("IM_FELL_English_SC", 74, "DEADHIDE", 430, kern: 4)
    stamp(s, "DEADHIDE", tf, x: 104, base: 146, deg: -1.6, col: oxblood, seed: 13, kern: 4)
    if let sub = L.sub { hand(s, "(" + sub + ")", x: 452, base: 176, size: 23, maxW: 150, deg: -3) }
    let tg = font("IM_FELL_English_Italic", 23.5)
    var y: CGFloat = L.sub == nil ? 206 : 214
    for line in tagLines(L.tagline, tg, 500) { drawT(s.ctx, line, tg, ink.cg(0.95), 108, y); y += 30 }
    hand(s, L.notes["tally"]!, x: 108, base: 310, size: 27, maxW: 160, deg: -0.5)
    tally(s, x: 108 + textW(L.notes["tally"]!, font("CaveatRoman-Bold", 27)) + 22, base: 310, count: 23, h: 26, gap: 7.5, seed: 21)
    let ff = font("IM_FELL_English_SC", 15.5)
    drawT(s.ctx, L.foot, ff, ink.cg(0.8), 108, 356, kern: 1.6)
    smudge(s, CGPoint(x: 580, y: 330), 20, seed: 4, op: 0.30)
    checkWithin("banner2 gauche", left.insetBy(dx: 12, dy: 10))
    TEXT_BOXES.removeAll()

    // --- page de droite : le zombie s'arrête et fixe le tanneur ; masque en gros plan ; notes
    let z = inkSketch(RENDERS + "s2_sketch_zombie.png", flip: true)
    let t = inkSketch(RENDERS + "s2_sketch_tanned.png", flip: true)
    let hd = inkSketch(RENDERS + "s2_sketch_head.png", fadeBottom: 0.35)
    let zr = drawSketch(s, z, x: 676, bottom: 362, h: 228)
    let tr = drawSketch(s, t, x: 838, bottom: 366, h: 262)
    dotted(s, CGPoint(x: zr.maxX - 10, y: zr.minY + 52), CGPoint(x: tr.minX + 30, y: tr.minY + 38))
    hand(s, L.notes["stare"]!, x: 668, base: 70, size: 24, maxW: 270, deg: -2)
    arrow(s, CGPoint(x: 760, y: 82), CGPoint(x: 790, y: 128), bend: -20)
    let hr = drawSketch(s, hd, x: 1052, bottom: 196, h: 168)
    hand(s, L.notes["stitch"]!, x: 1000, base: 222, size: 21, maxW: 228, deg: -1.5)
    arrow(s, CGPoint(x: 1086, y: 208), CGPoint(x: hr.minX + 46, y: hr.minY + 98), bend: 25)
    var ny: CGFloat = 268
    for k in ["fresh", "rain", "run"] { hand(s, "– " + L.notes[k]!, x: 1000, base: ny, size: 21, maxW: 232, deg: -0.8, bold: false); ny += 32 }
    checkWithin("banner2 droite", right.insetBy(dx: 10, dy: 8))
    finish(s, amp: 3, seed: 47)
    capWhite(s, 214)
    return s
}

// ------------------------------------------------------------------------------------------------ 2 : carré (couverture)
func square2() -> Surface {
    let W = 512, H = 512
    let s = hideSurface(W, H, seed: 91, cell: 22)
    // usure : bords plus sombres, coins frottés
    s.shade { x, y, r, g, b in
        let dx = min(Float(x), Float(W - 1 - x)), dy = min(Float(y), Float(H - 1 - y))
        let k = 0.70 + 0.30 * sstep(0, 60, min(dx, dy))
        r *= k; g *= k; b *= k
    }
    // dos cousu à gauche, bords cousus
    let spine = drawMask(W, H) { k in k.fill(R(0, 0, 44, CGFloat(H))) }
    s.multiply(spine, C3(150, 140, 128), 0.6)
    crossStitches(s, CGPoint(x: 52, y: 14), CGPoint(x: 52, y: 498), step: 21, size: 12, width: 3, seed: 7)
    crossStitches(s, CGPoint(x: 72, y: 22), CGPoint(x: 490, y: 22), step: 24, size: 10, width: 2.6, seed: 8)
    crossStitches(s, CGPoint(x: 72, y: 490), CGPoint(x: 490, y: 490), step: 24, size: 10, width: 2.6, seed: 9)
    crossStitches(s, CGPoint(x: 490, y: 22), CGPoint(x: 490, y: 490), step: 24, size: 10, width: 2.6, seed: 10)
    // vieille coulure de sang séché en bas à droite
    smudge(s, CGPoint(x: 432, y: 430), 34, seed: 8, op: 0.45)
    // étiquette de papier collée, un peu de travers
    let lab = Surface(W, H)
    let LR = R(82, 70, 386, 262)
    paperPage(lab, LR, seed: 17, ruled: 10000, margin: nil)
    lab.ctx.setStrokeColor(ink.cg(0.75)); lab.ctx.setLineWidth(2); lab.ctx.stroke(LR.insetBy(dx: 12, dy: 12))
    lab.ctx.setLineWidth(0.8); lab.ctx.stroke(LR.insetBy(dx: 17, dy: 17))
    let it = font("IM_FELL_English_Italic", 25)
    let lt = EN.ledger
    drawT(lab.ctx, lt, it, ink.cg(), LR.midX - textW(lt, it) / 2, LR.minY + 64)
    let tf = fitCap("IM_FELL_English_SC", 66, "DEADHIDE", 330, kern: 3)
    let tw = textW("DEADHIDE", tf, 3)
    TEXT_BOXES.removeAll()
    stamp(lab, "DEADHIDE", tf, x: LR.midX - tw / 2, base: LR.minY + 158, deg: 0, col: oxblood, seed: 31, kern: 3)
    let ff = font("IM_FELL_English_SC", 18)
    let ft = "Kentucky · July 1993"
    drawT(lab.ctx, ft, ff, ink.cg(0.85), LR.midX - textW(ft, ff, 1.5) / 2, LR.minY + 214, kern: 1.5)
    checkWithin("square2 étiquette", LR.insetBy(dx: 18, dy: 18))
    TEXT_BOXES.removeAll()
    let rot: CGFloat = -0.03
    let lm = drawMask(W, H) { k in
        k.saveGState(); k.translateBy(x: LR.midX, y: LR.midY); k.rotate(by: rot); k.translateBy(x: -LR.midX, y: -LR.midY)
        k.fill(LR); k.restoreGState()
    }
    s.multiply(shiftM(blurM(lm, W, H, 8), W, H, 4, 7), C3(30, 26, 22), 0.7)
    s.ctx.saveGState(); s.ctx.translateBy(x: LR.midX, y: LR.midY); s.ctx.rotate(by: rot); s.ctx.translateBy(x: -LR.midX, y: -LR.midY)
    s.ctx.clip(to: LR)
    s.draw(lab.image, R(0, 0, CGFloat(W), CGFloat(H)))
    s.ctx.restoreGState()
    // bâtons gravés dans la peau sous l'étiquette : les zombies qui ont hésité
    let sc = Surface(W, H)
    tally(sc, x: 118, base: 420, count: 18, h: 46, gap: 11.5, seed: 5, width: 4.2)
    let m = sc.alpha()
    s.multiply(m, C3(64, 56, 48), 0.88)
    s.paint(shiftM(m, W, H, 1, 2), C3(168, 160, 146), 0.22)
    let small = font("IM_FELL_English_SC", 16)
    let foot = "Project Zomboid · Build 42"
    drawT(s.ctx, foot, small, C3(200, 192, 174).cg(0.88), 76, 476, kern: 1.2)
    finish(s, amp: 3, seed: 53)
    capWhite(s, 214)
    return s
}

// ------------------------------------------------------------------------------------------------ 2 : icône
/// Le visage cousu : une pièce de peau de mort tannée, fentes des yeux et de la bouche, points de croix ; dessiné en
/// 256 puis réduit par moyenne de surface en 64.
func icon2() -> Surface {
    let N = 256
    let s = hideSurface(N, N, seed: 35, base: C3(58, 52, 47), cell: 18)
    s.shade { x, y, r, g, b in let k = 1.05 - 0.2 * Float(x + y) / Float(2 * N); r *= k; g *= k; b *= k }
    // la pièce : un masque taillé (forme de bouclier arrondi) en peau tannée claire
    let shape = CGMutablePath()
    shape.move(to: CGPoint(x: 128, y: 20))
    shape.addCurve(to: CGPoint(x: 226, y: 96), control1: CGPoint(x: 196, y: 20), control2: CGPoint(x: 226, y: 50))
    shape.addCurve(to: CGPoint(x: 128, y: 240), control1: CGPoint(x: 226, y: 170), control2: CGPoint(x: 186, y: 236))
    shape.addCurve(to: CGPoint(x: 30, y: 96), control1: CGPoint(x: 70, y: 236), control2: CGPoint(x: 30, y: 170))
    shape.addCurve(to: CGPoint(x: 128, y: 20), control1: CGPoint(x: 30, y: 50), control2: CGPoint(x: 60, y: 20))
    let pm = drawMask(N, N) { k in k.addPath(shape); k.fillPath() }
    s.multiply(shiftM(blurM(pm, N, N, 10), N, N, 5, 8), C3(10, 8, 8), 0.75)
    let face = hideSurface(N, N, seed: 36, base: C3(150, 143, 128), cell: 16)
    face.shade { x, y, r, g, b in let k = 1.12 - 0.30 * Float(x + y) / Float(2 * N); r *= k; g *= k; b *= k }
    let fp = toPix(face)
    for i in 0..<(N * N) where pm[i] > 0.01 {
        let p = s.px + (i / N) * s.bpr + (i % N) * 4
        for k in 0..<3 { p[k] = u8(Float(p[k]) * (1 - pm[i]) + Float(fp.d[i * 4 + k]) * pm[i]) }
    }
    let c = s.ctx
    c.setStrokeColor(C3(30, 26, 23).cg()); c.setLineWidth(6); c.addPath(shape); c.strokePath()
    // fentes des yeux et de la bouche (on voit du noir derrière)
    let eyes = [R(62, 96, 52, 24), R(142, 96, 52, 24)], mouth = R(98, 172, 60, 20)
    for r in eyes + [mouth] {
        c.setFillColor(C3(24, 20, 18).cg()); c.addPath(CGPath(roundedRect: r, cornerWidth: 6, cornerHeight: 6, transform: nil)); c.fillPath()
    }
    // coutures en gros points de croix : couture du front, au-dessus des yeux, sous la bouche
    crossStitches(s, CGPoint(x: 128, y: 34), CGPoint(x: 128, y: 80), step: 23, size: 17, width: 6, seed: 3)
    for r in eyes { crossStitches(s, CGPoint(x: r.minX + 4, y: r.maxY + 13), CGPoint(x: r.maxX - 4, y: r.maxY + 13), step: 22, size: 15, width: 5.5, seed: Int(r.minX)) }
    crossStitches(s, CGPoint(x: mouth.minX + 2, y: mouth.maxY + 14), CGPoint(x: mouth.maxX - 2, y: mouth.maxY + 14), step: 28, size: 15, width: 5.5, seed: 9)
    c.setStrokeColor(C3(20, 18, 16).cg()); c.setLineWidth(8); c.stroke(R(4, 4, 248, 248))
    let small = areaReduce(toPix(s), 64, 64)
    let out = Surface(64, 64)
    out.draw(cgImg(small), R(0, 0, 64, 64), nearest: true)
    return out
}
