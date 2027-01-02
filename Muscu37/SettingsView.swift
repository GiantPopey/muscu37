import SwiftUI
import UIKit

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
