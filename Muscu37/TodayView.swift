import SwiftUI

struct TodayView: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    @State private var dayId: String = Store.shared.jourAffiche()
    /// Séance proposée la dernière fois : revenir d'un autre onglet garde celle choisie, sauf si la proposition a changé
    @State private var proposee = Store.shared.jourAffiche()
    @State private var returnDays: Int?
    @State private var resultFor: ResultTarget?
    @State private var showAdvice = false
    @State private var showEditor = false
    @State private var editLog: LogItem?
    @State private var confirmWeek = false
    @State private var msg = ""
    @State private var catchUp: CatchUp?
    /// « Reprendre » touché dans « Tu as continué sans l'appli ? » : le coach s'ouvre une fois la feuille fermée
    @State private var reprise = false
    @State private var confirmAbandon = false
    @State private var confirmRestaurer = false
    /// Séance à terminer alors qu'il reste des étapes : on confirme
    @State private var aFinir: (day: String, week: String)?
    @Environment(\.scenePhase) private var phase

    var body: some View {
        // Séance de ce jour déjà enregistrée (et pas de nouvelle séance en cours) : elle reste affichée, cochée, pendant 24 h
        let ouverte = store.openSession()
        let savedLog = ouverte?.day == dayId ? nil : store.todayLog(dayId)
        // La dernière séance du programme fait changer la semaine : la séance affichée garde la sienne
        let week = savedLog?.week ?? (ouverte?.day == dayId ? ouverte?.week : nil) ?? store.week
        let day = P.day(dayId)
        let blocks = day.blocks(week, on: savedLog?.date)
        let draft = store.draft(dayId, week)
        let saved = savedLog.map { store.brouillon(de: $0) }
        let advices = store.advices(day: day, week: week)
        let savedToday = savedLog.map { l in Set(l.entries.filter { $0.result != "skip" }.compactMap(\.step)).count }
        let doneCount = blocks.enumerated().filter { store.stepDone($0.element, fmt: P.fmt($0.element, upper: day.upper, week: week), draft) }.count
        NavigationStack {
          ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let a = store.data.abandon, a.valable() { abandonnee(a) }
                    if let o = ouverte { questionFin(ongoing(o)) }
                    hero(day: day, week: week, blocks: blocks, done: doneCount, saved: savedToday, duree: savedLog?.duree, enCours: ouverte?.day == dayId)
                    if savedLog == nil, let l = store.doneLogs.last { lastLine(l) }
                    musclesRow(day: day, week: week, draft: draft,
                               done: doneCount == blocks.count, faite: savedLog)
                    Picker("Jour", selection: $dayId) {
                        // Les séances dans l'ordre du programme (l'app propose la suivante, quel que soit le jour)
                        ForEach(P.days) { d in Text(d.titleL).tag(d.id) }
                    }
                    .pickerStyle(.segmented)

                    if savedLog == nil && !advices.isEmpty && !draft.advised {
                        Button { showAdvice = true } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "arrow.up.arrow.down.circle.fill").font(.title2).foregroundStyle(T.accent)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(advices.count) charge\(advices.count > 1 ? "s" : "") à revoir").font(.headline).foregroundStyle(T.ink)
                                    Text("D'après tes ressentis des dernières séances").font(.caption).foregroundStyle(T.sub)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(T.sub)
                            }
                            .padding(14).card()
                        }
                        .buttonStyle(.plain)
                    }

                    if let l = savedLog { enregistree(l) }

                    auProgramme(modifiable: savedLog == nil)
                    ForEach(Array(blocks.enumerated()), id: \.element.id) { i, b in
                        StepCard(index: i, block: b, day: day, week: week, saved: saved) { x in
                            // Séance déjà enregistrée : on la modifie, sans recommencer un brouillon qui l'écraserait
                            if let l = savedLog { editLog = l; return }
                            resultFor = ResultTarget(day: dayId, week: week, block: i, ex: x)
                        }
                    }

                    if savedLog == nil {
                        Button("Terminer et enregistrer") { demanderFin(dayId, week) }
                            .buttonStyle(PrimaryButton(color: T.ink))
                            .padding(.top, 6)
                            .accessibilityIdentifier("terminer")
                    }
                    if !msg.isEmpty {
                        Text(msg).font(.footnote).foregroundStyle(T.sub)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 150)
            }
            .background(T.bg)
            // En-tête figé façon App Store : date, « Aujourd'hui » et photo restent en haut ;
            // la page défile dessous, à peine floutée pour ne pas gêner la lecture
            .pageHeader(title: "Aujourd'hui", over: Date().formatted(.dateTime.weekday(.wide).day().month(.abbreviated)) + String(localized: " · Semaine \(week)"), help: true)
            .scrollDismissesKeyboard(.interactively)
            .toolbar(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { hideKeyboard() }
                }
            }
            // Charge manquante : on fait défiler jusqu'au champ entouré de rouge
            .onChange(of: ui.missingFocus) { _, v in
                if let v { withAnimation(.snappy) { proxy.scrollTo(v, anchor: .center) } }
            }
          }
        }
        .sheet(item: $resultFor) { t in
            ResultSheet(target: t).environment(store).presentationDetents([.large])
        }
        .sheet(isPresented: $showAdvice) {
            AdviceSheet(dayId: dayId, week: week).environment(store).presentationDetents([.large])
        }
        .conflictDialog(ui: ui, store: store)
        .profileSheet(tab: 0, ui: ui, store: store)
        .sheet(item: $editLog) { l in LogEditor(log: l).environment(store) }
        .sheet(isPresented: $showEditor) {
            ProgramEditor(initialDay: dayId).environment(store)
        }
        .sheet(isPresented: Binding(get: { ui.showMemo }, set: { ui.showMemo = $0 })) {
            MemoView()
        }
        .sheet(item: Binding(get: { returnDays.map { SkinID(id: String($0)) } }, set: { returnDays = $0.flatMap { Int($0.id) } })) { r in
            ReturnSheet(days: Int(r.id) ?? 8) { id in if !id.isEmpty { dayId = id } }
                .environment(store)
                .presentationDetents([.large])
        }
        .sheet(item: $catchUp, onDismiss: reprendreSeance) { c in
            CatchUpSheet(c: c) { log in if let log { CoachEngine.shared.ended = log } else { reprise = true } }
                .environment(store)
                .presentationDetents([.large])
        }
        .onAppear {
            let j = store.jourAffiche()
            if j != proposee { proposee = j; dayId = j }
            if store.needsReturnPrompt, let d = store.daysSinceLast() {
                store.markReturnAsked()
                returnDays = d
            }
            checkCatchUp()
        }
        .onChange(of: phase) { _, p in if p == .active { checkCatchUp() } }
        // Séance enregistrée (coach, mini-barre…) : l'écran reste sur elle
        .onChange(of: store.data.logs.count) { proposee = store.jourAffiche(); dayId = proposee }
    }

    /// « Séance enregistrée » (toucher pour modifier), et la séance suivante, prête à démarrer
    private func enregistree(_ l: LogItem) -> some View {
        let n = l.entries.filter { $0.result != "skip" }.count
        let next = store.nextDayId()
        let faits = exercicesFaits(n)
        let quand = l.end.flatMap { Calendar.current.isDateInYesterday($0) ? $0.formatted(date: .omitted, time: .shortened) : nil }
        return VStack(spacing: 0) {
            Button { editLog = l } label: {
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(T.ok)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Séance enregistrée").font(.headline).foregroundStyle(T.ink)
                        Text(quand.map { String(localized: "Hier, \($0) · \(faits)") } ?? faits + L(" · toucher pour modifier"))
                            .font(.caption).foregroundStyle(T.sub)
                    }
                    Spacer()
                    Image(systemName: "square.and.pencil").foregroundStyle(T.accent)
                }
                .padding(14).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("seance-du-jour")
            if next != dayId {
                Divider().padding(.horizontal, 14)
                // Rien ne démarre tout seul : l'écran montre seulement la suivante ; l'onglet ramène à celle-ci
                Button { withAnimation(.snappy) { dayId = next } } label: {
                    HStack {
                        Text("Séance suivante : \(P.day(next).titleL)").font(.subheadline.weight(.bold))
                        Spacer()
                        Image(systemName: "chevron.right").font(.subheadline.bold())
                    }
                    .foregroundStyle(T.accent).padding(14).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("seance-suivante")
            }
        }
        .card()
    }

    /// Séance abandonnée il y a moins de 24 h
    private func abandonnee(_ a: Abandon) -> some View {
        let n = store.etapesFaites(day: a.day, week: a.week, a.draft, on: String(a.cle.prefix(10)))
        let heure = a.date.formatted(date: .omitted, time: .shortened)
        let etapes = n == 0 ? L("étape en cours") : n == 1 ? L("1 étape faite") : String(localized: "\(n) étapes faites")
        return HStack(spacing: 8) {
            Image(systemName: "clock.arrow.circlepath").font(.title3.bold()).foregroundStyle(T.accent)
                .frame(width: 44, height: 44).background(Circle().fill(T.accentSoft))
            VStack(alignment: .leading, spacing: 2) {
                Text("Séance abandonnée").font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                Text("\(P.day(a.day).titleL) · \(etapes) · à \(heure)").font(.caption).foregroundStyle(T.sub)
            }
            Spacer(minLength: 4)
            Button("Restaurer") { if store.openSession() == nil { restaurer() } else { confirmRestaurer = true } }
                .buttonStyle(CapsuleRouge())
                .accessibilityIdentifier("restaurer-seance")
        }
        .padding(12).card()
        // Une seule séance à la fois
        .alert("Une séance est déjà en cours", isPresented: $confirmRestaurer) {
            Button("L'enregistrer et restaurer") {
                if let o = store.openSession() { finish(day: P.day(o.day), week: o.week) }
                restaurer()
            }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Elle sera enregistrée, puis \(P.day(a.day).titleL) reprendra là où tu l'as laissée.")
        }
    }

    private func restaurer() {
        guard let d = store.restaurerSeance() else { return }
        Haptics.success()
        withAnimation(.snappy) { dayId = d }
    }

    /// Séance restée ouverte pendant une longue absence : proposer de noter ce qui a été fait
    private func checkCatchUp() {
        guard catchUp == nil, returnDays == nil, let c = store.catchUp() else { return }
        // Le coach se ferme, sa place est gardée pour « Reprendre où j'en étais »
        if CoachEngine.shared.active {
            var place = store.data.coach
            // Un repos en pause n'a plus lieu d'être après une longue absence : on reprend à la série suivante
            if let pas = CoachEngine.shared.step, !pas.isSegment, !pas.warm, place?.paused != nil { place?.paused = nil; place?.end = .distantPast }
            CoachEngine.shared.quit(auto: true)
            store.data.coach = place
            store.save()
        }
        dayId = c.day
        catchUp = CatchUp(day: c.day, week: c.week, away: c.away, blocks: c.blocks)
    }

    /// Muscles du jour : une ligne repliée ; l'image s'ouvre au toucher
    private func musclesRow(day: Day, week: String, draft: Draft, done: Bool, faite: LogItem?) -> some View {
        // Séance enregistrée : seulement les muscles vraiment travaillés
        let exs = faite.map { l in l.entries.filter { $0.result != "skip" }.map(\.ex) } ?? day.blocks(week).flatMap(\.ex).map { store.actual($0, draft) }
        let m = Anatomy.muscles(exs)
        // Séance faite : muscles travaillés ; sinon muscles à travailler
        return MusclesRow(title: faite != nil ? L("Muscles travaillés") : done ? L("Muscles travaillés aujourd'hui") : L("Muscles à travailler aujourd'hui"), primary: m.primary, support: m.support,
                          cardio: Anatomy.cardio(exs))
            .accessibilityIdentifier("muscles-du-jour")
    }

    /// Séance commencée et pas terminée : reprise d'un toucher, sans question à l'ouverture
    private func ongoing(_ o: (day: String, week: String, draft: Draft)) -> some View {
        let d = P.day(o.day)
        // Les paliers 3-4-5-6-7 comptent chacun : on montre un pourcentage plutôt qu'un nombre de « séries » trompeur
        // Le vélo n'a pas de séries : il compte pour une unité, faite quand l'étape est validée
        let blocks = d.blocks(o.week)
        func f(_ b: Block) -> String { P.fmt(b, upper: d.upper, week: o.week) }
        var total = 0, faites = 0
        for (i, b) in blocks.enumerated() {
            let n = b.kind == .cardio ? 1 : P.steps(b, fmt: f(b)).filter { $0.work }.count
            let reussie = b.ex.allSatisfy { x in ["ok", b.kind == .cardio ? "part" : "ok"].contains(o.draft.res[x + "|" + f(b)]?.state) }
            total += n
            // Étape cochée à la main : toutes ses séries comptent, même sans le coach
            faites += reussie ? n : min(n, o.draft.times.filter { $0.b == i && $0.w && !$0.warm && $0.e != nil }.count)
        }
        let pct = total > 0 ? Int((Double(faites) / Double(total) * 100).rounded()) : 0
        // Toutes les étapes sont notées : il ne reste qu'à enregistrer
        let finie = !CoachEngine.shared.active && store.etapesFaites(day: o.day, week: o.week, o.draft) == blocks.count
        return HStack(spacing: 8) {
            Image(systemName: "timer").font(.title3.bold()).foregroundStyle(T.accent)
                .frame(width: 44, height: 44).background(Circle().fill(T.accentSoft))
            VStack(alignment: .leading, spacing: 2) {
                Text(finie ? L("Séance finie") : L("Séance en cours")).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                Text("\(d.titleL) · \(min(pct, 100)) % fait").font(.caption).foregroundStyle(T.sub).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Menu {
                Button("Terminer et enregistrer") { demanderFin(o.day, o.week) }
                Button("Abandonner la séance", role: .destructive) { confirmAbandon = true }
            } label: {
                Image(systemName: "ellipsis").font(.headline).frame(width: 28, height: 44).contentShape(Rectangle())
            }
            .foregroundStyle(T.sub)
            .accessibilityLabel("Autres actions")
            .accessibilityIdentifier("seance-en-cours-menu")
            Button(finie ? L("Enregistrer") : L("Reprendre")) { if finie { finish(day: d, week: o.week) } else { resume(o) } }
                .buttonStyle(CapsuleRouge())
                .accessibilityIdentifier(finie ? "enregistrer-finie" : "reprendre")
        }
        .padding(12).card()
        .alert(String(localized: "Abandonner \(d.titleL) ?"), isPresented: $confirmAbandon) {
            Button("Abandonner la séance", role: .destructive) {
                CoachEngine.shared.abandonSession(day: o.day, week: o.week)
                withAnimation(.snappy) { dayId = store.jourAffiche() }
            }
            Button("Annuler", role: .cancel) {}
        } message: {
            let n = store.etapesFaites(day: o.day, week: o.week, o.draft)
            if o.draft.res.isEmpty && o.draft.doneSets == 0 { Text("Aucune série faite pour l'instant.") }
            else if n == 0 { Text("Tes séries faites ne seront pas enregistrées. Tu pourras restaurer la séance pendant 24 h.") }
            else if n == 1 { Text("1 étape faite ne sera pas enregistrée. Tu pourras restaurer la séance pendant 24 h.") }
            else { Text("\(n) étapes faites ne seront pas enregistrées. Tu pourras restaurer la séance pendant 24 h.") }
        }
    }

    private func reprendreSeance() {
        guard reprise else { return }
        reprise = false
        if let o = store.openSession() { resume(o) }
    }

    private func resume(_ o: (day: String, week: String, draft: Draft)) {
        let e = CoachEngine.shared
        if e.active { e.minimized = false; return }
        dayId = o.day
        if let c = store.data.coach, c.day == o.day, c.date == Store.today() || o.draft.isOpen() {
            e.start(day: c.day, week: c.week, block: c.block, at: c.at, end: c.end, paused: c.paused, warm: c.warm ?? false)
            return
        }
        let d = P.day(o.day)
        let blocks = d.blocks(o.week)
        let i = blocks.indices.first { !store.stepDone(blocks[$0], fmt: P.fmt(blocks[$0], upper: d.upper, week: o.week), o.draft) } ?? 0
        e.start(day: o.day, week: o.week, block: i, at: store.placeSuivante(day: d, week: o.week, block: i), warm: false)
    }

    private func hero(day: Day, week: String, blocks: [Block], done draftDone: Int, saved: Int?, duree: TimeInterval?, enCours: Bool) -> some View {
        let done = saved.map { min($0, blocks.count) } ?? draftDone
        let heavyFmt = (week == "A") == day.upper ? "4×5" : "4×8"
        return ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color(hex: 0xE6E6E1))
            Text("3/7")
                .font(T.display(220))
                .foregroundStyle(Color(hex: 0xD9D9D3))
                .offset(x: -14, y: 40)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Spacer()
                    if blocks.contains(where: { $0.kind == .heavy }) { Text("Force \(heavyFmt)")
                        .font(.caption.weight(.heavy)).textCase(.uppercase)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Capsule().fill(T.accent)).foregroundStyle(.white) }
                }
                Spacer(minLength: 0)
                Text(day.titleL.uppercased()).font(T.display(64)).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.6)
                HStack(alignment: .bottom) {
                    // Séance enregistrée : sa vraie durée, pas celle prévue
                    stat(duree.map { "\(max(1, Int(($0 / 60).rounded())))" } ?? "\(P.dayMinutes(day, week: week))", "min")
                    stat("\(done)/\(blocks.count)", L("étapes"))
                    Spacer()
                    // Séance en cours : un seul bouton, « Reprendre », en haut de la page
                    if !enCours {
                    Button {
                        let i = blocks.indices.first { !store.stepDone(blocks[$0], fmt: P.fmt(blocks[$0], upper: day.upper, week: week), store.draft(dayId, week)) } ?? 0
                        launchCoach(store: store, ui: ui, day: day, week: week, block: i)
                    } label: {
                        // Séance déjà enregistrée : on peut en refaire une, gardée à côté de la première
                        Label(saved != nil ? L("Refaire") : L("Démarrer"),
                              systemImage: saved != nil ? "arrow.clockwise" : "play.fill")
                            .font(.subheadline.weight(.heavy)).textCase(.uppercase)
                            .padding(.horizontal, 18).padding(.vertical, 13)
                            .background(Capsule().fill(T.accent)).foregroundStyle(.white)
                    }
                    .accessibilityIdentifier("demarrer")
                    }
                }
            }
            .padding(18)
        }
        .frame(height: 250)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(alignment: .topLeading) {
            Button {
                confirmWeek = true
            } label: {
                Text("Semaine \(week)").font(.caption.weight(.heavy))
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(T.card)).foregroundStyle(T.ink)
                    .frame(minHeight: 44).contentShape(Rectangle())
            }
            .confirmationDialog("Passer en semaine \(week == "A" ? "B" : "A") ?", isPresented: $confirmWeek, titleVisibility: .visible) {
                Button("Passer en semaine \(week == "A" ? "B" : "A")") { store.toggleWeek() }
                Button("Annuler", role: .cancel) {}
            } message: {
                Text("Le format de la Force change (4×5 ↔ 4×8). D'habitude, la semaine change toute seule à la fin du programme.")
            }
            // Séance déjà faite : sa semaine ne change plus
            .disabled(saved != nil)
            .padding(16)
            .accessibilityHint("Inverse les semaines A et B")
        }
    }

    private func stat(_ v: String, _ l: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(v).font(T.display(26)).foregroundStyle(T.ink)
            Text(l).font(.caption2.weight(.bold)).textCase(.uppercase).foregroundStyle(T.sub)
        }
        .padding(.trailing, 14)
    }

    /// Séance enregistrée : on la corrige par sa ligne, pas le programme par erreur
    private func auProgramme(modifiable: Bool) -> some View {
        HStack {
            Text("Au programme").sectionLabel()
            Spacer()
            if modifiable { Button("Modifier") { showEditor = true }.font(.subheadline.bold()) }
        }
    }

    private func questionFin(_ carte: some View) -> some View {
        carte
            .alert(String(localized: "Terminer \(P.day(aFinir?.day ?? dayId).titleL) ?"), isPresented: Binding(get: { aFinir != nil }, set: { if !$0 { aFinir = nil } }), presenting: aFinir) { a in
                Button("Terminer et enregistrer") { finish(day: P.day(a.day), week: a.week) }
                Button("Continuer la séance", role: .cancel) {}
            } message: { a in
                let n = store.etapesFaites(day: a.day, week: a.week, store.draft(a.day, a.week)), total = P.day(a.day).blocks(a.week).count
                let finies = n == 0 ? String(localized: "Aucune étape finie sur \(total).") : n == 1 ? String(localized: "1 étape finie sur \(total).") : String(localized: "\(n) étapes finies sur \(total).")
                Text(finies + " " + L("Les séries déjà faites sont gardées, le reste sera noté « Non fait »."))
            }
    }

    /// Il reste des étapes : on confirme avant d'enregistrer
    private func demanderFin(_ day: String, _ week: String) {
        let d = store.draft(day, week)
        if store.etapesFaites(day: day, week: week, d) < P.day(day).blocks(week).count, !d.res.isEmpty || d.doneSets > 0 { aFinir = (day, week) }
        else { finish(day: P.day(day), week: week) }
    }

    private func finish(day: Day, week: String) {
        if CoachEngine.shared.active && CoachEngine.shared.dayId == day.id { CoachEngine.shared.quit() }
        guard let log = store.finishSession(day: day, week: week) else {
            msg = String(localized: "Rien à enregistrer : indique au moins un exercice fait ou non fait (touche son rond).")
            return
        }
        msg = ""
        Haptics.success()
        CoachEngine.shared.ended = log
    }
}

extension TodayView {
    /// « Dernière : Bas B · hier · 6 étapes sur 6 » : rappelle où on en est, et pourquoi la carte propose cette séance
    func lastLine(_ l: LogItem) -> some View {
        let d = P.day(l.day)
        // Étapes du programme faites (ni ajouts, ni numéros hors programme)
        let total = d.blocks(l.week).count
        let faites = Set(l.entries.filter { $0.result != "skip" && $0.extra != true }.compactMap(\.step).filter { $0 < total }).count
        let n = store.daysSinceLast() ?? 0
        let quand = n == 0 ? L("aujourd'hui") : n == 1 ? L("hier") : String(localized: "il y a \(n) jours")
        return Button { editLog = l } label: {
            (Text("Dernière : ") + Text(d.titleL).foregroundColor(T.ink).bold()
             + Text(" · \(quand) · ") + Text(faites == 1 ? String(localized: "1 étape sur \(total)") : String(localized: "\(faites) étapes sur \(total)")))
                .font(.subheadline).foregroundStyle(T.sub)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 6).padding(.top, -6)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("derniere-seance")
    }
}

/// « 1 exercice fait », « 6 exercices faits »
func exercicesFaits(_ n: Int) -> String { n == 1 ? L("1 exercice fait") : String(localized: "\(n) exercices faits") }

struct Avatar: View {
    @Environment(Store.self) private var store
    var size: CGFloat
    var body: some View {
        Group {
            if store.data.profile.hasPhoto, let img = UIImage(contentsOfFile: store.photoURL.path) {
                Image(uiImage: img).resizable().scaledToFill()
            } else {
                // Pas de photo : silhouette neutre
                Image(systemName: "person.fill")
                    .font(.system(size: size * 0.52, weight: .regular))
                    .foregroundStyle(Color(hex: 0xA9A9AE))
                    .offset(y: size * 0.1)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(hex: 0xDEDEDA))
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}

/// Avatar avec le niveau : anneau d'XP aux couleurs du rang et pastille du niveau
struct LevelAvatar: View {
    @Environment(Store.self) private var store
    var size: CGFloat
    /// Toucher le chiffre du niveau (mène aux rangs) ; nil : la pastille n'est pas un bouton
    var onLevel: (() -> Void)? = nil
    /// false : la pastille est posée à part (bouton séparé)
    var badge = true
    @State private var shown: Double = 0

    var body: some View {
        let p = store.progression
        let r = Ranks.get(p.rank)
        let ring = max(3, size * 0.08)
        ZStack {
            Circle().stroke(T.line, lineWidth: ring)
            Circle().trim(from: 0, to: shown)
                .stroke(AngularGradient(colors: [r.ring.0, r.ring.1, r.ring.0], center: .center),
                        style: StrokeStyle(lineWidth: ring, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Avatar(size: size - ring * 2 - 4)
        }
        .frame(width: size, height: size)
        // Pastille du niveau posée par-dessus (overlay) : elle ne change ni la taille ni la zone de toucher de la photo
        .overlay(alignment: .bottomTrailing) {
            if badge { LevelBadge(size: size, action: onLevel).offset(x: size * 0.08, y: size * 0.06) }
        }
        .onAppear { withAnimation(.easeOut(duration: 0.8)) { shown = max(0.02, p.levelProgress) } }
        .onChange(of: p.xp) { _, _ in withAnimation(.easeOut(duration: 0.8)) { shown = max(0.02, store.progression.levelProgress) } }
    }
}

/// Chiffre du niveau ; avec une action, c'est un vrai bouton (mène aux rangs)
struct LevelBadge: View {
    @Environment(Store.self) private var store
    var size: CGFloat
    var action: (() -> Void)?
    @State private var pop = false

    var body: some View {
        let p = store.progression
        let r = Ranks.get(p.rank)
        let label = Text("\(p.level)")
            .font(.system(size: max(10, size * 0.24), weight: .heavy).monospacedDigit())
            .foregroundStyle(.white)
            .padding(.horizontal, size * 0.08)
            .frame(minWidth: size * 0.42, minHeight: size * 0.38)
            .fixedSize()
            .background(Capsule().fill(LinearGradient(colors: [r.ring.0, r.ring.1], startPoint: .top, endPoint: .bottom)))
            .overlay(Capsule().strokeBorder(.white, lineWidth: max(1.5, size * 0.04)))
            .scaleEffect(pop ? 1.25 : 1)
            .onChange(of: p.level) { _, _ in
                withAnimation(.spring(response: 0.3, dampingFraction: 0.4)) { pop = true }
                withAnimation(.spring().delay(0.35)) { pop = false }
            }
        if let action {
            Button(action: action) { label.contentShape(Capsule()) }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Niveau \(p.level), \(r.name). Voir les rangs"))
                .accessibilityIdentifier("niveau")
        } else {
            label.accessibilityLabel(Text("Niveau \(p.level)"))
        }
    }
}

/// Photo de profil en haut de chaque onglet : la photo ouvre le profil, le chiffre du niveau mène aux rangs.
/// Deux vrais boutons séparés (la photo, puis la pastille par-dessus) : pas de gestes imbriqués
struct ProfileHeaderButton: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    var size: CGFloat = 46
    var body: some View {
        Button { ui.showProfile = true } label: { LevelAvatar(size: size, badge: false).contentShape(Circle()) }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Profil"))
            .accessibilityIdentifier("Profil")
            .overlay(alignment: .bottomTrailing) {
                LevelBadge(size: size) { ui.tab = 1 }.offset(x: size * 0.08, y: size * 0.06)
            }
            // Série : badge blanc en haut à droite de la photo (bouton séparé, jamais imbriqué dans celui de la photo)
            .overlay(alignment: .topTrailing) {
                SeriePastille(size: size).offset(x: size * 0.18 + 6, y: -size * 0.1 - 6)
            }
    }
}

/// En-tête figé des trois onglets, façon App Store : petite ligne au-dessus, grand titre, photo de profil.
/// La page défile dessous, à peine floutée pour ne pas gêner la lecture.
struct PageHeader: View {
    @Environment(UIState.self) private var ui
    @AppStorage("memoVisible") private var memoVisible = true
    let title: LocalizedStringKey
    var over: String?
    var help = false
    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                if let over { Text(over).sectionLabel().lineLimit(1).minimumScaleFactor(0.7) }
                Text(title).font(.largeTitle.weight(.heavy)).foregroundStyle(T.ink)
                    .lineLimit(1).minimumScaleFactor(0.75)
            }
            Spacer()
            // Mémo de la méthode : un petit « ? » dans l'en-tête (ne cache plus rien de la page)
            if help && memoVisible {
                Button { ui.showMemo = true } label: {
                    Image(systemName: "questionmark").font(.system(size: 18, weight: .heavy)).foregroundStyle(T.accent)
                        .frame(width: 40, height: 40).background(Circle().fill(Color(hex: 0xE8E8E6)))
                        .frame(width: 44, height: 44).contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Mémo de la méthode")
                .accessibilityIdentifier("aide")
            }
            ProfileHeaderButton(size: 56)
        }
        .padding(.top, 8)
        .padding(.horizontal, 16).padding(.bottom, 10)
        .background {
            Rectangle().fill(.ultraThinMaterial)
                .overlay(T.bg.opacity(0.55))
                .ignoresSafeArea(edges: .top)
        }
    }
}

extension View {
    /// Pose l'en-tête figé en haut de la page et cache la barre de navigation
    func pageHeader(title: LocalizedStringKey, over: String? = nil, help: Bool = false) -> some View {
        safeAreaInset(edge: .top, spacing: 0) { PageHeader(title: title, over: over, help: help) }
            .toolbar(.hidden, for: .navigationBar)
    }

    /// Une autre séance est en cours : l'enregistrer ou l'abandonner avant d'en lancer une autre
    func conflictDialog(ui: UIState, store: Store) -> some View {
        confirmationDialog(String(localized: "\(P.day(ui.conflict?.openDay ?? "").titleL) est en cours"), isPresented: Binding(get: { ui.conflict != nil }, set: { if !$0 { ui.conflict = nil } }),
                           titleVisibility: .visible, presenting: ui.conflict) { c in
            Button("L'enregistrer") { resolveConflict(c, save: true, store: store) }
            Button("L'abandonner (restaurable 24 h)", role: .destructive) { resolveConflict(c, save: false, store: store) }
            Button("Annuler", role: .cancel) {}
        } message: { c in
            Text("Que veux-tu en faire avant de démarrer \(P.day(c.day).titleL) ?")
        }
    }

    /// Fiche profil présentée par l'onglet affiché (une présentation par onglet)
    func profileSheet(tab: Int, ui: UIState, store: Store) -> some View {
        sheet(isPresented: Binding(get: { ui.showProfile && ui.tab == tab }, set: { if !$0 { ui.showProfile = false } })) {
            ProfileView().environment(store).environment(ui)
        }
    }
}

/// Appareil photo pour la photo de profil
struct CameraPicker: UIViewControllerRepresentable {
    var done: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let c = UIImagePickerController()
        c.sourceType = .camera
        c.cameraDevice = .front
        c.delegate = context.coordinator
        return c
    }
    func updateUIViewController(_ c: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ p: CameraPicker) { parent = p }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let img = info[.originalImage] as? UIImage { parent.done(img) }
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}

extension String {
    func ifEmpty(_ s: String) -> String { isEmpty ? s : self }
}

/// Une étape : en-tête avec statut calculé, exercices, bouton du coach.
struct StepCard: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    let index: Int
    let block: Block
    let day: Day
    let week: String
    /// Séance déjà enregistrée : ses résultats et ses charges, en lecture seule (toucher une ligne ouvre la modification)
    var saved: Draft? = nil
    let onResult: (String) -> Void
    @State private var muscles = false
    /// Rangée ouverte par un glissement (une seule à la fois)
    @State private var ouverte: String?
    @State private var retrait: String?
    @State private var tempoDe: String?
    @State private var remettre = false

    var body: some View {
        let fmt = P.fmt(block, upper: day.upper, week: week)
        let d = saved ?? store.draft(day.id, week)
        let res = block.ex.map { d.res[$0 + "|" + fmt]?.state }
        let done = !res.isEmpty && res.allSatisfy { $0 != nil }
        let skipped = res.filter { $0 == "skip" }.count
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(P.stepTitle(block, index: index)).sectionLabel()
                if block.base != nil {
                    // Étape modifiée pour cette séance : toucher la pastille la remet comme au programme
                    Button { remettre = true } label: {
                        Text("Modifiée aujourd'hui").font(.caption2.bold()).foregroundStyle(T.accent)
                            .padding(.horizontal, 6).padding(.vertical, 2).background(Capsule().fill(T.accentSoft))
                    }
                    .accessibilityIdentifier("modifiee-\(index)")
                }
                Spacer()
                status(done: done, skipped: skipped, all: res.count, part: res.contains("part") || (saved == nil && d.gardees.contains(index)))
            }
            // Muscles principaux de l'étape, d'un coup d'œil avant le coach ; toucher : la planche de l'étape
            let exs = block.ex.map { store.actual($0, d) }
            let m = Anatomy.muscles(exs)
            let fam = Anatomy.families(m.primary) + (Anatomy.cardio(exs) ? [L("Cœur et poumons")] : [])
            if !fam.isEmpty {
                Button { muscles = true } label: {
                    HStack(spacing: 6) {
                        Circle().fill(T.accent).frame(width: 6, height: 6)
                        Text(fam.joined(separator: " · ")).font(.caption.weight(.bold)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
                .foregroundStyle(T.accent)
                .accessibilityIdentifier("muscles-etape-\(index)")
                .sheet(isPresented: $muscles) {
                    MusclesDetailSheet(title: L("Muscles de l'étape"), subtitle: P.stepTitle(block, index: index),
                                       primary: m.primary, support: m.support, cardio: Anatomy.cardio(exs))
                    .environment(store)
                }
            }
            VStack(spacing: 0) {
                ForEach(block.ex, id: \.self) { x in
                    let real = store.actual(x, d)
                    let tempo: (() -> Void)? = fmt == "37" && Tempo.connu(real) ? { tempoDe = real } : nil
                    if saved != nil {
                        ExerciseLine(x: x, fmt: fmt, dayId: day.id, week: week, saved: saved, onResult: { onResult(x) })
                    } else {
                    Glissable(ouvert: Binding(get: { ouverte == x }, set: { ouverte = $0 ? x : nil }), haut: x == block.ex.first,
                              tempo: tempo,
                              retirer: { retrait = x }) {
                        ExerciseLine(x: x, fmt: fmt, dayId: day.id, week: week, onResult: { onResult(x) })
                    }
                    }
                    if x != block.ex.last { Divider().padding(.leading, 56) }
                }
                // Étape gardée en partie : on peut la reprendre où elle s'est arrêtée
                if saved == nil && (!done || d.gardees.contains(index)) {
                    Button {
                        launchCoach(store: store, ui: ui, day: day, week: week, block: index)
                    } label: {
                        Label("Lancer le coach", systemImage: "play.fill").font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .foregroundStyle(T.accent)
                    .accessibilityIdentifier("coach-\(index)")
                    .padding(.top, 4)
                }
                Text(P.subtitle(block, fmt: fmt)).font(.caption).foregroundStyle(T.sub)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 2)
            }
            .padding(12)
            .card()
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .confirmationDialog(retrait.map { String(localized: "Retirer « \(P.name(store.actual($0, d))) »") } ?? "",
                            isPresented: Binding(get: { retrait != nil }, set: { if !$0 { retrait = nil } }), titleVisibility: .visible) {
            Button("Pour la séance d'aujourd'hui seulement") { retirer(aujourdhui: true) }
            // Exercice ajouté pour aujourd'hui seulement : pas dans le programme, une seule proposition
            if !(retrait.map { Edition.duJourSeulement($0, block, day.plan) } ?? false) {
                Button("Retirer du programme", role: .destructive) { retirer(aujourdhui: false) }
            }
            Button("Annuler", role: .cancel) { retrait = nil }
        } message: {
            let autre = block.ex.first { $0 != retrait }.map { P.name(store.actual($0, d)) }
            Text(autre.map { String(localized: "L'étape \(index + 1) garde \($0) seul.") } ?? String(localized: "L'étape \(index + 1) disparaît."))
        }
        .alert(String(localized: "Réinitialiser le tempo de \(P.name(tempoDe ?? block.ex[0])) ?"),
               isPresented: Binding(get: { tempoDe != nil }, set: { if !$0 { tempoDe = nil } })) {
            Button("Réinitialiser", role: .destructive) { if let x = tempoDe { Tempo.reinitialiser(x) }; tempoDe = nil }
            Button("Annuler", role: .cancel) { tempoDe = nil }
        } message: {
            Text(String(localized: "Il repart de \(nf(Tempo.depart(tempoDe ?? block.ex[0]))) s par répétition. Les autres exercices ne changent pas."))
        }
        .alert("Remettre l'étape comme au programme ?", isPresented: $remettre) {
            Button("Remettre") { store.editer(day.id, week: week) { p, _ in Edition.remettre(block.id, &p) } }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Les changements faits pour cette séance sont annulés.")
        }
    }

    private func retirer(aujourdhui: Bool) {
        guard let x = retrait else { return }
        retrait = nil
        store.editer(day.id, week: week) { p, date in Edition.retirer(x, de: block.id, &p, jour: aujourdhui ? date : nil) }
    }

    private func status(done: Bool, skipped: Int, all: Int, part: Bool) -> some View {
        let (text, fg, bg): (String, Color, Color) = !done
            ? (L("À faire"), T.sub, T.skipSoft)
            : part ? (L("En partie"), T.part, T.partSoft)
            : (skipped == 0 ? (L("Validé"), T.ok, T.okSoft)
               : (skipped == all ? (L("Non fait"), T.sub, T.skipSoft) : (String(localized: "Terminé · \(skipped) non fait"), T.part, T.partSoft)))
        return Text(text).font(.caption.weight(.heavy)).foregroundStyle(fg)
            .padding(.horizontal, 9).padding(.vertical, 3)
            .background(Capsule().fill(bg))
    }
}

/// Glisser une rangée vers la gauche : « Tempo » (exercice en 3/7 déjà mesuré) et « Retirer »
struct Glissable<Content: View>: View {
    @Binding var ouvert: Bool
    /// Première rangée de la carte : les boutons montent jusqu'au bord de la carte
    let haut: Bool
    let tempo: (() -> Void)?
    let retirer: () -> Void
    let content: Content
    @GestureState private var drag: CGFloat = 0

    init(ouvert: Binding<Bool>, haut: Bool = false, tempo: (() -> Void)?, retirer: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        _ouvert = ouvert; self.haut = haut; self.tempo = tempo; self.retirer = retirer; self.content = content()
    }

    private var largeur: CGFloat { tempo == nil ? 74 : 148 }

    var body: some View {
        let x = min(0, max(-largeur - 24, (ouvert ? -largeur : 0) + drag))
        content
            .padding(.horizontal, 12).padding(.top, haut ? 12 : 0)
            .background(T.card)
            .offset(x: x)
            .background(alignment: .trailing) {
                HStack(spacing: 0) {
                    if let tempo { action(L("Tempo"), "arrow.counterclockwise", Color(hex: 0x8E8E93), "glisser-tempo") { ouvert = false; tempo() } }
                    action(L("Retirer"), "trash.fill", T.accent, "glisser-retirer") { ouvert = false; retirer() }
                }
                .opacity(x < 0 ? 1 : 0)
            }
            .padding(.horizontal, -12).padding(.top, haut ? -12 : 0)
            // Le défilement vertical garde la main : seul un geste surtout horizontal ouvre la rangée
            .simultaneousGesture(DragGesture(minimumDistance: 20)
                .updating($drag) { v, st, _ in if abs(v.translation.width) > abs(v.translation.height) * 1.5 { st = v.translation.width } }
                .onEnded { v in
                    guard abs(v.translation.width) > abs(v.translation.height) * 1.5 else { return }
                    withAnimation(.snappy) { ouvert = (ouvert ? -largeur : 0) + v.translation.width < -largeur / 2 }
                })
            .accessibilityAction(named: Text("Retirer")) { retirer() }
    }

    private func action(_ t: String, _ icon: String, _ c: Color, _ id: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.title3.weight(.semibold))
                Text(t).font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(.white).frame(width: 74).frame(maxHeight: .infinity).background(c)
        }
        .accessibilityIdentifier(id)
    }
}

struct ExerciseLine: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    let x: String
    let fmt: String
    let dayId: String
    let week: String
    var saved: Draft? = nil
    let onResult: () -> Void
    private var key: String { x + "|" + fmt }
    private var missingId: String { dayId + "|" + week + "|" + key }
    private var cardio: Bool { fmt.hasPrefix("cardio") }

    var body: some View {
        let d = saved ?? store.draft(dayId, week)
        let real = store.actual(x, d)
        let last = store.last(real, fmt)
        let r = d.res[key]
        let kg = Binding<Double?>(
            get: { d.kg[key] ?? store.startKg(real, fmt) },
            set: { v in
                var dd = store.draft(dayId, week)
                dd.kg[key] = v.flatMap { Store.clampKg($0) }
                store.setDraft(dd, dayId, week)
                if dd.kg[key] != nil { ui.missingKg.remove(missingId) }
            })
        let missing = ui.missingKg.contains(missingId)
        HStack(spacing: 12) {
            Button(action: onResult) { ResultDot(state: r?.state) }
                .accessibilityLabel("Résultat de \(P.name(real))")
                .accessibilityIdentifier("resultat-\(x)")
            Image(systemName: P.icon(real)).font(.title3).foregroundStyle(T.accent).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(P.name(real, fmt: fmt)).font(.subheadline.weight(.bold)).foregroundStyle(r?.state == "skip" ? T.sub : T.ink)
                let n = note(r, last: last, swapped: real != x)
                if !n.isEmpty {
                    Text(n).font(.caption).foregroundStyle(r?.state == "part" ? T.part : T.sub).lineLimit(3)
                }
            }
            Spacer(minLength: 4)
            // Cardio : pas de charge ; calories et résistance se notent en fin d'étape
            if !cardio {
            if saved != nil {
                Text(kg.wrappedValue.map { nf($0) } ?? "–").font(.body.monospacedDigit().weight(.semibold))
                    .frame(width: 58, alignment: .trailing)
                    .padding(6).background(RoundedRectangle(cornerRadius: 8).fill(T.bg))
            } else {
            TextField("kg", value: kg, format: .number.precision(.fractionLength(0...1)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.body.monospacedDigit().weight(.semibold))
                .frame(width: 58)
                .padding(.vertical, 6).padding(.horizontal, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(missing ? T.accentSoft : T.bg))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(T.accent, lineWidth: missing ? 2.5 : 0))
                .accessibilityLabel(missing ? Text("Charge à renseigner pour \(P.name(real))") : Text("Charge de \(P.name(real))"))
                .accessibilityIdentifier("kg-\(x)")
            }
            Text("kg").font(.caption).foregroundStyle(missing ? T.accent : T.sub)
            }
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottomTrailing) {
            if missing {
                Text("Indique la charge pour lancer le coach").font(.caption2.weight(.bold)).foregroundStyle(T.accent)
                    .offset(y: 6)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { if saved != nil { onResult() } }
        .id(missingId)
    }

    private func note(_ r: ExRes?, last: (entry: Entry, date: String)?, swapped: Bool) -> String {
        var s: String
        switch r?.state {
        case "ok": s = cardio ? r.map { Self.cardioNote($0) } ?? L("Fait") : L("Toutes les séries réussies")
        case "part" where cardio && r?.mins != nil: s = L("En partie") + " · " + (r.map { Self.cardioNote($0) } ?? "")
        case "part": s = L("En partie") + (r?.last.map { " · " + $0.map(String.init).joined(separator: " / ") } ?? "")
        case "skip": s = L("Non fait") + (r?.why.map { " · " + L($0).lowercased() } ?? "")
        default:
            if cardio { s = last.map { Self.cardioNote($0.entry) + " · " + D.label($0.date) } ?? "" }
            else if let l = last { s = String(localized: "Dernière fois (\(D.label(l.date))) : \(nf(l.entry.kg)) kg") }
            else if P.defaults[x] != nil { s = L("Charge de départ, à ajuster") }
            else { s = L("Pas encore de charge notée") }
        }
        if swapped { s = String(localized: "Remplace \(P.name(x)) · ") + s }
        if cardio { return s }
        if P.unCote(x) && r == nil { s += L(" · 1 côté à la fois") }
        return s
    }
}

extension ExerciseLine {
    /// « 25 min · 7,5 km · Résistance 8 / 4 · 250 kcal », ou « 20 min » si rien n'a été noté
    static func cardioNote(_ e: some CardioData) -> String {
        var p: [String] = e.mins.map { ["\($0) min"] } ?? []
        if let k = e.km { p.append(nf(k) + " km") }
        if let r = e.resist, !r.isEmpty { p.append(String(localized: "Résistance \(r.map(String.init).joined(separator: " / "))")) }
        if let k = e.kcal { p.append("\(k) kcal") }
        return p.isEmpty ? L("Fait") : p.joined(separator: " · ")
    }
}

struct ResultDot: View {
    var state: String?
    /// Onde qui s'échappe du rond quand l'exercice vient d'être validé
    @State private var wave = false
    var body: some View {
        let (bg, border, icon, fg): (Color, Color, String, Color) = {
            switch state {
            case "ok": return (T.ok, T.ok, "checkmark", .white)
            case "part": return (T.partSoft, Color(hex: 0xC98A00), "minus", T.part)
            case "skip": return (T.skipSoft, T.skipSoft, "xmark", T.sub)
            default: return (.white, Color(hex: 0xCFCFCA), "", .clear)
            }
        }()
        return ZStack {
            Circle().fill(bg)
            Circle().strokeBorder(border, lineWidth: 2)
            if !icon.isEmpty { Image(systemName: icon).font(.system(size: 13, weight: .heavy)).foregroundStyle(fg) }
        }
        .frame(width: 30, height: 30)
        .background {
            Circle().strokeBorder(T.ok, lineWidth: 3)
                .scaleEffect(wave ? 2.1 : 1).opacity(wave ? 0 : 0.8)
                .opacity(wave || state != nil ? 1 : 0)
                .allowsHitTesting(false)
        }
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
        .onChange(of: state) { old, new in
            guard new != nil, new != old else { return }
            wave = false
            withAnimation(.easeOut(duration: 0.7)) { wave = true }
        }
    }
}

/// Avant de lancer le coach : chaque exercice de l'étape doit avoir une charge.
/// Sinon le téléphone vibre, les champs vides s'entourent de rouge et la page défile jusqu'au premier.
@MainActor func kgReady(store: Store, ui: UIState, day: Day, week: String, block: Int) -> Bool {
    let miss = store.missingKg(day: day, week: week, block: block)
    guard !miss.isEmpty else { return true }
    let ids = miss.map { day.id + "|" + week + "|" + $0 }
    ui.missingKg.formUnion(ids)
    ui.missingFocus = nil
    DispatchQueue.main.async { ui.missingFocus = ids.first }
    Haptics.missing()
    return false
}

/// Séance à lancer alors qu'une autre est encore ouverte
struct CoachStart: Equatable {
    var day: String, week: String, block: Int
    var openDay: String, openWeek: String
}

/// Lance le coach. Une seule séance à la fois : si une autre est ouverte, on demande d'abord quoi en faire.
@MainActor func launchCoach(store: Store, ui: UIState, day: Day, week: String, block: Int) {
    guard kgReady(store: store, ui: ui, day: day, week: week, block: block) else { return }
    let e = CoachEngine.shared
    let open: (String, String)? = e.active && !e.free ? (e.dayId, e.week) : store.openSession().map { ($0.day, $0.week) }
    if let open, open != (day.id, week) {
        ui.conflict = CoachStart(day: day.id, week: week, block: block, openDay: open.0, openWeek: open.1)
        return
    }
    if open == nil { Sante.shared.startLive() }
    e.start(day: day.id, week: week, block: block, at: store.reprendreEtape(day: day, week: week, block: block))
}

/// Réponse à « … est en cours » : l'enregistrer ou l'abandonner, puis lancer la nouvelle
@MainActor func resolveConflict(_ c: CoachStart, save: Bool, store: Store) {
    let e = CoachEngine.shared
    if e.active && e.dayId == c.openDay {
        if save { e.finishSession() } else { e.abandonSession(day: c.openDay, week: c.openWeek) }
    } else if save {
        store.finishSession(day: P.day(c.openDay), week: c.openWeek)
    } else {
        e.abandonSession(day: c.openDay, week: c.openWeek)
    }
    Sante.shared.startLive()
    e.start(day: c.day, week: c.week, block: c.block)
}
