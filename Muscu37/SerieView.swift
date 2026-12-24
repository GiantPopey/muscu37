import SwiftUI

/// Badge de la flamme en haut à droite de la photo de profil (dans l'en-tête des trois onglets) :
/// petite flamme et nombre de jours. Toucher ouvre la feuille de la flamme. En danger, la flamme clignote.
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
                    .opacity(s.etat == .faible ? (clignote ? 1 : 0.45) : 1)
                Text("\(s.jours)").font(.system(size: max(10, size * 0.22), weight: .heavy).monospacedDigit())
                    .foregroundStyle(s.jours == 0 ? T.sub : T.ink)
                    .fixedSize()
            }
            .padding(.leading, size * 0.05).padding(.trailing, size * 0.1).padding(.vertical, size * 0.02)
            .background(Capsule().fill(.white).shadow(color: .black.opacity(0.18), radius: 2, y: 1))
            // Zone de toucher plus large que le dessin
            .padding(6).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: "Flamme : \(s.jours) jour(s)"))
        .accessibilityIdentifier("serie")
        // Pas d'animation sans fin pendant les tests du robot
        .onAppear { if s.etat == .faible, !Store.isUITest { withAnimation(.easeInOut(duration: 0.9).repeatForever()) { clignote = true } } }
    }
}

/// Feuille de la flamme : grande flamme, séances des 7 derniers jours, bonus de la semaine, glaçons, frise et règles
struct SerieSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SerieCard()
                    Text("28 derniers jours").sectionLabel()
                    SerieFrise().padding(14).card()
                    SerieRegles.contenu.padding(14).card()
                }
                .padding(16)
            }
            .background(T.bg)
            .navigationTitle("Ta flamme")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
        }
    }
}

/// Quatre semaines (lundi → dimanche), la semaine en cours en bas ; aujourd'hui entouré en pointillé
struct SerieFrise: View {
    @Environment(Store.self) private var store

    var body: some View {
        let s = store.serie
        let cal = Series.calendrier
        // Index d'aujourd'hui dans la frise (elle finit dimanche)
        let auj = 21 + (cal.component(.weekday, from: store.maintenant()) + 5) % 7
        let sym = Calendar.current.veryShortStandaloneWeekdaySymbols
        let noms = Array(sym[1...]) + [sym[0]]
        VStack(spacing: 6) {
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { i in Text(noms[i]).font(.caption2.weight(.bold)).foregroundStyle(T.sub).frame(maxWidth: .infinity) }
            }
            ForEach(0..<4, id: \.self) { w in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { d in
                        let i = w * 7 + d
                        pastille(i < s.frise.count && i <= auj ? s.frise[i] : .vide, aujourdhui: i == auj).frame(maxWidth: .infinity)
                    }
                }
            }
            HStack(spacing: 12) {
                legende(.seance, L("séance")); legende(.glace, L("glaçon")); legende(.pause, L("pause")); legende(.rattrapage, L("rattrapage"))
            }
            .font(.caption2).foregroundStyle(T.sub).padding(.top, 4)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "\(s.frise.filter { $0 == .seance || $0 == .rattrapage }.count) séances sur les 28 derniers jours"))
        .accessibilityIdentifier("serie-frise")
    }

    @ViewBuilder private func pastille(_ j: Serie.Jour, aujourdhui: Bool = false) -> some View {
        let fond: Color = switch j {
        case .seance: T.accent
        case .rattrapage: Color(hex: 0xF08A24)   // orange : ni une séance ordinaire, ni un glaçon
        case .glace: Color(hex: 0x4D8DF0)
        case .pause: T.ok
        case .vide: aujourdhui ? .clear : T.line.opacity(0.5)
        }
        ZStack {
            Circle().fill(fond)
            if aujourdhui { Circle().strokeBorder(T.accent, style: StrokeStyle(lineWidth: 2, dash: [3, 2])) }
            switch j {
            case .rattrapage: Image(systemName: "arrow.uturn.backward").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
            case .glace: Image(systemName: "snowflake").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
            case .pause: Image(systemName: "pause.fill").font(.system(size: 9, weight: .bold)).foregroundStyle(.white)
            default: EmptyView()
            }
        }
        .frame(width: 26, height: 26)
    }
    private func legende(_ j: Serie.Jour, _ t: String) -> some View {
        HStack(spacing: 3) { pastille(j).scaleEffect(0.5).frame(width: 13, height: 13); Text(t) }
    }
}

/// Haut de la feuille : flamme, jours, séances des 7 derniers jours et échéance, bonus de la semaine, glaçons et décharge
struct SerieCard: View {
    @Environment(Store.self) private var store
    @State private var achat = false

    var body: some View {
        let s = store.serie
        let p = store.progression
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 14) {
                // Immobile pendant le coach (écran caché dessous) : pas de calcul pour rien
                FlammeView(palier: s.palier, taille: s.taille, etat: s.flamme, anime: !CoachEngine.shared.active)
                    .frame(width: 96, height: 156)
                VStack(alignment: .leading, spacing: 4) {
                    Text(titre(s)).font(.title3.weight(.heavy)).foregroundStyle(T.ink)
                        .accessibilityIdentifier("serie-titre")
                    Text(detail(s)).font(.footnote).foregroundStyle(T.sub).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("serie-detail")
                }
                Spacer(minLength: 0)
            }
            Divider()
            ligne(s.sept == 0 ? Text("**Flamme** · aucune séance sur 7 jours")
                  : s.sept > 1 ? Text("**Flamme** · \(s.sept) séances sur 7 jours") : Text("**Flamme** · 1 séance sur 7 jours"), points: 2, faits: s.sept)
            if let e = echeance(s) {
                Text(e.texte).font(.footnote.weight(e.rouge ? .bold : .regular)).foregroundStyle(e.rouge ? T.accent : T.sub)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("serie-echeance")
            }
            Divider()
            ligne(s.cetteSemaine == 0 ? Text("**Bonus de la semaine** · aucune séance")
                  : s.cetteSemaine > 1 ? Text("**Bonus de la semaine** · \(s.cetteSemaine) séances") : Text("**Bonus de la semaine** · 1 séance"),
                  points: 4, faits: s.cetteSemaine)
            Text("+\(Series.bonus3) XP à 3 séances, +\(Series.bonus4) XP à 4 (lundi → dimanche)").font(.footnote).foregroundStyle(T.sub)
            if let d = s.dechargeProposee, !s.enDecharge {
                Button {
                    store.accepterDecharge(d)
                } label: {
                    Label("Semaine de décharge : charges allégées, flamme en pause", systemImage: "leaf.fill")
                        .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered).tint(T.ok)
                .accessibilityIdentifier("serie-decharge")
            }
            Divider()
            HStack(spacing: 10) {
                HStack(spacing: 3) {
                    ForEach(0..<Series.maxGlacons, id: \.self) { i in
                        Image(systemName: "snowflake").font(.subheadline.weight(.bold))
                            .foregroundStyle(i < s.glacons ? Color(hex: 0x3A8DDE) : T.line)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(String(localized: "\(s.glacons) glaçons sur \(Series.maxGlacons)"))
                Text(s.glacons == 0 ? L("Aucun glaçon") : s.glacons == 1 ? L("1 glaçon") : String(localized: "\(s.glacons) glaçons"))
                    .font(.caption).foregroundStyle(T.sub)
                Spacer()
                if s.glacons < Series.maxGlacons {
                    // Se remplit de bleu avec les XP gagnés dans le rang ; plein : on peut l'acheter
                    let part = min(1, max(0, Double(p.xpDuRang) / Double(Series.prixGlacon)))
                    Button { achat = true } label: {
                        Text("Glaçon · \(Series.prixGlacon) XP").font(.caption.weight(.bold))
                            .foregroundStyle(part >= 1 ? .white : Color(hex: 0x123A7A))
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background {
                                GeometryReader { g in
                                    Color(hex: 0xCDE0FC)
                                    Color(hex: 0x4D8DF0).frame(width: g.size.width * part)
                                }
                                .clipShape(Capsule())
                            }
                    }
                        .buttonStyle(.plain)
                        .disabled(!store.peutAcheterGlacon(p, s))
                        .accessibilityIdentifier("serie-acheter-glacon")
                }
            }
            // Un achat ne fait jamais perdre de rang : dire combien il manque
            if s.glacons < Series.maxGlacons, !store.peutAcheterGlacon(p, s) {
                Text("Possible dès \(Series.prixGlacon) XP gagnés dans ton rang (tu en as \(p.xpDuRang))")
                    .font(.caption2).foregroundStyle(T.sub).frame(maxWidth: .infinity, alignment: .trailing)
                    .accessibilityIdentifier("serie-glacon-attente")
            }
        }
        .padding(14).card()
        .confirmationDialog("Acheter un glaçon pour \(Series.prixGlacon) XP ?", isPresented: $achat, titleVisibility: .visible) {
            Button("Acheter") { store.acheterGlacon(); Relances.reschedule(store) }
            Button("Annuler", role: .cancel) {}
        } message: {
            let apres = Rewards.niveau(p.xp - Series.prixGlacon)
            if apres < p.level { Text("Si ta flamme décroche sans rattrapage possible, un glaçon la protège 5 jours. Tu passeras au niveau \(apres), sans perdre ton rang.") }
            else { Text("Si ta flamme décroche sans rattrapage possible, un glaçon la protège 5 jours. Tu gardes ton niveau.") }
        }
    }

    private func ligne(_ t: Text, points: Int, faits: Int) -> some View {
        HStack {
            t.font(.subheadline).foregroundStyle(T.ink)
            Spacer()
            HStack(spacing: 5) {
                ForEach(0..<points, id: \.self) { i in Circle().fill(i < faits ? T.accent : T.line).frame(width: 10, height: 10) }
            }
            .accessibilityHidden(true)
        }
    }

    private func jour(_ d: Date) -> String { d.formatted(.dateTime.weekday(.wide).day()) }

    private func titre(_ s: Serie) -> String {
        let j = s.jours == 1 ? L("1 jour") : String(localized: "\(s.jours) jours")
        switch s.etat {
        case .eteinte: return L("Pas encore de flamme")
        case .braise: return L("Flamme éteinte")
        case .faible: return String(localized: "\(j) · en danger")
        case .glace: return String(localized: "\(j) · glacée")
        default: return s.jours >= Series.legendaire ? String(localized: "\(j) · légendaire") : String(localized: "Allumée depuis \(j)")
        }
    }

    private func detail(_ s: Serie) -> String {
        if s.enDecharge { return L("Semaine de décharge : ta flamme est en pause.") }
        switch s.etat {
        case .eteinte, .braise:
            // Une séance sur les 7 derniers jours : la date limite de la suivante
            if let e = s.echeance {
                return s.etat == .eteinte ? String(localized: "Encore une séance d'ici \(jour(e)) pour l'allumer.")
                                          : String(localized: "Encore une séance d'ici \(jour(e)) pour la rallumer. Ton record : \(s.record) jours.")
            }
            return s.etat == .eteinte ? L("2 séances en 7 jours allument ta flamme.")
                                      : String(localized: "2 séances en 7 jours la rallument. Ton record : \(s.record) jours.")
        case .faible: return s.echeance.map { String(localized: "Fais une séance d'ici \($0.formatted(.dateTime.weekday(.wide))) soir pour la sauver.") } ?? ""
        case .glace: return s.echeance.map { String(localized: "Un glaçon protège ta flamme jusqu'à \($0.formatted(.dateTime.weekday(.wide))). Une séance la rallume.") } ?? ""
        case .halo: return depuis(s, L("4 séances la semaine dernière : flamme dorée."))
        case .normale:
            let nom = SerieRegles.couleurs[min(s.palier, SerieRegles.couleurs.count - 1)]
            if s.jours >= Series.legendaire { return depuis(s, L("Toutes les couleurs : flamme légendaire.")) }
            let reste = Series.parPalier - (s.jours - 1) % Series.parPalier
            return depuis(s, String(localized: "flamme \(nom) · couleur suivante dans \(reste) jours"))
        }
    }

    /// « Depuis le 20 décembre · … » : la date de la première séance de la flamme
    private func depuis(_ s: Serie, _ suite: String) -> String {
        guard let d = s.depuis else { return suite }
        return String(localized: "Depuis le \(d.formatted(.dateTime.day().month(.wide))) · \(suite)")
    }

    /// Échéance sous les séances des 7 jours ; en rouge en danger, glacée, ou la veille quand plus aucun filet ne reste
    private func echeance(_ s: Serie) -> (texte: String, rouge: Bool)? {
        guard let e = s.echeance else { return nil }
        switch s.etat {
        case .faible:
            let ensuite = s.glacons > 0 ? L("Ensuite, un glaçon sera utilisé.") : L("Ensuite, ta flamme s'éteint.")
            return (String(localized: "Dernier délai : \(e.formatted(.dateTime.weekday(.wide))) 23 h 59. \(ensuite)"), true)
        case .glace:
            return (String(localized: "Après \(e.formatted(.dateTime.weekday(.wide))), sans séance, ta flamme s'éteint (un seul glaçon par arrêt)."), true)
        case .normale, .halo:
            let demain = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: store.maintenant())) ?? Date()
            let rouge = s.sansFilet && e <= demain
            return (s.manque >= 2 ? String(localized: "Garde ta flamme : 2 séances d'ici \(jour(e))")
                                  : String(localized: "Garde ta flamme : une séance d'ici \(jour(e))"), rouge)
        default: return nil
        }
    }
}

/// Règles de la flamme, en clair
enum SerieRegles {
    /// Nom de chaque palier de couleur (« Flamme rouge »)
    static let couleurs = [L("orange"), L("rouge"), L("bleue"), L("violette"), L("bleue et violette"), L("or et rouge"),
                           L("verte et bleue"), L("rose et violette"), L("or, rouge et violette"), L("bleue, violette et rose"),
                           L("verte, or et rouge"), L("turquoise, bleue et violette"), L("rose, or et blanc"), L("violette, rouge et or"),
                           L("bleue, verte et or"), L("à quatre couleurs"), L("à cinq couleurs"), L("légendaire")]

    static var contenu: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Comment ça marche").font(.headline).foregroundStyle(T.ink)
            Text("2 séances valides sur les 7 derniers jours gardent ta flamme (une par jour au plus). Elle grandit d'un jour chaque jour. Une séance est valide quand au moins la moitié des étapes sont faites.")
            Text("Rattrapage : sous 2 séances, ta flamme est en danger 2 jours ; une séance la sauve (une fois tous les 14 jours). Il faut ensuite 2 nouvelles séances dans les 7 jours.")
            Text("Glaçon : sinon, il protège ta flamme 5 jours (un seul par arrêt). Tu en gagnes un toutes les 2 semaines à 3 séances ou plus, ou tu l'achètes \(Series.prixGlacon) XP gagnés dans ton rang (le niveau peut baisser, jamais le rang). \(Series.maxGlacons) au plus.")
            Text("Pause : les jours d'absence (vacances, blessure) et d'une semaine de décharge acceptée ne comptent pas. Une décharge est proposée tous les \(Series.rythmeDecharge) jours.")
            Text("Bonus de la semaine").font(.headline).foregroundStyle(T.ink).padding(.top, 4)
            Text("Du lundi au dimanche : 3 séances +\(Series.bonus3) XP, 4 séances +\(Series.bonus4) XP et une flamme dorée la semaine suivante. Au plus \(Series.plafondSemaine) XP par semaine, bonus compris.")
            Text("Les couleurs").font(.headline).foregroundStyle(T.ink).padding(.top, 4)
            Text("Elle grandit sur \(Series.parPalier) jours, puis change de couleur tous les \(Series.parPalier) jours, jusqu'à la flamme légendaire à \(Series.legendaire) jours.")
        }
        .font(.subheadline).foregroundStyle(T.sub)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Écran de la flamme en grand, après la séance qui l'allume, la sauve, la rallume ou change sa couleur
struct SerieFete: Identifiable, Equatable {
    let id = UUID()
    var titre: String
    var detail: String

    /// Ce qui mérite une fête entre l'état d'avant la séance et celui d'après (nil : rien à fêter)
    static func entre(_ avant: Serie, _ apres: Serie) -> SerieFete? {
        guard apres.etat == .normale || apres.etat == .halo else { return nil }
        if apres.jours >= Series.legendaire && avant.jours < Series.legendaire {
            return SerieFete(titre: L("Flamme légendaire"), detail: String(localized: "\(apres.jours) jours : ta flamme a toutes les couleurs."))
        }
        if avant.etat == .faible {
            return SerieFete(titre: L("Flamme sauvée"), detail: L("Cette séance compte pour la période ratée. 2 nouvelles séances dans les 7 jours la gardent."))
        }
        if avant.etat == .glace {
            return SerieFete(titre: L("Flamme rallumée"), detail: L("Le glaçon a tenu. 2 nouvelles séances dans les 7 jours la gardent."))
        }
        if avant.etat == .eteinte || avant.etat == .braise {
            return SerieFete(titre: L("Flamme allumée"), detail: L("2 séances sur 7 jours : garde ce rythme pour la faire grandir."))
        }
        if apres.palier > avant.palier {
            return SerieFete(titre: L("Nouvelle couleur"), detail: String(localized: "\(apres.jours) jours : ta flamme change de couleur."))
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
                Text("\(s.jours)").font(.system(size: 64, weight: .heavy).monospacedDigit()).foregroundStyle(.white)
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
