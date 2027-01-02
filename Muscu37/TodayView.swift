import SwiftUI

struct TodayView: View {
    @Environment(Store.self) var store
    @Environment(UIState.self) var ui
    @State var dayId: String = Store.shared.jourAffiche()
    /// Séance proposée la dernière fois : revenir d'un autre onglet garde celle choisie, sauf si la proposition a changé
    @State var proposee = Store.shared.jourAffiche()
    @State var returnDays: Int?
    @State var showAdvice = false
    /// Charge conseillée touchée en plein écran
    @State var conseil: Advice?
    @State var showEditor = false
    @State var editLog: LogItem?
    @State var confirmWeek = false
    /// « Terminer » touché alors que rien n'est noté : le message s'affiche au-dessus du bouton
    @State var rien = false
    @State var catchUp: CatchUp?
    /// « Reprendre » touché dans « Tu as continué sans l'appli ? » : le coach s'ouvre une fois la feuille fermée
    @State var reprise = false
    @State var confirmAbandon = false
    @State var confirmRestaurer = false
    @State var showMuscles = false
    /// Étape dépliée dans la liste (une seule), et exercice dont on note le résultat
    @State var depliee: Int?
    @State var resultat: ResultTarget?
    /// Étape cochée depuis son numéro
    @State var coche: FeelTarget?
    /// Étape glissée vers la gauche, et celle qu'on demande de retirer
    @State var rangeeGlissee: Int?
    @State var aDecocher: EtapeVue?
    @State var etapeRetiree: EtapeVue?
    /// Étape modifiée aujourd'hui à remettre comme au programme
    @State var aRemettre: EtapeVue?
    /// « Ajouter » touché sur une étape glissée, exercice choisi, puis question posée
    @State var ajoutApres: EtapeVue?
    @State var choisie: (x: String, apres: String)?
    @State var etapeAjoutee: (x: String, apres: String)?
    @State var confirmSupprimer = false
    @State var ligneGlissee = false
    /// Étape montrée en plein écran
    @State var pageEtape: Int?
    @AppStorage("accueilPleinEcran") var pleinEcran = false
    /// Jour où la page de repos a été passée
    @AppStorage("reposVu") var reposVu = ""
    /// Bulle « ? » du mémo ; Profil › Bouton d'aide
    @AppStorage("memoVisible") var memoVisible = true
    @State var engine = CoachEngine.shared
    /// Séance à terminer alors qu'il reste des étapes : on confirme
    @State var aFinir: (day: String, week: String)?
    @Environment(\.scenePhase) var phase

    var body: some View {
        let a = accueil(dayId)
        let repos = store.openSession() == nil && a.saved == nil && reposVu != Store.today() && !(store.data.abandon?.valable() ?? false) ? store.repos() : nil
        questionAbandon(questionFin(feuilles(page(a, repos), a)))
        .onAppear {
            let j = store.jourAffiche()
            if j != proposee { proposee = j; dayId = j }
            if store.needsReturnPrompt, let d = store.daysSinceLast() {
                store.markReturnAsked()
                returnDays = d
            }
            checkCatchUp()
        }
        // « Fin » touché entre deux étapes : la question vient une fois l'écran fermé
        .onChange(of: ui.terminer?.id) { _, v in
            guard v != nil, let f = ui.terminer else { return }
            ui.terminer = nil
            dayId = f.day
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { demanderFin(f.day, f.week) }
        }
        .onChange(of: dayId) { depliee = nil }
        // « Aujourd'hui » retouché : en plein écran, la première étape (la liste remonte toute seule)
        .onChange(of: ui.remonter) { if ui.tab == 0, pleinEcran { withAnimation(.snappy) { pageEtape = 0 } } }
        // Le coach s'ouvre : la liste se replie
        .onChange(of: engine.active) { _, v in if v { depliee = nil } }
        .onChange(of: phase) { _, p in if p == .active { checkCatchUp() } }
        // Séance lancée depuis une notification
        .onChange(of: ui.jour) { _, j in if let j { dayId = j; ui.jour = nil } }
        // Séance enregistrée (coach, mini-barre…) : l'écran reste sur elle
        .onChange(of: store.data.logs.count) { proposee = store.jourAffiche(); dayId = proposee }
    }

    /// Ce que montre un jour : sa séance déjà enregistrée reste affichée, cochée, pendant 24 h (sauf si une nouvelle est en cours)
    func accueil(_ jour: String) -> Accueil {
        let ouverte = store.openSession(), ici = ouverte?.day == jour
        let saved = ici ? nil : store.todayLog(jour)
        // La dernière séance du programme fait changer la semaine : la séance affichée garde la sienne
        let week = saved?.week ?? (ici ? ouverte?.week : nil) ?? store.week
        return store.accueil(jour, week: week, saved: saved, ouverte: ici, coach: engine.active && !engine.free && engine.dayId == jour ? engine.blockIndex : nil)
    }

    /// Séance déjà commencée ou enregistrée : sa semaine ne change plus
    private func semaine(_ a: Accueil) -> (() -> Void)? { a.saved == nil && !a.ouverte ? { confirmWeek = true } : nil }

    /// Liste ou plein écran, sous le même en-tête figé : date, « Aujourd'hui » et photo restent en haut
    private func page(_ a: Accueil, _ repos: Date?) -> some View {
        NavigationStack {
            Group {
                if pleinEcran, repos == nil { plein(a) } else { defilante(a, repos) }
            }
            .pageHeader(title: "Aujourd'hui", onglet: 0, over: Date().formatted(.dateTime.weekday(.wide).day().month(.wide)) + String(localized: " · Semaine \(a.week)"), onOver: semaine(a))
            .overlay { if memoVisible, !pleinEcran { MemoBubble().padding(.bottom, BarreOnglets.hauteur) } }
            .background(T.bg)
            .essaiAccueil()
            .alert("Passer en semaine \(a.week == "A" ? "B" : "A") ?", isPresented: $confirmWeek) {
                Button("Passer en semaine \(a.week == "A" ? "B" : "A")") { store.toggleWeek() }
                Button("Annuler", role: .cancel) {}
            } message: {
                Text("Le format de la Force change (4×5 ↔ 4×8). D'habitude, la semaine change toute seule à la fin du programme.")
            }
        }
    }

    private func plein(_ a: Accueil) -> some View {
        VStack(spacing: 0) {
            if let x = store.data.abandon, x.valable() { abandonnee(x).padding(.horizontal, 20).padding(.bottom, 6) }
            PleinEcran(a: a, dayId: $dayId, etape: $pageEtape, pleinEcran: $pleinEcran, voisin: accueil,
                       muscles: { showMuscles = true }, modifier: { modifier(a) }, conseils: conseils(a), revoir: { conseil = $0 },
                       rien: rien, terminer: { demanderFin(a.day.id, a.week) }, abandonner: { confirmAbandon = true }) { i in
                if let i { launchCoach(store: store, ui: ui, day: a.day, week: a.week, block: i) } else { action(a) }
            }
        }
    }

    private func defilante(_ a: Accueil, _ repos: Date?) -> some View {
        ScrollViewReader { proxy in
        ScrollView {
            Group {
                if let repos {
                    ReposView(prochaine: repos, voir: { withAnimation(.snappy) { reposVu = Store.today() } }) {
                        reposVu = Store.today()
                        action(a)
                    }
                } else { liste(a) }
            }
            .padding(.horizontal, 20).padding(.top, 2)
            .padding(.bottom, 150)
            .id("haut")
        }
        // Séance abandonnée ou restaurée : sa ligne est en haut
        .onChange(of: store.data.abandon?.date) { withAnimation(.snappy) { proxy.scrollTo("haut", anchor: .top) } }
        // Essai guidé : « Démarrer » est en haut
        .onChange(of: Essai.shared.phase) { _, p in if p == .accueil { proxy.scrollTo("haut", anchor: .top) } }
        // L'étape dépliée reste visible en entier, au-dessus de la barre d'onglets
        .onChange(of: depliee) { _, i in
            guard let i else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { withAnimation(.snappy) { proxy.scrollTo("rangee-\(i)") } }
        }
        }
    }

    /// Un conseil disparaît une fois la charge du jour choisie
    private func conseils(_ a: Accueil) -> [Advice] {
        a.saved == nil && !a.draft.advised ? store.conseils(day: a.day, week: a.week).filter { a.draft.kg[$0.key] == nil } : []
    }

    /// Contenu de la page, de haut en bas
    private func liste(_ a: Accueil) -> some View {
        let conseils = self.conseils(a)
        return VStack(alignment: .leading, spacing: 12) {
            if let x = store.data.abandon, x.valable() { abandonnee(x) }
            carte(a)
            if a.saved == nil, let l = store.doneLogs.last { derniere(l) }
            ChoixJour(a: a, dayId: $dayId)
            if !conseils.isEmpty {
                ligne(conseils.contains { $0.to >= $0.from } ? "arrow.up" : "arrow.down", conseils.count == 1 ? L("1 charge à revoir") : String(localized: "\(conseils.count) charges à revoir"),
                      L("D'après tes ressentis"), id: "charges-a-revoir") { showAdvice = true }
            }
            if a.saved != nil { suivante(a) }
            enTeteEtapes(a)
            listeEtapes(a, conseils)
            if a.commencee { fin(a) }
        }
    }

    /// Feuilles ouvertes depuis cet écran
    private func feuilles(_ page: some View, _ a: Accueil) -> some View {
        page
        .sheet(item: $resultat) { ResultSheet(target: $0).environment(store).presentationDetents([.large]) }
        .sheet(item: $coche) { f in StepFeelSheet(target: f, aLaMain: true) { cochee(f, xp: $0) }.environment(store).presentationDetents([.large]) }
        .sheet(item: $conseil) { c in
            ConseilSheet(conseil: c, dayId: dayId, week: a.week).environment(store).presentationDetents([.height(330)]).presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showMuscles) {
            let exs = exercices(a), m = muscles(a)
            MusclesDetailSheet(title: a.saved != nil ? L("Muscles travaillés") : L("Muscles de la séance"),
                               primary: m.primary, support: m.support, cardio: Anatomy.cardio(exs))
                .environment(store).presentationDetents([.large])
        }
        // Charge manquante : l'étape se déplie, son champ entouré de rouge (en plein écran, elle défile jusqu'à elle)
        .onChange(of: ui.missingFocus) { _, v in
            guard let v, let i = a.etapes.first(where: { e in e.block.ex.contains { v == a.day.id + "|" + a.week + "|" + $0 + "|" + e.fmt } })?.id else { return }
            if pleinEcran { withAnimation(.snappy) { pageEtape = i } } else if depliee != i { ouvrir(i, a) }
        }
        .sheet(isPresented: $showAdvice) {
            AdviceSheet(dayId: dayId, week: a.week).environment(store).presentationDetents([.large])
        }
        .conflictDialog(ui: ui, store: store)
        .changementDialog(ui: ui, store: store)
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
}

