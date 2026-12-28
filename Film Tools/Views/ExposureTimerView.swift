import AudioToolbox
import SwiftUI
import UserNotifications

struct ExposureTimerView: View {
    let duration: Double
    let filmName: String

    @Environment(\.dismiss) private var dismiss
    @State private var endDate: Date?
    @State private var pausedRemaining: Double?
    @State private var finished = false
    @State private var liveActivity: ExposureLiveActivity

    private static let notificationID = "exposure-timer"

    init(duration: Double, filmName: String) {
        self.duration = duration
        self.filmName = filmName
        _liveActivity = State(initialValue: ExposureLiveActivity(title: filmName))
    }

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 0.1)) { context in
                let remaining = remaining(at: context.date)
                VStack(spacing: 32) {
                    ZStack {
                        Circle().stroke(.quaternary, lineWidth: 14)
                        Circle()
                            .trim(from: 0, to: remaining / duration)
                            .stroke(finished ? Color.green : Color.accentColor,
                                    style: StrokeStyle(lineWidth: 14, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        VStack(spacing: 4) {
                            Text(finished ? String(localized: "Done") : ExposureFormat.clock(fromSeconds: remaining))
                                .font(.system(size: 64, weight: .semibold, design: .rounded).monospacedDigit())
                            Text("of \(ExposureFormat.string(fromSeconds: duration))")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: 300)
                    .padding()

                    controls
                }
                .padding()
            }
            // Restarts whenever the timer starts, pauses or resets; cancelled tasks never finish.
            .task(id: endDate) {
                guard let endDate else { return }
                do {
                    try await Task.sleep(for: .seconds(max(0, endDate.timeIntervalSinceNow)))
                } catch {
                    return
                }
                finish()
            }
            .navigationTitle(filmName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .onDisappear(perform: stop)
    }

    @ViewBuilder private var controls: some View {
        HStack(spacing: 24) {
            Button("Reset", action: reset)
                .buttonStyle(.bordered)
                .disabled(endDate == nil && pausedRemaining == nil && !finished)

            if endDate != nil {
                Button("Pause", action: pause).buttonStyle(.borderedProminent).tint(.orange)
            } else if !finished {
                Button(pausedRemaining == nil ? "Start" : "Resume", action: start)
                    .buttonStyle(.borderedProminent)
            }
        }
        .controlSize(.large)
    }

    private func remaining(at date: Date) -> Double {
        if finished { return 0 }
        if let endDate { return max(0, endDate.timeIntervalSince(date)) }
        return pausedRemaining ?? duration
    }

    private func start() {
        let seconds = pausedRemaining ?? duration
        let endDate = Date.now.addingTimeInterval(seconds)
        self.endDate = endDate
        pausedRemaining = nil
        finished = false
        UIApplication.shared.isIdleTimerDisabled = true
        scheduleNotification(in: seconds)
        liveActivity.running(until: endDate, duration: duration)
    }

    private func pause() {
        guard let endDate else { return }
        let remaining = max(0, endDate.timeIntervalSinceNow)
        pausedRemaining = remaining
        self.endDate = nil
        cancelNotification()
        UIApplication.shared.isIdleTimerDisabled = false
        liveActivity.paused(remaining: remaining, duration: duration)
    }

    private func reset() {
        stop()
        pausedRemaining = nil
        finished = false
    }

    private func finish() {
        endDate = nil
        finished = true
        UIApplication.shared.isIdleTimerDisabled = false
        liveActivity.finished()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        AudioServicesPlaySystemSound(1005)
    }

    private func stop() {
        endDate = nil
        cancelNotification()
        UIApplication.shared.isIdleTimerDisabled = false
        liveActivity.end()
    }

    private func scheduleNotification(in seconds: Double) {
        let center = UNUserNotificationCenter.current()
        let title = filmName
        Task {
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
            let content = UNMutableNotificationContent()
            content.title = String(localized: "Exposure complete")
            content.body = String(localized: "\(title): close the shutter.")
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, seconds), repeats: false)
            try? await center.add(UNNotificationRequest(identifier: Self.notificationID, content: content, trigger: trigger))
        }
    }

    private func cancelNotification() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.notificationID])
    }
}

#Preview {
    ExposureTimerView(duration: 95, filmName: "Ilford HP5+")
}
