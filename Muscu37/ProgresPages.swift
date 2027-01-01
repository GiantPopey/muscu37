import SwiftUI

/// Dates en toutes lettres
enum JourTexte {
    /// « Dimanche 27 décembre »
    static func long(_ d: Date) -> String { majuscule(d.formatted(.dateTime.weekday(.wide).day().month(.wide))) }
    /// « Décembre », ou « Décembre 2025 » une autre année
    static func mois(_ d: Date, _ now: Date) -> String {
        let f = Date.FormatStyle.dateTime.month(.wide)
        return majuscule(d.formatted(Series.calendrier.isDate(d, equalTo: now, toGranularity: .year) ? f : f.year()))
    }
    /// « Aujourd'hui », « Dimanche » depuis moins d'une semaine, sinon la date entière
    static func proche(_ d: Date, _ now: Date) -> String {
        let c = Series.calendrier, n = c.dateComponents([.day], from: c.startOfDay(for: d), to: c.startOfDay(for: now)).day ?? 0
        return n == 0 ? L("Aujourd'hui") : (1...6).contains(n) ? majuscule(d.formatted(.dateTime.weekday(.wide))) : long(d)
    }
    /// « 1 h 21 », « 42 min »
    static func duree(_ t: TimeInterval) -> String {
        let m = Int((t / 60).rounded())
        return m < 60 ? "\(m) min" : String(format: "%d h %02d", m / 60, m % 60)
    }
    /// Premier mot seulement : « capitalized » écrivait « 27 Décembre »
    static func majuscule(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
}

/// Une séance : sa date dans un rond (rouge le haut, noir le bas), son nom, ce qu'on y a fait
struct LigneSeance: View {
    let log: LogItem
    var xp: Int?
    var exercices = true
    var semaine = false

    private var detail: String {
        let n = log.entries.filter { $0.result != "skip" }.count
        var t: [String] = []
        if let d = log.duree { t.append(JourTexte.duree(d)) }
        if exercices || t.isEmpty { t.append(n == 1 ? L("1 exercice") : String(localized: "\(n) exercices")) }
        if let xp { t.append("\(xp) XP") }
        if semaine { t.append(String(localized: "sem. \(log.week)")) }
        return t.joined(separator: " · ")
    }

    var body: some View {
        let d = P.day(log.day)
        LigneJour(date: D.date(log.date), titre: d.titleL, detail: detail, encre: .white, fond: d.upper ? T.accent : T.ink) { Chevron() }
    }
}

struct LigneJour<Fin: View>: View {
    let date: Date
    let titre: String, detail: String
    let encre: Color, fond: Color
    var contour = Color.clear
    @ViewBuilder let fin: () -> Fin

    var body: some View {
        HStack(spacing: 13) {
            Text("\(Calendar.current.component(.day, from: date))").font(.callout.weight(.bold)).foregroundStyle(encre)
                .lineLimit(1).minimumScaleFactor(0.5).frame(width: 44, height: 44)
                .background(Circle().fill(fond)).overlay(Circle().strokeBorder(contour, lineWidth: 2))
                .accessibilityLabel(JourTexte.long(date))
            VStack(alignment: .leading, spacing: 2) {
                Text(titre).font(.body.weight(.semibold)).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.75)
                Text(detail).font(.subheadline).foregroundStyle(T.sub).lineLimit(2).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
            fin()
        }
        .frame(minHeight: 62).contentShape(Rectangle())
    }
}

// MARK: Toutes les séances

struct SeancesPage: View {
    @Environment(Store.self) private var store
    @State private var aSupprimer: LogItem?
    @State private var aModifier: LogItem?

    var body: some View {
        let mois = Dictionary(grouping: store.sortedLogs) { String($0.date.prefix(7)) }
        List {
            if mois.isEmpty { Text("Aucune séance pour l'instant.").foregroundStyle(T.sub) }
            ForEach(mois.keys.sorted(by: >), id: \.self) { k in
                Section { ForEach(mois[k] ?? []) { l in ligne(l) } } header: { Text(JourTexte.mois(D.date(k + "-01"), store.maintenant())).sectionLabel() }
            }
        }
        .listStyle(.insetGrouped)
        .pageProgres(L("Toutes les séances"))
        .deleteLogConfirmation($aSupprimer, store: store)
        .sheet(item: $aModifier) { l in LogEditor(log: l).environment(store) }
    }

    /// Toucher : ouvrir la séance ; glisser à gauche : la supprimer, après confirmation
    private func ligne(_ l: LogItem) -> some View {
        Button { aModifier = l } label: { LigneSeance(log: l, semaine: true) }
            .buttonStyle(.plain)
            .accessibilityIdentifier("toutes-" + l.id)
            .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
            .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
            .swipeActions { Button("Supprimer", role: .destructive) { aSupprimer = l } }
    }
}

// MARK: Repas

/// Repas de Santé pour le jour choisi dans le calendrier
struct RepasPage: View {
    @Environment(Store.self) private var store
    let jour: Date
    let repas: Sante.Nutrition?

    static func titre(_ jour: Date, _ now: Date) -> String {
        Series.calendrier.isDate(jour, inSameDayAs: now) ? L("Repas du jour") : String(localized: "Repas du \(jour.formatted(.dateTime.day().month(.abbreviated)))")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Depuis Santé").sectionLabel()
                    Spacer()
                    Info("Repas", "Repris de Santé (ex. CalAI, si son partage vers Santé est activé). Chaque barre montre la part des calories.")
                }
                .padding(.horizontal, 4)
                Group {
                    if let n = repas, !n.isEmpty { chiffres(n) } else {
                        Text(vide).foregroundStyle(T.sub).padding(18).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .card()
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
        }
        .pageProgres(Self.titre(jour, store.maintenant()))
    }

    private var vide: String {
        !Sante.enabled ? L("Relie Santé dans ton profil pour voir tes repas ici.")
            : Series.calendrier.isDate(jour, inSameDayAs: store.maintenant()) ? L("Aucun repas enregistré dans Santé aujourd'hui.") : L("Aucun repas enregistré dans Santé ce jour-là.")
    }

    private func chiffres(_ n: Sante.Nutrition) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            (Text(Int(n.kcal.rounded()).formatted()).font(.system(.largeTitle, weight: .heavy)) + Text(verbatim: " kcal").font(.body).foregroundColor(T.sub))
                .monospacedDigit().padding(.top, 14).padding(.bottom, 4)
            macro(L("Protéines"), n.protein, part: n.protein * 4 / max(n.kcal, 1), T.accent)
            Divider()
            macro(L("Glucides"), n.carbs, part: n.carbs * 4 / max(n.kcal, 1), T.ink)
            Divider()
            macro(L("Lipides"), n.fat, part: n.fat * 9 / max(n.kcal, 1), Color(hex: 0x8E8E93))
        }
        .padding(.horizontal, 18).padding(.bottom, 6)
    }

    private func macro(_ nom: String, _ g: Double, part: Double, _ c: Color) -> some View {
        VStack(spacing: 9) {
            HStack {
                Text(nom).fontWeight(.semibold)
                Spacer()
                Text("\(Int(g.rounded()))").bold().monospacedDigit() + Text(verbatim: " g").foregroundColor(T.sub)
            }
            BarreFine(part: part, couleur: c)
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}

/// Côte à côte, ou l'un sous l'autre sur un petit iPhone ou avec de grands textes
struct CoteACote<A: View, B: View>: View {
    /// Un chiffre et sa note : l'un contre l'autre, sur la même ligne d'écriture ; sinon chacun à un bord
    var colle = false
    @ViewBuilder let a: () -> A
    @ViewBuilder let b: () -> B
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: colle ? .firstTextBaseline : .center, spacing: 10) {
                a().lineLimit(1).fixedSize()
                if !colle { Spacer(minLength: 0) }
                b()
                if colle { Spacer(minLength: 0) }
            }
            VStack(alignment: .leading, spacing: 6) { a(); b() }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Barre pleine à `part` (0 à 1) ; `trait` : l'objectif au milieu
struct BarreFine: View {
    let part: Double
    var couleur = T.accent
    var hauteur: CGFloat = 8
    var trait = false
    var body: some View {
        GeometryReader { g in
            Capsule().fill(Color(hex: 0xEAEAE6))
                .overlay(alignment: .leading) { Capsule().fill(couleur).frame(width: part > 0 ? max(hauteur, g.size.width * min(part, 1)) : 0) }
                .overlay { if trait { Rectangle().fill(T.ink).frame(width: 2, height: hauteur + 6) } }
        }
        .frame(height: hauteur)
        .accessibilityHidden(true)
    }
}

/// Rien à montrer encore : un axe vide, et comment le remplir
struct CarteVide: View {
    let titre: String, texte: String
    var body: some View {
        HStack(spacing: 18) {
            Canvas { c, s in
                var axe = Path(), trait = Path()
                axe.move(to: CGPoint(x: 2, y: 2)); axe.addLine(to: CGPoint(x: 2, y: s.height - 2)); axe.addLine(to: CGPoint(x: s.width - 2, y: s.height - 2))
                trait.move(to: CGPoint(x: 12, y: 42)); trait.addLine(to: CGPoint(x: 30, y: 28)); trait.addLine(to: CGPoint(x: 44, y: 36)); trait.addLine(to: CGPoint(x: 68, y: 10))
                let gris = GraphicsContext.Shading.color(Color(hex: 0xCFCFCA))
                c.stroke(axe, with: gris, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                c.stroke(trait, with: gris, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round, dash: [5, 6]))
            }
            .frame(width: 76, height: 56).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(titre).font(.headline).foregroundStyle(T.ink)
                Text(texte).font(.subheadline).foregroundStyle(T.sub)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .frame(minHeight: 72).padding(18)
        .accessibilityElement(children: .combine)
    }
}
