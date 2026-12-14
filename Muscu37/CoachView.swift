import SwiftUI
import UIKit

/// Coach plein écran, façon app Horloge : anneau fluide, Annuler, Pause, +15 s.
struct CoachView: View {
    @Environment(Store.self) private var store
    @State private var engine = CoachEngine.shared
    @State private var showMemo = false

    var body: some View {
        let s = engine.step
        ZStack {
            T.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Button { engine.quit() } label: {
                        Image(systemName: "chevron.down").font(.headline.bold())
                            .frame(width: 44, height: 44).background(Circle().fill(T.card))
                    }
                    .foregroundStyle(T.ink)
                    .accessibilityLabel("Fermer le coach")
                    .accessibilityIdentifier("fermer-coach")
                    Spacer()
                    Text(engine.free ? "Minuteur" : "Étape \(engine.blockIndex + 1) · \(min(engine.at + 1, engine.steps.count))/\(engine.steps.count)")
                        .sectionLabel()
                    Spacer()
                    Button { showMemo = true } label: {
                        Text("?").font(.title3.weight(.heavy)).frame(width: 44, height: 44).background(Circle().fill(T.card))
                    }
                    .foregroundStyle(T.ink)
                    .accessibilityLabel("Mémo de la méthode")
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                ProgressView(value: Double(engine.at), total: Double(max(engine.steps.count, 1)))
                    .tint(T.accent)
                    .padding(.horizontal, 16).padding(.top, 10)

                Spacer(minLength: 10)
                if let s {
                    if s.work { workView(s) } else { restView(s) }
                }
                Spacer(minLength: 10)

                if engine.isRest {
                    HStack {
                        circleButton(engine.free ? "Annuler" : "Quitter", fg: T.ink, bg: Color(hex: 0xE4E4E0)) { engine.quit() }
                            .accessibilityIdentifier("annuler")
                        Spacer()
                        Button("+15 s") { engine.addTime(15) }
                            .font(.headline.bold())
                            .padding(.horizontal, 18).frame(height: 44)
                            .background(Capsule().fill(T.card))
                            .foregroundStyle(T.ink)
                        Spacer()
                        circleButton(engine.isPaused ? "Reprendre" : "Pause", fg: T.accent, bg: T.accentSoft) { engine.togglePause() }
                            .accessibilityIdentifier("pause")
                    }
                    .padding(.horizontal, 26)
                    .padding(.bottom, 16)
                }

                Button {
                    Haptics.tap()
                    engine.advance()
                } label: {
                    Text(engine.isRest ? "Passer le repos" : "Fait")
                }
                .buttonStyle(PrimaryButton(color: engine.isRest ? T.ink : T.accent))
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
                .accessibilityIdentifier(engine.isRest ? "passer" : "fait")
            }
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .sheet(isPresented: $showMemo) { MemoView() }
    }

    private func workView(_ s: Step) -> some View {
        VStack(spacing: 14) {
            Image(systemName: P.icon(s.ex)).font(.system(size: 40)).foregroundStyle(T.accent)
            Text(P.name(s.ex)).font(T.display(40)).textCase(.uppercase).multilineTextAlignment(.center)
                .lineLimit(2).minimumScaleFactor(0.6).padding(.horizontal, 20)
            Text(s.label).font(.system(size: 34, weight: .bold)).foregroundStyle(T.ink).multilineTextAlignment(.center)
            let k = s.ex + "|" + currentFmt()
            let kg = store.draft(engine.dayId, engine.week).kg[k] ?? store.startKg(s.ex, currentFmt())
            if let kg { Text("\(nf(kg)) kg").font(.title2.weight(.semibold).monospacedDigit()).foregroundStyle(T.sub) }
            BarbellView(skin: Skins.get(store.data.skin)).frame(width: 150).padding(.top, 6)
            repsDots(s)
        }
    }

    private func restView(_ s: Step) -> some View {
        VStack(spacing: 10) {
            Text(engine.free ? "Minuteur" : s.label).font(.subheadline.weight(.heavy)).textCase(.uppercase).foregroundStyle(T.accent)
            if let n = engine.nextWork {
                Text(P.name(n.ex)).font(T.display(34)).textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.6)
                Text("Ensuite : " + n.label).font(.subheadline).foregroundStyle(T.sub)
            }
            TimelineView(.animation(paused: engine.isPaused)) { tl in
                let left = engine.remaining(tl.date)
                let frac = left / max(engine.restTotal, 1)
                ZStack {
                    Circle().stroke(Color(hex: 0xE4E4E0), lineWidth: 9)
                    Circle().trim(from: 0, to: CGFloat(min(max(frac, 0), 1)))
                        .stroke(T.accent, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 6) {
                        Text(mmss(left)).font(.system(size: 80, weight: .thin).monospacedDigit()).foregroundStyle(T.ink)
                        if let e = engine.end {
                            Label(e.formatted(date: .omitted, time: .shortened), systemImage: "bell.fill")
                                .font(.subheadline).foregroundStyle(T.sub)
                        } else if engine.isPaused {
                            Text("En pause").font(.subheadline.bold()).foregroundStyle(T.accent)
                        }
                    }
                }
                .frame(width: 290, height: 290)
            }
            .padding(.top, 10)
        }
    }

    /// Pastilles 3-4-5-6-7 du cycle en cours
    @ViewBuilder
    private func repsDots(_ s: Step) -> some View {
        if let n = Int(s.label.split(separator: " ").first ?? ""), [3, 4, 5, 6, 7].contains(n), s.label.contains("rép") {
            HStack(spacing: 8) {
                ForEach([3, 4, 5, 6, 7], id: \.self) { r in
                    Text("\(r)").font(T.display(20))
                        .frame(width: 42, height: 42)
                        .background(Circle().fill(r < n ? Color(hex: 0xE4E4E0) : (r == n ? T.card : .clear)))
                        .overlay(Circle().strokeBorder(r == n ? T.accent : Color(hex: 0xD6D6D1), lineWidth: 2))
                        .foregroundStyle(r == n ? T.accent : T.sub)
                }
            }
            .padding(.top, 8)
        }
    }

    private func circleButton(_ t: String, fg: Color, bg: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(fg)
                .frame(width: 84, height: 84)
                .background(Circle().fill(bg))
                .overlay(Circle().strokeBorder(bg, lineWidth: 2).padding(-5))
        }
        .buttonStyle(.plain)
    }

    private func currentFmt() -> String {
        let d = P.day(engine.dayId)
        let b = d.blocks(engine.week)
        guard engine.blockIndex < b.count else { return "37" }
        return P.fmt(b[engine.blockIndex], upper: d.upper, week: engine.week)
    }
}

/// Mémo de la méthode, lisible en un coup d'œil
struct MemoView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("La méthode 3/7").font(T.display(48)).textCase(.uppercase)
                    Text("Beaucoup de répétitions avec très peu de repos : plus de travail utile en moins de temps.")
                        .foregroundStyle(Color(hex: 0x3A3A3C))
                    card("1 · Un cycle 3/7") {
                        HStack(alignment: .bottom, spacing: 10) {
                            ForEach([3, 4, 5, 6, 7], id: \.self) { n in
                                VStack(spacing: 4) {
                                    Text("\(n)").font(T.display(22))
                                    RoundedRectangle(cornerRadius: 8).fill(T.accent).frame(height: CGFloat(n * 12))
                                }
                            }
                        }
                        .frame(height: 120, alignment: .bottom)
                        Text("5 séries de **3, 4, 5, 6 puis 7** répétitions, **même charge**, **15 s** de repos entre chaque. Soit 25 répétitions.")
                    }
                    card("2 · Une étape superset") {
                        ForEach(Array([("≈ 2 min", "Cycle 1 · exercice A", 0), ("30 s", "Change de poste", 2), ("≈ 2 min", "Cycle 1 · exercice B", 1),
                                       ("2 min 30", "Repos", 2), ("≈ 2 min", "Cycle 2 · exercice A", 0), ("30 s", "Change de poste", 2),
                                       ("≈ 2 min", "Cycle 2 · exercice B", 1)].enumerated()), id: \.offset) { _, r in
                            HStack(spacing: 10) {
                                Text(r.0).font(.caption.bold()).foregroundStyle(T.sub).frame(width: 64, alignment: .trailing)
                                Text(r.1).font(.subheadline.bold())
                                    .padding(.horizontal, 12).padding(.vertical, 7)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(RoundedRectangle(cornerRadius: 10).fill(r.2 == 0 ? T.accentSoft : (r.2 == 1 ? T.ink : T.line)))
                                    .foregroundStyle(r.2 == 0 ? T.accentDark : (r.2 == 1 ? .white : Color(hex: 0x3A3A3C)))
                            }
                        }
                        Text("On alterne des **cycles complets**, jamais série par série.")
                    }
                    card("3 · Quelle charge ?") {
                        Text("≈ 70 % du max").font(T.display(36)).foregroundStyle(T.accent)
                        Text("Une charge que tu pourrais soulever **10 à 12 fois** d'affilée. La série de 7 doit être dure mais propre. Ton ressenti après chaque exercice aide l'app à ajuster.")
                    }
                    card("4 · L'étape Force") {
                        Text("Un exercice lourd en début de séance. Le format alterne chaque semaine :")
                        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                            GridRow { cell("", true); cell("Haut", true); cell("Bas", true) }
                            GridRow { cell("Semaine A", false, bold: true); cell("4 × 5", false, accent: true); cell("4 × 8", false) }
                            GridRow { cell("Semaine B", false, bold: true); cell("4 × 8", false); cell("4 × 5", false, accent: true) }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    card("5 · Les repos") {
                        ForEach(Array([("Entre deux séries 3/7", "15 s"), ("Changement d'exercice", "30 s"), ("Entre deux cycles", "2 min 30"),
                                 ("Force, entre deux séries", "1 min 30 à 2 min 30")].enumerated()), id: \.offset) { _, r in
                            HStack { Text(r.0); Spacer(); Text(r.1).bold().monospacedDigit() }
                            Divider()
                        }
                        Text("Le coach les chronomètre pour toi.").font(.footnote).foregroundStyle(T.sub)
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Les règles d'or").font(.caption.weight(.heavy)).tracking(1.2).textCase(.uppercase).foregroundStyle(Color(hex: 0xFF8FA4))
                        ForEach(["La technique avant la charge.",
                                 "Pas d'échec volontaire : la dernière série est dure, pas ratée.",
                                 "On ne monte pas chaque semaine : on monte quand c'est facile plusieurs fois.",
                                 "Une douleur articulaire ? On saute l'exercice, sans culpabiliser."], id: \.self) { r in
                            Label(r, systemImage: "checkmark").foregroundStyle(.white)
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 20).fill(T.ink))
                }
                .padding(16)
            }
            .background(T.bg)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fermer") { dismiss() } } }
        }
    }

    private func card<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).sectionLabel()
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20).fill(T.card))
    }

    private func cell(_ t: String, _ head: Bool, bold: Bool = false, accent: Bool = false) -> some View {
        Text(t).font(.subheadline.weight(head || bold || accent ? .heavy : .regular))
            .foregroundStyle(accent ? T.accent : T.ink)
            .frame(maxWidth: .infinity, minHeight: 38)
            .background(head ? T.line : T.card)
    }
}
