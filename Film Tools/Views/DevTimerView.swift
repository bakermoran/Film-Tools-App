import AudioToolbox
import SwiftUI
import UserNotifications

/// Runs a development: developer → stop → fix → wash…, with agitation cues.
///
/// Steps advance when you tap (pour and drain times vary), unless auto-advance is on.
/// Only step ends get notifications: iOS allows 64 pending ones, and agitation every 30 s
/// would run past that. Agitation cues play in the foreground, where the screen stays awake.
struct DevTimerView: View {
    let title: String
    let steps: [TimerStep]
    let tempUnit: TempUnit

    @Environment(\.dismiss) private var dismiss
    @AppStorage("develop.autoAdvance") private var autoAdvance = false
    @State private var index = 0
    @State private var endDate: Date?
    @State private var pausedRemaining: Double?
    /// The current step has finished and is waiting for you to start the next.
    @State private var stepDone = false
    @State private var confirmingClose = false
    @State private var liveActivity: ExposureLiveActivity

    private static let notificationPrefix = "dev-step-"

    init(title: String, steps: [TimerStep], tempUnit: TempUnit = .celsius) {
        self.title = title
        self.steps = steps
        self.tempUnit = tempUnit
        _liveActivity = State(initialValue: ExposureLiveActivity(title: title))
    }

    private var step: TimerStep { steps[index] }
    private var isLast: Bool { index == steps.count - 1 }
    private var allDone: Bool { isLast && stepDone }
    private var isRunning: Bool { endDate != nil }
    private var hasStarted: Bool { isRunning || pausedRemaining != nil || stepDone || index > 0 }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    TimelineView(.periodic(from: .now, by: 0.1)) { context in
                        dial(at: context.date)
                    }
                    controls
                    stepList
                }
                .padding()
            }
            .background(Color.ground)
            // Restarts whenever a step starts, pauses or resets; cancelled tasks never finish.
            .task(id: endDate) {
                guard let endDate else { return }
                do {
                    try await Task.sleep(for: .seconds(max(0, endDate.timeIntervalSinceNow)))
                } catch {
                    return
                }
                finishStep(at: endDate)
            }
            .task(id: endDate) { await playAgitationCues() }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // Process names run long; the default inline title truncates to one line.
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        if hasStarted && !allDone { confirmingClose = true } else { dismiss() }
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Toggle("Start next step automatically", isOn: $autoAdvance)
                        if !allDone {
                            Button("Skip to next step", systemImage: "forward.end", action: skip)
                                .disabled(isLast)
                        }
                    } label: {
                        Label("Timer options", systemImage: "ellipsis.circle")
                    }
                }
            }
            .confirmationDialog("Stop developing?", isPresented: $confirmingClose, titleVisibility: .visible) {
                Button("Stop timer", role: .destructive) { dismiss() }
            } message: {
                Text("The timer and its notifications will be cancelled.")
            }
            .onChange(of: autoAdvance) {
                if isRunning {
                    scheduleNotifications()
                    updateLiveActivity()
                }
            }
        }
        .interactiveDismissDisabled(isRunning)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear(perform: stop)
    }

    // MARK: Dial

    private func dial(at date: Date) -> some View {
        let remaining = remaining(at: date)
        let elapsed = step.seconds - remaining
        let windows = step.agitation?.windows(forStepOf: step.seconds) ?? []
        let agitating = isRunning && windows.contains { $0.contains(elapsed) }
        let nextWindow = windows.first { $0.start > elapsed }

        return VStack(spacing: 16) {
            Text(step.name)
                .font(.title2.weight(.semibold))
            ZStack {
                TimerRing(remaining: step.seconds > 0 ? remaining / step.seconds : 0, finished: stepDone)
                VStack(spacing: 4) {
                    Text(stepDone ? String(localized: "Done") : ExposureFormat.clock(fromSeconds: remaining))
                        .font(.system(size: 64, weight: .semibold, design: .rounded).monospacedDigit())
                    Text("Step \(index + 1) of \(steps.count)")
                        .foregroundStyle(Color.secondaryText)
                }
            }
            .frame(maxWidth: 280)

            agitationBanner(agitating: agitating, next: nextWindow.map { $0.start - elapsed }, window: windows.first { $0.contains(elapsed) }, elapsed: elapsed)
                .frame(minHeight: 44)
        }
    }

    @ViewBuilder
    private func agitationBanner(agitating: Bool, next: Double?, window: AgitationPattern.Window?, elapsed: Double) -> some View {
        if let pattern = step.agitation, !stepDone {
            if agitating, let window {
                Label("Agitate · \(ExposureFormat.clock(fromSeconds: window.end - elapsed))", systemImage: "arrow.triangle.2.circlepath")
                    .font(.title3.weight(.semibold))
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity)
                    .background(Color.agitate, in: Capsule())
                    .foregroundStyle(.black)
            } else if isRunning, let next {
                Text("Next agitation in \(ExposureFormat.clock(fromSeconds: next))")
                    .foregroundStyle(Color.secondaryText)
                    .monospacedDigit()
            } else {
                Text(pattern.label.devDataLocalized)
                    .font(.footnote)
                    .foregroundStyle(Color.secondaryText)
                    .multilineTextAlignment(.center)
            }
        }
    }

    // MARK: Controls

    @ViewBuilder private var controls: some View {
        HStack(spacing: 24) {
            if allDone {
                Button("Finish") { dismiss() }.buttonStyle(.borderedProminent).tint(.green)
            } else if stepDone {
                Button {
                    advance(startingAt: .now)
                } label: {
                    Text("Start \(steps[index + 1].name)")
                }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(Color.onAccent)
            } else if isRunning {
                Button("Pause", action: pause).buttonStyle(.bordered).tint(.primary)
            } else {
                Button("Restart step", action: resetStep)
                    .buttonStyle(.bordered)
                    .disabled(pausedRemaining == nil)
                Button(pausedRemaining == nil ? "Start" : "Resume", action: start)
                    .buttonStyle(.borderedProminent)
                    .foregroundStyle(Color.onAccent)
            }
        }
        .controlSize(.large)
    }

    private var stepList: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { i, s in
                StepRow(step: s, state: i < index || (i == index && stepDone) ? .done : i == index ? .current : .upcoming,
                        tempUnit: tempUnit)
            }
        }
        .padding(8)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: State

    private func remaining(at date: Date) -> Double {
        if stepDone { return 0 }
        if let endDate { return max(0, endDate.timeIntervalSince(date)) }
        return pausedRemaining ?? step.seconds
    }

    private func start() {
        let seconds = pausedRemaining ?? step.seconds
        pausedRemaining = nil
        stepDone = false
        endDate = Date.now.addingTimeInterval(seconds)
        scheduleNotifications()
        updateLiveActivity()
    }

    private func pause() {
        guard let endDate else { return }
        pausedRemaining = max(0, endDate.timeIntervalSinceNow)
        self.endDate = nil
        cancelNotifications()
        updateLiveActivity()
    }

    private func resetStep() {
        endDate = nil
        pausedRemaining = nil
        stepDone = false
        cancelNotifications()
        updateLiveActivity()
    }

    /// Called when the step's end date passes, which may be well after it if the app was suspended.
    private func finishStep(at end: Date) {
        endDate = nil
        let late = Date.now.timeIntervalSince(end) > 2
        if !late {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            AudioServicesPlaySystemSound(1005)
        }
        if autoAdvance && !isLast {
            // Chain from the scheduled end, not now, so time spent suspended counts.
            advance(startingAt: end)
        } else {
            stepDone = true
            updateLiveActivity()
        }
    }

    private func advance(startingAt start: Date) {
        guard !isLast else { return }
        index += 1
        stepDone = false
        pausedRemaining = nil
        endDate = start.addingTimeInterval(step.seconds)
        scheduleNotifications()
        updateLiveActivity()
    }

    private func skip() {
        guard !isLast else { return }
        let wasRunning = isRunning
        cancelNotifications()
        endDate = nil
        index += 1
        stepDone = false
        pausedRemaining = nil
        if wasRunning { start() } else { updateLiveActivity() }
    }

    private func stop() {
        endDate = nil
        cancelNotifications()
        UIApplication.shared.isIdleTimerDisabled = false
        liveActivity.end()
    }

    // MARK: Live Activity

    private func updateLiveActivity() {
        var info = ExposureLiveActivity.Step(name: step.name, number: index + 1, count: steps.count,
                                             nextName: isLast ? nil : steps[index + 1].name)
        if let endDate {
            if autoAdvance, !isLast {
                info.runEndDate = endDate.addingTimeInterval(steps[(index + 1)...].reduce(0) { $0 + $1.seconds })
            }
            liveActivity.running(until: endDate, duration: step.seconds, step: info)
        } else if allDone {
            liveActivity.finished(step: info)
        } else if stepDone {
            liveActivity.waiting(after: info)
        } else if hasStarted {
            liveActivity.paused(remaining: pausedRemaining ?? step.seconds, duration: step.seconds, step: info)
        } else {
            liveActivity.end()
        }
    }

    // MARK: Cues

    /// Haptic and sound at the start and end of each agitation in the current step.
    private func playAgitationCues() async {
        guard let endDate, let pattern = step.agitation else { return }
        let stepStart = endDate.addingTimeInterval(-step.seconds)
        let boundaries = pattern.windows(forStepOf: step.seconds)
            .flatMap { [($0.start, true), ($0.end, false)] }
            .filter { $0.0 > 0.5 && $0.0 < step.seconds - 0.5 }
        for (offset, isStart) in boundaries {
            let wait = stepStart.addingTimeInterval(offset).timeIntervalSinceNow
            if wait < -1 { continue }
            do {
                try await Task.sleep(for: .seconds(max(0, wait)))
            } catch {
                return
            }
            UIImpactFeedbackGenerator(style: isStart ? .heavy : .light).impactOccurred()
            AudioServicesPlaySystemSound(isStart ? 1103 : 1104)
        }
    }

    // MARK: Notifications

    private func scheduleNotifications() {
        cancelNotifications()
        guard let endDate else { return }
        // Auto-advance knows when every later step ends; otherwise only this step's end is known.
        var ends: [(index: Int, date: Date)] = [(index, endDate)]
        if autoAdvance {
            var date = endDate
            for i in steps.indices where i > index {
                date = date.addingTimeInterval(steps[i].seconds)
                ends.append((i, date))
            }
        }
        let steps = steps
        let title = title
        Task {
            let center = UNUserNotificationCenter.current()
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
            for end in ends {
                let content = UNMutableNotificationContent()
                content.title = title
                content.body = end.index == steps.count - 1
                    ? String(localized: "\(steps[end.index].name) done. Development complete.")
                    : String(localized: "\(steps[end.index].name) done. Next: \(steps[end.index + 1].name).")
                content.sound = .default
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, end.date.timeIntervalSinceNow), repeats: false)
                try? await center.add(UNNotificationRequest(identifier: Self.notificationPrefix + String(end.index),
                                                            content: content, trigger: trigger))
            }
        }
    }

    private func cancelNotifications() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: steps.indices.map { Self.notificationPrefix + String($0) })
    }
}

private struct StepRow: View {
    enum State { case done, current, upcoming }

    let step: TimerStep
    let state: State
    let tempUnit: TempUnit

    // The agitation note sits under the whole row, not beside the temperature and time,
    // so it wraps across the full width instead of a narrow column.
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            icon
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(step.name).fontWeight(state == .current ? .semibold : .regular)
                    Spacer(minLength: 8)
                    if let temp = step.tempC {
                        Text(DevFormat.temperature(temp, unit: tempUnit)).foregroundStyle(Color.secondaryText)
                    }
                    Text(ExposureFormat.clock(fromSeconds: step.seconds)).monospacedDigit()
                }
                if let pattern = step.agitation {
                    Text(pattern.label.devDataLocalized).font(.caption).foregroundStyle(Color.secondaryText)
                }
            }
        }
        .font(.subheadline)
        .padding(8)
        .background(state == .current ? Color.accentColor.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: 8))
    }

    @ViewBuilder private var icon: some View {
        switch state {
        case .done: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .current: Image(systemName: "circle.inset.filled").foregroundStyle(.tint)
        case .upcoming: Image(systemName: "circle").foregroundStyle(Color.secondaryText)
        }
    }
}

#Preview {
    DevTimerView(title: "HP5+ in Ilfotec HC", steps: [
        TimerStep(name: "Developer", seconds: 390,
                  agitation: AgitationPattern(id: "ilford", initialSeconds: 10, intervalSeconds: 60, durationSeconds: 10,
                                              label: "4 inversions in the first 10 s of each minute")),
        TimerStep(name: "Stop bath", seconds: 60),
        TimerStep(name: "Fixer", seconds: 300),
    ])
}
