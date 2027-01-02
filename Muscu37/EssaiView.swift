import SwiftUI

/// Écrans de l'essai guidé. Tout reste dans cette vue et disparaît avec elle, sauf la vue, la voix et le ton choisis.
struct EssaiView: View {
    let phase: Essai.Phase
    /// Lancer la vraie séance du jour
    let vraie: () -> Void
    @AppStorage("accueilPleinEcran") private var pleinEcran = false
    @AppStorage("voixCoach") private var voixGardee = Voix.chloe.rawValue
    @AppStorage("relTone") private var tonGarde = "taquin"
    @AppStorage("auto37") private var auto37 = false
    // Choix et charges de l'essai, gardés seulement au bouton « Garder » ou « Continuer »
    @State private var plein = UserDefaults.standard.bool(forKey: "accueilPleinEcran")
    @State private var voix = Voix.choisie
    @State private var ton = Relances.tone
    @State private var kg = 20.0
    @State private var kgSuivant = 20.0
    @State private var tempo = Tempo.echantillons()
    @State private var feel: Int?
    @State private var corriger = false
    @State private var resultat = "ok"
    @State private var proposer = false

    var body: some View {
        page
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .top, spacing: 0) { if ![.proposition, .nouveaute, .suivante, .bilan].contains(phase) { BandeauEssai() } }
            .background { if phase != .nouveaute { T.bg.ignoresSafeArea() } }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .accessibilityAddTraits(.isModal)
            .onDisappear { taire() }
    }

    @ViewBuilder private var page: some View {
        switch phase {
        case .proposition: proposition
        case .nouveaute: nouveaute
        case .vue: vue
        case .serie: ForceEssai(n: 1, kg: $kg) { suite() }
        case .repos:
            ReposEssai(duree: 10, ensuite: Text("Ensuite : \(P.name("devInc"))"), titre: L("Récupère vraiment"),
                       texte: L("En Force, le repos dure au moins 1 min 30. Ici, 10 secondes suffisent.")) { suite(seule: $0) }
        case .derniere: ForceEssai(n: 2, kg: $kg) { suite() }
        case .voix: choixVoix
        case .trois: SerieEssai(n: 3, tempo: tempo, voix: voix) { suite(seule: $0) }
        case .tempo:
            ReposEssai(duree: 15, ensuite: Text("Ensuite : \(P.name(SerieEssai.ex))") + Text(verbatim: "\n") + Text(verbatim: nf(7.5) + " kg").bold().foregroundColor(T.ink) + Text(verbatim: " · ") + Text("\(4) répétitions"),
                       titre: voix == .aucune ? L("Le compte va trop vite ?") : L("La voix va trop vite ?"), texte: L("Touche « Plus lent » : ta prochaine série change tout de suite."),
                       rythme: (SerieEssai.ex, $tempo)) { suite(seule: $0) }
        case .quatre: SerieEssai(n: 4, tempo: tempo, voix: voix) { suite(seule: $0) }
        case .ressenti: ressenti
        case .suivante: SuivanteEssai(kg: $kgSuivant) { suite(seule: $0) }
        case .fin: FinSeanceView(bilan: Self.bilan) { suite() }
        case .bilan: conclusion
        }
    }

    /// `seule` : la page a fini toute seule, son dernier son continue ; un bouton touché le coupe
    private func suite(seule: Bool = false) {
        if !seule { taire() }
        Essai.shared.suite(phase)
    }
    private func taire() { SoundKit.shared.cancelCountdown(); SoundKit.shared.taire() }

    /// 40 XP pour de faux, sur un niveau vierge
    static var bilan: BilanXP {
        let a = Progression()
        var p = a
        p.xp = Rewards.stepXP + Rewards.perfectStepXP
        return BilanXP(id: "essai", titre: P.day("lun").titleL, lignes: [.init(nom: L("1 étape"), xp: Rewards.stepXP), .init(nom: L("1 étape toute réussie"), xp: Rewards.perfectStepXP)],
                       avant: a, apres: p, flamme: 2, flammeAvant: 1)
    }

    private func titre(_ t: LocalizedStringKey, _ taille: CGFloat) -> some View {
        Text(t).font(.system(size: taille, weight: .heavy)).tracking(-taille * 0.02).foregroundStyle(T.ink).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
    }
    private func sous(_ t: LocalizedStringKey, _ taille: CGFloat) -> some View {
        Text(t).font(.system(size: taille)).lineSpacing(3).foregroundStyle(T.sub).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 32)
    }

    // MARK: Première ouverture, et une fois après la mise à jour

    private var proposition: some View {
        PageEssai(place: 627) { manque in
            ExerciseAnimation(ex: "devInc").frame(height: max(80, 187 - max(0, manque - 60))).padding(.top, manque > 0 ? 8 : 17)
            titre("Fais ta première séance pour de faux", 33).padding(.horizontal, 24).padding(.top, 9).accessibilityIdentifier("essai-titre")
            sous("3 minutes, sans machine ni poids.", 17).padding(.top, 13)
            carte(manque > 0 ? 62 : 68, [
                (Image("onglet-haltere").resizable(), L("Une vraie séance, en court"), L("Force, 3/7, repos et ressenti")),
                (Image(systemName: "mic"), L("Avec la voix du coach"), L("Elle compte tes répétitions")),
                (Image(systemName: "nosign"), L("Rien n'est enregistré"), L("Ni séance, ni charge, ni XP"))
            ]).padding(.top, manque > 0 ? 16 : 28).padding(.bottom, 12)
        } bas: {
            Button("Commencer l'essai") { suite() }.buttonStyle(PrimaryButton()).accessibilityIdentifier("essai-commencer")
            Button { Essai.shared.fermer() } label: { Text("Plus tard").frame(minHeight: 54) }.buttonStyle(SecondaryButton()).accessibilityIdentifier("essai-refuser")
        }
    }

    private var nouveaute: some View {
        ZStack(alignment: .bottom) {
            T.ink.opacity(0.55).ignoresSafeArea().onTapGesture { Essai.shared.fermer() }.accessibilityHidden(true)
            VStack(spacing: 0) {
                Image(systemName: "mic").font(.system(size: 32, weight: .medium)).foregroundStyle(T.accent).frame(width: 72, height: 72).background(Circle().fill(T.accentSoft)).accessibilityHidden(true)
                titre("La voix du coach est arrivée", 28).frame(maxWidth: 290).padding(.top, 14).accessibilityIdentifier("essai-nouveaute")
                sous("Elle compte tes répétitions et t'encourage. Essaie-la pour de faux, en 1 minute.", 16.5).padding(.top, 10)
                Button("Essayer la voix") { Essai.shared.jouer(.voix, .cycle) }.buttonStyle(PrimaryButton()).padding(.horizontal, 20).padding(.top, 72).accessibilityIdentifier("essai-voix")
            }
            .multilineTextAlignment(.center).padding(.top, 38).padding(.bottom, 14).frame(maxWidth: .infinity)
            .overlay(alignment: .topTrailing) {
                Button { Essai.shared.fermer() } label: {
                    Image(systemName: "xmark").font(.system(size: 17, weight: .medium)).foregroundStyle(T.ink).frame(width: 44, height: 44).background(Circle().fill(T.card).shadow(color: .black.opacity(0.05), radius: 2.5, y: 1))
                }
                .buttonStyle(Nu()).accessibilityLabel(Text("Fermer")).accessibilityIdentifier("essai-fermer").padding(16)
            }
            .background { UnevenRoundedRectangle(topLeadingRadius: 38, topTrailingRadius: 38, style: .continuous).fill(T.bg).ignoresSafeArea(edges: .bottom) }
        }
    }

    // MARK: Plein écran ou liste

    private var vue: some View {
        PageEssai { manque in
            titre("Comment veux-tu voir ta séance ?", 28).padding(.horizontal, 50).padding(.top, 13)
            HStack(alignment: .top, spacing: 17) {
                VueEssai(plein: true, choisie: plein, hauteur: max(150, 310 - max(0, manque - 46))) { plein = true }
                VueEssai(plein: false, choisie: !plein, hauteur: max(150, 310 - max(0, manque - 46))) { plein = false }
            }
            .padding(.horizontal, 20).padding(.top, 23)
            Spacer(minLength: 12)
            BulleEssai(titre: L("Touche celle que tu préfères"), texte: L("Tu pourras changer quand tu veux, en haut d'Aujourd'hui.")).padding(.bottom, manque > 0 ? 12 : 35)
        } bas: {
            Button(plein ? L("Garder le plein écran") : L("Garder la liste")) { Haptics.tap(); pleinEcran = plein; suite() }
                .buttonStyle(PrimaryButton()).accessibilityIdentifier("essai-garder-vue")
        }
    }

    // MARK: La voix

    private var choixVoix: some View {
        PageEssai { manque in
            titre("Qui compte pour toi ?", 30).padding(.horizontal, 20).padding(.top, 18)
            sous("Touche une voix pour l'écouter.", 16).padding(.top, 10)
            VStack(spacing: 0) {
                ForEach(Voix.allCases) { v in
                    Button { choisir(v) } label: {
                        LigneEssai(icone: Image(systemName: v == .aucune ? "nosign" : "play"), titre: v.nom, detail: v.detail, hauteur: manque > 0 ? 60 : 68) { rond(v == voix) }
                    }
                    .buttonStyle(Nu()).accessibilityAddTraits(v == voix ? .isSelected : []).accessibilityIdentifier("essai-voix-\(v.rawValue)")
                    if v != .aucune { Filet() }
                }
            }
            .padding(.horizontal, 16).card().padding(.horizontal, 20).padding(.top, manque > 0 ? 12 : 21)
            Text("Son ton").font(.body.weight(.bold)).foregroundStyle(T.ink).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 28).padding(.top, manque > 0 ? 14 : 28)
            Segments(id: "essai-ton", choix: [("gentil", L("Gentil")), ("taquin", L("Taquin")), ("coach", L("Sévère"))], valeur: $ton).padding(.horizontal, 20).padding(.top, 9)
                .onChange(of: ton) { VoixCoach.essayer(voix, ton: ton) }
            sous("Le même ton sert à tes notifications.", 14.5).padding(.top, 13)
            Spacer(minLength: 12)
            BulleEssai(titre: L("Un coach qui te parle"), texte: L("Il compte, il t'encourage et il annonce la machine suivante.")).padding(.bottom, manque > 0 ? 12 : 35)
        } bas: {
            Button(voix == .aucune ? L("Continuer sans voix") : String(localized: "Continuer avec \(voix.nom)")) { garderVoix() }
                .buttonStyle(PrimaryButton()).accessibilityIdentifier("essai-garder-voix")
        }
        // Comme dans Profil › Voix du coach : sans ce réglage, la voix ne compterait pas les vraies séries
        .alert("Compter tes répétitions ?", isPresented: $proposer) {
            Button("Allumer") { auto37 = true; suite() }
            Button("Pas maintenant", role: .cancel) { suite() }
        } message: {
            Text("En 3/7, la voix compte à ton rythme, puis le repos part tout seul.")
        }
    }

    private func rond(_ choisi: Bool) -> some View {
        ZStack {
            if choisi {
                Circle().fill(T.accent)
                Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
            } else { Circle().strokeBorder(Color(hex: 0xCFCFCA), lineWidth: 2) }
        }
        .frame(width: 28, height: 28)
    }

    private func choisir(_ v: Voix) {
        Haptics.tap()
        voix = v
        if v == .aucune { SoundKit.shared.taire() } else { VoixCoach.essayer(v, ton: ton) }
    }

    private func garderVoix() {
        taire()
        voixGardee = voix.rawValue
        tonGarde = ton
        if voix != .aucune, !auto37 { proposer = true } else { suite() }
    }

    // MARK: Ressenti et fin

    private var ressenti: some View {
        PageEssai(sous: 12) { _ in
            VStack(alignment: .leading, spacing: 2) {
                titre("Comment c'était ?", 34)
                Text("Pense à la dernière série, la plus dure.").font(.callout).foregroundStyle(T.sub)
            }
            .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 24).padding(.top, 15)
            carteRessenti.padding(.horizontal, 20).padding(.top, 14)
            Spacer(minLength: 12)
            BulleEssai(titre: L("Une touche suffit"), texte: L("L'appli s'en sert pour te conseiller la bonne charge."), large: true).padding(.bottom, 14)
        } bas: {
            Button { suite() } label: { Text(corriger ? L("Continuer") : L("Continuer sans répondre")).frame(minHeight: 54) }.buttonStyle(SecondaryButton()).accessibilityIdentifier("essai-sans-repondre")
        }
        // Une touche, puis la suite ; pas pendant une correction
        .task(id: feel.map { corriger ? -1 : $0 }) {
            guard feel != nil, !corriger else { return }
            try? await Task.sleep(for: .seconds(0.7))
            if !Task.isCancelled { suite() }
        }
    }

    private var carteRessenti: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(P.name(SerieEssai.ex)).font(.headline).foregroundStyle(T.ink)
                Spacer()
                Text(verbatim: nf(7.5) + " kg").font(.callout.monospacedDigit()).foregroundStyle(T.sub)
            }
            if corriger {
                Picker("Résultat", selection: $resultat) {
                    Text("Tout réussi").tag("ok")
                    Text("En partie").tag("part")
                }
                .pickerStyle(.segmented).accessibilityIdentifier("essai-resultat")
            } else {
                HStack {
                    Text("Toutes les séries faites").font(.subheadline.weight(.semibold)).foregroundStyle(T.ok)
                    Spacer()
                    Button { corriger = true } label: {
                        Text("Corriger").font(.subheadline.weight(.semibold)).foregroundStyle(T.sub).frame(minHeight: 28).contentShape(Rectangle().inset(by: -8))
                    }
                    .buttonStyle(Nu()).accessibilityIdentifier("essai-corriger")
                }
            }
            FeelChips(feel: $feel, ex: "essai")
        }
        .padding(.horizontal, 14).padding(.vertical, 16).card()
    }

    private var conclusion: some View {
        PageEssai(place: 627) { manque in
            Image(systemName: "checkmark").font(.system(size: 38, weight: .medium)).foregroundStyle(.white).frame(width: 96, height: 96).background(Circle().fill(T.ok)).padding(.top, manque > 0 ? 16 : 53).accessibilityHidden(true)
            titre("C'est tout !", 36).padding(.top, 23).accessibilityIdentifier("essai-bilan")
            sous("L'essai est effacé : tes charges et tes XP n'ont pas bougé.", 17).padding(.horizontal, 28).padding(.top, 12)
            carte(manque > 0 ? 64 : 70, [
                (Image(systemName: "checkmark"), L("Ta vue et ta voix sont gardées"), L("Tu peux les changer à tout moment")),
                (Image(systemName: "flame"), L("Garde ta flamme allumée"), L("2 séances en 7 jours suffisent")),
                (Image(systemName: "play"), L("Revoir une seule partie"), L("Profil, puis Aide"))
            ]).padding(.top, manque > 0 ? 18 : 32).padding(.bottom, 12)
        } bas: {
            Button("Lancer une vraie séance") { Essai.shared.fermer(); vraie() }.buttonStyle(PrimaryButton()).accessibilityIdentifier("essai-vraie")
            Button { Essai.shared.fermer() } label: { Text("Continuer à explorer").frame(minHeight: 54) }.buttonStyle(SecondaryButton()).accessibilityIdentifier("essai-explorer")
        }
    }

    private func carte(_ h: CGFloat, _ lignes: [(icone: Image, titre: String, detail: String)]) -> some View {
        VStack(spacing: 0) {
            ForEach(lignes.indices, id: \.self) { i in
                if i > 0 { Filet() }
                LigneEssai(icone: lignes[i].icone, titre: lignes[i].titre, detail: lignes[i].detail, hauteur: h) { EmptyView() }.accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 16).card().padding(.horizontal, 20)
    }
}

/// Trait fin entre deux lignes d'une carte
struct Filet: View { var body: some View { Rectangle().fill(Color(hex: 0xECECEA)).frame(height: 1) } }

/// Ligne d'une carte de l'essai : rond rose, nom, précision, et ce qui va à droite
struct LigneEssai<Droite: View>: View {
    var icone: Image?
    let titre: String, detail: String
    var hauteur: CGFloat = 68
    @ViewBuilder let droite: () -> Droite
    var body: some View {
        HStack(spacing: 13) {
            if let icone {
                icone.font(.system(size: 17, weight: .medium)).frame(maxWidth: 21, maxHeight: 21).foregroundStyle(T.accent).frame(width: 36, height: 36).background(Circle().fill(T.accentSoft)).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(titre).font(.body.weight(.semibold)).foregroundStyle(T.ink)
                Text(detail).font(.system(size: 14)).foregroundStyle(T.sub)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 4)
            droite()
        }
        .frame(minHeight: hauteur).contentShape(Rectangle())
    }
}

/// « Aujourd'hui » en petit, le vrai écran avec ta séance, en plein écran ou en liste ; le toucher le choisit
private struct VueEssai: View {
    let plein: Bool, choisie: Bool
    let hauteur: CGFloat
    let action: () -> Void
    /// Ses onglets et ses fenêtres à lui : rien ne s'ouvre dans la vraie page
    @State private var ui = UIState()

    /// Réglages à part : la vignette montre sa vue sans changer celle de l'appli
    private static func reglages(_ plein: Bool) -> UserDefaults {
        let u = UserDefaults(suiteName: plein ? "essai-plein" : "essai-liste")!
        u.set(plein, forKey: "accueilPleinEcran"); u.set(false, forKey: "memoVisible"); u.set(Store.today(), forKey: "reposVu")
        return u
    }
    private static let enPlein = reglages(true), enListe = reglages(false)

    var body: some View {
        VStack(spacing: 2) {
            GeometryReader { g in
                TodayView(depliee: plein ? nil : 1).environment(ui).defaultAppStorage(plein ? Self.enPlein : Self.enListe)
                    .safeAreaPadding(EdgeInsets(top: 52, leading: 0, bottom: 34, trailing: 0))
                    .frame(width: 393, height: 852).background(T.bg)
                    .overlay(alignment: .top) { etatIPhone }
                    .scaleEffect(g.size.width / 393, anchor: .topLeading)
                    .frame(width: g.size.width, height: g.size.height, alignment: .topLeading)
            }
            .frame(height: hauteur)
            .clipShape(RoundedRectangle(cornerRadius: 26))
            .overlay {
                if choisie { RoundedRectangle(cornerRadius: 30).inset(by: -2).stroke(T.accent, lineWidth: 4) } else { RoundedRectangle(cornerRadius: 26).inset(by: -0.75).stroke(Color(hex: 0xD3D4CE), lineWidth: 1.5) }
            }
            .overlay(alignment: .topTrailing) {
                if choisie { Image(systemName: "checkmark").font(.system(size: 13, weight: .heavy)).foregroundStyle(.white).frame(width: 28, height: 28).background(Circle().fill(T.accent)).padding(10) }
            }
            .padding(.bottom, 12)
            Text(plein ? L("Plein écran") : L("Liste")).font(.body.weight(.bold)).foregroundStyle(T.ink)
            Text(plein ? L("Un exercice à la fois") : L("Toutes les étapes d'un coup")).font(.system(size: 14)).foregroundStyle(T.sub).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .allowsHitTesting(false).accessibilityHidden(true)
        .overlay {
            Button { Haptics.tap(); withAnimation(.snappy) { action() } } label: { Color.clear.contentShape(Rectangle()) }
                .accessibilityLabel(plein ? L("Plein écran") + ", " + L("Un exercice à la fois") : L("Liste") + ", " + L("Toutes les étapes d'un coup"))
                .accessibilityAddTraits(choisie ? .isSelected : []).accessibilityIdentifier(plein ? "essai-plein" : "essai-liste")
        }
    }

    private var etatIPhone: some View {
        HStack {
            Text(verbatim: "9:41").font(.system(size: 17, weight: .bold))
            Spacer()
            RoundedRectangle(cornerRadius: 4).frame(width: 27, height: 13)
        }
        .foregroundStyle(T.ink).padding(.leading, 52).padding(.trailing, 32).padding(.top, 18)
    }
}
