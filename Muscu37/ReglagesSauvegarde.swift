import SwiftUI
import UniformTypeIdentifiers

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
