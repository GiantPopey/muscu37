import SwiftUI

/// Réglages : six lignes, chacune dit ce qu'on y trouve
struct SettingsPage: View {
    @Environment(Store.self) private var store
    @State private var editor = false

    var body: some View {
        List {
            Section {
                Button { editor = true } label: {
                    HStack {
                        LigneReglage(L("Mes séances"), L("Exercices, étapes, jours"), "dumbbell.fill")
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(Color(.tertiaryLabel)).accessibilityHidden(true)
                    }
                }
                .accessibilityIdentifier("reglages-seances")
                NavigationLink { SessionSettingsView() } label: { LigneReglage(L("Pendant la séance"), L("Échauffement, sons, tempo"), "timer") }
                    .accessibilityIdentifier("reglages-pendant")
                NavigationLink { RappelsView() } label: { LigneReglage(L("Rappels"), L("Séances, pesée, motivation"), "bell.fill") }
                    .accessibilityIdentifier("reglages-rappels")
                NavigationLink { AbsencesView() } label: { LigneReglage(L("Vacances ou blessure"), absence, "beach.umbrella.fill") }
                    .accessibilityIdentifier("absences")
                NavigationLink { ApparenceView() } label: { LigneReglage(L("Apparence"), L("Barres, planche des muscles"), "paintpalette.fill") }
                    .accessibilityIdentifier("reglages-apparence")
            }
            Section {
                NavigationLink { AideView() } label: { LigneReglage(L("Aide"), L("Mémo de la méthode, bouton « ? »"), "questionmark") }
                    .accessibilityIdentifier("reglages-aide")
            } footer: {
                Text("Muscu 3/7 · \(AppVersion.version)").frame(maxWidth: .infinity).padding(.top, 8)
                    .accessibilityIdentifier("version-app")
            }
        }
        .navigationTitle("Réglages")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $editor) { ProgramEditor(initialDay: P.days.first?.id ?? "lun").environment(store) }
    }

    /// Période en cours, sinon la prochaine
    private var absence: String {
        let today = D.string(Date())
        if let a = store.data.absences.first(where: { $0.contains(today) }) { return String(localized: "Jusqu'au \(D.label(a.end))") }
        if let a = store.data.absences.first(where: { $0.start > today }) { return String(localized: "Dès le \(D.label(a.start))") }
        return L("Mettre la flamme en pause")
    }
}

/// Pastille rose, nom du réglage et ce qu'on y trouve
struct LigneReglage: View {
    let titre: String, detail: String, icone: String
    init(_ titre: String, _ detail: String, _ icone: String) { self.titre = titre; self.detail = detail; self.icone = icone }
    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: icone).font(.body.weight(.semibold)).foregroundStyle(T.accent)
                .frame(width: 38, height: 38).background(Circle().fill(T.accentSoft)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(titre).font(.body.weight(.semibold)).foregroundStyle(T.ink)
                Text(detail).font(.footnote).foregroundStyle(T.sub)
            }
        }
        .padding(.vertical, 3)
    }
}

/// Petit « i » : l'explication s'ouvre quand on le touche, au lieu d'occuper la page
struct Info: View {
    let nom: LocalizedStringKey, texte: LocalizedStringKey
    @State private var ouvert = false
    init(_ nom: LocalizedStringKey, _ texte: LocalizedStringKey) { self.nom = nom; self.texte = texte }
    var body: some View {
        Button { ouvert = true } label: { Image(systemName: "info.circle").foregroundStyle(T.sub).frame(width: 32, height: 32).contentShape(Rectangle().inset(by: -6)) }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("Explication") + Text(verbatim: ", ") + Text(nom))
            .popover(isPresented: $ouvert) {
                Text(texte).font(.subheadline).padding(16).frame(width: 300, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true).presentationCompactAdaptation(.popover)
            }
    }
}

struct ApparenceView: View {
    @Environment(Store.self) private var store
    var body: some View {
        List {
            NavigationLink { SkinsView() } label: { LabeledContent("Barres à débloquer", value: Skins.get(store.data.skin).name) }
            Picker("Planche des muscles", selection: Binding(get: { store.data.profile.sex ?? "h" }, set: {
                store.data.profile.sex = $0
                store.save()
            })) {
                Text("Homme").tag("h")
                Text("Femme").tag("f")
            }
        }
        .navigationTitle("Apparence")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct AideView: View {
    @AppStorage("memoVisible") private var memoVisible = true
    @State private var memo = false
    @Environment(UIState.self) private var ui
    @Environment(Store.self) private var store
    var body: some View {
        List {
            Button("Mémo de la méthode") { memo = true }.accessibilityIdentifier("aide-memo")
            Button {
                ui.showProfile = false
                // La feuille se ferme d'abord : l'essai s'affiche sur toute la page
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { Essai.shared.lancer() }
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Essai guidé")
                    Text(store.openSession() == nil ? L("2 minutes, rien n'est enregistré") : L("Termine d'abord ta séance en cours")).font(.caption).foregroundStyle(T.sub)
                }
            }
            .disabled(store.openSession() != nil)
            .accessibilityIdentifier("aide-essai")
            // Bulle « ? » masquée en la glissant sur la croix : on la fait revenir ici
            Toggle("Bouton d'aide", isOn: $memoVisible).tint(T.accent).accessibilityIdentifier("bouton-aide")
        }
        .navigationTitle("Aide")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $memo) { MemoView() }
    }
}
