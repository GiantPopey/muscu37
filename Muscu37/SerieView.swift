import SwiftUI

/// Badge de la flamme en haut à droite de la photo de profil (dans l'en-tête des trois onglets) :
/// petite flamme et nombre de jours. Toucher ouvre la feuille de la flamme. En danger, la flamme clignote.
struct SeriePastille: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    var size: CGFloat = 56
    @State private var clignote = false
    @Environment(\.accessibilityReduceMotion) private var reduit

    var body: some View {
        let s = store.serie
        Button { ui.showSerie = true } label: {
            HStack(spacing: 1) {
                FlammeView(palier: s.palier, taille: 2, etat: s.flamme, anime: false)
                    .frame(width: size * 0.23, height: size * 0.34)
                    .opacity(s.etat == .faible ? (clignote || reduit ? 1 : 0.45) : 1)
                Text("\(s.jours)").font(.system(size: max(10, size * 0.22), weight: .heavy).monospacedDigit())
                    .foregroundStyle(s.jours == 0 ? T.sub : T.ink)
                    .fixedSize()
            }
            .padding(.leading, size * 0.05).padding(.trailing, size * 0.1).padding(.vertical, size * 0.02)
            .background(Capsule().fill(.white).shadow(color: .black.opacity(0.18), radius: 2, y: 1))
            // Zone de toucher plus large que le dessin
            .padding(6).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: "Flamme : \(s.jours) jour(s)"))
        .accessibilityIdentifier("serie")
        // Pas d'animation sans fin pendant les tests du robot
        .onAppear { if s.etat == .faible, !reduit, !Store.isUITest { withAnimation(.easeInOut(duration: 0.9).repeatForever()) { clignote = true } } }
    }
}

/// Règles de la flamme, en clair
enum SerieRegles {
    /// Nom de chaque palier de couleur (« Flamme rouge »)
    static let couleurs = [L("orange"), L("rouge"), L("bleue"), L("violette"), L("bleue et violette"), L("or et rouge"),
                           L("verte et bleue"), L("rose et violette"), L("or, rouge et violette"), L("bleue, violette et rose"),
                           L("verte, or et rouge"), L("turquoise, bleue et violette"), L("rose, or et blanc"), L("violette, rouge et or"),
                           L("bleue, verte et or"), L("à quatre couleurs"), L("à cinq couleurs"), L("légendaire")]

    static var contenu: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Comment ça marche").font(.headline).foregroundStyle(T.ink)
            Text("2 séances valides sur les 7 derniers jours gardent ta flamme (une par jour au plus). Elle grandit d'un jour chaque jour. Une séance est valide quand au moins la moitié des étapes sont faites.")
            Text("Rattrapage : sous 2 séances, ta flamme est en danger 2 jours ; une séance la sauve (une fois tous les 14 jours). Il faut ensuite 2 nouvelles séances dans les 7 jours.")
            Text("Glaçon : sinon, il protège ta flamme 5 jours (un seul par arrêt). Tu en gagnes un toutes les 2 semaines à 3 séances ou plus, ou tu l'achètes \(Series.prixGlacon) XP gagnés dans ton rang (le niveau peut baisser, jamais le rang). \(Series.maxGlacons) au plus.")
            Text("Pause : les jours d'absence (vacances, blessure) et d'une semaine de décharge acceptée ne comptent pas. Une décharge est proposée tous les \(Series.rythmeDecharge) jours.")
            Text("Bonus de la semaine").font(.headline).foregroundStyle(T.ink).padding(.top, 4)
            Text("Du lundi au dimanche : 3 séances +\(Series.bonus3) XP, 4 séances +\(Series.bonus4) XP et une flamme dorée la semaine suivante. Au plus \(Series.plafondSemaine) XP par semaine, bonus compris.")
            Text("Les couleurs").font(.headline).foregroundStyle(T.ink).padding(.top, 4)
            Text("Elle grandit sur \(Series.parPalier) jours, puis change de couleur tous les \(Series.parPalier) jours, jusqu'à la flamme légendaire à \(Series.legendaire) jours.")
        }
        .font(.subheadline).foregroundStyle(T.sub)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Écran de la flamme en grand, après la séance qui l'allume, la sauve, la rallume ou change sa couleur
struct SerieFete: Identifiable, Equatable {
    let id = UUID()
    var titre: String
    var detail: String

    /// Ce qui mérite une fête entre l'état d'avant la séance et celui d'après (nil : rien à fêter)
    static func entre(_ avant: Serie, _ apres: Serie) -> SerieFete? {
        guard apres.etat == .normale || apres.etat == .halo else { return nil }
        if apres.jours >= Series.legendaire && avant.jours < Series.legendaire {
            return SerieFete(titre: L("Flamme légendaire"), detail: String(localized: "\(apres.jours) jours : ta flamme a toutes les couleurs."))
        }
        if avant.etat == .faible {
            return SerieFete(titre: L("Flamme sauvée"), detail: L("Cette séance compte pour la période ratée. 2 nouvelles séances dans les 7 jours la gardent."))
        }
        if avant.etat == .glace {
            return SerieFete(titre: L("Flamme rallumée"), detail: L("Le glaçon a tenu. 2 nouvelles séances dans les 7 jours la gardent."))
        }
        if avant.etat == .eteinte || avant.etat == .braise {
            return SerieFete(titre: L("Flamme allumée"), detail: L("2 séances sur 7 jours : garde ce rythme pour la faire grandir."))
        }
        if apres.palier > avant.palier {
            return SerieFete(titre: L("Nouvelle couleur"), detail: String(localized: "\(apres.jours) jours : ta flamme change de couleur."))
        }
        return nil
    }
}

struct SerieFeteView: View {
    @Environment(Store.self) private var store
    var fete: SerieFete
    var fini: () -> Void
    @State private var montre = false

    var body: some View {
        let s = store.serie
        ZStack {
            Color.black.opacity(0.88).ignoresSafeArea()
            VStack(spacing: 18) {
                FlammeView(palier: s.palier, taille: s.taille, etat: s.flamme)
                    .frame(width: 190, height: 310)
                    .scaleEffect(montre ? 1 : 0.4)
                    .opacity(montre ? 1 : 0)
                Text("\(s.jours)").font(.system(size: 64, weight: .heavy).monospacedDigit()).foregroundStyle(.white)
                Text(fete.titre).font(.title2.weight(.heavy)).foregroundStyle(.white)
                Text(fete.detail).font(.subheadline).foregroundStyle(.white.opacity(0.8)).multilineTextAlignment(.center)
                Button("Continuer", action: fini)
                    .buttonStyle(PrimaryButton(color: T.accent))
                    .padding(.top, 10)
                    .accessibilityIdentifier("serie-continuer")
            }
            .padding(32)
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) { montre = true }
            SoundKit.shared.reward(levelUp: false, rank: false)
        }
    }
}
