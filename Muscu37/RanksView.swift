import SwiftUI

enum RevealMode { case full, near, hint, shadow }

/// Médaillon d'un rang : le personnage sort du cadre ; ombre floue tant qu'il n'est pas débloqué.
/// Immobile par défaut ; un toucher lui fait prendre sa pose : relâché → _mid1 → _mid2 → _pose en coupes franches
/// (environ 12 images/s, comme un anime), pose tenue quelques secondes, puis retour.
/// Un simple toucher : le défilement de la page n'est jamais bloqué (aucun glisser ni appui long ici).
struct RankBadge: View {
    let rank: Rank
    var size: CGFloat = 150
    var mode: RevealMode = .full
    /// Badge visible à l'écran (la pose s'arrête quand il sort de l'écran)
    var live: Bool = true
    @State private var taps = 0
    /// Image affichée : 0 = relâché, puis les étapes de la pose
    @State private var frame = 0
    @State private var back: Task<Void, Never>?

    var body: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: [rank.ring.0, rank.ring.1], startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle()
                .fill(mode == .full ? Color.white : Color(hex: 0xECEAE4))
                .padding(8)
        }
        .frame(width: size, height: size)
        // Ombre douce préparée une fois pour toutes (une vraie ombre se recalculait pour chaque médaillon)
        .background { Image("medaillon_ombre").resizable().frame(width: size * 1.4, height: size * 1.4) }
        // Le personnage est posé par-dessus : il dépasse du médaillon sans jamais agrandir le cercle
        .overlay { art }
        .overlay {
            if mode == .full && rank.id >= 5 {
                ForEach(0..<3, id: \.self) { i in
                    Image(systemName: "sparkle").font(.system(size: 13)).foregroundStyle(Color(hex: 0xFFE08A))
                        .offset(x: [-size * 0.42, size * 0.38, size * 0.44][i], y: [-size * 0.30, -size * 0.40, size * 0.25][i])
                }
            }
        }
        .background {
            // Halo fixe des grands rangs
            if mode == .full && rank.id >= 7 {
                Circle().fill(RadialGradient(colors: [Color(hex: 0xFFD76E).opacity(0.75), .clear], center: .center, startRadius: size * 0.42, endRadius: size * 0.62))
                    .frame(width: size * 1.3, height: size * 1.3)
            }
        }
        .keyframeAnimator(initialValue: BoomValues(), trigger: taps) { v, k in
            v.scaleEffect(k.scale).rotationEffect(.degrees(k.angle))
        } keyframes: { _ in
            KeyframeTrack(\.scale) {
                SpringKeyframe(1.22, duration: 0.18)
                SpringKeyframe(0.94, duration: 0.18)
                SpringKeyframe(1.0, duration: 0.3)
            }
            KeyframeTrack(\.angle) {
                LinearKeyframe(-8, duration: 0.15)
                LinearKeyframe(6, duration: 0.18)
                SpringKeyframe(0, duration: 0.3)
            }
        }
        .overlay { if taps > 0 { Burst(trigger: taps, size: size) } }
        .contentShape(Circle())
        .onTapGesture {
            guard mode == .full else { return }
            taps += 1
            Haptics.tap()
            let n = frames.count - 1
            guard n > 0 else { return }
            back?.cancel()
            back = Task { @MainActor in
                // Montée image par image, pose tenue, puis redescente
                for i in max(frame, 1)...n {
                    show(i)
                    try? await Task.sleep(for: .milliseconds(85))
                    if Task.isCancelled { return }
                }
                try? await Task.sleep(for: .seconds(2.2))
                for i in stride(from: n - 1, through: 0, by: -1) {
                    if Task.isCancelled { return }
                    show(i)
                    try? await Task.sleep(for: .milliseconds(100))
                }
            }
        }
        .onChange(of: live) { _, v in if !v { back?.cancel(); show(0) } }
        .onDisappear { back?.cancel(); show(0) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(mode == .full ? String(localized: "Rang \(rank.name)") : String(localized: "Rang \(rank.name), pas encore dévoilé"))
        .accessibilityAddTraits(mode == .full ? .isButton : [])
        .accessibilityIdentifier("rang-\(rank.id)")
    }

    /// Images de l'animation présentes dans l'app (les rangs 1 à 3 n'ont que l'image relâchée)
    private var frames: [String] { RankArt.frames(rank.image) }

    /// Coupe franche, sans fondu : un fondu ferait apparaître des bras fantômes
    private func show(_ i: Int) {
        var t = Transaction(); t.disablesAnimations = true
        withTransaction(t) { frame = i }
    }

    @ViewBuilder private var art: some View {
        // Hauteur du personnage : le bébé reste petit, les adultes dépassent largement du médaillon
        let big = size * RankBadge.scale(rank.id)
        // Pieds posés un peu au-dessus du bas du cercle
        let dy = size * 0.41 - big / 2
        switch mode {
        case .full:
            RankArt.image(frames[min(frame, frames.count - 1)]).resizable().scaledToFit()
                .frame(width: big, height: big)
                .offset(y: dy)
        case .near, .hint, .shadow:
            // Versions floutées calculées une fois pour toutes (marge de 12,5 % de chaque côté)
            RankArt.image(rank.image + (mode == .near ? "_near" : mode == .hint ? "_hint" : "_shadow"))
                .resizable().scaledToFit().frame(width: big * 1.25, height: big * 1.25)
                .offset(y: dy)
        }
    }

    static func scale(_ id: Int) -> CGFloat { id == 1 ? 1.18 : 1.6 }
}

struct BoomValues {
    var scale: CGFloat = 1
    var angle: Double = 0
}

/// Gerbe de confettis au toucher d'un badge
struct Burst: View {
    let trigger: Int
    let size: CGFloat
    @State private var go = false
    private let colors: [Color] = [T.accent, Color(hex: 0xF2C230), Color(hex: 0x7FD3EE), .white]
    var body: some View {
        ZStack {
            Circle().strokeBorder(Color(hex: 0xF2C230), lineWidth: 6)
                .scaleEffect(go ? 1.6 : 0.6).opacity(go ? 0 : 0.9)
            ForEach(0..<12, id: \.self) { i in
                let a = Double(i) / 12 * 2 * .pi
                Circle().fill(colors[i % colors.count]).frame(width: 10, height: 10)
                    .offset(x: go ? cos(a) * size * 0.75 : 0, y: go ? sin(a) * size * 0.75 : 0)
                    .opacity(go ? 0 : 1)
            }
        }
        .allowsHitTesting(false)
        .onChange(of: trigger, initial: true) { _, _ in
            go = false
            withAnimation(.easeOut(duration: 0.7)) { go = true }
        }
    }
}

/// Parcours des rangs : chemin sinueux qui se remplit avec l'expérience
struct RanksView: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    @State private var showSkins = false
    @State private var stripes = false
    private let gap: CGFloat = 245
    private let top: CGFloat = 130

    var body: some View {
        let p = store.progression
        let live = Prefs.rewardAnim && ui.tab == 1
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    xpCard(p, live: live).padding(.horizontal, 16)
                    GeometryReader { geo in
                        let w = geo.size.width
                        let pts = (0..<10).map { CGPoint(x: $0 % 2 == 0 ? w * 0.28 : w * 0.72, y: top + CGFloat($0) * gap) }
                        let done = (Double(p.rank - 1) + (p.rank < 10 ? p.nextRankProgress : 0)) / 9
                        let path = RankPath(points: pts)
                        ZStack(alignment: .topLeading) {
                            path.stroke(Color(hex: 0xE2DFD7), style: StrokeStyle(lineWidth: 18, lineCap: .round, lineJoin: .round))
                            // Chemin tracé en vecteurs (pas de drawingGroup : une image de 1170 × 7400 px gelait l'ouverture de l'onglet)
                            ZStack {
                                path.stroke(Color(hex: 0xCFCAC0), style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [6, 12]))
                                path.trim(from: 0, to: done)
                                    .stroke(T.accent, style: StrokeStyle(lineWidth: 18, lineCap: .round, lineJoin: .round))
                                path.trim(from: 0, to: done)
                                    .stroke(.white.opacity(0.75), style: StrokeStyle(lineWidth: 5, lineCap: .round, dash: [10, 14]))
                            }
                            ForEach(Ranks.list) { r in
                                let i = r.id - 1
                                let mode = revealMode(r.id, p)
                                RankBadge(rank: r, size: 150, mode: mode, live: live)
                                    .position(pts[i])
                                label(r, p: p, mode: mode, left: i % 2 == 0)
                                    .frame(width: w * 0.44, alignment: i % 2 == 0 ? .leading : .trailing)
                                    .position(x: i % 2 == 0 ? w * 0.72 : w * 0.28, y: pts[i].y)
                            }
                            let me = path.path(in: CGRect(origin: .zero, size: geo.size)).trimmedPath(from: 0, to: max(done, 0.001)).currentPoint ?? pts[0]
                            Text("Toi").font(.caption.weight(.heavy)).foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                                .background(Circle().fill(T.ink))
                                .overlay(Circle().strokeBorder(.white, lineWidth: 3))
                                .shadow(radius: 6, y: 3)
                                .position(me)
                        }
                    }
                    .frame(height: top + gap * 9 + 120)
                    Button("Mes barres à débloquer") { showSkins = true }
                        .buttonStyle(PrimaryButton())
                        .padding(16)
                }
            }
            .background(T.bg)
            .overlay(alignment: .center) { if FrameProbeLabel.enabled { FrameProbeLabel() } }
            .navigationTitle("Rangs")
            .navigationDestination(isPresented: $showSkins) { SkinsView() }
        }
    }

    private func revealMode(_ k: Int, _ p: Progression) -> RevealMode {
        if k <= max(3, p.rank) { return .full }
        if k == p.rank + 1 {
            let x = p.nextRankProgress
            return x >= 0.67 ? .near : (x >= 0.34 ? .hint : .shadow)
        }
        return .shadow
    }

    private func label(_ r: Rank, p: Progression, mode: RevealMode, left: Bool) -> some View {
        VStack(alignment: left ? .leading : .trailing, spacing: 2) {
            Text("Niv. \(r.from) à \(r.to)").font(.caption.bold()).foregroundStyle(T.sub)
            Text(r.name.uppercased()).font(T.display(28)).foregroundStyle(T.ink)
            if r.id < p.rank {
                Text("Obtenu").font(.caption.weight(.heavy)).foregroundStyle(T.ok)
                Text(r.pose).font(.caption).foregroundStyle(T.sub)
            } else if r.id == p.rank {
                Text("Ton rang").font(.caption.weight(.heavy)).foregroundStyle(T.accent)
                Text(r.pose).font(.caption).foregroundStyle(T.sub)
            } else if r.id == p.rank + 1 {
                Text("Prochain · \(Int(p.nextRankProgress * 100)) %").font(.caption.weight(.heavy)).foregroundStyle(T.ink)
                Text("Pose : ???").font(.caption).foregroundStyle(T.sub)
            } else {
                Text(mode == .full ? r.pose : L("Pose : ???")).font(.caption).foregroundStyle(T.sub)
            }
        }
        .multilineTextAlignment(left ? .leading : .trailing)
    }

    private func xpCard(_ p: Progression, live: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Niveau \(p.level)").font(.headline.weight(.heavy))
                Spacer()
                Text("\(p.xp - p.levelStart) / \(p.levelEnd - p.levelStart) XP").font(.subheadline.monospacedDigit()).foregroundStyle(T.sub)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(T.line)
                    Capsule().fill(T.accent)
                        .overlay(alignment: .leading) {
                            HStack(spacing: 14) { ForEach(0..<40, id: \.self) { _ in Rectangle().fill(.white.opacity(0.22)).frame(width: 14).rotationEffect(.degrees(30)) } }
                                .offset(x: stripes && live ? -28 : 0)
                        }
                        .clipShape(Capsule())
                        .frame(width: max(22, g.size.width * min(max(p.levelProgress, 0), 1)))
                        .onAppear {
                            // Animation continue : coupée en test automatique, sinon XCTest attend indéfiniment que l'app soit au repos
                            guard !Store.isUITest else { return }
                            withAnimation(.linear(duration: 1).repeatForever(autoreverses: false)) { stripes = true }
                        }
                    Text("\(p.level + 1)").font(.caption.weight(.heavy)).foregroundStyle(T.sub)
                        .frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, 8)
                }
            }
            .frame(height: 22)
            Text("Encore **\(p.levelEnd - p.xp) XP** pour le niveau \(p.level + 1).")
                .font(.footnote).foregroundStyle(Color(hex: 0x3A3A3C))
        }
        .padding(16)
        .card()
        .padding(.top, 8)
    }
}

/// Chemin en S entre les rangs, avec une boucle entre chaque badge
struct RankPath: Shape {
    let points: [CGPoint]
    func path(in rect: CGRect) -> Path {
        var p = Path()
        guard let first = points.first else { return p }
        p.move(to: first)
        for i in 0..<(points.count - 1) {
            let a = points[i], b = points[i + 1]
            let s: CGFloat = i % 2 == 0 ? 1 : -1
            let m = CGPoint(x: (a.x + b.x) / 2 - s * 115 * rect.width / 390, y: (a.y + b.y) / 2)
            p.addCurve(to: m, control1: CGPoint(x: a.x - s * 95, y: a.y + 95), control2: CGPoint(x: m.x - s * 40, y: m.y - 75))
            p.addCurve(to: b, control1: CGPoint(x: m.x + s * 40, y: m.y + 75), control2: CGPoint(x: b.x + s * 95, y: b.y - 95))
        }
        return p
    }
}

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

/// Images des rangs décodées à l'avance (au lancement), pour une ouverture instantanée de l'onglet
enum RankArt {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var cache: [String: UIImage] = [:]

    static func image(_ name: String) -> Image {
        lock.lock(); let ui = cache[name]; lock.unlock()
        if let ui { return Image(uiImage: ui) }
        return Image(name)
    }

    /// Images de l'animation d'un rang, dans l'ordre : relâché, intermédiaires, pose
    /// Liste fixe (aucune recherche d'image pendant l'affichage) : les rangs 4 à 10 ont 2 intermédiaires et une pose
    static func frames(_ base: String) -> [String] {
        guard let k = Int(base.dropFirst(4)), k >= 4 else { return [base] }
        return [base] + ["_mid1", "_mid2", "_pose"].map { base + $0 }
    }

    /// L'image existe-t-elle dans l'app ?
    nonisolated(unsafe) private static var known: [String: Bool] = [:]
    static func exists(_ name: String) -> Bool {
        lock.lock(); let k = known[name] ?? (cache[name] != nil ? true : nil); lock.unlock()
        if let k { return k }
        let found = UIImage(named: name) != nil
        lock.lock(); known[name] = found; lock.unlock()
        return found
    }

    static func preload() {
        // D'abord ce qui s'affiche à l'ouverture de l'onglet, ensuite les images de pose (utiles seulement au toucher)
        var names: [String] = []
        for r in Ranks.list { names += [r.image, r.image + "_near", r.image + "_hint", r.image + "_shadow"] }
        for r in Ranks.list { names += frames(r.image).dropFirst() }
        let all = names
        Task.detached(priority: .utility) {
            for n in all {
                guard let ui = UIImage(named: n)?.preparingForDisplay() else { continue }
                lock.lock(); cache[n] = ui; lock.unlock()
            }
        }
    }
}

/// Tests automatiques seulement : mesure l'écart entre deux images affichées pendant que la page Rangs est ouverte
@Observable final class FrameProbe: NSObject {
    static let shared = FrameProbe()
    private var link: CADisplayLink?
    private var last: CFTimeInterval = 0
    private var gaps: [Double] = []
    /// Publié seulement à l'arrêt : pendant la mesure rien ne change à l'écran, sinon XCTest attend sans fin que l'app soit au repos
    var summary = "n=0"

    func start() {
        link?.invalidate()
        gaps = []; last = 0
        let l = CADisplayLink(target: self, selector: #selector(step(_:)))
        l.add(to: .main, forMode: .common)
        link = l
    }

    @objc private func step(_ l: CADisplayLink) {
        if last > 0 { gaps.append((l.timestamp - last) * 1000) }
        last = l.timestamp
    }

    func stop() {
        link?.invalidate(); link = nil
        guard !gaps.isEmpty else { summary = "n=0"; return }
        let sorted = gaps.sorted()
        let p95 = sorted[Int(Double(sorted.count - 1) * 0.95)]
        let slow = gaps.filter { $0 > 50 }.count
        summary = "n=\(gaps.count) p95=\(Int(p95.rounded())) max=\(Int((sorted.last ?? 0).rounded())) slow=\(slow)"
    }
}

/// Uniquement pour le test de fluidité (argument « -probe ») : démarrer, défiler, arrêter, lire le résultat
struct FrameProbeLabel: View {
    @State private var probe = FrameProbe.shared
    static var enabled: Bool { ProcessInfo.processInfo.arguments.contains("-probe") }
    var body: some View {
        HStack(spacing: 0) {
            Text(probe.summary).font(.system(size: 1)).frame(width: 40, height: 40)
                .accessibilityIdentifier("frame-probe")
                .accessibilityLabel(probe.summary)
            // Zones de 40 pt bien séparées : un toucher du test ne peut pas tomber sur le mauvais bouton
            Button { probe.start() } label: { Color.clear.frame(width: 40, height: 40).contentShape(Rectangle()) }
                .accessibilityIdentifier("frame-probe-start")
            Button { probe.stop() } label: { Color.clear.frame(width: 40, height: 40).contentShape(Rectangle()) }
                .accessibilityIdentifier("frame-probe-stop")
        }
        .opacity(0.02)
        // Mesure lancée dès l'ouverture (le bouton start la remet à zéro) : rien n'est publié avant l'arrêt
        .onAppear {
            probe.start()
            // Résultat publié tout seul : le test n'a pas besoin de toucher un bouton invisible
            Task { @MainActor in try? await Task.sleep(for: .seconds(30)); probe.stop() }
        }
        .onDisappear { probe.stop() }
    }
}
