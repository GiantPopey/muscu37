import SwiftUI

/// Collection des barres, par rareté
struct SkinsView: View {
    @Environment(Store.self) private var store
    @State private var detail: String?

    var body: some View {
        let p = store.progression
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("\(Skins.all.filter { Skins.unlocked($0.id, p) }.count) / \(Skins.all.count) débloquées").font(.subheadline).foregroundStyle(T.sub)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                    ForEach(Skins.all) { s in
                        Button { detail = s.id } label: { SkinTile(skin: s, unlocked: Skins.unlocked(s.id, p), equipped: store.data.skin == s.id) }
                            .buttonStyle(.plain)
                    }
                }
            }
            .padding(16)
        }
        .background(T.bg)
        .navigationTitle("Barres")
        .sheet(item: Binding(get: { detail.map { SkinID(id: $0) } }, set: { detail = $0?.id })) { s in
            SkinDetail(skin: Skins.get(s.id)).environment(store).presentationDetents([.large])
        }
    }
}

struct SkinID: Identifiable { var id: String }

struct SkinTile: View {
    let skin: Skin
    let unlocked: Bool
    let equipped: Bool
    @State private var shine = false
    var body: some View {
        let dark = skin.rarity.shiny
        VStack(alignment: .leading, spacing: 6) {
            Text(skin.rarity.label).font(.caption2.weight(.heavy)).textCase(.uppercase)
                .foregroundStyle(dark ? Color(hex: 0xFFD36B) : skin.rarity.color)
            BarbellView(skin: skin).frame(maxWidth: .infinity).padding(.horizontal, 4)
            Text(skin.name).font(.footnote.weight(.heavy)).foregroundStyle(dark ? .white : T.ink).frame(maxWidth: .infinity)
            HStack(spacing: 3) {
                if !unlocked { Image(systemName: "lock.fill") }
                Text(equipped ? L("Équipée") : (unlocked ? L("Débloquée") : skin.condition)).lineLimit(2)
            }
            .font(.caption2).foregroundStyle(equipped ? T.accent : (dark ? Color(hex: 0xC9C3D6) : T.sub))
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
        }
        .padding(8)
        .frame(minHeight: 130)
        .background(RoundedRectangle(cornerRadius: 16).fill(dark ? Color(hex: skin.rarity == .legendaire ? 0x1E1708 : 0x160F26) : T.card))
        .overlay {
            if dark && Prefs.rewardAnim {
                Rectangle().fill(LinearGradient(colors: [.white.opacity(0), .white.opacity(0.35), .white.opacity(0)], startPoint: .leading, endPoint: .trailing)).frame(width: 46).rotationEffect(.degrees(25))
                    .offset(x: shine ? 120 : -120)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .allowsHitTesting(false)
            }
        }
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(equipped ? T.accent : (dark ? skin.rarity.color : .clear), lineWidth: 2))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .onAppear { if !UIAccessibility.isReduceMotionEnabled { withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: false)) { shine = true } } }
    }
}

struct SkinDetail: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let skin: Skin
    var body: some View {
        let p = store.progression
        let ok = Skins.unlocked(skin.id, p)
        VStack(spacing: 16) {
            HStack {
                Text(skin.rarity.label).font(.caption.weight(.heavy)).textCase(.uppercase)
                    .padding(.horizontal, 12).padding(.vertical, 5)
                    .overlay(Capsule().strokeBorder(skin.rarity.color))
                    .foregroundStyle(skin.rarity.color)
                Spacer()
                Button("Fermer") { dismiss() }
            }
            BarbellView(skin: skin).frame(width: 300).padding(.vertical, 20)
                .shadow(color: skin.rarity.shiny ? skin.plate.0.opacity(0.6) : .clear, radius: 20)
            Text(skin.name).font(T.display(44))
            if ok {
                Text(store.data.skin == skin.id ? L("Équipée : elle apparaît dans le coach.") : L("Débloquée.")).foregroundStyle(T.sub)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Pour la débloquer").sectionLabel()
                    ForEach(Array(skin.progress(p).enumerated()), id: \.offset) { _, c in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack { Text(c.0).font(.headline); Spacer(); Text("\(min(c.1, c.2)) / \(c.2)").monospacedDigit().foregroundStyle(skin.rarity.color) }
                            ProgressView(value: Double(min(c.1, c.2)), total: Double(c.2)).tint(skin.rarity.color)
                        }
                    }
                }
                .padding(16).card()
            }
            Button { SoundKit.shared.reward(levelUp: skin.rarity.shiny, force: true) } label: {
                Label("Écouter le son de déblocage", systemImage: "speaker.wave.2.fill")
            }
            Spacer()
            if ok && store.data.skin != skin.id {
                Button("Équiper") { store.equip(skin.id); Haptics.success() }.buttonStyle(PrimaryButton())
            }
        }
        .padding(20)
        .background(T.bg)
    }
}
