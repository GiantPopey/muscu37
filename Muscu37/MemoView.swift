import SwiftUI

/// Mémo de la méthode : l'essentiel d'abord, chaque règle s'ouvre quand on la touche
struct MemoView: View {
    @Environment(\.dismiss) private var dismiss
    enum Regle: CaseIterable { case charge, superset, force, repos, or }
    @State var ouvertes: Set<Regle> = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    cycle
                    VStack(spacing: 0) {
                        ForEach(Regle.allCases, id: \.self) { r in
                            if r != .charge { Rectangle().fill(T.line).frame(height: 1) }
                            regle(r)
                        }
                    }
                    .padding(.horizontal, 18).card()
                    Text("Beaucoup de répétitions avec très peu de repos : plus de travail utile en moins de temps.")
                        .font(.footnote).foregroundStyle(T.sub).padding(.horizontal, 6)
                }
                .padding(20)
            }
            .background(T.bg)
            .navigationTitle("La méthode 3/7").navigationBarTitleDisplayMode(.inline)
            .croix { dismiss() }
            .retourGlisse()
        }
    }

    private var cycle: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Un cycle 3/7").font(.title3.weight(.heavy)).foregroundStyle(T.ink)
            HStack(alignment: .bottom, spacing: 8) {
                ForEach([3, 4, 5, 6, 7], id: \.self) { n in
                    VStack(spacing: 4) {
                        Text("\(n)").font(.subheadline.weight(.heavy)).foregroundStyle(T.ink)
                        RoundedRectangle(cornerRadius: 8, style: .continuous).fill(T.accent).frame(height: CGFloat(16 + (n - 3) * 11))
                    }
                }
            }
            .accessibilityHidden(true)
            Text("Même charge, 15 s de repos entre les séries.").font(.callout).foregroundStyle(Self.encre).fixedSize(horizontal: false, vertical: true)
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading).card()
    }
    private static let encre = Color(hex: 0x3F3F44)

    private func regle(_ r: Regle) -> some View {
        let ouverte = ouvertes.contains(r), (titre, resume) = Self.textes(r)
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                Haptics.tap()
                withAnimation(.snappy) { if ouverte { ouvertes.remove(r) } else { ouvertes.insert(r) } }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(titre).font(.headline).foregroundStyle(T.ink)
                        Text(resume).font(.subheadline).foregroundStyle(T.sub)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Color(hex: 0xB4B4B9)).rotationEffect(.degrees(ouverte ? 90 : 0))
                }
                .padding(.vertical, 12).frame(minHeight: 68).contentShape(Rectangle())
            }
            .buttonStyle(Nu())
            .accessibilityValue(ouverte ? Text("Ouverte") : Text("Fermée"))
            .accessibilityIdentifier("memo-\(r)")
            if ouverte {
                VStack(alignment: .leading, spacing: 10) { detail(r) }
                    .font(.subheadline).foregroundStyle(Self.encre).fixedSize(horizontal: false, vertical: true).padding(.bottom, 18)
            }
        }
    }

    private static func textes(_ r: Regle) -> (String, String) {
        switch r {
        case .charge: (L("Quelle charge ?"), L("Une charge que tu pourrais soulever 10 à 12 fois"))
        case .superset: (L("Une étape superset"), L("Des cycles complets, jamais série par série"))
        case .force: (L("L'étape Force"), L("Lourd, peu de répétitions, longs repos"))
        case .repos: (L("Les repos"), L("15 s, 30 s ou 2 min 30"))
        case .or: (L("Les règles d'or"), L("La technique avant la charge"))
        }
    }

    @ViewBuilder private func detail(_ r: Regle) -> some View {
        switch r {
        case .charge:
            Text("≈ 70 % du max").font(.title2.weight(.heavy)).foregroundStyle(T.accent)
            Text("Une charge que tu pourrais soulever **10 à 12 fois** d'affilée. La série de 7 doit être dure mais propre. Ton ressenti après chaque exercice aide l'app à ajuster.")
        case .superset:
            ForEach(Array([(L("≈ 2 min"), L("Cycle 1 · exercice A"), 0), ("30 s", L("Change de poste"), 2), (L("≈ 2 min"), L("Cycle 1 · exercice B"), 1),
                           ("30 s", L("Change de poste"), 2), (L("≈ 2 min"), L("Cycle 2 · exercice A"), 0), ("30 s", L("Change de poste"), 2),
                           (L("≈ 2 min"), L("Cycle 2 · exercice B"), 1)].enumerated()), id: \.offset) { _, l in
                HStack(spacing: 10) {
                    Text(l.0).font(.caption.bold()).foregroundStyle(T.sub).frame(width: 64, alignment: .trailing)
                    Text(l.1).font(.subheadline.bold())
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 10).fill(l.2 == 0 ? T.accentSoft : (l.2 == 1 ? T.ink : T.line)))
                        .foregroundStyle(l.2 == 0 ? T.accentDark : (l.2 == 1 ? .white : Self.encre))
                }
            }
            Text("On alterne des **cycles complets**, jamais série par série. Le changement de poste sert de repos.")
        case .force:
            Text("Un exercice lourd en début de séance. Le format alterne à chaque tour du programme (semaine A, puis semaine B) :")
            Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow { cell("", true); cell(L("Haut"), true); cell(L("Bas"), true) }
                GridRow { cell(L("Semaine A"), false, bold: true); cell("4 × 5", false, accent: true); cell("4 × 8", false) }
                GridRow { cell(L("Semaine B"), false, bold: true); cell("4 × 8", false); cell("4 × 5", false, accent: true) }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))
        case .repos:
            ForEach(Array([(L("Entre deux séries 3/7"), "15 s"), (L("Superset, changement de poste"), "30 s"), (L("Un seul exercice, entre deux cycles"), L("2 min 30")),
                           (L("Force, entre deux séries"), L("1 min 30 à 2 min 30"))].enumerated()), id: \.offset) { _, l in
                HStack { Text(l.0); Spacer(); Text(l.1).bold().monospacedDigit() }
                Divider()
            }
            Text("15 à 30 s aux fentes. Un côté à la fois : gauche, puis droite, puis repos.")
            Text("Le coach les chronomètre pour toi.")
        case .or:
            ForEach([L("La technique avant la charge."),
                     L("Pas d'échec volontaire : la dernière série est dure, pas ratée."),
                     L("On ne monte pas chaque semaine : on monte quand c'est facile plusieurs fois."),
                     L("Une douleur articulaire ? On saute l'exercice, sans culpabiliser.")], id: \.self) { t in
                Label { Text(t) } icon: { Image(systemName: "checkmark").foregroundStyle(T.ok) }
            }
        }
    }

    private func cell(_ t: String, _ head: Bool, bold: Bool = false, accent: Bool = false) -> some View {
        Text(t).font(.subheadline.weight(head || bold || accent ? .heavy : .regular))
            .foregroundStyle(accent ? T.accent : T.ink)
            .frame(maxWidth: .infinity, minHeight: 38)
            .background(head ? T.line : Color(hex: 0xF7F7F5))
    }
}
