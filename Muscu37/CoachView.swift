import SwiftUI
import UIKit

struct CoachView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let dayId: String
    let week: String
    let blockIndex: Int
    let steps: [Step]
    let title: String
    @State private var at: Int
    @State private var end: Date?
    @State private var now = Date()
    @State private var started = false
    private let tick = Timer.publish(every: 0.2, on: .main, in: .common).autoconnect()

    init(dayId: String, week: String, blockIndex: Int, at: Int, end: Date?) {
        self.dayId = dayId
        self.week = week
        self.blockIndex = blockIndex
        let day = P.day(dayId)
        let blocks = day.blocks(week)
        let b = blocks[min(max(blockIndex, 0), blocks.count - 1)]
        self.steps = P.steps(b, fmt: P.fmt(b, upper: day.upper, week: week))
        self.title = b.ex.map { P.name($0) }.joined(separator: " ↔ ")
        _at = State(initialValue: at)
        _end = State(initialValue: end)
    }

    private var step: Step? { at < steps.count ? steps[at] : nil }
    private var nextWork: Step? { steps.dropFirst(at + 1).first { $0.work } }
    private var remaining: TimeInterval { max(0, (end ?? now).timeIntervalSince(now)) }
    private var isRest: Bool { step.map { !$0.work } ?? false }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 18) {
                HStack {
                    Button("Quitter") { quit() }
                        .foregroundColor(Color(red: 0.04, green: 0.52, blue: 1))
                    Spacer()
                    Text(title).font(.subheadline).foregroundColor(.gray).lineLimit(1)
                }
                ProgressView(value: Double(at), total: Double(max(steps.count, 1)))
                    .tint(.green)
                Spacer()
                if let s = step {
                    if s.work {
                        Text(P.name(s.ex)).font(.title3).foregroundColor(.gray)
                        Text(s.label)
                            .font(.system(size: 46, weight: .bold))
                            .multilineTextAlignment(.center)
                            .foregroundColor(.white)
                            .minimumScaleFactor(0.6)
                    } else {
                        Text(s.label).font(.title2.bold()).foregroundColor(.white)
                        ZStack {
                            Circle().stroke(Color(white: 0.17), lineWidth: 12)
                            Circle()
                                .trim(from: 0, to: CGFloat(remaining / Double(max(s.secs, 1))))
                                .stroke(Color.orange, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                            Text(mmss(remaining))
                                .font(.system(size: 72, weight: .light))
                                .monospacedDigit()
                                .foregroundColor(.white)
                        }
                        .frame(width: 270, height: 270)
                    }
                    if let n = nextWork {
                        Text("Ensuite : \(P.name(n.ex)) · \(n.label)")
                            .font(.subheadline).foregroundColor(.gray).multilineTextAlignment(.center)
                    } else {
                        Text("Dernière série du bloc").font(.subheadline).foregroundColor(.gray)
                    }
                }
                Spacer()
                Button {
                    Haptics.tap()
                    advance()
                } label: {
                    Text(isRest ? "Passer le repos" : "Fait")
                        .font(.title3.bold())
                        .frame(maxWidth: .infinity, minHeight: 60)
                        .background(Capsule().fill(isRest ? Color(white: 0.17) : Color.green))
                        .foregroundColor(isRest ? Color.white : Color.black)
                }
            }
            .padding()
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            if !started {
                started = true
                markStarted()
                enter(keepEnd: true)
            }
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .onReceive(tick) { t in
            now = t
            if let e = end, e <= t {
                Haptics.alert()
                end = nil
                at += 1
                enter(keepEnd: false)
            }
        }
    }

    private func enter(keepEnd: Bool) {
        Notif.cancel("coach")
        guard let s = step else {
            complete()
            return
        }
        if s.work {
            end = nil
        } else {
            if !(keepEnd && end != nil) { end = Date().addingTimeInterval(Double(s.secs)) }
            if let e = end {
                let body = nextWork.map { "\(P.name($0.ex)) · \($0.label)" } ?? "Fin du bloc"
                Notif.schedule(id: "coach", at: e, title: "Repos terminé", body: body)
            }
        }
        persist()
    }

    private func advance() {
        end = nil
        at += 1
        enter(keepEnd: false)
    }

    private func markStarted() {
        var d = store.draft(dayId, week)
        if d.started == nil { d.started = Date(); store.setDraft(d, dayId, week) }
    }

    private func persist() {
        store.data.coach = CoachSave(date: Store.today(), day: dayId, week: week, block: blockIndex, at: at, end: end)
        store.save()
    }

    private func complete() {
        var d = store.draft(dayId, week)
        if !d.done.contains(blockIndex) { d.done.append(blockIndex) }
        store.data.coach = nil
        store.setDraft(d, dayId, week)
        Haptics.alert()
        dismiss()
    }

    private func quit() {
        Notif.cancel("coach")
        store.data.coach = nil
        store.save()
        dismiss()
    }
}
