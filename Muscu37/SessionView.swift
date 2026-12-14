import SwiftUI

struct CoachTarget: Identifiable {
    let id = UUID()
    let day: String
    let week: String
    let block: Int
    let at: Int
    let end: Date?
}

struct SessionView: View {
    @Environment(Store.self) private var store
    @State private var dayId: String = SessionView.defaultDay()
    @State private var coach: CoachTarget?
    @State private var msg = ""
    @State private var tEnd: Date?
    @State private var now = Date()
    @State private var resumed = false
    @State private var showSettings = false
    private let tick = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    static func defaultDay() -> String {
        switch Calendar.current.component(.weekday, from: Date()) {
        case 3: return "mar"
        case 4, 5: return "jeu"
        case 6, 7: return "sam"
        default: return "lun"
        }
    }

    var body: some View {
        let week = store.week
        let day = P.day(dayId)
        let blocks = day.blocks(week)
        let draft = store.draft(dayId, week)
        let order = blocks.indices.sorted { a, b in
            let da = draft.done.contains(a), db = draft.done.contains(b)
            return da == db ? a < b : !da
        }
        NavigationStack {
            List {
                Section {
                    Picker("Jour", selection: $dayId) {
                        ForEach(P.days) { d in Text(d.short).tag(d.id) }
                    }
                    .pickerStyle(.segmented)
                    HStack(spacing: 10) {
                        Button {
                            store.data.flip.toggle()
                            store.save()
                        } label: {
                            Text("Semaine \(week)")
                                .font(.subheadline.bold())
                                .padding(.horizontal, 12).padding(.vertical, 5)
                                .background(Capsule().fill(Color.red))
                                .foregroundColor(.white)
                        }
                        .buttonStyle(.borderless)
                        Text("Lourd : haut \(week == "A" ? "4×5" : "4×8"), bas \(week == "A" ? "4×8" : "4×5")")
                            .font(.subheadline).foregroundColor(.secondary)
                    }
                } footer: {
                    Text("\(day.title) · environ \(P.dayMinutes(day, week: week)) min")
                }

                Section {
                    DisclosureGroup("Mémo de la méthode") {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(P.memo, id: \.self) { r in
                                Text(r).font(.footnote).foregroundColor(.secondary)
                            }
                        }
                    }
                }

                let next = order.first { !draft.done.contains($0) }
                ForEach(order, id: \.self) { i in
                    BlockSection(index: i, block: blocks[i],
                                 fmt: P.fmt(blocks[i], upper: day.upper, week: week),
                                 dayId: dayId, week: week, isNext: i == next) {
                        coach = CoachTarget(day: dayId, week: week, block: i, at: 0, end: nil)
                    }
                }

                Section {
                    Button {
                        finish(day: day, week: week)
                    } label: {
                        Text("Terminer et enregistrer la séance").bold().frame(maxWidth: .infinity)
                    }
                    if !msg.isEmpty {
                        Text(msg).font(.footnote).foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle(day.name)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("Réglages")
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { hideKeyboard() }
                }
            }
            .safeAreaInset(edge: .bottom) { timerBar }
        }
        .sheet(isPresented: $showSettings) { SettingsView().environment(store) }
        .fullScreenCover(item: $coach) { t in
            CoachView(dayId: t.day, week: t.week, blockIndex: t.block, at: t.at, end: t.end)
        }
        .onAppear {
            guard !resumed else { return }
            resumed = true
            if let c = store.data.coach, c.date == Store.today() {
                dayId = c.day
                coach = CoachTarget(day: c.day, week: c.week, block: c.block, at: c.at, end: c.end)
            }
        }
        .onReceive(tick) { t in
            now = t
            if let e = tEnd, e <= t {
                tEnd = nil
                Haptics.alert()
            }
        }
    }

    private var timerBar: some View {
        HStack(spacing: 8) {
            if tEnd == nil {
                ForEach([15, 30, 90, 150], id: \.self) { s in
                    Button(s < 60 ? "\(s) s" : mmss(Double(s))) { startTimer(s) }
                        .buttonStyle(.bordered)
                        .frame(maxWidth: .infinity)
                }
            }
            if let e = tEnd {
                Button {
                    tEnd = nil
                    Notif.cancel("manual")
                } label: {
                    Label(mmss(e.timeIntervalSince(now)), systemImage: "xmark")
                        .accessibilityLabel("Arrêter le minuteur")
                        .labelStyle(.titleAndIcon).monospacedDigit().bold()
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private func startTimer(_ s: Int) {
        Haptics.tap()
        let e = Date().addingTimeInterval(Double(s))
        tEnd = e
        Notif.cancel("manual")
        Notif.schedule(id: "manual", at: e, title: "Repos terminé", body: "C'est reparti.")
    }

    private func finish(day: Day, week: String) {
        let d = store.draft(dayId, week)
        var entries: [Entry] = []
        for b in day.blocks(week) {
            let f = P.fmt(b, upper: day.upper, week: week)
            for x in b.ex {
                let k = x + "|" + f
                if let kg = d.kg[k] ?? store.last(x, f)?.entry.kg ?? P.defaults[x] {
                    entries.append(Entry(ex: x, fmt: f, kg: kg, ok: d.ok[k] ?? false))
                }
            }
        }
        let t = Store.today()
        store.saveLog(LogItem(id: t + "-" + dayId, date: t, day: dayId, week: week, entries: entries))
        let end = Date()
        let start = d.started ?? end.addingTimeInterval(-Double(P.dayMinutes(day, week: week)) * 60)
        store.setDraft(Draft(), dayId, week)
        msg = "Séance enregistrée : \(entries.count) charges notées."
        Haptics.alert()
        if Sante.enabled {
            let title = "\(day.name) · \(day.title)"
            Task {
                if await Sante.shared.saveWorkout(start: start, end: end, title: title) {
                    msg += " Ajoutée à Santé."
                }
            }
        }
    }
}

struct BlockSection: View {
    @Environment(Store.self) private var store
    let index: Int
    let block: Block
    let fmt: String
    let dayId: String
    let week: String
    let isNext: Bool
    let onCoach: () -> Void

    private var coachButton: some View {
        Button(action: onCoach) {
            Label("Lancer le coach", systemImage: "play.fill").bold().frame(maxWidth: .infinity)
        }
        .controlSize(.large)
    }

    var body: some View {
        let done = store.draft(dayId, week).done.contains(index)
        Section {
            Button {
                var d = store.draft(dayId, week)
                if d.started == nil { d.started = Date() }
                if let p = d.done.firstIndex(of: index) { d.done.remove(at: p) } else { d.done.append(index) }
                store.setDraft(d, dayId, week)
                Haptics.tap()
            } label: {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: done ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundColor(done ? Color.green : Color.secondary)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(block.ex.map { P.name($0) }.joined(separator: " ↔ "))
                            .font(.headline).foregroundColor(.primary)
                        ((block.kind == .heavy
                            ? Text("Lourd \(fmt) · ").foregroundColor(.red).fontWeight(.semibold)
                            : Text(""))
                            + Text(P.subtitle(block, fmt: fmt)).foregroundColor(.secondary))
                            .font(.subheadline)
                    }
                }
            }
            .buttonStyle(.plain)

            if !done {
                ForEach(block.ex, id: \.self) { x in
                    ExerciseRow(x: x, fmt: fmt, dayId: dayId, week: week)
                }
                if isNext {
                    coachButton.buttonStyle(.borderedProminent)
                } else {
                    coachButton.buttonStyle(.bordered)
                }
            }
        }
        .opacity(done ? 0.5 : 1)
    }
}

struct ExerciseRow: View {
    @Environment(Store.self) private var store
    let x: String
    let fmt: String
    let dayId: String
    let week: String
    private var key: String { x + "|" + fmt }

    var body: some View {
        let last = store.last(x, fmt)
        let d = store.draft(dayId, week)
        let kg = Binding<Double?>(
            get: { d.kg[key] ?? last?.entry.kg ?? P.defaults[x] },
            set: { v in
                var dd = store.draft(dayId, week)
                dd.kg[key] = v.flatMap { Store.clampKg($0) }
                store.setDraft(dd, dayId, week)
            })
        let ok = Binding<Bool>(
            get: { d.ok[key] ?? false },
            set: { v in
                var dd = store.draft(dayId, week)
                dd.ok[key] = v
                store.setDraft(dd, dayId, week)
            })
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(P.name(x))
                    if P.uni.contains(x) {
                        Text("1 côté à la fois").font(.caption).foregroundColor(.secondary)
                    }
                }
                Spacer()
                TextField("kg", value: kg, format: .number.precision(.fractionLength(0...1)))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .textFieldStyle(.roundedBorder)
                    .monospacedDigit()
                    .frame(width: 76)
                Text("kg").foregroundColor(.secondary)
            }
            HStack(spacing: 8) {
                Text(info(last)).font(.caption).foregroundColor(.secondary)
                if let l = last, l.entry.ok {
                    Button("Essayer \(nf(l.entry.kg + P.step(x))) kg") {
                        var dd = store.draft(dayId, week)
                        dd.kg[key] = l.entry.kg + P.step(x)
                        store.setDraft(dd, dayId, week)
                    }
                    .font(.caption.bold())
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            }
            Toggle(fmt == "37" ? "2 cycles propres" : "Toutes les séries réussies", isOn: ok)
                .font(.subheadline)
                .tint(.green)
        }
        .padding(.vertical, 4)
    }

    private func info(_ last: (entry: Entry, date: String)?) -> String {
        if let l = last {
            return "Dernière fois (\(D.label(l.date))) : \(nf(l.entry.kg)) kg" + (l.entry.ok ? ", réussi" : "")
        }
        if P.defaults[x] != nil { return "Charge de départ, à ajuster" }
        if x == "releves" { return "Poids du corps : note le lest éventuel" }
        return "Pas encore de charge notée"
    }
}
