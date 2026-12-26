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
    /// « Démarrer » touché sans charge : les charges vides s'entourent de rouge
    @State private var rouge = false
    @State private var fin = Date().addingTimeInterval(Self.duree)
    @State private var total = Self.duree
    /// Charge en cours de saisie : le décompte attend
    @State private var suspendu: Double?
    @State private var parti = false
    @State private var ouvert = Date()
    @State private var bandeauVu = true

    private func reste(_ now: Date) -> Double { ExerciseAnimation.figee ? Self.duree * 0.85 : suspendu ?? max(0, fin.timeIntervalSince(now)) }

    var body: some View {
        let blocks = day.blocks(week), b = blocks[block], fmt = P.fmt(b, upper: day.upper, week: week)
        let manque = store.missingKg(day: day, week: week, block: block)
        GeometryReader { g in
            // Titre et chiffre dans le liquide ; les cartes et les boutons par-dessus
            let chiffre = min(150, g.size.height * 0.18)
            ZStack(alignment: .top) {
                FondLiquide(reste: reste, total: total) { n, encre, _ in
                    VStack(spacing: 0) {
                        Text("Étape suivante").font(T.display(46)).foregroundStyle(encre).lineLimit(1).minimumScaleFactor(0.6)
                            .accessibilityIdentifier("etape-suivante")
                        Text(mmss(Double(n))).font(.system(size: chiffre, weight: .heavy).monospacedDigit()).foregroundStyle(encre)
                            .lineLimit(1).minimumScaleFactor(0.5).frame(height: chiffre).accessibilityIdentifier("chrono")
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 16).padding(.top, 60)
                }
                .contentShape(Rectangle())
                // Le doigt qui vient de donner le ressenti ne lance pas l'étape
                .onTapGesture { if Date().timeIntervalSince(ouvert) > 0.8 { demarrer(manque) } }
                VStack(spacing: 0) {
                    entete
                    Spacer(minLength: chiffre + 66)
                    ScrollView {
                        VStack(spacing: 10) {
                            ForEach(Array(b.ex.enumerated()), id: \.element) { n, x in
                                carte(x, ordre: b.ex.count > 1 ? n : nil, fmt: fmt, cardio: b.kind == .cardio, vide: rouge && manque.contains(x + "|" + fmt))
                                    .contentShape(Rectangle())
                                    .onTapGesture { demarrer(manque) }
                            }
                        }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(maxHeight: CGFloat(b.ex.count) * 176)
                    // Entre les cartes et les boutons : l'écran, comme ailleurs
                    .contentShape(Rectangle())
                    .onTapGesture { demarrer(manque) }
                    Spacer(minLength: 8)
                    boutons(manque, blocks)
                }
                .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 8)
                if let bandeau, bandeauVu { BannerView(banner: bandeau).transition(.move(edge: .top).combined(with: .opacity)) }
            }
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
        Notif.schedule(id: "coach", at: fin, title: L("Étape suivante"), body: noms(day.blocks(week)[block]), sound: Prefs.sound ? .default : nil, urgent: true)
        try? await Task.sleep(for: .seconds(d))
        guard !Task.isCancelled, Date().timeIntervalSince(fin) < 60 else { return }
        Haptics.alert()
        demarrer(store.missingKg(day: day, week: week, block: block))
    }

    private func demarrer(_ manque: [String]) {
        guard !parti else { return }
        guard manque.isEmpty else { rouge = true; Haptics.missing(); return }
        parti = true
        fini(block)
    }

    private var entete: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { tl in
            let blanc = !ExerciseAnimation.figee && reste(tl.date) / max(total, 1) > 0.9
            HStack {
                Button { fini(nil) } label: {
                    Image(systemName: "chevron.down").font(.headline.bold()).foregroundStyle(T.ink)
                        .frame(width: 44, height: 44).background(Circle().fill(T.card))
                }
                .accessibilityLabel(Text("Revenir à l'accueil")).accessibilityIdentifier("suivante-accueil")
                Spacer()
                VStack(spacing: 2) {
                    Text("Étape \(block + 1)").sectionLabel(blanc ? .white : T.sub)
                    SessionClock(dayId: day.id, week: week, tint: blanc ? .white : T.sub)
                }
                Spacer()
                Button("Fin", action: terminer)
                    .font(.subheadline.weight(.heavy)).foregroundStyle(T.accent)
                    .padding(.horizontal, 14).frame(height: 44).background(Capsule().fill(T.card))
                    .accessibilityIdentifier("suivante-fin")
            }
        }
        .frame(height: 44)
    }

    private func boutons(_ manque: [String], _ blocks: [Block]) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button("J'y suis, démarrer") { demarrer(manque) }
                    .buttonStyle(OutlineButton())
                    .accessibilityIdentifier("demarrer-suivante")
                Button("+30 s") {
                    Haptics.tap()
                    // Décompte déjà fini : 30 s à partir de maintenant
                    fin = max(fin, Date()).addingTimeInterval(30)
                    total = max(total, fin.timeIntervalSinceNow)
                }
                .font(.headline.weight(.heavy)).foregroundStyle(T.ink).fixedSize()
                .padding(.horizontal, 18).frame(height: 54).background(Capsule().fill(T.card))
                .accessibilityIdentifier("suivante-plus-30")
            }
            Menu {
                ForEach(autres, id: \.self) { i in
                    Button { rouge = false; choisir(i) } label: { Text(P.stepTitle(blocks[i], index: i)); Text(noms(blocks[i])) }
                }
                Button("Revenir à l'accueil", systemImage: "house") { fini(nil) }
            } label: {
                Text("Machine prise ? Faire une autre étape").font(.subheadline.weight(.semibold)).foregroundStyle(T.accent).lineLimit(1).minimumScaleFactor(0.8)
                    .padding(.horizontal, 16).frame(minHeight: 44).background(Capsule().fill(T.card))
            }
            .accessibilityIdentifier("autre-etape")
        }
    }

    private func noms(_ b: Block) -> String {
        let d = store.draft(day.id, week)
        return b.ex.map { P.name(store.actual($0, d)) }.joined(separator: " + ")
    }

    private func carte(_ x: String, ordre: Int?, fmt: String, cardio: Bool, vide: Bool) -> some View {
        let real = store.actual(x, store.draft(day.id, week)), premier = ordre ?? 0 == 0
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 6) {
                if let ordre {
                    Text(premier ? L("1 · En premier") : String(localized: "\(ordre + 1) · Ensuite"))
                        .font(.footnote.weight(.heavy)).foregroundStyle(.white)
                        .padding(.horizontal, 11).padding(.vertical, 5)
                        .background(Capsule().fill(premier ? T.accent : T.ink))
                }
                Text(P.name(real)).font(.title3.weight(.heavy)).foregroundStyle(T.ink).fixedSize(horizontal: false, vertical: true)
                if P.unCote(real) { Text("1 côté à la fois").font(.footnote).foregroundStyle(T.sub) }
                if !cardio && !Store.bodyweight.contains(real) {
                    ChargeCapsule(x: x, fmt: fmt, day: day.id, week: week, fond: T.bg, saisie: { oui in
                        // Le temps d'écrire la charge ne compte pas
                        if oui { suspendu = reste(Date()) } else if let s = suspendu { fin = Date().addingTimeInterval(max(s, 10)); suspendu = nil }
                    })
                        .overlay(Capsule().strokeBorder(T.accent, lineWidth: vide ? 2.5 : 0))
                    if vide { Text("Indique la charge pour lancer le coach").font(.caption.weight(.bold)).foregroundStyle(T.accent) }
                }
            }
            Spacer(minLength: 0)
            if ExerciseAnimation.available(real) {
                ExerciseAnimation(ex: real).frame(width: 112, height: 116)
            } else {
                Image(systemName: P.icon(real)).font(.system(size: 40)).foregroundStyle(T.accent).frame(width: 118)
            }
        }
        .padding(12)
        .card()
    }
}

/// Charge d'un exercice : « − » et « + » changent d'un cran, toucher le poids ouvre le clavier sur place
struct ChargeCapsule: View {
    @Environment(Store.self) private var store
    let x: String, fmt: String, day: String, week: String
    var fond = T.card
    /// Plus étroite, pour tenir à côté des ronds du plein écran
    var serree = false
    /// Dans le coach : la série automatique attend la fin de la saisie (sinon le repos remplace la page, et le texte est perdu)
    var coach: CoachEngine?
    /// Le clavier s'ouvre ou se ferme
    var saisie: ((Bool) -> Void)?
    @State private var suspendue = false
    @State private var saisir = false
    @State private var texte = ""

    var body: some View {
        let kg = store.charge(x, fmt, day, week), v = kg.wrappedValue
        let real = store.actual(x, store.draft(day, week)), cran = P.step(real)
        HStack(spacing: 0) {
            bouton("minus", L("Diminuer la charge") + ", " + P.name(real)) { if let v { kg.wrappedValue = v - cran } }
                // Jamais 0 kg : la prochaine séance perdrait la dernière vraie charge
                .disabled((v ?? 0) <= cran).accessibilityIdentifier("charge-moins-\(x)")
            if !serree { Divider().frame(height: 22) }
            Button { texte = ""; saisir = true } label: {
                Text(v.map { nf($0) + " kg" } ?? "– kg").font(.title3.weight(.bold).monospacedDigit()).foregroundStyle(T.ink)
                    .lineLimit(1).fixedSize().padding(.horizontal, serree ? 2 : 12).frame(minWidth: serree ? 66 : 84, minHeight: 44).contentShape(Rectangle())
            }
            .accessibilityLabel(Text("Charge de \(P.name(real))")).accessibilityValue(v.map { nf($0) + " kg" } ?? "")
            .accessibilityHint(Text("Ouvre le clavier"))
            .accessibilityIdentifier("charge-\(x)")
            if !serree { Divider().frame(height: 22) }
            bouton("plus", L("Augmenter la charge") + ", " + P.name(real)) { kg.wrappedValue = (v ?? 0) + cran }
                .accessibilityIdentifier("charge-plus-\(x)")
        }
        .buttonStyle(.plain)
        .background(Capsule().fill(fond))
        .onChange(of: saisir) { _, ouvert in
            saisie?(ouvert)
            guard let coach else { return }
            if ouvert, coach.autoWork, coach.paused == nil { coach.togglePause(); suspendue = true }
            if !ouvert, suspendue { suspendue = false; if coach.autoWork, coach.paused != nil { coach.togglePause() } }
        }
        .alert(P.name(real), isPresented: $saisir) {
            TextField(v.map { nf($0) } ?? "kg", text: $texte).keyboardType(.decimalPad)
            Button("OK") { if let n = Self.nombre(texte) { kg.wrappedValue = n } }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Nouvelle charge, en kg")
        }
    }

    /// « 22,5 » ou « 22.5 » ; nil si ce n'est pas une charge possible
    static func nombre(_ t: String) -> Double? { Double(t.replacingOccurrences(of: ",", with: ".")).flatMap(Store.clampKg) }

    private func bouton(_ icone: String, _ nom: String, _ action: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); action() } label: {
            Image(systemName: icone).font(.headline.bold()).foregroundStyle(T.accent).frame(width: serree ? 36 : 46, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel(nom)
    }
}
