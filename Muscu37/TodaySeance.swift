import SwiftUI

/// Aujourd'hui : séance en cours, enregistrée, abandonnée ou à rattraper
extension TodayView {
    /// « Séance enregistrée » (toucher pour modifier), et la séance suivante, prête à démarrer
    func enregistree(_ l: LogItem) -> some View {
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
    func abandonnee(_ a: Abandon) -> some View {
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

    func restaurer() {
        guard let d = store.restaurerSeance() else { return }
        Haptics.success()
        withAnimation(.snappy) { dayId = d }
    }

    /// Séance restée ouverte pendant une longue absence : proposer de noter ce qui a été fait
    func checkCatchUp() {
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

    /// Séance commencée et pas terminée : reprise d'un toucher, sans question à l'ouverture
    func ongoing(_ o: (day: String, week: String, draft: Draft)) -> some View {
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

    func reprendreSeance() {
        guard reprise else { return }
        reprise = false
        if let o = store.openSession() { resume(o) }
    }

    func resume(_ o: (day: String, week: String, draft: Draft)) {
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

    func questionFin(_ carte: some View) -> some View {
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
    func demanderFin(_ day: String, _ week: String) {
        let d = store.draft(day, week)
        if store.etapesFaites(day: day, week: week, d) < P.day(day).blocks(week).count, !d.res.isEmpty || d.doneSets > 0 { aFinir = (day, week) }
        else { finish(day: P.day(day), week: week) }
    }

    func finish(day: Day, week: String) {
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
