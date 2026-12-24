import SwiftUI

// MARK: Bulle du mémo

/// Bulle du mémo : déplaçable au doigt, se colle au bord le plus proche (tout le pourtour de l'écran).
/// Bouton enfoncé, une croix apparaît dessous : la lâcher dessus masque la bulle (Profil › Bouton d'aide pour la remettre).
struct MemoBubble: View {
    @Environment(UIState.self) private var ui
    @AppStorage("memoHintSeen") private var hintSeen = false
    /// Bulle affichée ; masquée en la glissant sur la croix, réactivable dans Profil › Bouton d'aide
    @AppStorage("memoVisible") private var visible = true
    /// Bord (0 gauche, 1 droite, 2 haut, 3 bas) et position le long de ce bord (0…1)
    @AppStorage("memoEdge") private var edge = 1
    @AppStorage("memoAlong") private var along = 0.78
    @State private var drag: CGSize = .zero
    @State private var dragging = false
    @State private var overX = false
    @State private var pressed = false
    @State private var moved = false
    private let d: CGFloat = 56

    var body: some View {
        GeometryReader { geo in
            let area = CGRect(x: 12 + d / 2, y: 12 + d / 2, width: geo.size.width - 24 - d, height: geo.size.height - 24 - d)
            let base = point(in: area)
            // Croix de suppression juste sous la bulle (au-dessus si la bulle est en bas de l'écran)
            let cross = CGPoint(x: min(max(base.x, area.minX + 30), area.maxX - 30),
                                y: base.y + 110 <= area.maxY ? base.y + 110 : base.y - 110)
            ZStack {
                if dragging {
                    Image(systemName: "xmark")
                        .font(.system(size: 18, weight: .heavy)).foregroundStyle(.white)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(overX ? T.accent : T.ink.opacity(0.75)))
                        .scaleEffect(overX ? 1.25 : 1)
                        .position(cross)
                        .transition(.scale.combined(with: .opacity))
                        .accessibilityHidden(true)
                }
                bubble
                    .position(x: base.x + drag.width, y: base.y + drag.height)
                    // Un seul geste : toucher ouvre le mémo ; bouton enfoncé, la croix apparaît ; glisser déplace, lâcher sur la croix masque
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { v in
                                if !pressed {
                                    pressed = true
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                        if pressed { withAnimation(.snappy) { dragging = true } }
                                    }
                                }
                                if !moved && hypot(v.translation.width, v.translation.height) > 8 {
                                    moved = true
                                    withAnimation(.snappy) { dragging = true }
                                }
                                guard moved else { return }
                                drag = v.translation
                                let p = CGPoint(x: base.x + v.translation.width, y: base.y + v.translation.height)
                                let near = hypot(p.x - cross.x, p.y - cross.y) < 48
                                if near != overX { overX = near; if near { Haptics.tap() } }
                            }
                            .onEnded { v in
                                if !moved {
                                    openMemo()
                                } else if overX {
                                    Haptics.success()
                                    withAnimation(.spring(response: 0.3)) { visible = false }
                                } else {
                                    snap(CGPoint(x: base.x + v.translation.width, y: base.y + v.translation.height), in: area)
                                }
                                pressed = false; moved = false
                                drag = .zero; overX = false
                                withAnimation(.snappy) { dragging = false }
                            }
                    )
            }
            .overlay(alignment: .topLeading) {
                if !hintSeen {
                    Text("Mémo de la méthode · glisse sur la croix pour masquer")
                        .font(.caption.weight(.heavy)).foregroundStyle(.white)
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(Capsule().fill(T.ink))
                        .fixedSize()
                        .position(x: min(max(base.x, 150), geo.size.width - 150), y: base.y - d * 0.9)
                        .transition(.opacity)
                        .allowsHitTesting(false)
                }
            }
        }
        .task {
            guard !hintSeen else { return }
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            withAnimation { hintSeen = true }
        }
    }

    private var bubble: some View {
        Image(systemName: "questionmark.bubble.fill")
            .font(.system(size: 24, weight: .bold)).foregroundStyle(.white)
            .frame(width: d, height: d)
            .background(Circle().fill(T.accent))
            .shadow(color: T.accent.opacity(0.35), radius: 10, y: 4)
            .scaleEffect(dragging ? (overX ? 0.8 : 1.1) : 1)
            .contentShape(Circle())
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { openMemo() }
            .accessibilityAction(named: Text("Masquer la bulle")) { visible = false }
            .accessibilityLabel("Mémo de la méthode")
            .accessibilityHint("Glisse-la sur la croix pour la masquer ; elle revient avec Profil, Bouton d'aide")
            .accessibilityIdentifier("memo")
    }

    private func openMemo() {
        hintSeen = true
        ui.showMemo = true
    }

    private func point(in r: CGRect) -> CGPoint {
        let t = min(max(along, 0), 1)
        switch edge {
        case 0: return CGPoint(x: r.minX, y: r.minY + r.height * t)
        case 2: return CGPoint(x: r.minX + r.width * t, y: r.minY)
        case 3: return CGPoint(x: r.minX + r.width * t, y: r.maxY)
        default: return CGPoint(x: r.maxX, y: r.minY + r.height * t)
        }
    }

    /// Colle la bulle au bord le plus proche du point lâché
    private func snap(_ p: CGPoint, in r: CGRect) {
        let x = min(max(p.x, r.minX), r.maxX), y = min(max(p.y, r.minY), r.maxY)
        let dists = [x - r.minX, r.maxX - x, y - r.minY, r.maxY - y]
        let e = dists.firstIndex(of: dists.min() ?? 0) ?? 1
        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
            edge = e
            along = e < 2 ? Double((y - r.minY) / max(r.height, 1)) : Double((x - r.minX) / max(r.width, 1))
        }
    }
}
