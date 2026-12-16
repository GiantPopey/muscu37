import SwiftUI

/// Calendrier plein écran qui défile de haut en bas, mois après mois, comme l'app Calendrier.
/// Toucher un jour l'ouvre dans la vue Jour.
struct MonthScroller: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let anchor: Date
    let onPick: (Date) -> Void
    @State private var pickDate = false
    @State private var jump = Date()

    private var cal: Calendar {
        var c = Calendar(identifier: .iso8601)
        c.locale = .current
        c.timeZone = .current
        return c
    }

    /// Du premier mois avec des données (au moins un an avant) jusqu'à un an après aujourd'hui
    private var months: [Date] {
        let first = ([D.string(Date()), D.string(anchor)] + store.data.logs.map(\.date) + store.data.absences.map(\.start)).min() ?? D.string(Date())
        let now = Date()
        guard let from = cal.date(byAdding: .month, value: -12, to: D.date(first)).flatMap({ cal.dateInterval(of: .month, for: $0)?.start }),
              let to = cal.date(byAdding: .month, value: 12, to: max(now, anchor)) else { return [] }
        var out: [Date] = [], m = from
        while m <= to, out.count < 600 {
            out.append(m)
            m = cal.date(byAdding: .month, value: 1, to: m) ?? to.addingTimeInterval(1)
        }
        return out
    }

    private func key(_ d: Date) -> String { String(D.string(cal.dateInterval(of: .month, for: d)?.start ?? d).prefix(7)) }

    var body: some View {
        let byDate = Dictionary(store.data.logs.map { ($0.date, $0) }, uniquingKeysWith: { a, _ in a })
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 28) {
                        ForEach(months, id: \.self) { m in
                            month(m, byDate).id(key(m))
                        }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 12)
                }
                .onAppear { proxy.scrollTo(key(anchor), anchor: .top) }
                .onChange(of: jump) { _, d in withAnimation { proxy.scrollTo(key(d), anchor: .top) } }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Aujourd'hui") { withAnimation { proxy.scrollTo(key(Date()), anchor: .top) } }
                    }
                    ToolbarItem(placement: .principal) {
                        Button { pickDate = true } label: { Label("Aller à une date", systemImage: "calendar") }
                            .accessibilityIdentifier("cal-aller")
                    }
                    ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } }
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { i in
                        Text(RappelPlanner.dayLetters[i]).font(.caption.bold()).foregroundStyle(T.sub).frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 6)
                .background(.ultraThinMaterial)
            }
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $pickDate) {
                NavigationStack {
                    DatePicker("Date", selection: $jump, displayedComponents: .date)
                        .datePickerStyle(.graphical).tint(T.accent).padding()
                        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { pickDate = false } } }
                }
                .presentationDetents([.medium, .large])
            }
        }
    }

    private func month(_ m: Date, _ byDate: [String: LogItem]) -> some View {
        let n = cal.range(of: .day, in: .month, for: m)?.count ?? 30
        let lead = (cal.component(.weekday, from: m) + 5) % 7
        let cells: [Date?] = Array(repeating: nil, count: lead) + (0..<n).compactMap { cal.date(byAdding: .day, value: $0, to: m) }
        let rows = stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<min($0 + 7, cells.count)]) }
        let thisMonth = cal.isDate(m, equalTo: Date(), toGranularity: .month)
        return VStack(alignment: .leading, spacing: 6) {
            Text(m.formatted(.dateTime.month(.wide).year()).capitalized)
                .font(.title3.weight(.heavy)).foregroundStyle(thisMonth ? T.accent : T.ink)
            ForEach(rows.indices, id: \.self) { r in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { c in
                        Group {
                            if c < rows[r].count, let d = rows[r][c] { cell(d, byDate) } else { Color.clear.frame(height: 46) }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }

    private func cell(_ d: Date, _ byDate: [String: LogItem]) -> some View {
        let log = byDate[D.string(d)]
        let today = cal.isDateInToday(d)
        let away = store.absence(on: d) != nil
        return Button {
            onPick(d)
            dismiss()
        } label: {
            Text("\(cal.component(.day, from: d))")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(log != nil ? .white : (today ? T.accent : T.ink))
                .frame(width: 38, height: 38)
                .background(Circle().fill(log.map { P.day($0.day).upper ? T.accent : T.ink } ?? (away ? T.line : .clear)))
                .overlay(Circle().strokeBorder(today && log == nil ? T.accent : .clear, lineWidth: 2))
                .frame(maxWidth: .infinity, minHeight: 46)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
