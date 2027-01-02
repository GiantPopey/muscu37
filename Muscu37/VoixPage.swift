import SwiftUI

/// Profil › Pendant la séance › Voix du coach (planche 69) : qui parle, ce qu'elle dit, sur quel ton
struct VoixPage: View {
    @AppStorage("voixCoach") private var voix = Voix.chloe.rawValue
    @AppStorage("voixEncouragements") private var encourage = true
    /// Même option que « Séries automatiques » et l'interrupteur « Auto » du coach
    @AppStorage("auto37") private var auto37 = false
    @AppStorage("relTone") private var ton = "taquin"
    @AppStorage("sound") private var son = true
    @State private var proposer = false

    var body: some View {
        List {
            // Son coupé : la voix l'est aussi, et se rallume ici
            if !son {
                Section {
                    Toggle(isOn: $son) { LigneReglage(titre: L("Son"), detail: L("Coupé : la voix ne dit rien.")) }.accessibilityIdentifier("voix-son")
                }
            }
            Section {
                ForEach(Voix.allCases) { ligne($0) }
            } header: { Text("Qui te parle").sectionLabel() }
            .listSectionSpacing(22)
            Section {
                Toggle(isOn: $auto37) { LigneReglage(titre: L("Compter mes répétitions"), detail: L("En 3/7, elle lance et finit tes séries.")) }
                    .onChange(of: auto37) { CoachEngine.shared.autoChanged() }
                    .accessibilityIdentifier("voix-compte").listRowInsets(marges(haut: true))
                Toggle(isOn: $encourage) { LigneReglage(titre: L("Encouragements"), detail: L("Au début et à la fin d'une étape, et parfois entre deux séries.")) }
                    .disabled(voix == Voix.aucune.rawValue)
                    .accessibilityIdentifier("voix-encouragements").listRowInsets(marges(bas: true))
            } header: { Text("Ce qu'elle dit").sectionLabel() }
            .listSectionSpacing(22)
            Section {
                Picker("Ton", selection: $ton) {
                    Text("Gentil").tag("gentil")
                    Text("Taquin").tag("taquin")
                    Text("Sévère").tag("coach")
                }
                .pickerStyle(.segmented).controlSize(.large).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                .accessibilityIdentifier("voix-ton")
            } header: { Text("Ton").sectionLabel() } footer: {
                Text("Tes messages de motivation prennent le même ton.").font(.subheadline).foregroundStyle(T.sub)
            }
        }
        .pageReglages("Voix du coach", ligne: 42)
        .onDisappear { SoundKit.shared.taire() }
        .alert("Compter tes répétitions ?", isPresented: $proposer) {
            Button("Allumer") { auto37 = true }
            Button("Pas maintenant", role: .cancel) {}
        } message: {
            Text("En 3/7, la voix compte à ton rythme, puis le repos part tout seul.")
        }
    }

    /// Carte aux bords plus larges : la première et la dernière ligne respirent
    private func marges(haut: Bool = false, bas: Bool = false) -> EdgeInsets { EdgeInsets(top: haut ? 24 : 10, leading: 18, bottom: bas ? 22 : 10, trailing: 18) }

    private func ligne(_ v: Voix) -> some View {
        let choisie = voix == v.rawValue
        return HStack(spacing: 12) {
            if v == .aucune { rond("nosign").accessibilityHidden(true) } else {
                Button { VoixCoach.essayer(v, ton: ton) } label: { rond("play.fill").contentShape(Rectangle().inset(by: -6)) }
                    .accessibilityLabel(Text("Écouter \(v.nom)")).accessibilityIdentifier("voix-ecouter-\(v.rawValue)")
            }
            Button { choisir(v) } label: {
                HStack {
                    LigneReglage(titre: v.nom, detail: v.detail)
                    Spacer(minLength: 4)
                    Image(systemName: choisie ? "checkmark.circle.fill" : "circle").font(.system(size: 26, weight: choisie ? .regular : .light))
                        .foregroundStyle(choisie ? T.accent : Color(hex: 0xC9C9C6))
                }
                .contentShape(Rectangle())
            }
            .accessibilityLabel(Text(verbatim: v.nom + ", " + v.detail)).accessibilityAddTraits(choisie ? .isSelected : [])
            .accessibilityIdentifier("voix-\(v.rawValue)")
        }
        // Deux boutons sur une ligne : chacun garde le sien
        .buttonStyle(.plain)
        .listRowInsets(marges(haut: v == .chloe, bas: v == .aucune))
        .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
    }

    private func rond(_ icone: String) -> some View {
        Image(systemName: icone).font(.system(size: icone == "nosign" ? 15 : 11, weight: .medium)).foregroundStyle(T.accent)
            .frame(width: 36, height: 36).background(Circle().fill(T.accentSoft))
    }

    private func choisir(_ v: Voix) {
        Haptics.tap()
        SoundKit.shared.taire()
        voix = v.rawValue
        if v != .aucune, !auto37 { proposer = true }
    }
}
