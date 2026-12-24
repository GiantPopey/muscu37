import SwiftUI
import XCTest
@testable import Muscu37

/// Un écran affiché seul dans sa fenêtre (393 × `hauteur` points, thème clair) : son image, ses textes et ses boutons.
/// Les boutons sont activés par l'accessibilité : leur action est jouée, pas le geste du doigt.
@MainActor
final class Ecran {
    private typealias Interrupteur = @convention(c) (Int32) -> Void
    private typealias Action = @convention(block) (UIAlertAction) -> Void
    let fenetre: UIWindow
    let ui: UIState

    init(_ vue: some View, hauteur: CGFloat = 852, ui: UIState = UIState()) throws {
        Ecran.accessibilite(true)
        self.ui = ui
        fenetre = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first))
        fenetre.frame = CGRect(x: 0, y: 0, width: 393, height: hauteur)
        fenetre.windowLevel = .alert + 1
        fenetre.overrideUserInterfaceStyle = .light
        fenetre.rootViewController = UIHostingController(rootView: AnyView(vue.environment(Store.shared).environment(ui).tint(T.accent)
            .environment(\.dynamicTypeSize, .large)))
        fenetre.makeKeyAndVisible()
        attendre(0.5)
    }

    func fermer() {
        fenetre.rootViewController?.dismiss(animated: false)
        fenetre.isHidden = true
        fenetre.rootViewController = nil
        fenetre.windowScene = nil
    }

    func attendre(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }

    /// Réussit dès que la condition est vraie (8 s au plus)
    func jusqua(_ quoi: String, _ ok: () -> Bool, file: StaticString = #filePath, line: UInt = #line) {
        let fin = Date().addingTimeInterval(8)
        while !ok() {
            guard Date() < fin else { return XCTFail(quoi + "\nÀ l'écran : " + textes.joined(separator: " | "), file: file, line: line) }
            attendre(0.1)
        }
    }

    // MARK: Textes et boutons

    /// L'arbre d'accessibilité de SwiftUI n'est construit que si un outil le demande : on le demande, dans les tests seulement
    static func accessibilite(_ oui: Bool) {
        let lib = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW) ?? UnsafeMutableRawPointer(bitPattern: -2)
        guard let f = dlsym(lib, "_AXSSetAutomationEnabled") else { return }
        unsafeBitCast(f, to: Interrupteur.self)(oui ? 1 : 0)
    }

    var elements: [NSObject] {
        var trouves: [NSObject] = [], vus: [NSObject] = [], cles = Set<ObjectIdentifier>()
        func visiter(_ o: NSObject) {
            guard cles.insert(ObjectIdentifier(o)).inserted, (o as? UIView)?.isHidden != true else { return }
            vus.append(o)   // gardé en vie : sinon son adresse pourrait resservir
            if o.isAccessibilityElement { trouves.append(o) }
            var enfants = (o.accessibilityElements ?? []).compactMap { $0 as? NSObject }
            let n = o.accessibilityElementCount()
            if enfants.isEmpty, n != NSNotFound, n > 0 { enfants = (0..<n).compactMap { o.accessibilityElement(at: $0) as? NSObject } }
            for x in enfants + ((o as? UIView)?.subviews ?? []) { visiter(x) }
        }
        visiter(fenetre)
        return trouves
    }
    var textes: [String] { elements.flatMap { [$0.accessibilityLabel ?? "", $0.accessibilityValue ?? ""] }.filter { !$0.isEmpty } }

    func element(_ id: String) -> NSObject? {
        elements.first { $0.responds(to: NSSelectorFromString("accessibilityIdentifier")) && $0.value(forKey: "accessibilityIdentifier") as? String == id }
    }
    func contient(_ t: String) -> Bool { textes.contains { $0.localizedCaseInsensitiveContains(t) } }

    /// Touche l'élément qui porte cet identifiant ou, à défaut, ce texte exact
    func toucher(_ cible: String, file: StaticString = #filePath, line: UInt = #line) {
        let trouver = { self.element(cible) ?? self.elements.first { $0.accessibilityLabel == cible } }
        jusqua("« \(cible) » introuvable", { trouver() != nil }, file: file, line: line)
        guard let e = trouver() else { return }
        if !e.accessibilityActivate(), let c = e as? UIControl { c.sendActions(for: .primaryActionTriggered) }
        attendre(0.4)
    }

    /// Question affichée par-dessus (alerte ou choix)
    var alerte: UIAlertController? {
        var c = fenetre.rootViewController
        while let p = c?.presentedViewController { c = p }
        return c as? UIAlertController
    }
    /// Joue l'action d'un bouton de la question
    func choisir(_ titre: String, file: StaticString = #filePath, line: UInt = #line) {
        jusqua("question absente", { self.alerte != nil }, file: file, line: line)
        guard let a = alerte, let action = a.actions.first(where: { $0.title == titre }) else {
            return XCTFail("« \(titre) » absent : \(alerte?.actions.compactMap(\.title) ?? [])", file: file, line: line)
        }
        a.dismiss(animated: false)
        if let h = action.value(forKey: "handler") { unsafeBitCast(h as AnyObject, to: Action.self)(action) }
        attendre(0.4)
    }

    // MARK: Image

    /// Image à l'échelle 1, une fois l'écran immobile ; les zones qui dépendent du jour sont couvertes de gris
    func image(masques: [CGRect] = []) -> UIImage {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1; f.opaque = true; f.preferredRange = .standard
        let prendre = {
            UIGraphicsImageRenderer(bounds: self.fenetre.bounds, format: f).image { c in
                self.fenetre.drawHierarchy(in: self.fenetre.bounds, afterScreenUpdates: true)
                UIColor.lightGray.setFill()
                masques.forEach { c.fill($0) }
            }
        }
        var avant = prendre()
        for _ in 0..<20 {
            attendre(0.25)
            let apres = prendre()
            if Pixels.ecart(avant, apres).nombre == 0 { return apres }
            avant = apres
        }
        return avant
    }
}

/// Comparaison de deux images, point par point
enum Pixels {
    /// Écart de couleur ignoré (sur 255), et points différents acceptés : un mot coupé en change déjà plus
    static let tolerance = 32, maximum = 150

    private static func octets(_ i: UIImage) -> (l: Int, h: Int, o: [UInt8]) {
        guard let c = i.cgImage, let s = CGColorSpace(name: CGColorSpace.sRGB) else { return (0, 0, []) }
        var o = [UInt8](repeating: 0, count: c.width * c.height * 4)
        o.withUnsafeMutableBytes { p in
            CGContext(data: p.baseAddress, width: c.width, height: c.height, bitsPerComponent: 8, bytesPerRow: c.width * 4, space: s,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.draw(c, in: CGRect(x: 0, y: 0, width: c.width, height: c.height))
        }
        return (c.width, c.height, o)
    }

    /// Nombre de points différents, et leur carte (en noir) ; tailles différentes : tout est différent
    static func ecart(_ a: UIImage, _ b: UIImage) -> (nombre: Int, carte: [UInt8], largeur: Int) {
        let x = octets(a), y = octets(b)
        guard x.l == y.l, x.h == y.h, !x.o.isEmpty else { return (.max, [], 0) }
        var n = 0, carte = [UInt8](repeating: 255, count: x.l * x.h)
        x.o.withUnsafeBufferPointer { p in
            y.o.withUnsafeBufferPointer { q in
                for i in 0..<carte.count {
                    let k = i * 4
                    let d = max(abs(Int(p[k]) - Int(q[k])), abs(Int(p[k + 1]) - Int(q[k + 1])), abs(Int(p[k + 2]) - Int(q[k + 2])))
                    if d > tolerance { n += 1; carte[i] = 0 }
                }
            }
        }
        return (n, carte, x.l)
    }

    static func image(carte: [UInt8], largeur: Int) -> UIImage? {
        guard largeur > 0, let d = CGDataProvider(data: Data(carte) as CFData) else { return nil }
        return CGImage(width: largeur, height: carte.count / largeur, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: largeur,
                       space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: 0), provider: d, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
            .map { UIImage(cgImage: $0) }
    }
}

extension XCTestCase {
    /// Compare l'écran à `References/nom.png`. En échec, l'image obtenue (et l'écart) est jointe au rapport :
    /// la regarder, puis la copier dans Muscu37Tests/References/ si le changement est voulu.
    @MainActor
    func verifier(_ e: Ecran, _ ecran: String, masques: [CGRect] = [], file: StaticString = #filePath, line: UInt = #line) {
        // Une image par langue : le français est souvent plus long que l'anglais (« retour.png », « retour-fr.png »)
        let langue = Bundle.main.preferredLocalizations.first ?? "en", nom = langue == "en" ? ecran : "\(ecran)-\(langue)"
        let obtenue = e.image(masques: masques)
        guard let r = Bundle(for: type(of: self)).path(forResource: nom, ofType: "png").flatMap(UIImage.init(contentsOfFile:)) else {
            joindre(obtenue, nom)
            return XCTFail("Pas d'image de référence « \(nom).png » : image obtenue jointe au rapport", file: file, line: line)
        }
        let d = Pixels.ecart(r, obtenue)
        guard d.nombre > Pixels.maximum else { return }
        joindre(obtenue, nom)
        // GitHub a changé l'iPhone simulé ou iOS : le dessin change sans que l'appli ait changé. Signalé, pas bloquant : références à refaire.
        let modele = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? "?"
        guard modele == "iPhone 16", UIDevice.current.systemVersion.hasPrefix("26.2") else {
            return print("IMAGE À REVOIR : \(nom) (\(modele), iOS \(UIDevice.current.systemVersion))")
        }
        if let c = Pixels.image(carte: d.carte, largeur: d.largeur) { joindre(c, nom + "-ecart") }
        XCTFail("« \(nom) » a changé : \(d.nombre == .max ? "taille différente (\(obtenue.size), attendu \(r.size))" : "\(d.nombre) points différents")", file: file, line: line)
    }

    private func joindre(_ i: UIImage, _ nom: String) {
        guard let d = i.pngData() else { return }
        let a = XCTAttachment(data: d, uniformTypeIdentifier: "public.png")
        a.name = nom
        a.lifetime = .keepAlways
        add(a)
    }
}
