import SwiftUI
import UIKit

/// Gros rond rouge au centre : le coach est en pause. Le doigt passe au travers
struct RondPause: View {
    var cote: CGFloat = 94
    var body: some View {
        HStack(spacing: cote * 0.06) { ForEach(0..<2, id: \.self) { _ in Capsule().fill(.white).frame(width: cote * 0.082, height: cote * 0.367) } }
            .frame(width: cote, height: cote).background(Circle().fill(T.accent))
            .shadow(color: T.accent.opacity(0.3), radius: 10, y: 8)
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Pages minutées du coach : repos, échauffement, vélo
extension CoachView {
    /// « Ensuite : Tirage horizontal », puis la charge à préparer pendant le repos, la série et le côté
    func ensuite(_ n: Step) -> Text {
        let debut = String(localized: "Ensuite : ")
        if n.isSegment { return Text(debut + n.label + " · " + mmss(Double(n.secs))) }
        var t = Text(debut + P.name(n.ex) + "\n")
        if let kg = engine.charge(n), kg > 0 { t = t + Text(nf(kg) + " kg").bold() + Text(" · ") }
        t = t + Text(n.court ?? n.label)
        if let c = n.cote { t = t + Text(" · " + c.nom.lowercased()).bold().foregroundColor(c.couleur) }
        return t
    }

    /// « Touche pour mettre en pause » ; en pause, le rond rouge suffit (la place reste : rien ne bouge)
    private var etatPause: some View {
        Text("Touche pour mettre en pause")
            .font(.subheadline).foregroundStyle(engine.hot ? .white : T.sub)
            .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7)
            .opacity(engine.isPaused ? 0 : 1).accessibilityHidden(engine.isPaused)
    }

    /// « Pause » pour VoiceOver. Le doigt, lui, peut toucher toute la page (`pages`) ; un toucher et non un bouton, pour que le glissement change toujours de page
    private var zonePause: some View {
        Color.clear.contentShape(Rectangle())
            .onTapGesture { engine.togglePause() }
            .accessibilityElement()
            .accessibilityLabel(engine.isPaused ? Text("Reprendre") : Text("Pause"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { engine.togglePause() }
            .accessibilityIdentifier("pause")
    }

    // MARK: Échauffement

    /// Un simple chrono qui monte, sans anneau ni objectif, et des idées, pas un programme imposé
    func echauffement(_ s: Step, _ h: CGFloat) -> some View {
        let partie: LocalizedStringKey = engine.warmRegion == "bas" ? "Bas du corps · 5 à 10 min" : "Haut du corps · 5 à 10 min"
        return VStack(spacing: 0) {
            Text("Échauffement").font(.system(size: 36, weight: .heavy)).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.6).padding(.top, 10)
            Text(partie).font(.callout).foregroundStyle(T.sub)
            Group {
                chronoEchauffement(h < 520 ? 76 : 104).padding(.top, h < 520 ? 0 : 10)
                ViewThatFits(in: .vertical) {
                    conseils
                    ScrollView { conseils }
                }
                .padding(.top, h < 520 ? 10 : 28)
            }
            .opacity(engine.isPaused ? 0.4 : 1)
            Spacer(minLength: 8)
            if let n = engine.nextWork {
                Text(apresEchauffement(n)).font(.subheadline.weight(.semibold)).foregroundStyle(T.ink).multilineTextAlignment(.center)
                    .lineLimit(2).minimumScaleFactor(0.8).padding(.horizontal, 24).padding(.bottom, h < 520 ? 14 : 29)
            }
        }
        .overlay { if engine.isPaused { RondPause(cote: min(94, h * 0.16)) } }
    }

    private func chronoEchauffement(_ taille: CGFloat) -> some View {
        VStack(spacing: 2) {
            TimelineView(.animation(paused: engine.isPaused)) { tl in
                Text(mmss(engine.chrono(tl.date))).font(.system(size: taille, weight: .light).monospacedDigit())
                    .foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.6).accessibilityIdentifier("chrono")
            }
            etatPause
        }
        .allowsHitTesting(false)
        .frame(maxWidth: .infinity).padding(.horizontal, 20).padding(.bottom, 6)
        .background { zonePause }
    }

    /// « Ensuite : Développé incliné · 20 kg »
    private func apresEchauffement(_ n: Step) -> String {
        let nom = String(localized: "Ensuite : ") + P.name(n.ex)
        guard let kg = engine.charge(n) else { return nom }
        return nom + " · " + nf(kg) + " kg"
    }

    @ViewBuilder private var conseils: some View {
        let tips = engine.warmTips
        if !tips.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(tips, id: \.self) { t in
                    if t != tips.first { Rectangle().fill(T.line).frame(height: 1) }
                    HStack(alignment: .firstTextBaseline, spacing: 11) {
                        Circle().fill(T.ink).frame(width: 7, height: 7).offset(y: -2).accessibilityHidden(true)
                        // Toujours en entier : les charges sont au bout de la ligne
                        Text(t).font(.subheadline).foregroundStyle(T.ink).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 10)
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading).card()
            .padding(.horizontal, 20)
            .accessibilityIdentifier("conseils-echauffement")
        }
    }

    // MARK: Repos et vélo

    func restView(_ s: Step, _ h: CGFloat) -> some View {
        // La place des textes d'abord, l'anneau prend le reste ; avec de grands textes il rétrécit, puis la page défile
        let cote = min(s.isSegment ? 306 : 290, UIScreen.main.bounds.width - 60, max(170, h - (s.isSegment ? 158 : 118) - (h < 450 ? 0 : 22)))
        return ViewThatFits(in: .vertical) {
            minutee(s, cote)
            minutee(s, 200)
            ScrollView { minutee(s, 170) }.scrollIndicators(.hidden)
        }
    }

    private func minutee(_ s: Step, _ cote: CGFloat) -> some View {
        // Vélo tranquille : un seul minuteur. Fractionné : la minute en très gros, reconnaissable sans lire.
        let velo = s.isSegment, seul = velo && engine.steps.count == 1, encre = engine.hot ? Color.white : T.ink
        return VStack(spacing: 0) {
            Text(seul ? P.name(s.ex, fmt: "cardio") : s.label)
                .font(.system(size: velo && !seul ? 50 : 36, weight: .heavy)).foregroundStyle(encre)
                .lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, 20).padding(.top, 10)
            Group {
                if seul { Text(P.subtitle(P.day(engine.dayId).blocks(engine.week)[engine.blockIndex], fmt: "cardio")).font(.callout.weight(.medium)).foregroundStyle(T.sub) }
                else if let n = engine.nextWork { ensuite(n).foregroundStyle(encre) }
            }
            .font(.subheadline.weight(.medium)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 24).padding(.top, 6)
            // Très grands textes sur un petit iPhone : le chrono doit rester à l'écran
            .dynamicTypeSize(...(cote > 200 ? .accessibility2 : .xxxLarge))
            // Petit iPhone ou grands textes : l'anneau a rétréci, les marges aussi
            anneau(s, cote).padding(.top, cote < 280 ? 12 : seul ? 34 : velo ? 12 : 20)
            if velo { etatPause.padding(.horizontal, 20).padding(.top, 12) }
        }
        .frame(maxWidth: .infinity)
    }

    private func anneau(_ s: Step, _ cote: CGFloat) -> some View {
        TimelineView(.animation(paused: engine.isPaused)) { tl in
            let left = engine.remaining(tl.date), part = min(max(left / max(engine.restTotal, 1), 0), 1)
            // Décompte des 5 dernières secondes : le chiffre bat à chaque seconde
            let last = left > 0 && left <= 5
            let beat = last ? 1 + 0.12 * max(0, (left - left.rounded(.down)) * 2 - 1) : 1
            // Fractionné : minute forte en blanc sur framboise, minute facile à l'encre
            let teinte = engine.hot ? Color.white : s.isSegment && engine.steps.count > 1 ? T.ink : T.accent
            ZStack {
                zonePause.clipShape(Circle())
                Group {
                    // Disque blanc en minute forte : le chrono et le vélo restent lisibles
                    if engine.hot { Circle().fill(.white).padding(16) }
                    Circle().inset(by: 5).stroke(engine.hot ? Color.white.opacity(0.35) : Color(hex: 0xE4E4E0), lineWidth: 10)
                    Circle().inset(by: 5).trim(from: 0, to: CGFloat(part)).stroke(teinte, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .allowsHitTesting(false)
                let rond = engine.isPaused ? RondPause(cote: min(94, cote * 94 / 290)) : nil
                // En pause, le repos laisse le centre au rond : son chrono passe dessous, en petit. Le vélo garde sa place, le rond est sur le dessin.
                let petit = engine.isPaused && !s.isSegment
                let chrono = Text(mmss(left)).font(.system(size: cote * (s.isSegment ? 0.2 : petit ? 0.152 : 0.28), weight: petit ? .regular : last ? .semibold : .light).monospacedDigit())
                    .foregroundStyle(last && !engine.isPaused ? T.accent : T.ink)
                    .accessibilityIdentifier("chrono")
                    // Toujours tous les chiffres : jamais « 0:1… », quelle que soit la place proposée
                    .lineLimit(1).fixedSize()
                Group {
                    if petit {
                        chrono.offset(y: cote * 0.314)
                        rond.offset(y: -cote * 0.03)
                    } else {
                        VStack(spacing: 4) {
                            // Cardio : l'animation reste visible au centre de l'anneau
                            if s.isSegment && ExerciseAnimation.available(s.ex) {
                                ExerciseAnimation(ex: s.ex, paused: engine.isPaused).opacity(rond == nil ? 1 : 0.4)
                                    .frame(width: cote * 0.5, height: cote * 0.42).overlay { rond }
                            }
                            chrono.scaleEffect(beat)
                            if !s.isSegment { etatPause.frame(maxWidth: cote - 60) }
                            // Long repos ou vélo : l'heure de la fin
                            if engine.restTotal >= 60 {
                                Label((engine.end ?? tl.date).formatted(date: .omitted, time: .shortened), systemImage: "bell.fill")
                                    .font(.footnote).foregroundStyle(T.sub)
                                    .opacity(engine.isPaused ? 0 : 1).accessibilityHidden(engine.isPaused)
                            }
                        }
                        .offset(y: s.isSegment ? -cote * 0.015 : 0)
                    }
                }
                .allowsHitTesting(false)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
            }
        }
        .frame(width: cote, height: cote)
    }
}

/// Sous le chrono du repos : du temps en plus et, après une série automatique, le rythme de la voix
struct BoutonsRepos: View {
    /// Exercice dont le tempo se corrige ; nil après une série sans compte
    let ex: String?
    @State private var secondes: Double

    init(ex: String?) { self.ex = ex; _secondes = State(initialValue: ex.map { Tempo.secondes($0) } ?? 0) }

    var body: some View {
        HStack(spacing: 8) {
            if let ex { rythme(ex, L("Plus lent"), plusVite: false).accessibilityIdentifier("rythme-lent") }
            Button { Haptics.tap(); CoachEngine.shared.addTime(15) } label: { Text(verbatim: "+15 s") }.frame(maxWidth: ex == nil ? 140 : .infinity)
            if let ex { rythme(ex, L("Plus vite"), plusVite: true).accessibilityIdentifier("rythme-vite") }
        }
        .buttonStyle(BoutonBlanc(hauteur: 46))
    }

    private func rythme(_ ex: String, _ nom: String, plusVite: Bool) -> some View {
        Button(nom) {
            Haptics.tap()
            Tempo.corriger(ex, plusVite: plusVite)
            secondes = Tempo.secondes(ex)
        }
        // Le chiffre n'est plus à l'écran, VoiceOver le dit encore
        .accessibilityValue(P.name(ex) + ", " + String(localized: "\(nf((secondes * 10).rounded() / 10)) s par rép."))
    }
}
