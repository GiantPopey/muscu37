import SwiftUI

/// Badge de la série en haut à droite de la photo de profil (dans l'en-tête des trois onglets) :
/// petite flamme et nombre de semaines. Toucher ouvre la feuille de la série.
struct SeriePastille: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    var size: CGFloat = 56
    @State private var clignote = false

    var body: some View {
        let s = store.serie
        Button { ui.showSerie = true } label: {
            HStack(spacing: 1) {
                FlammeView(palier: s.palier, taille: 2, etat: s.flamme, anime: false)
                    .frame(width: size * 0.23, height: size * 0.34)
                    .opacity(s.etat == .braise ? (clignote ? 1 : 0.45) : 1)
                Text("\(s.semaines)").font(.system(size: max(10, size * 0.22), weight: .heavy).monospacedDigit())
                    .foregroundStyle(s.semaines == 0 ? T.sub : T.ink)
                    .fixedSize()
            }
            .padding(.leading, size * 0.05).padding(.trailing, size * 0.1).padding(.vertical, size * 0.02)
            .background(Capsule().fill(.white).shadow(color: .black.opacity(0.18), radius: 2, y: 1))
            // Zone de toucher plus large que le dessin
            .padding(6).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: "Série : \(s.semaines) semaine(s)"))
        .accessibilityIdentifier("serie")
        .onAppear { if s.etat == .braise { withAnimation(.easeInOut(duration: 0.9).repeatForever()) { clignote = true } } }
    }
}

/// Feuille de la série : grande flamme, semaine en cours, glaçons, décharge, semaines passées et règles
struct SerieSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let s = store.serie
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SerieCard()
                    if !s.historique.isEmpty {
                        Text("Dernières semaines").sectionLabel()
                        SerieHistorique(serie: s).padding(14).card()
                    }
                    SerieRegles.contenu.padding(14).card()
                }
                .padding(16)
            }
            .background(T.bg)
            .navigationTitle("Ta série")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
        }
    }
}

/// Les 12 dernières semaines terminées, puis la semaine en cours
struct SerieHistorique: View {
    var serie: Serie

    var body: some View {
        let h = Array(serie.historique.suffix(12))
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 0) {
                ForEach(Array(h.enumerated()), id: \.offset) { _, b in
                    pastille(b.bilan).frame(maxWidth: .infinity)
                }
                Circle().strokeBorder(T.accent, style: StrokeStyle(lineWidth: 2, dash: [3, 2]))
                    .frame(width: 18, height: 18).frame(maxWidth: .infinity)
            }
            HStack(spacing: 12) {
                legende(.tenue, L("tenue")); legende(.glace, L("glaçon")); legende(.protegee, L("protégée"))
                legende(.rattrapee, L("rattrapée")); legende(.manquee, L("manquée"))
            }
            .font(.caption2).foregroundStyle(T.sub)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "\(h.filter { $0.bilan != .manquee }.count) semaines gardées sur les \(h.count) dernières"))
    }

    @ViewBuilder private func pastille(_ b: Serie.Semaine) -> some View {
        switch b {
        case .tenue: Circle().fill(T.accent).frame(width: 18, height: 18)
        case .rattrapee: Image(systemName: "arrow.uturn.backward.circle.fill").font(.system(size: 18)).foregroundStyle(T.accent)
        case .glace: Image(systemName: "snowflake.circle.fill").font(.system(size: 18)).foregroundStyle(Color(hex: 0x3A8DDE))
        case .protegee: Image(systemName: "leaf.circle.fill").font(.system(size: 18)).foregroundStyle(T.ok)
        case .manquee: Circle().strokeBorder(T.line, lineWidth: 2).frame(width: 18, height: 18)
        }
    }
    private func legende(_ b: Serie.Semaine, _ t: String) -> some View {
        HStack(spacing: 3) { pastille(b).scaleEffect(0.6).frame(width: 12, height: 12); Text(t) }
    }
}

/// Haut de la feuille : flamme, semaines d'affilée, séances de la semaine, glaçons et décharge
struct SerieCard: View {
    @Environment(Store.self) private var store
    @State private var achat = false

    var body: some View {
        let s = store.serie
        let p = store.progression
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 14) {
                // Immobile pendant le coach (écran caché dessous) : pas de calcul pour rien
                FlammeView(palier: s.palier, taille: s.taille, etat: s.flamme, anime: !CoachEngine.shared.active)
                    .frame(width: 96, height: 156)
                VStack(alignment: .leading, spacing: 4) {
                    Text(titre(s)).font(.title3.weight(.heavy)).foregroundStyle(T.ink)
                        .accessibilityIdentifier("serie-titre")
                    Text(detail(s)).font(.footnote).foregroundStyle(T.sub).fixedSize(horizontal: false, vertical: true)
                    semaine(s).padding(.top, 2)
                }
                Spacer(minLength: 0)
            }
            if let d = s.dechargeProposee, !s.enDecharge {
                Button {
                    store.accepterDecharge(d)
                } label: {
                    Label("Semaine de décharge : charges allégées, série protégée", systemImage: "leaf.fill")
                        .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered).tint(T.ok)
                .accessibilityIdentifier("serie-decharge")
            }
            HStack(spacing: 10) {
                HStack(spacing: 3) {
                    ForEach(0..<Series.maxGlacons, id: \.self) { i in
                        Image(systemName: "snowflake").font(.subheadline.weight(.bold))
                            .foregroundStyle(i < s.glacons ? Color(hex: 0x3A8DDE) : T.line)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(String(localized: "\(s.glacons) glaçons sur \(Series.maxGlacons)"))
                Text(s.glacons == 0 ? L("Aucun glaçon") : String(localized: "\(s.glacons) glaçon(s)"))
                    .font(.caption).foregroundStyle(T.sub)
                Spacer()
                if s.glacons < Series.maxGlacons {
                    Button("Glaçon · \(Series.prixGlacon) XP") { achat = true }
                        .font(.caption.weight(.bold))
                        .buttonStyle(.bordered)
                        .disabled(!store.peutAcheterGlacon(p, s))
                        .accessibilityIdentifier("serie-acheter-glacon")
                }
            }
        }
        .padding(14).card()
        .confirmationDialog("Acheter un glaçon pour \(Series.prixGlacon) XP ?", isPresented: $achat, titleVisibility: .visible) {
            Button("Acheter") { store.acheterGlacon(); Relances.reschedule(store) }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Un glaçon sauve ta série une semaine où tu fais moins de 2 séances. Tu ne perds jamais de niveau en l'achetant.")
        }
    }

    private func titre(_ s: Serie) -> String {
        switch s.etat {
        case .eteinte: return L("Pas encore de série")
        case .braise: return String(localized: "Série de \(s.semaines) sem. à rallumer")
        default: return s.semaines >= 52 ? String(localized: "\(s.semaines) semaines · légendaire")
                                         : String(localized: "\(s.semaines) semaine(s) d'affilée")
        }
    }

    private func detail(_ s: Serie) -> String {
        if let d = s.rattrapageAvant {
            let jour = Calendar.current.date(byAdding: .minute, value: -1, to: d) ?? d
            return String(localized: "Une séance avant \(jour.formatted(.dateTime.weekday(.wide))) soir la rallume.")
        }
        if s.enDecharge { return L("Semaine de décharge : ta série est protégée.") }
        switch s.etat {
        case .glace: return L("Un glaçon a sauvé la semaine dernière.")
        case .halo: return L("4 séances la semaine dernière : bravo !")
        default: break
        }
        let manque = Series.minSemaine - s.cetteSemaine
        if manque > 0 { return manque == 2 ? L("2 séances cette semaine gardent la série.") : L("Encore 1 séance pour garder la série.") }
        if s.cetteSemaine == 2 { return String(localized: "Série gardée. 3e séance : +\(Series.bonus3) XP.") }
        if s.cetteSemaine == 3 { return String(localized: "+\(Series.bonus3) XP. 4e séance : +\(Series.bonus4) XP.") }
        return String(localized: "Semaine complète : +\(Series.bonus4) XP.")
    }

    /// Points de la semaine : 2 pour la série, puis 3e et 4e pour les bonus
    private func semaine(_ s: Serie) -> some View {
        HStack(spacing: 5) {
            ForEach(0..<4, id: \.self) { i in
                Circle()
                    .fill(i < s.cetteSemaine ? (i < 2 ? T.accent : Color(hex: 0xFFB21F)) : T.line)
                    .frame(width: 10, height: 10)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "\(s.cetteSemaine) séances valides cette semaine"))
    }
}

/// Règles de la série, en clair
enum SerieRegles {
    static var contenu: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("La série").font(.headline).foregroundStyle(T.ink)
            Text("2 séances valides dans la semaine (lundi à dimanche) gardent la série. Une séance est valide quand au moins la moitié des étapes sont faites.")
            Text("3 séances : +\(Series.bonus3) XP. 4 séances : +\(Series.bonus4) XP et une flamme dorée la semaine suivante.")
            Text("Au plus \(Series.plafondSemaine) XP par semaine, bonus compris.")
            Text("Sauver la série").font(.headline).foregroundStyle(T.ink).padding(.top, 4)
            Text("Glaçon : sauve une semaine manquée, tout seul. Tu en gagnes un toutes les 2 semaines à 3 séances ou plus, ou tu l'achètes \(Series.prixGlacon) XP. \(Series.maxGlacons) au plus.")
            Text("Rattrapage : sans glaçon, une séance le lundi ou le mardi compte pour la semaine manquée.")
            Text("Décharge : toutes les \(Series.rythmeDecharge) semaines, une semaine allégée est proposée ; acceptée, elle protège la série.")
            Text("Vacances et blessure : une absence de 4 jours ou plus dans la semaine protège la série.")
            Text("La flamme").font(.headline).foregroundStyle(T.ink).padding(.top, 4)
            Text("Elle grandit sur 3 semaines, puis change de couleur toutes les 3 semaines. Braises, étincelles puis rayons s'ajoutent, jusqu'à la flamme légendaire à 52 semaines.")
        }
        .font(.subheadline).foregroundStyle(T.sub)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Écran de série en grand, après la séance qui garde la semaine, à un nouveau palier ou quand la braise est rallumée
struct SerieFete: Identifiable, Equatable {
    let id = UUID()
    var titre: String
    var detail: String

    /// Ce qui mérite une fête entre l'état d'avant la séance et celui d'après (nil : rien à fêter)
    static func entre(_ avant: Serie, _ apres: Serie) -> SerieFete? {
        if apres.semaines >= 52 && avant.semaines < 52 {
            return SerieFete(titre: L("Flamme légendaire"), detail: String(localized: "\(apres.semaines) semaines d'affilée : ta flamme a toutes les couleurs."))
        }
        if avant.etat == .braise && apres.etat != .braise {
            return SerieFete(titre: L("Série rallumée"), detail: String(localized: "\(apres.semaines) semaine(s) d'affilée : la semaine manquée est rattrapée."))
        }
        if apres.semaines > avant.semaines && apres.palier > avant.palier {
            return SerieFete(titre: L("Nouvelle couleur"), detail: String(localized: "\(apres.semaines) semaines d'affilée : ta flamme change de couleur."))
        }
        if apres.semaines > avant.semaines {
            return SerieFete(titre: String(localized: "\(apres.semaines) semaine(s) d'affilée"), detail: L("2 séances cette semaine : la série est gardée."))
        }
        return nil
    }
}

struct SerieFeteView: View {
    @Environment(Store.self) private var store
    var fete: SerieFete
    var fini: () -> Void
    @State private var montre = false

    var body: some View {
        let s = store.serie
        ZStack {
            Color.black.opacity(0.88).ignoresSafeArea()
            VStack(spacing: 18) {
                FlammeView(palier: s.palier, taille: s.taille, etat: s.flamme)
                    .frame(width: 190, height: 310)
                    .scaleEffect(montre ? 1 : 0.4)
                    .opacity(montre ? 1 : 0)
                Text("\(s.semaines)").font(.system(size: 64, weight: .heavy).monospacedDigit()).foregroundStyle(.white)
                Text(fete.titre).font(.title2.weight(.heavy)).foregroundStyle(.white)
                Text(fete.detail).font(.subheadline).foregroundStyle(.white.opacity(0.8)).multilineTextAlignment(.center)
                Button("Continuer", action: fini)
                    .buttonStyle(PrimaryButton(color: T.accent))
                    .padding(.top, 10)
                    .accessibilityIdentifier("serie-continuer")
            }
            .padding(32)
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) { montre = true }
            SoundKit.shared.reward(levelUp: false, rank: false)
        }
    }
}
