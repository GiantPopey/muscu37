import SwiftUI

/// Récompenses, ouvertes par le disque en haut de Rangs (planche 74) : les disques, la semaine et son défi, ou les barres
struct RecompensesView: View {
    @State var barres = false
    var body: some View {
        Group { if barres { SkinsView() } else { DisquesView() } }
            .safeAreaInset(edge: .top, spacing: 0) {
                Segments(id: "recompenses", choix: [(false, L("Disques")), (true, L("Barres"))], valeur: $barres)
                    .padding(.horizontal, 20).padding(.top, 5).background(T.bg)
            }
            .background(T.bg)
            .navigationTitle("Récompenses").navigationBarTitleDisplayMode(.inline)
    }
}

/// Collection des barres ; le titre vient de la page qui l'ouvre
struct SkinsView: View {
    @Environment(Store.self) private var store
    @State private var detail: SkinID?

    var body: some View {
        let p = store.progression
        ScrollView {
            VStack(spacing: 14) {
                Text("\(Skins.all.filter { Skins.unlocked($0.id, p) }.count) sur \(Skins.all.count) débloquées").font(.callout).foregroundStyle(T.sub)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                    ForEach(Skins.all) { s in
                        Button { detail = SkinID(id: s.id) } label: { SkinTile(skin: s, unlocked: Skins.unlocked(s.id, p), equipped: store.data.skin == s.id) }
                            .buttonStyle(Nu()).accessibilityIdentifier("barre-\(s.id)")
                    }
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 16)
        }
        .background(T.bg)
        .sheet(item: $detail) { s in SkinDetail(skin: Skins.get(s.id)).environment(store).presentationDetents([.large]) }
    }
}

/// Barre de progression rouge : niveau, conditions d'une barre
struct Jauge: View {
    let part: Double
    var body: some View {
        GeometryReader { g in
            Capsule().fill(Color(hex: 0xEAEAE6))
                .overlay(alignment: .leading) { Capsule().fill(T.accent).frame(width: max(part > 0 ? 11 : 0, g.size.width * min(max(part, 0), 1))) }
        }
        .frame(height: 11).accessibilityHidden(true)
    }
}

struct SkinID: Identifiable { var id: String }

struct SkinTile: View {
    let skin: Skin
    let unlocked: Bool
    let equipped: Bool
    var body: some View {
        VStack(spacing: 0) {
            BarbellView(skin: skin).frame(width: 140).opacity(unlocked ? 1 : 0.4)
            Text(skin.name).font(.callout.weight(.bold)).foregroundStyle(T.ink)
            Text(equipped ? L("Équipée") : (unlocked ? L("Débloquée") : skin.condition))
                .font(.subheadline.weight(equipped ? .bold : .regular)).foregroundStyle(equipped ? T.ink : T.sub).padding(.top, 2)
        }
        .lineLimit(1).minimumScaleFactor(0.7)
        .padding(.horizontal, 8).padding(.vertical, 12).frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(T.card))
        .overlay { if equipped { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(T.ink, lineWidth: 2.5) } }
        .accessibilityElement(children: .combine)
    }
}

struct SkinDetail: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let skin: Skin
    var body: some View {
        let p = store.progression, ok = Skins.unlocked(skin.id, p)
        NavigationStack {
            ScrollView {
                VStack(spacing: 4) {
                    BarbellView(skin: skin).frame(maxWidth: 290).padding(.vertical, 12)
                    Text(skin.name).font(.system(size: 38, weight: .heavy)).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.6)
                    Text(skin.rarity.label).font(.callout.weight(.semibold)).foregroundStyle(skin.rarity.color)
                    if ok {
                        Text(store.data.skin == skin.id ? L("Équipée : elle apparaît dans le coach.") : L("Débloquée.")).font(.callout).foregroundStyle(T.sub).padding(.top, 18)
                    } else {
                        Text("Pour la débloquer").font(.headline).foregroundStyle(T.ink).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 2).padding(.top, 28)
                        conditions(skin.progress(p)).padding(.top, 6)
                    }
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20).padding(.bottom, 12)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 10) {
                    if ok && store.data.skin != skin.id {
                        Button("Équiper") { store.equip(skin.id); Haptics.success() }.buttonStyle(PrimaryButton()).accessibilityIdentifier("barre-equiper")
                    }
                    Button("Écouter le son de déblocage") { SoundKit.shared.reward(levelUp: skin.rarity.shiny, force: true) }.buttonStyle(SecondaryButton())
                }
                .padding(.horizontal, 20).padding(.vertical, 12).background(T.bg)
            }
            .background(T.bg)
            .navigationTitle(skin.name).navigationBarTitleDisplayMode(.inline)
            .croix { dismiss() }
            .retourGlisse()
        }
    }

    private func conditions(_ l: [(String, Int, Int)]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(l.enumerated()), id: \.offset) { i, c in
                if i > 0 { Divider() }
                let fait = min(c.1, c.2)
                VStack(spacing: 10) {
                    HStack { Text(c.0).foregroundStyle(T.ink); Spacer(); Text(verbatim: "\(fait) / \(c.2)").monospacedDigit().foregroundStyle(T.sub) }.font(.callout.weight(.semibold))
                    Jauge(part: Double(fait) / Double(max(c.2, 1)))
                }
                .padding(.vertical, 16)
            }
        }
        .padding(.horizontal, 18).card()
    }
}
