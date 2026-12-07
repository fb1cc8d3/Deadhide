// v3.swift : version 3, « jaquette VHS d'horreur, 1993 ». Carton noir usé (pliures, coins frottés), le tanneur en
// gros plan à la lampe torche (rendu Blender en perspective : scenes.py s3_fg_*), la horde derrière lui dans la brume
// (s3_bg_*, autre caméra, flou de profondeur), titre d'horreur, accroche en capitales et une pastille de location.
// Polices : Eater (titre), Bebas Neue (accroches), Oswald (texte).
import CoreGraphics
import CoreText
import Foundation

let TITLE3 = ProcessInfo.processInfo.environment["TITLE3"] ?? "Eater-Regular"
let bone = C3(208, 199, 178), blood = C3(142, 52, 44), sleeve = C3(30, 29, 30)

/// Carton de jaquette : noir d'imprimerie un peu bleuté, grain d'impression, usure des bords, pliures.
func sleeveSurface(_ W: Int, _ H: Int, seed: Int, glow: CGPoint, glowR: CGFloat) -> Surface {
    let s = Surface(W, H, sleeve)
    s.shade { x, y, r, g, b in
        let fx = Float(x), fy = Float(y)
        let d = Float(hypot(CGFloat(x) - glow.x, (CGFloat(y) - glow.y) * 1.3)) / Float(glowR)
        let gl = powf(max(0, 1 - d), 1.6)
        let n = fbm(fx / 160, fy / 160, seed)
        r = sleeve.r + 46 * gl + 10 * n; g = sleeve.g + 52 * gl + 10 * n; b = sleeve.b + 64 * gl + 12 * n
    }
    return s
}
/// Brume froide (bruit étiré) à travers un masque vertical.
func fog(_ s: Surface, top: CGFloat, bottom: CGFloat, op: Float, seed: Int) {
    var m = [Float](repeating: 0, count: s.w * s.h)
    for y in 0..<s.h { for x in 0..<s.w {
        let v = sstep(Float(top), Float(bottom), Float(y))
        m[y * s.w + x] = v * (0.45 + 0.55 * fbm(Float(x) / 120, Float(y) / 40, seed))
    } }
    s.paint(m, C3(88, 96, 110), op)
}
/// Usure d'une jaquette : bords frottés (carton gris qui apparaît), pliures claires, coins arrondis abîmés.
func sleeveWear(_ s: Surface, seed: Int, creases: [(CGPoint, CGPoint)]) {
    let W = s.w, H = s.h
    var m = [Float](repeating: 0, count: W * H)
    for y in 0..<H { for x in 0..<W {
        let e = Float(min(min(x, W - 1 - x), min(y, H - 1 - y)))
        let rub = (1 - sstep(0, 7, e)) * sstep(0.35, 0.7, fbm(Float(x) / 6, Float(y) / 6, seed))
        let scuff = sstep(0.74, 0.86, fbm(Float(x) / 30, Float(y) / 3, seed + 1)) * 0.25
        m[y * W + x] = min(1, rub + scuff)
    } }
    s.paint(m, C3(126, 120, 110), 0.55)
    let c = s.ctx
    for (a, b) in creases {
        c.setStrokeColor(C3(150, 146, 140).cg(0.22)); c.setLineWidth(1.6)
        c.move(to: a); c.addLine(to: b); c.strokePath()
        c.setStrokeColor(C3(0, 0, 0).cg(0.30)); c.setLineWidth(1)
        c.move(to: CGPoint(x: a.x + 1.5, y: a.y + 1)); c.addLine(to: CGPoint(x: b.x + 1.5, y: b.y + 1)); c.strokePath()
    }
}
/// Calque d'un rendu Blender (fond transparent), avec retouche de ton.
func layer(_ path: String, _ r: CGRect, sat: Float = 1, gain: Float = 1, gamma: Float = 1, tint: C3 = C3(1, 1, 1)) -> CGImage {
    cgImg(tone(loadPix(path), sat: sat, gamma: gamma, gain: gain, tint: tint))
}
/// Titre d'horreur : encre rouge sourde éraflée, ombre noire décalée.
func horrorTitle(_ s: Surface, _ text: String, _ f: CTFont, x: CGFloat, base: CGFloat, kern: CGFloat, seed: Int) {
    let keep = TEXT_BOXES
    let m = textMask(s.w, s.h, text, f, x, base, kern: kern)
    TEXT_BOXES = keep
    s.multiply(blurM(shiftM(m, s.w, s.h, 3, 4), s.w, s.h, 4), C3(0, 0, 0), 0.8)
    var mm = m
    for i in 0..<mm.count where mm[i] > 0 {
        let xx = Float(i % s.w), yy = Float(i / s.w)
        let scratch = sstep(0.70, 0.80, fbm(xx / 2.5, yy / 26, seed)) * 0.55
        let shade = 0.88 + 0.24 * (1 - yy.truncatingRemainder(dividingBy: 200) / 200) * fbm(xx / 50, yy / 50, seed + 2)
        mm[i] *= (1 - scratch)
        _ = shade
    }
    s.paint(mm, blood)
    // reflet sombre en bas des lettres
    var lo = [Float](repeating: 0, count: m.count)
    let b = inkBox(text, f, x, base, kern: kern)
    for i in 0..<m.count where mm[i] > 0 { let yy = CGFloat(i / s.w); lo[i] = mm[i] * Float(max(0, (yy - b.midY) / (b.height / 2))) }
    s.multiply(lo, C3(70, 30, 26), 0.55)
    TEXT_BOXES.append((text, b))
}
/// Pastille de location ronde, un peu passée.
func sticker(_ s: Surface, c: CGPoint, r: CGFloat, top: String, big: String, seed: Int) {
    let ctx = s.ctx
    let m = drawMask(s.w, s.h) { k in k.fillEllipse(in: R(c.x - r, c.y - r, 2 * r, 2 * r)) }
    s.multiply(shiftM(blurM(m, s.w, s.h, 4), s.w, s.h, 2, 3), C3(0, 0, 0), 0.6)
    s.paint(m, C3(178, 156, 104))
    var wear = m
    for i in 0..<wear.count where wear[i] > 0 { wear[i] *= sstep(0.60, 0.75, fbm(Float(i % s.w) / 5, Float(i / s.w) / 5, seed)) }
    s.paint(wear, C3(214, 204, 178), 0.6)
    ctx.setStrokeColor(C3(80, 50, 36).cg(0.85)); ctx.setLineWidth(1.5)
    ctx.strokeEllipse(in: R(c.x - r + 5, c.y - r + 5, 2 * r - 10, 2 * r - 10))
    let f1 = font("BebasNeue-Regular", r * 0.30), f2 = font("BebasNeue-Regular", r * 0.52)
    let w1 = textW(top, f1, 1), w2 = textW(big, f2, 1)
    let k2 = min(1, (2 * r - 22) / w2)
    let f2b = k2 < 1 ? font("BebasNeue-Regular", r * 0.52 * k2) : f2
    drawT(ctx, top, f1, C3(70, 40, 30).cg(), c.x - w1 / 2, c.y - r * 0.12, kern: 1)
    drawT(ctx, big, f2b, C3(110, 40, 32).cg(), c.x - textW(big, f2b, 1) / 2, c.y + r * 0.42, kern: 1)
}

// ------------------------------------------------------------------------------------------------ 3 : bannière
func banner3(_ L: Lang) -> Surface {
    let W = 1280, H = 400
    let s = sleeveSurface(W, H, seed: 61, glow: CGPoint(x: 930, y: 120), glowR: 520)
    // la horde, derrière, dans le froid
    s.draw(layer(RENDERS + "s3_bg_banner.png", .zero, sat: 0.55, gain: 1.25, gamma: 0.9, tint: C3(0.86, 0.92, 1.05)),
           R(560, -52, 720, 400), alpha: 0.85)
    fog(s, top: 150, bottom: 400, op: 0.55, seed: 7)
    // le tanneur
    s.draw(layer(RENDERS + "s3_fg_banner.png", .zero, sat: 0.85, gain: 1.12, gamma: 0.95), R(548, 6, 720, 400))
    s.shade { x, y, r, g, b in          // le bas du poncho s'enfonce dans le noir : le regard va au masque
        let k = 1 - 0.55 * sstep(230, 400, Float(y)) * sstep(560, 760, Float(x))
        r *= k; g *= k; b *= k
    }
    // fondu vers le texte, à gauche
    s.shade { x, _, r, g, b in
        let t = sstep(520, 700, Float(x)); let k = 0.18 + 0.82 * t
        r = sleeve.r + (r - sleeve.r) * k; g = sleeve.g + (g - sleeve.g) * k; b = sleeve.b + (b - sleeve.b) * k
    }
    let c = s.ctx
    var tsz: CGFloat = 25
    while textW(L.vhsTop, font("BebasNeue-Regular", tsz), 2.6) > 474 { tsz -= 0.5 }
    drawT(c, L.vhsTop, font("BebasNeue-Regular", tsz), bone.cg(0.92), 46, 62, kern: 2.6)
    let tf = fitCap(TITLE3, 92, "DEADHIDE", 520, kern: 2)
    horrorTitle(s, "DEADHIDE", tf, x: 42, base: 182, kern: 2, seed: 9)
    if let sub = L.sub { drawT(c, sub.uppercased(), font("BebasNeue-Regular", 24), bone.cg(0.75), 46 + textW("DEADHIDE", tf, 2) - textW(sub.uppercased(), font("BebasNeue-Regular", 24), 3), 214, kern: 3) }
    let bf = font("Oswald-Regular_Light", 20)
    var y: CGFloat = L.sub == nil ? 238 : 252
    for line in tagLines(L.tagline, bf, 500) { drawT(c, line, bf, bone.cg(0.9), 46, y); y += 28 }
    let pf = font("BebasNeue-Regular", 19)
    drawT(c, L.vhsPlace, pf, bone.cg(0.75), 46, 364, kern: 2.4)
    let fw = textW(L.foot, pf, 2.4)
    check(46 + textW(L.vhsPlace, pf, 2.4) + 30 < 520 - fw, "bannière 3 : pied trop long")
    drawT(c, L.foot, pf, bone.cg(0.55), 520 - fw, 364, kern: 2.4)
    c.setFillColor(blood.cg(0.85)); c.fill(R(46, 336, 474, 2))
    sticker(s, c: CGPoint(x: 1196, y: 316), r: 50, top: L.code == "fr" ? "COMPÉTENCE" : "NEW SKILL", big: L.code == "fr" ? "MIMÉTISME" : "MIMICRY", seed: 3)
    sleeveWear(s, seed: 5, creases: [(CGPoint(x: 0, y: 228), CGPoint(x: 1280, y: 236)), (CGPoint(x: 1218, y: 0), CGPoint(x: 1280, y: 70))])
    finish(s, amp: 4, seed: 59)
    capWhite(s, 220)
    return s
}

// ------------------------------------------------------------------------------------------------ 3 : carré
func square3() -> Surface {
    let W = 512, H = 512
    let s = sleeveSurface(W, H, seed: 67, glow: CGPoint(x: 256, y: 150), glowR: 330)
    s.draw(layer(RENDERS + "s3_bg_square.png", .zero, sat: 0.55, gain: 1.25, gamma: 0.9, tint: C3(0.86, 0.92, 1.05)),
           R(0, -40, 512, 512), alpha: 0.85)
    fog(s, top: 200, bottom: 470, op: 0.55, seed: 8)
    s.draw(layer(RENDERS + "s3_fg_square.png", .zero, sat: 0.85, gain: 1.12, gamma: 0.95), R(0, 20, 512, 512))
    // bas sombre pour le titre
    s.shade { _, y, r, g, b in
        let t = sstep(300, 420, Float(y)); let k = 1 - 0.72 * t
        r = sleeve.r + (r - sleeve.r) * k; g = sleeve.g + (g - sleeve.g) * k; b = sleeve.b + (b - sleeve.b) * k
    }
    let c = s.ctx
    let top = font("BebasNeue-Regular", 21)
    let tt = EN.vhsTop
    drawT(c, tt, top, bone.cg(0.92), 256 - textW(tt, top, 2.2) / 2, 40, kern: 2.2)
    let tf = fitCap(TITLE3, 78, "DEADHIDE", 440, kern: 2)
    let tw = textW("DEADHIDE", tf, 2)
    horrorTitle(s, "DEADHIDE", tf, x: 256 - tw / 2, base: 448, kern: 2, seed: 12)
    let pf = font("BebasNeue-Regular", 17)
    let line = EN.vhsPlace + "   ·   " + EN.foot
    drawT(c, line, pf, bone.cg(0.7), 256 - textW(line, pf, 2.4) / 2, 488, kern: 2.4)
    sticker(s, c: CGPoint(x: 438, y: 112), r: 44, top: "NEW SKILL", big: "MIMICRY", seed: 4)
    sleeveWear(s, seed: 6, creases: [(CGPoint(x: 0, y: 300), CGPoint(x: 512, y: 306))])
    finish(s, amp: 4, seed: 61)
    capWhite(s, 220)
    return s
}

// ------------------------------------------------------------------------------------------------ 3 : icône
func icon3() -> Surface {
    let N = 64
    let big = sleeveSurface(256, 256, seed: 71, glow: CGPoint(x: 128, y: 70), glowR: 220)
    big.draw(layer(RENDERS + "s3_icon.png", .zero, sat: 0.9, gain: 1.18, gamma: 0.9), R(-38, -8, 332, 332))
    let c = big.ctx
    c.setStrokeColor(blood.cg()); c.setLineWidth(8); c.stroke(R(10, 10, 236, 236))
    c.setStrokeColor(C3(16, 15, 15).cg()); c.setLineWidth(8); c.stroke(R(2, 2, 252, 252))
    let small = areaReduce(toPix(big), N, N)
    let s = Surface(N, N)
    s.draw(cgImg(small), R(0, 0, CGFloat(N), CGFloat(N)), nearest: true)
    return s
}
