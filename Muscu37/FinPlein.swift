import SwiftUI

/// Dernier écran du plein écran : où en est la séance, la terminer ou l'abandonner
struct FinPlein: View {
    @Environment(Store.self) private var store
    let a: Accueil
    /// Mini-barre du coach en bas
    let mini: Bool
    /// « Terminer » touché alors que rien n'est noté
    let rien: Bool
    let aller: (Int) -> Void
    let terminer: () -> Void
    let abandonner: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(a.aEnregistrer ? L("Bravo") : L("Fin de séance")).font(T.display(40)).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.7)
                    // À gauche du choix plein écran ou liste
                    .padding(.trailing, 94)
                TempsEtapes(a: a).font(.callout).foregroundStyle(T.sub)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 14).padding(.bottom, 16)
            // Petit iPhone ou beaucoup d'étapes : les deux noms sur une ligne
            ViewThatFits(in: .vertical) {
                etapes(serrees: false)
                etapes(serrees: true)
                ScrollView { etapes(serrees: true) }.scrollIndicators(.hidden)
            }
            Spacer(minLength: 4)
            if a.ouverte {
                Button("Abandonner la séance", action: abandonner)
                    .font(.callout.weight(.semibold)).foregroundStyle(T.sub).frame(maxWidth: .infinity, minHeight: 44)
                    .accessibilityIdentifier("abandonner-seance")
            }
            Button(a.aEnregistrer ? L("Enregistrer") : L("Terminer et enregistrer"), action: terminer)
                .buttonStyle(PrimaryButton(color: a.aEnregistrer ? T.accent : T.ink)).accessibilityIdentifier(a.aEnregistrer ? "enregistrer-finie" : "terminer")
                .messageRien(rien)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, mini ? 86 : 12)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func etapes(serrees: Bool) -> some View {
        VStack(spacing: 0) {
            ForEach(a.etapes) { e in
                Button { aller(e.id) } label: {
                    HStack(spacing: 13) {
                        NumeroEtape(e: e, prochaine: false)
                        VStack(alignment: .leading, spacing: 2) {
                            let noms = e.block.ex.map { P.name(store.actual($0, a.draft), fmt: e.fmt) }
                            ForEach(serrees ? [noms.joined(separator: " + ")] : noms, id: \.self) { Text($0).lineLimit(1).minimumScaleFactor(0.7) }
                            if e.block.kind == .cardio, !serrees { Text(P.subtitle(e.block, fmt: e.fmt)).fontWeight(.regular).foregroundStyle(T.sub).lineLimit(1) }
                        }
                        .font(.subheadline.weight(e.etat == .faite ? .medium : .semibold)).foregroundStyle(e.etat == .faite ? T.sub : T.ink)
                        Spacer(minLength: 0)
                        BadgeEtape(e: e)
                    }
                    .frame(height: serrees ? 34 : 50).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("fin-etape-\(e.id)")
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 8).card()
    }
}

/// « 41 min · 2 sur 6 étapes »
struct TempsEtapes: View {
    let a: Accueil
    var body: some View {
        TimelineView(.everyMinute) { tl in
            let coupe = a.draft.coupures.reduce(0) { $0 + $1.duree }, debut = a.draft.startedAt ?? tl.date
            let min = max(0, Int((tl.date.timeIntervalSince(debut) - coupe) / 60))
            Text(a.etapes.count == 1 ? String(localized: "\(min) min · \(a.finies) sur 1 étape") : String(localized: "\(min) min · \(a.finies) sur \(a.etapes.count) étapes"))
        }
    }
}

/// « 2 étapes sur 6 » : le français accorde avec le premier nombre, l'anglais avec le second
func etapesSur(_ n: Int, _ total: Int) -> String {
    if total == 1 { return String(localized: "\(n) étape sur 1") }
    return n < 2 ? String(localized: "\(n) étape sur \(total)") : String(localized: "\(n) étapes sur \(total)")
}

extension View {
    /// Rien à enregistrer : le message flotte juste au-dessus du bouton touché
    func messageRien(_ oui: Bool) -> some View {
        // Posé sur une ligne vide en haut du bouton : le message monte au-dessus d'elle
        overlay(alignment: .top) { Color.clear.frame(height: 0).overlay(alignment: .bottom) {
            if oui {
                HStack(spacing: 12) {
                    Text(verbatim: "!").font(.headline.weight(.heavy)).foregroundStyle(T.ink).frame(width: 36, height: 36).background(Circle().fill(T.line))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Rien à enregistrer pour l'instant").font(.subheadline.weight(.bold)).foregroundStyle(T.ink)
                        Text("Note d'abord au moins un exercice.").font(.subheadline).foregroundStyle(T.sub)
                    }
                    Spacer(minLength: 0)
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16).padding(.vertical, 16).card()
                .shadow(color: .black.opacity(0.13), radius: 11, y: 6)
                .padding(.bottom, 8)
                .accessibilityElement(children: .combine).accessibilityIdentifier("rien-a-enregistrer")
                .transition(.opacity)
            }
        } }
    }
}
