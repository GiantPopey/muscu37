import SwiftUI

// MARK: Résumé d'une séance

struct SessionSummarySheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let log: LogItem

    var body: some View {
        let day = P.day(log.day), blocs = day.blocks(log.week, on: log.date)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(log.auto == true ? String(localized: "Séance clôturée automatiquement") : String(localized: "Séance enregistrée"))
                        .font(.callout).foregroundStyle(T.sub).accessibilityIdentifier("seance-enregistree")
                    Text(day.titleL).font(.largeTitle.weight(.heavy)).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.7)
                    Text(jourEntier(log.date)).font(.callout).foregroundStyle(T.sub)
                }
                .padding(.horizontal, 4).padding(.bottom, 6)
                chiffres
                if log.auto == true { cloturee }
                FlammeNote(log: log)
                muscles(blocs)
                VStack(spacing: 0) {
                    ForEach(Array(log.entries.enumerated()), id: \.offset) { i, e in
                        if i > 0 { Divider() }
                        resultat(e, blocs)
                    }
                }
                .padding(.horizontal, 14).card()
                temps(blocs)
            }
            .padding(.horizontal, 20).padding(.top, 17).padding(.bottom, 16)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button("Terminé") { dismiss() }.buttonStyle(PrimaryButton(color: T.ink)).padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 12)
                .background(LinearGradient(colors: [T.bg.opacity(0), T.bg], startPoint: .top, endPoint: .center).ignoresSafeArea())
        }
        .background(T.bg.ignoresSafeArea())
        .retourGlisse()
    }

    /// Séance fermée toute seule : ce qui s'est passé, en une phrase
    private var cloturee: some View {
        let duree = Duration.seconds(Store.openWindow).formatted(.units(allowed: [.hours], width: .wide))
        return VStack(alignment: .leading, spacing: 2) {
            Text("Tu l'as laissée ouverte \(duree).").font(.callout.weight(.bold)).foregroundStyle(T.ink)
            Text("Enregistrée telle quelle. Tu peux encore la corriger.").font(.callout).foregroundStyle(T.sub)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 18).padding(.vertical, 15).frame(maxWidth: .infinity, alignment: .leading).card()
        .accessibilityElement(children: .combine)
    }

    private var chiffres: some View {
        let n = log.entries.filter { $0.result != "skip" }.count
        return HStack(spacing: 4) {
            stat(log.duree.map(heures) ?? "—", L("au total"))
            stat(log.active.map(heures) ?? "—", String(localized: "sans les pauses"))
            stat("\(n)", n == 1 ? L("exercice") : String(localized: "exercices"))
        }
        .padding(.horizontal, 10).frame(minHeight: 80).card()
    }

    /// « 1:21 » : heures et minutes
    private func heures(_ t: TimeInterval) -> String { String(format: "%d:%02d", Int(t) / 3600, Int(t) % 3600 / 60) }

    private func stat(_ v: String, _ l: String) -> some View {
        VStack(spacing: 1) {
            Text(v).font(.title2.weight(.heavy)).foregroundStyle(T.ink).monospacedDigit()
            Text(l).font(.footnote).foregroundStyle(T.sub)
        }
        .lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    /// Muscles réellement travaillés, et ceux prévus mais pas faits
    @ViewBuilder private func muscles(_ blocs: [Block]) -> some View {
        let faits = log.entries.filter { $0.result != "skip" }.map(\.ex), done = Anatomy.muscles(faits), cardio = Anatomy.cardio(faits)
        let missed = Anatomy.muscles(blocs.flatMap(\.ex)).primary.filter { !done.primary.contains($0) && !done.support.contains($0) }
        if !done.primary.isEmpty || cardio {
            MusclesRow(title: L("Muscles travaillés"), primary: done.primary, support: done.support, missed: missed, cardio: cardio)
        }
    }

    private func resultat(_ e: Entry, _ blocs: [Block]) -> some View {
        HStack(spacing: 12) {
            RondEtat(etat: e.fast == true && e.result != "skip" ? .partie : RondEtat.resultat(e.result))
            VStack(alignment: .leading, spacing: 1) {
                Text(P.name(e.ex)).font(.subheadline.weight(.semibold)).foregroundStyle(T.ink)
                Text(e.result == "skip" ? L("Non fait") : line(e, blocs)).font(.footnote).foregroundStyle(T.sub)
            }
            Spacer(minLength: 0)
            if e.fast == true { Etiquette(L("Trop rapide"), encre: T.part, fond: T.partSoft) }
        }
        .padding(.vertical, 8).frame(minHeight: 58)
        .accessibilityElement(children: .combine)
        .accessibilityValue(e.fast == true ? "" : e.result == "part" ? L("En partie") : e.result == "ok" ? L("Fait") : "")
    }

    /// Échauffement, puis le temps de chaque étape
    @ViewBuilder private func temps(_ blocs: [Block]) -> some View {
        let etapes = log.timing ?? []
        if log.warm != nil || !etapes.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Temps").sectionLabel()
                if let w = log.warm { ligneTemps(L("Échauffement"), String(localized: "\(w / 60) min"), nil) }
                ForEach(etapes, id: \.step) { t in
                    ligneTemps(t.step < blocs.count ? P.stepTitle(blocs[t.step], index: t.step) : String(localized: "Étape \(t.step + 1)"), hms(Double(t.total)),
                               String(localized: "Série moyenne \(moyenne(t.work)) · repos moyen \(moyenne(t.rest))"))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(14).card()
        }
    }

    private func moyenne(_ a: [Int]) -> String { a.isEmpty ? "—" : hms(Double(a.reduce(0, +)) / Double(a.count)) }

    private func ligneTemps(_ nom: String, _ duree: String, _ detail: String?) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack { Text(nom).font(.subheadline.weight(.semibold)); Spacer(); Text(duree).font(.subheadline.monospacedDigit().weight(.semibold)) }.foregroundStyle(T.ink)
            if let detail { Text(detail).font(.footnote).foregroundStyle(T.sub) }
        }
        .accessibilityElement(children: .combine)
    }

    /// Format et charge ; « En partie » dit où on s'est arrêté (comme la fiche Résultat) ; le vélo montre ses chiffres
    private func line(_ e: Entry, _ blocks: [Block]) -> String {
        if P.cardioEx.contains(e.ex) { return ExerciseLine.cardioNote(e) }
        var s = "\(P.fmtLabel(e.fmt)) · \(nf(e.kg)) kg"
        guard e.result == "part", let l = e.last else { return s }
        if e.fmt == "37" { s += " · " + String(localized: "arrêté à \(l.map(String.init).joined(separator: " / "))") }
        else if let i = e.step, i < blocks.count {
            s += " · " + String(localized: "Séries réussies : \(l.first ?? 0) sur \(blocks[i].kind == .heavy ? 4 : blocks[i].sets)")
        }
        return s
    }
}

/// « Jeudi 31 décembre » : majuscule au premier mot seulement
func jourEntier(_ date: String) -> String {
    let d = D.date(date).formatted(.dateTime.weekday(.wide).day().month(.wide))
    return d.prefix(1).uppercased() + d.dropFirst()
}

/// Fin de séance : pourquoi la séance ne compte pas pour la flamme (ou quelles étapes ont été cochées trop vite),
/// ou la flamme sauvée par cette séance
struct FlammeNote: View {
    @Environment(Store.self) private var store
    let log: LogItem

    var body: some View {
        if let r = refus() {
            note(r.0, r.1, .eteinte).accessibilityIdentifier("flamme-ne-compte-pas")
        } else if let r = sauvee() {
            note(r.0, r.1, store.serie.flamme).accessibilityIdentifier("flamme-sauvee")
        }
    }

    /// Séance qui ne compte pas, ou étapes validées trop vite
    private func refus() -> (String, String)? {
        let cardioCompte = Series.apresRegulier(store.data.logs).contains(log.id)
        // Une étape trop rapide porte déjà son étiquette dans la liste : ici, seulement ce qui manque à la flamme
        guard Series.valide(log, cardioCompte: cardioCompte) else {
            return (L("Pas de flamme pour cette séance"), FlammeNote.raison(Series.etapes(log, cardioCompte: cardioCompte)))
        }
        let vites = log.entries.filter { $0.fast == true && $0.extra != true }
        guard let e = vites.first else { return nil }
        return (L("Étape trop rapide"), vites.count == 1
            ? String(localized: "« \(P.name(e.ex)) » a été validée trop vite : ni XP ni record.")
            : String(localized: "\(vites.count) étapes ont été validées trop vite : ni XP ni record."))
    }

    /// « 2 étapes sur 6, il en faut 3 » ; avant le rang Régulier, le vélo ne compte pas, et la phrase le dit
    static func raison(_ e: (faites: Int, sur: Int, cardio: Int)) -> String {
        guard e.sur > 0 else { return L("Le vélo seul compte à partir du rang Régulier") }
        let fait = etapesSur(e.faites, e.sur), besoin = (e.sur + 1) / 2
        return e.cardio > 0 ? String(localized: "\(fait) hors vélo, il en faut \(besoin)") : String(localized: "\(fait), il en faut \(besoin)")
    }

    /// Flamme en danger ou glacée avant cette séance, allumée après
    private func sauvee() -> (String, String)? {
        let apres = store.serie, avant = store.serieAvant(log)
        guard avant.etat == .faible || avant.etat == .glace, apres.etat == .normale || apres.etat == .halo, let e = apres.echeance else { return nil }
        return (avant.etat == .faible ? L("Flamme sauvée") : L("Flamme rallumée"),
                String(localized: "Cette séance compte pour la période ratée. Prochaine échéance : 2 séances d'ici \(e.formatted(.dateTime.weekday(.wide).day()))."))
    }

    private func note(_ titre: String, _ texte: String, _ etat: FlammeEtat) -> some View {
        HStack(spacing: 13) {
            FlammeView(palier: etat == .eteinte ? 0 : store.serie.palier, taille: 2, etat: etat, anime: false).frame(width: 36, height: 60)
            VStack(alignment: .leading, spacing: 2) {
                Text(titre).font(.headline).foregroundStyle(T.ink)
                Text(texte).font(.subheadline).foregroundStyle(T.sub)
            }
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14).padding(.vertical, 10).frame(minHeight: 80).card()
        .accessibilityElement(children: .combine)
    }
}
