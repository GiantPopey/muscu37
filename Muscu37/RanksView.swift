import SwiftUI

/// Parcours des rangs (planche 74) : une route en S qui se remplit avec l'expérience. Disques, barres et défi : par le rond de l'en-tête
struct RanksView: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    @State private var showRecompenses = false

    var body: some View {
        let p = store.progression
        let live = Prefs.rewardAnim && ui.tab == 1
        NavigationStack {
            ScrollView {
                // En bas : la place de la mini-barre du coach
                route(p, live: live).frame(height: RankPath.haut + RankPath.pas * 9 + 60 + 90).id("haut")
            }
            .background(T.bg)
            .overlay(alignment: .center) { if FrameProbeLabel.enabled { FrameProbeLabel() } }
            .pageHeader(title: "Rangs", onglet: 1)
            // À gauche de la photo, dans l'en-tête figé : visible où que l'on soit dans la page
            .overlay(alignment: .topTrailing) { DisquesBouton { showRecompenses = true }.padding(.top, 12).padding(.trailing, 86) }
            .navigationDestination(isPresented: $showRecompenses) { RecompensesView() }
        }
        .profileSheet(tab: 1, ui: ui, store: store)
    }

    /// La route, les dix médaillons et le pion
    private func route(_ p: Progression, live: Bool) -> some View {
        GeometryReader { geo in
            let w = geo.size.width
            let pts = RankPath.medaillons(w)
            let done = RankPath.avance(rang: p.rank, progres: p.nextRankProgress, points: pts, largeur: w)
            let path = RankPath(points: pts)
            ZStack(alignment: .topLeading) {
                // Chemin tracé en vecteurs (pas de drawingGroup : une image de 1170 × 7400 px gelait l'ouverture de l'onglet)
                path.stroke(Color(hex: 0xE2DFD7), style: StrokeStyle(lineWidth: 20, lineCap: .round, lineJoin: .round))
                path.trim(from: 0, to: done).stroke(T.accent, style: StrokeStyle(lineWidth: 20, lineCap: .round, lineJoin: .round))
                path.stroke(.white.opacity(0.8), style: StrokeStyle(lineWidth: 3, dash: [11, 12]))
                ForEach(Ranks.list) { r in
                    let i = r.id - 1, x = pts[i].x, gauche = i % 2 == 0
                    let mode = revealMode(r.id, p), large = (gauche ? w - x : x) - 78 - 20
                    RankBadge(rank: r, size: 120, route: true, mode: mode, live: live)
                        .position(pts[i])
                    label(r, p: p, mode: mode, left: gauche)
                        .frame(width: large, alignment: gauche ? .leading : .trailing)
                        .position(x: gauche ? x + 78 + large / 2 : x - 78 - large / 2, y: pts[i].y - 5)
                }
                let me = path.path(in: CGRect(origin: .zero, size: geo.size)).trimmedPath(from: 0, to: max(done, 0.001)).currentPoint ?? pts[0]
                Text("Toi").font(.caption.weight(.heavy)).foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(T.ink))
                    .overlay(Circle().strokeBorder(.white, lineWidth: 3))
                    .position(me)
            }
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
        VStack(alignment: left ? .leading : .trailing, spacing: 0) {
            Text("Niveaux \(r.from) à \(r.to)").font(.subheadline).foregroundStyle(T.sub)
            Text(r.name).font(.title2.weight(.heavy)).foregroundStyle(T.ink)
            // Le nom du rang suffit : pas de nom de pose en dessous (retour de Yen)
            if r.id < p.rank {
                Text("Obtenu").font(.subheadline.weight(.bold)).foregroundStyle(T.ok)
            } else if r.id == p.rank {
                Text("Ton rang").font(.subheadline.weight(.bold)).foregroundStyle(T.accent)
            } else if r.id == p.rank + 1 {
                Text("Prochain · \(Int(p.nextRankProgress * 100)) %").font(.subheadline.weight(.bold)).foregroundStyle(T.ink)
            } else {
                Text("Caché pour l'instant").font(.subheadline.weight(.bold)).foregroundStyle(T.sub)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.7)
    }
}

/// Chemin en S entre les rangs : tracé de la planche 74, dessiné sur 393 points de large
struct RankPath: Shape {
    /// Hauteur du premier médaillon (son personnage tient sous l'en-tête) et distance entre deux
    static let haut: CGFloat = 78, pas: CGFloat = 160
    static func medaillons(_ w: CGFloat) -> [CGPoint] {
        (0..<10).map { CGPoint(x: ($0 % 2 == 0 ? 118 : 275) * w / 393, y: haut + CGFloat($0) * pas) }
    }
    let points: [CGPoint]
    func path(in rect: CGRect) -> Path {
        var p = Path()
        guard let first = points.first else { return p }
        p.move(to: first)
        for i in 0..<(points.count - 1) {
            let a = points[i], b = points[i + 1]
            let dx = (i % 2 == 0 ? -105 : 105) * rect.width / 393
            p.addCurve(to: b, control1: CGPoint(x: a.x + dx, y: a.y + 125), control2: CGPoint(x: b.x - dx, y: b.y - 125))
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
        // Rayon du médaillon (60) + rayon du pion (22) + un peu de route visible
        var (dedans, debut) = (0.001, 0.5), (fin, trop) = (0.5, 1.0)
        for _ in 0..<10 {
            let m = (dedans + debut) / 2, n = (fin + trop) / 2
            if loin(m, a, 86) { debut = m } else { dedans = m }
            if loin(n, b, 94) { fin = n } else { trop = n }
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
