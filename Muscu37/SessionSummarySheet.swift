import SwiftUI

// MARK: Résumé d'une séance

struct SessionSummarySheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let log: LogItem

    var body: some View {
        let day = P.day(log.day)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(log.auto == true ? String(localized: "Séance clôturée automatiquement") : String(localized: "Séance enregistrée")).sectionLabel()
                        .accessibilityIdentifier("seance-enregistree")
                    Text("\(day.titleL) · \(D.label(log.date))").font(.title.weight(.heavy))
                    HStack(spacing: 10) {
                        stat(log.duree.map { hms($0) } ?? "—", String(localized: "durée totale"))
                        stat(log.active.map { hms($0) } ?? "—", String(localized: "sans les pauses"))
                        let n = log.entries.filter { $0.result != "skip" }.count
                        stat("\(n)", n == 1 ? L("exercice") : String(localized: "exercices"))
                    }
                    FlammeNote(log: log)
                    // Muscles réellement travaillés, et ceux prévus mais pas faits
                    let doneEx = log.entries.filter { $0.result != "skip" }.map(\.ex)
                    let done = Anatomy.muscles(doneEx)
                    let planned = Anatomy.muscles(day.blocks(log.week, on: log.date).flatMap(\.ex)).primary
                    let missed = planned.filter { !done.primary.contains($0) && !done.support.contains($0) }
                    if !done.primary.isEmpty || Anatomy.cardio(doneEx) {
                        MusclesRow(title: L("Muscles travaillés"), primary: done.primary, support: done.support, missed: missed, cardio: Anatomy.cardio(doneEx))
                    }
                    if log.auto == true {
                        Text("Tu n'avais pas terminé cette séance : ce qui était fait a été enregistré en partie. Tu peux corriger dans l'historique.")
                            .font(.subheadline).foregroundStyle(T.sub)
                    }
                    if let w = log.warm {
                        Label("Échauffement · \(w / 60) min", systemImage: "figure.walk").font(.subheadline.bold())
                            .frame(maxWidth: .infinity, alignment: .leading).padding(12).card()
                    }
                    ForEach(log.timing ?? [], id: \.step) { t in timingRow(t, day: day) }
                    ForEach(Array(log.entries.enumerated()), id: \.offset) { _, e in
                        HStack {
                            ResultDot(state: e.result).frame(width: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(P.name(e.ex)).font(.subheadline.bold())
                                Text(line(e, day: day)).font(.caption).foregroundStyle(T.sub)
                            }
                            Spacer()
                            if e.fast == true {
                                Text("Trop rapide").font(.caption2.weight(.bold)).foregroundStyle(Color(hex: 0x8A5A00))
                                    .padding(.horizontal, 7).padding(.vertical, 2).background(Capsule().fill(Color(hex: 0xFCEFD6)))
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(T.bg)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Terminé") { dismiss() } } }
        }
    }

    /// Format et charge ; « En partie » dit où on s'est arrêté (comme la fiche Résultat) ; le vélo montre ses chiffres
    private func line(_ e: Entry, day: Day) -> String {
        if P.cardioEx.contains(e.ex) { return ExerciseLine.cardioNote(e) }
        var s = "\(P.fmtLabel(e.fmt)) · \(nf(e.kg)) kg"
        guard e.result == "part", let l = e.last else { return s }
        let blocks = day.blocks(log.week, on: log.date)
        if e.fmt == "37" { s += " · " + String(localized: "arrêté à \(l.map(String.init).joined(separator: " / "))") }
        else if let i = e.step, i < blocks.count {
            s += " · " + String(localized: "Séries réussies : \(l.first ?? 0) sur \(blocks[i].kind == .heavy ? 4 : blocks[i].sets)")
        }
        return s
    }

    private func stat(_ v: String, _ l: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(v).font(T.display(26)).foregroundStyle(T.ink).monospacedDigit()
            Text(l).font(.system(size: 10, weight: .bold)).textCase(.uppercase).foregroundStyle(T.sub).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 12).padding(.horizontal, 10).card()
    }

    private func timingRow(_ t: BlockTiming, day: Day) -> some View {
        let blocks = day.blocks(log.week, on: log.date)
        let title = t.step < blocks.count ? P.stepTitle(blocks[t.step], index: t.step) : String(localized: "Étape \(t.step + 1)")
        let avg: ([Int]) -> String = { a in a.isEmpty ? "—" : hms(Double(a.reduce(0, +)) / Double(a.count)) }
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.subheadline.bold())
                Spacer()
                Text(hms(Double(t.total))).font(.subheadline.monospacedDigit().bold())
            }
            Text("Série moyenne \(avg(t.work)) · repos moyen \(avg(t.rest))").font(.caption).foregroundStyle(T.sub)
        }
        .padding(12).card()
    }
}

/// Fin de séance : pourquoi la séance ne compte pas pour la flamme (ou quelles étapes ont été cochées trop vite),
/// ou la flamme sauvée par cette séance
struct FlammeNote: View {
    @Environment(Store.self) private var store
    let log: LogItem

    var body: some View {
        if let r = refus() {
            note(r.0, r.1, couleurs: (0xFFF4E5, 0xF2C27B, 0x8A5A00, 0x6B4A10)).accessibilityIdentifier("flamme-ne-compte-pas")
        } else if let r = sauvee() {
            note(r.0, r.1, couleurs: (0xFBE3E8, 0xF2A7B6, 0xA3112F, 0x7A1A30)).accessibilityIdentifier("flamme-sauvee")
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
            texte.append(String(localized: "Étapes faites : \(faites) sur \(prevues), il en faut au moins \((prevues + 1) / 2)."))
        }
        if vites.count == 1, let e = vites.first {
            texte.append(String(localized: "« \(P.name(e.ex)) » a été validée trop vite : ni XP ni record."))
        } else if vites.count > 1 {
            texte.append(String(localized: "\(vites.count) étapes ont été validées trop vite : ni XP ni record."))
        }
        return (valide ? L("Étape trop rapide") : L("Cette séance ne compte pas pour ta flamme"), texte.joined(separator: " "))
    }

    /// Flamme en danger ou glacée avant cette séance, allumée après
    private func sauvee() -> (String, String)? {
        let d = store.data, apres = store.serie
        let avant = Series.compute(d.logs.filter { $0.id != log.id }, absences: d.absences, achats: d.achatsGlacons, decharges: d.decharges)
        guard avant.etat == .faible || avant.etat == .glace, apres.etat == .normale || apres.etat == .halo, let e = apres.echeance else { return nil }
        return (avant.etat == .faible ? L("Flamme sauvée") : L("Flamme rallumée"),
                String(localized: "Cette séance compte pour la période ratée. Prochaine échéance : 2 séances d'ici \(e.formatted(.dateTime.weekday(.wide).day()))."))
    }

    private func note(_ titre: String, _ texte: String, couleurs c: (UInt32, UInt32, UInt32, UInt32)) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(titre).font(.subheadline.weight(.bold)).foregroundStyle(Color(hex: c.2))
            Text(texte).font(.footnote).foregroundStyle(Color(hex: c.3)).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color(hex: c.0)))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color(hex: c.1), lineWidth: 1))
    }
}
