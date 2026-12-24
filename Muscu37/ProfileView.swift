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
