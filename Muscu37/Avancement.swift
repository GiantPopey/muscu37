import Foundation

/// Où en est une étape, pour l'accueil (liste et plein écran)
enum EtatEtape: Equatable {
    case aFaire, enCours, enPartie, faite, nonFaite
}

/// Une étape de la séance affichée, avec son avancement
struct EtapeVue: Identifiable {
    var id: Int
    var block: Block
    var fmt: String
    var etat: EtatEtape
    /// Séries finies et prévues
    var faites: Int, total: Int
    /// Laissée en cours de route : elle repart à la série suivante
    var reprenable: Bool
    /// Identité dans la liste : elle suit l'étape quand son numéro change (deux vélos : le numéro les sépare)
    var cle: String { "\(block.kind)|" + block.ex.joined(separator: "+") + (block.kind == .cardio ? "#\(id)" : "") }
    /// Compte dans « 3 sur 6 »
    var finie: Bool { etat == .faite || (etat == .enPartie && !reprenable) }
}

/// Ce que l'accueil affiche : la séance choisie, commencée, finie ou pas
struct Accueil {
    var day: Day
    var week: String
    var saved: LogItem?
    /// Séance du jour ouverte (le coach peut être fermé)
    var ouverte: Bool
    /// Étape du coach, s'il tourne sur cette séance
    var coach: Int?
    var draft: Draft
    var etapes: [EtapeVue]
    /// Étape que « Démarrer » ou « Reprendre » lance (nil : tout est noté)
    var prochaine: Int?
    var finies: Int { etapes.filter(\.finie).count }
    /// Commencée, avec le coach ou en notant ses exercices à la main
    var commencee: Bool { saved == nil && (ouverte || !draft.res.isEmpty) }
    /// Toutes les étapes sont notées : il ne reste qu'à enregistrer
    var aEnregistrer: Bool { commencee && coach == nil && prochaine == nil && !etapes.isEmpty }
}

/// Une série de l'étape telle qu'on la montre : un rond, même quand elle se fait un côté après l'autre
struct Rond: Identifiable, Equatable {
    /// Place dans l'étape (`P.steps`), sans l'échauffement ; côté gauche pour un exercice à un côté
    let id: Int
    let texte: String
    let faite: Bool
}

/// Étape commencée que l'on quitte pour en lancer une autre : l'app demande une fois
struct ChangementEtape: Equatable {
    var depuis: Int
    var faites: Int
    var vers: FeelTarget

    static func == (a: ChangementEtape, b: ChangementEtape) -> Bool { a.depuis == b.depuis && a.vers.id == b.vers.id }
}

extension Store {
    /// Séries finies et prévues de l'étape (les deux côtés font une série)
    func avancement(_ b: Block, _ fmt: String, block i: Int, _ d: Draft) -> (faites: Int, total: Int) {
        let marques = d.times.filter { $0.b == i && $0.w && !$0.warm && $0.e != nil }
        return (CoachEngine.series(marques.map(\.x)), CoachEngine.series(P.steps(b, fmt: fmt).filter(\.work).map { actual($0.ex, d) }))
    }

    func accueil(_ dayId: String, week: String, saved: LogItem?, ouverte: Bool, coach: Int?) -> Accueil {
        let day = P.day(dayId), blocks = day.blocks(week, on: saved?.date)
        let d = saved.map { brouillon(de: $0) } ?? draft(dayId, week)
        let etapes = blocks.enumerated().map { i, b in
            let f = P.fmt(b, upper: day.upper, week: week), a = avancement(b, f, block: i, d)
            let res = b.ex.compactMap { d.res[$0 + "|" + f]?.state }, notee = !res.isEmpty && res.count == b.ex.count
            let reprenable = saved == nil && coach != i && (d.gardees.contains(i) || (!notee && a.faites > 0))
            let etat: EtatEtape = coach == i ? .enCours
                : reprenable || (notee && res.contains("part")) ? .enPartie
                : notee ? (res.allSatisfy { $0 == "skip" } ? .nonFaite : .faite)
                : saved != nil ? .nonFaite : .aFaire
            return EtapeVue(id: i, block: b, fmt: f, etat: etat, faites: a.faites, total: a.total, reprenable: reprenable)
        }
        // Une fois le reste fait, une étape laissée « En partie » est la prochaine : jamais « Bravo » alors qu'elle attend
        let prochaine = coach ?? etapes.first { !stepDone($0.block, fmt: $0.fmt, d) }?.id ?? etapes.first(where: \.reprenable)?.id
        return Accueil(day: day, week: week, saved: saved, ouverte: ouverte, coach: coach, draft: d, etapes: etapes, prochaine: saved == nil ? prochaine : nil)
    }

    /// Ronds d'un exercice : le tour en cours en 3/7 (3 à 7 répétitions, deux tours), toutes les séries sinon
    func ronds(_ x: String, _ e: EtapeVue, _ d: Draft) -> [Rond] {
        let faits = Set(d.times.filter { $0.b == e.id && $0.w && !$0.warm && $0.e != nil }.compactMap(\.i))
        let st = P.steps(e.block, fmt: e.fmt), ok = d.res[x + "|" + e.fmt]?.state == "ok"
        var out: [Rond] = []
        for (n, s) in st.enumerated() where s.work && s.ex == x && s.cote != .droite {
            // Un côté à la fois : la série compte une fois le côté droit fini, juste après
            let finie = ok || (faits.contains(n) && (s.cote == nil || faits.contains(n + 1)))
            out.append(Rond(id: n, texte: s.reps.map(String.init) ?? "\(out.count + 1)", faite: finie))
        }
        guard e.block.kind == .k37, out.count > 5 else { return out }
        let premier = Array(out.prefix(5))
        return premier.allSatisfy(\.faite) ? Array(out.suffix(5)) : premier
    }

    /// Refaire une étape déjà notée : l'ancien résultat est mis de côté, le nouveau le remplace une fois l'étape terminée
    func refaireEtape(day: Day, week: String, block i: Int) {
        let blocks = day.blocks(week)
        var d = draft(day.id, week)
        guard i < blocks.count, d.avant == nil, !d.gardees.contains(i) else { return }
        let b = blocks[i], f = P.fmt(b, upper: day.upper, week: week)
        guard stepDone(b, fmt: f, d) else { return }
        let cles = b.ex.map { $0 + "|" + f }
        d.avant = EtapeAvant(block: i, res: d.res.filter { cles.contains($0.key) }, times: d.times.filter { $0.b == i && !$0.warm },
                             kg: d.kg.filter { cles.contains($0.key) }, swap: d.swap.filter { b.ex.contains($0.key) })
        for k in cles { d.res[k] = nil }
        d.times.removeAll { $0.b == i && !$0.warm }
        setDraft(d, day.id, week)
    }

    /// L'étape refaite n'a pas été terminée : son ancien résultat revient
    func rendreEtape(day: String, week: String) {
        let d = draft(day, week)
        if d.avant != nil { setDraft(d.rendue, day, week) }
    }

    /// Place où relancer l'étape : la première série pas encore faite, 0 pour une étape neuve ou déjà finie
    func reprise(day: Day, week: String, block i: Int) -> Int {
        let blocks = day.blocks(week), d = draft(day.id, week)
        guard i < blocks.count else { return 0 }
        if d.gardees.contains(i) { return reprendreEtape(day: day, week: week, block: i) }
        return stepDone(blocks[i], fmt: P.fmt(blocks[i], upper: day.upper, week: week), d) ? 0 : placeSuivante(day: day, week: week, block: i)
    }
}

extension Draft {
    /// La séance avec l'ancien résultat de l'étape qu'on refaisait
    var rendue: Draft {
        guard let a = avant else { return self }
        var d = self
        d.avant = nil
        // Notée entre-temps (à la main, ou déclarée après coup) : c'est ce nouveau résultat qui compte
        if a.res.keys.allSatisfy({ res[$0] != nil }) { return d }
        d.times.removeAll { $0.b == a.block && !$0.warm }
        d.times = (d.times + a.times).sorted { $0.s < $1.s }
        d.res.merge(a.res) { _, ancien in ancien }
        d.gardees.removeAll { $0 == a.block }
        for k in a.res.keys {
            d.kg[k] = a.kg[k]
            let x = String(k.prefix { $0 != "|" })
            d.swap[x] = a.swap[x]
        }
        return d
    }
}
