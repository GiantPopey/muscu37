import SwiftUI

/// Réglages regroupés : entraînement, notifications, apparence
struct SettingsPage: View {
    @Environment(Store.self) private var store
    @AppStorage("memoVisible") private var memoVisible = true
    @State private var editor = false

    var body: some View {
        List {
            Section("Entraînement") {
                Button { editor = true } label: { row(L("Modifier les séances"), "square.and.pencil", String(localized: "\(P.days.count) jours")) }
                NavigationLink { SessionSettingsView() } label: { row(String(localized: "Échauffement et séance"), "stopwatch.fill", "") }
                NavigationLink { SoundSettingsView() } label: { row(String(localized: "Son du minuteur"), "speaker.wave.2.fill", Prefs.choice.label) }
                // Vacances ou blessure : avec la période en cours ou la prochaine
                NavigationLink { AbsencesView() } label: { row(L("Vacances ou blessure"), "beach.umbrella.fill", absenceSummary) }
                    .accessibilityIdentifier("absences")
            }
            Section("Notifications") {
                NavigationLink { RappelsView() } label: { row(L("Rappels de séance et de pesée"), "bell.badge.fill", "\(store.data.rappels.count)") }
                NavigationLink { MotivationView() } label: { row(L("Motivation et relances"), "flame.fill", "") }
            }
            Section("Apparence") {
                NavigationLink { SkinsView() } label: { row(L("Barres à débloquer"), "sparkles", Skins.get(store.data.skin).name) }
                Picker(selection: Binding(get: { store.data.profile.sex ?? "h" }, set: {
                    store.data.profile.sex = $0
                    store.save()
                })) {
                    Text("Homme").tag("h")
                    Text("Femme").tag("f")
                } label: {
                    Label { Text("Planche des muscles").foregroundStyle(T.ink) } icon: { Image(systemName: "figure.stand").foregroundStyle(T.accent) }
                }
                // Bulle « ? » masquée en la glissant sur la croix : on la fait revenir ici
                Toggle(isOn: $memoVisible) {
                    Label { Text("Bouton d'aide").foregroundStyle(T.ink) } icon: { Image(systemName: "questionmark.bubble.fill").foregroundStyle(T.accent) }
                }
                .tint(T.accent)
                .accessibilityIdentifier("bouton-aide")
            }
            Section("À propos") {
                row(L("Version"), "info.circle.fill", AppVersion.texte)
                    .accessibilityIdentifier("version-app")
            }
        }
        .navigationTitle("Réglages")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $editor) { ProgramEditor(initialDay: P.days.first?.id ?? "lun").environment(store) }
    }

    private var absenceSummary: String {
        let today = D.string(Date())
        if let a = store.data.absences.first(where: { $0.contains(today) }) { return String(localized: "Jusqu'au \(D.label(a.end))") }
        if let a = store.data.absences.first(where: { $0.start > today }) { return String(localized: "Dès le \(D.label(a.start))") }
        return ""
    }

    private func row(_ t: String, _ icon: String, _ v: String) -> some View {
        HStack {
            Image(systemName: icon).foregroundStyle(T.accent).frame(width: 26)
            Text(t).foregroundStyle(T.ink)
            Spacer()
            Text(v).foregroundStyle(T.sub)
        }
    }
}

struct SanteSection: View {
    @Environment(Store.self) private var store
    @AppStorage("sante") private var sante = false
    @AppStorage("liveWorkout") private var liveWorkout = true
    @State private var santeMsg = ""
    @State private var busy = false

    var body: some View {
        Section {
            Toggle(isOn: Binding(get: { sante || busy }, set: { on in
                if on { connect() } else { sante = false; santeMsg = "" }
            })) {
                Label("Connecter à Santé", systemImage: "heart.fill")
            }
            .disabled(busy)
            if busy { ProgressView("Demande d'accès…") }
            if !santeMsg.isEmpty {
                Text(santeMsg).font(.footnote).foregroundStyle(santeMsg.hasPrefix(L("Connecté")) ? T.ok : T.accent)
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
                if let m = Relances.message(tone: tone, name: store.data.profile.name, seance: L("Haut A"), seed: tone.count * 37) {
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
    @State private var confirmReset = false

    var body: some View {
        List {
            Section {
                Toggle("Échauffement en début de séance", isOn: $warmup)
            } footer: {
                Text("Un chrono libre : échauffe-toi, puis touche « Fait ». Au-delà de 3 minutes, le temps est noté dans la séance ; avant, l'échauffement compte comme sauté.")
            }
            Section {
                Stepper("« Toujours là ? » après \(idleMin) min", value: $idleMin, in: 2...20)
            } footer: {
                Text("Si une série reste ouverte sans action, l'app te demande si tu es toujours là, dans le ton choisi pour les relances. Sans réponse 20 minutes plus tard, le coach se ferme et la séance reste en cours : tu la reprends d’un toucher.")
            }
            Section {
                Toggle("Séries automatiques en 3/7", isOn: $auto37)
                    .onChange(of: auto37) { CoachEngine.shared.autoChanged() }
                    .accessibilityIdentifier("reglage-auto37")
                Stepper(value: $tempoAdj, in: -2...2, step: 0.5) {
                    LabeledContent("Tempo", value: String(localized: "\(nf(Tempo.global(ajuste: tempoAdj))) s/rép."))
                }
                .accessibilityIdentifier("reglage-tempo")
                Button("Réinitialiser le tempo appris", role: .destructive) { confirmReset = true }
                    .accessibilityIdentifier("reinitialiser-tempo")
                NavigationLink("Tempo d'un exercice") { TempoExercicesView() }
                    .accessibilityIdentifier("tempo-exercice")
            } footer: {
                Text("Chaque série 3/7 dure ses répétitions × ton tempo (+5 % par série) : la voix compte, le repos s'enchaîne. Le tempo s'ajuste seul d'après tes séries ; « − » et « + » le décalent de 0,5 s. L'interrupteur « Auto » du coach est la même option.")
            }

        }
        .navigationTitle("Échauffement et séance")
        // Petit titre, comme les autres pages : en grand, il était coupé en français
        .navigationBarTitleDisplayMode(.inline)
        .alert("Réinitialiser le tempo appris ?", isPresented: $confirmReset) {
            Button("Réinitialiser", role: .destructive) { Tempo.reinitialiser(); tempoAdj = 0 }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Le tempo de tous les exercices repart de 4 s par répétition. Tes séances et tes charges ne changent pas.")
        }
    }
}

/// Version affichée dans les réglages : numéro de version et numéro de compilation (lancement de la livraison)
enum AppVersion {
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?" }
    static var build: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?" }
    static var texte: String { String(localized: "\(version) (compilation \(build))") }
}
