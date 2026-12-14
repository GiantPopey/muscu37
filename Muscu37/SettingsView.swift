import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("sound") private var sound = true
    @AppStorage("haptics") private var haptics = true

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
