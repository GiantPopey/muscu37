import SwiftUI

/// Bouton « Fin » du coach et « Arrêter » de la mini-barre : l'étape seulement, ou toute la séance. Toucher à côté : l'étape continue
struct FinDuCoach: ViewModifier {
    @Binding var ouvert: Bool
    @State private var garder = false
    @State private var engine = CoachEngine.shared

    func body(content: Content) -> some View {
        let velo = engine.minutesVelo
        content
            .confirmationDialog("Que veux-tu terminer ?", isPresented: $ouvert, titleVisibility: .visible) {
                Button("Abandonner l'étape") {
                    if !engine.refaite, engine.seriesFinies > 0 || engine.minutesVelo > 0 { garder = true } else { engine.abandonnerEtape(garder: false) }
                }
                Button("Terminer et enregistrer la séance") { engine.finishSession() }
            }
            .alert(String(localized: "Enregistrer l'étape \(engine.blockIndex + 1) ?"), isPresented: $garder) {
                Button(velo > 0 ? String(localized: "Oui, garder mes \(velo) min") : L("Oui, garder les séries faites")) { engine.abandonnerEtape(garder: true) }
                Button("Non, effacer l'étape", role: .destructive) { engine.abandonnerEtape(garder: false) }
                Button("Annuler", role: .cancel) {}
            } message: {
                Text(velo > 0 ? String(localized: "\(velo) min de vélo sur \(engine.minutesPrevues). La séance continue dans les deux cas.")
                     : engine.seriesFinies == 1 ? L("1 série faite. La séance continue dans les deux cas.")
                     : String(localized: "\(engine.seriesFinies) séries faites. La séance continue dans les deux cas."))
            }
    }
}

// MARK: Mini-barre du coach réduit (façon lecteur Apple Music)

struct MiniCoachBar: View {
    @State private var engine = CoachEngine.shared
    /// Glisser vers la gauche, comme dans Messages : le bouton « Arrêter » apparaît derrière la barre
    @State private var offset: CGFloat = 0
    @State private var depart: (x: CGFloat, doigt: CGFloat)?
    @State private var plein = false
    @State private var large: CGFloat = 361
    @State private var fin = false
    private let reveal: CGFloat = 96

    var body: some View {
        ZStack(alignment: .trailing) {
            // Arrêter pose la même question que « Fin » dans le coach
            Button { stop() } label: {
                VStack(spacing: 2) {
                    Image(systemName: "stop.fill").font(.headline)
                    Text("Arrêter").font(.caption.weight(.heavy))
                }
                .foregroundStyle(.white)
                // Le bouton s'étire avec la barre
                .frame(width: max(reveal, -offset) - 8)
                .frame(maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(T.accent))
            }
            .opacity(offset < -8 ? 1 : 0)
            .accessibilityIdentifier("arreter-seance")
            Button {
                // Barre décalée : un toucher la remet en place au lieu de rouvrir le coach
                if offset != 0 { withAnimation(Ressort.fermer) { offset = 0 }; return }
                engine.minimized = false
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle().fill(T.accentSoft)
                        Image(systemName: engine.isRest ? "timer" : "figure.strengthtraining.traditional")
                            .font(.headline).foregroundStyle(T.accent)
                    }
                    .frame(width: 40, height: 40)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(engine.isRest ? (engine.step?.label ?? "") : P.name(engine.step?.ex ?? ""))
                            .font(.subheadline.weight(.heavy)).foregroundStyle(T.ink).lineLimit(1)
                        Text(engine.free ? String(localized: "Minuteur") : (engine.step?.work == true ? (engine.step?.label ?? "")
                             : engine.nextWork.map { String(localized: "Ensuite : ") + ($0.isSegment ? $0.label : P.name($0.ex)) } ?? String(localized: "Fin de l'étape")))
                            .font(.caption).foregroundStyle(T.sub).lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    if engine.isRest {
                        TimelineView(.periodic(from: .now, by: 0.5)) { tl in
                            Text(mmss(engine.chrono(tl.date))).font(.title3.weight(.bold).monospacedDigit()).foregroundStyle(T.ink)
                        }
                        Button { engine.togglePause() } label: {
                            Image(systemName: engine.isPaused ? "play.fill" : "pause.fill").font(.headline)
                                .frame(width: 40, height: 40).background(Circle().fill(T.line))
                        }
                        .foregroundStyle(T.ink)
                        .accessibilityLabel(engine.isPaused ? Text("Reprendre") : Text("Pause"))
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
                // Toute la barre réagit au toucher, pas seulement l'icône (les espaces vides comptent aussi)
                .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(alignment: .bottom) {
                    // Fine ligne rouge : où j'en suis dans l'étape
                    if !engine.free { StepProgressBar(compact: true).allowsHitTesting(false).padding(.horizontal, 16).padding(.bottom, 3) }
                }
                .liquidGlass(22)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Rouvrir le coach")
            .accessibilityIdentifier("mini-coach")
            .offset(x: offset)
            // Prioritaire sur le bouton : dès 14 pt, c'est un glissement ; en dessous, le toucher rouvre le coach
            .highPriorityGesture(
                DragGesture(minimumDistance: 14, coordinateSpace: .global)   // la barre suit le doigt : mesurer dans son repère la faisait revenir
                    .onChanged { v in
                        guard abs(v.translation.width) > abs(v.translation.height) else { return }
                        let d = depart ?? (offset, v.translation.width)
                        depart = d
                        let voulu = d.x + v.translation.width - d.doigt
                        offset = voulu > 0 ? Ressort.elastique(voulu) : max(voulu, -large)
                        // À fond : relâcher équivaut à toucher « Arrêter »
                        if (-offset > large * Ressort.seuil) != plein { plein.toggle(); Haptics.tap() }
                    }
                    .onEnded { v in
                        depart = nil
                        if plein { plein = false; stop(); return }
                        let ouvrir = offset + v.predictedEndTranslation.width - v.translation.width < -reveal / 2
                        withAnimation(ouvrir ? Ressort.ouvrir : Ressort.fermer) { offset = ouvrir ? -reveal : 0 }
                    }
            )
        }
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { large = $0 }
        .accessibilityAction(named: Text("Arrêter la séance")) { stop() }
        .modifier(FinDuCoach(ouvert: $fin))
    }

    private func stop() {
        Haptics.tap()
        withAnimation(Ressort.fermer) { offset = 0 }
        if engine.free { engine.quit() } else { fin = true }
    }
}
