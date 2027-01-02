import Foundation
import Observation
import UIKit

@Observable
final class Store {
    static let shared = Store()

    var data = DataFile()
    @ObservationIgnored let dir: URL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    var url: URL { dir.appendingPathComponent("muscu37.json") }
    var photoURL: URL { dir.appendingPathComponent("profil.jpg") }
    /// Photo d'origine (pour recadrer plus tard)
    var photoOriginalURL: URL { dir.appendingPathComponent("profil-origine.jpg") }

    /// Date du jour de la flamme (figée par les tests par image)
    @ObservationIgnored var maintenant: () -> Date = { Date() }

    /// Bouton touché dans une notification, pas encore suivi
    var ouverture: Ouverture?

    static var isUITest: Bool { ProcessInfo.processInfo.arguments.contains("-uitest") }

    init() {
        if Store.isUITest {
            // La vue choisie dans un parcours ne doit pas servir au suivant
            if !ProcessInfo.processInfo.arguments.contains("-garde-vue") { UserDefaults.standard.removeObject(forKey: "accueilPleinEcran") }
            UserDefaults.standard.set(true, forKey: "sound")
            UserDefaults.standard.set(true, forKey: "haptics")
            UserDefaults.standard.set(ProcessInfo.processInfo.arguments.contains("-warmup"), forKey: "warmup")
            UserDefaults.standard.set(true, forKey: "memoHintSeen")
            // Séries automatiques : activées par « -auto37 », tempo jamais appris (série d'étalonnage proposée)
            UserDefaults.standard.set(ProcessInfo.processInfo.arguments.contains("-auto37"), forKey: "auto37")
            UserDefaults.standard.removeObject(forKey: "tempo37")
            UserDefaults.standard.removeObject(forKey: "tempoAdj")
            for k in ["voixCoach", "voixEncouragements"] { UserDefaults.standard.removeObject(forKey: k) }
            // Tempo déjà appris pour quelques exercices (parcours « Réinitialiser le tempo d'un exercice »)
            if ProcessInfo.processInfo.arguments.contains("-tempo-test") {
                Tempo.remplacer(["poulPecs": [3.4], "curlBarre": [3.1], "legExt": [3.9]])
            }
            data.profile.name = "Yen"
            // Test de fluidité des Rangs avec tous les rangs débloqués (images en couleur, animation du rang en cours)
            if ProcessInfo.processInfo.arguments.contains("-rangs-debloques") { data.logs = Store.seancesDeTest(jours: 1150) }
            // Photo de profil de test (dégradé), pour le parcours « Recadrer »
            if ProcessInfo.processInfo.arguments.contains("-photo") {
                let img = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 800)).jpegData(withCompressionQuality: 0.8) { c in
                    UIColor.systemTeal.setFill(); c.fill(CGRect(x: 0, y: 0, width: 600, height: 800))
                    UIColor.systemPink.setFill(); c.cgContext.fillEllipse(in: CGRect(x: 150, y: 200, width: 300, height: 300))
                }
                try? img.write(to: photoOriginalURL)
                try? img.write(to: photoURL)
                data.profile.hasPhoto = true
            }
            // Parcours de la flamme : séances tous les 2 jours, jusqu'à avant-hier (allumée), puis un trou (en danger),
            // ou un plus grand trou avec un glaçon acheté (glacée). Dates relatives à aujourd'hui : index i = 30 - i jours avant.
            let args = ProcessInfo.processInfo.arguments
            if let cas = ["-flamme-allumee", "-flamme-danger", "-flamme-glacee", "-flamme-une"].first(where: args.contains) {
                let garde: (Int) -> Bool
                if cas == "-flamme-allumee" { garde = { $0 % 2 == 0 } }
                else if cas == "-flamme-danger" { garde = { ($0 % 2 == 0 && $0 >= 8) || $0 == 4 } }
                else if cas == "-flamme-une" { garde = { $0 == 2 } }
                else { garde = { ($0 % 2 == 0 && $0 >= 12) || $0 == 8 } }
                data.logs = Store.seancesDeTest(jours: 30).enumerated().filter { garde(30 - $0.offset) }.map(\.element)
                if cas == "-flamme-glacee" { data.achatsGlacons = [Date().addingTimeInterval(-20 * 86_400)] }
                // Dernière séance il y a plus de 7 jours (glacée) : pas de feuille « Retour après une pause » par-dessus
                data.pauseAsked = Store.today()
            }
            // Parcours du vélo : chaque jour = seulement le vélo fractionné
            if ProcessInfo.processInfo.arguments.contains("-velo") {
                data.program = P.defaultDays.map { var d = $0; d.plan = [P.cardio(fractionne: true)]; return d }
                data.cardioAjoute = true
            }
            // Captures des écrans rares : retour après une pause, séance continuée sans l'appli, charges à revoir
            if args.contains("-retour") { data.logs = Array(Store.seancesDeTest(jours: 30).prefix(6)) }
            if args.contains("-charges") || args.contains("-rattrapage") {
                let b = P.defaultDays[0].plan[0], f = P.fmt(b, upper: true, week: "A"), t = Date().addingTimeInterval(-3600)
                data.cycleWeek = "A"
                if args.contains("-charges") {
                    data.logs = [LogItem(id: "test-charges", date: D.string(t.addingTimeInterval(-2 * 86_400)), day: "sam", week: "B",
                                         entries: b.ex.map { Entry(ex: $0, fmt: f, kg: 40, ok: true, step: 0, res: "ok", feel: 0) })]
                } else {
                    var d = Draft()
                    d.started = t; d.touche = t
                    for x in b.ex { d.res[x + "|" + f] = ExRes(state: "ok") }
                    data.drafts[Store.today() + "lunA"] = d
                }
            }
            // Séance d'hier soir jamais terminée, vélo compris : fermée à l'ouverture
            if args.contains("-oubliee") {
                let t = Date().addingTimeInterval(-8 * 3600), plan = P.defaultDays[0].blocks("A", on: D.string(t))
                var d = Draft()
                d.started = t; d.touche = t.addingTimeInterval(1200)
                for x in plan[0].ex { d.res[x + "|" + P.fmt(plan[0], upper: true, week: "A")] = ExRes(state: "ok") }
                if let i = plan.firstIndex(where: { $0.kind == .cardio }) {
                    d.times = [TimeMark(b: i, x: plan[i].ex[0], l: "", w: false, warm: false, s: t.addingTimeInterval(1200), e: nil, i: 0)]
                }
                data.drafts[D.string(t) + "lunA"] = d
            }
            save()
        } else {
            load()
        }
        applyProgram()
        // Les séances oubliées sont fermées ensuite, par Muscu37App : ce code peut appeler `Store.shared`,
        // qui n'existe pas encore ici (l'app plantait à l'ouverture)
    }

    func load() {
        if let d = try? Data(contentsOf: url), let f = try? JSONDecoder().decode(DataFile.self, from: d) {
            data = f
        }
    }

    func save() {
        sealXP()
        if let d = try? JSONEncoder().encode(data) {
            // Chiffré par iOS ; lisible par l'app une fois le téléphone déverrouillé après démarrage,
            // pour que le coach puisse enregistrer sa position même si l'écran se verrouille.
            try? d.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
    }

    // MARK: Programme modifiable

    func applyProgram() {
        P.custom = data.customEx
        P.uniCustom = Set(data.uniEx).intersection(data.customEx.keys)
        // 2.9.0 : programme modifié avant l'arrivée du cardio : on ajoute une fois le vélo en fin de Haut 1 et Haut 2
        if !data.cardioAjoute {
            data.cardioAjoute = true
            if var prog = data.program {
                for i in prog.indices where ["lun", "jeu"].contains(prog[i].id) && !prog[i].plan.contains(where: { $0.kind == .cardio }) {
                    prog[i].plan.append(P.cardio(fractionne: prog[i].id == "jeu"))
                }
                data.program = prog
            }
        }
        // Nom d'usine : un programme enregistré avant la 2.16.1 dit encore « Haut A », confondu avec la semaine A
        let p: [Day] = (data.program ?? P.defaultDays).compactMap { d in
            guard let u = P.defaultDays.first(where: { $0.id == d.id }) else { return nil }
            var d = d
            d.title = u.title
            return d
        }
        P.program = p.count == P.defaultDays.count ? p : P.defaultDays
    }

    var program: [Day] { P.program }

    func setProgram(_ days: [Day]) {
        data.program = days
        applyProgram()
        save()
    }

    /// Retirer, ajouter ou remettre un exercice depuis Aujourd'hui (même règle que l'éditeur de programme)
    func editer(_ dayId: String, week: String, _ f: (inout [Block], String) -> Void) {
        var days = program
        guard let i = days.firstIndex(where: { $0.id == dayId }) else { return }
        let d = draftDate(dayId, week), avant = days[i].blocks(week, on: d).map { $0.base ?? $0.id }
        f(&days[i].plan, d)
        days[i].plan = Edition.nettoyer(days[i].plan, avant: d)
        let apres = days[i].blocks(week, on: d).map { $0.base ?? $0.id }
        renumeroter(dayId, week) { n in avant.indices.contains(n) ? apres.firstIndex(of: avant[n]) : nil }
        setProgram(days)
    }

    /// Séances en cours quand le programme change d'un coup (« Modifier » › « Enregistrer », programme d'usine) :
    /// les séries déjà notées suivent leur étape, retrouvée par son identifiant, sinon par ses exercices
    func suivreSeancesEnCours(_ change: () -> Void) {
        struct EnCours { var jour: String, semaine: String, date: String, etapes: [Block] }
        var ouvertes: [EnCours] = []
        for d in program {
            for w in ["A", "B"] where data.drafts[draftKey(d.id, w)] != nil {
                let date = draftDate(d.id, w)
                ouvertes.append(EnCours(jour: d.id, semaine: w, date: date, etapes: d.blocks(w, on: date)))
            }
        }
        change()
        for s in ouvertes {
            let place = Store.places(s.etapes, program.first { $0.id == s.jour }?.blocks(s.semaine, on: s.date) ?? [])
            renumeroter(s.jour, s.semaine) { place[$0] }
        }
        save()
    }

    /// Nouvelle place de chaque étape (absente : étape retirée)
    static func places(_ avant: [Block], _ apres: [Block]) -> [Int: Int] {
        var place: [Int: Int] = [:], prises: Set<Int> = []
        for (i, b) in avant.enumerated() {
            if let n = apres.firstIndex(where: { ($0.base ?? $0.id) == (b.base ?? b.id) }) { place[i] = n; prises.insert(n) }
        }
        for (i, b) in avant.enumerated() where place[i] == nil {
            if let n = apres.indices.first(where: { !prises.contains($0) && apres[$0].kind == b.kind && apres[$0].ex == b.ex }) { place[i] = n; prises.insert(n) }
        }
        return place
    }

    func resetProgram() {
        data.program = nil
        applyProgram()
        save()
    }

    @discardableResult
    func addCustom(_ name: String, unCote: Bool = false) -> String? {
        let n = Store.cleanText(name)
        guard !n.isEmpty, n.count <= 40, data.customEx.count < 200 else { return nil }
        let id = "c_" + String(UUID().uuidString.prefix(8))
        data.customEx[id] = n
        if unCote { data.uniEx.append(id) }
        applyProgram()
        save()
        return id
    }

    /// Séances parfaites fictives, une par jour, charges en hausse (tests uniquement)
    static func seancesDeTest(jours: Int) -> [LogItem] {
        let ex = Array(Set(P.defaultDays.flatMap { $0.plan.flatMap(\.ex) })).sorted().prefix(8)
        return (0..<jours).map { i in
            let date = D.string(Calendar.current.date(byAdding: .day, value: i - jours, to: Date()) ?? Date())
            let day = P.defaultDays[i % P.defaultDays.count].id
            let entries = ex.enumerated().map { k, x in Entry(ex: x, fmt: "cl", kg: Double(20 + i), ok: true, step: k, res: "ok") }
            return LogItem(id: date + "-" + day, date: date, day: day, week: i % 14 < 7 ? "A" : "B", entries: entries)
        }
    }

    static func cleanCustom(_ m: [String: String]) -> [String: String] {
        var out: [String: String] = [:]
        for (k, v) in m.prefix(200) where P.validId(k) && k.hasPrefix("c_") {
            let n = cleanText(v, max: 40)
            if !n.isEmpty { out[k] = n }
        }
        return out
    }

    /// Texte saisi ou importé : sans caractères de contrôle ni d'inversion du sens d'écriture,
    /// limité à `max` caractères visibles (un émoji n'est jamais coupé en deux). Même règle que la version web.
    static func cleanText(_ s: String, max: Int = .max) -> String {
        let kept = s.unicodeScalars.filter { u in
            let v = u.value
            return !(v < 0x20 || (0x7F...0x9F).contains(v) || v == 0x200E || v == 0x200F || (0x202A...0x202E).contains(v)
                     || (0x2066...0x2069).contains(v) || v == 0xFEFF || (0xFFF9...0xFFFB).contains(v))
        }
        var view = String.UnicodeScalarView()
        view.append(contentsOf: kept)
        let t = String(view).trimmingCharacters(in: .whitespacesAndNewlines)
        return t.count > max ? String(t.prefix(max)).trimmingCharacters(in: .whitespacesAndNewlines) : t
    }

    // MARK: Séance du jour

    static func today() -> String { D.string(Date()) }

    /// Dernière pesée (calories estimées dans Santé)
    var latestKg: Double? { data.weights.max { $0.date < $1.date }?.kg }

    // MARK: Progression, rangs et skins

    var progression: Progression {
        var p = Rewards.compute(data.logs, glaconsAchetes: data.achatsGlacons.count)
        p.joursFlamme = serie.record
        return p
    }

    var serie: Serie {
        let s = flamme(data.logs, maintenant())
        guard let o = openSession() else { return s }
        let jour = draftDate(o.day, o.week)
        return jour < D.string(maintenant()) ? Series.sursis(hier: flamme(data.logs, D.date(jour)), maintenant: s) : s
    }
    /// Sans attendre la séance d'hier encore ouverte : si elle n'est jamais terminée, les rappels partent quand même
    var serieReelle: Serie { flamme(data.logs, maintenant()) }
    private func flamme(_ logs: [LogItem], _ now: Date) -> Serie {
        Series.compute(logs, absences: data.absences, achats: data.achatsGlacons, decharges: data.decharges, now: now)
    }
    /// La flamme juste avant cette séance ; commencée la veille et finie après minuit : celle de la veille
    func serieAvant(_ l: LogItem) -> Serie {
        let passeMinuit = l.end.map { D.string($0) > l.date } ?? false
        return flamme(data.logs.filter { $0.id != l.id }, passeMinuit ? D.date(l.date) : maintenant())
    }

    /// Achat d'un glaçon : jamais plus de 2 en réserve, et jamais au prix d'un rang (le niveau peut baisser)
    func peutAcheterGlacon(_ p: Progression? = nil, _ s: Serie? = nil) -> Bool {
        let p = p ?? progression, s = s ?? serie
        // Séance d'hier en cours : la flamme est déjà sauvée si elle est terminée, un glaçon serait payé pour rien
        return !s.enSursis && s.glacons < Series.maxGlacons && p.xpDuRang >= Series.prixGlacon
    }

    @discardableResult
    func acheterGlacon() -> Bool {
        guard peutAcheterGlacon() else { return false }
        data.achatsGlacons.append(Date())
        save()
        return true
    }

    func accepterDecharge(_ lundi: String) {
        guard lundi.count == 10, !data.decharges.contains(lundi) else { return }
        data.decharges.append(lundi)
        save()
        RappelSerie.reschedule(self)
    }

    func equip(_ skin: String) {
        guard Skins.all.contains(where: { $0.id == skin }), Skins.unlocked(skin, progression) else { return }
        data.skin = skin
        save()
    }
}
