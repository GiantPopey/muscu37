import SwiftUI

/// Séances aux mauvaises calories : l'ancien et le nouveau chiffre, un bouton par séance, jamais « tout corriger » (planche 69)
struct CorrigerSante: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let seances: [CorrectionSante]
    let corriger: @MainActor (CorrectionSante) async -> Sante.Issue
    @State private var issues: [UUID: Sante.Issue] = [:]
    @State private var enCours: UUID?

    private var reste: Int { seances.filter { issues[$0.id] != .corrigee }.count }
    private var commence: Bool { reste < seances.count }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    Text(commence ? L("Strava peut signaler un doublon possible : ignore-le.") : seances.count == 1 ? L("Ensuite, regarde Strava.") : L("Commence par une seule, puis regarde Strava."))
                        .font(.subheadline).foregroundStyle(T.sub).multilineTextAlignment(.center).padding(.horizontal, 10).padding(.top, -6).padding(.bottom, 16)
                    ForEach(seances) { c in seance(c).blocSante() }
                    if let note {
                        Text(note).font(.subheadline).foregroundStyle(T.sub).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 18).padding(.vertical, 4)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background(T.bg.ignoresSafeArea())
            .navigationTitle("Corriger dans Santé").navigationBarTitleDisplayMode(.inline)
            .croix { dismiss() }
            .retourGlisse(enCours == nil)
        }
        .interactiveDismissDisabled(enCours != nil)
    }

    private var note: String? {
        if !commence { return L("Ton vélo ne change pas. L'ancienne ligne est remplacée : on ne peut pas revenir en arrière.") }
        return reste == 0 ? nil : reste == 1 ? L("Tu peux fermer et corriger l'autre plus tard.") : L("Tu peux fermer et corriger les autres plus tard.")
    }

    private func seance(_ c: CorrectionSante) -> some View {
        let l = store.log(c.logId), faite = issues[c.id] == .corrigee
        return VStack(alignment: .leading, spacing: 0) {
            Text(l.map { jourEntier($0.date) } ?? "").font(.headline).foregroundStyle(T.ink).accessibilityAddTraits(.isHeader)
            Text(l.map { P.day($0.day).titleL } ?? "").font(.subheadline).foregroundStyle(T.sub).padding(.top, 2).padding(.bottom, 12)
            Divider()
            ligne(L("Musculation"), !c.dureeChange ? L("Santé en retirait une part") : c.velo ? L("Le vélo comptait deux fois") : L("Une pause était comptée"),
                  avant: faite ? nil : String(localized: "\(Int(c.kcalAvant.rounded())) kcal"),
                  c.dureeChange ? String(localized: "≈ \(Int(c.kcal)) kcal") : String(localized: "\(Int(c.kcal)) kcal"))
            if c.dureeChange {
                Divider()
                ligne(L("Durée"), c.velo ? L("Sans le vélo") : L("Sans la pause"), avant: faite ? nil : heures(c.dureeAvant), heures(c.duree))
            }
            pied(c, faite: faite)
        }
    }

    @ViewBuilder private func pied(_ c: CorrectionSante, faite: Bool) -> some View {
        if faite {
            Divider()
            HStack(spacing: 10) {
                RondEtat(etat: .fait, cote: 24)
                Text("Corrigée, une seule ligne dans Santé").font(.subheadline.weight(.semibold)).foregroundStyle(Color(hex: 0x14743A))
            }
            .padding(.top, 14).padding(.bottom, 2)
            .accessibilityElement(children: .combine).accessibilityIdentifier("sante-corrigee-\(c.logId)")
        } else {
            if let t = raison(issues[c.id]) { Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(T.part).padding(.top, 4).accessibilityIdentifier("sante-rate-\(c.logId)") }
            Button { lancer(c) } label: { if enCours == c.id { ProgressView().tint(.white) } else { Text("Corriger cette séance") } }
                .buttonStyle(PrimaryButton()).disabled(enCours != nil || issues[c.id] == .enAttente).opacity(issues[c.id] == .enAttente ? 0.4 : 1)
                .padding(.top, 12).accessibilityIdentifier("sante-corriger-\(c.logId)")
        }
    }

    private func raison(_ i: Sante.Issue?) -> String? {
        switch i {
        case .intacte: L("Rien n'a changé dans Santé. Réessaie plus tard.")
        case .occupe: L("Santé est occupée. Réessaie dans un instant.")
        case .enAttente: L("Pas encore finie. L'appli la termine à sa prochaine ouverture.")
        case .corrigee, nil: nil
        }
    }

    private func lancer(_ c: CorrectionSante) {
        guard enCours == nil else { return }
        enCours = c.id
        Task {
            let i = await corriger(c)
            withAnimation(.snappy) { issues[c.id] = i; enCours = nil }
            if i == .corrigee { Haptics.success() }
        }
    }

    private func ligne(_ nom: String, _ detail: String, avant: String?, _ apres: String) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(nom).font(.callout.weight(.semibold)).foregroundStyle(T.ink)
                Text(detail).font(.subheadline).foregroundStyle(T.sub)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 0) {
                if let avant { Text(avant).strikethrough().font(.subheadline).foregroundStyle(T.sub) }
                Text(apres).font(.headline.weight(.bold)).foregroundStyle(T.ink)
            }
            .monospacedDigit().fixedSize()
        }
        .padding(.vertical, 8).frame(minHeight: 60)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: nom + ", " + detail))
        .accessibilityValue(avant.map { String(localized: "\(apres), avant : \($0)") } ?? apres)
    }

    /// « 1 h 32 », « 48 min »
    private func heures(_ s: TimeInterval) -> String {
        let m = Int((s / 60).rounded())
        return m < 60 ? String(localized: "\(m) min") : String(localized: "\(m / 60) h \(String(format: "%02d", m % 60))")
    }
}
