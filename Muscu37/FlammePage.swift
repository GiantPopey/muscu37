import SwiftUI

/// Feuille de la flamme : la flamme et ce qui l'attend, le glaçon, le calendrier, puis le bonus et les règles
struct SerieSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    FlammeCarte().guideCible(.flamme)
                    GlaconCarte()
                    FlammeCalendrier().padding(14).card()
                    BonusCarte()
                    SerieRegles.contenu.padding(14).card()
                }
                .padding(16)
            }
            .background(T.bg)
            .guide(.flamme)
            .navigationTitle("Ta flamme")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
        }
    }
}

/// Grande flamme, jours, échéance ; puis sa taille d'avant, celle d'aujourd'hui et la prochaine, avec sa date
struct FlammeCarte: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui

    var body: some View {
        let s = store.serie
        VStack(spacing: 6) {
            // Immobile pendant le coach (écran caché dessous) : pas de calcul pour rien
            FlammeView(palier: s.palier, taille: s.taille, etat: s.flamme, anime: !CoachEngine.shared.active)
                .frame(width: 180, height: 290)
                // Le dessin garde de la place pour la plus grande taille : on la retire aux petites
                .padding(.top, [-105, -65, -20][min(s.taille, 2)]).padding(.bottom, -32)
                .frame(maxWidth: .infinity)
                .background(EllipticalGradient(colors: [Flamme.paliers[s.palier].m[0].opacity(allumee(s) ? 0.2 : 0), .clear], center: .center, startRadiusFraction: 0.05, endRadiusFraction: 0.5))
            Text(titre(s)).font(.title2.weight(.heavy)).foregroundStyle(T.ink).accessibilityIdentifier("serie-titre")
            Text(detail(s)).font(.subheadline).foregroundStyle(T.sub).accessibilityIdentifier("serie-detail")
            if let e = echeance(s) {
                Text(e).font(.footnote.weight(.bold)).foregroundStyle(T.accent).accessibilityIdentifier("serie-echeance")
            }
            if allumee(s) { tailles(s).padding(.top, 8) }
            if s.enSursis, let o = store.openSession() {
                Button("Reprendre la séance") { ui.jour = o.day; ui.tab = 0; ui.showSerie = false }
                    .buttonStyle(PrimaryButton(color: T.accent)).padding(.top, 10).accessibilityIdentifier("serie-reprendre")
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(16).card()
    }

    private func allumee(_ s: Serie) -> Bool { !s.enSursis && (s.etat == .normale || s.etat == .halo) && s.jours > 0 }

    /// Une taille de plus tous les 7 jours, une couleur de plus tous les 21
    private func tailles(_ s: Serie) -> some View {
        let noms = [L("Petite"), L("Moyenne"), L("Grande")]
        let n = (s.jours - 1) / 7, legende = Series.legendaire / 7
        let suite = s.jours >= Series.legendaire ? [legende - 1, legende] : n == 0 ? [0, 1, 2] : [n - 1, n, n + 1]
        return HStack(alignment: .bottom) {
            ForEach(suite, id: \.self) { k in
                let ici = k == min(n, legende), h = [44.0, 60, 78][k >= legende ? 2 : k % 3]
                VStack(spacing: 4) {
                    FlammeView(palier: k >= legende ? 17 : k / 3, taille: 2, etat: .normale, anime: false).frame(width: h * 0.62, height: h)
                        .opacity(k > n ? 0.35 : 1)
                    Text(ici ? L("Tu es ici") : k < n ? noms[k % 3] : date(k * 7 + 1 - s.jours))
                        .font(.caption.weight(ici ? .heavy : .regular)).foregroundStyle(ici ? T.accent : T.sub).lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func date(_ n: Int, long: Bool = false) -> String {
        let d = Calendar.current.date(byAdding: .day, value: n, to: store.maintenant()) ?? Date()
        return long ? d.formatted(.dateTime.weekday(.wide).day().month(.wide)) : d.formatted(.dateTime.weekday(.abbreviated).day())
    }

    private func jour(_ d: Date) -> String { d.formatted(.dateTime.weekday(.wide).day()) }

    private func titre(_ s: Serie) -> String {
        let j = s.jours == 1 ? L("1 jour") : String(localized: "\(s.jours) jours")
        if s.enSursis { return String(localized: "\(j) · en sursis") }
        switch s.etat {
        case .eteinte: return L("Pas encore de flamme")
        case .braise: return L("Flamme éteinte")
        case .faible: return String(localized: "\(j) · en danger")
        case .glace: return String(localized: "\(j) · glacée")
        default: return s.jours >= Series.legendaire ? String(localized: "\(j) · légendaire") : String(localized: "\(j) sans lâcher")
        }
    }

    private func detail(_ s: Serie) -> String {
        if s.enSursis { return L("Ta séance commencée hier la garde.") }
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
        case .normale, .halo:
            if s.jours >= Series.legendaire { return L("Toutes les couleurs : flamme légendaire.") }
            // Une taille de plus tous les 7 jours ; après la grande, la petite de la couleur suivante
            let reste = 7 - (s.jours - 1) % 7, quand = date(reste, long: true), couleur = s.taille == 2
            if reste == 1 { return couleur ? L("Demain, ta flamme change de couleur.") : L("Demain, ta flamme grandit.") }
            return couleur ? String(localized: "Plus que \(reste) jours : \(quand), ta flamme change de couleur.")
                           : String(localized: "Plus que \(reste) jours : \(quand), ta flamme grandit.")
        }
    }

    /// Dernier jour pour s'entraîner sans que la flamme baisse ou s'éteigne
    private func echeance(_ s: Serie) -> String? {
        if s.enSursis { return L("Termine-la et enregistre-la.") }
        guard let e = s.echeance else { return nil }
        switch s.etat {
        case .faible:
            let ensuite = s.glacons > 0 ? L("Ensuite, un glaçon sera utilisé.") : L("Ensuite, ta flamme s'éteint.")
            return String(localized: "Dernier délai : \(e.formatted(.dateTime.weekday(.wide))) 23 h 59. \(ensuite)")
        case .glace: return String(localized: "Après \(e.formatted(.dateTime.weekday(.wide))), sans séance, ta flamme s'éteint (un seul glaçon par arrêt).")
        case .normale, .halo:
            return s.manque >= 2 ? String(localized: "2 séances d'ici \(jour(e)) pour la garder") : String(localized: "Séance d'ici \(jour(e)) pour la garder")
        default: return nil
        }
    }
}

/// Prendre un glaçon : seul l'objet est en relief, avec la flamme protégée dedans
struct GlaconCarte: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    @State private var achat = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let s = store.serie, p = store.progression
        let plein = s.glacons >= Series.maxGlacons, possible = store.peutAcheterGlacon(p, s)
        Button { achat = true } label: {
            HStack(spacing: 13) {
                cube
                VStack(alignment: .leading, spacing: 2) {
                    Text(plein ? L("Glaçons au complet") : possible ? L("Prendre un glaçon") : L("Bientôt un glaçon")).font(.headline).foregroundStyle(T.ink)
                    Text(s.glacons == 0 ? L("Protège ta flamme 5 jours") : s.glacons == 1 ? L("1 en réserve · protège 5 jours") : String(localized: "\(s.glacons) en réserve · 5 jours chacun"))
                        .font(.footnote).foregroundStyle(T.sub).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
                if possible {
                    Text("\(Series.prixGlacon) XP").font(.subheadline.weight(.bold)).foregroundStyle(.white).fixedSize()
                        .padding(.horizontal, 15).frame(height: 36).background(Capsule().fill(T.ink))
                } else if !plein {
                    // Un achat ne fait jamais perdre de rang : seuls les XP gagnés dans le rang comptent
                    VStack(alignment: .trailing, spacing: 5) {
                        Text("\(p.xpDuRang) / \(Series.prixGlacon)").font(.footnote.weight(.bold).monospacedDigit()).foregroundStyle(T.sub)
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color(hex: 0xE3EDFB))
                            Capsule().fill(Color(hex: 0x4D8DF0)).frame(width: 74 * min(1, max(0, Double(p.xpDuRang) / Double(Series.prixGlacon))))
                        }
                        .frame(width: 74, height: 6)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Possible dès \(Series.prixGlacon) XP gagnés dans ton rang (tu en as \(p.xpDuRang))"))
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 8).contentShape(Rectangle()).card()
        }
        .buttonStyle(SansGrise())
        .disabled(!possible)
        .accessibilityIdentifier("serie-acheter-glacon")
        // Ouverte par « Prendre un glaçon » dans la notification : la question d'achat vient tout de suite, rien n'est dépensé sans réponse
        .onChange(of: ui.acheterGlacon, initial: true) { _, oui in if oui { ui.acheterGlacon = false; if possible { achat = true } } }
        .confirmationDialog("Acheter un glaçon pour \(Series.prixGlacon) XP ?", isPresented: $achat, titleVisibility: .visible) {
            Button("Acheter") { store.acheterGlacon(); Haptics.success(); Relances.reschedule(store) }
            Button("Annuler", role: .cancel) {}
        } message: {
            let apres = Rewards.niveau(p.xp - Series.prixGlacon)
            if apres < p.level { Text("Si ta flamme décroche sans rattrapage possible, un glaçon la protège 5 jours. Tu passeras au niveau \(apres), sans perdre ton rang.") }
            else { Text("Si ta flamme décroche sans rattrapage possible, un glaçon la protège 5 jours. Tu gardes ton niveau.") }
        }
    }

    /// Un rayon passe sur le glaçon toutes les 4 secondes
    private var cube: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || FlammeView.figee || Store.isUITest)) { tl in
            let u = tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 4) / 1.1
            Image("glacon").resizable().scaledToFit()
                .overlay {
                    if u < 1, !FlammeView.figee {
                        LinearGradient(colors: [.clear, .white.opacity(0.85), .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: 22, height: 100).rotationEffect(.degrees(20)).offset(x: -50 + 100 * u)
                    }
                }
                .mask(Image("glacon").resizable().scaledToFit())
        }
        .frame(width: 62, height: 62)
        .shadow(color: Color(hex: 0x2860AA).opacity(0.25), radius: 5, y: 4)
        .accessibilityHidden(true)
    }
}

/// Pas encore achetable : la carte reste lisible au lieu de pâlir
private struct SansGrise: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.opacity(configuration.isPressed ? 0.7 : 1) }
}

/// Quatre semaines datées (lundi → dimanche), la semaine en cours en rose, aujourd'hui cerclé
struct FlammeCalendrier: View {
    @Environment(Store.self) private var store

    var body: some View {
        let s = store.serie, cal = Series.calendrier, now = store.maintenant()
        // Index d'aujourd'hui (le calendrier finit dimanche)
        let auj = 21 + (cal.component(.weekday, from: now) + 5) % 7
        let sym = Calendar.current.veryShortStandaloneWeekdaySymbols, noms = Array(sym[1...]) + [sym[0]]
        VStack(spacing: 4) {
            HStack {
                Text("Tes 4 dernières semaines").font(.headline).foregroundStyle(T.ink)
                Spacer()
                Text("Aujourd'hui, \(now.formatted(.dateTime.weekday(.wide).day()))").font(.footnote.weight(.semibold)).foregroundStyle(T.accent)
            }
            .lineLimit(1).minimumScaleFactor(0.7)
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { i in Text(noms[i]).font(.caption2.weight(.bold)).foregroundStyle(T.sub).frame(maxWidth: .infinity) }
            }
            .padding(.top, 6)
            ForEach(0..<4, id: \.self) { w in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { d in
                        let i = w * 7 + d, date = cal.date(byAdding: .day, value: i - auj, to: now) ?? now
                        jour(i < s.frise.count && i <= auj ? s.frise[i] : .vide, cal.component(.day, from: date), aujourdhui: i == auj, venir: i > auj).frame(maxWidth: .infinity)
                    }
                }
                .padding(.vertical, 3)
                .background(Capsule().fill(w == 3 ? T.accentSoft : .clear))
            }
            let autres = [(Serie.Jour.glace, L("glaçon")), (.pause, L("pause")), (.rattrapage, L("rattrapage"))].filter { a in s.frise.contains(a.0) }
            if !autres.isEmpty {
                HStack(spacing: 14) {
                    ForEach(autres, id: \.1) { a in HStack(spacing: 4) { Circle().fill(couleur(a.0)).frame(width: 10, height: 10); Text(a.1) } }
                }
                .font(.caption2).foregroundStyle(T.sub).padding(.top, 4)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "\(s.frise.filter { $0 == .seance || $0 == .rattrapage }.count) séances sur les 28 derniers jours"))
        .accessibilityIdentifier("serie-frise")
    }

    private func couleur(_ j: Serie.Jour) -> Color {
        switch j {
        case .seance: T.accent
        case .rattrapage: Color(hex: 0xF08A24)   // orange : ni une séance ordinaire, ni un glaçon
        case .glace: Color(hex: 0x4D8DF0)
        case .pause: T.ok
        case .vide: .clear
        }
    }
    private func jour(_ j: Serie.Jour, _ n: Int, aujourdhui: Bool, venir: Bool) -> some View {
        let plein = j != .vide
        return Text("\(n)").font(.footnote.weight(plein || aujourdhui ? .heavy : .regular).monospacedDigit())
            .foregroundStyle(plein ? .white : aujourdhui ? T.accent : venir ? Color(hex: 0xA9A9AE) : T.ink)
            .frame(width: 30, height: 30)
            .background(Circle().fill(plein ? couleur(j) : aujourdhui ? .white : .clear))
            .overlay { if aujourdhui { Circle().strokeBorder(plein ? .white : T.accent, lineWidth: 2).padding(plein ? 1.5 : 0) } }
    }
}

/// Bonus de la semaine et semaine de décharge
struct BonusCarte: View {
    @Environment(Store.self) private var store
    var body: some View {
        let s = store.serie
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                (s.cetteSemaine == 0 ? Text("**Bonus de la semaine** · aucune séance")
                 : s.cetteSemaine > 1 ? Text("**Bonus de la semaine** · \(s.cetteSemaine) séances") : Text("**Bonus de la semaine** · 1 séance"))
                    .font(.subheadline).foregroundStyle(T.ink)
                Spacer()
                HStack(spacing: 5) {
                    ForEach(0..<4, id: \.self) { i in Circle().fill(i < s.cetteSemaine ? T.accent : T.line).frame(width: 10, height: 10) }
                }
                .accessibilityHidden(true)
            }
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
        }
        .padding(14).card()
    }
}
