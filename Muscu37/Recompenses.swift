import SwiftUI

/// Récompenses : fin d'étape (+XP) ou nouveau niveau / nouveau rang
struct RewardOverlay: View {
    let event: RewardEvent
    let onClose: () -> Void
    @State private var pop = false
    @State private var spin = false

    var body: some View {
        ZStack {
            if event.level != nil {
                Color(hex: 0x14161C).ignoresSafeArea()
                VStack(spacing: 10) {
                    Text("Niveau supérieur").font(.subheadline.weight(.heavy)).tracking(2).textCase(.uppercase).foregroundStyle(Color(hex: 0xFF8FA4))
                    ZStack {
                        if Prefs.rewardAnim {
                            ForEach(0..<8, id: \.self) { i in
                                Capsule().fill(Color(hex: 0xC3CAD3).opacity(0.16)).frame(width: 20, height: 300)
                                    .rotationEffect(.degrees(Double(i) * 22.5 + (spin ? 360 : 0)))
                            }
                        }
                        if let r = event.newRank {
                            // Le personnage dépasse au-dessus du médaillon : on descend le tout pour qu'il tienne dans le cadre
                            RankBadge(rank: Ranks.get(r), size: 170).offset(y: 45)
                        } else {
                            Text("\(event.level ?? 1)").font(T.display(120)).foregroundStyle(.white)
                        }
                    }
                    .frame(height: 320)
                    .scaleEffect(pop ? 1 : 0.5)
                    .opacity(pop ? 1 : 0)
                    Text(event.newRank.map { Ranks.get($0).name.uppercased() } ?? event.label.uppercased())
                        .font(T.display(60)).foregroundStyle(.white)
                    Text(event.newRank != nil ? String(localized: "\(event.label) · nouveau rang et nouvelle pose") : L("Continue comme ça"))
                        .font(.headline).foregroundStyle(Color(hex: 0xC7C7CC))
                    Spacer().frame(height: 20)
                    Button("Continuer", action: onClose).buttonStyle(PrimaryButton()).padding(.horizontal, 24)
                }
            } else {
                Color.black.opacity(0.25).ignoresSafeArea().onTapGesture(perform: onClose)
                VStack(spacing: 8) {
                    BarbellView(skin: Skins.get(Store.shared.data.skin)).frame(width: 120)
                    Text(event.label).font(.subheadline.weight(.heavy)).textCase(.uppercase).foregroundStyle(T.accent)
                    Text("+\(event.xp) XP").font(T.display(64)).foregroundStyle(T.ink)
                    Text(event.xp >= 40 ? L("Étape terminée + bonus « tout réussi »") : L("Étape terminée")).font(.subheadline).foregroundStyle(T.sub)
                }
                .padding(28)
                .background(RoundedRectangle(cornerRadius: 28).fill(T.card))
                .overlay { if Prefs.rewardAnim { Burst(trigger: 1, size: 220) } }
                .scaleEffect(pop ? 1 : 0.6)
                .opacity(pop ? 1 : 0)
                .task {
                    try? await Task.sleep(nanoseconds: 1_800_000_000)
                    onClose()
                }
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.6)) { pop = true }
            withAnimation(.linear(duration: 14).repeatForever(autoreverses: false)) { spin = true }
        }
        .accessibilityAddTraits(.isModal)
    }
}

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
        .onAppear { withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: false)) { shine = true } }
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
            Text(skin.name.uppercased()).font(T.display(44))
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
