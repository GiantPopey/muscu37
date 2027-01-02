import UIKit

/// Sauvegarde, import validé et restauration (sorti de Store.swift en 2.10, sans changement de logique)
extension Store {
    // MARK: Sauvegarde

    /// Sauvegarde des données choisies (séances, pesées, programme)
    func exportJSON(_ parts: Set<DataPart> = Set(DataPart.exportable)) -> String {
        let e = ExportFile(v: 2, logs: parts.contains(.seances) ? data.logs : nil,
                           weights: parts.contains(.pesees) ? data.weights : nil,
                           customEx: parts.contains(.programme) ? data.customEx : nil,
                           program: parts.contains(.programme) ? data.program : nil,
                           absences: parts.contains(.absences) ? data.absences : nil,
                           tempo: parts.contains(.seances) ? Tempo.echantillons() : nil,
                           reglages: parts.contains(.reglages) ? Reglages.lire() : nil,
                           achatsGlacons: parts.contains(.seances) ? data.achatsGlacons : nil,
                           decharges: parts.contains(.seances) ? data.decharges : nil,
                           ramps: parts.contains(.seances) ? data.ramps : nil,
                           defis: parts.contains(.seances) ? data.defis : nil,
                           uniEx: parts.contains(.programme) ? data.uniEx : nil,
                           rappels: parts.contains(.rappels) ? Souple(data.rappels.map { Souple($0) }) : nil,
                           profil: parts.contains(.profil) ? Souple(ProfilExporte(name: data.profile.name, sex: data.profile.sex, skin: data.skin, photo: photoExportee)) : nil)
        guard let d = try? JSONEncoder().encode(e) else { return "{}" }
        return String(decoding: d, as: UTF8.self)
    }

    /// La photo du cercle, réduite : l'original reste sur le téléphone (un fichier de plus de 2 Mo ne se relit pas)
    var photoExportee: Data? {
        guard data.profile.hasPhoto else { return nil }
        return UIImage(contentsOfFile: photoURL.path)?.resized(maxSide: 400).jpegData(compressionQuality: 0.8)
    }

    // MARK: Validation des données importées (OWASP Mobile M4)

    static let maxImportBytes = 2_000_000
    private static let dateRx = try! NSRegularExpression(pattern: "^\\d{4}-\\d{2}-\\d{2}$")
    private static let fmts: Set<String> = ["37", "cl", "4×5", "4×8", "cardio", "cardioF"]
    private static let results: Set<String> = ["ok", "part", "skip"]

    static func validDate(_ s: String) -> Bool {
        s.count == 10
            && dateRx.firstMatch(in: s, range: NSRange(location: 0, length: s.utf16.count)) != nil
            && D.f.date(from: s) != nil
    }
    static func clampKg(_ v: Double) -> Double? {
        guard v.isFinite, v >= 0, v <= 500 else { return nil }
        return (v * 10).rounded() / 10
    }
    private static func clean(_ l: LogItem) -> LogItem? {
        guard validDate(l.date), P.defaultDays.contains(where: { $0.id == l.day }), ["A", "B"].contains(l.week) else { return nil }
        let entries = l.entries.prefix(60).compactMap { e -> Entry? in
            guard P.known(e.ex), fmts.contains(e.fmt), let kg = clampKg(e.kg) else { return nil }
            let res = e.res.flatMap { results.contains($0) ? $0 : nil }
            let last = e.last.map { Array($0.prefix(4).map { min(max($0, 0), 10) }) }
            let why = e.why.map { cleanText($0, max: 40) }.flatMap { $0.isEmpty ? nil : $0 }
            let feel = e.feel.flatMap { (0...4).contains($0) ? $0 : nil }
            let step = e.step.flatMap { (0...30).contains($0) ? $0 : nil }
            var x = Entry(ex: e.ex, fmt: e.fmt, kg: kg, ok: res.map { $0 == "ok" } ?? e.ok, step: step,
                          res: res, last: last, why: why, feel: feel)
            x.kcal = e.kcal.flatMap { (1...5000).contains($0) ? $0 : nil }
            x.resist = e.resist.map { Array($0.prefix(2).map { min(max($0, 0), 100) }) }
            x.mins = e.mins.flatMap { (1...300).contains($0) ? $0 : nil }
            x.km = e.km.flatMap { $0 > 0 && $0 <= 500 ? $0 : nil }
            // Ce qui compte pour l'XP et la flamme : étape trop rapide, déclarée, en plus, notée après coup
            x.fast = e.fast; x.decl = e.decl; x.extra = e.extra; x.late = e.late
            x.kg0 = e.kg0.flatMap(clampKg)
            return x
        }
        var x = LogItem(id: l.date + "-" + l.day, date: l.date, day: l.day, week: l.week, entries: entries)
        // Heure et durée : ordre des séances, 2 séances payées sur 24 h ; plafond d'XP et ordre des étapes
        let bornes = Date(timeIntervalSince1970: 946_684_800)...Date(timeIntervalSince1970: 4_102_444_800)
        x.start = l.start.flatMap { bornes.contains($0) ? $0 : nil }
        x.end = l.end.flatMap { bornes.contains($0) ? $0 : nil }
        x.active = l.active.flatMap { $0.isFinite && $0 >= 0 && $0 <= 86_400 ? $0 : nil }
        x.auto = l.auto
        x.xpCap = l.xpCap.map { min(max($0, 0), 10_000) }
        x.order = l.order.map { Array($0.prefix(30).filter { (0...30).contains($0) }) }
        x.warm = l.warm.flatMap { (0...7_200).contains($0) ? $0 : nil }
        x.coupures = l.coupures.map { $0.prefix(20).filter { bornes.contains($0.s) && bornes.contains($0.e) && $0.s <= $0.e } }
        return x
    }
    private static func clean(_ w: Weigh) -> Weigh? {
        guard validDate(w.date), w.kg.isFinite, w.kg > 20, w.kg < 300 else { return nil }
        return Weigh(id: w.date, date: w.date, kg: (w.kg * 10).rounded() / 10)
    }

    /// Remplace toutes les données par une copie automatique (après confirmation)
    func restore(_ f: DataFile) {
        data = f
        Sante.garder(f.logs.map(\.id))
        if let t = f.tempo { Tempo.remplacer(t) }
        if let r = f.reglages { appliquerReglages(r) }
        data.tempo = nil
        data.reglages = nil
        save()
        applyProgram()
        RappelPlanner.reschedule(data.rappels)
        Absences.reschedule(self)
        Relances.reschedule(self)
    }

    func importJSON(_ s: String) -> Int? {
        guard s.utf8.count <= Store.maxImportBytes,
              let d = s.data(using: .utf8),
              let e = try? JSONDecoder().decode(ExportFile.self, from: d) else { return nil }
        if let c = e.customEx {
            for (k, v) in Store.cleanCustom(c) where data.customEx.count < 200 { data.customEx[k] = v }
            data.uniEx = Array(Set(data.uniEx).union(e.uniEx ?? []).intersection(data.customEx.keys))
            applyProgram()
        }
        let logs = (e.logs ?? []).prefix(5000).compactMap { Store.clean($0) }
        let weights = (e.weights ?? []).prefix(5000).compactMap { Store.clean($0) }
        Sante.garder(logs.map(\.id))
        for l in logs {
            data.logs.removeAll { $0.id == l.id }
            data.logs.append(l)
        }
        for w in weights {
            data.weights.removeAll { $0.id == w.id }
            data.weights.append(w)
        }
        // Absences importées : dates valides seulement, au plus 500
        for a in (e.absences ?? []).prefix(500) where Store.validDate(a.start) && Store.validDate(a.end) && a.start <= a.end && ["vacances", "blessure"].contains(a.kind) {
            data.absences.removeAll { $0.id == a.id }
            data.absences.append(a)
        }
        data.absences.sort { $0.start < $1.start }
        Absences.reschedule(self)
        // Tempo importé : seulement pour les exercices pas encore appris sur ce téléphone
        if let t = e.tempo {
            var local = Tempo.echantillons()
            for (x, v) in Tempo.nettoyer(t) where local[x] == nil { local[x] = v }
            Tempo.remplacer(local)
        }
        if let r = e.reglages { appliquerReglages(r) }
        // Glaçons achetés et décharges : sans doublon ; remontées de charge : seulement celles absentes ici
        for a in (e.achatsGlacons ?? []).prefix(500) where a.timeIntervalSince1970 > 946_684_800 && a <= Date() && !data.achatsGlacons.contains(a) {
            data.achatsGlacons.append(a)
        }
        for d in (e.decharges ?? []).prefix(500) where Store.validDate(d) && !data.decharges.contains(d) { data.decharges.append(d) }
        for (k, d) in (e.defis ?? [:]).prefix(500) where (data.defis[k] ?? Defi()) == Defi() && Store.validDate(k) && d.propre { data.defis[k] = d }
        for (k, r) in (e.ramps ?? [:]).prefix(500) where data.ramps[k] == nil && k.count <= 80 && Store.validDate(r.since) {
            guard let t = Store.clampKg(r.target), let i = Store.clampKg(r.inc) else { continue }
            data.ramps[k] = Ramp(target: t, inc: i, since: r.since)
        }
        if let p = e.program, p.count == P.defaultDays.count,
           p.allSatisfy({ d in P.defaultDays.contains { $0.id == d.id } && d.plan.count <= 20 && d.plan.allSatisfy { $0.ex.allSatisfy(P.known) } }) {
            data.program = p
            applyProgram()
        }
        if let r = e.rappels?.v { importerRappels(r.compactMap(\.v)) }
        // Après les séances : elles débloquent les barres
        if let p = e.profil?.v { importerProfil(p) }
        save()
        return logs.count
    }

    /// Un rappel de même identifiant est remplacé, les autres restent ; 50 au plus
    private func importerRappels(_ rs: [Rappel]) {
        let bornes = Date(timeIntervalSince1970: 946_684_800)...Date(timeIntervalSince1970: 4_102_444_800)
        for r in rs.prefix(50) where !r.id.isEmpty && r.id.count <= 60 && bornes.contains(r.start) && r.end.map(bornes.contains) != false {
            if let i = data.rappels.firstIndex(where: { $0.id == r.id }) { data.rappels[i] = r.sanitized }
            else if data.rappels.count < 50 { data.rappels.append(r.sanitized) }
        }
        RappelPlanner.reschedule(data.rappels)
    }

    /// Ce qui manque dans le fichier ne change pas ; une barre n'est équipée que si elle est débloquée ici
    private func importerProfil(_ p: ProfilExporte) {
        let nom = Store.cleanText(p.name ?? "", max: 30)
        if !nom.isEmpty { data.profile.name = nom }
        if let s = p.sex, ["h", "f"].contains(s) { data.profile.sex = s }
        if let b = p.skin, Skins.all.contains(where: { $0.id == b }), Skins.unlocked(b, progression) { data.skin = b }
        // Déjà la photo de ce téléphone : son original est gardé pour recadrer
        guard let d = p.photo, d.count <= 500_000, d != photoExportee, let i = UIImage(data: d), max(i.size.width, i.size.height) <= 4000,
              let jpeg = i.resized(maxSide: 400).jpegData(compressionQuality: 0.85),
              (try? jpeg.write(to: photoURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])) != nil else { return }
        try? FileManager.default.removeItem(at: photoOriginalURL)
        data.profile.hasPhoto = true
    }

    /// Réglages repris d'une copie ou d'un import : les notifications qui en dépendent sont reprogrammées (Relances refait aussi le récap du dimanche)
    func appliquerReglages(_ r: [String: Reglages.Valeur]) {
        Reglages.appliquer(r)
        Relances.reschedule(self)
    }
}
