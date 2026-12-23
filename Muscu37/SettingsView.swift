import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

/// Profil : photo, prénom, chiffres clés et tous les réglages.
struct ProfileView: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    @Environment(\.dismiss) private var dismiss
    @State private var photo: PhotosPickerItem?
    @State private var library = false
    @State private var camera = false
    @State private var files = false
    /// Un seul sélecteur de fichiers par écran (SwiftUI ignore un second) : photo, dossier des copies ou sauvegarde à importer
    private enum Choix { case photo, dossier, sauvegarde }
    @State private var choix = Choix.photo
    @State private var importMsg = ""
    @State private var backupFolder = Sauvegarde.folder
    @State private var resetSheet = false
    @State private var cropping: CropSource?
    @State private var name = ""

    private func importer(_ texte: String) {
        importMsg = store.importJSON(texte).map { $0 == 1 ? L("1 séance importée.") : String(localized: "\($0) séances importées.") } ?? L("Texte non reconnu.")
    }

    var body: some View {
        let p = store.progression
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 10) {
                        // Le chiffre du niveau mène aux rangs ; l'appareil photo propose trois sources
                        ZStack(alignment: .topTrailing) {
                            // Toucher la photo : la voir en grand ; toucher le chiffre : les rangs
                            // Toucher la photo : recadrer directement (à partir de la photo d'origine)
                            Button {
                                guard store.data.profile.hasPhoto else { return }
                                let img = UIImage(contentsOfFile: store.photoOriginalURL.path) ?? UIImage(contentsOfFile: store.photoURL.path)
                                if let img { cropping = CropSource(image: img) }
                            } label: {
                                LevelAvatar(size: 116, badge: false).contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("Photo de profil"))
                            .accessibilityHint(store.data.profile.hasPhoto ? Text("Recadrer la photo") : Text(""))
                            .overlay(alignment: .bottomTrailing) {
                                LevelBadge(size: 116) { dismiss(); ui.tab = 1 }.offset(x: 116 * 0.08, y: 116 * 0.06)
                            }
                            Menu {
                                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                                    Button { camera = true } label: { Label("Prendre une photo", systemImage: "camera") }
                                }
                                Button { library = true } label: { Label("Choisir dans Photos", systemImage: "photo.on.rectangle") }
                                Button { choix = .photo; files = true } label: { Label("Choisir un fichier", systemImage: "folder") }
                                if store.data.profile.hasPhoto {
                                    Divider()
                                    Button(role: .destructive) {
                                        try? FileManager.default.removeItem(at: store.photoURL)
                                        store.data.profile.hasPhoto = false
                                        store.save()
                                    } label: { Label("Retirer la photo", systemImage: "trash") }
                                }
                            } label: {
                                Image(systemName: "camera.fill").font(.caption.bold()).foregroundStyle(.white)
                                    .frame(width: 30, height: 30).background(Circle().fill(T.accent))
                                    .overlay(Circle().strokeBorder(T.bg, lineWidth: 3))
                            }
                            .offset(x: 4, y: -2)
                            .accessibilityLabel("Changer la photo de profil")
                        }
                        TextField("Ton prénom", text: $name)
                            .font(.title2.weight(.heavy))
                            .multilineTextAlignment(.center)
                            .submitLabel(.done)
                            .onSubmit { saveName() }
                        Button {
                            dismiss()
                            ui.tab = 1
                        } label: {
                            Text("Niveau \(p.level) · \(Ranks.get(p.rank).name)").font(.headline).foregroundStyle(T.ink)
                        }
                        .buttonStyle(.plain)
                        ProgressView(value: min(max(p.levelProgress, 0), 1)).tint(T.accent).frame(maxWidth: 220)
                        Text("\(p.levelEnd - p.xp) XP avant le niveau \(p.level + 1)").font(.caption).foregroundStyle(T.sub)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }
                Section {
                    HStack {
                        stat("\(p.sessions)", L("séances"))
                        stat("\(p.records)", "records")
                        stat("\(store.serie.jours)", L("jours de flamme"))
                    }
                }
                // Entraînement, notifications et apparence : une seule page
                Section {
                    NavigationLink { SettingsPage() } label: {
                        HStack {
                            Image(systemName: "gearshape.fill").foregroundStyle(T.accent).frame(width: 26)
                            Text("Réglages").foregroundStyle(T.ink)
                        }
                    }
                    .accessibilityIdentifier("reglages")
                }
                SanteSection()
                BackupSection(folder: backupFolder, message: importMsg, pickFolder: { choix = .dossier; files = true },
                              pickFile: { choix = .sauvegarde; files = true }, importer: importer)
                Section {
                    Button("Réinitialiser des données…", role: .destructive) { resetSheet = true }
                        .accessibilityIdentifier("reinitialiser")
                } footer: {
                    Text("Tu choisis ce que tu effaces. Les données lues dans Santé restent.")
                }
            }
            .sheet(isPresented: $resetSheet) { ResetSheet().environment(store) }
            .fullScreenCover(item: $cropping) { c in CropView(image: c.image).environment(store) }
            .navigationTitle("Profil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Terminé") { saveName(); dismiss() } } }
            .onAppear { name = store.data.profile.name }
            .photosPicker(isPresented: $library, selection: $photo, matching: .images)
            .fullScreenCover(isPresented: $camera) { CameraPicker { setPhoto($0) }.ignoresSafeArea() }
            .fileImporter(isPresented: $files, allowedContentTypes: choix == .dossier ? [.folder] : choix == .photo ? [.image] : [.json, .text]) { r in
                guard case let .success(url) = r else { return }
                if choix == .dossier {
                    if Sauvegarde.remember(url) { backupFolder = Sauvegarde.folder }
                    return
                }
                let ok = url.startAccessingSecurityScopedResource()
                defer { if ok { url.stopAccessingSecurityScopedResource() } }
                if choix == .sauvegarde {
                    importer((try? Data(contentsOf: url, options: .mappedIfSafe)).flatMap { String(data: $0, encoding: .utf8) } ?? "")
                    return
                }
                if let d = try? Data(contentsOf: url), let img = UIImage(data: d) { setPhoto(img) }
            }
            .onChange(of: photo) { _, item in
                guard let item else { return }
                Task {
                    guard let d = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: d) else { return }
                    setPhoto(img)
                }
            }
        }
    }

    /// Recadre en carré 400 px et garde la photo sur le téléphone
    /// Nouvelle photo : on garde l'original, puis on choisit le cadrage dans le cercle
    private func setPhoto(_ img: UIImage) {
        let o = img.resized(maxSide: 2000)
        try? o.jpegData(compressionQuality: 0.9)?.write(to: store.photoOriginalURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        // Laisse se fermer l'appareil photo / le sélecteur avant d'ouvrir le recadrage
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { cropping = CropSource(image: o) }
    }

    private func saveName() {
        let n = Store.cleanText(name, max: 30)
        guard n != store.data.profile.name else { return }
        store.data.profile.name = n
        store.save()
    }

    private func stat(_ v: String, _ l: String) -> some View {
        VStack(spacing: 2) {
            Text(v).font(T.display(28))
            Text(l).font(.caption).foregroundStyle(T.sub).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

}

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

/// Exporter et importer une sauvegarde
struct BackupSection: View {
    let folder: URL?
    /// Résultat du dernier import
    let message: String
    let pickFolder: () -> Void
    let pickFile: () -> Void
    let importer: (String) -> Void
    @Environment(Store.self) private var store
    @State private var exportSheet = false

    var body: some View {
        Section {
            // On choisit ce qu'on exporte
            Button { exportSheet = true } label: { Label("Exporter mes données…", systemImage: "square.and.arrow.up") }
                .sheet(isPresented: $exportSheet) { ExportSheet().environment(store) }
            Button(action: pickFile) { Label("Importer un fichier…", systemImage: "square.and.arrow.down") }
                .accessibilityIdentifier("importer-fichier")
            HStack {
                Label("Sauvegarde copiée", systemImage: "doc.on.clipboard")
                Spacer()
                // Bouton d'Apple : lit le presse-papiers sans demande d'autorisation, sans rien afficher
                PasteButton(payloadType: String.self) { t in importer(t.first ?? "") }
                    .labelStyle(.titleOnly).buttonBorderShape(.capsule).tint(T.accent)
                    .accessibilityIdentifier("importer-coller")
            }
            if !message.isEmpty { Text(message).font(.footnote).foregroundStyle(T.sub).accessibilityIdentifier("importer-message") }
        } header: {
            Text("Mes données")
        } footer: {
            Text("Pour envoyer tes données vers l'app web ou un autre téléphone. Pour ne rien perdre, active plutôt la sauvegarde automatique.")
        }
        AutoBackupSection(folder: folder, pick: pickFolder)
    }
}

/// Copie automatique après chaque séance, dans un dossier choisi une fois (ex. iCloud Drive › Muscu37)
struct AutoBackupSection: View {
    let folder: URL?
    let pick: () -> Void

    var body: some View {
        Section {
            Button(action: pick) {
                LabeledContent {
                    Text(folder?.lastPathComponent ?? L("Aucun")).foregroundStyle(T.sub)
                } label: {
                    Label("Dossier des copies", systemImage: "folder.fill")
                }
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("sauvegarde-dossier")
            NavigationLink { RestoreView() } label: { Label("Restaurer une sauvegarde", systemImage: "clock.arrow.circlepath") }
                .accessibilityIdentifier("sauvegarde-restaurer")
        } header: {
            Text("Sauvegarde automatique")
        } footer: {
            Text("Après chaque séance, une copie silencieuse va dans ce dossier. Les 10 dernières sont gardées. Choisis un dossier iCloud Drive pour les retrouver même si l'app est supprimée.")
        }
    }
}

struct RestoreView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var copies: [URL] = []
    @State private var pending: URL?
    @State private var msg = ""

    var body: some View {
        List {
            if copies.isEmpty {
                Text(Sauvegarde.folder == nil ? L("Choisis d'abord le dossier des copies.") : L("Aucune copie pour l'instant."))
                    .foregroundStyle(T.sub)
            }
            ForEach(copies, id: \.self) { u in
                Button { pending = u } label: {
                    Text(Sauvegarde.date(u).map { $0.formatted(date: .complete, time: .shortened) } ?? u.lastPathComponent)
                }
            }
            if !msg.isEmpty { Text(msg).font(.footnote).foregroundStyle(T.sub) }
        }
        .navigationTitle("Restaurer")
        .onAppear { copies = Sauvegarde.list() }
        .confirmationDialog("Remplacer toutes tes données par cette copie ?", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), titleVisibility: .visible) {
            Button("Restaurer", role: .destructive) {
                if let u = pending, let f = Sauvegarde.read(u) { store.restore(f); dismiss() } else { msg = L("Copie illisible.") }
            }
        } message: {
            Text("Les séances faites depuis cette copie seront perdues.")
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
                Text("Chaque série 3/7 dure ses répétitions × ton tempo (+5 % par série) : la voix compte, le repos s'enchaîne. Le tempo s'ajuste seul d'après tes séries ; « − » et « + » le décalent de 0,5 s. L'interrupteur « Auto » du coach est la même option.")
            }

        }
        .navigationTitle("Échauffement et séance")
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
