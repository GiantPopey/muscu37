import SwiftUI

/// Santé (Apple) : connexion, entraînement en direct, et chaque problème avec son bouton (planche 69)
struct SantePage: View {
    @Environment(Store.self) private var store
    @AppStorage("sante") private var sante = false
    @AppStorage("liveWorkout") private var liveWorkout = true
    /// Raison donnée par iOS quand la connexion échoue
    @State var refus: String? = nil
    @State private var busy = false
    @Environment(\.scenePhase) private var phase
    @State private var calories = (acces: Sante.Acces.inconnu, manquantes: 0)
    @State private var enCours = false
    @State private var aCorriger: [CorrectionSante] = []
    @State private var feuille = false
    /// Accès aux calories et séances à compléter (remplacé dans les tests)
    var lecture: @MainActor (Store) async -> (Sante.Acces, Int) = { (Sante.shared.accesCalories, await Sante.shared.seancesACompleter($0)) }
    /// Séances aux mauvaises calories (remplacé dans les tests)
    var corrections: @MainActor (Store) async -> [CorrectionSante] = { await Sante.shared.corrections($0) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                connexion
                if let refus {
                    titre("Accès refusé") { Info("Accès refusé", brut: refus) }
                    CarteAction(titre: L("Santé a dit non"), texte: L("Autorise l'accès dans Réglages, Santé, Accès aux données, Muscu 3/7."),
                                bouton: L("Ouvrir les Réglages"), couleur: T.ink, id: "sante-reglages", action: ouvrirReglages).blocSante()
                }
                if sante, calories.acces == .coupe || aCompleter {
                    titre(calories.acces == .coupe ? "Accès refusé" : "Calories à compléter") {}
                    LignesCalories(acces: calories.acces, manquantes: calories.manquantes, enCours: enCours, completer: completer, activer: Sante.ouvrirSante).blocSante()
                }
                if sante, !aCorriger.isEmpty { mauvaises }
            }
            .padding(.horizontal, 16).padding(.top, -6).padding(.bottom, 24)
        }
        .background(T.bg.ignoresSafeArea())
        .tint(T.accent)
        .navigationTitle("Santé").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $feuille, onDismiss: { Task { await relire() } }) {
            CorrigerSante(seances: aCorriger) { await Sante.shared.corriger($0, store) }.environment(store)
        }
    }

    private var aCompleter: Bool { calories.acces == .permis && calories.manquantes > 0 }

    private var connexion: some View {
        VStack(alignment: .leading, spacing: 0) {
            titre(sante ? "Connecté" : "Pas connecté") {
                Info("Santé", "Tes pesées et tes repas viennent de Santé, tes séances et ton vélo y vont. Strava ne les reprend pas. Rien ne quitte ton téléphone. Les accès se règlent dans Santé › Partage › Apps › Muscu 3/7.")
            }
            VStack(spacing: 0) {
                Toggle("Connecter à Santé", isOn: Binding(get: { sante || busy }, set: { on in
                    refus = nil
                    if on { connect() } else { sante = false }
                }))
                .disabled(busy).frame(minHeight: 60)
                .accessibilityIdentifier("sante-connecter")
                // Sur une ligne toujours là : posée sur une ligne encore absente, la lecture ne partait jamais (2.18.0)
                .task(id: "\(phase) \(sante)") { if phase == .active, sante { await relire() } }
                if busy { Divider(); ProgressView("Demande d'accès…").frame(minHeight: 60) }
                // Dépend de Santé : visible seulement une fois connecté (iOS 26 et plus)
                if sante, #available(iOS 26, *) {
                    Divider()
                    LigneInfo("Entraînement en direct", "Ta Concentration Fitness s'active pendant la séance. Ne lance pas Strava en même temps, sinon la séance compte deux fois.") {
                        Toggle("Entraînement en direct", isOn: $liveWorkout).labelsHidden().accessibilityIdentifier("entrainement-direct")
                    }
                    .frame(minHeight: 60)
                }
            }
            .font(.body.weight(.semibold)).foregroundStyle(T.ink).blocSante()
        }
    }

    private var mauvaises: some View {
        let n = aCorriger.count
        return VStack(alignment: .leading, spacing: 0) {
            titre("À corriger") {}
            VStack(alignment: .leading, spacing: 2) {
                Text(n == 1 ? L("1 séance a de mauvaises calories") : String(localized: "\(n) séances ont de mauvaises calories")).font(.headline).foregroundStyle(T.ink)
                Text("Tu vois l'ancien et le nouveau chiffre avant de changer.").font(.subheadline).foregroundStyle(T.sub)
                Button(n == 1 ? L("Voir la séance") : String(localized: "Voir les \(n) séances")) { feuille = true }
                    // Un seul bouton rouge : d'abord les calories qui manquent, s'il y en a
                    .buttonStyle(PrimaryButton(color: aCompleter ? T.ink : T.accent)).padding(.top, 10).accessibilityIdentifier("sante-a-corriger")
            }
            .fixedSize(horizontal: false, vertical: true).blocSante()
        }
    }

    private func titre(_ t: LocalizedStringKey, @ViewBuilder _ info: () -> some View) -> some View {
        HStack {
            Text(t).sectionLabel().accessibilityAddTraits(.isHeader)
            Spacer()
            info().padding(.vertical, -8).padding(.trailing, -6)
        }
        .padding(.horizontal, 18).padding(.top, 18).padding(.bottom, 10)
    }

    private func relire() async {
        calories = await lecture(store)
        // La liste ouverte ne change pas sous le doigt
        if !feuille { aCorriger = await corrections(store) }
    }

    private func completer() {
        enCours = true
        Task {
            let faites = await Sante.shared.completer(store)
            await relire()
            enCours = false
            if faites > 0 { Haptics.success() }
        }
    }

    /// Le bouton reste allumé pendant la demande ; en cas de refus, il revient sur « off » et la raison reste affichée.
    private func connect() {
        busy = true
        Task {
            refus = await Sante.shared.requestAccess()
            sante = refus == nil
            if sante { await Sante.shared.syncWeights(into: store) }
            busy = false
        }
    }
}

extension View {
    /// Carte blanche des pages Santé (planche 69)
    func blocSante() -> some View {
        frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 18).padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(T.card))
            .padding(.bottom, 14)
    }
}
