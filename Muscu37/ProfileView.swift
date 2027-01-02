import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

/// Fichiers du Profil : UN SEUL sélecteur pour toute la fenêtre (SwiftUI en ignore un second, panne de la 2.10.1).
/// Les pages poussées demandent, la fenêtre ouvre.
@MainActor @Observable final class Fichiers {
    enum Choix { case photo, dossier, sauvegarde }
    enum Import: Equatable { case reussi(Int), rate(fichier: Bool) }
    var ouvert = false
    private(set) var choix = Choix.photo
    var dossier = Sauvegarde.folder
    var resultat: Import?

    func demander(_ c: Choix) { choix = c; ouvert = true }
    func importer(_ texte: String, fichier: Bool, _ store: Store) {
        resultat = store.importJSON(texte).map(Import.reussi) ?? .rate(fichier: fichier)
    }
}

/// Profil : photo, prénom, chiffres clés, puis tous les réglages en huit lignes
struct ProfileView: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    @Environment(\.dismiss) private var dismiss
    @State private var photo: PhotosPickerItem?
    @State private var library = false
    @State private var camera = false
    @State private var fichiers = Fichiers()
    @State private var editor = false
    @State private var cropping: CropSource?
    @State private var name = ""

    var body: some View {
        NavigationStack {
            List {
                Section { entete }.listRowBackground(Color.clear).listRowInsets(EdgeInsets()).listRowSeparator(.hidden)
                Section { chiffres }
                Section {
                    Button { editor = true } label: { LigneReglage(titre: L("Mes séances"), icone: "dumbbell", fleche: true) }
                        .accessibilityIdentifier("reglages-seances")
                    NavigationLink { SessionSettingsView() } label: { LigneReglage(titre: L("Pendant la séance"), icone: "timer") }
                        .accessibilityIdentifier("reglages-pendant")
                    NavigationLink { RappelsView() } label: { LigneReglage(titre: L("Rappels"), icone: "bell") }
                        .accessibilityIdentifier("reglages-rappels")
                    NavigationLink { AbsencesView() } label: { LigneReglage(titre: L("Vacances ou blessure"), detail: absence, icone: "beach.umbrella") }
                        .accessibilityIdentifier("absences")
                } header: { Text("Mon entraînement").sectionLabel() }
                .lignes()
                Section {
                    NavigationLink { SantePage() } label: { LigneReglage(titre: L("Santé"), icone: "heart") }
                        .accessibilityIdentifier("reglages-sante")
                    NavigationLink { DonneesPage(fichiers: fichiers) } label: { LigneReglage(titre: L("Mes données"), icone: "square.and.arrow.up") }
                        .accessibilityIdentifier("reglages-donnees")
                    NavigationLink { ApparenceView() } label: { LigneReglage(titre: L("Apparence"), icone: "face.smiling") }
                        .accessibilityIdentifier("reglages-apparence")
                    NavigationLink { AideView() } label: { LigneReglage(titre: L("Aide"), icone: "questionmark") }
                        .accessibilityIdentifier("reglages-aide")
                } header: { Text("L'appli").sectionLabel() } footer: {
                    Text("Muscu 3/7 · \(AppVersion.version)").font(.footnote).frame(maxWidth: .infinity).padding(.top, 8)
                        .accessibilityIdentifier("version-app")
                }
                .lignes()
            }
            .listSectionSpacing(8).contentMargins(.top, 0, for: .scrollContent)
            .pageReglages("Profil", ligne: 52)
            .croix { dismiss() }
            .retourGlisse()
            .onAppear { name = store.data.profile.name }
            .onDisappear { saveName() }
            .sheet(isPresented: $editor) { ProgramEditor(initialDay: P.days.first?.id ?? "lun").environment(store) }
            .fullScreenCover(item: $cropping) { c in CropView(image: c.image).environment(store) }
            .photosPicker(isPresented: $library, selection: $photo, matching: .images)
            .fullScreenCover(isPresented: $camera) { CameraPicker { setPhoto($0) }.ignoresSafeArea() }
            .onChange(of: photo) { _, item in
                guard let item else { return }
                Task {
                    guard let d = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: d) else { return }
                    setPhoto(img)
                }
            }
        }
        // Sur la pile entière : le sélecteur s'ouvre aussi depuis une page poussée
        .fileImporter(isPresented: $fichiers.ouvert, allowedContentTypes: types) { r in
            if case let .success(url) = r { recevoir(url) }
        }
    }

    private var types: [UTType] {
        switch fichiers.choix {
        case .photo: return [.image]
        case .dossier: return [.folder]
        case .sauvegarde: return [.json, .text]
        }
    }

    private func recevoir(_ url: URL) {
        if fichiers.choix == .dossier {
            if Sauvegarde.remember(url) { fichiers.dossier = Sauvegarde.folder }
            return
        }
        let ok = url.startAccessingSecurityScopedResource()
        defer { if ok { url.stopAccessingSecurityScopedResource() } }
        if fichiers.choix == .sauvegarde {
            fichiers.importer((try? Data(contentsOf: url, options: .mappedIfSafe)).flatMap { String(data: $0, encoding: .utf8) } ?? "", fichier: true, store)
            return
        }
        if let d = try? Data(contentsOf: url), let img = UIImage(data: d) { setPhoto(img) }
    }

    /// Photo (la toucher : recadrer), prénom, niveau (le toucher : les rangs)
    private var entete: some View {
        let p = store.progression
        return VStack(spacing: 4) {
            Button(action: recadrer) { Avatar(size: 72).contentShape(Circle()) }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Photo de profil"))
                .accessibilityHint(store.data.profile.hasPhoto ? Text("Recadrer la photo") : Text(""))
                .overlay(alignment: .bottomTrailing) { menuPhoto.offset(x: 14, y: 10) }
            TextField("Ton prénom", text: $name)
                .font(.callout.weight(.semibold)).foregroundStyle(T.sub)
                .multilineTextAlignment(.center)
                .submitLabel(.done)
                .onSubmit { saveName() }
                .padding(.top, 6).accessibilityIdentifier("prenom")
            Button { dismiss(); ui.tab = 1 } label: {
                VStack(spacing: 3) {
                    Text("Niveau \(p.level) · \(Ranks.get(p.rank).name)").font(.title3.weight(.heavy)).foregroundStyle(T.ink)
                    Text("\(p.levelEnd - p.xp) XP pour le niveau \(p.level + 1)").font(.subheadline).foregroundStyle(T.sub)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityIdentifier("profil-niveau")
        }
        .frame(maxWidth: .infinity)
    }

    /// À partir de la photo d'origine ; sans photo, on en choisit une
    private func recadrer() {
        guard store.data.profile.hasPhoto else { library = true; return }
        let img = UIImage(contentsOfFile: store.photoOriginalURL.path) ?? UIImage(contentsOfFile: store.photoURL.path)
        if let img { cropping = CropSource(image: img) }
    }

    private var menuPhoto: some View {
        Menu {
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button { camera = true } label: { Label("Prendre une photo", systemImage: "camera") }
            }
            Button { library = true } label: { Label("Choisir dans Photos", systemImage: "photo.on.rectangle") }
            Button { fichiers.demander(.photo) } label: { Label("Choisir un fichier", systemImage: "folder") }
            if store.data.profile.hasPhoto {
                Divider()
                Button(role: .destructive) {
                    try? FileManager.default.removeItem(at: store.photoURL)
                    store.data.profile.hasPhoto = false
                    store.save()
                } label: { Label("Retirer la photo", systemImage: "trash") }
            }
        } label: {
            Image(systemName: "camera.fill").font(.system(size: 11, weight: .medium)).foregroundStyle(T.ink)
                .frame(width: 26, height: 26).background(Circle().fill(T.card))
                .overlay(Circle().strokeBorder(T.line)).frame(width: 44, height: 44).contentShape(Circle())
        }
        .accessibilityLabel("Changer la photo de profil").accessibilityIdentifier("photo-menu")
    }

    private var chiffres: some View {
        let p = store.progression
        return HStack {
            stat(p.sessions, p.sessions == 1 ? L("séance") : L("séances"))
            stat(p.records, p.records == 1 ? "record" : "records")
            stat(store.serie.jours, L("jours de flamme"))
        }
    }

    /// Absence en cours, sinon la prochaine
    private var absence: String? {
        let today = D.string(Date())
        if let a = store.data.absences.first(where: { $0.contains(today) }) { return String(localized: "Jusqu'au \(D.label(a.end))") }
        return store.data.absences.first { $0.start > today }.map { String(localized: "Dès le \(D.label($0.start))") }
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

    private func stat(_ v: Int, _ l: String) -> some View {
        VStack(spacing: 1) {
            Text(verbatim: "\(v)").font(.title3.weight(.heavy)).foregroundStyle(T.ink)
            Text(l).font(.subheadline).foregroundStyle(T.sub).multilineTextAlignment(.center).lineLimit(1).minimumScaleFactor(0.5)
        }
        .frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }
}
