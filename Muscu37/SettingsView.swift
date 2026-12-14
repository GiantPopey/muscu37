import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("sound") private var sound = true
    @AppStorage("haptics") private var haptics = true
    @AppStorage("sante") private var sante = false
    @Environment(Store.self) private var store
    @State private var santeMsg = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NavigationLink {
                        RappelsView()
                    } label: {
                        Label("Rappels de séance et de pesée", systemImage: "bell.badge")
                    }
                }
                Section {
                    Toggle("Connecter à Santé", isOn: $sante)
                        .onChange(of: sante) { _, on in
                            guard on else { santeMsg = ""; return }
                            Task {
                                if await Sante.shared.requestAccess() {
                                    await Sante.shared.syncWeights(into: store)
                                    santeMsg = "Connecté. Les accès se règlent dans Santé › Partage › Apps › Muscu 3/7."
                                } else {
                                    sante = false
                                    santeMsg = "Santé n'est pas disponible pour cette installation de l'app."
                                }
                            }
                        }
                    if !santeMsg.isEmpty {
                        Text(santeMsg).font(.footnote).foregroundColor(.secondary)
                    }
                } header: {
                    Text("Santé (Apple)")
                } footer: {
                    Text("Importe tes pesées (ex. Feelfit), affiche tes apports du jour (ex. CalAI) et enregistre chaque séance comme entraînement « Musculation », visible dans Forme et dans Strava si Strava est relié à Santé. Rien ne quitte ton téléphone.")
                }
                Section {
                    Toggle("Son", isOn: $sound)
                    Toggle("Vibrations", isOn: $haptics)
                    Button("Tester le son") { Beeper.shared.play(force: true) }
                } footer: {
                    Text("Le bip baisse ta musique (Spotify, Apple Music…) une demi-seconde, puis elle reprend normalement. Son coupé : les notifications de fin de repos arrivent aussi sans son.")
                }
                Section {
                    Text("La musique continue pendant la séance. Pour changer de morceau sans quitter l'app, utilise le Centre de contrôle ou l'écran verrouillé.")
                        .font(.footnote).foregroundColor(.secondary)
                } header: {
                    Text("Musique")
                }
            }
            .navigationTitle("Réglages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } }
            }
        }
    }
}
