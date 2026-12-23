import SwiftUI
import WidgetKit
import ActivityKit
import AppIntents

private let framboise = Color(red: 0.843, green: 0.098, blue: 0.247)
private let framboiseClair = Color(red: 1.0, green: 0.435, blue: 0.541)

@main
struct MuscuWidgets: WidgetBundle {
    var body: some Widget {
        CoachLiveActivity()
    }
}

/// Décompte : se met à jour tout seul sur l'écran verrouillé, sans que l'app tourne.
private struct Countdown: View {
    let s: CoachAttributes.ContentState
    var body: some View {
        if let p = s.paused {
            Text(clock(s.up == true ? s.total - p : p))
        } else if let e = s.end, s.up == true {
            Text(timerInterval: e.addingTimeInterval(-s.total)...e, countsDown: false)
        } else if let e = s.end, e > Date() {
            Text(timerInterval: Date()...e, countsDown: true)
        } else if s.rest {
            Text("0:00")
        } else {
            Text("Série")
        }
    }
    private func clock(_ t: Double) -> String {
        let x = max(0, Int(t.rounded(.up)))
        return "\(x / 60):" + String(format: "%02d", x % 60)
    }
}

private struct Bar: View {
    let s: CoachAttributes.ContentState
    var body: some View {
        if let e = s.end, e > Date(), s.up != true {
            ProgressView(timerInterval: e.addingTimeInterval(-s.total)...e, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                .tint(framboiseClair)
        } else {
            ProgressView(value: s.paused.map { $0 / max(s.total, 1) } ?? Double(s.step) / Double(max(s.steps, 1)))
                .tint(framboiseClair)
        }
    }
}

private struct Buttons: View {
    let s: CoachAttributes.ContentState
    var body: some View {
        if s.rest {
            HStack(spacing: 8) {
                Button(intent: CoachPauseIntent()) {
                    Label(s.paused == nil ? String(localized: "Pause") : String(localized: "Reprendre"), systemImage: s.paused == nil ? "pause.fill" : "play.fill")
                        .frame(maxWidth: .infinity)
                }
                // Échauffement : un chrono qui monte n'a pas de « +15 s », et « Fait » le termine, comme dans le coach
                if s.up != true {
                    Button(intent: CoachPlusIntent()) {
                        Text("+15 s").frame(maxWidth: .infinity)
                    }
                }
                Button(intent: CoachSkipIntent()) {
                    Label(s.up == true ? String(localized: "Fait") : String(localized: "Passer"), systemImage: s.up == true ? "checkmark" : "forward.fill").frame(maxWidth: .infinity)
                }
            }
            .font(.subheadline.bold())
            .buttonStyle(.bordered)
            .tint(.white)
        }
    }
}

private struct Logo: View {
    var size: CGFloat = 40
    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
            .fill(framboise)
            .frame(width: size, height: size)
            .overlay(Image(systemName: "dumbbell.fill").font(.system(size: size * 0.45, weight: .bold)).foregroundStyle(.white))
    }
}

struct CoachLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CoachAttributes.self) { ctx in
            // Écran verrouillé et StandBy
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Logo()
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ctx.state.rest ? "\(ctx.state.title) · \(ctx.attributes.name)" : ctx.state.title)
                            .font(.headline).lineLimit(1)
                        Text(ctx.state.detail).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Countdown(s: ctx.state)
                        .font(.system(size: 40, weight: .light).monospacedDigit())
                        .foregroundStyle(framboiseClair)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 110, alignment: .trailing)
                }
                Bar(s: ctx.state)
                Buttons(s: ctx.state)
            }
            .padding(16)
            .activityBackgroundTint(Color.black.opacity(0.78))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { ctx in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Logo(size: 44)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Countdown(s: ctx.state)
                        .font(.system(size: 38, weight: .light).monospacedDigit())
                        .foregroundStyle(framboiseClair)
                        .frame(maxWidth: 110, alignment: .trailing)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ctx.state.title).font(.headline).lineLimit(1)
                        Text(ctx.state.detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 10) {
                        Bar(s: ctx.state)
                        Buttons(s: ctx.state)
                    }
                }
            } compactLeading: {
                Image(systemName: ctx.state.rest ? "timer" : "dumbbell.fill").foregroundStyle(framboiseClair)
            } compactTrailing: {
                Countdown(s: ctx.state)
                    .monospacedDigit()
                    .foregroundStyle(framboiseClair)
                    .frame(maxWidth: 52)
            } minimal: {
                Image(systemName: ctx.state.rest ? "timer" : "dumbbell.fill").foregroundStyle(framboiseClair)
            }
            .keylineTint(framboise)
        }
    }
}
