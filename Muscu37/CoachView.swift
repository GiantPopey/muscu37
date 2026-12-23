import SwiftUI
import UIKit

/// Coach plein écran, façon app Horloge : anneau fluide, Pause, +15 s, décompte des 5 dernières secondes.
struct CoachView: View {
    @Environment(Store.self) var store
    @State var engine = CoachEngine.shared
    @State var showMemo = false
    @State var showEnd = false
    @State var muscles: String?
    /// Série touchée dans la barre en segments
    @State var picked: Int?
    /// Glisser vers le bas réduit le coach (comme la flèche en haut à gauche)
    @State var drag: CGFloat = 0
    /// Glisser horizontal en cours (façon carte qu'on écarte) et entrée de la page suivante (depuis la profondeur)
    @State var dx: CGFloat = 0
    @State var turning = false
    /// Début de la page qui tourne : si l'animation ne s'est jamais terminée, on débloque au lieu de mettre les touchers en attente pour toujours
    @State var turnStart = Date.distantPast
    /// Touchers faits pendant qu'une page tourne, dans l'ordre (true = vers l'avant)
    @State var queued: [Bool] = []
    @State var horizontal: Bool?
    @State var enter: CGFloat = 1
    /// Séries automatiques : même option que Réglages › Échauffement et séance
    @AppStorage("auto37") var auto37 = false
    @State var confirmStop = false
    /// Étape 3/7 : l'interrupteur « Auto » s'affiche
    var has37: Bool { !engine.free && engine.steps.contains { $0.reps != nil } }

    var body: some View {
        let s = engine.step
        ZStack {
            // Fractionné : tout l'écran en framboise pendant les minutes fortes
            (engine.hot ? T.accent : T.bg).ignoresSafeArea().animation(.easeInOut(duration: 0.4), value: engine.hot)
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Button { engine.minimized = true } label: {
                        Image(systemName: "chevron.down").font(.headline.bold())
                            .frame(width: 44, height: 44).background(Circle().fill(T.card))
                    }
                    .foregroundStyle(T.ink)
                    .accessibilityLabel("Réduire le coach")
                    .accessibilityIdentifier("fermer-coach")
                    Spacer(minLength: 2)
                    // Navigation entre les séries : barre en segments juste en dessous et glisser à gauche ou à droite
                    let teinte = engine.hot ? Color.white : T.sub, compte = engine.compte
                    VStack(spacing: 2) {
                        HStack(spacing: has37 ? 5 : 6) {
                            Text(engine.free ? String(localized: "Minuteur") : (engine.inWarmup ? String(localized: "Échauffement") : String(localized: "Étape \(engine.blockIndex + 1)")))
                                .sectionLabel(teinte)
                                .lineLimit(1).minimumScaleFactor(0.5).allowsTightening(true)
                            if compte != nil { chrono(teinte, icone: !has37) }
                        }
                        // Séries finies de l'étape, sans les repos
                        if let compte {
                            Text(compte).font(.footnote.weight(.semibold).monospacedDigit()).foregroundStyle(engine.hot ? .white : T.ink)
                                .lineLimit(1).minimumScaleFactor(0.7).accessibilityIdentifier("compte-series")
                        } else if !engine.free { chrono(teinte) }
                    }
                    .layoutPriority(1)
                    Spacer(minLength: 2)
                    if has37 {
                        // Interrupteur compact : l'en-tête garde la place pour l'étape et le chrono
                        HStack(spacing: 4) {
                            Text("Auto").font(.caption.weight(.heavy)).foregroundStyle(T.ink)
                            Toggle("Auto", isOn: $auto37).labelsHidden().tint(T.accent)
                                .scaleEffect(0.72).frame(width: 38, height: 26)
                                .accessibilityIdentifier("auto-coach")
                        }
                        .padding(.leading, 10).padding(.trailing, 8).frame(height: 44)
                        .background(Capsule().fill(T.card))
                        .fixedSize()
                        .onChange(of: auto37) { engine.autoChanged() }
                    }
                    Button { showMemo = true } label: {
                        Text("?").font(.title3.weight(.heavy)).frame(width: 44, height: 44).background(Circle().fill(T.card))
                    }
                    .foregroundStyle(T.ink)
                    .accessibilityLabel("Mémo de la méthode")
                    if !engine.free {
                        Button("Fin") { showEnd = true }
                            .font(.subheadline.weight(.heavy)).lineLimit(1).fixedSize()
                            .padding(.horizontal, 12).frame(height: 44)
                            .background(Capsule().fill(T.card))
                            .foregroundStyle(T.accent)
                            .accessibilityIdentifier("terminer-coach")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                // Une case par série : faites, en cours, à faire ; toucher une case pour la consulter
                StepProgressBar { if !engine.free { picked = $0 } }
                    .padding(.horizontal, 16).padding(.top, 10)

                ZStack {
                    // Page de destination, qui remonte de la profondeur pendant qu'on écarte la page actuelle
                    if dx != 0, let t = target(forward: dx < 0), engine.steps.indices.contains(t) {
                        preview(engine.steps[t])
                            .scaleEffect(0.9 + 0.1 * progress)
                            .opacity(Double(progress))
                    }
                    VStack(spacing: 0) {
                        Spacer(minLength: 10)
                        if let s {
                            if s.work { workView(s) } else { restView(s) }
                        }
                        Spacer(minLength: 10)
                    }
                    .offset(x: dx)
                    .rotationEffect(.degrees(Double(dx) / 22), anchor: .bottom)
                    .opacity(1 - Double(progress) * 0.85)
                    .scaleEffect(enter)
                    .opacity(Double(enter == 1 ? 1 : (enter - 0.9) * 10))
                }
                // Décompte de 3 s : le temps de poser le téléphone ; toucher l'écran part tout de suite
                .overlay {
                    if let l = engine.leadIn { leadInView(l) }
                }
                // Toucher le long du bord droit : avancer ; le long du bord gauche : reculer
                .overlay {
                    if !engine.free && engine.leadIn == nil {
                        HStack {
                            edge(forward: false)
                            Spacer()
                            edge(forward: true)
                        }
                    }
                }

                if engine.isRest {
                    HStack {
                        circleButton(engine.free ? String(localized: "Annuler") : String(localized: "Réduire"), fg: T.ink, bg: Color(hex: 0xE4E4E0)) {
                            if engine.free { engine.quit() } else { engine.minimized = true }
                        }
                        .accessibilityIdentifier("annuler")
                        Spacer()
                        if !engine.inWarmup {
                            Button("+15 s") { engine.addTime(15) }
                                .font(.headline.bold())
                                .padding(.horizontal, 18).frame(height: 44)
                                .background(Capsule().fill(T.card))
                                .foregroundStyle(T.ink)
                            Spacer()
                        }
                        circleButton(engine.isPaused ? String(localized: "Reprendre") : String(localized: "Pause"), fg: T.accent, bg: T.accentSoft) { engine.togglePause() }
                            .accessibilityIdentifier("pause")
                    }
                    .padding(.horizontal, 26)
                    .padding(.bottom, 16)
                }

                // Série automatique : « Je n'y arrive plus » et « +5 s » au-dessus de « Série finie »
                if s?.work == true && (engine.autoWork || (engine.leadIn != nil && !engine.calibWait && s?.reps != nil && auto37)) {
                    HStack(spacing: 10) {
                        // La série s'arrête le temps de répondre (sinon elle continue et passe au repos derrière l'alerte)
                        Button("Je n'y arrive plus") {
                            if engine.autoWork && engine.paused == nil { engine.togglePause() }
                            confirmStop = true
                        }
                            .accessibilityIdentifier("je-n-y-arrive-plus")
                        Button("+5 s") { engine.addTime(5) }
                            .accessibilityIdentifier("plus-5")
                    }
                    .buttonStyle(PillButton())
                    .padding(.bottom, 14)
                }
                // Pendant l'échauffement, « Fait » arrête le chrono et mène à la première vraie série
                if engine.autoWork {
                    Button { Haptics.tap(); engine.advance() } label: { Text("Série finie") }
                        .buttonStyle(OutlineButton())
                        .padding(.horizontal, 20).padding(.bottom, 12)
                        .accessibilityIdentifier("serie-finie")
                } else {
                Button {
                    Haptics.tap()
                    engine.advance()
                } label: {
                    Text(engine.inWarmup ? String(localized: "Fait")
                         : engine.step?.isSegment == true ? (engine.nextWork == nil ? String(localized: "Terminer le vélo") : String(localized: "Passer"))
                         : (engine.isRest ? String(localized: "Passer le repos") : String(localized: "Fait")))
                }
                .buttonStyle(PrimaryButton(color: engine.calibWait || engine.leadIn != nil ? Color(hex: 0xC9C9C5) : (engine.isRest ? T.ink : T.accent)))
                .disabled(engine.calibWait || engine.leadIn != nil)
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
                .accessibilityIdentifier(engine.inWarmup ? "echauffement-fait" : (engine.isRest ? "passer" : "fait"))
                }
            }
        }
        .offset(y: drag)
        // Repère de l'écran : la page suit le doigt vers le bas (offset), mesurer dans son propre repère divisait le glissement par deux
        .gesture(DragGesture(minimumDistance: 16, coordinateSpace: .global).onChanged(dragChanged).onEnded(dragEnded))
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .sheet(isPresented: $showMemo) { MemoView() }
        .sheet(item: Binding(get: { picked.map { SkinID(id: String($0)) } }, set: { picked = $0.flatMap { Int($0.id) } })) { p in
            SeriesSheet(index: Int(p.id) ?? 0).presentationDetents([.height(260)])
        }
        .sheet(item: Binding(get: { muscles.map { SkinID(id: $0) } }, set: { muscles = $0?.id })) { m in
            MuscleSheet(ex: m.id).environment(store)
        }
        .alert("Arrêter l'étape ici ?", isPresented: $confirmStop) {
            Button("Arrêter l'étape", role: .destructive) { engine.stopStep() }
            Button("Reprendre la série", role: .cancel) { if engine.autoWork && engine.paused != nil { engine.togglePause() } }
        } message: {
            Text("Un exercice commencé sera noté « En partie ». Un exercice sans série finie sera noté « Non fait ».")
        }
        .modifier(FinDuCoach(ouvert: $showEnd))
    }

    /// Avec « Auto », la place manque : le temps sans son icône, pour garder « Étape 3 » en entier
    func chrono(_ teinte: Color, icone: Bool = true) -> some View {
        SessionClock(dayId: engine.dayId, week: engine.week, tint: teinte, icone: icone).lineLimit(1).fixedSize()
    }
}
