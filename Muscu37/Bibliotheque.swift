import SwiftUI

/// Bibliothèque d'exercices : leurs dessins, recherche, filtres et création d'un exercice.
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
                VStack(alignment: .leading, spacing: 16) {
                    filtres
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: 3), spacing: 9) {
                        ForEach(all, id: \.self) { x in tuile(x) }
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.vertical, 10)
            }
            .background(T.bg)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Button("Créer mon exercice") { creating = true }.buttonStyle(SecondaryButton())
                    .padding(.horizontal, 20).padding(.vertical, 12).background(T.bg)
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: L("Rechercher un exercice"))
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .croix { dismiss() }
            .retourGlisse()
            // Choisi une fois la fiche refermée : une question posée pendant la fermeture ne s'afficherait pas
            .sheet(isPresented: $creating, onDismiss: { if let id = cree { onPick(id); dismiss() } }) {
                NouvelExercice { cree = $0 }.environment(store)
            }
        }
    }

    private var filtres: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach([L("Tous")] + P.groups.map { $0.name } + (store.data.customEx.isEmpty ? [] : [L("Mes exercices")]), id: \.self) { g in
                    Button { group = g } label: {
                        Text(g).font(.subheadline.weight(.semibold)).foregroundStyle(group == g ? .white : T.ink)
                            .padding(.horizontal, 15).frame(minHeight: 38).background(Capsule().fill(group == g ? T.ink : T.card))
                            .contentShape(Rectangle().inset(by: -4))
                    }
                    .buttonStyle(Nu()).accessibilityAddTraits(group == g ? .isSelected : [])
                }
            }
            .padding(.horizontal, 20)
        }
    }

    /// Le dessin de l'exercice, immobile : 40 dessins qui bougent ralentiraient la page
    private func tuile(_ x: String) -> some View {
        let dessin = x == P.veloF ? "velo" : x
        return Button {
            onPick(x)
            dismiss()
        } label: {
            VStack(spacing: 6) {
                Group {
                    if ExerciseAnimation.available(dessin) { ExerciseAnimation(ex: dessin, paused: true) }
                    else { Image(systemName: P.icon(dessin)).font(.system(size: 28)).foregroundStyle(T.ink) }
                }
                .frame(height: 68).frame(maxWidth: .infinity)
                Text(Self.label(x, bikeTypes)).font(.footnote.weight(.bold)).foregroundStyle(T.ink)
                    .multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8).padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 132)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(T.card))
        }
        .buttonStyle(Nu())
    }
}

/// Créer un exercice : son nom, et s'il se fait un côté à la fois
struct NouvelExercice: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let onCree: (String) -> Void
    @State private var nom = ""
    @State private var unCote = false
    @FocusState private var ecrit: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    TextField("Nom de l'exercice", text: $nom).accessibilityIdentifier("nouvel-exercice-nom")
                        .font(.title3.weight(.semibold)).focused($ecrit).submitLabel(.done)
                        .padding(.horizontal, 18).frame(minHeight: 62).card()
                    Toggle(isOn: $unCote) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Un côté à la fois").font(.body.weight(.medium)).foregroundStyle(T.ink)
                            Text("Gauche, puis droite, à chaque série").font(.subheadline).foregroundStyle(T.sub)
                        }
                    }
                    .tint(T.accent).accessibilityIdentifier("nouvel-exercice-cote")
                    .padding(.horizontal, 18).padding(.vertical, 12).frame(minHeight: 72).card()
                    Text("Il rejoint ta bibliothèque.").font(.subheadline).foregroundStyle(T.sub).padding(.horizontal, 4)
                }
                .padding(.horizontal, 20).padding(.vertical, 10)
            }
            .background(T.bg)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                let vide = nom.trimmingCharacters(in: .whitespaces).isEmpty
                Button("Créer") {
                    guard let id = store.addCustom(nom, unCote: unCote) else { return }
                    onCree(id)
                    dismiss()
                }
                .buttonStyle(PrimaryButton()).disabled(vide).opacity(vide ? 0.4 : 1)
                .accessibilityIdentifier("nouvel-exercice-creer")
                .padding(.horizontal, 20).padding(.vertical, 12).background(T.bg)
            }
            .navigationTitle("Nouvel exercice")
            .navigationBarTitleDisplayMode(.inline)
            .formulaire(modifie: !nom.isEmpty || unCote, annuler: true)
            .onAppear { ecrit = true }
        }
    }
}
