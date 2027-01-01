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
    @GestureState var tenu = false
    /// Écran agrandi (320 pt) : l'interrupteur perd son mot, pour garder l'étape en entier
    var etroit = UIScreen.main.bounds.width < 360
    /// Séries automatiques : même option que Réglages › Échauffement et séance
    @AppStorage("auto37") var auto37 = false
    @State var confirmStop = false
    /// Étape 3/7 : l'interrupteur « Auto » s'affiche
    var has37: Bool { !engine.free && engine.steps.contains { $0.reps != nil } }

    /// Repos entre deux séries : toucher le chrono met en pause. L'échauffement, le vélo et le minuteur libre gardent leurs boutons.
    var reposSimple: Bool { engine.isRest && !engine.free && !engine.inWarmup && engine.step?.isSegment != true }

    var body: some View {
        let s = engine.step
        ZStack {
            // Fractionné : tout l'écran en framboise pendant les minutes fortes
            (engine.hot ? T.accent : T.bg).ignoresSafeArea().animation(.easeInOut(duration: 0.4), value: engine.hot)
            VStack(spacing: 0) {
                enTete
                // Une case par série : faites, en cours, à faire ; toucher une case pour la consulter
                StepProgressBar { if !engine.free { picked = $0 } }
                    .padding(.horizontal, 16).padding(.top, 4)

                pages(s)

                // Décompte de départ : l'écran entier se touche pour partir
                if engine.leadIn == nil, let s { boutons(s) }
            }
        }
        // Saisie d'une charge : le clavier passe devant, la page ne se réduit pas (sinon elle se redessinait et perdait la saisie)
        .ignoresSafeArea(.keyboard)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .offset(y: drag)
        // Prioritaire sur les boutons : sinon celui qui est sous le doigt avale le glissement. Un simple toucher leur reste.
        // Repère de l'écran : la page suit le doigt vers le bas (offset), mesurer dans son propre repère divisait le glissement par deux
        .highPriorityGesture(DragGesture(minimumDistance: 16, coordinateSpace: .global)
            .updating($tenu) { _, t, _ in t = true }
            .onChanged(dragChanged).onEnded(dragEnded))
        // Geste interrompu par le système : la page revient, le suivant repart de zéro
        .onChange(of: tenu) { _, t in if !t { DispatchQueue.main.async { oublierGeste() } } }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .sheet(isPresented: $showMemo) { MemoView() }
        .sheet(item: Binding(get: { picked.map { SkinID(id: String($0)) } }, set: { picked = $0.flatMap { Int($0.id) } })) { p in
            SeriesSheet(index: Int(p.id) ?? 0).presentationDetents([.height(300)])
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

    /// Réduire, étape et chrono, « Auto », mémo et « Fin »
    private var enTete: some View {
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
            let teinte = engine.hot ? Color.white : T.sub, encre = engine.hot ? Color.white : T.ink, compte = engine.compte
            VStack(spacing: 1) {
                HStack(spacing: 3) {
                    Text(engine.free ? String(localized: "Minuteur") : (engine.inWarmup ? String(localized: "Échauffement") : String(localized: "Étape \(engine.blockIndex + 1)")))
                        .font(.footnote).foregroundStyle(teinte)
                        .lineLimit(1).minimumScaleFactor(0.5).allowsTightening(true)
                    if compte != nil {
                        Text(verbatim: "·").font(.footnote).foregroundStyle(teinte).accessibilityHidden(true)
                        SessionClock(dayId: engine.dayId, week: engine.week, tint: teinte)
                    }
                }
                // Séries finies de l'étape, sans les repos ; sinon le temps de la séance
                if let compte {
                    Text(compte).font(.subheadline.weight(.bold).monospacedDigit()).foregroundStyle(encre)
                        .lineLimit(1).minimumScaleFactor(0.6).accessibilityIdentifier("compte-series")
                } else if !engine.free { SessionClock(dayId: engine.dayId, week: engine.week, tint: encre, gras: true) }
            }
            .layoutPriority(1)
            Spacer(minLength: 2)
            if has37 {
                // Interrupteur compact : l'en-tête garde la place pour l'étape et le chrono
                HStack(spacing: 4) {
                    if !etroit { Text("Auto").font(.caption.weight(.heavy)).foregroundStyle(T.ink) }
                    Toggle("Auto", isOn: $auto37).labelsHidden().tint(T.accent)
                        .scaleEffect(0.72).frame(width: 38, height: 26)
                        .accessibilityIdentifier("auto-coach")
                }
                .padding(.leading, etroit ? 5 : 10).padding(.trailing, etroit ? 5 : 8).frame(height: 44)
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
                    .foregroundStyle(T.ink)
                    .accessibilityIdentifier("terminer-coach")
            }
        }
        // Entre des boutons de taille fixe
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .padding(.horizontal, etroit ? 10 : 16)
        .padding(.top, 8)
    }

    /// La page en cours, celle qui arrive derrière, le décompte et les bords à toucher
    private func pages(_ s: Step?) -> some View {
        GeometryReader { g in
            ZStack {
                // Page de destination, qui remonte de la profondeur pendant qu'on écarte la page actuelle
                if dx != 0, let t = target(forward: dx < 0), engine.steps.indices.contains(t) {
                    preview(engine.steps[t])
                        .scaleEffect(0.9 + 0.1 * progress)
                        .opacity(Double(progress))
                }
                Group {
                    if let s {
                        if s.work { workView(s, g.size.height) } else if s.warm { echauffement(s) } else { restView(s, g.size.height) }
                    }
                }
                .frame(width: g.size.width, height: g.size.height, alignment: .top)
                .offset(x: dx)
                .rotationEffect(.degrees(Double(dx) / 22), anchor: .bottom)
                .opacity(1 - Double(progress) * 0.85)
                .scaleEffect(enter)
                .opacity(Double(enter == 1 ? 1 : (enter - 0.9) * 10))
            }
        }
        // Décompte de 3 s : le temps de poser le téléphone ; toucher l'écran part tout de suite
        .overlay {
            if let l = engine.leadIn { leadInView(l) }
        }
        // Toucher le long du bord droit : avancer ; le long du bord gauche : reculer (aussi pendant le décompte de départ)
        .overlay {
            if !engine.free { bords }
        }
    }

    private var bords: some View {
        HStack {
            edge(forward: false)
            Spacer()
            edge(forward: true)
        }
    }

    // MARK: Boutons du bas

    /// Une rangée blanche selon la page, puis le bouton principal : noir, rouge seulement pour démarrer ou reprendre
    @ViewBuilder private func boutons(_ s: Step) -> some View {
        // Repos : la rangée monte vers l'anneau, sauf sur un petit iPhone
        let sous: CGFloat = s.work || UIScreen.main.bounds.height < 800 ? 14 : 60
        Group {
            if engine.free { boutonsDuMinuteur }
            else if reposSimple { BoutonsRepos(ex: engine.tempoAuRepos).id(engine.tempoAuRepos) }
            else if s.isSegment { boutonsVelo(s) }
            else if engine.calibWait {
                Button("Passer, garder \(nf(Tempo.secondes(s.ex))) s par répétition") { engine.calibSkip() }
                    .buttonStyle(BoutonBlanc(hauteur: 46)).accessibilityIdentifier("etalonnage-passer")
            }
            else if engine.autoWork { boutonsAuto }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, sous)
        boutonPrincipal.padding(.horizontal, 20).padding(.bottom, 14)
    }

    private var boutonsDuMinuteur: some View {
        HStack {
            circleButton(String(localized: "Annuler"), fg: T.ink, bg: Color(hex: 0xE4E4E0)) { engine.quit() }
                .accessibilityIdentifier("annuler")
            Spacer()
            Button("+15 s") { engine.addTime(15) }.buttonStyle(BoutonBlanc(hauteur: 44)).fixedSize()
            Spacer()
            circleButton(engine.isPaused ? String(localized: "Reprendre") : String(localized: "Pause"), fg: T.accent, bg: T.accentSoft) { engine.togglePause() }
                .accessibilityIdentifier("pause")
        }
    }

    private func boutonsVelo(_ s: Step) -> some View {
        HStack(spacing: 8) {
            // Fiche cœur et poumons
            if Anatomy.known(s.ex) { Button("Muscles travaillés") { muscles = s.ex }.accessibilityIdentifier("muscles-velo") }
            Button("+15 s") { Haptics.tap(); engine.addTime(15) }.frame(maxWidth: 110)
        }
        .buttonStyle(BoutonBlanc(hauteur: 46))
    }

    private var boutonsAuto: some View {
        HStack(spacing: engine.isPaused ? 6 : 8) {
            // En pause, le bouton principal reprend la série : la finir reste possible ici
            if engine.isPaused { Button("Série finie") { Haptics.tap(); engine.advance() }.frame(maxWidth: 112).accessibilityIdentifier("serie-finie") }
            // La série s'arrête le temps de répondre (sinon elle continue et passe au repos derrière l'alerte)
            Button("Je n'y arrive plus") {
                if engine.paused == nil { engine.togglePause() }
                confirmStop = true
            }
            .accessibilityIdentifier("je-n-y-arrive-plus")
            Button("+5 s") { Haptics.tap(); engine.addTime(5) }.frame(maxWidth: engine.isPaused ? 66 : 92)
                .accessibilityIdentifier("plus-5")
        }
        .buttonStyle(BoutonBlanc(hauteur: 46))
    }

    @ViewBuilder private var boutonPrincipal: some View {
        if engine.calibWait {
            Button("Démarrer") { engine.calibStart() }.buttonStyle(PrimaryButton()).accessibilityIdentifier("etalonnage-demarrer")
        } else if engine.autoWork && engine.isPaused {
            Button("Reprendre la série") { engine.togglePause() }.buttonStyle(PrimaryButton()).accessibilityIdentifier("reprendre-serie")
        } else {
            Button { Haptics.tap(); engine.advance() } label: { Text(titrePrincipal) }
                .buttonStyle(PrimaryButton(color: T.ink))
                .accessibilityIdentifier(engine.autoWork ? "serie-finie" : engine.inWarmup ? "echauffement-fait" : engine.isRest ? "passer" : "fait")
        }
    }
    private var titrePrincipal: String {
        if engine.autoWork { return L("Série finie") }
        if engine.inWarmup || !engine.isRest { return L("Fait") }
        guard engine.step?.isSegment == true else { return L("Passer le repos") }
        return engine.nextWork == nil ? L("Terminer le vélo") : L("Passer")
    }

    func circleButton(_ t: String, fg: Color, bg: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(fg)
                .frame(width: 84, height: 84)
                .background(Circle().fill(bg))
                .overlay(Circle().strokeBorder(bg, lineWidth: 2).padding(-5))
        }
        .buttonStyle(.plain)
    }
}
