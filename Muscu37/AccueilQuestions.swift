import SwiftUI

/// Ajouter, retirer, remettre ou décocher une étape depuis la liste : chaque fois une question, et 10 secondes pour annuler
extension TodayView {
    func questionsEtapes(_ a: Accueil, _ liste: some View) -> some View {
        questionAjout(a, questionRetrait(a, liste))
        // Faite avec le coach : ses séries sont vraies, on demande avant de les effacer
        .alert(aDecocher.map { String(localized: "Décocher l'étape \($0.id + 1) ?") } ?? "", isPresented: Binding(get: { aDecocher != nil }, set: { if !$0 { aDecocher = nil } })) {
            Button("Décocher", role: .destructive) { if let e = aDecocher { aDecocher = nil; decocher(e, a) } }
            Button("Annuler", role: .cancel) { aDecocher = nil }
        } message: { Text("Ses séries faites avec le coach seront effacées.") }
    }

    private func questionRetrait(_ a: Accueil, _ liste: some View) -> some View {
        liste
        .confirmationDialog(etapeRetiree.map { L("Retirer l'étape") + " \($0.id + 1)" } ?? "", isPresented: Binding(get: { etapeRetiree != nil }, set: { if !$0 { etapeRetiree = nil; rangeeGlissee = nil } }),
                            titleVisibility: .visible) {
            Button("Pour la séance d'aujourd'hui seulement") { retirerEtape(a, aujourdhui: true) }
            if !(etapeRetiree.map { e in e.block.ex.allSatisfy { Edition.duJourSeulement($0, e.block, a.day.plan) } } ?? false) {
                Button("Retirer du programme", role: .destructive) { retirerEtape(a, aujourdhui: false) }
            }
            Button("Annuler", role: .cancel) { etapeRetiree = nil; rangeeGlissee = nil }
        } message: {
            Text(etapeRetiree?.block.ex.map { P.name(store.actual($0, a.draft)) }.joined(separator: " + ") ?? "")
        }
        .alert("Remettre l'étape comme au programme ?", isPresented: Binding(get: { aRemettre != nil }, set: { if !$0 { aRemettre = nil } }), presenting: aRemettre) { e in
            Button("Remettre") { store.editer(a.day.id, week: a.week) { p, _ in Edition.remettre(e.block.id, &p) } }
            Button("Annuler", role: .cancel) {}
        } message: { _ in
            Text("Les changements faits pour cette séance sont annulés.")
        }
    }

    /// « Ajouter » : l'exercice choisi devient une étape, juste après celle qu'on a glissée
    private func questionAjout(_ a: Accueil, _ liste: some View) -> some View {
        liste
        // La question attend que la bibliothèque soit refermée : posée pendant, elle ne s'afficherait pas
        .sheet(item: $ajoutApres, onDismiss: { etapeAjoutee = choisie; choisie = nil }) { e in
            ExerciseLibrary(title: L("Nouvelle étape"), bikeTypes: true) { choisie = (x: $0, apres: e.block.id) }.environment(store)
        }
        .confirmationDialog("Ajouter « \(etapeAjoutee.map { P.name($0.x, fmt: "cardio") } ?? "") »", isPresented: Binding(get: { etapeAjoutee != nil }, set: { if !$0 { etapeAjoutee = nil } }),
                            titleVisibility: .visible) {
            Button("Pour la séance d'aujourd'hui seulement") { ajouterEtape(a, aujourdhui: true) }
            Button("Dans le programme") { ajouterEtape(a, aujourdhui: false) }
            Button("Annuler", role: .cancel) { etapeAjoutee = nil }
        } message: {
            Text("Au plus 8 étapes rapportent de l'XP dans une séance.")
        }
    }

    private func ajouterEtape(_ a: Accueil, aujourdhui: Bool) {
        guard let n = etapeAjoutee else { return }
        etapeAjoutee = nil
        ui.annulable(L("Étape ajoutée"), store) {
            withAnimation(.snappy) {
                depliee = nil
                store.editer(a.day.id, week: a.week) { p, date in
                    var i = p.firstIndex { $0.id == n.apres } ?? p.count - 1
                    // Au programme : après les étapes de l'autre semaine, pour garder la même place les deux semaines
                    while !aujourdhui, i + 1 < p.count, let w = p[i + 1].week, w != a.week { i += 1 }
                    p.insert(P.newStep(n.x, only: aujourdhui ? date : nil), at: i + 1)
                }
            }
        }
    }

    private func retirerEtape(_ a: Accueil, aujourdhui: Bool) {
        guard let e = etapeRetiree else { return }
        etapeRetiree = nil
        ui.annulable(L("Étape retirée"), store) {
            withAnimation(.snappy) {
                depliee = nil
                rangeeGlissee = nil
                store.editer(a.day.id, week: a.week) { p, date in
                    for x in e.block.ex { Edition.retirer(x, de: e.block.id, &p, jour: aujourdhui ? date : nil) }
                }
            }
        }
    }

    /// Décocher : les séries et le ressenti de l'étape partent, ses charges restent ; annulable 10 secondes
    func decocher(_ e: EtapeVue, _ a: Accueil) {
        ui.annulable(L("Étape décochée"), store) {
            withAnimation(.snappy) {
                store.effacerEtape(day: a.day.id, week: a.week, block: e.id, charges: false)
                // Plus rien de fait : la séance n'a pas commencé
                var d = store.draft(a.day.id, a.week)
                if d.res.isEmpty, d.times.isEmpty {
                    d.started = nil; d.declaredAt = nil; d.touche = nil
                    store.data.drafts[store.draftKey(a.day.id, a.week)] = d
                    store.save()
                }
            }
        }
        Haptics.tap()
    }
}
