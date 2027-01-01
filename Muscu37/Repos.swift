import SwiftUI

extension Store {
    /// Jour sans séance prévue dans Rappels : date de la prochaine. Nil un jour de séance, ou si aucun jour n'est choisi
    func repos(_ now: Date = Date()) -> Date? {
        let veille = Calendar.current.startOfDay(for: now).addingTimeInterval(-1)
        let dates = data.rappels.filter { $0.kind == .seance }.flatMap { RappelPlanner.occurrences($0, after: veille, limit: 1) }
        guard let p = dates.min(), !Calendar.current.isDate(p, inSameDayAs: now) else { return nil }
        // Flamme éteinte, en danger ou qui s'éteint ce soir : ce n'est pas le jour de dire « repose-toi »
        let s = serie
        guard [.normale, .halo].contains(s.etat), s.echeance.map({ $0 > Calendar.current.startOfDay(for: now).addingTimeInterval(86_400) }) ?? true else { return nil }
        return p
    }
}

/// Jour de repos : la flamme est en sécurité, rien à faire
struct ReposView: View {
    @Environment(Store.self) private var store
    let prochaine: Date
    let voir: () -> Void
    let demarrer: () -> Void
    var body: some View {
        let s = store.serie, jour = prochaine.formatted(.dateTime.weekday(.wide))
        VStack(spacing: 14) {
            VStack(spacing: 10) {
                FlammeView(palier: s.palier, taille: s.taille, etat: s.flamme, anime: !CoachEngine.shared.active).frame(width: 160, height: 190).padding(.top, -24).padding(.bottom, -8)
                Text("Ta flamme est en sécurité").font(.title.weight(.heavy)).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.6)
                VStack(spacing: 14) {
                    Text("Repose-toi : tes muscles se construisent aujourd'hui.").fixedSize(horizontal: false, vertical: true)
                    if let e = s.echeance { Text("Prochaine séance d'ici \(e.formatted(.dateTime.weekday(.wide).day()))").fontWeight(.bold).foregroundStyle(T.ink) }
                }
                .font(.callout).foregroundStyle(T.sub).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity).padding(20).card()
            Button(action: voir) { Text("Voir la séance de \(jour)") }.buttonStyle(BoutonBlanc(hauteur: 54)).accessibilityIdentifier("repos-voir")
            Button("M'entraîner quand même", action: demarrer).buttonStyle(SecondaryButton()).accessibilityIdentifier("repos-demarrer")
        }
    }
}
