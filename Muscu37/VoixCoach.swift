import AVFoundation
import Foundation

/// Qui parle pendant la séance. « Aucune » : ni compte ni phrase, les sons restent
enum Voix: String, CaseIterable, Identifiable {
    case chloe, james, aucune
    var id: String { rawValue }
    var nom: String {
        switch self {
        case .chloe: return L("Chloé")
        case .james: return "James"
        case .aucune: return L("Aucune voix")
        }
    }
    var detail: String {
        switch self {
        case .chloe: return L("Dynamique")
        case .james: return L("Militaire")
        case .aucune: return L("Juste les sons")
        }
    }
    static var choisie: Voix { Voix(rawValue: UserDefaults.standard.string(forKey: "voixCoach") ?? "") ?? .chloe }
    static var encourage: Bool { choisie != .aucune && UserDefaults.standard.object(forKey: "voixEncouragements") as? Bool ?? true }
}

/// Ce que dit la voix : des enregistrements `coach-<voix>-<langue>-<clé>.mp3`, désignés ici par leur clé
@MainActor enum VoixCoach {
    enum Moment { case debut, repos, fin }

    // MARK: Choix d'une phrase (sans état)

    /// 1 à 6 : début ; 7 à 12 : repos et fin ; 13 à 15 : fin, en changeant de machine
    nonisolated static func cles(_ m: Moment, ton: String, derniere: Bool) -> [String] {
        let t = ton == "gentil" ? "G" : ton == "coach" ? "C" : "T"
        let n: ClosedRange<Int> = switch m { case .debut: 1...6; case .repos: 7...12; case .fin: 7...15 }
        // Dernière étape : ni machine suivante, ni « on continue », ni « ce n'est pas fini »
        let suite: Set<String> = m == .fin && derniere ? ["G13", "G15", "T13", "C13", "C8", "C10"] : []
        return n.map { t + "\($0)" }.filter { !suite.contains($0) }
    }

    /// La phrase finit au moins 1 s avant le son qui suit (le décompte se prépare 1,2 s avant son premier bip)
    nonisolated static let calme = 1.5

    /// Une phrase pas encore dite qui tient dans `reste` secondes ; toutes dites, elles peuvent revenir. Aucune ne tient : silence.
    nonisolated static func choisir(_ m: Moment, ton: String, derniere: Bool = false, reste: Double, dites: Set<String>,
                                    duree: (String) -> Double?, hasard: ([String]) -> String? = { $0.randomElement() }) -> String? {
        let toutes = cles(m, ton: ton, derniere: derniere), neuves = toutes.filter { !dites.contains($0) }
        return hasard((neuves.isEmpty ? toutes : neuves).filter { c in duree(c).map { $0 + calme <= reste } ?? false })
    }

    // MARK: Pendant la séance

    private static var dites: Set<String> = []
    private static var seance = ""
    private static var durees: [URL: Double] = [:]
    /// Étape dont la phrase de début a été dite pendant « Étape suivante »
    static var debutDit: String?

    static func etape(_ day: String, _ week: String, _ block: Int) -> String { "\(day)|\(week)|\(block)" }

    /// Une nouvelle séance oublie les phrases déjà dites
    static func commencer(day: String, week: String) {
        let s = Store.today() + day + week
        if s != seance { seance = s; dites = []; debutDit = nil }
    }

    /// Phrase qui tient dans le temps restant, et sa durée ; nil si les encouragements sont coupés
    static func phrase(_ m: Moment, derniere: Bool = false, reste: Double) -> (cle: String, duree: Double)? {
        guard Prefs.sound, Voix.encourage, let c = choisir(m, ton: Relances.tone, derniere: derniere, reste: reste, dites: dites, duree: { duree($0) }) else { return nil }
        return (c, duree(c) ?? 0)
    }
    static func dire(_ phrase: String) {
        dites.insert(phrase)
        SoundKit.shared.dire([phrase], apresSon: true)
    }
    @discardableResult static func encourager(_ m: Moment, derniere: Bool = false, reste: Double) -> Bool {
        guard let p = phrase(m, derniere: derniere, reste: reste) else { return false }
        dire(p.cle)
        return true
    }

    /// Écouter une voix (réglage, guide) : une phrase au hasard dans le ton choisi, même son coupé. Rien n'est enregistré.
    static func essayer(_ v: Voix, ton: String = Relances.tone) {
        guard let c = choisir(.debut, ton: ton, reste: .infinity, dites: [], duree: { duree($0, v) }) else { return }
        SoundKit.shared.dire([c], voix: v, essai: true)
    }

    // MARK: Enregistrements

    nonisolated static var langue: String { Bundle.main.preferredLocalizations.first == "fr" ? "fr" : "en" }
    nonisolated static func url(_ cle: String, _ v: Voix, _ langue: String = VoixCoach.langue) -> URL? {
        Bundle.main.url(forResource: "coach-\(v.rawValue)-\(langue)-\(cle)", withExtension: "mp3")
    }
    /// Durée lue dans le fichier ; nil s'il manque
    static func duree(_ cle: String, _ v: Voix = Voix.choisie, _ langue: String = VoixCoach.langue) -> Double? {
        guard let u = url(cle, v, langue) else { return nil }
        if let d = durees[u] { return d }
        let d = (try? AVAudioPlayer(contentsOf: u))?.duration
        durees[u] = d
        return d
    }

    nonisolated private static var cotes: [(cle: String, texte: String)] {
        [("jambe-g", L("la jambe gauche")), ("jambe-d", L("la jambe droite")), ("bras-g", L("le bras gauche")), ("bras-d", L("le bras droit")),
         ("cote-g", L("le côté gauche")), ("cote-d", L("le côté droit"))]
    }
    nonisolated static func cote(_ x: String, _ c: Cote) -> String {
        let t = P.membre(x, c)
        return cotes.first { $0.texte == t }?.cle ?? (c == .gauche ? "cote-g" : "cote-d")
    }
    /// Texte pour la voix de l'iPhone, seulement si l'enregistrement manque ; une phrase d'encouragement se tait
    nonisolated static func texte(_ cle: String) -> String? {
        if Int(cle) != nil { return cle }
        return cle == "derniere" ? L("dernière") : cle == "repos" ? L("Repos") : cotes.first { $0.cle == cle }?.texte
    }
}

// MARK: Le coach parle

extension CoachEngine {
    /// Répétitions restantes, dites au début de chacune : « 3, 2, dernière », jamais « un »
    func compte(_ reste: Int) -> String { reste == 1 ? "derniere" : String(reste) }

    /// Un côté à la fois : le côté se dit pendant le repos (`coteAuRepos`), sinon ici, avant la série ou en changeant de côté.
    /// Série automatique qui part tout de suite : le côté est dit avec la première répétition (voir startAuto)
    func annonceCote(_ s: Step) {
        guard let c = s.cote, !autoWork, coteDit != at else { return }
        coteDit = at
        SoundKit.shared.dire([VoixCoach.cote(s.ex, c)], apresSon: true)
    }

    /// Fin du repos : le côté de la série qui vient, juste avant le décompte
    func coteAuRepos(_ left: Double) {
        guard let i = steps.indices.first(where: { $0 > at && steps[$0].work }), steps[i].cote == .gauche, coteDit != i else { return }
        let c = VoixCoach.cote(steps[i].ex, .gauche), apres = (VoixCoach.duree(c) ?? 1) + decompte5
        guard left > apres + 1.2, left <= apres + VoixCoach.calme else { return }
        coteDit = i
        SoundKit.shared.dire([c])
    }
    private var decompte5: Double { Prefs.countdown ? 5 : 0 }

    /// Début d'étape lancée directement : une phrase courte, avant le compte. Rien si un côté s'annonce, ni quand la série est déjà partie (après l'échauffement)
    func phraseDebut(_ s: Step) {
        guard debut, at == chauffe else { return }
        debut = false
        let cle = VoixCoach.etape(dayId, week, blockIndex), dejaDite = VoixCoach.debutDit == cle
        VoixCoach.debutDit = nil
        guard !dejaDite, s.cote == nil, !autoWork else { return }
        VoixCoach.encourager(.debut, reste: 3.5)
    }

    /// Repos : de temps en temps une phrase (un repos sur trois au plus), sinon « Repos » après les deux côtés
    func phraseRepos(_ s: Step) {
        guard !s.warm, !s.isSegment else { return }
        let suivante = nextWork, cote = suivante?.cote == .gauche ? (VoixCoach.duree(VoixCoach.cote(suivante?.ex ?? "", .gauche)) ?? 1) + VoixCoach.calme : 0
        if !passee { reposMuets += 1 }
        // 1 s pour le carillon de fin de série, qui passe d'abord
        if !passee, reposMuets >= 3, s.secs > 10, VoixCoach.encourager(.repos, reste: Double(s.secs) - 1 - decompte5 - cote) {
            reposMuets = 0
        } else if at > 0, steps[at - 1].cote == .droite, s.secs <= 60 {
            SoundKit.shared.dire(["repos"], apresSon: true)
        }
    }

    /// Étape finie. Rien après « Je n'y arrive plus », ni quand la dernière série est sautée
    func phraseFin() {
        guard !passee else { return }
        VoixCoach.encourager(.fin, derniere: store.etapesRestantes(P.day(dayId), week, apres: blockIndex).isEmpty, reste: .infinity)
    }
}

// MARK: Canal de la voix

extension SoundKit {
    /// Dit ces enregistrements à la suite ; ce qui se disait s'arrête. `apresSon` : attend la fin du son en cours (carillon, « Go ! »).
    func dire(_ cles: [String], voix: Voix = Voix.choisie, apresSon: Bool = false, essai: Bool = false) {
        guard voix != .aucune, essai || Prefs.sound else { return }
        ecoute?(cles)
        let urls = cles.compactMap { VoixCoach.url($0, voix) }, textes = cles.compactMap { VoixCoach.texte($0) }
        q.async {
            self.couperVoix(synthese: !apresSon)
            guard urls.count == cles.count else { return self.secours(textes) }
            self.suite = urls
            if apresSon { self.attendre(self.tour, 25) } else { self.continuer() }
        }
    }

    /// Toute action coupe la voix ; la musique reprend son volume. `synthese` faux : laisse finir « Go ! », le son de fin de repos
    func taire(synthese: Bool = true) { q.async { self.couperVoix(synthese: synthese); self.relax() } }

    // Sur la file `q`

    func couperVoix(synthese: Bool = true) {
        tour += 1
        suite = []
        parle?.stop()
        parle = nil
        if synthese, voice.isSpeaking { voice.stopSpeaking(at: .immediate) }
    }

    /// 5 s au plus : un son plus long fait taire la phrase
    private func attendre(_ t: Int, _ essais: Int) {
        guard t == tour else { return }
        guard current?.isPlaying == true || voice.isSpeaking else { return continuer() }
        guard essais > 0 else { suite = []; return relax() }
        q.asyncAfter(deadline: .now() + 0.2) { self.attendre(t, essais - 1) }
    }

    func continuer() {
        guard parle == nil else { return }
        guard !suite.isEmpty else { return relax() }
        let u = suite.removeFirst()
        activate(duck: Prefs.duck)
        guard let p = try? AVAudioPlayer(contentsOf: u) else { return continuer() }
        p.delegate = self
        parle = p
        if !p.play() { parle = nil; continuer() }
    }

    private func secours(_ textes: [String]) {
        guard !textes.isEmpty else { return relax() }
        activate(duck: Prefs.duck)
        let u = AVSpeechUtterance(string: textes.joined(separator: ", "))
        u.voice = AVSpeechSynthesisVoice(language: VoixCoach.langue == "fr" ? "fr-FR" : "en-US")
        u.rate = 0.55
        voice.speak(u)
        q.asyncAfter(deadline: .now() + 2) { self.relax() }
    }
}
