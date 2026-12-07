// sheets.swift : planches de comparaison des 3 versions (bannières EN + FR, carrés, icônes en vrai et x4 au pixel près).
import CoreGraphics
import CoreText
import Foundation

private let sheetBg = C3(30, 29, 28)
private let sheetInk = C3(222, 216, 202)
private let sheetDim = C3(150, 145, 135)
private let names = ["1 · scène dans le jeu", "2 · registre du tanneur", "3 · jaquette VHS 1993"]

private func img(_ path: String) -> CGImage { cgImg(loadPix(path)) }
private func label(_ s: Surface, _ t: String, _ x: CGFloat, _ base: CGFloat, size: CGFloat = 20, dim: Bool = false) {
    drawT(s.ctx, t, font(dim ? "NotoSans-Regular" : "NotoSans-SemiBold", size), (dim ? sheetDim : sheetInk).cg(), x, base)
}

func sheets() {
    let pad: CGFloat = 24, head: CGFloat = 40

    // Bannières : une ligne par version, anglais à gauche et français à droite, en taille réelle.
    do {
        let W = Int(pad * 3 + 1280 * 2), H = Int(pad + 30 + 3 * (head + 400) + pad)
        let s = Surface(W, H, sheetBg)
        label(s, "banniere.png (EN)", pad, pad + 20, size: 18, dim: true)
        label(s, "banniere.fr.png (FR)", pad * 2 + 1280, pad + 20, size: 18, dim: true)
        for i in 0..<3 {
            let y = pad + 30 + CGFloat(i) * (head + 400)
            label(s, names[i], pad, y + 28, size: 22)
            s.draw(img(ROOT + "/\(i + 1)/banniere.png"), R(pad, y + head, 1280, 400))
            s.draw(img(ROOT + "/\(i + 1)/banniere.fr.png"), R(pad * 2 + 1280, y + head, 1280, 400))
        }
        savePNG(s, ROOT + "/compare_banniere.png")
        print("compare_banniere -> \(W) x \(H)")
    }

    // Carrés du Workshop (preview.png = poster.png), en taille réelle.
    do {
        let W = Int(pad * 4 + 512 * 3), H = Int(pad + head + 512 + pad)
        let s = Surface(W, H, sheetBg)
        for i in 0..<3 {
            let x = pad + CGFloat(i) * (512 + pad)
            label(s, names[i], x, pad + 24, size: 22)
            s.draw(img(ROOT + "/\(i + 1)/preview.png"), R(x, pad + head, 512, 512))
        }
        savePNG(s, ROOT + "/compare_preview.png")
        print("compare_preview -> \(W) x \(H)")
    }

    // Icônes : x4 au plus proche voisin, puis en taille réelle sur fond sombre (inventaire) et sur fond clair.
    do {
        let col: CGFloat = 320, W = Int(pad + 3 * (col + pad)), H = Int(pad + head + 256 + 24 + 64 + 40 + pad)
        let s = Surface(W, H, sheetBg)
        for i in 0..<3 {
            let x = pad + CGFloat(i) * (col + pad)
            label(s, names[i] + " (x4)", x, pad + 24, size: 20)
            let icon = img(ROOT + "/\(i + 1)/icon.png")
            s.ctx.setFillColor(C3(64, 62, 58).cg()); s.ctx.fill(R(x, pad + head, 256, 256))
            s.draw(icon, R(x, pad + head, 256, 256), nearest: true)
            let y1 = pad + head + 256 + 24
            s.ctx.setFillColor(C3(24, 23, 22).cg()); s.ctx.fill(R(x, y1, 64, 64))
            s.ctx.setStrokeColor(C3(112, 108, 100).cg()); s.ctx.setLineWidth(1); s.ctx.stroke(R(x - 0.5, y1 - 0.5, 65, 65))
            s.draw(icon, R(x, y1, 64, 64), nearest: true)
            s.ctx.setFillColor(C3(176, 170, 158).cg()); s.ctx.fill(R(x + 80, y1, 64, 64))
            s.draw(icon, R(x + 80, y1, 64, 64), nearest: true)
            s.draw(icon, R(x + 160, y1 + 16, 32, 32))
            label(s, "x1 sur sombre · x1 sur clair · 32 px", x, y1 + 64 + 26, size: 13, dim: true)
        }
        savePNG(s, ROOT + "/compare_icon.png")
        print("compare_icon -> \(W) x \(H)")
    }
}
