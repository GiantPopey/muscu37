import SwiftUI

struct TodayView: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    @State private var dayId: String = Relances.nextDayId(Date())
    @State private var resultFor: ResultTarget?
    @State private var showAdvice = false
    @State private var showEditor = false
    @State private var msg = ""

    var body: some View {
        let week = store.week
        let day = P.day(dayId)
        let blocks = day.blocks(week)
        let draft = store.draft(dayId, week)
        let advices = store.advices(day: day, week: week)
        let doneCount = blocks.enumerated().filter { store.stepDone($0.element, fmt: P.fmt($0.element, upper: day.upper, week: week), draft) }.count
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header(week: week)
                    hero(day: day, week: week, blocks: blocks, done: doneCount)
                    Picker("Jour", selection: $dayId) {
                        ForEach(P.days) { d in Text(d.short).tag(d.id) }
                    }
                    .pickerStyle(.segmented)

                    if !advices.isEmpty && !draft.advised {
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

                    HStack {
                        Text("Au programme").sectionLabel()
                        Spacer()
                        Button("Modifier") { showEditor = true }.font(.subheadline.bold())
                    }
                    ForEach(Array(blocks.enumerated()), id: \.element.id) { i, b in
                        StepCard(index: i, block: b, day: day, week: week) { x in
                            resultFor = ResultTarget(day: dayId, week: week, block: i, ex: x)
                        }
                    }

                    Button("Terminer et enregistrer") { finish(day: day, week: week) }
                        .buttonStyle(PrimaryButton(color: T.ink))
                        .padding(.top, 6)
                        .accessibilityIdentifier("terminer")
                    if !msg.isEmpty {
                        Text(msg).font(.footnote).foregroundStyle(T.sub)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
            }
            .background(T.bg)
            .scrollDismissesKeyboard(.interactively)
            .toolbar(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { hideKeyboard() }
                }
            }
        }
        .sheet(item: $resultFor) { t in
            ResultSheet(target: t).environment(store).presentationDetents([.large])
        }
        .sheet(isPresented: $showAdvice) {
            AdviceSheet(dayId: dayId, week: week).environment(store).presentationDetents([.large])
        }
        .sheet(isPresented: $showEditor) {
            ProgramEditor(initialDay: dayId).environment(store)
        }
        .sheet(isPresented: Binding(get: { ui.showProfile }, set: { ui.showProfile = $0 })) {
            ProfileView().environment(store).environment(ui)
        }
        .sheet(isPresented: Binding(get: { ui.showMemo }, set: { ui.showMemo = $0 })) {
            MemoView()
        }
    }

    private func header(week: String) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Date().formatted(.dateTime.weekday(.wide).day().month(.abbreviated)) + " · Semaine \(week)")
                    .sectionLabel()
                Text("Aujourd'hui").font(.largeTitle.weight(.heavy))
            }
            Spacer()
            Button { ui.showMemo = true } label: {
                Text("?").font(.title3.weight(.heavy)).frame(width: 42, height: 42).background(Circle().fill(T.card))
            }
            .foregroundStyle(T.ink)
            .accessibilityLabel("Mémo de la méthode")
            Button { ui.showProfile = true } label: { Avatar(size: 42) }
                .accessibilityLabel("Profil")
        }
        .padding(.top, 8)
    }

    private func hero(day: Day, week: String, blocks: [Block], done: Int) -> some View {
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
                    Text("Force \(heavyFmt)")
                        .font(.caption.weight(.heavy)).textCase(.uppercase)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Capsule().fill(T.accent)).foregroundStyle(.white)
                }
                Spacer(minLength: 0)
                Text(day.title.uppercased()).font(T.display(64)).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.6)
                HStack(alignment: .bottom) {
                    stat("\(P.dayMinutes(day, week: week))", "min")
                    stat("\(done)/\(blocks.count)", "étapes")
                    Spacer()
                    Button {
                        let i = blocks.indices.first { !store.stepDone(blocks[$0], fmt: P.fmt(blocks[$0], upper: day.upper, week: week), store.draft(dayId, week)) } ?? 0
                        CoachEngine.shared.start(day: dayId, week: week, block: i)
                    } label: {
                        Label(done == 0 ? "Démarrer" : "Continuer", systemImage: "play.fill")
                            .font(.subheadline.weight(.heavy)).textCase(.uppercase)
                            .padding(.horizontal, 18).padding(.vertical, 13)
                            .background(Capsule().fill(T.accent)).foregroundStyle(.white)
                    }
                    .accessibilityIdentifier("demarrer")
                }
            }
            .padding(18)
        }
        .frame(height: 250)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(alignment: .topLeading) {
            Button {
                store.data.flip.toggle()
                store.save()
            } label: {
                Text("Semaine \(week)").font(.caption.weight(.heavy))
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(T.card)).foregroundStyle(T.ink)
            }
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

    private func finish(day: Day, week: String) {
        let d = store.draft(dayId, week)
        let log = store.buildLog(day: day, week: week, d)
        guard !log.entries.isEmpty else {
            msg = "Rien à enregistrer : indique au moins un exercice fait ou non fait (touche son rond)."
            return
        }
        store.saveLog(log)
        let end = Date()
        let start = d.started ?? end.addingTimeInterval(-Double(P.dayMinutes(day, week: week)) * 60)
        store.setDraft(Draft(), dayId, week)
        CoachEngine.shared.quit()
        msg = "Séance enregistrée : \(log.entries.count) exercices notés."
        Haptics.success()
        Relances.reschedule(store)
        celebrateIfLevelUp(store, ui)
        if Sante.enabled {
            let title = "\(day.name) · \(day.title)"
            Task {
                if await Sante.shared.saveWorkout(start: start, end: end, title: title) { msg += " Ajoutée à Santé." }
            }
        }
    }
}

struct Avatar: View {
    @Environment(Store.self) private var store
    var size: CGFloat
    var body: some View {
        Group {
            if store.data.profile.hasPhoto, let img = UIImage(contentsOfFile: store.photoURL.path) {
                Image(uiImage: img).resizable().scaledToFill()
            } else {
                Text(String(store.data.profile.name.prefix(1)).uppercased().ifEmpty("?"))
                    .font(.system(size: size * 0.42, weight: .heavy))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(T.accent)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}

extension String {
    func ifEmpty(_ s: String) -> String { isEmpty ? s : self }
}

/// Une étape : en-tête avec statut calculé, exercices, bouton du coach.
struct StepCard: View {
    @Environment(Store.self) private var store
    let index: Int
    let block: Block
    let day: Day
    let week: String
    let onResult: (String) -> Void

    var body: some View {
        let fmt = P.fmt(block, upper: day.upper, week: week)
        let d = store.draft(day.id, week)
        let res = block.ex.map { d.res[$0 + "|" + fmt]?.state }
        let done = !res.isEmpty && res.allSatisfy { $0 != nil }
        let skipped = res.filter { $0 == "skip" }.count
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(P.stepTitle(block, index: index)).sectionLabel()
                Spacer()
                status(done: done, skipped: skipped, all: res.count)
            }
            VStack(spacing: 0) {
                ForEach(block.ex, id: \.self) { x in
                    ExerciseLine(x: x, fmt: fmt, dayId: day.id, week: week, onResult: { onResult(x) })
                    if x != block.ex.last { Divider().padding(.leading, 56) }
                }
                if !done {
                    Button {
                        CoachEngine.shared.start(day: day.id, week: week, block: index)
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
        }
    }

    private func status(done: Bool, skipped: Int, all: Int) -> some View {
        let (text, fg, bg): (String, Color, Color) = !done
            ? ("À faire", T.sub, T.skipSoft)
            : (skipped == 0 ? ("Validé", T.ok, T.okSoft)
               : (skipped == all ? ("Non faite", T.sub, T.skipSoft) : ("Terminé · \(skipped) non fait", T.part, T.partSoft)))
        return Text(text).font(.caption.weight(.heavy)).foregroundStyle(fg)
            .padding(.horizontal, 9).padding(.vertical, 3)
            .background(Capsule().fill(bg))
    }
}

struct ExerciseLine: View {
    @Environment(Store.self) private var store
    let x: String
    let fmt: String
    let dayId: String
    let week: String
    let onResult: () -> Void
    private var key: String { x + "|" + fmt }

    var body: some View {
        let d = store.draft(dayId, week)
        let real = store.actual(x, d)
        let last = store.last(real, fmt)
        let r = d.res[key]
        let kg = Binding<Double?>(
            get: { d.kg[key] ?? store.startKg(real, fmt) },
            set: { v in
                var dd = store.draft(dayId, week)
                dd.kg[key] = v.flatMap { Store.clampKg($0) }
                store.setDraft(dd, dayId, week)
            })
        HStack(spacing: 12) {
            Button(action: onResult) { ResultDot(state: r?.state) }
                .accessibilityLabel("Résultat de \(P.name(real))")
                .accessibilityIdentifier("resultat-\(x)")
            Image(systemName: P.icon(real)).font(.title3).foregroundStyle(T.accent).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(P.name(real)).font(.subheadline.weight(.bold)).foregroundStyle(r?.state == "skip" ? T.sub : T.ink)
                Text(note(r, last: last, swapped: real != x)).font(.caption).foregroundStyle(r?.state == "part" ? T.part : T.sub)
                    .lineLimit(2)
            }
            Spacer(minLength: 4)
            TextField("kg", value: kg, format: .number.precision(.fractionLength(0...1)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.body.monospacedDigit().weight(.semibold))
                .frame(width: 58)
                .padding(.vertical, 6).padding(.horizontal, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(T.bg))
            Text("kg").font(.caption).foregroundStyle(T.sub)
        }
        .padding(.vertical, 8)
    }

    private func note(_ r: ExRes?, last: (entry: Entry, date: String)?, swapped: Bool) -> String {
        var s: String
        switch r?.state {
        case "ok": s = "Toutes les séries réussies"
        case "part": s = "En partie" + (r?.last.map { " · " + $0.map(String.init).joined(separator: " / ") } ?? "")
        case "skip": s = "Non fait" + (r?.why.map { " · " + $0.lowercased() } ?? "")
        default:
            if let l = last { s = "Dernière fois (\(D.label(l.date))) : \(nf(l.entry.kg)) kg" }
            else if P.defaults[x] != nil { s = "Charge de départ, à ajuster" }
            else { s = "Pas encore de charge notée" }
        }
        if swapped { s = "Remplace \(P.name(x)) · " + s }
        if P.uni.contains(x) && r == nil { s += " · 1 côté à la fois" }
        return s
    }
}

struct ResultDot: View {
    var state: String?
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
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
    }
}
