import SwiftUI

/// Réinitialiser : on coche ce qu'on veut effacer (rien n'est coché au départ)
struct ResetSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var picked: Set<DataPart> = []
    @State private var confirm = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(DataPart.allCases) { p in PartRow(part: p, picked: $picked) }
                } footer: {
                    Text("Les données lues dans Santé ne sont jamais effacées.")
                }
                Section {
                    Button("Effacer la sélection", role: .destructive) { confirm = true }
                        .disabled(picked.isEmpty)
                        .accessibilityIdentifier("effacer-selection")
                }
            }
            .navigationTitle("Réinitialiser")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } } }
            .alert("Effacer définitivement ?", isPresented: $confirm) {
                Button("Effacer", role: .destructive) {
                    if picked.contains(.enCours) || picked.contains(.seances), CoachEngine.shared.active { CoachEngine.shared.quit() }
                    store.reset(picked)
                    Haptics.success()
                    dismiss()
                }
                Button("Annuler", role: .cancel) {}
            } message: {
                Text(picked.sorted { $0.rawValue < $1.rawValue }.map(\.title).joined(separator: ", ")
                     + "\n" + String(localized: "Exporte d'abord une sauvegarde si tu veux pouvoir revenir en arrière."))
            }
        }
    }
}

/// Exporter : on coche ce qu'on veut sauvegarder (tout est coché au départ)
struct ExportSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var picked = Set(DataPart.exportable)

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(DataPart.exportable) { p in PartRow(part: p, picked: $picked) }
                } footer: {
                    Text("La sauvegarde se réimporte dans l'app (Progrès › Sauvegarde) ou dans la version web.")
                }
                Section {
                    ShareLink(item: store.exportJSON(picked)) {
                        Label("Exporter la sélection", systemImage: "square.and.arrow.up")
                    }
                    .disabled(picked.isEmpty)
                    .accessibilityIdentifier("exporter-selection")
                }
            }
            .navigationTitle("Exporter")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Terminé") { dismiss() } } }
        }
    }
}

private struct PartRow: View {
    let part: DataPart
    @Binding var picked: Set<DataPart>
    var body: some View {
        Toggle(isOn: Binding(get: { picked.contains(part) }, set: { on in if on { picked.insert(part) } else { picked.remove(part) } })) {
            Label { Text(part.title).foregroundStyle(T.ink) } icon: { Image(systemName: part.icon).foregroundStyle(T.accent) }
        }
        .tint(T.accent)
        .accessibilityIdentifier("donnees-" + part.rawValue)
    }
}

/// Photo de profil en grand : pincer pour zoomer, toucher deux fois pour revenir
struct PhotoViewer: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var scale: CGFloat = 1
    @State private var last: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            if let img = UIImage(contentsOfFile: store.photoURL.path) {
                Image(uiImage: img).resizable().scaledToFit()
                    .scaleEffect(scale)
                    .offset(offset)
                    .gesture(
                        MagnifyGesture()
                            .onChanged { v in scale = min(max(last * v.magnification, 1), 5) }
                            .onEnded { _ in last = scale; if scale == 1 { withAnimation { offset = .zero }; lastOffset = .zero } }
                            .simultaneously(with: DragGesture()
                                .onChanged { v in
                                    if scale > 1 { offset = CGSize(width: lastOffset.width + v.translation.width, height: lastOffset.height + v.translation.height) }
                                }
                                .onEnded { v in
                                    if scale > 1 { lastOffset = offset } else if v.translation.height > 120 { dismiss() }
                                })
                    )
                    .onTapGesture(count: 2) { withAnimation(.snappy) { scale = 1; last = 1; offset = .zero; lastOffset = .zero } }
                    .accessibilityLabel("Photo de profil")
            }
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.headline.bold()).foregroundStyle(.white)
                    .frame(width: 44, height: 44).background(Circle().fill(.white.opacity(0.18)))
            }
            .padding(16)
            .accessibilityLabel("Fermer")
        }
    }
}
