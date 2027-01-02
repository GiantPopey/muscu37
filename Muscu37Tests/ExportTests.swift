import UIKit
import XCTest
@testable import Muscu37

/// Export et import des rappels et du profil (2.21) : rien ne se perd, rien ne s'efface
final class ExportTests: XCTestCase {
    private var photos: [URL: Data?] = [:]

    override func setUp() {
        let s = Store()
        for f in [s.photoURL, s.photoOriginalURL] { photos.updateValue(try? Data(contentsOf: f), forKey: f); try? FileManager.default.removeItem(at: f) }
    }
    override func tearDown() {
        for (f, d) in photos { if let d { try? d.write(to: f) } else { try? FileManager.default.removeItem(at: f) } }
        RappelPlanner.reschedule([])
    }

    private func neuf() -> Store { let s = Store(); s.data = DataFile(); return s }
    private func rappel(_ id: String, _ jours: [Int], _ heure: Int = 18) -> Rappel {
        Rappel(id: id, kind: .seance, days: jours, hour: heure, minute: 0, start: Date(timeIntervalSince1970: 1_790_000_000))
    }
    /// Image bruitée : le pire cas pour le poids d'un JPEG
    private func bruit(_ cote: Int) throws -> Data {
        var o = (0..<cote * cote * 4).map { _ in UInt8.random(in: 0...255) }
        let c = try XCTUnwrap(CGContext(data: &o, width: cote, height: cote, bitsPerComponent: 8, bytesPerRow: cote * 4, space: CGColorSpaceCreateDeviceRGB(),
                                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        return try XCTUnwrap(UIImage(cgImage: try XCTUnwrap(c.makeImage())).jpegData(compressionQuality: 0.9))
    }

    func testRappelsFusionnesParIdentifiant() {
        let a = neuf()
        a.data.rappels = [rappel("x", [1, 3]), rappel("y", [7], 8)]
        let json = a.exportJSON([.rappels])
        let b = neuf()
        b.data.rappels = [rappel("z", [2]), rappel("x", [5])]
        XCTAssertEqual(b.importJSON(json), 0)
        XCTAssertEqual(b.data.rappels.map(\.id), ["z", "x", "y"], "le rappel de ce téléphone reste")
        XCTAssertEqual(b.data.rappels[1], a.data.rappels[0])
        XCTAssertEqual(b.importJSON(json), 0)
        XCTAssertEqual(b.data.rappels.count, 3, "importer deux fois ne double rien")
    }

    func testRappelIllisibleIgnoreLeResteGarde() {
        let s = neuf()
        let bon = #"{"id":"a","kind":"seance","days":[9,1],"hour":40,"minute":0,"everyWeeks":1,"start":800000000,"on":true}"#
        let json = #"{"v":2,"rappels":[{"id":"b","kind":"inconnu"},null,7,"# + bon + #"],"profil":{"name":12},"weights":[{"id":"2026-12-07","date":"2026-12-07","kg":72.2}]}"#
        XCTAssertEqual(s.importJSON(json), 0)
        XCTAssertEqual(s.data.rappels.map(\.id), ["a"])
        XCTAssertEqual(s.data.rappels.first?.days, [1]); XCTAssertEqual(s.data.rappels.first?.hour, 23)
        XCTAssertEqual(s.data.weights.count, 1)
        XCTAssertNotNil(s.importJSON(#"{"v":2,"rappels":"non","profil":[]}"#))
        XCTAssertEqual(s.data.rappels.count, 1)
    }

    /// Fichier d'avant la 2.21 ou de la version web
    func testAncienFichierNEffaceRien() throws {
        let s = neuf()
        s.data.rappels = [rappel("x", [1])]
        s.data.profile = Profile(name: "Ana", hasPhoto: true, sex: "f")
        s.data.skin = "bois"
        try bruit(40).write(to: s.photoURL)
        XCTAssertEqual(s.importJSON(#"{"v":2,"logs":[],"weights":[]}"#), 0)
        XCTAssertEqual(s.importJSON(#"{"v":2,"profil":{"name":""}}"#), 0)
        XCTAssertEqual(s.data.rappels.count, 1)
        XCTAssertEqual(s.data.profile, Profile(name: "Ana", hasPhoto: true, sex: "f"))
        XCTAssertEqual(s.data.skin, "bois")
        XCTAssertTrue(FileManager.default.fileExists(atPath: s.photoURL.path))
    }

    func testPhotoRecadreeSeulementEtLegere() throws {
        let a = neuf()
        a.data.profile = Profile(name: "Ana", hasPhoto: true, sex: "f")
        try bruit(1200).write(to: a.photoURL)
        let original = try bruit(300)
        try original.write(to: a.photoOriginalURL)
        let json = a.exportJSON()
        XCTAssertLessThan(json.utf8.count, 400_000, "loin des 2 Mo, même avec la pire photo")
        // Sur le même téléphone : photo et original gardés
        let avant = try Data(contentsOf: a.photoURL)
        XCTAssertNotNil(a.importJSON(json))
        XCTAssertEqual(try Data(contentsOf: a.photoURL), avant)
        XCTAssertEqual(try Data(contentsOf: a.photoOriginalURL), original)
        // Sur un autre : la photo arrive, avec le prénom
        try FileManager.default.removeItem(at: a.photoURL)
        let b = neuf()
        XCTAssertNotNil(b.importJSON(json))
        XCTAssertEqual(b.data.profile, a.data.profile)
        XCTAssertEqual(try XCTUnwrap(UIImage(contentsOfFile: b.photoURL.path)).size.width, 400)
        XCTAssertFalse(FileManager.default.fileExists(atPath: b.photoOriginalURL.path), "l'original d'une autre photo ne sert plus à recadrer")
        // Pas une image : rien ne change
        let garde = try Data(contentsOf: b.photoURL)
        XCTAssertNotNil(b.importJSON(#"{"v":2,"profil":{"photo":"AAAA"}}"#))
        XCTAssertEqual(try Data(contentsOf: b.photoURL), garde)
        XCTAssertFalse(a.exportJSON([.seances]).contains("\"photo\""))
    }

    func testBarreSeulementSiDebloquee() {
        let s = neuf()
        for id in ["aurore", "inconnue"] {
            _ = s.importJSON(#"{"v":2,"profil":{"skin":"\#(id)"}}"#)
            XCTAssertEqual(s.data.skin, "acier", id)
        }
        // Les séances du même fichier la débloquent
        let a = neuf()
        a.data.logs = Store.seancesDeTest(jours: 30)
        let gagnee = Skins.all.last { Skins.unlocked($0.id, a.progression) }!.id
        XCTAssertNotEqual(gagnee, "acier")
        a.data.skin = gagnee
        _ = s.importJSON(a.exportJSON([.seances, .profil]))
        XCTAssertEqual(s.data.skin, gagnee)
    }
}
