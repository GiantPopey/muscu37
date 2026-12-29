import SwiftUI

struct SanteSection: View {
    @Environment(Store.self) private var store
    @AppStorage("sante") private var sante = false
    @AppStorage("liveWorkout") private var liveWorkout = true
    @State private var santeMsg = ""
    @State private var busy = false
    @Environment(\.scenePhase) private var phase
    @State private var calories = (acces: Sante.Acces.inconnu, manquantes: 0)
    @State private var enCours = false
    /// Accès aux calories et séances à compléter (remplacé dans les tests)
    var lecture: @MainActor (Store) async -> (Sante.Acces, Int) = { (Sante.shared.accesCalories, await Sante.shared.seancesACompleter($0)) }

    var body: some View {
        Section {
            Toggle(isOn: Binding(get: { sante || busy }, set: { on in
                if on { connect() } else { sante = false; santeMsg = "" }
            })) {
                Label("Connecter à Santé", systemImage: "heart.fill")
            }
            .disabled(busy)
            // Sur une ligne toujours là : posée sur une ligne encore absente, la lecture ne partait jamais (2.18.0)
            .task(id: "\(phase) \(sante)") { if phase == .active, sante { calories = await lecture(store) } }
            if busy { ProgressView("Demande d'accès…") }
            if !santeMsg.isEmpty {
                Text(santeMsg).font(.footnote).foregroundStyle(santeMsg.hasPrefix(L("Connecté")) ? T.ok : T.accent)
            }
            if sante, calories.acces == .coupe || (calories.acces == .permis && calories.manquantes > 0) {
                LignesCalories(acces: calories.acces, manquantes: calories.manquantes, enCours: enCours, completer: completer, activer: Sante.ouvrirSante)
            }
            // Dépend de Santé : visible seulement une fois connecté (iOS 26 et plus)
            if sante && ProcessInfo.processInfo.isOperatingSystemAtLeast(OperatingSystemVersion(majorVersion: 26, minorVersion: 0, patchVersion: 0)) {
                Toggle(isOn: $liveWorkout) {
                    VStack(alignment: .leading, spacing: 2) {
                        Label("Entraînement en direct", systemImage: "figure.strengthtraining.traditional")
                        Text("Pendant la séance, comme quand Strava enregistre : ta Concentration Fitness s'active. Ne lance pas Strava en même temps, sinon la séance compte deux fois.")
                            .font(.caption).foregroundStyle(T.sub)
                    }
                }
                .accessibilityIdentifier("entrainement-direct")
            }
        } header: {
            Text("Santé (Apple)")
        } footer: {
            Text("Importe tes pesées (ex. Feelfit), affiche tes apports du jour (ex. CalAI) et enregistre chaque séance comme entraînement « Musculation » (le vélo à part, comme « Vélo »), visible dans Forme. Strava ne reprend pas ces séances : il faut une app passerelle. Rien ne quitte ton téléphone.")
        }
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
        santeMsg = ""
        Task {
            if let err = await Sante.shared.requestAccess() {
                sante = false
                santeMsg = err
            } else {
                sante = true
                await Sante.shared.syncWeights(into: store)
                santeMsg = L("Connecté. Les accès se règlent dans Santé › Partage › Apps › Muscu 3/7.")
            }
            busy = false
        }
    }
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
            }
            Section("Sonnerie de fin de repos") {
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
                    }
                }
            }
            Section {
                Stepper("Répétitions du son : \(repeats)", value: $repeats, in: 1...5)
                Toggle(isOn: $countdown) {
                    VStack(alignment: .leading) {
                        Text("Décompte 5-4-3-2-1")
                        Text("Bips et vibrations les 5 dernières secondes de chaque repos").font(.caption).foregroundStyle(T.sub)
                    }
                }
                Toggle(isOn: $duck) {
                    VStack(alignment: .leading) {
                        Text("Baisser la musique")
                        Text("Spotify baisse pendant le son, puis reprend").font(.caption).foregroundStyle(T.sub)
                    }
                }
            }
            Section {
                Button {
                    SoundKit.shared.end(force: true, choice: SoundChoice(rawValue: choice) ?? .long, repeats: repeats)
                } label: {
                    Label("Écouter « \((SoundChoice(rawValue: choice) ?? .long).label) » × \(repeats)", systemImage: "speaker.wave.2.fill")
                }
            } footer: {
                Text("Pendant un repos, l'app joue le décompte même écran verrouillé. Si iOS la met en veille, la notification de fin de repos joue le même décompte (la voix est remplacée par un long bip).")
            }
        }
        .navigationTitle("Son du minuteur")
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
            Section("Récompenses") {
                Toggle(isOn: $rewSound) {
                    VStack(alignment: .leading) {
                        Text("Son des récompenses")
                        Text("Indépendant du son du minuteur").font(.caption).foregroundStyle(T.sub)
                    }
                }
                Toggle("Animations et confettis", isOn: $rewAnim)
                Button("Écouter le son de récompense") { SoundKit.shared.reward(force: true) }
            }
            Section {
                Toggle("Récap du dimanche soir", isOn: $recap)
                    .onChange(of: recap) { Relances.reschedule(store) }
            } header: {
                Text("Chaque semaine")
            } footer: {
                Text("À 19 h : séances faites, minutes de cardio, flamme et records de la semaine.")
            }
            Section {
                Toggle("Messages pour me faire revenir", isOn: $relOn)
                Toggle("Utiliser mon prénom parfois", isOn: $relName)
                Stepper("Premier message après \(days) jours", value: $days, in: 2...7)
                Picker("Ton", selection: $tone) {
                    ForEach(Relances.tones.indices, id: \.self) { i in Text(Relances.tones[i].1).tag(Relances.tones[i].0) }
                }
                .pickerStyle(.segmented)
                if let m = Relances.message(tone: tone, name: store.data.profile.name, seance: L("Haut 1"), seed: tone.count * 37) {
                    Text("« \(m) »").font(.footnote).italic().foregroundStyle(T.sub)
                }
            } header: {
                Text("Si je ne viens plus")
            } footer: {
                Text("Au plus un message tous les 2 jours, 8 au total, puis plus rien.")
            }
        }
        .navigationTitle("Motivation")
    }
}

struct SessionSettingsView: View {
    @AppStorage("warmup") private var warmup = true
    @AppStorage("idleMin") private var idleMin = 5
    @AppStorage("auto37") private var auto37 = false
    @AppStorage("tempoAdj") private var tempoAdj = 0.0
    @AppStorage("sndChoice") private var son = SoundChoice.long.rawValue
    @State private var confirmReset = false

    var body: some View {
        List {
            Section {
                ligne("Échauffement", "Un chrono libre : échauffe-toi, puis touche « Fait ». Au-delà de 3 minutes, le temps est noté dans la séance ; avant, l'échauffement compte comme sauté.") {
                    Toggle("Échauffement", isOn: $warmup).labelsHidden().tint(T.accent)
                }
                NavigationLink { SoundSettingsView() } label: { LabeledContent("Son du minuteur", value: (SoundChoice(rawValue: son) ?? .long).label) }
                    .accessibilityIdentifier("reglages-son")
            }
            Section {
                ligne("Séries automatiques", "Chaque série 3/7 dure ses répétitions × ton tempo (+5 % par série) : la voix compte, le repos s'enchaîne. L'interrupteur « Auto » du coach est la même option.") {
                    Toggle("Séries automatiques", isOn: $auto37).labelsHidden().tint(T.accent)
                        .onChange(of: auto37) { CoachEngine.shared.autoChanged() }
                        .accessibilityIdentifier("reglage-auto37")
                }
                ligne("Tempo", "Il s'ajuste seul d'après tes séries ; « − » et « + » le décalent de 0,5 s.") {
                    Text(String(localized: "\(nf(Tempo.global(ajuste: tempoAdj))) s/rép.")).foregroundStyle(T.sub)
                    Stepper("Tempo", value: $tempoAdj, in: -2...2, step: 0.5).labelsHidden()
                        .accessibilityValue(String(localized: "\(nf(Tempo.global(ajuste: tempoAdj))) s/rép.")).accessibilityIdentifier("reglage-tempo")
                }
                NavigationLink("Tempo d'un exercice") { TempoExercicesView() }
                    .accessibilityIdentifier("tempo-exercice")
                Button("Réinitialiser le tempo appris", role: .destructive) { confirmReset = true }
                    .accessibilityIdentifier("reinitialiser-tempo")
            }
            Section {
                ligne("« Toujours là ? »", "Si une série reste ouverte sans action, l'app te demande si tu es toujours là, dans le ton choisi pour les relances. Sans réponse 20 minutes plus tard, le coach se ferme et la séance reste en cours : tu la reprends d’un toucher.") {
                    Text(String(localized: "\(idleMin) min")).foregroundStyle(T.sub)
                    Stepper("« Toujours là ? »", value: $idleMin, in: 2...20).labelsHidden().accessibilityValue(String(localized: "\(idleMin) min"))
                }
            }
        }
        .navigationTitle("Pendant la séance")
        // Petit titre, comme les autres pages : en grand, il était coupé en français
        .navigationBarTitleDisplayMode(.inline)
        .alert("Réinitialiser le tempo appris ?", isPresented: $confirmReset) {
            Button("Réinitialiser", role: .destructive) { Tempo.reinitialiser(); tempoAdj = 0 }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Le tempo de tous les exercices repart de 4 s par répétition. Tes séances et tes charges ne changent pas.")
        }
    }

    private func ligne(_ nom: LocalizedStringKey, _ info: LocalizedStringKey, @ViewBuilder _ reglage: () -> some View) -> some View {
        HStack(spacing: 4) {
            Text(nom)
            Info(nom, info)
            Spacer(minLength: 4)
            reglage()
        }
    }
}

/// Version affichée dans les réglages
enum AppVersion {
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?" }
}
