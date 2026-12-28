import SwiftUI

struct Avatar: View {
    @Environment(Store.self) private var store
    var size: CGFloat
    var body: some View {
        Group {
            if store.data.profile.hasPhoto, let img = UIImage(contentsOfFile: store.photoURL.path) {
                Image(uiImage: img).resizable().scaledToFill()
            } else {
                // Pas de photo : silhouette neutre
                Image(systemName: "person.fill")
                    .font(.system(size: size * 0.52, weight: .regular))
                    .foregroundStyle(Color(hex: 0xA9A9AE))
                    .offset(y: size * 0.1)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(hex: 0xDEDEDA))
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}

/// Avatar avec le niveau : anneau d'XP aux couleurs du rang et pastille du niveau
struct LevelAvatar: View {
    @Environment(Store.self) private var store
    var size: CGFloat
    /// Toucher le chiffre du niveau (mène aux rangs) ; nil : la pastille n'est pas un bouton
    var onLevel: (() -> Void)? = nil
    /// false : la pastille est posée à part (bouton séparé)
    var badge = true
    @State private var shown: Double = 0

    var body: some View {
        let p = store.progression
        let r = Ranks.get(p.rank)
        let ring = max(3, size * 0.08)
        ZStack {
            Circle().stroke(T.line, lineWidth: ring)
            Circle().trim(from: 0, to: shown)
                .stroke(AngularGradient(colors: [r.ring.0, r.ring.1, r.ring.0], center: .center),
                        style: StrokeStyle(lineWidth: ring, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Avatar(size: size - ring * 2 - 4)
        }
        .frame(width: size, height: size)
        // Pastille du niveau posée par-dessus (overlay) : elle ne change ni la taille ni la zone de toucher de la photo
        .overlay(alignment: .bottomTrailing) {
            if badge { LevelBadge(size: size, action: onLevel).offset(x: size * 0.08, y: size * 0.06) }
        }
        .onAppear { withAnimation(.easeOut(duration: 0.8)) { shown = max(0.02, p.levelProgress) } }
        .onChange(of: p.xp) { _, _ in withAnimation(.easeOut(duration: 0.8)) { shown = max(0.02, store.progression.levelProgress) } }
    }
}

/// Chiffre du niveau ; avec une action, c'est un vrai bouton (mène aux rangs)
struct LevelBadge: View {
    @Environment(Store.self) private var store
    var size: CGFloat
    var action: (() -> Void)?
    @State private var pop = false

    var body: some View {
        let p = store.progression
        let r = Ranks.get(p.rank)
        let label = Text("\(p.level)")
            .font(.system(size: max(10, size * 0.24), weight: .heavy).monospacedDigit())
            .foregroundStyle(.white)
            .padding(.horizontal, size * 0.08)
            .frame(minWidth: size * 0.42, minHeight: size * 0.38)
            .fixedSize()
            .background(Capsule().fill(LinearGradient(colors: [r.ring.0, r.ring.1], startPoint: .top, endPoint: .bottom)))
            .overlay(Capsule().strokeBorder(.white, lineWidth: max(1.5, size * 0.04)))
            .scaleEffect(pop ? 1.25 : 1)
            .onChange(of: p.level) { _, _ in
                withAnimation(.spring(response: 0.3, dampingFraction: 0.4)) { pop = true }
                withAnimation(.spring().delay(0.35)) { pop = false }
            }
        if let action {
            Button(action: action) { label.contentShape(Capsule()) }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Niveau \(p.level), \(r.name). Voir les rangs"))
                .accessibilityIdentifier("niveau")
        } else {
            label.accessibilityLabel(Text("Niveau \(p.level)"))
        }
    }
}

/// Photo de profil en haut de chaque onglet : la photo ouvre le profil, le chiffre du niveau mène aux rangs.
/// Deux vrais boutons séparés (la photo, puis la pastille par-dessus) : pas de gestes imbriqués
struct ProfileHeaderButton: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    var size: CGFloat = 46
    var body: some View {
        Button { ui.showProfile = true } label: { LevelAvatar(size: size, badge: false).contentShape(Circle()) }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Profil"))
            .accessibilityIdentifier("Profil")
            .overlay(alignment: .bottomTrailing) {
                LevelBadge(size: size) { ui.tab = 1 }.offset(x: size * 0.08, y: size * 0.06)
            }
            // Série : badge blanc en haut à droite de la photo (bouton séparé, jamais imbriqué dans celui de la photo)
            .overlay(alignment: .topTrailing) {
                SeriePastille(size: size).offset(x: size * 0.18 + 6, y: -size * 0.1 - 6)
            }
    }
}

/// En-tête figé des trois onglets, façon App Store : petite ligne au-dessus, grand titre, photo de profil.
/// La page défile dessous, à peine floutée pour ne pas gêner la lecture.
struct PageHeader: View {
    @Environment(UIState.self) private var ui
    @AppStorage("memoVisible") private var memoVisible = true
    let title: LocalizedStringKey
    var over: String?
    var help = false
    /// Toucher la petite ligne (« Semaine B » : passer en semaine A)
    var onOver: (() -> Void)?
    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                if let over {
                    // Même hauteur tous les jours : « Dimanche 27 déc. » rétrécit pour tenir, et toute la page remontait d'un tiers de point
                    let ligne = ZStack(alignment: .leading) {
                        Text(verbatim: "A").sectionLabel().hidden()
                        Text(over).sectionLabel().lineLimit(1).minimumScaleFactor(0.7)
                    }
                    if let onOver {
                        Button(action: onOver) {
                            HStack(spacing: 5) { ligne; Image(systemName: "arrow.left.arrow.right").font(.system(size: 9, weight: .heavy)).foregroundStyle(T.sub) }
                                .contentShape(Rectangle().inset(by: -8))
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Inverse les semaines A et B")
                        .accessibilityIdentifier("semaine")
                    } else { ligne }
                }
                Text(title).font(.largeTitle.weight(.heavy)).foregroundStyle(T.ink)
                    .lineLimit(1).minimumScaleFactor(0.75)
            }
            Spacer()
            // Mémo de la méthode : un petit « ? » dans l'en-tête (ne cache plus rien de la page)
            if help && memoVisible {
                Button { ui.showMemo = true } label: {
                    Image(systemName: "questionmark").font(.system(size: 18, weight: .heavy)).foregroundStyle(T.accent)
                        .frame(width: 40, height: 40).background(Circle().fill(Color(hex: 0xE8E8E6)))
                        .frame(width: 44, height: 44).contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Mémo de la méthode")
                .accessibilityIdentifier("aide")
            }
            ProfileHeaderButton(size: 56)
        }
        .padding(.top, 8)
        .padding(.horizontal, 16).padding(.bottom, 10)
        .background {
            Rectangle().fill(.ultraThinMaterial)
                .overlay(T.bg.opacity(0.55))
                .ignoresSafeArea(edges: .top)
        }
    }
}

extension View {
    /// Pose l'en-tête figé en haut de la page et cache la barre de navigation
    func pageHeader(title: LocalizedStringKey, over: String? = nil, help: Bool = false, onOver: (() -> Void)? = nil) -> some View {
        safeAreaInset(edge: .top, spacing: 0) { PageHeader(title: title, over: over, help: help, onOver: onOver) }
            .toolbar(.hidden, for: .navigationBar)
    }

    /// Une autre séance est en cours : l'enregistrer ou l'abandonner avant d'en lancer une autre
    func conflictDialog(ui: UIState, store: Store) -> some View {
        confirmationDialog(String(localized: "\(P.day(ui.conflict?.openDay ?? "").titleL) est en cours"), isPresented: Binding(get: { ui.conflict != nil }, set: { if !$0 { ui.conflict = nil } }),
                           titleVisibility: .visible, presenting: ui.conflict) { c in
            Button("L'enregistrer") { resolveConflict(c, save: true, store: store) }
            Button("L'abandonner (restaurable 24 h)", role: .destructive) { resolveConflict(c, save: false, store: store) }
            Button("Annuler", role: .cancel) {}
        } message: { c in
            Text("Que veux-tu en faire avant de démarrer \(P.day(c.day).titleL) ?")
        }
    }

    /// Une autre étape est commencée : ses séries sont gardées, on y revient où on l'a laissée
    func changementDialog(ui: UIState, store: Store) -> some View {
        alert(String(localized: "Étape \((ui.changement?.depuis ?? 0) + 1) commencée"), isPresented: Binding(get: { ui.changement != nil }, set: { if !$0 { ui.changement = nil } }),
              presenting: ui.changement) { c in
            Button("Passer à l'étape \(c.vers.block + 1)") {
                ui.changement = nil
                launchCoach(store: store, ui: ui, day: P.day(c.vers.day), week: c.vers.week, block: c.vers.block, accord: true)
            }
            Button("Rester sur l'étape \(c.depuis + 1)", role: .cancel) {}
        } message: { c in
            let blocks = P.day(c.vers.day).blocks(c.vers.week)
            if store.draft(c.vers.day, c.vers.week).avant?.block == c.depuis { Text("Tu la refaisais : son ancien résultat revient.") }
            else if c.depuis < blocks.count, blocks[c.depuis].kind != .cardio {
                let b = blocks[c.depuis], d = store.draft(c.vers.day, c.vers.week)
                let total = store.avancement(b, P.fmt(b, upper: P.day(c.vers.day).upper, week: c.vers.week), block: c.depuis, d).total
                if c.faites == 1 { Text("1 série faite sur \(total). Elle est gardée, tu reprendras à la suivante.") }
                else { Text("\(c.faites) séries faites sur \(total). Elles sont gardées, tu reprendras à la suivante.") }
            } else { Text("Tes minutes sont gardées.") }
        }
    }

    /// Fiche profil présentée par l'onglet affiché (une présentation par onglet)
    func profileSheet(tab: Int, ui: UIState, store: Store) -> some View {
        sheet(isPresented: Binding(get: { ui.showProfile && ui.tab == tab }, set: { if !$0 { ui.showProfile = false } })) {
            ProfileView().environment(store).environment(ui)
        }
    }
}

/// Appareil photo pour la photo de profil
struct CameraPicker: UIViewControllerRepresentable {
    var done: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let c = UIImagePickerController()
        c.sourceType = .camera
        c.cameraDevice = .front
        c.delegate = context.coordinator
        return c
    }
    func updateUIViewController(_ c: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ p: CameraPicker) { parent = p }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let img = info[.originalImage] as? UIImage { parent.done(img) }
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}

extension String {
    func ifEmpty(_ s: String) -> String { isEmpty ? s : self }
}
