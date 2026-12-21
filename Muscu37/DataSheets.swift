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
                Section {
                    NavigationLink { TempoExercicesView() } label: {
                        Label { Text("Tempo d'un exercice").foregroundStyle(T.ink) } icon: { Image(systemName: "metronome.fill").foregroundStyle(T.accent) }
                    }
                    .accessibilityIdentifier("tempo-exercice")
                } footer: {
                    Text("Remet un seul exercice à son tempo de départ ; le reste ne change pas.")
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
                    Text("La sauvegarde se réimporte dans l'app (Profil › Mes données) ou dans la version web.")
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
            Label {
                VStack(alignment: .leading, spacing: 1) {
                    Text(part.title).foregroundStyle(T.ink)
                    if let d = part.detail { Text(d).font(.footnote).foregroundStyle(.secondary) }
                }
            } icon: { Image(systemName: part.icon).foregroundStyle(T.accent) }
        }
        .tint(T.accent)
        .accessibilityIdentifier("donnees-" + part.rawValue)
    }
}

/// Réinitialiser › Tempo d'un exercice : les exercices déjà mesurés en 3/7, chacun remis à zéro après confirmation
struct TempoExercicesView: View {
    @State private var e = Tempo.echantillons()
    @State private var choisi: String?

    var body: some View {
        let xs = e.keys.sorted { P.name($0).localizedCompare(P.name($1)) == .orderedAscending }
        List {
            Section {
                ForEach(xs, id: \.self) { x in
                    Button { choisi = x } label: {
                        LabeledContent(P.name(x), value: String(localized: "\(nf(Tempo.secondes(x, e, ajuste: 0))) s/rép."))
                            .foregroundStyle(T.ink)
                    }
                    .accessibilityIdentifier("tempo-\(x)")
                }
            } footer: {
                Text(xs.isEmpty ? String(localized: "Aucun exercice mesuré pour l'instant : le tempo s'apprend pendant les séries automatiques en 3/7.")
                     : String(localized: "Touche un exercice pour remettre son tempo à zéro : il repart du tempo de sa partie du corps (haut, bas ou abdos), puis réapprend avec tes séries."))
            }
        }
        .navigationTitle("Tempo d'un exercice")
        .navigationBarTitleDisplayMode(.inline)
        .alert(String(localized: "Réinitialiser le tempo de \(P.name(choisi ?? xs.first ?? P.veloF)) ?"),
               isPresented: Binding(get: { choisi != nil }, set: { if !$0 { choisi = nil } })) {
            Button("Réinitialiser", role: .destructive) {
                if let x = choisi { Tempo.reinitialiser(x); e = Tempo.echantillons() }
                choisi = nil
            }
            Button("Annuler", role: .cancel) { choisi = nil }
        } message: {
            Text(String(localized: "Il repart de \(nf(Tempo.depart(choisi ?? P.veloF, e))) s par répétition. Les autres exercices ne changent pas."))
        }
    }
}

struct CropSource: Identifiable {
    let id = UUID()
    let image: UIImage
}

/// Recadrage de la photo de profil : déplacer et pincer pour placer le visage dans le cercle
struct CropView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let image: UIImage
    @State private var scale: CGFloat = 1
    @State private var last: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.width, geo.size.height) - 48
            // Taille de base : l'image couvre tout le cercle
            let base = d / max(1, min(image.size.width, image.size.height))
            ZStack {
                Color.black.ignoresSafeArea()
                Image(uiImage: image)
                    .resizable()
                    .frame(width: image.size.width * base * scale, height: image.size.height * base * scale)
                    .offset(offset)
                // Voile autour du cercle
                Rectangle().fill(.black.opacity(0.6))
                    .mask {
                        Rectangle().overlay(Circle().frame(width: d, height: d).blendMode(.destinationOut))
                            .compositingGroup()
                    }
                    .allowsHitTesting(false)
                Circle().strokeBorder(.white.opacity(0.9), lineWidth: 2).frame(width: d, height: d).allowsHitTesting(false)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(
                MagnifyGesture()
                    .onChanged { v in scale = min(max(last * v.magnification, 1), 6) }
                    .onEnded { _ in last = scale; offset = clamp(offset, d: d, base: base); lastOffset = offset }
                    .simultaneously(with: DragGesture()
                        .onChanged { v in offset = CGSize(width: lastOffset.width + v.translation.width, height: lastOffset.height + v.translation.height) }
                        .onEnded { _ in withAnimation(.snappy) { offset = clamp(offset, d: d, base: base) }; lastOffset = offset })
            )
            .overlay(alignment: .bottom) {
                HStack {
                    Button("Annuler") { dismiss() }.foregroundStyle(.white)
                    Spacer()
                    Button("Choisir") { save(d: d, base: base) }.font(.headline).foregroundStyle(.white)
                        .accessibilityIdentifier("choisir-cadrage")
                }
                .padding(.horizontal, 28).padding(.bottom, 24)
            }
            .overlay(alignment: .top) {
                Text("Place ton visage dans le cercle").font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
                    .padding(.top, 20)
            }
        }
    }

    /// L'image doit toujours couvrir le cercle
    private func clamp(_ o: CGSize, d: CGFloat, base: CGFloat) -> CGSize {
        let w = image.size.width * base * scale, h = image.size.height * base * scale
        let mx = max(0, (w - d) / 2), my = max(0, (h - d) / 2)
        return CGSize(width: min(max(o.width, -mx), mx), height: min(max(o.height, -my), my))
    }

    /// Enregistre exactement ce qui est dans le cercle (carré de 400 px)
    private func save(d: CGFloat, base: CGFloat) {
        let k = base * scale                       // points écran par pixel d'image
        let o = clamp(offset, d: d, base: base)
        // Coin haut-gauche du cercle, en pixels de l'image
        let cx = image.size.width / 2 - (d / 2 + o.width) / k
        let cy = image.size.height / 2 - (d / 2 + o.height) / k
        let side = d / k
        let r = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 400))
        let out = r.jpegData(withCompressionQuality: 0.85) { _ in
            let s = 400 / side
            image.draw(in: CGRect(x: -cx * s, y: -cy * s, width: image.size.width * s, height: image.size.height * s))
        }
        try? out.write(to: store.photoURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        store.data.profile.hasPhoto = true
        store.save()
        Haptics.success()
        dismiss()
    }
}

extension UIImage {
    /// Réduit une grande photo (et remet l'orientation à l'endroit)
    func resized(maxSide: CGFloat) -> UIImage {
        let k = min(1, maxSide / max(size.width, size.height))
        let sz = CGSize(width: (size.width * k).rounded(), height: (size.height * k).rounded())
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        return UIGraphicsImageRenderer(size: sz, format: f).image { _ in draw(in: CGRect(origin: .zero, size: sz)) }
    }
}
