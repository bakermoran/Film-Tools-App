import ActivityKit
import Foundation

/// Mirrors the exposure timer on the lock screen and in the Dynamic Island.
@MainActor
final class ExposureLiveActivity {
    private var activity: Activity<ExposureTimerAttributes>?
    private let attributes: ExposureTimerAttributes

    init(filmName: String, duration: Double) {
        attributes = ExposureTimerAttributes(filmName: filmName, duration: duration)
    }

    func running(until endDate: Date) {
        show(.init(endDate: endDate), staleDate: endDate)
    }

    func paused(remaining: Double) {
        show(.init(endDate: .now, pausedRemaining: remaining), staleDate: nil)
    }

    /// Leaves "Done" on the lock screen for a few minutes.
    func finished() {
        guard let activity else { return }
        self.activity = nil
        let content = ActivityContent(state: ExposureTimerAttributes.ContentState(endDate: .now, isFinished: true),
                                      staleDate: nil)
        Task { await activity.end(content, dismissalPolicy: .after(.now.addingTimeInterval(5 * 60))) }
    }

    func end() {
        guard let activity else { return }
        self.activity = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }

    private func show(_ state: ExposureTimerAttributes.ContentState, staleDate: Date?) {
        let content = ActivityContent(state: state, staleDate: staleDate)
        if let activity {
            Task { await activity.update(content) }
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        // Left over if the app quit mid-exposure.
        for old in Activity<ExposureTimerAttributes>.activities {
            Task { await old.end(nil, dismissalPolicy: .immediate) }
        }
        activity = try? Activity.request(attributes: attributes, content: content)
    }
}
