import SwiftUI

/// Parcours des rangs : chemin sinueux qui se remplit avec l'expérience
struct RanksView: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    @State private var showSkins = false
    @State private var showDisques = false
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
                    SemaineCarte { showDisques = true }.padding(.horizontal, 16).padding(.top, 12)
                    GeometryReader { geo in
                        let w = geo.size.width
                        let pts = (0..<10).map { CGPoint(x: $0 % 2 == 0 ? w * 0.28 : w * 0.72, y: top + CGFloat($0) * gap) }
                        let done = RankPath.avance(rang: p.rank, progres: p.nextRankProgress, points: pts, largeur: w)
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
            .pageHeader(title: "Rangs")
            .navigationDestination(isPresented: $showSkins) { SkinsView() }
            .navigationDestination(isPresented: $showDisques) { DisquesView() }
        }
        .profileSheet(tab: 1, ui: ui, store: store)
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
            Text(r.name).font(T.display(28)).foregroundStyle(T.ink)
            // Le nom du rang suffit : pas de nom de pose en dessous (retour de Yen)
            if r.id < p.rank {
                Text("Obtenu").font(.caption.weight(.heavy)).foregroundStyle(T.ok)
            } else if r.id == p.rank {
                Text("Ton rang").font(.caption.weight(.heavy)).foregroundStyle(T.accent)
            } else if r.id == p.rank + 1 {
                Text("Prochain · \(Int(p.nextRankProgress * 100)) %").font(.caption.weight(.heavy)).foregroundStyle(T.ink)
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
                            guard !Store.isUITest, !UIAccessibility.isReduceMotionEnabled else { return }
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

    /// Part du chemin parcourue : la progression se mesure entre deux médaillons, sur la route visible.
    /// Le pion n'entre jamais dans le cercle d'un rang pas encore gagné.
    static func avance(rang: Int, progres: Double, points: [CGPoint], largeur: CGFloat) -> Double {
        guard rang < points.count else { return 1 }
        // Tous les tronçons ont la même forme (un sur deux en miroir) : le premier suffit
        let a = points[0], b = points[1]
        let route = RankPath(points: [a, b]).path(in: CGRect(x: 0, y: 0, width: largeur, height: 0))
        func loin(_ t: Double, _ c: CGPoint, _ d: CGFloat) -> Bool {
            let q = route.trimmedPath(from: 0, to: t).currentPoint ?? a
            return hypot(q.x - c.x, q.y - c.y) >= d
        }
        // Rayon du médaillon (75) + rayon du pion (22) + un peu de route visible
        var (dedans, debut) = (0.001, 0.5), (fin, trop) = (0.5, 1.0)
        for _ in 0..<10 {
            let m = (dedans + debut) / 2, n = (fin + trop) / 2
            if loin(m, a, 101) { debut = m } else { dedans = m }
            if loin(n, b, 109) { fin = n } else { trop = n }
        }
        return (Double(rang - 1) + debut + (fin - debut) * min(max(progres, 0), 1)) / Double(points.count - 1)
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
