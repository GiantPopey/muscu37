import SwiftUI

extension Store {
    /// Étapes pas encore faites, ou laissées en partie : d'abord celles qui suivent l'étape `i`, puis celles laissées avant elle
    func etapesRestantes(_ day: Day, _ week: String, apres i: Int) -> [Int] {
        let d = draft(day.id, week), b = day.blocks(week)
        let r = b.indices.filter { $0 != i && (d.gardees.contains($0) || !stepDone(b[$0], fmt: P.fmt(b[$0], upper: day.upper, week: week), d)) }
        return r.filter { $0 > i } + r.filter { $0 < i }
    }

    /// Charge d'un exercice prévu : notée pour cette séance, sinon la dernière
    func charge(_ x: String, _ fmt: String, _ day: String, _ week: String) -> Binding<Double?> {
        let k = x + "|" + fmt
        return Binding(get: { let d = self.draft(day, week); return d.kg[k] ?? self.startKg(self.actual(x, d), fmt) },
                       set: { var d = self.draft(day, week); d.kg[k] = $0.flatMap(Store.clampKg); self.setDraft(d, day, week) })
    }
}

/// Fin d'étape : le ressenti, puis l'étape suivante dans la même feuille
struct FinEtapeSheet: View {
    @Environment(Store.self) private var store
    let target: FeelTarget
    let ui: UIState
    let ressenti: (Int) -> Void
    /// « Fin » : terminer la séance depuis l'accueil
    let terminer: () -> Void
    /// nil : retour à l'accueil
    let fini: (Int?) -> Void
    @State private var suivante: Int?
    @State private var bandeau: Banner?

    var body: some View {
        let day = P.day(target.day)
        if let i = suivante {
            EtapeSuivanteView(day: day, week: target.week, block: i, autres: store.etapesRestantes(day, target.week, apres: target.block).filter { $0 != i },
                              bandeau: bandeau, choisir: { suivante = $0 }, terminer: terminer, fini: fini)
        } else {
            StepFeelSheet(target: target) { xp in
                ressenti(xp)
                bandeau = ui.banner
                guard let i = store.etapesRestantes(day, target.week, apres: target.block).first else { fini(nil); return }
                withAnimation(.snappy) { suivante = i }
            }
            .interactiveDismissDisabled()
        }
    }
}

/// Entre deux étapes : l'écran se vide pendant 2 min, le temps de souffler, de boire et d'aller à la machine.
/// À la fin, ou en touchant l'écran, l'étape démarre ; « + 30 s » donne du temps.
struct EtapeSuivanteView: View {
    @Environment(Store.self) private var store
    let day: Day
    let week: String
    let block: Int
    let autres: [Int]
    var bandeau: Banner?
    let choisir: (Int) -> Void
    var terminer: () -> Void = {}
    let fini: (Int?) -> Void
    static let duree: Double = 120
    /// « Indique la charge » touché : ouvre le clavier de cet exercice
    @State private var demandes: [String: Int] = [:]
    /// « Machine prise ? » : la liste des autres étapes, le décompte attend ; « Revenir à l'accueil » agit une fois la liste fermée
    @State private var liste = false
    @State private var accueil = false
    @State private var change = false
    @State private var fin = Date().addingTimeInterval(Self.duree)
    @State private var total = Self.duree
    /// Charge en cours de saisie, ou liste ouverte : le décompte attend
    @State private var suspendu: Double?
    @State private var parti = false
    @State private var ouvert = Date()
    @State private var bandeauVu = true
    @State private var hauteur: CGFloat = 240

    private func reste(_ now: Date) -> Double { ExerciseAnimation.figee ? Self.duree * 0.85 : suspendu ?? max(0, fin.timeIntervalSince(now)) }

    var body: some View {
        let blocks = day.blocks(week), b = blocks[block], fmt = P.fmt(b, upper: day.upper, week: week)
        let manque = store.missingKg(day: day, week: week, block: block)
        GeometryReader { g in
            // Titre, chiffre et consigne dans le liquide ; les cartes et les boutons par-dessus
            let grand = g.size.height > 700, chiffre: CGFloat = grand ? 150 : 104, haut: CGFloat = grand ? 36 : 8
            ZStack(alignment: .top) {
                FondLiquide(reste: reste, total: total, arrete: suspendu != nil) { n, encre, _ in
                    VStack(spacing: 0) {
                        Text("Étape suivante").font(.system(size: 32, weight: .heavy)).lineLimit(1).minimumScaleFactor(0.6).frame(height: 40)
                            .accessibilityIdentifier("etape-suivante")
                        Text(mmss(Double(n))).font(.system(size: chiffre, weight: .heavy).monospacedDigit())
                            .lineLimit(1).minimumScaleFactor(0.5).frame(height: chiffre).accessibilityIdentifier("chrono")
                        Text(consigne(b, manque)).font(.callout.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.7).frame(height: 44)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(encre).multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 20).padding(.top, 52 + haut)
                }
                // Toucher l'écran démarre aussi. Le doigt qui vient de donner le ressenti ne lance pas l'étape.
                Color.clear.contentShape(Rectangle()).onTapGesture { toucher(manque) }.ignoresSafeArea().accessibilityHidden(true)
                VStack(spacing: 0) {
                    entete
                    // Juste la hauteur des cartes ; elles défilent si elles ne tiennent pas (petit iPhone, clavier ouvert)
                    ScrollView {
                        cartes(b, fmt, manque).onGeometryChange(for: CGFloat.self, of: \.size.height) { hauteur = $0 }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(maxHeight: hauteur)
                    .contentShape(Rectangle())
                    .onTapGesture { toucher(manque) }
                    .padding(.top, haut + 40 + chiffre + 44 + (grand ? 28 : 4))
                    Spacer(minLength: 10)
                    boutons.padding(.bottom, grand ? 50 : 10)
                    Button(manque.isEmpty ? "J'y suis" : "Indique la charge") { toucher(manque) }
                        .buttonStyle(PrimaryButton(color: T.ink)).accessibilityIdentifier("demarrer-suivante")
                }
                .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 14)
                if let bandeau, bandeauVu { BannerView(banner: bandeau).transition(.move(edge: .top).combined(with: .opacity)) }
            }
        }
        .sheet(isPresented: $liste, onDismiss: refermer) {
            MachinePrise(day: day, week: week, autres: autres, choisir: { change = true; liste = false; choisir($0) }, accueil: { accueil = true; liste = false })
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .task(id: Attente(fin: fin, suspendu: suspendu != nil, block: block)) { await attendre(manque) }
        .task {
            try? await Task.sleep(for: .seconds(3.5))
            withAnimation(.snappy) { bandeauVu = false }
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            if !parti { Notif.cancel("coach") }
        }
    }

    private struct Attente: Equatable { var fin: Date, suspendu: Bool, block: Int }

    /// Fin du décompte : l'étape démarre. Revenu bien plus tard (téléphone verrouillé), l'écran attend un toucher.
    private func attendre(_ manque: [String]) async {
        Notif.cancel("coach")
        guard suspendu == nil, !ExerciseAnimation.figee else { return }
        let d = fin.timeIntervalSinceNow
        guard d > 0 else { return }
        // Écran verrouillé : la notification joue les 5 dernières secondes, comme pendant un repos du coach
        let compte = Prefs.countdown, long = compte && d > 6
        let nom = MachinePrise.noms(day.blocks(week)[block], store.draft(day.id, week)).joined(separator: " + ")
        Notif.schedule(id: "coach", at: long ? fin.addingTimeInterval(-5) : fin, title: L("Étape suivante"), body: nom,
                       sound: SoundKit.notificationSound(countdown: long), urgent: true)
        var arme = false, parle = false
        // +30 s, charge en cours de saisie, autre étape ou départ avant la fin : le décompte et la voix se taisent
        defer { if arme { SoundKit.shared.cancelCountdown() }; if parle { SoundKit.shared.taire() } }
        // Phrase de début, une fois, juste avant le décompte
        VoixCoach.commencer(day: day.id, week: week)
        let cle = VoixCoach.etape(day.id, week, block), bips: Double = compte ? 5 : 0
        if VoixCoach.debutDit != cle, let p = VoixCoach.phrase(.debut, reste: d - bips) {
            let libre = { fin.timeIntervalSinceNow - bips - p.duree }
            if libre() > VoixCoach.calme { try? await Task.sleep(for: .seconds(libre() - VoixCoach.calme)) }
            guard !Task.isCancelled else { return }
            // Téléphone verrouillé entre-temps : trop tard, rien
            if libre() > 1.2 { parle = true; VoixCoach.debutDit = cle; VoixCoach.dire(p.cle) }
        }
        if compte {
            let avant = fin.timeIntervalSinceNow - 6.2
            if avant > 0 { try? await Task.sleep(for: .seconds(avant)) }
            guard !Task.isCancelled else { return }
            if fin.timeIntervalSinceNow > 0.4 {
                arme = true
                Notif.cancel("coach")
                Notif.schedule(id: "coach", at: fin, title: L("Étape suivante"), body: nom, sound: nil, urgent: true)
                SoundKit.shared.countdown(endingAt: fin)
                for s in stride(from: 5.0, through: 1, by: -1) {
                    let attente = fin.timeIntervalSinceNow - s
                    guard attente > -0.5 else { continue }
                    if attente > 0 { try? await Task.sleep(for: .seconds(attente)) }
                    guard !Task.isCancelled else { return }
                    Haptics.countdown()
                }
            }
        }
        let reste = fin.timeIntervalSinceNow
        if reste > 0 { try? await Task.sleep(for: .seconds(reste)) }
        guard !Task.isCancelled, Date().timeIntervalSince(fin) < 60 else { return }
        // Le son de fin fait partie du décompte, sauf pour la voix
        let joue = arme && Prefs.choice != .voix
        arme = false; parle = false
        Haptics.alert(sound: !joue)
        demarrer(store.missingKg(day: day, week: week, block: block))
    }

    /// Le temps d'écrire la charge ou de choisir une autre étape ne compte pas
    private func suspendre(_ oui: Bool) {
        if oui { suspendu = suspendu ?? reste(Date()) } else if let s = suspendu { fin = Date().addingTimeInterval(max(s, 10)); suspendu = nil }
    }

    /// Liste refermée sans choix alors que le décompte était déjà fini : rien ne démarre tout seul
    private func refermer() {
        if accueil { return fini(nil) }
        if !change, suspendu == 0 { suspendu = nil } else { suspendre(false) }
        change = false
    }

    /// Écran ou bouton touché : l'étape démarre, ou la première charge vide s'ouvre
    private func toucher(_ manque: [String]) {
        guard Date().timeIntervalSince(ouvert) > 0.8 else { return }
        if let m = manque.first { demandes[m, default: 0] += 1 }
        demarrer(manque)
    }

    private func demarrer(_ manque: [String]) {
        guard !parti else { return }
        guard manque.isEmpty else { Haptics.missing(); return }
        parti = true
        fini(block)
    }

    private func consigne(_ b: Block, _ manque: [String]) -> String {
        if let x = manque.first?.components(separatedBy: "|").first { return String(localized: "Indique la charge pour \(P.name(store.actual(x, store.draft(day.id, week))))") }
        return b.kind == .cardio ? L("Va au vélo") : L("Va à la machine et règle ta charge")
    }

    private var entete: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { tl in
            let encre = ExerciseAnimation.figee || reste(tl.date) / max(total, 1) > 0.9 ? Color.white : T.ink
            HStack {
                Button { fini(nil) } label: {
                    Image(systemName: "chevron.down").font(.headline.weight(.medium)).foregroundStyle(T.ink)
                        .frame(width: 44, height: 44).background(Circle().fill(T.card))
                }
                .accessibilityLabel(Text("Revenir à l'accueil")).accessibilityIdentifier("suivante-accueil")
                Spacer()
                VStack(spacing: 1) {
                    Text("Étape \(block + 1)").font(.footnote).foregroundStyle(encre)
                    SessionClock(dayId: day.id, week: week, tint: encre, gras: true)
                }
                Spacer()
                Button("Fin", action: terminer)
                    .font(.subheadline.weight(.heavy)).foregroundStyle(T.ink)
                    .padding(.horizontal, 14).frame(height: 44).background(Capsule().fill(T.card))
                    .accessibilityIdentifier("suivante-fin")
            }
        }
        .frame(height: 44)
    }

    private var boutons: some View {
        HStack(spacing: 10) {
            Button("Machine prise ?") { suspendre(true); liste = true }
                .accessibilityLabel(Text("Machine prise ? Faire une autre étape"))
                .accessibilityIdentifier("autre-etape")
            Button("+30 s") {
                Haptics.tap()
                // Décompte déjà fini : 30 s à partir de maintenant
                fin = max(fin, Date()).addingTimeInterval(30)
                total = max(total, fin.timeIntervalSinceNow)
            }
            .frame(maxWidth: 106)
            .accessibilityIdentifier("suivante-plus-30")
        }
        .buttonStyle(BoutonBlanc(hauteur: 52))
    }

    private func cartes(_ b: Block, _ fmt: String, _ manque: [String]) -> some View {
        VStack(spacing: 10) {
            ForEach(Array(b.ex.enumerated()), id: \.element) { n, x in
                carte(x, ordre: b.ex.count > 1 ? n : nil, fmt: fmt, cardio: b.kind == .cardio, vide: manque.contains(x + "|" + fmt))
            }
        }
    }

    /// Superset : deux petites cartes, dessin à gauche ; exercice seul : une carte large, dessin à droite. Le décompte garde la même taille.
    private func carte(_ x: String, ordre: Int?, fmt: String, cardio: Bool, vide: Bool) -> some View {
        let real = store.actual(x, store.draft(day.id, week))
        return HStack(spacing: 10) {
            if ordre != nil { dessin(real, 80, 78) }
            VStack(alignment: .leading, spacing: ordre == nil ? 14 : 5) {
                HStack(spacing: 8) {
                    if let ordre {
                        Text("\(ordre + 1)").font(.footnote.weight(.heavy)).foregroundStyle(.white)
                            .frame(width: 26, height: 26).background(Circle().fill(T.ink))
                            .accessibilityLabel(ordre == 0 ? L("1 · En premier") : String(localized: "\(ordre + 1) · Ensuite"))
                    }
                    Text(P.name(real, fmt: fmt)).font(ordre == nil ? .title2.weight(.heavy) : .callout.weight(.bold)).foregroundStyle(T.ink)
                        .lineLimit(ordre == nil ? 3 : 1).minimumScaleFactor(0.75)
                }
                HStack(spacing: 8) {
                    if !cardio && !Store.bodyweight.contains(real) {
                        ChargeCapsule(x: x, fmt: fmt, day: day.id, week: week, fond: T.bg, serree: true, vide: vide,
                                      ouvrir: demandes[x + "|" + fmt] ?? 0, saisie: suspendre)
                    }
                    if ordre != nil, P.unCote(real) { Text("1 côté à la fois").font(.caption).foregroundStyle(T.sub).lineLimit(2) }
                }
                if ordre == nil, P.unCote(real) { Text("1 côté à la fois").font(.footnote).foregroundStyle(T.sub) }
            }
            Spacer(minLength: 0)
            if ordre == nil { dessin(real, 136, 158) }
        }
        .padding(.horizontal, ordre == nil ? 20 : 12).padding(.vertical, ordre == nil ? 16 : 9)
        .card()
    }

    @ViewBuilder private func dessin(_ real: String, _ l: CGFloat, _ h: CGFloat) -> some View {
        if ExerciseAnimation.available(real) { ExerciseAnimation(ex: real).frame(width: l, height: h).accessibilityHidden(true) }
        else { Image(systemName: P.icon(real)).font(.system(size: l * 0.36)).foregroundStyle(T.accent).frame(width: l, height: h) }
    }
}

/// « Machine prise ? » : les autres étapes à faire ; celle-ci reste pour plus tard
struct MachinePrise: View {
    @Environment(Store.self) private var store
    let day: Day
    let week: String
    let autres: [Int]
    let choisir: (Int) -> Void
    let accueil: () -> Void

    static func noms(_ b: Block, _ d: Draft) -> [String] { b.ex.map { P.name(Store.shared.actual($0, d), fmt: b.fractionne ? "cardioF" : "cardio") } }

    var body: some View {
        let blocks = day.blocks(week), d = store.draft(day.id, week)
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                Text("Machine prise ?").font(.title.weight(.heavy)).foregroundStyle(T.ink)
                Text(autres.isEmpty ? "C'est la dernière étape à faire." : "Choisis une autre étape. Celle-ci reste pour plus tard.")
                    .font(.subheadline).foregroundStyle(T.sub).fixedSize(horizontal: false, vertical: true)
                if !autres.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(autres, id: \.self) { i in
                            if i != autres.first { Rectangle().fill(T.line).frame(height: 1) }
                            ligne(i, blocks[i], d)
                        }
                    }
                    .padding(.horizontal, 14).card().padding(.top, 14)
                }
            }
            .padding(.horizontal, 20).padding(.top, 30)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            Button("Revenir à l'accueil", action: accueil).buttonStyle(SecondaryButton())
                .padding(.horizontal, 20).padding(.vertical, 12).background(T.bg).accessibilityIdentifier("autre-accueil")
        }
        .background(T.bg)
        .presentationDetents(autres.count > 5 ? [.large] : [.height(250 + 64 * CGFloat(autres.count)), .large])
        .presentationDragIndicator(.visible)
    }

    private func ligne(_ i: Int, _ b: Block, _ d: Draft) -> some View {
        let noms = Self.noms(b, d)
        return Button { Haptics.tap(); choisir(i) } label: {
            HStack(spacing: 12) {
                RondEtat(etat: .aFaire(i + 1))
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(noms, id: \.self) { Text($0).font(.subheadline.weight(.semibold)).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.8) }
                    if b.kind == .cardio { Text(P.subtitle(b, fmt: "cardio")).font(.subheadline).foregroundStyle(T.sub).lineLimit(1).minimumScaleFactor(0.8) }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color(hex: 0xB4B4B9))
            }
            .padding(.vertical, 9).frame(minHeight: 60).contentShape(Rectangle())
        }
        .buttonStyle(Nu())
        .accessibilityLabel(Text("Étape \(i + 1)") + Text(verbatim: ", " + noms.joined(separator: ", ")))
        .accessibilityIdentifier("autre-etape-\(i)")
    }
}
