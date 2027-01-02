import SwiftUI
import UIKit

/// Santé (Apple) : connexion, entraînement en direct, et chaque problème avec son bouton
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
    /// Accès aux calories et séances à compléter (remplacé dans les tests)
    var lecture: @MainActor (Store) async -> (Sante.Acces, Int) = { (Sante.shared.accesCalories, await Sante.shared.seancesACompleter($0)) }

    var body: some View {
        List {
            Section {
                Toggle("Connecter à Santé", isOn: Binding(get: { sante || busy }, set: { on in
                    refus = nil
                    if on { connect() } else { sante = false }
                }))
                .disabled(busy)
                .accessibilityIdentifier("sante-connecter")
                // Sur une ligne toujours là : posée sur une ligne encore absente, la lecture ne partait jamais (2.18.0)
                .task(id: "\(phase) \(sante)") { if phase == .active, sante { calories = await lecture(store) } }
                if busy { ProgressView("Demande d'accès…") }
                // Dépend de Santé : visible seulement une fois connecté (iOS 26 et plus)
                if sante, #available(iOS 26, *) {
                    LigneInfo("Entraînement en direct", "Ta Concentration Fitness s'active pendant la séance. Ne lance pas Strava en même temps, sinon la séance compte deux fois.") {
                        Toggle("Entraînement en direct", isOn: $liveWorkout).labelsHidden().accessibilityIdentifier("entrainement-direct")
                    }
                }
            } header: {
                HStack {
                    Text(sante ? "Connecté" : "Pas connecté").sectionLabel()
                    Spacer()
                    Info("Santé", "Tes pesées et tes repas viennent de Santé, tes séances et ton vélo y vont. Strava ne les reprend pas. Rien ne quitte ton téléphone. Les accès se règlent dans Santé › Partage › Apps › Muscu 3/7.")
                }
            }
            if let refus {
                Section {
                    CarteAction(titre: L("Santé a dit non"), texte: L("Autorise l'accès dans Réglages, Santé, Accès aux données, Muscu 3/7."),
                                bouton: L("Ouvrir les Réglages"), couleur: T.ink, id: "sante-reglages", action: ouvrirReglages)
                } header: {
                    HStack { Text("Accès refusé").sectionLabel(); Spacer(); Info("Accès refusé", brut: refus) }
                }
            }
            if sante, calories.acces == .coupe || (calories.acces == .permis && calories.manquantes > 0) {
                Section {
                    LignesCalories(acces: calories.acces, manquantes: calories.manquantes, enCours: enCours, completer: completer, activer: Sante.ouvrirSante)
                } header: { Text(calories.acces == .coupe ? "Accès refusé" : "Calories à compléter").sectionLabel() }
            }
        }
        .pageReglages("Santé")
    }

    private func completer() {
        enCours = true
        Task {
            let faites = await Sante.shared.completer(store)
            calories = await lecture(store)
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

/// La page de l'appli dans les Réglages de l'iPhone
@MainActor func ouvrirReglages() {
    if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) }
}

struct SoundSettingsView: View {
    @AppStorage("sound") private var sound = true
    @AppStorage("haptics") private var haptics = true
    @AppStorage("sndChoice") private var choice = SoundChoice.long.rawValue
    @AppStorage("sndRepeats") private var repeats = 1
    @AppStorage("sndCountdown") private var countdown = true
    @AppStorage("sndDuck") private var duck = true

    var body: some View {
        List {
            Section {
                Toggle("Son", isOn: $sound)
                Toggle("Vibrations", isOn: $haptics)
                Toggle("Décompte 5-4-3-2-1", isOn: $countdown)
                Toggle(isOn: $duck) { LigneReglage(titre: L("Baisser la musique"), detail: L("Puis elle reprend")) }
            }
            .lignes()
            Section {
                ForEach(SoundChoice.allCases) { c in
                    Button {
                        choice = c.rawValue
                        SoundKit.shared.end(force: true, choice: c, repeats: 1)
                    } label: {
                        HStack {
                            Text(c.label).foregroundStyle(T.ink)
                            Spacer()
                            if choice == c.rawValue { Image(systemName: "checkmark").foregroundStyle(T.accent).bold() }
                        }
                        .contentShape(Rectangle())
                    }
                    .accessibilityAddTraits(choice == c.rawValue ? .isSelected : [])
                }
                HStack {
                    Text("Répétitions du son")
                    Spacer()
                    Pas(nom: "Répétitions du son", valeur: $repeats, bornes: 1...5, cran: 1, texte: String(localized: "\(repeats) fois"), id: "son-repetitions")
                }
            } header: {
                HStack {
                    Text("Fin du repos").sectionLabel()
                    Spacer()
                    Info("Fin du repos", "Le décompte joue même écran verrouillé. Si iOS met l'appli en veille, la notification joue le même son (un long bip à la place de la voix).")
                }
            }
            .lignes()
        }
        .pageReglages("Son du minuteur", ligne: 50)
        .boutonsDuBas {
            Button("Écouter") { SoundKit.shared.end(force: true, choice: SoundChoice(rawValue: choice) ?? .long, repeats: repeats) }
                .buttonStyle(PrimaryButton(color: T.ink)).accessibilityIdentifier("son-ecouter")
        }
    }
}

struct MotivationView: View {
    @Environment(Store.self) private var store
    @AppStorage("rewSound") private var rewSound = true
    @AppStorage("rewAnim") private var rewAnim = true
    @AppStorage("relOn") private var relOn = true
    @AppStorage("relName") private var relName = true
    @AppStorage("relTone") private var tone = "taquin"
    @AppStorage("relDays") private var days = 3
    @AppStorage("recapDimanche") private var recap = true

    var body: some View {
        List {
            Section {
                Toggle("Messages pour me faire revenir", isOn: $relOn)
                HStack {
                    Text("Premier message après")
                    Spacer(minLength: 4)
                    Pas(nom: "Premier message après", valeur: $days, bornes: 2...7, cran: 1, texte: String(localized: "\(days) jours"), id: "relance-jours")
                }
                Toggle("Utiliser mon prénom parfois", isOn: $relName)
            } header: {
                HStack {
                    Text("Si je ne viens plus").sectionLabel()
                    Spacer()
                    Info("Si je ne viens plus", "Au plus un message tous les 2 jours, 8 au total, puis plus rien.")
                }
            }
            .lignes()
            Section {
                Picker("Ton", selection: $tone) {
                    ForEach(Relances.tones.indices, id: \.self) { i in Text(Relances.tones[i].1).tag(Relances.tones[i].0) }
                }
                .pickerStyle(.segmented).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
            } header: { Text("Ton").sectionLabel() }
            if let m = Relances.message(tone: tone, name: store.data.profile.name, seance: L("Haut 1"), seed: tone.count * 37) {
                Section { Text("« \(m) »").fontWeight(.regular).foregroundStyle(T.ink) }
            }
            Section {
                Toggle("Son des récompenses", isOn: $rewSound)
                Button { SoundKit.shared.reward(force: true) } label: {
                    HStack { Text("Écouter le son de récompense").foregroundStyle(T.ink); Spacer(); Image(systemName: "speaker.wave.2.fill").foregroundStyle(T.sub) }.contentShape(Rectangle())
                }
                .accessibilityIdentifier("recompense-ecouter")
                Toggle("Animations et confettis", isOn: $rewAnim)
                Toggle(isOn: $recap) { LigneReglage(titre: L("Récap du dimanche soir"), detail: L("À 19 h")) }
                    .onChange(of: recap) { Relances.reschedule(store) }
                    .accessibilityIdentifier("recap-dimanche")
            } header: { Text("Récompenses").sectionLabel() }
            .lignes()
        }
        .pageReglages("Motivation", ligne: 58)
    }
}

struct SessionSettingsView: View {
    @AppStorage("warmup") private var warmup = true
    @AppStorage("idleMin") private var idleMin = 5
    @AppStorage("auto37") private var auto37 = false
    @AppStorage("tempoAdj") private var tempoAdj = 0.0
    @AppStorage("sndChoice") private var son = SoundChoice.long.rawValue
    @AppStorage("voixCoach") private var voix = Voix.chloe.rawValue
    @State private var confirmReset = false

    var body: some View {
        List {
            Section {
                LigneInfo("Échauffement", "Un chrono libre avant la première étape. Au-delà de 3 minutes, il est noté dans la séance ; avant, il compte comme sauté.") {
                    Toggle("Échauffement", isOn: $warmup).labelsHidden()
                }
                NavigationLink { SoundSettingsView() } label: { LabeledContent("Son du minuteur", value: (SoundChoice(rawValue: son) ?? .long).label) }
                    .accessibilityIdentifier("reglages-son")
                NavigationLink { VoixPage() } label: { LabeledContent("Voix du coach", value: (Voix(rawValue: voix) ?? .chloe).nom) }
                    .accessibilityIdentifier("reglages-voix")
            }
            .lignes()
            Section {
                LigneInfo("Séries automatiques", "La voix compte tes répétitions à ton tempo, puis le repos part tout seul.") {
                    Toggle("Séries automatiques", isOn: $auto37).labelsHidden()
                        .onChange(of: auto37) { CoachEngine.shared.autoChanged() }
                        .accessibilityIdentifier("reglage-auto37")
                }
                LigneInfo("Tempo", "Les secondes d'une répétition. Il s'ajuste seul d'après tes séries ; « − » et « + » le décalent.") {
                    Pas(nom: "Tempo", valeur: $tempoAdj, bornes: -2...2, cran: 0.5, texte: String(localized: "\(nf(Tempo.global(ajuste: tempoAdj))) s"), id: "reglage-tempo")
                }
                NavigationLink("Tempo d'un exercice") { TempoExercicesView() }
                    .accessibilityIdentifier("tempo-exercice")
                Button { confirmReset = true } label: {
                    HStack { Text("Réinitialiser le tempo appris").foregroundStyle(T.ink); Spacer(); Fleche() }.contentShape(Rectangle())
                }
                .accessibilityIdentifier("reinitialiser-tempo")
            }
            .lignes()
            Section {
                LigneInfo("« Toujours là ? »", "Sans action pendant une série, l'appli te demande si tu es toujours là. Sans réponse 20 minutes plus tard, le coach se ferme et tu reprends la séance d'un toucher.") {
                    Pas(nom: "« Toujours là ? »", valeur: $idleMin, bornes: 2...20, cran: 1, texte: String(localized: "\(idleMin) min"), id: "toujours-la")
                }
            }
            .lignes()
        }
        .pageReglages("Pendant la séance")
        .alert("Réinitialiser le tempo appris ?", isPresented: $confirmReset) {
            Button("Réinitialiser", role: .destructive) { Tempo.reinitialiser(); tempoAdj = 0 }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Le tempo de tous les exercices repart de 4 s par répétition. Tes séances et tes charges ne changent pas.")
        }
    }
}

/// Version affichée dans les réglages
enum AppVersion {
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?" }
}
