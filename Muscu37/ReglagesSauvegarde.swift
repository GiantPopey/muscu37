import SwiftUI

extension Sauvegarde {
    private static func jour(_ d: Date) -> String { d.formatted(.dateTime.weekday(.wide).day().month(.wide)) }
    private static func heure(_ d: Date) -> String { d.formatted(date: .omitted, time: .shortened) }

    /// « Aujourd'hui, 5:42 » ou « Mardi 29 décembre, 21:03 »
    static func moment(_ d: Date, now: Date = Date()) -> String {
        if Calendar.current.isDate(d, inSameDayAs: now) { return String(localized: "Aujourd'hui, \(heure(d))") }
        let j = jour(d)
        return j.prefix(1).uppercased() + j.dropFirst() + ", " + heure(d)
    }
    static func derniere(_ d: Date, now: Date = Date()) -> String {
        Calendar.current.isDate(d, inSameDayAs: now) ? String(localized: "Dernière copie aujourd'hui, \(heure(d))") : String(localized: "Dernière copie \(d.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))), \(heure(d))")
    }
    /// Séance qui a donné la copie : celle du journal finie juste avant. Aucune copie n'est ouverte ; dans le doute, rien.
    static func seance(_ d: Date, _ logs: [LogItem]) -> String? {
        let l = logs.last { l in l.end.map { (-60...900).contains(d.timeIntervalSince($0)) } ?? false }
        return l.map { P.day($0.day).titleL }
    }
}

/// Mes données : copies automatiques, fichiers, effacement
struct DonneesPage: View {
    let fichiers: Fichiers
    @Environment(Store.self) private var store
    @State private var copies: [URL] = []
    @State private var exportSheet = false
    @State private var resetSheet = false

    var body: some View {
        List {
            Section {
                NavigationLink { AutoBackupPage(fichiers: fichiers) } label: {
                    LigneReglage(titre: L("Sauvegarde automatique"), detail: derniere, icone: "clock")
                }
                .accessibilityIdentifier("sauvegarde-auto")
                NavigationLink { RestoreView() } label: { LigneReglage(titre: L("Restaurer une sauvegarde"), detail: gardees, icone: "arrow.counterclockwise") }
                    .accessibilityIdentifier("sauvegarde-restaurer")
            } header: { Text("Sauvegarde").sectionLabel() }
            .lignes()
            Section {
                // On choisit ce qu'on exporte
                Button { exportSheet = true } label: { LigneReglage(titre: L("Exporter mes données"), icone: "square.and.arrow.up", fleche: true) }
                    .accessibilityIdentifier("exporter")
                Button { fichiers.demander(.sauvegarde) } label: { LigneReglage(titre: L("Importer un fichier"), icone: "square.and.arrow.down", fleche: true) }
                    .accessibilityIdentifier("importer-fichier")
                HStack {
                    LigneReglage(titre: L("Sauvegarde copiée"), icone: "clipboard")
                    Spacer(minLength: 4)
                    // Bouton d'Apple : lit le presse-papiers sans demande d'autorisation, sans rien afficher
                    PasteButton(payloadType: String.self) { t in fichiers.importer(t.first ?? "", fichier: false, store) }
                        .labelStyle(.titleOnly).buttonBorderShape(.capsule).tint(T.ink)
                        .accessibilityIdentifier("importer-coller")
                }
            } header: { Text("Fichiers").sectionLabel() }
            .lignes()
            if let r = fichiers.resultat { resultat(r) }
            Section {
                Button { resetSheet = true } label: {
                    HStack { Text("Réinitialiser des données").foregroundStyle(T.accent); Spacer(); Fleche() }.contentShape(Rectangle())
                }
                .accessibilityIdentifier("reinitialiser")
            }
        }
        .pageReglages("Mes données", ligne: 56)
        .task(id: fichiers.dossier) { copies = await Task.detached { Sauvegarde.list() }.value }
        .sheet(isPresented: $exportSheet) { ExportSheet().environment(store) }
        .sheet(isPresented: $resetSheet) { ResetSheet().environment(store) }
    }

    private var derniere: String {
        if fichiers.dossier == nil { return L("Choisis un dossier") }
        return copies.first.flatMap(Sauvegarde.date).map { Sauvegarde.derniere($0) } ?? L("Aucune copie pour l'instant")
    }
    private var gardees: String {
        copies.isEmpty ? L("Aucune copie pour l'instant") : copies.count == 1 ? L("1 copie gardée") : String(localized: "\(copies.count) copies gardées")
    }

    @ViewBuilder private func resultat(_ r: Fichiers.Import) -> some View {
        switch r {
        case .reussi(let n):
            Section {
                bilan(.fait, n == 1 ? L("1 séance importée") : String(localized: "\(n) séances importées"), nil)
            } header: { Text("Import réussi").sectionLabel() }
        case .rate(let fichier):
            Section {
                bilan(.non, fichier ? L("Ce fichier n'est pas une sauvegarde") : L("Ce texte n'est pas une sauvegarde"),
                      fichier ? L("Choisis un fichier exporté par l'appli.") : L("Copie tout le fichier et réessaie."))
            } header: { Text("Import raté").sectionLabel() }
        }
    }
    private func bilan(_ e: RondEtat.Etat, _ titre: String, _ detail: String?) -> some View {
        HStack(spacing: 13) { RondEtat(etat: e); LigneReglage(titre: titre, detail: detail) }
            .accessibilityElement(children: .combine).accessibilityIdentifier("importer-message")
    }
}

/// Copie automatique après chaque séance, dans un dossier choisi une fois (ex. iCloud Drive › Muscu37)
struct AutoBackupPage: View {
    let fichiers: Fichiers
    @State private var copie: Date?

    var body: some View {
        List {
            Section {
                if let d = fichiers.dossier {
                    HStack(spacing: 13) {
                        RondEtat(etat: .fait)
                        LigneReglage(titre: nom(d), detail: copie.map { Sauvegarde.derniere($0) } ?? L("Première copie après ta prochaine séance"))
                        Spacer(minLength: 4)
                        Button("Changer") { fichiers.demander(.dossier) }
                            .buttonStyle(.borderless).fontWeight(.bold).tint(T.ink).accessibilityIdentifier("sauvegarde-dossier")
                    }
                } else {
                    CarteAction(titre: L("Rien n'est encore sauvegardé"), texte: L("Choisis un dossier iCloud Drive : tes données survivent même sans l'appli."),
                                bouton: L("Choisir un dossier"), id: "sauvegarde-dossier") { fichiers.demander(.dossier) }
                }
            } header: {
                HStack {
                    Text(fichiers.dossier == nil ? "Pas de dossier" : "Dossier").sectionLabel()
                    Spacer()
                    Info("Dossier", "Dans iCloud Drive, tu retrouves tes copies même si l'appli est supprimée.")
                }
            } footer: {
                Text("Une copie est faite après chaque séance. Les 10 dernières sont gardées.").font(.subheadline).foregroundStyle(T.sub).padding(.top, 6)
            }
        }
        .pageReglages("Sauvegarde automatique", ligne: 72)
        .task(id: fichiers.dossier) { copie = await Task.detached { Sauvegarde.list().first.flatMap(Sauvegarde.date) }.value }
    }

    private func nom(_ u: URL) -> String { (u.path.contains("com~apple~CloudDocs") ? "iCloud Drive, " : "") + u.lastPathComponent }
}

struct RestoreView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var copies: [URL]?
    @State private var pending: URL?
    @State private var msg = ""

    var body: some View {
        List {
            if let copies {
                Section {
                    if copies.isEmpty {
                        LigneReglage(titre: Sauvegarde.folder == nil ? L("Choisis d'abord le dossier des copies") : L("Aucune copie pour l'instant"),
                                     detail: L("Ensuite, une copie est faite après chaque séance."))
                    }
                    ForEach(copies, id: \.self) { u in
                        let d = Sauvegarde.date(u)
                        Button { pending = u } label: {
                            LigneReglage(titre: d.map { Sauvegarde.moment($0) } ?? u.lastPathComponent,
                                         detail: d.flatMap { Sauvegarde.seance($0, store.data.logs) }.map { String(localized: "Après \($0)") }, fleche: true)
                        }
                    }
                } header: { Text("Tes copies").sectionLabel() }
                .lignes()
            }
            if !msg.isEmpty { Text(msg).font(.callout).foregroundStyle(T.sub) }
        }
        .pageReglages("Restaurer", ligne: 66)
        .task { copies = await Task.detached { Sauvegarde.list() }.value }
        .confirmationDialog("Remplacer toutes tes données par cette copie ?", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), titleVisibility: .visible) {
            Button("Restaurer", role: .destructive) {
                if let u = pending, let f = Sauvegarde.read(u) { store.restore(f); dismiss() } else { msg = L("Copie illisible.") }
            }
        } message: {
            Text("Les séances faites depuis cette copie seront perdues.")
        }
    }
}
