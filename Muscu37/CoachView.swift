import SwiftUI
import UIKit

/// Coach plein écran, façon app Horloge : anneau fluide, Pause, +15 s, décompte des 5 dernières secondes.
struct CoachView: View {
    @Environment(Store.self) private var store
    @State private var engine = CoachEngine.shared
    @State private var showMemo = false
    @State private var showEnd = false
    @State private var muscles: String?
    /// Série touchée dans la barre en segments
    @State private var picked: Int?
    /// Glisser vers le bas réduit le coach (comme la flèche en haut à gauche)
    @State private var drag: CGFloat = 0
    /// Glisser horizontal en cours (façon carte qu'on écarte) et entrée de la page suivante (depuis la profondeur)
    @State private var dx: CGFloat = 0
    @State private var turning = false
    /// Début de la page qui tourne : si l'animation ne s'est jamais terminée, on débloque au lieu de mettre les touchers en attente pour toujours
    @State private var turnStart = Date.distantPast
    /// Touchers faits pendant qu'une page tourne, dans l'ordre (true = vers l'avant)
    @State private var queued: [Bool] = []
    @State private var horizontal: Bool?
    @State private var enter: CGFloat = 1
    /// Séries automatiques : même option que Réglages › Échauffement et séance
    @AppStorage("auto37") private var auto37 = false
    @State private var confirmStop = false
    /// Étape 3/7 : l'interrupteur « Auto » s'affiche
    private var has37: Bool { !engine.free && engine.steps.contains { $0.reps != nil } }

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
    private func chrono(_ teinte: Color, icone: Bool = true) -> some View {
        SessionClock(dayId: engine.dayId, week: engine.week, tint: teinte, icone: icone).lineLimit(1).fixedSize()
    }

    /// « Ensuite : Tirage horizontal », puis la charge à préparer pendant le repos, la série et le côté
    private func ensuite(_ n: Step) -> Text {
        let debut = String(localized: "Ensuite : ")
        if n.isSegment { return Text(debut + n.label + " · " + mmss(Double(n.secs))) }
        var t = Text(debut + P.name(n.ex) + "\n")
        if let kg = charge(n), kg > 0 { t = t + Text(nf(kg) + " kg").foregroundColor(T.accent) + Text(" · ") }
        t = t + Text(n.court ?? n.label)
        if let c = n.cote { t = t + Text(" · " + c.nom.lowercased()).foregroundColor(c.couleur) }
        return t
    }

    /// Charge de la série : notée pour cette séance, sinon la dernière
    private func charge(_ s: Step) -> Double? {
        let d = store.draft(engine.dayId, engine.week), blocks = P.day(engine.dayId).blocks(engine.week)
        // Exercice remplacé : la charge est rangée sous le nom de l'exercice prévu
        let prevu = engine.blockIndex < blocks.count ? blocks[engine.blockIndex].ex.first { store.actual($0, d) == s.ex } : nil
        return s.kg ?? d.kg[(prevu ?? s.ex) + "|" + currentFmt()] ?? store.startKg(s.ex, currentFmt())
    }

    /// 0 → 1 à mesure qu'on écarte la page
    private var progress: CGFloat { min(abs(dx) / 260, 1) }

    /// Page d'arrivée : en avant, comme « Fait » / « Passer » (les repos ne sont jamais sautés en silence) ; en arrière, la page précédente
    private func target(forward: Bool) -> Int? {
        if forward {
            return engine.at + 1 < engine.steps.count ? engine.at + 1 : nil
        }
        return engine.at > 0 ? engine.at - 1 : nil
    }

    /// Change de page : la page actuelle part en s'inclinant, la suivante arrive depuis la profondeur
    private func turn(forward: Bool) {
        turning = true
        turnStart = Date()
        Haptics.tap()
        withAnimation(.easeIn(duration: 0.16)) { dx = forward ? -520 : 520 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            var t = Transaction(); t.disablesAnimations = true
            withTransaction(t) {
                if forward { engine.advance(timed: false) }
                else if let i = target(forward: false) { engine.jump(to: i) }
                dx = 0
                enter = 0.92
            }
            withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) { enter = 1 }
            turning = false
            // Touchers faits pendant l'animation : on les rejoue un par un
            // Une file et non un compteur : droite puis gauche ne s'annulent plus ; un toucher sans page possible est sauté, pas toute la file
            while let f = queued.first {
                queued.removeFirst()
                if target(forward: f) != nil { turn(forward: f); break }
            }
        }
    }

    /// Glisser la page : à gauche ou à droite pour changer de page, vers le bas pour réduire le coach
    private func dragChanged(_ v: DragGesture.Value) {
        guard !engine.free else { return }
        // Le sens est fixé au début du geste : horizontal (changer de page) ou vers le bas (réduire)
        if horizontal == nil { horizontal = abs(v.translation.width) > abs(v.translation.height) }
        if horizontal == true {
            // Pas de page avant la première / après la dernière : résistance
            let can = target(forward: v.translation.width < 0) != nil
            dx = can ? v.translation.width : v.translation.width / 4
        } else if v.translation.height > 0 {
            drag = v.translation.height
        }
    }

    private func dragEnded(_ v: DragGesture.Value) {
        defer { horizontal = nil }
        guard !engine.free else { return }
        if horizontal == true {
            let w = v.translation.width, pw = v.predictedEndTranslation.width
            // On peut rebrousser chemin : en dessous du seuil, la page revient en place
            if (abs(w) > 110 || abs(pw) > 260) && target(forward: w < 0) != nil {
                turn(forward: w < 0)
            } else {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { dx = 0 }
            }
        } else if horizontal == false {
            if drag > 140 || v.predictedEndTranslation.height > 400 { engine.minimized = true }
            withAnimation(.snappy) { drag = 0 }
        }
    }

    /// Toucher un bord : tourne la page. Pendant qu'une page tourne, le toucher suivant attend son tour au lieu d'être perdu.
    private func edgeTap(forward: Bool) {
        // Une page tourne en 0,16 s : au-delà d'une demi-seconde, l'état est considéré comme bloqué et remis à zéro
        if turning && Date().timeIntervalSince(turnStart) > 0.5 { turning = false; queued = [] }
        if turning { queued.append(forward); return }
        guard target(forward: forward) != nil else { return }
        turn(forward: forward)
    }

    /// Bande invisible le long d'un bord : un toucher tourne la page, un glissement qui y commence déplace la page
    private func edge(forward: Bool) -> some View {
        // Bande de 56 pt le long du bord. Le geste part dès que le doigt se pose :
        // un toucher qui bouge un peu (moins de 16 pt) reste un toucher, au-delà c'est un glissement de page.
        Color.clear
            .frame(width: 56)
            .contentShape(Rectangle())
            .highPriorityGesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .global)
                    .onChanged { v in
                        // Nouveau geste : on oublie le sens d'un geste précédent interrompu (sinon les touchers suivants passaient pour des glissements)
                        if v.translation == .zero { horizontal = nil }
                        if abs(v.translation.width) > 16 || abs(v.translation.height) > 16 || horizontal != nil { dragChanged(v) }
                    }
                    .onEnded { v in
                        // Toucher ou glissement : décidé par ce geste-ci seulement
                        if hypot(v.translation.width, v.translation.height) <= 16 {
                            horizontal = nil
                            if dx != 0 { withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { dx = 0 } }
                            edgeTap(forward: forward)
                        } else {
                            dragEnded(v)
                        }
                    }
            )
            .accessibilityElement()
            .accessibilityLabel(forward ? Text("Page suivante") : Text("Page précédente"))
            .accessibilityValue(Text(verbatim: "\(engine.at)"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { edgeTap(forward: forward) }
            .accessibilityIdentifier(forward ? "bord-suivant" : "bord-precedent")
    }

    /// Aperçu simplifié de la page d'arrivée pendant le glissement
    private func preview(_ s: Step) -> some View {
        VStack(spacing: 10) {
            Text(s.work ? P.name(s.ex) : s.label).font(T.display(s.work ? 40 : 44)).textCase(.uppercase)
                .foregroundStyle(s.work ? T.ink : T.accent)
                .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.6).padding(.horizontal, 20)
            if s.work { Text(s.label).font(.system(size: 26, weight: .bold)).foregroundStyle(T.ink) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }

    private func workView(_ s: Step) -> some View {
        VStack(spacing: 12) {
            if ExerciseAnimation.available(s.ex) {
                ExerciseAnimation(ex: s.ex, paused: engine.autoWork && engine.isPaused, period: engine.animPeriod, origin: engine.animOrigin)
                    .frame(height: engine.calibWait ? 110 : 170)
                    .opacity(engine.autoWork && engine.isPaused ? 0.35 : 1)
                    // Série automatique : toucher l'animation met en pause ; sinon, les muscles travaillés
                    .onTapGesture { if engine.autoWork && !engine.isPaused { engine.togglePause() } else if !engine.autoWork { muscles = s.ex } }
                    .overlay {
                        if engine.autoWork && engine.isPaused && engine.leadIn == nil {
                            Button { engine.togglePause() } label: {
                                Image(systemName: "pause.fill").font(.system(size: 38, weight: .bold)).foregroundStyle(.white)
                                    .frame(width: 96, height: 96).background(Circle().fill(T.accent))
                                    .shadow(color: T.accent.opacity(0.35), radius: 12, y: 8)
                            }
                            .accessibilityLabel("Reprendre la série")
                            .accessibilityIdentifier("reprendre-serie")
                        }
                    }
                    .accessibilityElement()
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("animation-serie")
            } else {
                Image(systemName: P.icon(s.ex)).font(.system(size: 40)).foregroundStyle(T.accent)
            }
            Text(P.name(s.ex)).font(T.display(40)).textCase(.uppercase).multilineTextAlignment(.center)
                .lineLimit(2).minimumScaleFactor(0.6).padding(.horizontal, 20)
            HStack(spacing: 10) {
                Text(s.court ?? s.label).font(.system(size: 30, weight: .bold)).foregroundStyle(T.ink).multilineTextAlignment(.center)
                if let c = s.cote { CotePastille(cote: c, taille: 22) }
            }
            .padding(.horizontal, 16)
            if let kg = charge(s) { Text("\(nf(kg)) kg").font(.title2.weight(.semibold).monospacedDigit()).foregroundStyle(T.sub) }
            if Anatomy.known(s.ex) {
                Button { muscles = s.ex } label: {
                    Label("Muscles travaillés", systemImage: "figure.arms.open").font(.subheadline.weight(.bold))
                }
                .foregroundStyle(T.accent)
            }
            if !s.warm { repsDots(s) }
            if engine.autoWork, let n = s.reps { repsProgress(n) }
            if engine.calibWait { calibCard(s) }
            // Prévenir de l'exercice qui suit, sans le confondre avec celui-ci : discret, et seulement s'il change
            if let n = nextExercise(after: s) {
                Label {
                    Text("Puis : ") + Text(P.name(n.ex)).bold()
                } icon: { Image(systemName: "arrow.turn.down.right") }
                .font(.footnote).foregroundStyle(T.sub)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(Capsule().strokeBorder(Color(hex: 0xD6D6D1), lineWidth: 1))
                .padding(.top, 6)
                .accessibilityIdentifier("puis")
            }
        }
    }

    /// Avancement des répétitions d'une série automatique
    private func repsProgress(_ n: Int) -> some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { tl in
            let k = engine.repsDone(tl.date)
            let teinte = engine.step?.cote?.couleur ?? T.accent
            VStack(spacing: 6) {
                ProgressView(value: Double(k), total: Double(n)).tint(teinte).frame(width: 240)
                // Même compte que la voix : ce qu'il reste, répétition en cours comprise
                Text(engine.isPaused ? L("En pause · touche l'icône") : n - k <= 1 ? L("Dernière !") : String(localized: "Encore \(n - k)"))
                    .font(.subheadline.weight(.bold)).foregroundStyle(engine.isPaused ? T.accent : teinte)
                    .accessibilityIdentifier("repetitions")
            }
        }
    }

    /// Exercice jamais chronométré : série d'étalonnage facultative
    private func calibCard(_ s: Step) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Série d'étalonnage · facultative").sectionLabel(T.accent)
            (Text("Exercice nouveau : touche ") + Text("Démarrer").bold() + Text(", fais tes répétitions à ton rythme, puis ") + Text("Fait").bold() + Text("."))
                .font(.subheadline).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button("Démarrer") { engine.calibStart() }
                    .buttonStyle(PillButton(fill: T.accent, ink: .white))
                    .accessibilityIdentifier("etalonnage-demarrer")
                Button(String(localized: "Passer (auto \(nf(Tempo.secondes(s.ex))) s)")) { engine.calibSkip() }
                    .buttonStyle(PillButton(fill: Color(hex: 0xF1F1EF)))
                    .accessibilityIdentifier("etalonnage-passer")
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(T.card))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(T.accent, lineWidth: 1.5))
        .padding(.horizontal, 22)
    }

    /// Grand décompte avant la série
    private func leadInView(_ l: Date) -> some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { tl in
            let left = max(1, Int(l.timeIntervalSince(tl.date).rounded(.up)))
            VStack(spacing: 6) {
                if engine.changement, let s = engine.step, let c = s.cote {
                    // Entre la gauche et la droite : juste le temps de changer de jambe ou de bras
                    Text("\(left)").font(T.display(170)).foregroundStyle(c.couleur).monospacedDigit()
                    CotePastille(cote: c, taille: 40).padding(.bottom, 8)
                    Text(P.changeDe(s.ex)).font(.title3.weight(.heavy))
                    Text("La série repart toute seule.").font(.subheadline).foregroundStyle(T.sub)
                } else {
                    Text("\(left)").font(T.display(170)).foregroundStyle(T.accent).monospacedDigit()
                    Text("Pose ton téléphone").font(.title3.weight(.heavy))
                    Text("Touche l'écran pour partir tout de suite.").font(.subheadline).foregroundStyle(T.sub)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(T.bg.opacity(0.88))
            .contentShape(Rectangle())
            .onTapGesture { engine.skipLead() }
            .accessibilityIdentifier(engine.changement ? "changement-cote" : "decompte-depart")
        }
    }

    /// Prochaine série d'un autre exercice que celui en cours (nil si on enchaîne le même)
    private func nextExercise(after s: Step) -> Step? {
        guard engine.at + 1 < engine.steps.count else { return nil }
        let n = engine.steps[(engine.at + 1)...].first { $0.work }
        return n?.ex != s.ex ? n : nil
    }

    private func restView(_ s: Step) -> some View {
        VStack(spacing: 8) {
            // Ce qui se passe maintenant en gros (repos, échauffement) ; la suite en petit, pour ne pas croire que l'exercice dure
            // Fractionné : minute forte en framboise, minute facile en encre, reconnaissables sans lire
            // Minute forte : fond framboise, donc titre et anneau en blanc
            let tint = engine.hot ? Color.white : (s.isSegment && !s.hard ? T.ink : T.accent)
            Text(engine.free ? String(localized: "Minuteur") : s.label).font(T.display(s.isSegment ? 64 : 44)).textCase(.uppercase)
                .foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, 20)
            if let n = engine.nextWork {
                ensuite(n)
                    .font(.subheadline.weight(.bold)).foregroundStyle(engine.hot ? .white : T.ink)
                    .multilineTextAlignment(.center).lineLimit(3).padding(.horizontal, 24)
            }
            TimelineView(.animation(paused: engine.isPaused)) { tl in
                let left = engine.remaining(tl.date)
                // Échauffement : un simple chrono qui monte, sans anneau ni objectif
                let up = engine.inWarmup, shown = engine.chrono(tl.date)
                let frac = left / max(engine.restTotal, 1)
                // Décompte des 5 dernières secondes : le chiffre bat à chaque seconde
                let last = !up && left > 0 && left <= 5
                let beat = last ? 1 + 0.12 * max(0, (left - left.rounded(.down)) * 2 - 1) : 1
                let ring: CGFloat = engine.inWarmup ? 150 : (s.isSegment ? 270 : 290)
                ZStack {
                    // Disque blanc en minute forte : le chrono et la cuisse rouge du vélo restent lisibles
                    if engine.hot { Circle().fill(.white).padding(12) }
                    if !up {
                        Circle().stroke(engine.hot ? Color.white.opacity(0.35) : Color(hex: 0xE4E4E0), lineWidth: 9)
                        Circle().trim(from: 0, to: CGFloat(min(max(frac, 0), 1)))
                            .stroke(tint, style: StrokeStyle(lineWidth: last ? 12 : 9, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                    VStack(spacing: 6) {
                        // Cardio : l'animation reste visible au centre de l'anneau (une seule page pour tout le vélo)
                        if s.isSegment && ExerciseAnimation.available(s.ex) {
                            ExerciseAnimation(ex: s.ex).frame(height: 118).onTapGesture { muscles = s.ex }
                        }
                        Text(mmss(shown)).font(.system(size: s.isSegment ? 56 : 80, weight: last ? .semibold : .thin).monospacedDigit())
                            .foregroundStyle(last ? T.accent : T.ink)
                            .accessibilityIdentifier("chrono")
                            // Toujours tous les chiffres : jamais « 0:1… », quelle que soit la place proposée
                            .lineLimit(1).fixedSize()
                            .scaleEffect(beat)
                        if up && !engine.isPaused {
                            Text("conseillé : 5 à 10 min").font(.subheadline).foregroundStyle(T.sub)
                        } else if let e = engine.end {
                            Label(e.formatted(date: .omitted, time: .shortened), systemImage: "bell.fill")
                                .font(.subheadline).foregroundStyle(T.sub)
                        } else if engine.isPaused {
                            Text("En pause").font(.subheadline.bold()).foregroundStyle(T.accent)
                        }
                    }
                }
                .frame(width: ring, height: ring)
            }
            .padding(.top, 10)
            // Vélo : « Muscles travaillés » comme pour les autres exercices (fiche cœur et poumons)
            if s.isSegment && Anatomy.known(s.ex) {
                Button { muscles = s.ex } label: {
                    Label("Muscles travaillés", systemImage: "heart.fill").font(.subheadline.weight(.bold))
                }
                .foregroundStyle(engine.hot ? .white : T.accent)
                .accessibilityIdentifier("muscles-velo")
            }
            // Échauffement libre : des idées, pas un programme imposé
            if engine.inWarmup && !engine.warmTips.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(engine.warmTips, id: \.self) { t in
                        Label(t, systemImage: "checkmark.circle").font(.subheadline).foregroundStyle(T.ink)
                            // Toujours en entier : les charges sont au bout de la ligne
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(14).frame(maxWidth: .infinity, alignment: .leading).card()
                .padding(.horizontal, 20).padding(.top, 6)
                .accessibilityIdentifier("conseils-echauffement")
            }
        }
    }

    /// Pastilles 3-4-5-6-7 du cycle en cours
    @ViewBuilder
    private func repsDots(_ s: Step) -> some View {
        if let n = Int(s.label.split(separator: " ").first ?? ""), [3, 4, 5, 6, 7].contains(n), !s.label.contains("/") {
            HStack(spacing: 8) {
                ForEach([3, 4, 5, 6, 7], id: \.self) { r in
                    // Toucher un chiffre : aller à cette série du cycle (refaire une série déjà faite, par exemple)
                    Button {
                        if let i = engine.cycleStep(reps: r) { Haptics.tap(); withAnimation(.snappy) { engine.jump(to: i) } }
                    } label: {
                        Text("\(r)").font(T.display(20))
                            .frame(width: 42, height: 42)
                            .background(Circle().fill(r < n ? Color(hex: 0xE4E4E0) : (r == n ? T.card : .clear)))
                            .overlay(Circle().strokeBorder(r == n ? T.accent : Color(hex: 0xD6D6D1), lineWidth: 2))
                            .foregroundStyle(r == n ? T.accent : T.sub)
                            .frame(width: 46, height: 46)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .disabled(r == n)
                    .accessibilityLabel(Text("\(r) répétitions"))
                    .accessibilityHint(r < n ? Text("Refaire cette série") : Text("Aller à cette série"))
                    .accessibilityIdentifier("reps-\(r)")
                }
            }
            .padding(.top, 8)
        }
    }

    private func circleButton(_ t: String, fg: Color, bg: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(fg)
                .frame(width: 84, height: 84)
                .background(Circle().fill(bg))
                .overlay(Circle().strokeBorder(bg, lineWidth: 2).padding(-5))
        }
        .buttonStyle(.plain)
    }

    private func currentFmt() -> String {
        let d = P.day(engine.dayId)
        let b = d.blocks(engine.week)
        guard engine.blockIndex < b.count else { return "37" }
        return P.fmt(b[engine.blockIndex], upper: d.upper, week: engine.week)
    }
}

extension Cote {
    var couleur: Color { self == .gauche ? T.accent : Color(hex: 0x2F6FDB) }
    var nom: String { self == .gauche ? L("Gauche") : L("Droite") }
}

/// « GAUCHE » en framboise, « DROITE » en bleu : le côté se voit sans lire
struct CotePastille: View {
    let cote: Cote
    let taille: CGFloat
    var body: some View {
        Text(cote.nom).font(.system(size: taille, weight: .heavy)).textCase(.uppercase).foregroundStyle(.white)
            .padding(.horizontal, taille * 0.6).padding(.vertical, taille * 0.18)
            .background(Capsule().fill(cote.couleur))
            .accessibilityIdentifier("cote")
    }
}

/// Mémo de la méthode, lisible en un coup d'œil
/// Durée de la séance depuis son début
struct SessionClock: View {
    @Environment(Store.self) private var store
    let dayId: String
    let week: String
    var tint = T.sub
    var icone = true
    var body: some View {
        if let start = store.draft(dayId, week).started {
            // Sans l'inactivité (séance restaurée plus tard)
            let coupe = store.draft(dayId, week).coupures.reduce(0) { $0 + $1.duree }
            TimelineView(.periodic(from: .now, by: 1)) { tl in
                HStack(spacing: 5) {
                    if icone { Image(systemName: "stopwatch") }
                    Text(hms(tl.date.timeIntervalSince(start) - coupe))
                }
                    .font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(tint)
            }
        }
    }
}

func hms(_ t: TimeInterval) -> String {
    let s = max(0, Int(t))
    let h = s / 3600, m = (s % 3600) / 60, r = s % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, r) : String(format: "%d:%02d", m, r)
}

struct MemoView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("La méthode 3/7").font(T.display(48)).textCase(.uppercase)
                    Text("Beaucoup de répétitions avec très peu de repos : plus de travail utile en moins de temps.")
                        .foregroundStyle(Color(hex: 0x3A3A3C))
                    card(L("1 · Un cycle 3/7")) {
                        HStack(alignment: .bottom, spacing: 10) {
                            ForEach([3, 4, 5, 6, 7], id: \.self) { n in
                                VStack(spacing: 4) {
                                    Text("\(n)").font(T.display(22))
                                    RoundedRectangle(cornerRadius: 8).fill(T.accent).frame(height: CGFloat(n * 12))
                                }
                            }
                        }
                        .frame(height: 120, alignment: .bottom)
                        Text("5 séries de **3, 4, 5, 6 puis 7** répétitions, **même charge**, **15 s** de repos (15 à 30 s aux fentes). Un côté à la fois : gauche, puis droite, puis repos.")
                    }
                    card(L("2 · Une étape superset")) {
                        ForEach(Array([(L("≈ 2 min"), L("Cycle 1 · exercice A"), 0), ("30 s", L("Change de poste"), 2), (L("≈ 2 min"), L("Cycle 1 · exercice B"), 1),
                                       ("30 s", L("Change de poste"), 2), (L("≈ 2 min"), L("Cycle 2 · exercice A"), 0), ("30 s", L("Change de poste"), 2),
                                       (L("≈ 2 min"), L("Cycle 2 · exercice B"), 1)].enumerated()), id: \.offset) { _, r in
                            HStack(spacing: 10) {
                                Text(r.0).font(.caption.bold()).foregroundStyle(T.sub).frame(width: 64, alignment: .trailing)
                                Text(r.1).font(.subheadline.bold())
                                    .padding(.horizontal, 12).padding(.vertical, 7)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(RoundedRectangle(cornerRadius: 10).fill(r.2 == 0 ? T.accentSoft : (r.2 == 1 ? T.ink : T.line)))
                                    .foregroundStyle(r.2 == 0 ? T.accentDark : (r.2 == 1 ? .white : Color(hex: 0x3A3A3C)))
                            }
                        }
                        Text("On alterne des **cycles complets**, jamais série par série. Le changement de poste sert de repos.")
                    }
                    card(L("3 · Quelle charge ?")) {
                        Text("≈ 70 % du max").font(T.display(36)).foregroundStyle(T.accent)
                        Text("Une charge que tu pourrais soulever **10 à 12 fois** d'affilée. La série de 7 doit être dure mais propre. Ton ressenti après chaque exercice aide l'app à ajuster.")
                    }
                    card(L("4 · L'étape Force")) {
                        Text("Un exercice lourd en début de séance. Le format alterne à chaque tour du programme (semaine A, puis semaine B) :")
                        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                            GridRow { cell("", true); cell(L("Haut"), true); cell(L("Bas"), true) }
                            GridRow { cell(L("Semaine A"), false, bold: true); cell("4 × 5", false, accent: true); cell("4 × 8", false) }
                            GridRow { cell(L("Semaine B"), false, bold: true); cell("4 × 8", false); cell("4 × 5", false, accent: true) }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    card(L("5 · Les repos")) {
                        ForEach(Array([(L("Entre deux séries 3/7"), "15 s"), (L("Superset, changement de poste"), "30 s"), (L("Un seul exercice, entre deux cycles"), L("2 min 30")),
                                 (L("Force, entre deux séries"), L("1 min 30 à 2 min 30"))].enumerated()), id: \.offset) { _, r in
                            HStack { Text(r.0); Spacer(); Text(r.1).bold().monospacedDigit() }
                            Divider()
                        }
                        Text("Le coach les chronomètre pour toi.").font(.footnote).foregroundStyle(T.sub)
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Les règles d'or").font(.caption.weight(.heavy)).tracking(1.2).textCase(.uppercase).foregroundStyle(Color(hex: 0xFF8FA4))
                        ForEach([L("La technique avant la charge."),
                                 L("Pas d'échec volontaire : la dernière série est dure, pas ratée."),
                                 L("On ne monte pas chaque semaine : on monte quand c'est facile plusieurs fois."),
                                 L("Une douleur articulaire ? On saute l'exercice, sans culpabiliser.")], id: \.self) { r in
                            Label(r, systemImage: "checkmark").foregroundStyle(.white)
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 20).fill(T.ink))
                }
                .padding(16)
            }
            .background(T.bg)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fermer") { dismiss() } } }
        }
    }

    private func card<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).sectionLabel()
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20).fill(T.card))
    }

    private func cell(_ t: String, _ head: Bool, bold: Bool = false, accent: Bool = false) -> some View {
        Text(t).font(.subheadline.weight(head || bold || accent ? .heavy : .regular))
            .foregroundStyle(accent ? T.accent : T.ink)
            .frame(maxWidth: .infinity, minHeight: 38)
            .background(head ? T.line : T.card)
    }
}

/// Barre de progression de l'étape : noir = fini, rouge = en cours, clair = à faire ou sauté
struct StepProgressBar: View {
    @State private var engine = CoachEngine.shared
    /// Version fine pour la mini-barre (pas de zone de toucher)
    var compact = false
    var onPick: (Int) -> Void = { _ in }
    var body: some View {
        // Une case par série (les repos n'ont pas de case) : faite, en cours, à faire
        let works = engine.seriesIndices
        let current = engine.currentSeries, faites = engine.faites
        // Cardio : chaque morceau prend une largeur proportionnelle à sa durée (en minutes)
        let weight = { (i: Int) in CGFloat(engine.steps[i].isSegment ? max(1, engine.steps[i].secs / 60) : 1) }
        let total = works.map(weight).reduce(0, +)
        let gap: CGFloat = works.count > 16 ? 2 : 3
        GeometryReader { geo in HStack(spacing: gap) {
            ForEach(works, id: \.self) { i in
                Capsule()
                    .fill(color(i, current, faites))
                    .frame(height: compact ? 3 : (i == current ? 8 : 6))
                    .frame(width: max(2, (geo.size.width - gap * CGFloat(works.count - 1)) * weight(i) / max(total, 1)))
                    .frame(minHeight: compact ? 3 : 28)
                    .contentShape(Rectangle())
                    .onTapGesture { Haptics.tap(); onPick(i) }
                    .accessibilityElement()
                    .accessibilityLabel(engine.steps[i].warm ? Text("Échauffement") : Text(P.name(engine.steps[i].ex) + ", " + engine.steps[i].label))
                    .accessibilityValue(i == current ? Text("En cours") : (faites.contains(i) || (i < current && !engine.steps[i].work) ? Text("Faite") : Text("À faire")))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("serie-\(i)")
            }
        } }
        .frame(height: compact ? 3 : 28)
        .animation(.snappy, value: current)
    }

    /// Faite, en cours, à faire (ou sautée) ; en fractionné, la minute forte reste framboise et la facile encre
    private func color(_ i: Int, _ current: Int, _ faites: Set<Int>) -> Color {
        let s = engine.steps[i]
        guard s.isSegment else { return i == current ? T.accent : (faites.contains(i) || (s.warm && i < current) ? T.ink : Color(hex: 0xE4E4E0)) }
        return (engine.hot && !compact ? .white : (s.hard ? T.accent : T.ink)).opacity(i == current ? 1 : (i < current ? 0.25 : 0.45))
    }
}

/// Série touchée dans la barre : la consulter, y aller ou la refaire
struct SeriesSheet: View {
    @State private var engine = CoachEngine.shared
    @Environment(\.dismiss) private var dismiss
    let index: Int
    var body: some View {
        let s = engine.steps.indices.contains(index) ? engine.steps[index] : nil
        let current = engine.currentSeries
        let faite = engine.faites.contains(index) || (index < current && s?.work != true)
        let redo = faite || (index == current && index == engine.at)
        VStack(alignment: .leading, spacing: 12) {
            if let s {
                let status: LocalizedStringKey = index == current ? "En cours" : (faite ? "Faite" : "À faire")
                Text(status)
                    .font(.caption.weight(.heavy)).textCase(.uppercase)
                    .foregroundStyle(index == current ? T.accent : (faite ? T.ok : T.sub))
                Text(s.warm ? s.label : P.name(s.ex)).font(T.display(30)).foregroundStyle(T.ink).lineLimit(2).minimumScaleFactor(0.7)
                if s.work || s.isSegment { Text(s.label).font(.headline).foregroundStyle(T.ink) }
                Spacer(minLength: 0)
                if redo {
                    // Recommencer cette série précisément : elle ne compte qu'une fois
                    Button { go() } label: { Label("Recommencer cette série", systemImage: "arrow.counterclockwise") }
                        .buttonStyle(PrimaryButton())
                        .accessibilityIdentifier("refaire-serie")
                } else {
                    Button { go() } label: { Label("Aller à cette série", systemImage: "arrow.right") }
                        .buttonStyle(PrimaryButton(color: T.ink))
                        .accessibilityIdentifier("aller-serie")
                }
            }
        }
        .padding(20)
    }

    private func go() {
        Haptics.tap()
        if index == engine.at { engine.restart() } else { engine.jump(to: index) }
        dismiss()
    }
}
