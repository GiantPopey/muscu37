import SwiftUI

struct TodayView: View {
    @Environment(Store.self) var store
    @Environment(UIState.self) var ui
    @State var dayId: String = Store.shared.jourAffiche()
    /// Séance proposée la dernière fois : revenir d'un autre onglet garde celle choisie, sauf si la proposition a changé
    @State var proposee = Store.shared.jourAffiche()
    @State var returnDays: Int?
    @State var resultFor: ResultTarget?
    @State var showAdvice = false
    @State var showEditor = false
    @State var editLog: LogItem?
    @State var confirmWeek = false
    @State var msg = ""
    @State var catchUp: CatchUp?
    /// « Reprendre » touché dans « Tu as continué sans l'appli ? » : le coach s'ouvre une fois la feuille fermée
    @State var reprise = false
    @State var confirmAbandon = false
    @State var confirmRestaurer = false
    /// Séance à terminer alors qu'il reste des étapes : on confirme
    @State var aFinir: (day: String, week: String)?
    @Environment(\.scenePhase) var phase

    var body: some View {
        // Séance de ce jour déjà enregistrée (et pas de nouvelle séance en cours) : elle reste affichée, cochée, pendant 24 h
        let ouverte = store.openSession()
        let savedLog = ouverte?.day == dayId ? nil : store.todayLog(dayId)
        // La dernière séance du programme fait changer la semaine : la séance affichée garde la sienne
        let week = savedLog?.week ?? (ouverte?.day == dayId ? ouverte?.week : nil) ?? store.week
        feuilles(page(ouverte, savedLog, week), week: week)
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

    /// La page qui défile, sous son en-tête figé
    private func page(_ ouverte: (day: String, week: String, draft: Draft)?, _ savedLog: LogItem?, _ week: String) -> some View {
        NavigationStack {
          ScrollViewReader { proxy in
            ScrollView {
                liste(ouverte, savedLog, week)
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
    }

    /// Contenu de la page, de haut en bas
    private func liste(_ ouverte: (day: String, week: String, draft: Draft)?, _ savedLog: LogItem?, _ week: String) -> some View {
        let day = P.day(dayId)
        let blocks = day.blocks(week, on: savedLog?.date)
        let draft = store.draft(dayId, week)
        let saved = savedLog.map { store.brouillon(de: $0) }
        let advices = store.advices(day: day, week: week)
        let savedToday = savedLog.map { l in Set(l.entries.filter { $0.result != "skip" }.compactMap(\.step)).count }
        let doneCount = blocks.enumerated().filter { store.stepDone($0.element, fmt: P.fmt($0.element, upper: day.upper, week: week), draft) }.count
        return VStack(alignment: .leading, spacing: 16) {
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

            if savedLog == nil && !advices.isEmpty && !draft.advised { chargesARevoir(advices.count) }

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
    }

    /// « 2 charges à revoir »
    private func chargesARevoir(_ n: Int) -> some View {
        Button { showAdvice = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "arrow.up.arrow.down.circle.fill").font(.title2).foregroundStyle(T.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(n) charge\(n > 1 ? "s" : "") à revoir").font(.headline).foregroundStyle(T.ink)
                    Text("D'après tes ressentis des dernières séances").font(.caption).foregroundStyle(T.sub)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(T.sub)
            }
            .padding(14).card()
        }
        .buttonStyle(.plain)
    }

    /// Feuilles ouvertes depuis cet écran
    private func feuilles(_ page: some View, week: String) -> some View {
        page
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
    }

    /// Muscles du jour : une ligne repliée ; l'image s'ouvre au toucher
    func musclesRow(day: Day, week: String, draft: Draft, done: Bool, faite: LogItem?) -> some View {
        // Séance enregistrée : seulement les muscles vraiment travaillés
        let exs = faite.map { l in l.entries.filter { $0.result != "skip" }.map(\.ex) } ?? day.blocks(week).flatMap(\.ex).map { store.actual($0, draft) }
        let m = Anatomy.muscles(exs)
        // Séance faite : muscles travaillés ; sinon muscles à travailler
        return MusclesRow(title: faite != nil ? L("Muscles travaillés") : done ? L("Muscles travaillés aujourd'hui") : L("Muscles à travailler aujourd'hui"), primary: m.primary, support: m.support,
                          cardio: Anatomy.cardio(exs))
            .accessibilityIdentifier("muscles-du-jour")
    }

    func hero(day: Day, week: String, blocks: [Block], done draftDone: Int, saved: Int?, duree: TimeInterval?, enCours: Bool) -> some View {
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

    func stat(_ v: String, _ l: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(v).font(T.display(26)).foregroundStyle(T.ink)
            Text(l).font(.caption2.weight(.bold)).textCase(.uppercase).foregroundStyle(T.sub)
        }
        .padding(.trailing, 14)
    }

    /// Séance enregistrée : on la corrige par sa ligne, pas le programme par erreur
    func auProgramme(modifiable: Bool) -> some View {
        HStack {
            Text("Au programme").sectionLabel()
            Spacer()
            if modifiable { Button("Modifier") { showEditor = true }.font(.subheadline.bold()) }
        }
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
