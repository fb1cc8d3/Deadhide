// main.swift : images de publication du mod Deadhide, 3 versions de chaque (bannière 1280 x 400 en anglais et en
// français, carré 512 x 512 pour preview.png / poster.png, icône 64 x 64 pour icon.png), puis les planches de
// comparaison. Rien n'est écrit dans le dépôt du mod.
//
//   cd scripts && swiftc -O lib.swift v1.swift v2.swift v3.swift sheets.swift main.swift -o ../work/publish
//   ../work/publish <dossier deadhide-publish>            (ONLY=banner1,icon2... pour n'en refaire que certaines)
//
// Entrées (lues seulement) : work/renders/*.png (Blender, scenes.py + figures.py), work/tiles/*.png (sprites du jeu,
// extract_tiles.py ; jamais livrés), ../deadhide-visuals/A (icônes et textures de la version A), fonts/ (OFL).
import Foundation

setvbuf(stdout, nil, _IOLBF, 0)
let ROOT = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".").standardizedFileURL.path
let WORK = ROOT + "/work"
let TILES = WORK + "/tiles/"
let RENDERS = WORK + "/renders/"
let VIS_A = (ROOT as NSString).deletingLastPathComponent + "/deadhide-visuals/A"
let ONLY: Set<String>? = ProcessInfo.processInfo.environment["ONLY"].map { Set($0.split(separator: ",").map(String.init)) }

struct Lang {
    let code: String, kicker: String, tagline: String, sub: String?, slotNote: [String]
    let ledger: String, notes: [String: String], vhsTop: String, vhsPlace: String, foot: String, date: String
}
let EN = Lang(code: "en", kicker: "PROJECT ZOMBOID · BUILD 42 MOD",
              tagline: "Skin the dead, tan their hide and wear it: zombies hesitate before they charge.",
              sub: nil, slotNote: ["Corpse Tanner,", "Mimicry skill"],
              ledger: "The Corpse Tanner's Ledger",
              notes: ["tally": "hesitated:", "fresh": "fresh: +30 %, rots in 2½ days", "rain": "rain: up to half the camo",
                      "run": "never run, never strike", "stitch": "cross-stitch, heavy thread", "crouch": "crouch: they wait longer",
                      "mask": "mask", "poncho": "poncho, 3 hides", "stare": "it stops and stares: up to 6 s"],
              vhsTop: "THEY STOP. THEY STARE. THEN THEY CHARGE.", vhsPlace: "KENTUCKY · JULY 1993",
              foot: "PROJECT ZOMBOID · BUILD 42", date: "Kentucky, July 1993")
let FR = Lang(code: "fr", kicker: "MOD PROJECT ZOMBOID · BUILD 42",
              tagline: "Dépecez les morts, tannez leur peau et portez-la\u{00A0}: les zombies hésitent avant de charger.",
              sub: "Peau-Morte", slotNote: ["Tanneur de", "cadavres,", "Mimétisme"],
              ledger: "Le registre du tanneur de cadavres",
              notes: ["tally": "ont hésité\u{00A0}:", "fresh": "fraîche\u{00A0}: +30\u{00A0}%, pourrit en 2 jours ½",
                      "rain": "pluie\u{00A0}: jusqu'à moitié moins", "run": "ne jamais courir ni frapper",
                      "stitch": "point de croix, fil épais", "crouch": "accroupi\u{00A0}: ils attendent plus",
                      "mask": "masque", "poncho": "poncho, 3 peaux", "stare": "il s'arrête et fixe\u{00A0}: jusqu'à 6 s"],
              vhsTop: "ILS S'ARRÊTENT. ILS FIXENT. PUIS ILS CHARGENT.", vhsPlace: "KENTUCKY · JUILLET 1993",
              foot: "PROJECT ZOMBOID · BUILD 42", date: "Kentucky, juillet 1993")

loadFonts(ROOT + "/fonts")
for v in ["1", "2", "3"] { try? FileManager.default.createDirectory(atPath: ROOT + "/" + v, withIntermediateDirectories: true) }

func out(_ name: String, _ path: String, _ make: () -> Surface, rgba: Bool = false) {
    if let o = ONLY, !o.contains(name) { return }
    TEXT_BOXES.removeAll()
    let s = make()
    checkText(name, s.w, s.h, margin: s.w <= 64 ? 0 : 8)
    if rgba { saveRGBA(s, path) } else { savePNG(s, path) }
    let size = fileSize(path)
    print("\(name) -> \(path) : \(s.w) x \(s.h), \(size / 1024) Ko")
    if path.hasSuffix("preview.png") { check(size < 1_000_000, "trop lourd pour le Workshop : \(path)") }
}

out("banner1", ROOT + "/1/banniere.png", { banner1(EN) })
out("banner1fr", ROOT + "/1/banniere.fr.png", { banner1(FR) })
out("square1", ROOT + "/1/preview.png", square1)
out("icon1", ROOT + "/1/icon.png", icon1, rgba: true)
out("banner2", ROOT + "/2/banniere.png", { banner2(EN) })
out("banner2fr", ROOT + "/2/banniere.fr.png", { banner2(FR) })
out("square2", ROOT + "/2/preview.png", square2)
out("icon2", ROOT + "/2/icon.png", icon2, rgba: true)
out("banner3", ROOT + "/3/banniere.png", { banner3(EN) })
out("banner3fr", ROOT + "/3/banniere.fr.png", { banner3(FR) })
out("square3", ROOT + "/3/preview.png", square3)
out("icon3", ROOT + "/3/icon.png", icon3, rgba: true)
if ONLY == nil || ONLY!.contains("sheets") { sheets() }
