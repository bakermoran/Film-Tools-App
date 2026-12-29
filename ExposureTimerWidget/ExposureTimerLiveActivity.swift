import ActivityKit
import SwiftUI
import WidgetKit

@main
struct ExposureTimerWidgetBundle: WidgetBundle {
    var body: some Widget {
        ExposureTimerLiveActivity()
    }
}

struct ExposureTimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ExposureTimerAttributes.self) { context in
            LockScreenView(context: context)
        } dynamicIsland: { context in
            let phase = context.state.phase(isStale: context.isStale)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    PhaseIcon(phase: phase)
                        .font(.title2)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Countdown(phase: phase)
                        .font(.title2.weight(.semibold).monospacedDigit())
                        .frame(maxWidth: 110, alignment: .trailing)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(title(context))
                            .font(.headline)
                            .lineLimit(1)
                        if let step = context.state.step {
                            Text(status(phase, step: step))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        TimerProgress(phase: phase, duration: context.state.duration)
                    }
                }
            } compactLeading: {
                PhaseIcon(phase: phase)
            } compactTrailing: {
                Countdown(phase: phase)
                    .monospacedDigit()
                    .frame(maxWidth: 56)
            } minimal: {
                PhaseIcon(phase: phase)
            }
            .keylineTint(.accentColor)
        }
    }
}

private func title(_ context: ActivityViewContext<ExposureTimerAttributes>) -> String {
    context.attributes.title.isEmpty ? String(localized: "Exposure") : context.attributes.title
}

private struct LockScreenView: View {
    let context: ActivityViewContext<ExposureTimerAttributes>

    var body: some View {
        let phase = context.state.phase(isStale: context.isStale)
        VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title(context))
                        .font(.headline)
                        .lineLimit(2)
                    Text(status(phase, step: context.state.step))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    // Shown from the start: iOS can be late to redraw when the countdown ends,
                    // and this still says what to do at 0:00.
                    if case .running = phase, let next = context.state.step?.nextName {
                        Text("Next: \(next)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Countdown(phase: phase)
                    .font(.system(size: 40, weight: .semibold, design: .rounded).monospacedDigit())
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 160, alignment: .trailing)
            }
            TimerProgress(phase: phase, duration: context.state.duration)
        }
        .padding()
    }
}

private func status(_ phase: ExposureTimerPhase, step: ExposureTimerAttributes.Step?) -> LocalizedStringKey {
    guard let step else {
        return switch phase {
        case .paused: "Paused"
        case .finished: "Close the shutter"
        case .running, .waiting, .remainingSteps: "Exposing"
        }
    }
    return switch phase {
    case .running: "\(step.name) · Step \(step.number) of \(step.count)"
    case .paused: "\(step.name) · Paused"
    case let .waiting(next): "\(step.name) done. Next: \(next)."
    case .remainingSteps: "Time left for all steps"
    case .finished: "Development complete"
    }
}

private struct PhaseIcon: View {
    let phase: ExposureTimerPhase

    var body: some View {
        switch phase {
        case .running, .remainingSteps: Image(systemName: "hourglass").foregroundStyle(Color.accentColor)
        case .paused: Image(systemName: "pause.fill").foregroundStyle(.secondary)
        case .waiting: Image(systemName: "forward.end.fill").foregroundStyle(.green)
        case .finished: Image(systemName: "checkmark").foregroundStyle(.green)
        }
    }
}

private struct Countdown: View {
    let phase: ExposureTimerPhase

    var body: some View {
        switch phase {
        case let .running(range), let .remainingSteps(range):
            Text(timerInterval: range, countsDown: true)
        case let .paused(remaining):
            Text(clock(remaining))
        case .waiting, .finished:
            Text("Done")
        }
    }

    private func clock(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded(.up)))
        return Duration.seconds(total)
            .formatted(.time(pattern: total >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }
}

private struct TimerProgress: View {
    let phase: ExposureTimerPhase
    let duration: Double

    var body: some View {
        Group {
            switch phase {
            case let .running(range), let .remainingSteps(range):
                ProgressView(timerInterval: range, countsDown: true) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
            case let .paused(remaining):
                ProgressView(value: min(remaining, duration), total: max(duration, 1))
            case .waiting, .finished:
                ProgressView(value: 1).tint(.green)
            }
        }
        .tint(.accentColor)
    }
}
