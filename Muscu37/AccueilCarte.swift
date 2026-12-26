import SwiftUI

/// Buste (jours du haut) ou jambes, de face et de dos, avec les muscles de la séance ; posé sur la même ligne que le bouton
struct MusclesDeLaSeance: View {
    let primary: [String]
    let support: [String]
    let haut: Bool
    var body: some View {
        // L'image entière fait 134 points de large ; on n'en montre que la moitié utile
        MuscleBoard(primary: primary, support: support)
            .frame(width: 134, height: 187)
            .frame(width: 134, height: 102, alignment: haut ? .top : .bottom)
            .clipped()
    }
}

/// Avancement de la séance : un trait par étape
struct TraitsEtapes: View {
    let a: Accueil
    var body: some View {
        HStack(spacing: 5) {
            ForEach(a.etapes) { e in Capsule().fill(couleur(e)).frame(height: 5) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(a.finies) étapes faites sur \(a.etapes.count)"))
    }
    private func couleur(_ e: EtapeVue) -> Color {
        if e.finie { return T.ok }
        return e.id == a.prochaine ? T.accent : Color(hex: 0xCDCDC7)
    }
}

extension TodayView {
    /// Carte de la séance : son nom, sa durée, un seul bouton et ses muscles
    func carte(_ a: Accueil) -> some View {
        VStack(spacing: 12) {
            HStack(alignment: .bottom, spacing: 10) {
                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(a.day.titleL).font(T.display(42)).accessibilityIdentifier("carte-titre").foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.6)
                        sousTitre(a).font(.subheadline).foregroundStyle(T.sub).lineLimit(1).minimumScaleFactor(0.75)
                    }
                    bouton(a)
                }
                let m = muscles(a)
                Button { showMuscles = true } label: {
                    MusclesDeLaSeance(primary: m.primary, support: m.support, haut: a.day.upper).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Affiche les muscles de face et de dos")
                .accessibilityIdentifier("muscles-du-jour")
            }
            TraitsEtapes(a: a)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color(hex: 0xE6E6E1)))
    }

    func muscles(_ a: Accueil) -> (primary: [String], support: [String]) {
        let m = Anatomy.muscles(exercices(a))
        return (m.primary, m.support)
    }
    /// Séance enregistrée : seulement ce qui a vraiment été travaillé
    func exercices(_ a: Accueil) -> [String] {
        a.saved.map { l in l.entries.filter { $0.result != "skip" }.map(\.ex) } ?? a.etapes.flatMap(\.block.ex).map { store.actual($0, a.draft) }
    }

    /// « 81 min · Force 4×8 », « 42 min · 3 sur 6 » pendant la séance, « Terminée en 81 min » après
    @ViewBuilder private func sousTitre(_ a: Accueil) -> some View {
        if let l = a.saved {
            if let s = l.duree { Text("Terminée en \(max(1, Int((s / 60).rounded()))) min") } else { Text("Terminée") }
        } else if a.ouverte, let debut = a.draft.started {
            let coupe = a.draft.coupures.reduce(0) { $0 + $1.duree }
            TimelineView(.everyMinute) { tl in
                Text("\(max(0, Int((tl.date.timeIntervalSince(debut) - coupe) / 60))) min · \(a.finies) sur \(a.etapes.count)")
            }
        } else {
            let force = a.etapes.first { $0.block.kind == .heavy }.map { " · " + String(localized: "Force \($0.fmt)") } ?? ""
            Text("\(P.dayMinutes(a.day, week: a.week)) min\(force)")
        }
    }

    /// Le seul bouton de la carte : Démarrer, Reprendre, Étape 3, Enregistrer ou Refaire
    private func bouton(_ a: Accueil) -> some View {
        let refaire = a.saved != nil
        let reprise = a.coach != nil || (store.data.coach.map { $0.day == a.day.id && $0.free == nil } ?? false)
            || a.etapes.contains { $0.id == a.prochaine && $0.reprenable }
        let (titre, icone, id): (String, String, String) = refaire ? (L("Refaire"), "arrow.clockwise", "demarrer")
            : a.aEnregistrer ? (L("Enregistrer"), "checkmark", "enregistrer-finie")
            : a.ouverte ? (reprise ? L("Reprendre") : String(localized: "Étape \((a.prochaine ?? 0) + 1)"), "play.fill", "reprendre")
            : (L("Démarrer"), "play.fill", "demarrer")
        return Button { action(a) } label: {
            Label(titre, systemImage: icone).font(.headline.weight(.heavy)).lineLimit(1).minimumScaleFactor(0.8)
                .foregroundStyle(.white).padding(.horizontal, 10)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(Capsule().fill(refaire ? Color(hex: 0x6E6E6A) : T.accent))
        }
        .buttonStyle(.plain)
        .guideCible(id == "demarrer" ? .demarrer : nil)
        .accessibilityIdentifier(id)
    }

    func action(_ a: Accueil) {
        if a.aEnregistrer { finish(day: a.day, week: a.week); return }
        if a.ouverte, let o = store.openSession() { resume(o); return }
        // Séance déjà enregistrée : on en refait une, de la même semaine, gardée à côté de la première
        launchCoach(store: store, ui: ui, day: a.day, week: a.week, block: a.prochaine ?? 0)
    }

    // MARK: Lignes affichées seulement quand elles servent

    /// « 2 charges à revoir », « Prochaine séance : Bas 1 »
    func ligne(_ icone: String, _ titre: String, _ detail: String, id: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icone).font(.headline.bold()).foregroundStyle(T.accent)
                    .frame(width: 38, height: 38).background(Circle().fill(T.accentSoft))
                VStack(alignment: .leading, spacing: 1) {
                    Text(titre).font(.subheadline.weight(.bold)).foregroundStyle(T.ink)
                    Text(detail).font(.caption).foregroundStyle(T.sub).lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.subheadline.bold()).foregroundStyle(T.sub)
            }
            .padding(12).contentShape(Rectangle()).card()
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    /// « Dernière : Bas 2 · hier · 6 étapes sur 6 » : rappelle où on en est ; la toucher ouvre la séance
    func derniere(_ l: LogItem) -> some View {
        let d = P.day(l.day)
        // Étapes du programme faites (ni ajouts, ni numéros hors programme)
        let total = d.blocks(l.week).count
        let faites = Set(l.entries.filter { $0.result != "skip" && $0.extra != true }.compactMap(\.step).filter { $0 < total }).count
        let n = store.daysSinceLast() ?? 0
        let quand = n == 0 ? L("aujourd'hui") : n == 1 ? L("hier") : String(localized: "il y a \(n) jours")
        return Button { editLog = l } label: {
            (Text("Dernière : ") + Text(d.titleL).foregroundColor(T.ink).bold()
             + Text(" · \(quand) · ") + Text(faites == 1 ? String(localized: "1 étape sur \(total)") : String(localized: "\(faites) étapes sur \(total)")))
                .font(.subheadline).foregroundStyle(T.sub).lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading).contentShape(Rectangle())
                .padding(.horizontal, 6).padding(.vertical, -8)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("derniere-seance")
    }

    /// Rien ne démarre tout seul : la ligne montre la séance suivante ; son onglet ramène à celle-ci
    @ViewBuilder func suivante(_ a: Accueil) -> some View {
        let next = store.nextDayId()
        if next != a.day.id {
            let d = P.day(next)
            ligne("arrow.right", String(localized: "Prochaine séance : \(d.titleL)"),
                  Anatomy.families(Anatomy.muscles(d.blocks(store.week).flatMap(\.ex)).primary).prefix(3).joined(separator: ", "), id: "seance-suivante") {
                withAnimation(.snappy) { dayId = next }
            }
        }
    }
}
