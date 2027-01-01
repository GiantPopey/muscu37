import SwiftUI

// MARK: Résumé d'une séance

struct SessionSummarySheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let log: LogItem

    var body: some View {
        let day = P.day(log.day), blocs = day.blocks(log.week, on: log.date)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(log.auto == true ? String(localized: "Séance clôturée automatiquement") : String(localized: "Séance enregistrée"))
                        .font(.callout).foregroundStyle(T.sub).accessibilityIdentifier("seance-enregistree")
                    Text(day.titleL).font(.largeTitle.weight(.heavy)).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.7)
                    Text(date).font(.callout).foregroundStyle(T.sub)
                }
                .padding(.horizontal, 4)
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
            .padding(.horizontal, 20).padding(.top, 28).padding(.bottom, 16)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button("Terminé") { dismiss() }.buttonStyle(PrimaryButton(color: T.ink)).padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 12)
                .background(LinearGradient(colors: [T.bg.opacity(0), T.bg], startPoint: .top, endPoint: .center).ignoresSafeArea())
        }
        .background(T.bg.ignoresSafeArea())
        .retourGlisse()
    }

    /// « Jeudi 31 décembre » : majuscule au premier mot seulement
    private var date: String {
        let d = D.date(log.date).formatted(.dateTime.weekday(.wide).day().month(.wide))
        return d.prefix(1).uppercased() + d.dropFirst()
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
            stat(log.duree.map { hms($0) } ?? "—", L("au total"))
            stat(log.active.map { hms($0) } ?? "—", String(localized: "sans les pauses"))
            stat("\(n)", n == 1 ? L("exercice") : String(localized: "exercices"))
        }
        .padding(.horizontal, 10).frame(minHeight: 80).card()
    }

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
            RondEtat(etat: RondEtat.resultat(e.result))
            VStack(alignment: .leading, spacing: 1) {
                Text(P.name(e.ex)).font(.subheadline.weight(.semibold)).foregroundStyle(T.ink)
                Text(e.result == "skip" ? L("Non fait") : line(e, blocs)).font(.footnote).foregroundStyle(T.sub)
            }
            Spacer(minLength: 0)
            if e.fast == true { Etiquette(L("Trop rapide"), encre: T.part, fond: T.partSoft) }
        }
        .padding(.vertical, 8).frame(minHeight: 58)
        .accessibilityElement(children: .combine)
        .accessibilityValue(e.result == "part" ? L("En partie") : e.result == "ok" ? L("Fait") : "")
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
        let valide = Series.valide(log, cardioCompte: Series.apresRegulier(store.data.logs).contains(log.id))
        let vites = log.entries.filter { $0.fast == true && $0.extra != true }
        guard !valide || !vites.isEmpty else { return nil }
        var texte: [String] = []
        if !valide {
            let prevues = Series.prevues(log)
            let faites = Set(log.entries.filter { $0.extra != true && $0.fast != true && $0.result != "skip" }.compactMap(\.step)).count
            texte.append(String(localized: "\(faites) étapes faites sur \(prevues), il en faut au moins \((prevues + 1) / 2)."))
        }
        if vites.count == 1, let e = vites.first {
            texte.append(String(localized: "« \(P.name(e.ex)) » a été validée trop vite : ni XP ni record."))
        } else if vites.count > 1 {
            texte.append(String(localized: "\(vites.count) étapes ont été validées trop vite : ni XP ni record."))
        }
        return (valide ? L("Étape trop rapide") : L("Pas de flamme pour cette séance"), texte.joined(separator: " "))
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
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14).padding(.vertical, 10).frame(minHeight: 80).card()
        .accessibilityElement(children: .combine)
    }
}
