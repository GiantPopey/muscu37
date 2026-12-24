import SwiftUI

/// Bibliothèque d'exercices avec icônes, recherche, filtres et création d'un exercice.
struct ExerciseLibrary: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let title: String
    /// Nouvelle étape : le vélo se propose en « tranquille » et « fractionné »
    var bikeTypes = false
    let onPick: (String) -> Void
    @State private var query = ""
    @State private var group = L("Tous")
    @State private var creating = false
    @State private var cree: String?

    private var all: [String] { Self.liste(group, recherche: query, velos: bikeTypes, perso: store.data.customEx.keys.sorted()) }
    /// Exercices affichés : groupe choisi, recherche, et les deux types de vélo pour une nouvelle étape
    static func liste(_ group: String, recherche: String = "", velos: Bool, perso: [String]) -> [String] {
        var ids: [String] = []
        for g in P.groups where group == L("Tous") || g.name == group { ids += g.ex }
        if group == L("Tous") || group == L("Mes exercices") { ids += perso }
        if velos, let i = ids.firstIndex(of: "velo") { ids.insert(P.veloF, at: i + 1) }
        let q = recherche.trimmingCharacters(in: .whitespaces).lowercased()
        return q.isEmpty ? ids : ids.filter { label($0, velos).lowercased().contains(q) }
    }

    private static func label(_ x: String, _ velos: Bool) -> String { velos ? P.name(x, fmt: "cardio") : P.name(x) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach([L("Tous")] + P.groups.map { $0.name } + (store.data.customEx.isEmpty ? [] : [L("Mes exercices")]), id: \.self) { g in
                                Button { group = g } label: {
                                    Text(g).font(.subheadline.bold())
                                        .padding(.horizontal, 14).padding(.vertical, 8)
                                        .background(Capsule().fill(group == g ? T.accent : T.card))
                                        .foregroundStyle(group == g ? .white : T.ink)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                        ForEach(all, id: \.self) { x in
                            Button {
                                onPick(x)
                                dismiss()
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    Image(systemName: P.icon(x)).font(.system(size: 28)).foregroundStyle(T.accent)
                                    Text(Self.label(x, bikeTypes)).font(.footnote.bold()).foregroundStyle(T.ink)
                                        .multilineTextAlignment(.leading).lineLimit(3)
                                    Spacer(minLength: 0)
                                }
                                .padding(10)
                                .frame(maxWidth: .infinity, minHeight: 108, alignment: .topLeading)
                                .card()
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Button { creating = true } label: {
                        Label("Créer mon exercice", systemImage: "plus.circle").font(.headline).frame(maxWidth: .infinity, minHeight: 48)
                    }
                    .buttonStyle(SecondaryButton())
                }
                .padding(16)
            }
            .background(T.bg)
            .searchable(text: $query, prompt: L("Rechercher un exercice"))
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } } }
            // Choisi une fois la fiche refermée : une question posée pendant la fermeture ne s'afficherait pas
            .sheet(isPresented: $creating, onDismiss: { if let id = cree { onPick(id); dismiss() } }) {
                NouvelExercice { cree = $0 }.environment(store).presentationDetents([.medium])
            }
        }
    }
}

/// Créer un exercice : son nom, et s'il se fait un côté à la fois
struct NouvelExercice: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let onCree: (String) -> Void
    @State private var nom = ""
    @State private var unCote = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nom de l'exercice", text: $nom).accessibilityIdentifier("nouvel-exercice-nom")
                    Toggle("Un côté à la fois", isOn: $unCote).tint(T.accent).accessibilityIdentifier("nouvel-exercice-cote")
                } footer: {
                    Text("Il rejoindra ta bibliothèque, avec une icône d'haltère. Un côté à la fois : le coach fait la gauche, puis la droite, à chaque série.")
                }
            }
            .navigationTitle("Nouvel exercice")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Créer") {
                        guard let id = store.addCustom(nom, unCote: unCote) else { return }
                        onCree(id)
                        dismiss()
                    }
                    .disabled(nom.trimmingCharacters(in: .whitespaces).isEmpty)
                    .accessibilityIdentifier("nouvel-exercice-creer")
                }
            }
        }
    }
}
