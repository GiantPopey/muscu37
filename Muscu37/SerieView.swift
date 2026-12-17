import SwiftUI

/// Carte de la série : flamme, semaines d'affilée, séances de la semaine, glaçons et décharge.
/// `grande` : version de l'écran Progrès (flamme plus grande, règles visibles).
struct SerieCard: View {
    @Environment(Store.self) private var store
    var grande = false
    @State private var regles = false
    @State private var achat = false

    var body: some View {
        let s = store.serie
        let p = store.progression
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 14) {
                // Immobile pendant le coach (écran caché dessous) : pas de calcul pour rien
                FlammeView(palier: s.palier, taille: s.taille, etat: s.flamme, anime: !CoachEngine.shared.active)
                    .frame(width: grande ? 92 : 64, height: grande ? 150 : 104)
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
                Button { regles = true } label: { Image(systemName: "info.circle") }
                    .accessibilityLabel(L("Règles de la série"))
            }
        }
        .padding(14).card()
        .confirmationDialog("Acheter un glaçon pour \(Series.prixGlacon) XP ?", isPresented: $achat, titleVisibility: .visible) {
            Button("Acheter") { store.acheterGlacon(); Relances.reschedule(store) }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Un glaçon sauve ta série une semaine où tu fais moins de 2 séances. Tu ne perds jamais de niveau en l'achetant.")
        }
        .sheet(isPresented: $regles) { SerieRegles().presentationDetents([.medium, .large]) }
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
struct SerieRegles: View {
    var body: some View {
        NavigationStack {
            List {
                Section("La série") {
                    Text("2 séances valides dans la semaine (lundi à dimanche) gardent la série. Une séance est valide quand au moins la moitié des étapes sont faites.")
                    Text("3 séances : +\(Series.bonus3) XP. 4 séances : +\(Series.bonus4) XP et une flamme dorée la semaine suivante.")
                    Text("Au plus \(Series.plafondSemaine) XP par semaine, bonus compris.")
                }
                Section("Sauver la série") {
                    Text("Glaçon : sauve une semaine manquée, tout seul. Tu en gagnes un toutes les 2 semaines à 3 séances ou plus, ou tu l'achètes \(Series.prixGlacon) XP. \(Series.maxGlacons) au plus.")
                    Text("Rattrapage : sans glaçon, une séance le lundi ou le mardi compte pour la semaine manquée.")
                    Text("Décharge : toutes les \(Series.rythmeDecharge) semaines, une semaine allégée est proposée ; acceptée, elle protège la série.")
                    Text("Vacances et blessure : une absence de 4 jours ou plus dans la semaine protège la série.")
                }
                Section("La flamme") {
                    Text("Elle grandit sur 3 semaines, puis change de couleur toutes les 3 semaines. Braises, étincelles puis rayons s'ajoutent, jusqu'à la flamme légendaire à 52 semaines.")
                }
            }
            .navigationTitle("Règles de la série")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
