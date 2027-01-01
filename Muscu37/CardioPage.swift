import SwiftUI

/// Minutes de cardio lues dans Santé depuis lundi (Strava, Forme…), par activité
struct CardioSante {
    struct Activite: Identifiable { var id: String { nom }; var nom: String; var minutes: Double }
    var total = 0.0
    var types: [Activite] = []

    @MainActor static func lire() async -> CardioSante {
        guard Sante.enabled else { return CardioSante() }
        let r = await Sante.shared.cardioThisWeek()
        return CardioSante(total: r.total, types: r.byType.map { Activite(nom: $0.0, minutes: $0.1) })
    }
}

/// Un vélo d'une séance de cette semaine ; 0 minute : coché trop vite, il ne compte pas
struct VeloSemaine: Identifiable {
    var id: String { log.id + "-\(index)" }
    let log: LogItem, index: Int, date: Date, minutes: Double
    var entry: Entry { log.entries[index] }

    static func liste(_ logs: [LogItem], now: Date) -> [VeloSemaine] {
        let semaine = Series.cle(now)
        return logs.flatMap { l in
            l.entries.enumerated().compactMap { i, e -> VeloSemaine? in
                let d = Series.jourReel(e, in: l)
                guard P.cardioEx.contains(e.ex), e.result != "skip", e.extra != true, Series.cle(d) == semaine else { return nil }
                return VeloSemaine(log: l, index: i, date: d, minutes: Series.minutes(e, in: l))
            }
        }
        .sorted { $0.date > $1.date }
    }
}

/// Cardio de la semaine : objectif de l'OMS, 150 minutes
struct CardioPage: View {
    @Environment(Store.self) private var store
    /// nil : lecture en cours
    let sante: CardioSante?
    @State private var aCorriger: VeloSemaine?

    var body: some View {
        let now = store.maintenant(), velos = VeloSemaine.liste(store.data.logs, now: now), ignores = velos.filter { $0.minutes == 0 }
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Cette semaine").sectionLabel()
                        Spacer()
                        Info("Cardio", "Depuis lundi : le vélo des séances, puis course, vélo, rameur, marche, natation… enregistrés dans Santé (par Strava ou Forme). L'OMS conseille 150 à 300 minutes d'activité modérée par semaine ; une minute intense compte double.")
                    }
                    .padding(.horizontal, 4)
                    carte(velos, now)
                }
                if let v = ignores.first {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Tu veux qu'il compte ?").font(.headline).foregroundStyle(T.ink)
                        Text("Ouvre la séance et note les minutes pédalées.").font(.callout).foregroundStyle(T.sub)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(18).card()
                    Button("Ajouter les minutes") { aCorriger = v }.buttonStyle(SecondaryButton()).accessibilityIdentifier("velo-minutes")
                }
                Text("Les sorties enregistrées dans Santé comptent aussi.").font(.subheadline).foregroundStyle(T.sub).padding(.horizontal, 4)
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
        }
        .pageProgres(L("Cardio"))
        .sheet(item: $aCorriger) { v in LogEditor(log: v.log, corriger: v.index).environment(store) }
    }

    private func carte(_ velos: [VeloSemaine], _ now: Date) -> some View {
        // Le fractionné compte double (règle de l'OMS : 1 min intense = 2 min modérées)
        let app = Series.cardioApp(store.data.logs, now: now), m = (sante?.total ?? 0) + app.tranquille + 2 * app.fractionne
        let types = sante?.types ?? []
        return VStack(alignment: .leading, spacing: 0) {
            (Text("\(Int(m.rounded()))").font(.system(.largeTitle, weight: .heavy)) + Text(verbatim: " / 150 min").font(.body).foregroundColor(T.sub)).monospacedDigit()
            BarreFine(part: m / 150, couleur: m >= 150 ? T.ok : T.accent, hauteur: 12).padding(.top, 6).padding(.bottom, 8)
            ForEach(velos) { v in velo(v, now); Divider() }
            ForEach(types) { t in ligne(t.nom, L("Dans Santé")) { minutes("\(Int(t.minutes.rounded())) min") }; Divider() }
            if sante == nil {
                Label("Lecture de Santé…", systemImage: "clock").font(.callout).foregroundStyle(T.sub).frame(minHeight: 44)
            } else if velos.isEmpty && types.isEmpty {
                Text("Aucune activité cardio cette semaine.").font(.callout).foregroundStyle(T.sub).frame(minHeight: 44)
            }
            Text("Une minute forte compte double.").font(.subheadline).foregroundStyle(T.sub).padding(.top, 12)
        }
        .padding(.horizontal, 18).padding(.vertical, 14).frame(maxWidth: .infinity, alignment: .leading).card()
    }

    private func velo(_ v: VeloSemaine, _ now: Date) -> some View {
        let jour = JourTexte.proche(v.date, now), m = Int(v.minutes)
        return ligne(P.name(v.entry.ex, fmt: v.entry.fmt), m == 0 ? jour + " · " + L("coché trop vite, sans minutes") : jour) {
            if m == 0 { Etiquette(L("Non compté"), encre: T.part, fond: T.partSoft) } else {
                minutes(v.entry.fmt == "cardioF" ? String(localized: "\(m) min, comptées \(2 * m)") : "\(m) min")
            }
        }
    }

    private func minutes(_ t: String) -> some View { Text(t).font(.callout.monospacedDigit()).foregroundStyle(T.sub) }

    private func ligne(_ nom: String, _ detail: String, @ViewBuilder fin: () -> some View) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(nom).font(.body.weight(.medium)).foregroundStyle(T.ink)
                Text(detail).font(.subheadline).foregroundStyle(T.sub)
            }
            Spacer(minLength: 0)
            fin()
        }
        .padding(.vertical, 6).frame(minHeight: 54).accessibilityElement(children: .combine)
    }
}
