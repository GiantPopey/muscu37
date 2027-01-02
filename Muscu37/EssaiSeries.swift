import SwiftUI

/// Les séries et les repos de l'essai. Le coach, lui, note tout ce qu'il fait : ces pages reprennent ses briques, sans rien écrire.

/// Attend `fin` : 5 bips et vibrations, puis le son de fin. Faux si on a quitté la page ou mis en pause
@MainActor private func decompter(jusqua fin: Date) async -> Bool {
    func attendre(_ s: Double) async -> Bool {
        let r = fin.timeIntervalSinceNow - s
        if r > 0 { try? await Task.sleep(for: .seconds(r)) }
        return !Task.isCancelled
    }
    guard await attendre(6) else { return false }
    if Prefs.countdown {
        SoundKit.shared.countdown(endingAt: fin)
        for s in stride(from: 5.0, through: 1, by: -1) where fin.timeIntervalSinceNow > s - 0.5 {
            guard await attendre(s) else { return false }
            Haptics.countdown()
        }
    }
    guard await attendre(0) else { return false }
    // Le son de fin fait partie du décompte, sauf pour la voix
    Haptics.alert(sound: Prefs.sound && !(Prefs.countdown && Prefs.choice != .voix))
    return true
}

/// Une charge pour de faux : même geste que dans le coach, rien n'est noté
struct ChargeEssai: View {
    @Binding var kg: Double
    let cran: Double
    let id: String
    var fond = T.card
    var largeur: CGFloat = 170
    var body: some View {
        HStack(spacing: 0) {
            bouton("minus", L("Diminuer la charge"), max(cran, kg - cran)).accessibilityIdentifier("\(id)-moins")
            Text("\(nf(kg)) kg").font(.system(size: 18, weight: .bold).monospacedDigit()).foregroundStyle(T.ink).lineLimit(1).fixedSize().frame(maxWidth: .infinity)
                .accessibilityIdentifier(id)
            bouton("plus", L("Augmenter la charge"), kg + cran).accessibilityIdentifier("\(id)-plus")
        }
        .frame(width: largeur, height: largeur > 150 ? 46 : 44).background(Capsule().fill(fond))
    }
    private func bouton(_ icone: String, _ nom: String, _ v: Double) -> some View {
        Button { Haptics.tap(); kg = v } label: {
            Image(systemName: icone).font(.system(size: 17, weight: .bold)).foregroundStyle(T.ink).frame(width: largeur > 150 ? 46 : 36, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(Nu()).accessibilityLabel(nom)
    }
}

/// Deux traits : fait, en cours, à venir
struct TraitsEssai: View {
    let encours: Int
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<2, id: \.self) { i in Capsule().fill(i < encours ? T.ink : i == encours ? T.accent : Color(hex: 0xD3D4CE)).frame(height: 6) }
        }
        .padding(.horizontal, 20).padding(.top, 19).accessibilityHidden(true)
    }
}

/// Série de Force : pas de chrono, « Fait » quand elle est finie
struct ForceEssai: View {
    let n: Int
    @Binding var kg: Double
    let suite: () -> Void
    var body: some View {
        PageEssai { manque in
            TraitsEssai(encours: n - 1)
            ExerciseAnimation(ex: "devInc").frame(height: max(90, 197 - max(0, manque - 72)))
            Text(P.name("devInc")).font(.system(size: 29, weight: .heavy)).tracking(-0.5).foregroundStyle(T.ink).lineLimit(2).minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 60).padding(.top, 2)
            Text("\(5) répétitions").font(.system(size: 24, weight: .bold)).foregroundStyle(T.ink).padding(.top, 12)
            Text("Série \(n) sur \(2)").font(.callout).foregroundStyle(T.sub).padding(.top, 7).accessibilityIdentifier("essai-serie-\(n)")
            ChargeEssai(kg: $kg, cran: 2, id: "essai-charge").padding(.top, 23)
            Spacer(minLength: 14)
            BulleEssai(titre: L("Force : lourd, et sans chrono"), texte: L("Peu de répétitions, une charge lourde. Quand tu as fini, touche « Fait »."), mini: manque > 0 ? 0 : 118)
                .padding(.bottom, manque > 0 ? 12 : 22)
        } bas: {
            Button("Fait") { Haptics.tap(); suite() }.buttonStyle(PrimaryButton(color: T.ink)).accessibilityIdentifier("essai-fait")
        }
    }
}

/// Repos : l'anneau se vide, toucher met en pause, puis la série suivante part toute seule
struct ReposEssai: View {
    let duree: Double
    let ensuite: Text
    let titre: String, texte: String
    /// Exercice dont le rythme se règle, et la copie du tempo où on l'écrit
    var rythme: (ex: String, tempo: Binding<[String: [Double]]>)?
    /// Vrai : finie toute seule, le son de fin continue
    let suite: (Bool) -> Void
    @State private var fin: Date
    @State private var total: Double
    /// Secondes restantes, en pause
    @State private var pause: Double?

    init(duree: Double, ensuite: Text, titre: String, texte: String, rythme: (ex: String, tempo: Binding<[String: [Double]]>)? = nil, suite: @escaping (Bool) -> Void) {
        self.duree = duree; self.ensuite = ensuite; self.titre = titre; self.texte = texte; self.rythme = rythme; self.suite = suite
        _fin = State(initialValue: Date().addingTimeInterval(duree)); _total = State(initialValue: duree)
    }

    private struct Attente: Equatable { var fin: Date, pause: Bool }

    var body: some View {
        PageEssai { manque in
            VStack(spacing: 0) {
                TraitsEssai(encours: 1)
                Text("Repos").font(.system(size: 34, weight: .heavy)).tracking(-0.6).foregroundStyle(T.ink).padding(.top, rythme == nil ? 17 : 14)
                ensuite.font(.system(size: 15.5)).lineSpacing(3).foregroundStyle(T.sub).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 32).padding(.top, rythme == nil ? 10 : 9)
                let cote = max(130, rythme == nil ? 288 - max(0, manque - 82) : 236 - max(0, manque - 80))
                anneau(cote).padding(.top, rythme == nil ? 26 : manque > 0 ? 12 : 17)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .onTapGesture(perform: basculer)
            if let rythme { boutons(rythme.ex, rythme.tempo).padding(.horizontal, 20).padding(.top, manque > 0 ? 14 : 46) }
            Spacer(minLength: 12)
            BulleEssai(titre: titre, texte: texte, mini: manque > 0 ? 0 : rythme == nil ? 118 : 103).padding(.bottom, manque > 0 ? 12 : rythme == nil ? 22 : 35)
        } bas: {
            Button("Passer le repos") { Haptics.tap(); suite(false) }.buttonStyle(PrimaryButton(color: T.ink)).accessibilityIdentifier("essai-passer-repos")
        }
        .task(id: Attente(fin: fin, pause: pause != nil)) {
            SoundKit.shared.cancelCountdown()
            guard pause == nil, !ExerciseAnimation.figee else { return }
            if await decompter(jusqua: fin) { suite(true) }
        }
    }

    private func reste(_ t: Date) -> Double { ExerciseAnimation.figee ? total * 0.8 : pause ?? max(0, fin.timeIntervalSince(t)) }

    private func basculer() {
        Haptics.tap()
        if let p = pause { fin = Date().addingTimeInterval(p); pause = nil } else { pause = reste(Date()) }
    }

    private func anneau(_ cote: CGFloat) -> some View {
        TimelineView(.animation(paused: ExerciseAnimation.figee || pause != nil)) { tl in
            let r = reste(tl.date), dernier = r <= 5 && pause == nil
            ZStack {
                Circle().inset(by: 6).stroke(Color(hex: 0xE4E4E0), lineWidth: 10)
                Circle().inset(by: 6).trim(from: 0, to: min(1, r / total)).stroke(T.accent, style: StrokeStyle(lineWidth: 10, lineCap: .round)).rotationEffect(.degrees(-90))
                if pause != nil {
                    // Comme dans le coach : le rond rouge au centre, le temps restant dessous
                    RondPause(cote: min(94, cote * 94 / 290)).offset(y: -cote * 0.03)
                    Text(mmss(r)).font(.system(size: cote * 0.152).monospacedDigit()).foregroundStyle(T.ink).offset(y: cote * 0.314)
                } else {
                    VStack(spacing: 0) {
                        Text(mmss(r)).font(.system(size: min(74, cote * 0.32), weight: dernier ? .semibold : .light).monospacedDigit()).tracking(-2).foregroundStyle(dernier ? T.accent : T.ink)
                        Text("Toucher : pause").font(.system(size: 14)).foregroundStyle(T.sub)
                    }
                    .offset(y: cote > 250 ? 3 : 0)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(pause == nil ? Text("Pause") : Text("Reprendre")).accessibilityValue(mmss(r))
            .accessibilityAddTraits(.isButton).accessibilityAction(.default, basculer).accessibilityIdentifier("essai-pause")
        }
        .frame(width: cote, height: cote)
    }

    private func boutons(_ ex: String, _ tempo: Binding<[String: [Double]]>) -> some View {
        let s = (Tempo.secondes(ex, tempo.wrappedValue) * 10).rounded() / 10
        func rythme(_ nom: String, _ vite: Bool) -> some View {
            Button(nom) { Haptics.tap(); Tempo.corriger(ex, plusVite: vite, ajuste: Tempo.ajuste, dans: &tempo.wrappedValue) }
                .accessibilityValue(String(localized: "\(nf(s)) s par rép."))
        }
        return HStack(spacing: 8) {
            rythme(L("Plus lent"), false).accessibilityIdentifier("essai-lent")
            Button {
                Haptics.tap()
                if let p = pause { pause = p + 15 } else { fin = max(fin, Date()).addingTimeInterval(15) }
                total = max(total, pause ?? fin.timeIntervalSinceNow)
            } label: { Text(verbatim: "+15 s") }.accessibilityIdentifier("essai-plus-15")
            rythme(L("Plus vite"), true).accessibilityIdentifier("essai-vite")
        }
        .buttonStyle(BoutonBlanc(hauteur: 46))
    }
}

/// Série du 3/7 : la voix compte ce qui reste, à ton rythme, puis le repos part tout seul
struct SerieEssai: View {
    let n: Int
    let tempo: [String: [Double]]
    let voix: Voix
    let suite: (Bool) -> Void
    /// Début de la série, pauses retirées
    @State private var origine = Date()
    /// Secondes déjà faites, en pause
    @State private var pause: Double?
    static let ex = "poulPecs"
    private var rep: Double { Tempo.duree(Self.ex, reps: n, tempo) / Double(n) }

    var body: some View {
        PageEssai { manque in
            VStack(spacing: 0) {
                TraitsEssai(encours: n == 3 ? 0 : 1)
                ExerciseAnimation(ex: Self.ex, paused: pause != nil, period: rep, origin: origine).opacity(pause == nil ? 1 : 0.4)
                    .overlay { if pause != nil { RondPause(cote: manque > 60 ? 66 : 94) } }
                    .frame(height: max(84, 161 - max(0, manque - 80))).padding(.top, 8)
                Text(P.name(Self.ex)).font(.system(size: 26, weight: .heavy)).tracking(-0.4).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.6)
                    .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 24).padding(.top, -10)
                compte(manque > 0 ? 100 : 128).padding(.top, manque > 0 ? 12 : 34)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .onTapGesture(perform: basculer)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(pause == nil ? Text("Mettre la série en pause") : Text("Reprendre la série"))
            .accessibilityAddTraits(.isButton).accessibilityAction(.default, basculer).accessibilityIdentifier("essai-pause")
            ronds.padding(.top, manque > 0 ? 12 : 25)
            Spacer(minLength: 12)
            bulle.padding(.bottom, manque > 0 ? 12 : 20)
        } bas: {
            Button("Série finie") { Haptics.tap(); suite(false) }.buttonStyle(PrimaryButton(color: T.ink)).accessibilityIdentifier("essai-serie-finie")
        }
        .task(id: pause == nil) { await compter() }
    }

    private func faites(_ t: Date) -> Int { ExerciseAnimation.figee ? n - 2 : max(0, min(n - 1, Int((pause ?? t.timeIntervalSince(origine)) / rep))) }

    private func compte(_ taille: CGFloat) -> some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { tl in
            let reste = n - faites(tl.date)
            VStack(spacing: 4) {
                Text("\(reste)").font(.system(size: taille, weight: .heavy).monospacedDigit()).foregroundStyle(T.ink).frame(height: taille)
                Text(reste == 1 ? "dernière répétition" : "répétitions restantes").font(.system(size: 18)).foregroundStyle(T.sub)
            }
        }
    }

    private var ronds: some View {
        HStack(spacing: 12) {
            ForEach(3..<8, id: \.self) { r in
                Text("\(r)").font(.system(size: 16, weight: .heavy)).foregroundStyle(r == n ? T.accent : T.sub).frame(width: 42, height: 42)
                    .background(Circle().fill(r < n ? Color(hex: 0xE4E4E0) : .clear))
                    .overlay { if r >= n { Circle().strokeBorder(r == n ? T.accent : Color(hex: 0xCFCFCA), lineWidth: r == n ? 2.5 : 2) } }
            }
        }
        .accessibilityHidden(true)
    }

    private var bulle: some View {
        voix == .aucune
            ? BulleEssai(titre: L("3/7 : suis le compte"), texte: L("3, 4, 5, 6 puis 7 répétitions, même charge, 15 s de repos. Fini avant ? Touche « Série finie »."), mini: 124)
            : BulleEssai(titre: L("3/7 : suis la voix"), texte: L("3, 4, 5, 6 puis 7 répétitions, même charge, 15 s de repos. Fini avant elle ? Touche « Série finie »."), mini: 124)
    }

    private func basculer() {
        Haptics.tap()
        if let p = pause { origine = Date().addingTimeInterval(-p); pause = nil } else {
            pause = Date().timeIntervalSince(origine)
            SoundKit.shared.taire()
        }
    }

    /// « 3, 2, dernière » au début de chaque répétition
    private func compter() async {
        guard pause == nil, !ExerciseAnimation.figee else { return }
        func attendre(_ k: Int) async -> Bool {
            let r = origine.addingTimeInterval(Double(k) * rep).timeIntervalSinceNow
            if r > 0 { try? await Task.sleep(for: .seconds(r)) }
            return !Task.isCancelled
        }
        for k in min(n, max(0, Int((Date().timeIntervalSince(origine) / rep - 0.1).rounded(.up))))..<n {
            guard await attendre(k) else { return }
            SoundKit.shared.dire([CoachEngine.shared.compte(n - k)], voix: voix, apresSon: k == 0 && Prefs.choice == .voix)
        }
        guard await attendre(n) else { return }
        Haptics.alert(sound: false)
        SoundKit.shared.serieFinie()
        suite(true)
    }
}

/// Étape suivante : le liquide descend pendant qu'on va à la machine
struct SuivanteEssai: View {
    @Binding var kg: Double
    let suite: (Bool) -> Void
    @State private var fin = Date().addingTimeInterval(Self.duree)
    private static let duree = 15.0

    var body: some View {
        ZStack(alignment: .top) {
            // Plein les deux premières secondes
            FondLiquide(reste: { ExerciseAnimation.figee ? Self.duree - 2 : max(0, fin.timeIntervalSince($0)) }, total: Self.duree - 2) { s, encre, _ in
                VStack(spacing: 0) {
                    TexteEssai(encre: encre).frame(maxWidth: .infinity, minHeight: 42, alignment: .leading).padding(.leading, 2).padding(.trailing, 96)
                    Text("Étape suivante").font(.system(size: 32, weight: .heavy)).lineLimit(1).minimumScaleFactor(0.6).padding(.top, 23)
                    Text(mmss(Double(s))).font(.system(size: 120, weight: .heavy).monospacedDigit()).lineLimit(1).fixedSize().frame(height: 120).padding(.top, 14)
                        .accessibilityIdentifier("essai-chrono")
                    Spacer(minLength: 0)
                }
                .foregroundStyle(encre).padding(.horizontal, 20)
            }
            VStack(spacing: 0) {
                BandeauEssai(texte: false)
                PageEssai(sous: 12) { manque in
                    HStack(spacing: 10) {
                        ExerciseAnimation(ex: "curlBarre").frame(width: 80, height: 78)
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 8) {
                                Text(verbatim: "2").font(.footnote.weight(.heavy)).foregroundStyle(.white).frame(width: 26, height: 26).background(Circle().fill(T.ink)).accessibilityHidden(true)
                                Text(P.name("curlBarre")).font(.callout.weight(.bold)).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.7)
                            }
                            ChargeEssai(kg: $kg, cran: 2.5, id: "essai-charge", fond: T.bg, largeur: 138)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 9).card().padding(.horizontal, 20).padding(.top, 242)
                    BulleEssai(titre: L("Le coach t'attend"), texte: L("Va à la machine et règle ta charge. Il te prévient 5 secondes avant de repartir."), large: true)
                        .padding(.top, manque > 60 ? 16 : 41).padding(.bottom, 12)
                } bas: {
                    Button("J'y suis") { Haptics.tap(); suite(false) }.buttonStyle(PrimaryButton(color: T.ink)).accessibilityIdentifier("essai-j-y-suis")
                }
            }
        }
        .task {
            guard !ExerciseAnimation.figee else { return }
            if await decompter(jusqua: fin) { suite(true) }
        }
    }
}
