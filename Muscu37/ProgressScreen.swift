import SwiftUI

/// Progrès : le calendrier, puis six lignes avec leur chiffre ; chacune ouvre sa page
struct ProgressScreen: View {
    @Environment(UIState.self) private var ui
    @Environment(Store.self) private var store
    /// Exercice suivi dans « Charges », et pour le vélo ce que montre la courbe (calories, résistance, durée ou distance)
    @State private var exKey = ""
    @State private var mesure = "kcal"
    @State private var repas: Sante.Nutrition?
    @State private var cardio: CardioSante?
    /// Calendrier : vue (0 jour … 3 année) et date affichée ; les repas de Santé suivent le jour affiché en vue Jour
    @State private var calView = 2
    @State private var calAnchor = Store.shared.maintenant()
    private var jourRepas: Date { calView == 0 ? calAnchor : store.maintenant() }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    CalendarCard(view: $calView, anchor: $calAnchor)
                    lignes
                }
                .padding(.horizontal, 20).padding(.top, 2).padding(.bottom, 110)
            }
            .background(T.bg)
            .pageHeader(title: "Progrès")
            .task {
                if Sante.enabled { await Sante.shared.syncWeights(into: store) }
                cardio = await CardioSante.lire()
            }
            .task(id: D.string(jourRepas)) {
                guard Sante.enabled else { return }
                repas = await Sante.shared.nutrition(on: jourRepas)
            }
            .profileSheet(tab: 2, ui: ui, store: store)
            .onAppear {
                if exKey.isEmpty || !store.exerciseKeys.contains(exKey) { exKey = store.exerciseKeys.first ?? "" }
            }
        }
    }

    private var lignes: some View {
        VStack(spacing: 0) {
            ligneCharges
            ligneSeries
            lignePoidsEtCardio
            LigneProgres(titre: RepasPage.titre(jourRepas, store.maintenant()), icone: "fork.knife", id: "progres-repas",
                         valeur: repas.flatMap { $0.isEmpty ? nil : "\(Int($0.kcal.rounded()).formatted()) kcal" }) { RepasPage(jour: jourRepas, repas: repas) }
            LigneProgres(titre: L("Toutes les séances"), icone: "list.bullet", id: "progres-seances", valeur: "\(store.data.logs.count)", trait: false) { SeancesPage() }
        }
        .padding(.horizontal, 16).card()
    }

    private var ligneCharges: some View {
        let c = SuiviExercice(store, exKey, mesure)
        return LigneProgres(titre: L("Charges"), icone: "dumbbell", id: "progres-charges", detail: c.nom, valeur: c.dernier,
                            note: c.points.count > 1 ? c.ecart : nil, monte: c.delta > 0) { ChargesPage(exKey: $exKey, mesure: $mesure) }
    }

    private var ligneSeries: some View {
        let l = Volume.weekly(store.program, week: store.week)
        return LigneProgres(titre: L("Séries par muscle"), icone: "bras", id: "progres-series",
                            valeur: String(localized: "\(l.filter { $0.sets >= Volume.low }.count) sur \(l.count)"), note: L("objectifs")) { VolumePage() }
    }

    @ViewBuilder private var lignePoidsEtCardio: some View {
        let app = Series.cardioApp(store.data.logs, now: store.maintenant()), m = (cardio?.total ?? 0) + app.tranquille + 2 * app.fractionne
        LigneProgres(titre: L("Cardio"), icone: "bicycle", id: "progres-cardio", valeur: "\(Int(m.rounded())) min", note: L("sur 150")) { CardioPage(sante: cardio) }
        let w = store.weekly()
        LigneProgres(titre: L("Poids de corps"), icone: "scalemass", id: "progres-poids", valeur: w.last.map { nf($0.kg) + " kg" },
                     note: w.count > 1 ? signe(w[w.count - 1].kg - w[w.count - 2].kg) + " kg" : nil) { PoidsPage() }
    }
}

/// « +3 », « -0,6 »
func signe(_ v: Double) -> String {
    let r = (v * 10).rounded() / 10
    return (r > 0 ? "+" : "") + nf(r)
}

/// Une ligne de Progrès : pastille rose, nom, chiffre ; la toucher ouvre sa page
struct LigneProgres<Page: View>: View {
    let titre: String, icone: String, id: String
    var detail: String?
    var valeur: String?
    var note: String?
    /// En progrès : l'écart en vert
    var monte = false
    var trait = true
    @ViewBuilder let page: () -> Page

    var body: some View {
        NavigationLink { page() } label: {
            HStack(spacing: 13) {
                // « bras » est un dessin de l'appli, les autres sont des symboles d'iOS
                Group { if icone == "bras" { Image("bras").resizable().scaledToFit().padding(8) } else { Image(systemName: icone).font(.callout.weight(.medium)) } }
                    .foregroundStyle(T.accent).frame(width: 36, height: 36).background(Circle().fill(T.accentSoft)).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(titre).font(.body.weight(.semibold)).foregroundStyle(T.ink).fixedSize(horizontal: false, vertical: true)
                    if let detail { Text(detail).font(.footnote).foregroundStyle(T.sub).lineLimit(1) }
                }
                .minimumScaleFactor(0.75)
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 0) {
                    Text(valeur ?? "–").font(.callout.weight(.bold)).foregroundStyle(valeur == nil ? T.sub : T.ink)
                    if let note { Text(note).font(monte ? .footnote.weight(.semibold) : .footnote).foregroundStyle(monte ? T.ok : T.sub) }
                }
                .monospacedDigit().lineLimit(1).fixedSize()
                Chevron()
            }
            .frame(minHeight: 46).padding(.vertical, 1).contentShape(Rectangle())
            .overlay(alignment: .bottom) { if trait { T.line.frame(height: 1) } }
        }
        .buttonStyle(Nu())
        .accessibilityIdentifier(id)
    }
}

struct Chevron: View {
    var body: some View { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color(hex: 0xB4B4B9)).accessibilityHidden(true) }
}

extension View {
    /// Confirmation avant de supprimer une séance ; l'XP qu'elle rapportait est retirée (elle est recalculée à partir des séances)
    func deleteLogConfirmation(_ log: Binding<LogItem?>, store: Store) -> some View {
        alert("Supprimer cette séance ?", isPresented: Binding(get: { log.wrappedValue != nil }, set: { if !$0 { log.wrappedValue = nil } }),
              presenting: log.wrappedValue) { l in
            Button("Supprimer", role: .destructive) { store.deleteLog(l.id); Haptics.success() }
            Button("Annuler", role: .cancel) {}
        } message: { l in
            Text("\(D.label(l.date)) · \(P.day(l.day).titleL). L'XP gagnée avec cette séance sera retirée.")
        }
    }

    /// Page ouverte depuis Progrès
    func pageProgres(_ titre: String) -> some View {
        scrollContentBackground(.hidden).background(T.bg).navigationTitle(titre).navigationBarTitleDisplayMode(.inline)
    }
}
