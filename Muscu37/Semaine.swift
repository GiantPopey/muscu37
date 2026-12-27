import SwiftUI

/// Défi d'une semaine : une charge que les ressentis disent prête, sinon deux échauffements
struct Defi: Codable, Equatable {
    var ex: String?
    var fmt: String?
    var de: Double?
    var kg: Double?

    /// Données importées : exercice et charge plausibles
    var propre: Bool { ex == nil || (ex!.count <= 80 && (fmt?.count ?? 99) <= 40 && kg.flatMap(Store.clampKg) != nil) }

    /// Réussi avec les séances de cette semaine-là : charge tenue sur toutes les séries, sans étape bâclée ni déclarée après coup
    func reussi(_ logs: [LogItem]) -> Bool {
        guard let ex, let fmt, let kg else { return logs.filter { ($0.warm ?? 0) > 0 }.count >= 2 }
        return logs.contains { $0.entries.contains { $0.ex == ex && $0.fmt == fmt && $0.result == "ok" && $0.fast != true && $0.decl != true && $0.late != true && $0.recordKg >= kg } }
    }

    var texte: String {
        guard let ex, let kg else { return L("Fais ton échauffement avant 2 séances cette semaine.") }
        guard let de else { return String(localized: "\(P.name(ex)) : passe à \(nf(kg)) kg.") }
        return String(localized: "\(P.name(ex)) : passe de \(nf(de)) à \(nf(kg)) kg.")
    }
}

/// Une semaine et son disque : gagné avec 3 séances valides, bord doré si le défi est réussi
struct SemaineDisque: Identifiable, Equatable {
    static let seances = 3
    /// Lundi « aaaa-mm-jj »
    let id: String
    let faites: Int
    let or: Bool
    var gagne: Bool { faites >= Self.seances }
    var numero: Int { Series.calendrier.component(.weekOfYear, from: D.date(id)) }
}

/// Disque gagné, ou bord doré ajouté à un disque déjà gagné
struct DisqueGagne: Identifiable, Equatable {
    var id: String { semaine.id }
    let semaine: SemaineDisque
    let nouveau: Bool
}

extension Store {
    /// Toutes les semaines où il y a eu une séance valide, la plus récente d'abord
    func semaines(_ logs: [LogItem]? = nil) -> [SemaineDisque] {
        let logs = logs ?? data.logs
        let par = Dictionary(grouping: logs) { Series.cle(D.date($0.date)) }
        return Series.parSemaine(logs).map { k, v in SemaineDisque(id: k, faites: v.count, or: data.defis[k]?.reussi(par[k] ?? []) ?? false) }.sorted { $0.id > $1.id }
    }

    func semaineEnCours(_ toutes: [SemaineDisque]) -> SemaineDisque {
        let k = Series.cle(maintenant())
        return toutes.first { $0.id == k } ?? SemaineDisque(id: k, faites: 0, or: data.defis[k]?.reussi(data.logs.filter { Series.cle(D.date($0.date)) == k }) ?? false)
    }

    /// Choisit le défi de la semaine, une fois. Il vient des conseils de charge : rien de plus lourd que ce que l'app propose déjà.
    func choisirDefi() {
        let k = Series.cle(maintenant())
        guard data.defis[k] == nil else { return }
        // Les 3 prochaines séances, avec leur vraie semaine : le défi peut se réussir avant dimanche
        let jours = P.days, i = jours.firstIndex { $0.id == nextDayId() } ?? 0, w = week
        let a = (i..<(i + SemaineDisque.seances)).lazy.flatMap { n in
            self.advices(day: jours[n % jours.count], week: n < jours.count ? w : (w == "A" ? "B" : "A"))
        }.first { $0.to > $0.from && !P.cardioEx.contains($0.ex) }
        data.defis[k] = a.map { Defi(ex: $0.ex, fmt: $0.fmt, de: $0.from, kg: $0.to) } ?? Defi()
        save()
    }

    /// Ce que la séance `l` vient de changer pour le disque de sa semaine
    func disqueGagne(_ l: LogItem) -> DisqueGagne? {
        let k = Series.cle(D.date(l.date))
        guard let s = semaines().first(where: { $0.id == k }), s.gagne else { return nil }
        let avant = semaines(data.logs.filter { $0.id != l.id }).first { $0.id == k }
        if avant?.gagne != true { return DisqueGagne(semaine: s, nouveau: true) }
        return s.or && avant?.or != true ? DisqueGagne(semaine: s, nouveau: false) : nil
    }
}

/// Disque d'une semaine : la couleur et le dessin dépendent du numéro de la semaine
struct DisqueView: View {
    let numero: Int
    var or = false
    /// Pas encore gagné : le contour seul
    var vide = false
    private static let teintes: [(UInt32, UInt32)] = [(0xF2B705, 0x0B0B0C), (0x1D63B8, 0xFFFFFF), (0x0B0B0C, 0xFFD36B), (0x1F8F4A, 0xFFFFFF),
                                                      (0xD7193F, 0xFFFFFF), (0x6D28D9, 0xFFFFFF), (0xE8E8E4, 0xD7193F), (0xC2571A, 0xFFFFFF)]

    var body: some View {
        Canvas { ctx, s in
            let c = CGPoint(x: s.width / 2, y: s.height / 2), u = min(s.width, s.height) / 200
            func cercle(_ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: c.x - r * u, y: c.y - r * u, width: 2 * r * u, height: 2 * r * u)) }
            guard !vide else {
                ctx.stroke(cercle(94), with: .color(Color(hex: 0xBDBDB8)), style: StrokeStyle(lineWidth: 4 * u, dash: [9 * u, 9 * u]))
                ctx.stroke(cercle(15), with: .color(Color(hex: 0xBDBDB8)), lineWidth: 4 * u)
                return
            }
            let (fond, trait) = Self.teintes[numero % 8], f = Color(hex: fond), k = Color(hex: trait)
            ctx.fill(cercle(98), with: .color(or ? Color(hex: 0xD9A514) : Color(hex: 0xD4D4CF)))
            if or { ctx.stroke(cercle(96.5), with: .color(Color(hex: 0xFFE89A)), lineWidth: 3 * u) }
            ctx.fill(cercle(88), with: .color(f))
            ctx.stroke(cercle(76), with: .color(k.opacity(0.6)), lineWidth: 2 * u)
            motif(ctx, c, u, k, cercle)
            ctx.fill(cercle(32), with: .color(f))
            ctx.stroke(cercle(32), with: .color(k), lineWidth: 2 * u)
            ctx.draw(Text("S\(numero)").font(.system(size: 15 * u, weight: .heavy)).foregroundStyle(k), at: CGPoint(x: c.x, y: c.y - 15 * u))
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 10 * u, y: c.y - 4 * u, width: 20 * u, height: 20 * u)), with: .color(T.bg))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel(vide ? Text("Disque de la semaine \(numero), pas encore gagné") : or ? Text("Disque de la semaine \(numero), bord doré") : Text("Disque de la semaine \(numero)"))
    }

    private func motif(_ ctx: GraphicsContext, _ c: CGPoint, _ u: CGFloat, _ k: Color, _ cercle: (CGFloat) -> Path) {
        func tourne(_ n: Int, _ dessin: (GraphicsContext, Int) -> Void) {
            for i in 0..<n {
                var g = ctx
                g.translateBy(x: c.x, y: c.y)
                g.rotate(by: .degrees(Double(i) * 360 / Double(n)))
                g.scaleBy(x: u, y: u)
                dessin(g, i)
            }
        }
        switch numero % 4 {
        case 0:
            let p = Path { p in
                p.addArc(center: .zero, radius: 62, startAngle: .degrees(-116), endAngle: .degrees(-64), clockwise: false)
                p.addArc(center: .zero, radius: 40, startAngle: .degrees(-64), endAngle: .degrees(-116), clockwise: true)
                p.closeSubpath()
            }
            tourne(3) { g, _ in g.fill(p, with: .color(.black.opacity(0.22))) }
        case 1: tourne(24) { g, i in g.fill(Path(roundedRect: CGRect(x: -2, y: -66, width: 4, height: i % 2 == 0 ? 22 : 13), cornerRadius: 2), with: .color(k.opacity(0.75))) }
        case 2: tourne(5) { g, _ in
            let r = Path(ellipseIn: CGRect(x: -13, y: -67, width: 26, height: 26))
            g.fill(r, with: .color(.black.opacity(0.2))); g.stroke(r, with: .color(k), lineWidth: 2)
        }
        default: for r in [62.0, 54, 46] { ctx.stroke(cercle(r), with: .color(k.opacity(0.55)), lineWidth: 3 * u) }
        }
    }
}

/// Rangs : le disque de la semaine, le défi, et l'accès à la collection
struct SemaineCarte: View {
    @Environment(Store.self) private var store
    let voir: () -> Void

    var body: some View {
        let toutes = store.semaines(), s = store.semaineEnCours(toutes), d = store.data.defis[s.id], n = toutes.filter(\.gagne).count, reste = SemaineDisque.seances - s.faites
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                DisqueView(numero: s.numero, or: s.or, vide: !s.gagne).frame(width: 72)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Disque de la semaine").font(.headline.weight(.heavy))
                    Text(s.gagne ? L("Gagné. Le prochain t'attend lundi.") : reste == 1 ? L("Encore 1 séance pour le gagner.") : String(localized: "Encore \(reste) séances pour le gagner."))
                        .font(.subheadline).foregroundStyle(T.sub).accessibilityIdentifier("disque-semaine")
                    HStack(spacing: 5) {
                        ForEach(0..<SemaineDisque.seances, id: \.self) { i in Capsule().fill(i < s.faites ? T.accent : T.line).frame(height: 7) }
                    }
                    .padding(.top, 5).accessibilityHidden(true)
                }
            }
            if let d {
                Divider()
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: s.or ? "checkmark.seal.fill" : "target").font(.title3.weight(.bold)).foregroundStyle(s.or ? T.ok : T.accent).frame(width: 26)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(s.or ? L("Défi réussi : bord doré") : L("Ton défi")).font(.subheadline.weight(.bold))
                        Text(d.texte).font(.subheadline)
                        if !s.or {
                            Text(d.ex == nil ? L("Réussi, il dore le bord de ton disque.") : L("Tes ressentis disent que tu es prêt. Réussi, il dore le bord de ton disque ; trop lourd, garde ta charge."))
                                .font(.footnote).foregroundStyle(T.sub)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .combine).accessibilityIdentifier("defi")
            }
            if n > 0 {
                Divider()
                Button(action: voir) {
                    HStack { Text("Mes disques").font(.subheadline.weight(.bold)); Spacer(); Text("\(n)").foregroundStyle(T.sub); Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(T.sub) }
                        .foregroundStyle(T.ink).frame(minHeight: 30).contentShape(Rectangle())
                }
                .buttonStyle(Nu()).accessibilityIdentifier("mes-disques")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(16).card()
        .onAppear { store.choisirDefi() }
    }
}

/// Collection : un disque par semaine gagnée
struct DisquesView: View {
    @Environment(Store.self) private var store
    var body: some View {
        let gagnes = store.semaines().filter(\.gagne)
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 18) {
                ForEach(gagnes) { s in
                    VStack(spacing: 6) {
                        DisqueView(numero: s.numero, or: s.or)
                        Text(D.date(s.id).formatted(.dateTime.day().month(.abbreviated).year(.twoDigits))).font(.caption).foregroundStyle(T.sub)
                    }
                }
            }
            .padding(16).card().padding(16)
        }
        .background(T.bg)
        .navigationTitle("Mes disques")
    }
}

/// Le disque arrive en roulant
struct DisqueGagneView: View {
    let gain: DisqueGagne
    let fini: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pose = ExerciseAnimation.figee
    @State private var texte = ExerciseAnimation.figee

    var body: some View {
        let s = gain.semaine
        VStack(spacing: 10) {
            Spacer()
            DisqueView(numero: s.numero, or: s.or).frame(width: 260)
                .rotationEffect(.degrees(pose ? 0 : -430)).offset(x: pose ? 0 : -420)
                .shadow(color: .black.opacity(0.18), radius: 14, y: 10)
            VStack(spacing: 6) {
                Text(gain.nouveau ? L("Disque gagné") : L("Bord doré gagné")).font(.largeTitle.weight(.heavy)).foregroundStyle(T.ink).accessibilityIdentifier("disque-gagne")
                Text(gain.nouveau ? (s.or ? String(localized: "\(s.faites) séances cette semaine, et défi réussi") : String(localized: "\(s.faites) séances cette semaine")) : L("Défi de la semaine réussi"))
                    .font(.headline).foregroundStyle(T.sub)
            }
            .multilineTextAlignment(.center).padding(.top, 18).opacity(texte ? 1 : 0).offset(y: texte ? 0 : 12)
            Spacer()
            Button("Continuer", action: fini).buttonStyle(PrimaryButton(color: T.ink)).accessibilityIdentifier("disque-continuer")
        }
        .padding(.horizontal, 22).padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(T.bg.ignoresSafeArea())
        .accessibilityAddTraits(.isModal)
        .task {
            SoundKit.shared.jackpot()
            guard !pose else { return }
            guard Prefs.rewardAnim, !reduceMotion else { pose = true; texte = true; return Haptics.success() }
            withAnimation(.spring(response: 0.95, dampingFraction: 0.72)) { pose = true }
            try? await Task.sleep(for: .seconds(0.6))
            Haptics.success()
            withAnimation(.easeOut(duration: 0.35)) { texte = true }
        }
    }
}
