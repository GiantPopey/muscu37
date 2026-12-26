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
    /// nil : retour à l'accueil
    let fini: (Int?) -> Void
    @State private var suivante: Int?
    @State private var bandeau: Banner?

    var body: some View {
        let day = P.day(target.day)
        if let i = suivante {
            EtapeSuivanteView(day: day, week: target.week, block: i, autres: store.etapesRestantes(day, target.week, apres: target.block).filter { $0 != i },
                              bandeau: bandeau, choisir: { suivante = $0 }, fini: fini)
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

/// Étape suivante : ses exercices en mouvement, dans l'ordre, avec leur charge, pour savoir vers quelle machine aller
struct EtapeSuivanteView: View {
    @Environment(Store.self) private var store
    let day: Day
    let week: String
    let block: Int
    let autres: [Int]
    var bandeau: Banner?
    let choisir: (Int) -> Void
    let fini: (Int?) -> Void
    /// « Démarrer » touché sans charge : les charges vides s'entourent de rouge
    @State private var rouge = false

    var body: some View {
        let blocks = day.blocks(week), b = blocks[block], fmt = P.fmt(b, upper: day.upper, week: week)
        let manque = store.missingKg(day: day, week: week, block: block)
        ScrollView {
            VStack(spacing: 12) {
                if let bandeau { BannerView(banner: bandeau).padding(.horizontal, -16) }
                VStack(spacing: 4) {
                    Text("Étape suivante").font(T.display(38)).foregroundStyle(T.ink)
                        .accessibilityIdentifier("etape-suivante")
                    Text(P.stepTitle(b, index: block)).sectionLabel()
                    Text(P.subtitle(b, fmt: fmt)).font(.footnote).foregroundStyle(T.sub)
                }
                .multilineTextAlignment(.center)
                ForEach(Array(b.ex.enumerated()), id: \.element) { n, x in
                    if n > 0 { Image(systemName: "arrow.down").font(.subheadline.bold()).foregroundStyle(T.sub).accessibilityHidden(true) }
                    carte(x, ordre: b.ex.count > 1 ? n : nil, fmt: fmt, cardio: b.kind == .cardio, vide: rouge && manque.contains(x + "|" + fmt))
                }
            }
            .padding(16)
        }
        .background(T.bg)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 4) {
                Button("J'y suis, démarrer") {
                    if manque.isEmpty { fini(block) } else { rouge = true; Haptics.missing() }
                }
                .buttonStyle(PrimaryButton())
                .accessibilityIdentifier("demarrer-suivante")
                Menu {
                    ForEach(autres, id: \.self) { i in
                        Button { rouge = false; choisir(i) } label: { Text(P.stepTitle(blocks[i], index: i)); Text(noms(blocks[i])) }
                    }
                    Button("Revenir à l'accueil", systemImage: "house") { fini(nil) }
                } label: {
                    Text("Machine prise ? Faire une autre étape").font(.subheadline.weight(.semibold)).foregroundStyle(T.accent)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .accessibilityIdentifier("autre-etape")
            }
            .padding(.horizontal, 16).padding(.top, 8)
            .background(T.bg)
        }
    }

    private func noms(_ b: Block) -> String {
        let d = store.draft(day.id, week)
        return b.ex.map { P.name(store.actual($0, d)) }.joined(separator: " + ")
    }

    private func carte(_ x: String, ordre: Int?, fmt: String, cardio: Bool, vide: Bool) -> some View {
        let real = store.actual(x, store.draft(day.id, week)), premier = ordre ?? 0 == 0
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 8) {
                if let ordre {
                    Text(premier ? L("1 · En premier") : String(localized: "\(ordre + 1) · Ensuite"))
                        .font(.footnote.weight(.heavy)).foregroundStyle(.white)
                        .padding(.horizontal, 11).padding(.vertical, 5)
                        .background(Capsule().fill(premier ? T.accent : T.ink))
                }
                Text(P.name(real)).font(.title3.weight(.heavy)).foregroundStyle(T.ink).fixedSize(horizontal: false, vertical: true)
                if P.unCote(real) { Text("1 côté à la fois").font(.footnote).foregroundStyle(T.sub) }
                if !cardio && !Store.bodyweight.contains(real) {
                    ChargeCapsule(x: x, fmt: fmt, day: day.id, week: week, fond: T.bg)
                        .overlay(Capsule().strokeBorder(T.accent, lineWidth: vide ? 2.5 : 0))
                    if vide { Text("Indique la charge pour lancer le coach").font(.caption.weight(.bold)).foregroundStyle(T.accent) }
                }
            }
            Spacer(minLength: 0)
            if ExerciseAnimation.available(real) {
                ExerciseAnimation(ex: real).frame(width: 118, height: 140)
            } else {
                Image(systemName: P.icon(real)).font(.system(size: 40)).foregroundStyle(T.accent).frame(width: 118)
            }
        }
        .padding(14)
        .card()
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(T.accent, lineWidth: premier && ordre != nil ? 2.5 : 0))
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
