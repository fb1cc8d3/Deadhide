// lib.swift : fonctions de base des images de publication de Deadhide (bannière, carré, icône).
// Couleurs, bruit, surfaces, flous, texte et lecture/écriture d'images reprises de
// ~/.claude/skills/pz-mod-docs/scripts/bannieres/make_banniere_chef.swift (série Knox), avec en plus : polices
// chargées depuis ../fonts (SIL OFL, voir manifest.md), choix d'une instance de police variable par son nom,
// réduction par moyenne de surface, pixel art (alpha tout ou rien, contour sombre de 1 px).
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

let SRGB = CGColorSpace(name: CGColorSpace.sRGB)!
func check(_ ok: @autoclosure () -> Bool, _ msg: @autoclosure () -> String) {
    if !ok() { FileHandle.standardError.write(("erreur : " + msg() + "\n").data(using: .utf8)!); exit(1) }
}

// ------------------------------------------------------------------------------------------------ couleurs, bruit
struct C3 {
    var r: Float, g: Float, b: Float
    init(_ r: Float, _ g: Float, _ b: Float) { self.r = r; self.g = g; self.b = b }
    init(hex: UInt32) { r = Float((hex >> 16) & 255); g = Float((hex >> 8) & 255); b = Float(hex & 255) }
    func mix(_ o: C3, _ t: Float) -> C3 { C3(r + (o.r - r) * t, g + (o.g - g) * t, b + (o.b - b) * t) }
    func mul(_ k: Float) -> C3 { C3(r * k, g * k, b * k) }
    func cg(_ a: CGFloat = 1) -> CGColor {
        CGColor(colorSpace: SRGB, components: [CGFloat(r / 255), CGFloat(g / 255), CGFloat(b / 255), a])!
    }
}
let WHITE = C3(255, 255, 255)
@inline(__always) func clamp01(_ x: Float) -> Float { min(1, max(0, x)) }
@inline(__always) func sstep(_ a: Float, _ b: Float, _ x: Float) -> Float { let t = clamp01((x - a) / (b - a)); return t * t * (3 - 2 * t) }
@inline(__always) func u8(_ x: Float) -> UInt8 { UInt8(max(0, min(255, x.rounded()))) }
@inline(__always) func lum(_ r: Float, _ g: Float, _ b: Float) -> Float { 0.2126 * r + 0.7152 * g + 0.0722 * b }
func R(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect { CGRect(x: x, y: y, width: w, height: h) }

@inline(__always) func hsh(_ x: Int, _ y: Int, _ s: Int) -> Float {
    var h = UInt64(bitPattern: Int64(x &* 374_761_393 &+ y &* 668_265_263 &+ s &* 1_442_695_041))
    h = (h ^ (h >> 13)) &* 1_274_126_177
    h ^= h >> 16
    return Float(h & 0xFFFFFF) / 16_777_215
}
func vnoise(_ x: Float, _ y: Float, _ s: Int) -> Float {
    let xf = x.rounded(.down), yf = y.rounded(.down)
    let ix = Int(xf), iy = Int(yf), fx = x - xf, fy = y - yf
    let u = fx * fx * (3 - 2 * fx), v = fy * fy * (3 - 2 * fy)
    let a = hsh(ix, iy, s), b = hsh(ix + 1, iy, s), c = hsh(ix, iy + 1, s), d = hsh(ix + 1, iy + 1, s)
    return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v
}
func fbm(_ x: Float, _ y: Float, _ s: Int, _ oct: Int = 4) -> Float {
    var t: Float = 0, amp: Float = 0.5, f: Float = 1, tot: Float = 0
    for i in 0..<oct { t += amp * vnoise(x * f, y * f, s &+ i &* 17); tot += amp; f *= 2; amp *= 0.5 }
    return t / tot
}
/// Voronoï : (F1, F2) distances aux deux germes les plus proches (cellules d'une peau tannée).
func voronoi(_ x: Float, _ y: Float, _ s: Int) -> (Float, Float) {
    let ix = Int(x.rounded(.down)), iy = Int(y.rounded(.down))
    var f1: Float = 9, f2: Float = 9
    for j in -1...1 { for i in -1...1 {
        let cx = Float(ix + i) + hsh(ix + i, iy + j, s), cy = Float(iy + j) + hsh(ix + i, iy + j, s &+ 7)
        let d = ((cx - x) * (cx - x) + (cy - y) * (cy - y)).squareRoot()
        if d < f1 { f2 = f1; f1 = d } else if d < f2 { f2 = d }
    } }
    return (f1, f2)
}

// ------------------------------------------------------------------------------------------------ surfaces et masques
/// Image RGBA prémultipliée, coordonnées en haut à gauche (y vers le bas).
final class Surface {
    let w: Int, h: Int, ctx: CGContext, px: UnsafeMutablePointer<UInt8>, bpr: Int
    init(_ w: Int, _ h: Int, _ bg: C3? = nil) {
        self.w = w; self.h = h
        ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: SRGB,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        bpr = ctx.bytesPerRow
        px = ctx.data!.bindMemory(to: UInt8.self, capacity: bpr * h)
        ctx.translateBy(x: 0, y: CGFloat(h)); ctx.scaleBy(x: 1, y: -1)
        ctx.interpolationQuality = .high
        if let bg = bg { ctx.setFillColor(bg.cg()); ctx.fill(R(0, 0, CGFloat(w), CGFloat(h))) }
    }
    var image: CGImage { ctx.makeImage()! }
    func alpha() -> [Float] {
        var m = [Float](repeating: 0, count: w * h)
        for y in 0..<h { let row = px + y * bpr; for x in 0..<w { m[y * w + x] = Float(row[x * 4 + 3]) / 255 } }
        return m
    }
    func lumMap() -> [Float] {
        var m = [Float](repeating: 0, count: w * h)
        for y in 0..<h { let row = px + y * bpr; for x in 0..<w { let p = row + x * 4; m[y * w + x] = lum(Float(p[0]), Float(p[1]), Float(p[2])) } }
        return m
    }
    func shade(_ f: (Int, Int, inout Float, inout Float, inout Float) -> Void) {
        for y in 0..<h {
            let row = px + y * bpr
            for x in 0..<w {
                let p = row + x * 4
                var r = Float(p[0]), g = Float(p[1]), b = Float(p[2])
                f(x, y, &r, &g, &b)
                p[0] = u8(r); p[1] = u8(g); p[2] = u8(b)
            }
        }
    }
    func paint(_ m: [Float], _ c: C3, _ op: Float = 1) {
        for y in 0..<h {
            let row = px + y * bpr
            for x in 0..<w {
                let a = m[y * w + x] * op
                if a < 0.002 { continue }
                let p = row + x * 4
                p[0] = u8(Float(p[0]) + (c.r - Float(p[0])) * a)
                p[1] = u8(Float(p[1]) + (c.g - Float(p[1])) * a)
                p[2] = u8(Float(p[2]) + (c.b - Float(p[2])) * a)
            }
        }
    }
    /// Multiplie par une couleur à travers un masque (encre, ombre, tache).
    func multiply(_ m: [Float], _ c: C3, _ op: Float = 1) {
        for y in 0..<h {
            let row = px + y * bpr
            for x in 0..<w {
                let a = m[y * w + x] * op
                if a < 0.002 { continue }
                let p = row + x * 4
                p[0] = u8(Float(p[0]) * (1 - a + a * c.r / 255))
                p[1] = u8(Float(p[1]) * (1 - a + a * c.g / 255))
                p[2] = u8(Float(p[2]) * (1 - a + a * c.b / 255))
            }
        }
    }
    func draw(_ img: CGImage, _ r: CGRect, nearest: Bool = false, alpha: CGFloat = 1) {
        ctx.saveGState(); ctx.interpolationQuality = nearest ? .none : .high; ctx.setAlpha(alpha)
        ctx.translateBy(x: r.minX, y: r.maxY); ctx.scaleBy(x: 1, y: -1)
        ctx.draw(img, in: R(0, 0, r.width, r.height)); ctx.restoreGState()
    }
}

func boxBlur(_ src: [Float], _ w: Int, _ h: Int, _ r: Int) -> [Float] {
    if r <= 0 { return src }
    var tmp = [Float](repeating: 0, count: w * h), out = tmp
    let inv = 1 / Float(2 * r + 1)
    src.withUnsafeBufferPointer { s in
        tmp.withUnsafeMutableBufferPointer { t in
            for y in 0..<h {
                let o = y * w; var acc: Float = 0
                for i in -r...r { acc += s[o + min(w - 1, max(0, i))] }
                for x in 0..<w { t[o + x] = acc * inv; acc += s[o + min(w - 1, x + r + 1)] - s[o + max(0, x - r)] }
            }
        }
    }
    tmp.withUnsafeBufferPointer { t in
        out.withUnsafeMutableBufferPointer { u in
            for x in 0..<w {
                var acc: Float = 0
                for i in -r...r { acc += t[min(h - 1, max(0, i)) * w + x] }
                for y in 0..<h { u[y * w + x] = acc * inv; acc += t[min(h - 1, y + r + 1) * w + x] - t[max(0, y - r) * w + x] }
            }
        }
    }
    return out
}
func blurM(_ m: [Float], _ w: Int, _ h: Int, _ r: Int) -> [Float] {
    var a = m; let rr = max(1, r / 2); for _ in 0..<3 { a = boxBlur(a, w, h, rr) }; return a
}
func shiftM(_ m: [Float], _ w: Int, _ h: Int, _ dx: Int, _ dy: Int) -> [Float] {
    var o = [Float](repeating: 0, count: w * h)
    for y in 0..<h {
        let sy = y - dy; if sy < 0 || sy >= h { continue }
        for x in 0..<w { let sx = x - dx; if sx >= 0 && sx < w { o[y * w + x] = m[sy * w + sx] } }
    }
    return o
}
/// Masque d'un dessin CoreGraphics (blanc sur transparent).
func drawMask(_ w: Int, _ h: Int, _ f: (CGContext) -> Void) -> [Float] {
    let L = Surface(w, h); L.ctx.setFillColor(WHITE.cg()); L.ctx.setStrokeColor(WHITE.cg()); f(L.ctx); return L.alpha()
}

// ------------------------------------------------------------------------------------------------ texte
var FONTS: [String: CTFontDescriptor] = [:]
func loadFonts(_ dir: String) {
    let fm = FileManager.default
    for sub in ((try? fm.contentsOfDirectory(atPath: dir)) ?? []).sorted() {
        for f in ((try? fm.contentsOfDirectory(atPath: dir + "/" + sub)) ?? []) where f.hasSuffix(".ttf") {
            let url = URL(fileURLWithPath: dir + "/" + sub + "/" + f) as CFURL
            CTFontManagerRegisterFontsForURL(url, .process, nil)
            for d in (CTFontManagerCreateFontDescriptorsFromURL(url) as? [CTFontDescriptor]) ?? [] {
                if let n = CTFontDescriptorCopyAttribute(d, kCTFontNameAttribute) as? String { FONTS[n] = d }
            }
        }
    }
}
func font(_ name: String, _ size: CGFloat) -> CTFont {
    guard let d = FONTS[name] else { check(false, "police absente : \(name)"); fatalError() }
    return CTFontCreateWithFontDescriptor(d, size, nil)
}
func capH(_ f: CTFont) -> CGFloat {
    var ch: UniChar = 72, g: CGGlyph = 0, r = CGRect.zero
    CTFontGetGlyphsForCharacters(f, &ch, &g, 1); CTFontGetBoundingRectsForGlyphs(f, .horizontal, &g, &r, 1)
    return r.maxY
}
/// Police dont la hauteur des capitales vaut cap px.
func fontCap(_ name: String, _ cap: CGFloat) -> CTFont { font(name, 100 * cap / capH(font(name, 100))) }
func ctLine(_ s: String, _ f: CTFont, _ col: CGColor, kern: CGFloat = 0) -> CTLine {
    let a: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): f,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): col,
        NSAttributedString.Key(kCTKernAttributeName as String): kern,
    ]
    return CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: a) as CFAttributedString)
}
func textW(_ s: String, _ f: CTFont, _ kern: CGFloat = 0) -> CGFloat {
    CGFloat(CTLineGetTypographicBounds(ctLine(s, f, WHITE.cg(), kern: kern), nil, nil, nil)) - (s.isEmpty ? 0 : kern)
}
/// Boîte d'encre réelle d'une ligne (pour vérifier qu'aucun texte n'est coupé ni ne chevauche).
func inkBox(_ s: String, _ f: CTFont, _ x: CGFloat, _ base: CGFloat, kern: CGFloat = 0) -> CGRect {
    let b = CTLineGetImageBounds(ctLine(s, f, WHITE.cg(), kern: kern), nil)
    return R(x + b.minX, base - b.maxY, b.width, b.height)
}
var TEXT_BOXES: [(String, CGRect)] = []
func drawT(_ ctx: CGContext, _ s: String, _ f: CTFont, _ col: CGColor, _ x: CGFloat, _ base: CGFloat, kern: CGFloat = 0) {
    let l = ctLine(s, f, col, kern: kern)
    ctx.saveGState()
    ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
    ctx.textPosition = CGPoint(x: x, y: base)
    CTLineDraw(l, ctx)
    ctx.restoreGState()
    TEXT_BOXES.append((s, inkBox(s, f, x, base, kern: kern)))
}
/// Texte tourné (en degrés) autour de son point de départ.
func drawTR(_ ctx: CGContext, _ s: String, _ f: CTFont, _ col: CGColor, _ x: CGFloat, _ base: CGFloat, deg: CGFloat, kern: CGFloat = 0) {
    ctx.saveGState(); ctx.translateBy(x: x, y: base); ctx.rotate(by: deg * .pi / 180)
    let l = ctLine(s, f, col, kern: kern)
    ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1); ctx.textPosition = .zero; CTLineDraw(l, ctx)
    ctx.restoreGState()
}
func textMask(_ w: Int, _ h: Int, _ s: String, _ f: CTFont, _ x: CGFloat, _ base: CGFloat, kern: CGFloat = 0, deg: CGFloat = 0) -> [Float] {
    drawMask(w, h) { c in
        if deg == 0 { drawT(c, s, f, WHITE.cg(), x, base, kern: kern) } else { drawTR(c, s, f, WHITE.cg(), x, base, deg: deg, kern: kern) }
    }
}
func wrapWords(_ words: [String], _ f: CTFont, _ maxW: CGFloat) -> [String] {
    var lines: [String] = [], cur = ""
    for word in words {
        let t = cur.isEmpty ? word : cur + " " + word
        if textW(t, f) <= maxW || cur.isEmpty { cur = t } else { lines.append(cur); cur = word }
    }
    if !cur.isEmpty { lines.append(cur) }
    return lines
}
/// Lignes équilibrées : même nombre de lignes que le retour simple, mais la plus petite largeur possible.
func balanced(_ s: String, _ f: CTFont, _ maxW: CGFloat) -> [String] {
    let words = s.split(separator: " ").map(String.init)
    let n = wrapWords(words, f, maxW).count
    if n <= 1 { return wrapWords(words, f, maxW) }
    var lo: CGFloat = 0, hi = maxW
    for _ in 0..<22 { let mid = (lo + hi) / 2; if wrapWords(words, f, mid).count <= n { hi = mid } else { lo = mid } }
    return wrapWords(words, f, hi)
}

// ------------------------------------------------------------------------------------------------ images
struct Pix { var w: Int, h: Int, d: [UInt8] }  // RGBA non prémultiplié, ligne 0 en haut
func loadPix(_ path: String) -> Pix {
    guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let im = CGImageSourceCreateImageAtIndex(src, 0, nil) else { fatalError("image illisible : \(path)") }
    let w = im.width, h = im.height
    var d = [UInt8](repeating: 0, count: w * h * 4)
    d.withUnsafeMutableBytes { buf in
        let c = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: SRGB,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.draw(im, in: R(0, 0, CGFloat(w), CGFloat(h)))
    }
    for i in stride(from: 0, to: d.count, by: 4) {
        let a = Int(d[i + 3]); if a > 0 && a < 255 { for k in 0..<3 { d[i + k] = UInt8(min(255, Int(d[i + k]) * 255 / a)) } }
    }
    return Pix(w: w, h: h, d: d)
}
func cgImg(_ p: Pix) -> CGImage {
    CGImage(width: p.w, height: p.h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: p.w * 4, space: SRGB,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
            provider: CGDataProvider(data: Data(p.d) as CFData)!, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
}
func crop(_ p: Pix, _ x0: Int, _ y0: Int, _ w: Int, _ h: Int) -> Pix {
    var d = [UInt8](repeating: 0, count: w * h * 4)
    for y in 0..<h { for x in 0..<w {
        let sx = x0 + x, sy = y0 + y
        if sx < 0 || sy < 0 || sx >= p.w || sy >= p.h { continue }
        for k in 0..<4 { d[(y * w + x) * 4 + k] = p.d[(sy * p.w + sx) * 4 + k] }
    } }
    return Pix(w: w, h: h, d: d)
}
func toSurface(_ p: Pix) -> Surface { let s = Surface(p.w, p.h); s.draw(cgImg(p), R(0, 0, CGFloat(p.w), CGFloat(p.h))); return s }
func toPix(_ s: Surface) -> Pix {
    var d = [UInt8](repeating: 0, count: s.w * s.h * 4)
    for y in 0..<s.h { for x in 0..<s.w {
        let p = s.px + y * s.bpr + x * 4, a = Int(p[3]), o = (y * s.w + x) * 4
        d[o + 3] = p[3]
        for k in 0..<3 { d[o + k] = a > 0 ? UInt8(min(255, Int(p[k]) * 255 / a)) : 0 }
    } }
    return Pix(w: s.w, h: s.h, d: d)
}
/// Réduction par moyenne de surface (pondérée par l'alpha) : la réduction d'une grande image en petite icône.
func areaReduce(_ p: Pix, _ ow: Int, _ oh: Int) -> Pix {
    var d = [UInt8](repeating: 0, count: ow * oh * 4)
    let sx = Double(p.w) / Double(ow), sy = Double(p.h) / Double(oh)
    for y in 0..<oh { for x in 0..<ow {
        let x0 = Double(x) * sx, x1 = x0 + sx, y0 = Double(y) * sy, y1 = y0 + sy
        var acc = [Double](repeating: 0, count: 4), wt = 0.0
        var yy = Int(y0)
        while Double(yy) < y1 && yy < p.h {
            let wy = min(Double(yy + 1), y1) - max(Double(yy), y0)
            var xx = Int(x0)
            while Double(xx) < x1 && xx < p.w {
                let wx = min(Double(xx + 1), x1) - max(Double(xx), x0)
                let i = (yy * p.w + xx) * 4, a = Double(p.d[i + 3]) / 255, ww = wx * wy
                for k in 0..<3 { acc[k] += Double(p.d[i + k]) * a * ww }
                acc[3] += a * ww; wt += ww
                xx += 1
            }
            yy += 1
        }
        let o = (y * ow + x) * 4
        if acc[3] > 1e-6 { for k in 0..<3 { d[o + k] = UInt8(max(0, min(255, (acc[k] / acc[3]).rounded()))) } }
        d[o + 3] = UInt8(max(0, min(255, (acc[3] / max(wt, 1e-9) * 255).rounded())))
    } }
    return Pix(w: ow, h: oh, d: d)
}
func tone(_ p: Pix, sat: Float = 1, gamma: Float = 1, gain: Float = 1, lift: Float = 0, tint: C3 = C3(1, 1, 1)) -> Pix {
    var o = p
    for i in stride(from: 0, to: p.d.count, by: 4) {
        var r = Float(p.d[i]), g = Float(p.d[i + 1]), b = Float(p.d[i + 2])
        let l = lum(r, g, b)
        r = l + (r - l) * sat; g = l + (g - l) * sat; b = l + (b - l) * sat
        if gamma != 1 { r = 255 * powf(max(0, r) / 255, gamma); g = 255 * powf(max(0, g) / 255, gamma); b = 255 * powf(max(0, b) / 255, gamma) }
        o.d[i] = u8(r * gain * tint.r + lift); o.d[i + 1] = u8(g * gain * tint.g + lift); o.d[i + 2] = u8(b * gain * tint.b + lift)
    }
    return o
}

// ------------------------------------------------------------------------------------------------ finition, sortie
/// Grain fin : bruit de luminance à 3 niveaux par pixel (pz_style : grain >= 4), couleurs arrondies au pas de 2.
func finish(_ s: Surface, amp: Float, seed: Int, block: Int = 1) {
    s.shade { x, y, r, g, b in
        let h = hsh(x / block, y / block, seed)
        let n: Float = h < 0.25 ? -amp : (h > 0.75 ? amp : 0)
        r = ((r + n) / 2).rounded() * 2; g = ((g + n) / 2).rounded() * 2; b = ((b + n) / 2).rounded() * 2
    }
}
/// Pas de blanc pur (style-pz.md règle 3) : luminance plafonnée.
func capWhite(_ s: Surface, _ maxL: Float = 226) {
    s.shade { _, _, r, g, b in
        let l = lum(r, g, b); if l > maxL { let k = maxL / l; r *= k; g *= k; b *= k }
    }
}
func savePNG(_ s: Surface, _ path: String) {
    let c = CGContext(data: nil, width: s.w, height: s.h, bitsPerComponent: 8, bytesPerRow: 0, space: SRGB,
                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.draw(s.image, in: R(0, 0, CGFloat(s.w), CGFloat(s.h)))
    let dst = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dst, c.makeImage()!, nil)
    check(CGImageDestinationFinalize(dst), "écriture impossible : \(path)")
}
func saveRGBA(_ s: Surface, _ path: String) {
    let dst = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dst, s.image, nil)
    check(CGImageDestinationFinalize(dst), "écriture impossible : \(path)")
}
func fileSize(_ path: String) -> Int { ((try? FileManager.default.attributesOfItem(atPath: path)[.size]) as? Int) ?? 0 }

/// Vérifie qu'aucune boîte de texte ne sort de l'image (marge m) ni n'en chevauche une autre.
func checkText(_ name: String, _ W: Int, _ H: Int, margin: CGFloat = 6) {
    for (s, b) in TEXT_BOXES {
        if b.minX < margin || b.minY < margin || b.maxX > CGFloat(W) - margin || b.maxY > CGFloat(H) - margin {
            print("  !! \(name) : texte au bord ou coupé : « \(s) » \(b)")
        }
    }
    for i in 0..<TEXT_BOXES.count { for j in (i + 1)..<max(i + 1, TEXT_BOXES.count) {
        let a = TEXT_BOXES[i].1.insetBy(dx: 1, dy: 1), b = TEXT_BOXES[j].1.insetBy(dx: 1, dy: 1)
        if a.intersects(b) { print("  !! \(name) : textes qui se chevauchent : « \(TEXT_BOXES[i].0) » et « \(TEXT_BOXES[j].0) »") }
    } }
    TEXT_BOXES.removeAll()
}

/// Accroche coupée après les deux-points quand les deux moitiés tiennent sur une ligne chacune.
func tagLines(_ s: String, _ f: CTFont, _ maxW: CGFloat) -> [String] {
    for sep in ["\u{00A0}: ", ": "] {
        if let r = s.range(of: sep) {
            let a = String(s[..<r.upperBound]).trimmingCharacters(in: .whitespaces), b = String(s[r.upperBound...])
            if textW(a, f) <= maxW && textW(b, f) <= maxW { return [a, b] }
        }
    }
    return balanced(s, f, maxW)
}
/// Toutes les boîtes de texte dessinées jusqu'ici doivent être dans r (un panneau, une page).
func checkWithin(_ name: String, _ r: CGRect) {
    for (s, b) in TEXT_BOXES where !r.contains(b) { print("  !! \(name) : texte hors de son cadre : « \(s) » \(b) hors de \(r)") }
}
func trim(_ p: Pix, _ thr: UInt8 = 12, _ pad: Int = 0) -> Pix {
    var x0 = p.w, y0 = p.h, x1 = -1, y1 = -1
    for y in 0..<p.h { for x in 0..<p.w where p.d[(y * p.w + x) * 4 + 3] > thr { x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } }
    x0 = max(0, x0 - pad); y0 = max(0, y0 - pad); x1 = min(p.w - 1, x1 + pad); y1 = min(p.h - 1, y1 + pad)
    return crop(p, x0, y0, x1 - x0 + 1, y1 - y0 + 1)
}

/// Police à la hauteur de capitales cap, réduite pour que le texte tienne dans maxW.
func fitCap(_ name: String, _ cap: CGFloat, _ text: String, _ maxW: CGFloat, kern: CGFloat = 0) -> CTFont {
    let f = fontCap(name, cap), w = textW(text, f, kern)
    return w <= maxW ? f : fontCap(name, cap * maxW / w)
}
