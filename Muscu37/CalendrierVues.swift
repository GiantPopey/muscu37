import SwiftUI

/// Les quatre vues du calendrier
extension CalendarCard {
    private static let gris = Color(hex: 0xBDBDB8)

    private func exercicesDuJour(_ logs: [LogItem]) -> [String] { logs.flatMap { $0.entries.filter { $0.result != "skip" }.map(\.ex) } }

    // MARK: Jour

    /// La séance faite, celle prévue (à démarrer), l'absence ou le repos
    @ViewBuilder func jour(_ logs: [LogItem]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if logs.isEmpty { sansSeance(anchor) { demarrer($0) } } else {
                let xp = Rewards.compute(store.data.logs).perLog, exs = exercicesDuJour(logs)
                ForEach(logs) { l in
                    LigneSeance(log: l, xp: xp[l.id] ?? 0).modifier(Touche(id: "jour-seance") { editLog = l }).contextMenu { menu([l]) }
                }
                let muscles = Anatomy.families(Anatomy.muscles(exs).primary) + (Anatomy.cardio(exs) ? [L("Cœur et poumons")] : [])
                if !muscles.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Muscles travaillés").fontWeight(.semibold).foregroundStyle(T.ink)
                        Text(muscles.joined(separator: ", ")).foregroundStyle(T.sub)
                    }
                    .font(.subheadline)
                }
                Spacer(minLength: 0)
                // Deux séances ce jour-là : chaque ligne ouvre la sienne
                if logs.count == 1 {
                    Button("Ouvrir cette séance") { editLog = logs[0] }.buttonStyle(SecondaryButton()).accessibilityIdentifier("modifier-seance")
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 200, alignment: .topLeading)
    }

    /// `lancer` : « Démarrer » à droite d'une séance prévue (vue Jour) ; nil : la ligne mène au jour
    @ViewBuilder private func sansSeance(_ d: Date, lancer: ((Day) -> Void)?) -> some View {
        if let a = store.absence(on: d) {
            LigneJour(date: d, titre: a.kind == "blessure" ? L("Blessure") : L("Vacances"),
                      detail: String(localized: "Jusqu'au \(D.label(a.end))") + " · " + L("flamme en pause"), encre: T.ok, fond: T.okSoft) { if lancer == nil { Chevron() } }
        } else if let p = store.plannedDay(on: D.string(d)) {
            LigneJour(date: d, titre: p.titleL, detail: String(localized: "Prévue · ≈ \(P.dayMinutes(p, week: store.week)) min"), encre: T.ink, fond: .clear, contour: Self.gris) {
                if let lancer {
                    Button(store.openSession()?.day == p.id && cal.isDate(d, inSameDayAs: store.maintenant()) ? L("Reprendre") : L("Démarrer")) { lancer(p) }
                        .buttonStyle(PillButton(fill: T.ink, ink: .white)).fixedSize().accessibilityIdentifier("demarrer-prevue")
                } else { Chevron() }
            }
        } else {
            LigneJour(date: d, titre: L("Repos"), detail: L("Tes muscles se construisent."), encre: T.ink, fond: T.line) { EmptyView() }
        }
    }

    private func demarrer(_ d: Day) {
        // Aujourd'hui d'abord : ses questions (charge manquante, autre séance en cours) s'y affichent
        ui.tab = 0
        ui.jour = d.id
        guard store.openSession()?.day != d.id else { return }
        launchCoach(store: store, ui: ui, day: d, week: store.week, block: 0)
    }

    // MARK: Semaine

    /// Les jours faits, prévus ou d'absence ; les jours de repos ne sont pas écrits
    func semaine(_ parJour: [String: [LogItem]]) -> some View {
        let jours = joursDeLaSemaine.filter { parJour[D.string($0)] != nil || store.absence(on: $0) != nil || store.plannedDay(on: D.string($0)) != nil }
        let xp = Rewards.compute(store.data.logs).perLog
        return VStack(spacing: 0) {
            if jours.isEmpty { Text("Aucune séance cette semaine-là.").font(.subheadline).foregroundStyle(T.sub).padding(.top, 24) }
            ForEach(jours, id: \.self) { d in
                let logs = parJour[D.string(d)] ?? [], id = "semaine-" + D.string(d)
                if logs.isEmpty { sansSeance(d, lancer: nil).modifier(Touche(id: id) { ouvrir(d) }) }
                ForEach(logs) { l in LigneSeance(log: l, xp: xp[l.id] ?? 0, exercices: false).modifier(Touche(id: id) { editLog = l }).contextMenu { menu([l]) } }
                if d != jours.last { Divider() }
            }
        }
    }

    // MARK: Mois

    func mois(_ parJour: [String: [LogItem]]) -> some View {
        let start = cal.dateInterval(of: .month, for: anchor)?.start ?? anchor
        let n = cal.range(of: .day, in: .month, for: anchor)?.count ?? 30
        let jours = (0..<n).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
        let count = jours.reduce(0) { $0 + (parJour[D.string($1)]?.count ?? 0) }
        let prevus = Set(jours.map(D.string).filter { store.plannedDay(on: $0) != nil })
        return VStack(spacing: 6) {
            GrilleMois(mois: start) { d in caseDuJour(d, parJour[D.string(d)] ?? [], prevu: prevus.contains(D.string(d))) }
            HStack(spacing: 14) {
                nombre(count)
                if !prevus.isEmpty { legende(Self.gris, L("Prévue"), contour: true) }
                if jours.contains(where: { store.absence(on: $0) != nil }) { legende(Self.gris, L("Absence")) }
            }
        }
    }

    private func caseDuJour(_ d: Date, _ logs: [LogItem], prevu: Bool) -> some View {
        CaseJour(date: d, log: logs.last, absent: store.absence(on: d) != nil, aujourdhui: cal.isDate(d, inSameDayAs: store.maintenant()), prevu: prevu)
            .modifier(Touche(id: "jour-" + D.string(d)) { ouvrir(d) })
            // Maintenir le jour d'une séance : la modifier ou la supprimer
            .contentShape(.contextMenuPreview, Circle())
            .contextMenu { menu(logs) }
    }

    // MARK: Année

    /// Une barre par mois : son nombre de séances ; la toucher ouvre le mois
    func annee() -> some View {
        let y = cal.component(.year, from: anchor)
        let counts = (1...12).map { m in store.data.logs.filter { $0.date.hasPrefix(String(format: "%04d-%02d", y, m)) }.count }
        let pas = min(13, 130 / CGFloat(max(counts.max() ?? 1, 1)))
        return HStack(alignment: .bottom, spacing: 0) {
            ForEach(0..<12, id: \.self) { i in
                VStack(spacing: 4) {
                    if counts[i] > 0 { Text("\(counts[i])").font(.footnote.weight(.bold)).foregroundStyle(T.ink) }
                    RoundedRectangle(cornerRadius: 6).fill(counts[i] > 0 ? T.accent : Color(hex: 0xE4E4E0)).frame(height: CGFloat(counts[i]) * pas + 3).padding(.horizontal, 3.5)
                    Text(cal.veryShortMonthSymbols[i]).font(.caption).foregroundStyle(T.sub)
                }
                .lineLimit(1).minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, minHeight: 190, alignment: .bottom)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: "\(cal.monthSymbols[i]) : \(counts[i])"))
                .accessibilityHint(Text("Voir ce mois"))
                .modifier(Touche(id: "annee-mois-" + String(i + 1)) {
                    withAnimation(.snappy) {
                        anchor = cal.date(from: DateComponents(year: y, month: i + 1, day: 1)) ?? anchor
                        view = 2
                    }
                })
            }
        }
    }
}

extension View {
    /// Balayage horizontal, son trajet donné au lâcher
    @ViewBuilder func balayage(_ faire: @escaping (CGFloat) -> Void) -> some View {
        if #available(iOS 18, *) { modifier(Balayable(faire: faire)) } else { self }
    }
}

@available(iOS 18, *)
private struct Balayable: ViewModifier {
    let faire: (CGFloat) -> Void
    @State private var enCours = false
    func body(content: Content) -> some View {
        // Un balayage parti d'un bouton ne le touche pas
        content.disabled(enCours).gesture(Balayage(bouge: { enCours = $0 }, faire: faire))
    }
}

/// Geste d'UIKit : celui de SwiftUI fige une page qui défile, et une liste l'annule
@available(iOS 18, *)
private struct Balayage: UIGestureRecognizerRepresentable {
    let bouge: (Bool) -> Void
    let faire: (CGFloat) -> Void

    final class Arbitre: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let v = (g as? UIPanGestureRecognizer)?.velocity(in: nil) else { return false }
            return abs(v.x) > abs(v.y) * 1.3
        }
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            var v = touch.view
            while let u = v { if u is UISegmentedControl || u is UITextField { return false }; v = u.superview }
            return true
        }
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith autre: UIGestureRecognizer) -> Bool { !(autre is UIPanGestureRecognizer) }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Arbitre { Arbitre() }
    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let p = UIPanGestureRecognizer()
        p.maximumNumberOfTouches = 1
        p.delegate = context.coordinator
        return p
    }
    func handleUIGestureRecognizerAction(_ p: UIPanGestureRecognizer, context: Context) {
        switch p.state {
        case .began: bouge(true)
        case .ended: bouge(false); faire(p.translation(in: nil).x)
        case .cancelled, .failed: bouge(false)
        default: break
        }
    }
}

/// Zone à toucher qui laisse passer le balayage du calendrier (un `Button` l'avale)
struct Touche: ViewModifier {
    let id: String
    let action: () -> Void
    func body(content: Content) -> some View {
        content.contentShape(Rectangle()).onTapGesture(perform: action)
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton).accessibilityAction(.default, action).accessibilityIdentifier(id)
    }
}

/// Sept colonnes, du lundi au dimanche (pas de LazyVGrid : boucle de mise en page puis plantage sous iOS 26)
struct GrilleMois<Case: View>: View {
    let mois: Date
    var lettres = true
    @ViewBuilder let jour: (Date) -> Case

    var body: some View {
        let cal = Series.calendrier
        let n = cal.range(of: .day, in: .month, for: mois)?.count ?? 30, vides = (cal.component(.weekday, from: mois) + 5) % 7
        let cases: [Date?] = Array(repeating: nil, count: vides) + (0..<n).map { cal.date(byAdding: .day, value: $0, to: mois) }
        VStack(spacing: 0) {
            if lettres { LettresDesJours() }
            ForEach(Array(stride(from: 0, to: cases.count, by: 7)), id: \.self) { r in
                HStack(spacing: 0) {
                    ForEach(r..<(r + 7), id: \.self) { i in
                        Group { if i < cases.count, let d = cases[i] { jour(d) } else { Color.clear.frame(height: 36) } }.frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }
}

struct LettresDesJours: View {
    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { i in
                Text(RappelPlanner.dayLetters[i]).font(.caption.weight(.medium)).foregroundStyle(T.sub).frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Un jour : rouge une séance du haut, noir une du bas, cerclé de rouge aujourd'hui, de gris une séance prévue
struct CaseJour: View {
    let date: Date
    let log: LogItem?
    let absent: Bool, aujourdhui: Bool
    var prevu = false

    var body: some View {
        let haut = log.map { P.day($0.day).upper }
        Text("\(Series.calendrier.component(.day, from: date))")
            .font(.callout.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.5)
            .foregroundStyle(log != nil ? .white : aujourdhui ? T.accent : T.ink)
            .frame(width: 36, height: 36)
            .background(Circle().fill(haut.map { $0 ? T.accent : T.ink } ?? (absent ? T.line : .clear)))
            .overlay(Circle().strokeBorder(log != nil ? .clear : aujourdhui ? T.accent : prevu ? Color(hex: 0xBDBDB8) : .clear, lineWidth: aujourdhui ? 2 : 1.5))
            .frame(maxWidth: .infinity, minHeight: 44)
            .accessibilityLabel(JourTexte.long(date))
            .accessibilityValue(log.map { P.day($0.day).titleL } ?? (absent ? L("Absence") : prevu ? L("Prévue") : ""))
    }
}
