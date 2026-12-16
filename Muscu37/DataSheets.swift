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
    @State private var crop: CropSource?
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
        // Recadrer : choisir ce qui apparaît dans le cercle, à partir de la photo d'origine
        .overlay(alignment: .bottom) {
            Button { crop = CropSource(image: UIImage(contentsOfFile: store.photoOriginalURL.path) ?? UIImage(contentsOfFile: store.photoURL.path) ?? UIImage()) } label: {
                Label("Recadrer", systemImage: "crop").font(.headline).foregroundStyle(.black)
                    .padding(.horizontal, 22).frame(height: 48).background(Capsule().fill(.white))
            }
            .padding(.bottom, 30)
            .accessibilityIdentifier("recadrer")
        }
        .fullScreenCover(item: $crop, onDismiss: { dismiss() }) { c in CropView(image: c.image).environment(store) }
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
