// v1.swift : version 1, « dans l'esprit du jeu ». Une vraie scène à l'échelle du jeu : sol d'herbe fait des tuiles
// du jeu (Tiles2x.floor.pack, Tiles2x.pack, agrandies 1,5 fois comme un zoom du jeu), personnages rendus par Blender
// (figures.py : corps, vêtements et animations du jeu, masque et poncho de la version A), et un panneau sombre comme
// ceux de l'interface du jeu, avec les icônes A dans des cases d'inventaire. Polices : Oswald (titre), Noto Sans.
import CoreGraphics
import CoreText
import Foundation

var _tiles: [String: CGImage] = [:]
func tile(_ n: String) -> CGImage {
    if let t = _tiles[n] { return t }
    let t = cgImg(loadPix(TILES + n + ".png")); _tiles[n] = t; return t
}
/// Sol isométrique : la case (i, j) a son coin du haut en (ox + hw (j - i), oy + hh (i + j)) ; tw = largeur d'une case.
struct Grid {
    let ox: CGFloat, oy: CGFloat, tw: CGFloat
    var hw: CGFloat { tw / 2 }
    var hh: CGFloat { tw / 4 }
    func top(_ i: Int, _ j: Int) -> CGPoint { CGPoint(x: ox + hw * CGFloat(j - i), y: oy + hh * CGFloat(i + j)) }
    /// Cadre du sprite (128 x 256 en 2x, losange en bas) posé sur la case.
    func frame(_ i: Int, _ j: Int, _ img: CGImage) -> CGRect {
        let s = tw / 128, t = top(i, j)
        return R(t.x - 64 * s, t.y - 192 * s, CGFloat(img.width) * s, CGFloat(img.height) * s)
    }
    func cells(_ W: Int, _ H: Int) -> [(Int, Int)] {
        var out: [(Int, Int)] = []
        let u0 = Int(((-ox) / hw).rounded(.down)) - 3, u1 = Int(((CGFloat(W) - ox) / hw).rounded(.up)) + 3
        let v0 = Int(((-oy) / hh).rounded(.down)) - 4, v1 = Int(((CGFloat(H) - oy) / hh).rounded(.up)) + 2
        for v in v0...v1 { for u in u0...u1 where (u - v) % 2 == 0 { out.append(((v - u) / 2, (u + v) / 2)) } }
        return out
    }
}
func grassGround(_ W: Int, _ H: Int, _ g: Grid, seed: Int) -> Surface {
    let s = Surface(W, H, C3(60, 66, 38))
    let full = [0, 5, 6, 7]
    for (i, j) in g.cells(W, H) {
        let n = fbm(Float(i) * 0.33 + 3, Float(j) * 0.33 + 7, seed)
        let fam = n > 0.62 ? 32 : (n < 0.36 ? 48 : 16)
        let idx = fam + full[Int(hsh(i, j, seed + 1) * 4) % 4]
        let im = tile("blends_natural_01_\(idx)")
        s.draw(im, g.frame(i, j, im))
    }
    return s
}
func sprite(_ s: Surface, _ g: Grid, _ i: Int, _ j: Int, _ name: String, alpha: CGFloat = 1) {
    let im = tile(name); s.draw(im, g.frame(i, j, im), alpha: alpha)
}
/// Touffes d'herbe du jeu sur une partie des cases (sous les personnages).
func tufts(_ s: Surface, _ g: Grid, _ W: Int, _ H: Int, seed: Int, density: Float = 0.33, skip: Set<[Int]> = []) {
    let pool = [0, 1, 2, 3, 4, 5, 8, 9, 10, 11, 12, 13, 32, 33, 34, 35, 36, 37]
    for (i, j) in g.cells(W, H).sorted(by: { $0.0 + $0.1 < $1.0 + $1.1 }) where !skip.contains([i, j]) {
        if hsh(i, j, seed) < density {
            sprite(s, g, i, j, "e_newgrass_1_\(pool[Int(hsh(i, j, seed + 3) * Float(pool.count)) % pool.count])", alpha: 0.95)
        }
    }
}
/// Tache de sang du jeu, assombrie et désaturée (le sprite est rouge pur : le jeu le teinte).
func bloodSplat(_ s: Surface, _ c: CGPoint, _ name: String, scale: CGFloat, op: Float) {
    let im = tile(name)
    let m = drawMask(s.w, s.h) { k in
        k.saveGState(); k.translateBy(x: c.x - CGFloat(im.width) * scale / 2, y: c.y + CGFloat(im.height) * scale / 2)
        k.scaleBy(x: 1, y: -1); k.draw(im, in: R(0, 0, CGFloat(im.width) * scale, CGFloat(im.height) * scale)); k.restoreGState()
    }
    s.multiply(m, C3(96, 46, 40), op)
}

// ------------------------------------------------------------------------------------------------ panneau du jeu
let uiFill = C3(24, 23, 22), uiLine = C3(112, 108, 100), uiText = C3(222, 216, 202), uiSoft = C3(178, 173, 162)
func uiPanel(_ s: Surface, _ r: CGRect, op: CGFloat = 0.80) {
    let c = s.ctx
    c.setFillColor(uiFill.cg(op)); c.fill(r)
    c.setStrokeColor(uiLine.cg(0.95)); c.setLineWidth(1); c.stroke(r.insetBy(dx: 0.5, dy: 0.5))
    c.setStrokeColor(C3(0, 0, 0).cg(0.35)); c.stroke(r.insetBy(dx: 1.5, dy: 1.5))
}
/// Case d'inventaire du jeu avec une icône 32 px agrandie au plus proche voisin.
func slot(_ s: Surface, _ r: CGRect, _ icon: String) {
    let c = s.ctx
    c.setFillColor(C3(44, 42, 40).cg(0.92)); c.fill(r)
    c.setStrokeColor(C3(92, 88, 82).cg()); c.setLineWidth(1); c.stroke(r.insetBy(dx: 0.5, dy: 0.5))
    let p = trim(loadPix(VIS_A + "/icons/" + icon + ".png"))
    let k = min(2, floor((r.width - 6) / CGFloat(max(p.w, p.h))))
    let w = CGFloat(p.w) * k, h = CGFloat(p.h) * k
    s.draw(cgImg(p), R(r.midX - w / 2, r.midY - h / 2, w, h), nearest: true)
}

// ------------------------------------------------------------------------------------------------ 1 : bannière
func banner1(_ L: Lang) -> Surface {
    let W = 1280, H = 400
    let g = Grid(ox: 640, oy: 200, tw: 192)          // la cible de la caméra Blender (case 0, 0) au centre
    let s = grassGround(W, H, g, seed: 11)
    tufts(s, g, W, H, seed: 5, density: 0.30)
    // buissons du jeu au fond, derrière les personnages
    for (i, j, b) in [(-4, -1, 101), (-5, 1, 105), (-2, -4, 104), (-3, -3, 102), (-6, 2, 106), (1, -5, 101)] {
        sprite(s, g, i, j, "f_bushes_1_\(b)")
    }
    bloodSplat(s, CGPoint(x: 760, y: 372), "blood_floor_large_02", scale: 2.6, op: 0.75)
    bloodSplat(s, CGPoint(x: 880, y: 352), "blood_floor_small_03", scale: 2.0, op: 0.6)
    // personnages (Blender, même caméra que la grille)
    s.draw(cgImg(loadPix(RENDERS + "s1_banner.png")), R(0, 0, CGFloat(W), CGFloat(H)))
    // touffes devant (bas de l'image)
    for (i, j) in [(4, 1), (5, 0), (3, 3)] { sprite(s, g, i, j, "e_newgrass_1_\([25, 27, 33][abs(i + j) % 3])", alpha: 0.95) }
    // léger dégradé du soir et voile sous le panneau
    s.shade { x, y, r, gg, b in
        let t = Float(x) / Float(W)
        let k: Float = 0.86 + 0.14 * sstep(0.0, 0.55, t)
        r *= k * 1.01; gg *= k; b *= k * 0.97
    }
    // panneau
    let P = R(26, 26, 492, 348)
    uiPanel(s, P)
    let c = s.ctx
    let small = font("NotoSans-SemiBold", 12.5)
    let kick = L.sub.map { $0.uppercased() + " · " + L.kicker } ?? L.kicker
    drawT(c, kick, small, uiSoft.cg(), P.minX + 26, P.minY + 38, kern: 2.2)
    let tf = fontCap("Oswald-Regular_SemiBold", 66)
    drawT(c, "DEADHIDE", tf, uiText.cg(), P.minX + 23, P.minY + 120, kern: 3)
    c.setFillColor(uiLine.cg(0.8)); c.fill(R(P.minX + 26, P.minY + 140, P.width - 52, 1))
    let bf = font("NotoSans-Regular", 18.5)
    var y = P.minY + 176
    for line in tagLines(L.tagline, bf, P.width - 52) { drawT(c, line, bf, C3(205, 200, 189).cg(), P.minX + 26, y); y += 27 }
    // cases d'inventaire : peau fraîche, masque, poncho, registre
    let icons = ["Item_Deadhide_ZombieHide", "Item_Deadhide_HideMask", "Item_Deadhide_HidePoncho", "Item_Deadhide_TannersLedger"]
    for (k, ic) in icons.enumerated() { slot(s, R(P.minX + 26 + CGFloat(k) * 78, P.maxY - 26 - 72, 72, 72), ic) }
    let lf = font("NotoSans-Regular", 13.5)
    let lx = P.minX + 26 + 4 * 78 + 6
    let n = CGFloat(L.slotNote.count)
    for (k, t) in L.slotNote.enumerated() { drawT(c, t, lf, uiSoft.cg(), lx, P.maxY - 26 - 36 - (n - 1) * 9.5 + 4 + CGFloat(k) * 19) }
    checkWithin("banner1", P.insetBy(dx: 10, dy: 10))
    finish(s, amp: 3, seed: 41)
    capWhite(s)
    return s
}

// ------------------------------------------------------------------------------------------------ 1 : carré 512
func square1() -> Surface {
    let W = 512, H = 512
    let g = Grid(ox: 256, oy: 256, tw: 206.2)       // ppu 270 x T 0,54 x racine de 2
    let s = grassGround(W, H, g, seed: 23)
    tufts(s, g, W, H, seed: 9, density: 0.30)
    for (i, j, b) in [(-2, -2, 101), (-3, 0, 105), (0, -3, 104), (-1, -2, 102)] { sprite(s, g, i, j, "f_bushes_1_\(b)") }
    bloodSplat(s, CGPoint(x: 120, y: 470), "blood_floor_large_02", scale: 3.0, op: 0.75)
    s.draw(cgImg(loadPix(RENDERS + "s1_square.png")), R(0, 0, CGFloat(W), CGFloat(H)))
    let P = R(16, 16, 480, 124)
    uiPanel(s, P, op: 0.82)
    let c = s.ctx
    let tf = fontCap("Oswald-Regular_SemiBold", 54)
    let tw = textW("DEADHIDE", tf, 3)
    drawT(c, "DEADHIDE", tf, uiText.cg(), P.midX - tw / 2, P.minY + 74, kern: 3)
    let bf = font("NotoSans-Regular", 17)
    let t = "Skin the dead, wear the hide: zombies hesitate."
    drawT(c, t, bf, C3(205, 200, 189).cg(), P.midX - textW(t, bf) / 2, P.minY + 104)
    let small = font("NotoSans-SemiBold", 11)
    let foot = "PROJECT ZOMBOID · BUILD 42"
    let fw = textW(foot, small, 1.6)
    let F = R(CGFloat(W) - 16 - fw - 20, CGFloat(H) - 16 - 24, fw + 20, 24)
    uiPanel(s, F, op: 0.78)
    drawT(c, foot, small, uiSoft.cg(), F.minX + 10, F.minY + 16.5, kern: 1.6)
    finish(s, amp: 3, seed: 43)
    capWhite(s)
    return s
}

// ------------------------------------------------------------------------------------------------ 1 : icône 64
/// Pixel art à partir d'un rendu : réduction par moyenne, alpha tout ou rien, contour sombre de 1 px (style-pz.md § 6).
func pixelArt(_ p: Pix, _ ow: Int, _ oh: Int, outline: Float = 0.26, sharpen: Float = 0.35) -> Pix {
    var q = areaReduce(p, ow, oh)
    // accentuation douce (la réduction adoucit les coutures)
    let src = q
    for y in 1..<(oh - 1) { for x in 1..<(ow - 1) {
        let i = (y * ow + x) * 4; if src.d[i + 3] < 128 { continue }
        for k in 0..<3 {
            var s: Float = 0, n: Float = 0
            for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] { let j = ((y + dy) * ow + x + dx) * 4; if src.d[j + 3] >= 128 { s += Float(src.d[j + k]); n += 1 } }
            if n > 0 { q.d[i + k] = u8(Float(src.d[i + k]) * (1 + sharpen) - sharpen * s / n) }
        }
    } }
    for i in stride(from: 0, to: q.d.count, by: 4) { q.d[i + 3] = q.d[i + 3] >= 128 ? 255 : 0 }
    var o = q
    for y in 0..<oh { for x in 0..<ow {
        let i = (y * ow + x) * 4; if q.d[i + 3] == 0 { continue }
        var edge = false
        for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
            let xx = x + dx, yy = y + dy
            if xx < 0 || yy < 0 || xx >= ow || yy >= oh || q.d[(yy * ow + xx) * 4 + 3] == 0 { edge = true }
        }
        if edge { for k in 0..<3 { o.d[i + k] = u8(Float(q.d[i + k]) * outline + 6) } }
    } }
    return o
}
func icon1() -> Surface {
    let N = 64
    let s = Surface(N, N, C3(40, 38, 35))
    s.shade { x, y, r, g, b in let k = 1.06 - 0.16 * Float(y) / 64; r *= k; g *= k; b *= k * 0.98 }
    let p = loadPix(RENDERS + "s1_icon.png")
    let head = crop(p, 96, 40, 328, 372)
    let art = pixelArt(head, 52, 59)
    s.draw(cgImg(art), R(6, 5, 52, 59), nearest: true)
    let c = s.ctx
    c.setStrokeColor(C3(104, 99, 91).cg()); c.setLineWidth(1); c.stroke(R(0.5, 0.5, 63, 63))
    c.setStrokeColor(C3(18, 17, 16).cg()); c.stroke(R(1.5, 1.5, 61, 61))
    return s
}
