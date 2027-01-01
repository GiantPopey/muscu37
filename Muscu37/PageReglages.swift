import SwiftUI

/// Briques des pages du Profil : ligne à icône, réglage expliqué, « − valeur + », carte à un bouton, boutons du bas, formulaire

/// Ligne du Profil : pastille rose, nom, précision dessous
struct LigneReglage: View {
    let titre: String
    var detail: String? = nil
    var icone: String? = nil
    /// Un bouton n'a pas la flèche qu'iOS met aux liens
    var fleche = false

    var body: some View {
        HStack(spacing: 13) {
            if let icone {
                Image(systemName: icone).font(.system(size: 17, weight: .semibold)).foregroundStyle(T.accent)
                    .frame(width: 36, height: 36).background(Circle().fill(T.accentSoft)).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(titre).fontWeight(.semibold).foregroundStyle(T.ink)
                if let detail { Text(detail).font(.subheadline).foregroundStyle(T.sub) }
            }
            if fleche { Spacer(minLength: 4); Fleche() }
        }
        .contentShape(Rectangle())
        .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
    }
}

/// La même flèche que celle des liens d'iOS
struct Fleche: View {
    var body: some View { Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(Color(.tertiaryLabel)).accessibilityHidden(true) }
}

/// Petit « i » : l'explication s'ouvre à côté du mot, dans une bulle noire
struct Info: View {
    let nom: Text, texte: Text
    @State private var ouvert = false
    init(_ nom: LocalizedStringKey, _ texte: LocalizedStringKey) { self.nom = Text(nom); self.texte = Text(texte) }
    /// Texte déjà traduit (raison donnée par iOS)
    init(_ nom: LocalizedStringKey, brut: String) { self.nom = Text(nom); texte = Text(verbatim: brut) }

    var body: some View {
        Button { ouvert = true } label: { Image(systemName: "info.circle").font(.body).foregroundStyle(T.sub).frame(width: 32, height: 32).contentShape(Rectangle().inset(by: -6)) }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("Explication") + Text(verbatim: ", ") + nom)
            .popover(isPresented: $ouvert, arrowEdge: .bottom) {
                texte.font(.callout.weight(.medium)).foregroundStyle(.white).textCase(nil)
                    .padding(18).frame(width: 318, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                    .presentationBackground(T.ink).presentationCompactAdaptation(.popover)
            }
    }
}

/// Un réglage, son « i » et sa commande à droite
struct LigneInfo<Commande: View>: View {
    let nom: LocalizedStringKey, info: LocalizedStringKey
    let commande: Commande
    init(_ nom: LocalizedStringKey, _ info: LocalizedStringKey, @ViewBuilder commande: () -> Commande) { self.nom = nom; self.info = info; self.commande = commande() }
    var body: some View {
        HStack(spacing: 4) {
            Text(nom)
            Info(nom, info)
            Spacer(minLength: 4)
            commande
        }
        .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
    }
}

/// « − 4,5 s + » dans une capsule grise
struct Pas<V: Strideable>: View {
    let nom: LocalizedStringKey
    @Binding var valeur: V
    let bornes: ClosedRange<V>
    let cran: V.Stride
    let texte: String
    /// La valeur porte l'identifiant, les boutons ajoutent « -moins » et « -plus »
    let id: String

    var body: some View {
        HStack(spacing: 0) {
            bouton("minus", "Diminuer", valeur.advanced(by: -cran)).accessibilityIdentifier(id + "-moins")
            Text(texte).font(.callout.weight(.bold)).monospacedDigit().foregroundStyle(T.ink).lineLimit(1).fixedSize()
                .accessibilityIdentifier(id)
            bouton("plus", "Augmenter", valeur.advanced(by: cran)).accessibilityIdentifier(id + "-plus")
        }
        .background(Capsule().fill(Color(hex: 0xF1F1EE)))
    }
    private func bouton(_ icone: String, _ action: LocalizedStringKey, _ v: V) -> some View {
        Button { valeur = v } label: {
            Image(systemName: icone).font(.footnote.weight(.heavy)).foregroundStyle(T.ink).opacity(bornes.contains(v) ? 1 : 0.3)
                .frame(width: 40, height: 38).contentShape(Rectangle().inset(by: -4))
        }
        .buttonStyle(.borderless).disabled(!bornes.contains(v))
        .accessibilityLabel(Text(action) + Text(verbatim: ", ") + Text(nom))
    }
}

/// Une situation à régler : ce qui se passe, quoi faire, un bouton
struct CarteAction: View {
    let titre: String, texte: String, bouton: String
    var couleur = T.accent
    var id = ""
    var enCours = false
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(titre).fontWeight(.bold).foregroundStyle(T.ink)
            Text(texte).font(.callout).foregroundStyle(T.sub)
            Button(action: action) { if enCours { ProgressView().tint(.white) } else { Text(bouton) } }
                .buttonStyle(PrimaryButton(color: couleur)).disabled(enCours).accessibilityIdentifier(id).padding(.top, 10)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 6)
    }
}

extension View {
    /// Page du Profil : liste d'iOS en cartes blanches sur le gris de l'appli, petit titre (en grand, il était coupé en français)
    func pageReglages(_ titre: LocalizedStringKey, ligne: CGFloat = 60) -> some View {
        listStyle(.insetGrouped).listSectionSpacing(16).scrollContentBackground(.hidden).background(T.bg)
            .contentMargins(.top, 8, for: .scrollContent)
            .environment(\.defaultMinListRowHeight, ligne)
            .font(.body.weight(.medium)).tint(T.accent)
            .navigationTitle(titre).navigationBarTitleDisplayMode(.inline)
    }

    /// Lignes serrées : la hauteur vient de `ligne`, pas des marges
    func lignes() -> some View { listRowInsets(EdgeInsets(top: 7, leading: 18, bottom: 7, trailing: 16)) }

    /// Une phrase sous le titre de la page
    func sousTitre() -> some View { font(.callout).textCase(nil).foregroundStyle(T.sub).multilineTextAlignment(.center).frame(maxWidth: .infinity) }

    /// Boutons toujours visibles en bas de la page
    func boutonsDuBas(@ViewBuilder _ boutons: () -> some View) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) { VStack(spacing: 10, content: boutons).padding(.horizontal, 20).padding(.vertical, 12).background(T.bg) }
    }

    /// Fenêtre à enregistrer : la croix demande avant de perdre un changement, et rien ne se ferme en glissant tant qu'il y en a un
    func formulaire(modifie: Bool) -> some View { modifier(Formulaire(modifie: modifie)) }
}

private struct Formulaire: ViewModifier {
    let modifie: Bool
    @Environment(\.dismiss) private var fermer
    @State private var demande = false

    func body(content: Content) -> some View {
        content.croix { if modifie { demande = true } else { fermer() } }
            .retourGlisse(!modifie)
            .interactiveDismissDisabled(modifie)
            .alert("Quitter sans enregistrer ?", isPresented: $demande) {
                Button("Quitter", role: .destructive) { fermer() }
                Button("Continuer", role: .cancel) {}
            } message: { Text("Tes changements seront perdus.") }
    }
}

struct ApparenceView: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.progression, barre = Skins.get(store.data.skin)
        let gagnees = Skins.all.filter { Skins.unlocked($0.id, p) }.count
        List {
            Section {
                NavigationLink { SkinsView() } label: {
                    HStack(spacing: 14) {
                        BarbellView(skin: barre).frame(width: 104)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Barres à débloquer").fontWeight(.bold).foregroundStyle(T.ink)
                            Text("\(barre.name) · \(gagnees) sur \(Skins.all.count)").font(.subheadline).foregroundStyle(T.sub)
                        }
                    }
                }
                .accessibilityIdentifier("reglages-barres")
            }
            Section {
                Picker("Planche des muscles", selection: Binding(get: { store.data.profile.sex ?? "h" }, set: {
                    store.data.profile.sex = $0
                    store.save()
                })) {
                    Text("Homme").tag("h")
                    Text("Femme").tag("f")
                }
                .pickerStyle(.segmented).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
            } header: { Text("Planche des muscles").sectionLabel() }
            Section {
                MuscleBoard(primary: ["pec_haut", "pec_mil", "pec_bas", "dorsaux", "traps"], support: ["biceps", "triceps", "delt_ant", "delt_post"])
                    .frame(maxWidth: .infinity).frame(height: 384).padding(.vertical, 8).accessibilityHidden(true)
            }
        }
        .pageReglages("Apparence", ligne: 36)
    }
}

struct AideView: View {
    @AppStorage("memoVisible") private var memoVisible = true
    @State private var memo = false
    @Environment(UIState.self) private var ui
    @Environment(Store.self) private var store
    var body: some View {
        List {
            Section {
                Button { memo = true } label: { LigneReglage(titre: L("La méthode 3/7"), detail: L("Méthode, charges, repos"), icone: "questionmark", fleche: true) }
                    .accessibilityIdentifier("aide-memo")
                Button {
                    ui.showProfile = false
                    // La feuille se ferme d'abord : l'essai s'affiche sur toute la page
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { Essai.shared.lancer() }
                } label: {
                    LigneReglage(titre: L("Essai guidé"), detail: store.openSession() == nil ? L("2 minutes, rien n'est enregistré") : L("Termine d'abord ta séance en cours"),
                                 icone: "dumbbell", fleche: true)
                }
                .disabled(store.openSession() != nil)
                .accessibilityIdentifier("aide-essai")
            }
            .lignes()
            Section {
                // Bulle « ? » masquée en la glissant sur la croix : on la fait revenir ici
                Toggle(isOn: $memoVisible) { LigneReglage(titre: L("Bouton « ? » à l'écran"), detail: L("Glisse-le où tu veux")) }.accessibilityIdentifier("bouton-aide")
            }
            .lignes()
        }
        .pageReglages("Aide", ligne: 70)
        .sheet(isPresented: $memo) { MemoView() }
    }
}
