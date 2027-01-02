import SwiftUI

/// Aujourd'hui : séance en cours, enregistrée, abandonnée ou à rattraper
extension TodayView {
    /// Séance abandonnée il y a moins de 24 h
    func abandonnee(_ a: Abandon) -> some View {
        let n = store.etapesFaites(day: a.day, week: a.week, a.draft, on: String(a.cle.prefix(10)))
        let heure = a.date.formatted(date: .omitted, time: .shortened)
        let etapes = n == 0 ? L("étape en cours") : n == 1 ? L("1 étape faite") : String(localized: "\(n) étapes faites")
        // Glisser vers la gauche : « Supprimer », pour de bon
        return Glissable(ouvert: $ligneGlissee, tempo: nil, nom: L("Supprimer"), marge: 0, teinte: false, retirer: { confirmSupprimer = true }) {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Séance interrompue").font(.subheadline.weight(.bold)).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.8)
                Text("\(P.day(a.day).titleL) · \(etapes) · à \(heure)").font(.footnote).foregroundStyle(T.sub).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 4)
            Button("La reprendre") { if store.openSession() == nil { restaurer() } else { confirmRestaurer = true } }
                .buttonStyle(PillButton(fill: Color(hex: 0xE4E4E0))).fixedSize()
                .accessibilityIdentifier("restaurer-seance")
        }
        .padding(.leading, 4).padding(.vertical, 4)
        }
        .onChange(of: confirmSupprimer) { if !confirmSupprimer { ligneGlissee = false } }
        .alert("Supprimer cette séance abandonnée ?", isPresented: $confirmSupprimer) {
            Button("Supprimer", role: .destructive) {
                ui.annulable(L("Séance supprimée"), store) { withAnimation(.snappy) { store.data.abandon = nil }; store.save() }
            }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Ses séries sont perdues. Tu as 10 secondes pour annuler.")
        }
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
        .transition(ligneGlissee ? .move(edge: .leading).combined(with: .opacity) : .opacity)
    }

    func restaurer() {
        var jour: String?
        ui.annulable(L("Séance restaurée"), store) { jour = store.restaurerSeance() }
        guard let jour else { ui.annulation = nil; return }
        Haptics.success()
        withAnimation(.snappy) { dayId = jour }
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

    /// Sous la liste, pendant la séance : la terminer, ou l'abandonner
    func fin(_ a: Accueil) -> some View {
        VStack(spacing: 2) {
            if !a.aEnregistrer {
                Button("Terminer et enregistrer") { demanderFin(a.day.id, a.week) }
                    .buttonStyle(PrimaryButton(color: T.ink, hauteur: 46))
                    .accessibilityIdentifier("terminer")
                    .messageRien(rien)
            }
            if a.ouverte {
                Button("Abandonner la séance") { confirmAbandon = true }
                    .font(.callout.weight(.semibold)).foregroundStyle(T.sub).frame(maxWidth: .infinity, minHeight: 44)
                    .accessibilityIdentifier("abandonner-seance")
            }
        }
    }

    func questionAbandon(_ page: some View) -> some View {
        page.alert(String(localized: "Abandonner \(P.day(dayId).titleL) ?"), isPresented: $confirmAbandon) {
            Button("Abandonner la séance", role: .destructive) {
                guard let o = store.openSession() else { return }
                CoachEngine.shared.abandonSession(day: o.day, week: o.week)
                withAnimation(.snappy) { dayId = store.jourAffiche() }
            }
            Button("Annuler", role: .cancel) {}
        } message: {
            if let o = store.openSession() {
                let n = store.etapesFaites(day: o.day, week: o.week, o.draft)
                if o.draft.res.isEmpty && o.draft.doneSets == 0 { Text("Aucune série faite pour l'instant.") }
                else if n == 0 { Text("Tes séries faites ne seront pas enregistrées. Tu pourras restaurer la séance pendant 24 h.") }
                else if n == 1 { Text("1 étape faite ne sera pas enregistrée. Tu pourras restaurer la séance pendant 24 h.") }
                else { Text("\(n) étapes faites ne seront pas enregistrées. Tu pourras restaurer la séance pendant 24 h.") }
            }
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
            // Exercice remplacé depuis, sans charge connue : elle se demande avant, comme à chaque lancement
            guard kgReady(store: store, ui: ui, day: P.day(o.day), week: o.week, block: c.block) else { return }
            e.start(day: c.day, week: c.week, block: c.block, at: c.at, end: c.end, paused: c.paused, warm: c.warm ?? false)
            return
        }
        let d = P.day(o.day)
        let blocks = d.blocks(o.week)
        let i = blocks.indices.first { !store.stepDone(blocks[$0], fmt: P.fmt(blocks[$0], upper: d.upper, week: o.week), o.draft) } ?? o.draft.gardees.min() ?? 0
        guard kgReady(store: store, ui: ui, day: d, week: o.week, block: i) else { return }
        e.start(day: o.day, week: o.week, block: i, at: store.reprise(day: d, week: o.week, block: i), warm: false)
    }

    func questionFin(_ carte: some View) -> some View {
        carte
            .alert(String(localized: "Terminer \(P.day(aFinir?.day ?? dayId).titleL) ?"), isPresented: Binding(get: { aFinir != nil }, set: { if !$0 { aFinir = nil } }), presenting: aFinir) { a in
                Button("Terminer et enregistrer") { finish(day: P.day(a.day), week: a.week) }
                Button("Continuer la séance", role: .cancel) {}
            } message: { a in
                let n = store.etapesFaites(day: a.day, week: a.week, store.draft(a.day, a.week).rendue), total = P.day(a.day).blocks(a.week).count
                let finies = n == 0 ? String(localized: "Aucune étape finie sur \(total).") : n == 1 ? String(localized: "1 étape finie sur \(total).") : String(localized: "\(n) étapes finies sur \(total).")
                Text(finies + " " + L("Les séries déjà faites sont gardées, le reste sera noté « Non fait »."))
            }
    }

    /// Il reste des étapes : on confirme avant d'enregistrer
    func demanderFin(_ day: String, _ week: String) {
        let d = store.draft(day, week).rendue, coach = CoachEngine.shared
        // Coach réduit, rien de fait : il continue, rien n'est perdu
        if coach.active, coach.dayId == day, d.res.isEmpty, d.doneSets == 0, coach.minutesVelo == 0 { direRien(); return }
        if store.etapesFaites(day: day, week: week, d) < P.day(day).blocks(week).count, !d.res.isEmpty || d.doneSets > 0 { aFinir = (day, week) }
        else { finish(day: P.day(day), week: week) }
    }

    func finish(day: Day, week: String) {
        if CoachEngine.shared.active && CoachEngine.shared.dayId == day.id { CoachEngine.shared.quit() }
        guard let log = store.finishSession(day: day, week: week) else {
            direRien()
            return
        }
        Haptics.success()
        CoachEngine.shared.ended = log
    }

    private func direRien() {
        Haptics.missing()
        withAnimation(.snappy) { rien = true }
        UIAccessibility.post(notification: .announcement, argument: L("Rien à enregistrer pour l'instant"))
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(6))
            withAnimation(.snappy) { rien = false }
        }
    }
}
