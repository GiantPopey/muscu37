import SwiftUI

/// Feuille de la flamme : la flamme et ce qui l'attend, la décharge, le glaçon, le calendrier ; bonus et règles à part
struct SerieSheet: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let s = store.serie
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    FlammeCarte()
                    DechargeCarte()
                    // Séance d'hier en cours : la terminer suffit, rien à acheter
                    if !s.enSursis { GlaconCarte() }
                    FlammeCalendrier().padding(.horizontal, 14).padding(.vertical, 14).card()
                    NavigationLink { ReglesFlamme() } label: {
                        HStack {
                            Text("Comment ça marche").font(.headline).foregroundStyle(T.ink)
                            Spacer()
                            Image(systemName: "chevron.right").font(.subheadline.weight(.semibold)).foregroundStyle(Color(hex: 0xB4B4B9))
                        }
                        .padding(.horizontal, 18).frame(minHeight: 54).contentShape(Rectangle()).card()
                    }
                    .buttonStyle(Nu()).accessibilityIdentifier("serie-regles")
                }
                .padding(.horizontal, 20).padding(.vertical, 12)
            }
            .background(T.bg)
            .navigationTitle("Ta flamme")
            .navigationBarTitleDisplayMode(.inline)
            .croix { dismiss() }
            .retourGlisse()
        }
        .onDisappear { ui.acheterGlacon = false }
    }
}

/// La flamme en grand. Le dessin garde de la place pour la plus grande taille : on la retire aux petites
struct GrandeFlamme: View {
    let palier: Int, taille: Int, etat: FlammeEtat
    var anime = true
    var body: some View {
        FlammeView(palier: palier, taille: taille, etat: etat, anime: anime)
            .frame(width: 160, height: 250)
            .padding(.top, etat == .braise ? -170 : [-90, -56, -18][min(max(taille, 0), 2)]).padding(.bottom, -28)
            .frame(maxWidth: .infinity)
    }
}

/// Grande flamme, une phrase pour l'état, une en rouge pour quoi faire ; puis sa taille d'avant, celle d'aujourd'hui et la prochaine
struct FlammeCarte: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui

    var body: some View {
        let s = store.serie
        VStack(spacing: 6) {
            // Immobile pendant le coach (écran caché dessous) : pas de calcul pour rien
            GrandeFlamme(palier: s.palier, taille: s.taille, etat: dessin(s), anime: !CoachEngine.shared.active).opacity(enPause(s) ? 0.75 : 1)
            Text(titre(s)).font(.title.weight(.heavy)).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.6).accessibilityIdentifier("serie-titre")
            if let d = detail(s) { Text(d).font(.callout).foregroundStyle(T.sub).accessibilityIdentifier("serie-detail") }
            if let e = echeance(s) { Text(e).font(.callout.weight(.bold)).foregroundStyle(T.accent).accessibilityIdentifier("serie-echeance") }
            if allumee(s) { tailles(s).padding(.top, 12) }
            if s.enSursis, let o = store.openSession() {
                Button("Reprendre la séance") { ui.jour = o.day; ui.tab = 0; ui.showSerie = false }
                    .buttonStyle(PrimaryButton()).padding(.top, 8).accessibilityIdentifier("serie-reprendre")
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(16).card()
    }

    private func allumee(_ s: Serie) -> Bool { !s.enSursis && !s.enDecharge && (s.etat == .normale || s.etat == .halo) && s.jours > 0 }
    private func enPause(_ s: Serie) -> Bool { !s.enSursis && s.enDecharge && (s.etat == .normale || s.etat == .halo) }
    /// En sursis, la séance d'hier la garde : elle reste dessinée comme hier
    private func dessin(_ s: Serie) -> FlammeEtat {
        var hier = s
        hier.enSursis = false
        return hier.flamme
    }

    /// Une taille de plus tous les 7 jours, une couleur de plus tous les 21
    private func tailles(_ s: Serie) -> some View {
        let noms = [L("Petite"), L("Moyenne"), L("Grande")]
        let n = (s.jours - 1) / 7, legende = Series.legendaire / 7
        let suite = s.jours >= Series.legendaire ? [legende - 1, legende] : n == 0 ? [0, 1, 2] : [n - 1, n, n + 1]
        return HStack(alignment: .bottom) {
            ForEach(suite, id: \.self) { k in
                let ici = k == min(n, legende), h = [36.0, 48, 60][k >= legende ? 2 : k % 3]
                VStack(spacing: 6) {
                    FlammeView(palier: k >= legende ? 17 : k / 3, taille: 2, etat: .normale, anime: false).frame(width: h * 0.62, height: h)
                        .opacity(k > n ? 0.35 : 1)
                    Text(ici ? L("Tu es ici") : k < n ? noms[k % 3] : jour(dans(k * 7 + 1 - s.jours)))
                        .font(.subheadline.weight(ici ? .bold : .regular)).foregroundStyle(ici ? T.ink : T.sub).lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func dans(_ n: Int) -> Date { Calendar.current.date(byAdding: .day, value: n, to: store.maintenant()) ?? Date() }
    private func jour(_ d: Date) -> String { d.formatted(.dateTime.weekday(.wide).day()) }

    private func titre(_ s: Serie) -> String {
        let j = s.jours == 1 ? L("1 jour") : String(localized: "\(s.jours) jours")
        if s.enSursis { return String(localized: "\(j), en sursis") }
        if enPause(s) { return String(localized: "\(j), en pause") }
        switch s.etat {
        case .eteinte: return L("Pas encore de flamme")
        case .braise: return L("Ta flamme est éteinte")
        case .faible: return String(localized: "\(j), en danger")
        case .glace: return String(localized: "\(j), glacée")
        default: return s.jours >= Series.legendaire ? String(localized: "\(j), légendaire") : String(localized: "\(j) sans lâcher")
        }
    }

    private func detail(_ s: Serie) -> String? {
        if s.enSursis { return L("La séance commencée hier la garde.") }
        if enPause(s) { return L("Semaine de décharge : charges allégées, et ta flamme t'attend.") }
        switch s.etat {
        case .eteinte: return s.echeance == nil ? nil : L("Une séance faite.")
        case .braise: return String(localized: "Ton record est gardé : \(s.record) jours.")
        case .faible: return s.glacons > 0 ? L("Une séance la sauve.") : L("Une séance la sauve, sinon elle s'éteint.")
        case .glace: return s.echeance.map { String(localized: "Un glaçon la protège jusqu'à \($0.formatted(.dateTime.weekday(.wide))).") }
        case .normale, .halo:
            if s.jours >= Series.legendaire { return L("Toutes les couleurs : flamme légendaire.") }
            // Une taille de plus tous les 7 jours ; après la grande, la petite de la couleur suivante
            let reste = 7 - (s.jours - 1) % 7, quand = jour(dans(reste)), couleur = s.taille == 2
            if reste == 1 { return couleur ? L("Elle change de couleur demain.") : L("Elle grandit demain.") }
            return couleur ? String(localized: "Elle change de couleur \(quand).") : String(localized: "Elle grandit \(quand).")
        }
    }

    /// Ce qu'il faut faire, et le dernier jour pour le faire
    private func echeance(_ s: Serie) -> String? {
        if s.enSursis || enPause(s) { return nil }
        let quand = s.echeance.map(jour)
        switch s.etat {
        // Une séance sur les 7 derniers jours : la date limite de la suivante
        case .eteinte: return quand.map { String(localized: "Encore une d'ici \($0) pour l'allumer") } ?? L("2 séances en 7 jours l'allument")
        case .braise: return quand.map { String(localized: "Encore une d'ici \($0) pour la rallumer") } ?? L("2 séances en 7 jours la rallument")
        case .faible: return s.echeance.map { String(localized: "Avant \($0.formatted(.dateTime.weekday(.wide))) soir, 23 h 59") }
        case .glace: return L("Une séance la rallume")
        case .normale, .halo:
            return quand.map { s.manque >= 2 ? String(localized: "2 séances d'ici \($0) pour la garder") : String(localized: "Séance d'ici \($0) pour la garder") }
        }
    }
}

/// Semaine de décharge : en cours, ou proposée avec son bouton pour l'accepter
struct DechargeCarte: View {
    @Environment(Store.self) private var store
    var body: some View {
        let s = store.serie
        if s.enDecharge || s.dechargeProposee != nil {
            HStack(spacing: 13) {
                Image(systemName: "leaf.fill").font(.callout.weight(.medium)).foregroundStyle(T.ok).frame(width: 36, height: 36).background(Circle().fill(T.okSoft))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Semaine de décharge").font(.headline).foregroundStyle(T.ink)
                    Text(s.enDecharge ? L("Jusqu'à dimanche. Tes jours sont gardés.") : L("Dès lundi : charges allégées, flamme en pause."))
                        .font(.subheadline).foregroundStyle(T.sub).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if let d = s.dechargeProposee, !s.enDecharge {
                    Button { store.accepterDecharge(d); Haptics.success() } label: { PiluleNoire(texte: L("Accepter")) }
                        .buttonStyle(Nu()).accessibilityIdentifier("serie-decharge")
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 12).frame(minHeight: 74).card()
        }
    }
}

private struct PiluleNoire: View {
    let texte: String
    var body: some View {
        Text(texte).font(.subheadline.weight(.bold)).foregroundStyle(.white).fixedSize().padding(.horizontal, 14).frame(minHeight: 36).background(Capsule().fill(T.ink))
    }
}

/// Glaçon : ce qui est en réserve, l'achat, ou ce qui manque pour le prochain
struct GlaconCarte: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    @State private var achat = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let s = store.serie, p = store.progression
        let plein = s.glacons >= Series.maxGlacons, possible = store.peutAcheterGlacon(p, s)
        Button { achat = true } label: {
            HStack(spacing: 14) {
                cube
                VStack(alignment: .leading, spacing: 2) {
                    Text(titre(s, possible: possible)).font(.headline).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.7)
                    Text(detail(s, possible: possible)).font(.subheadline).foregroundStyle(T.sub).fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if possible { PiluleNoire(texte: "\(Series.prixGlacon) XP") }
                else if plein { RondEtat(etat: .fait) }
                else if s.etat != .faible || s.glacons == 0 { manque(p) }
            }
            .padding(.horizontal, 14).padding(.vertical, 10).frame(minHeight: 74).contentShape(Rectangle()).card()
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

    private func titre(_ s: Serie, possible: Bool) -> String {
        if s.glacons >= Series.maxGlacons { return String(localized: "\(s.glacons) glaçons prêts") }
        if s.etat == .faible, s.glacons > 0 { return L("Glaçon") }
        if !possible { return L("Bientôt un glaçon") }
        return s.glacons > 0 ? L("1 glaçon prêt") : L("Glaçon")
    }

    private func detail(_ s: Serie, possible: Bool) -> String {
        if s.etat == .faible, s.glacons > 0, let e = s.echeance {
            let j = e.formatted(.dateTime.weekday(.wide))
            return s.glacons > 1 ? String(localized: "Le premier sert après \(j)") : String(localized: "1 en réserve, sert après \(j)")
        }
        if s.glacons >= Series.maxGlacons { return String(localized: "5 jours chacun, \(Series.maxGlacons) au plus") }
        if s.glacons == 0 { return L("Protège 5 jours") }
        return possible ? L("Sert tout seul si tu t'arrêtes") : L("1 en réserve")
    }

    /// Un achat ne fait jamais perdre de rang : seuls les XP gagnés dans le rang comptent
    private func manque(_ p: Progression) -> some View {
        VStack(alignment: .trailing, spacing: 6) {
            Text("\(p.xpDuRang) / \(Series.prixGlacon) XP").font(.footnote.weight(.bold).monospacedDigit()).foregroundStyle(T.sub).fixedSize()
            ZStack(alignment: .leading) {
                Capsule().fill(Color(hex: 0xE3EDFB))
                Capsule().fill(Color(hex: 0x2F6FDB)).frame(width: 84 * min(1, max(0, Double(p.xpDuRang) / Double(Series.prixGlacon))))
            }
            .frame(width: 84, height: 7)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Possible dès \(Series.prixGlacon) XP gagnés dans ton rang (tu en as \(p.xpDuRang))"))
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
        .frame(width: 52, height: 52)
        .accessibilityHidden(true)
    }
}

/// Pas encore achetable : la carte reste lisible au lieu de pâlir
private struct SansGrise: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.opacity(configuration.isPressed ? 0.7 : 1) }
}

/// Quatre semaines datées (lundi → dimanche), aujourd'hui cerclé, jours glacés en bleu
struct FlammeCalendrier: View {
    @Environment(Store.self) private var store

    var body: some View {
        let s = store.serie, cal = Series.calendrier, now = store.maintenant()
        // Index d'aujourd'hui (le calendrier finit dimanche)
        let auj = 21 + (cal.component(.weekday, from: now) + 5) % 7
        let sym = Calendar.current.veryShortStandaloneWeekdaySymbols, noms = Array(sym[1...]) + [sym[0]]
        VStack(spacing: 4) {
            Text("Tes 4 dernières semaines").font(.headline).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 4)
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
        case .glace: Color(hex: 0xCFE3FB)
        case .pause: T.ok
        case .vide: .clear
        }
    }
    private func jour(_ j: Serie.Jour, _ n: Int, aujourdhui: Bool, venir: Bool) -> some View {
        let plein = j != .vide, encre: Color = j == .glace ? Color(hex: 0x1D4F9E) : .white
        return Text("\(n)").font(.callout.weight(.semibold).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.5)
            .foregroundStyle(plein ? encre : aujourdhui ? T.accent : venir ? Color(hex: 0xA9A9AE) : T.ink)
            .frame(width: 36, height: 36)
            .background(Circle().fill(couleur(j)))
            .overlay {
                if aujourdhui { Circle().strokeBorder(j == .glace ? Color(hex: 0x2F6FDB) : plein ? .white : T.accent, lineWidth: 2).padding(plein && j != .glace ? 1.5 : 0) }
            }
    }
}
