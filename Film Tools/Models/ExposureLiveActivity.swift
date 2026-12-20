import ActivityKit
import Foundation

/// Mirrors the exposure timer on the lock screen and in the Dynamic Island.
@MainActor
final class ExposureLiveActivity {
    private typealias State = ExposureTimerAttributes.ContentState

    /// `Activity` isn't `Sendable` in older SDKs, so only its ID leaves the main actor.
    private var activityID: String?
    private let attributes: ExposureTimerAttributes

    init(filmName: String, duration: Double) {
        attributes = ExposureTimerAttributes(filmName: filmName, duration: duration)
    }

    func running(until endDate: Date) {
        show(State(endDate: endDate), staleDate: endDate)
    }

    func paused(remaining: Double) {
        show(State(endDate: .now, pausedRemaining: remaining), staleDate: nil)
    }

    /// Leaves "Done" on the lock screen for a few minutes.
    func finished() {
        guard let id = activityID else { return }
        activityID = nil
        let state = State(endDate: .now, isFinished: true)
        let dismissAt = Date.now.addingTimeInterval(5 * 60)
        Task { await Self.endActivities([id], finalState: state, dismissAt: dismissAt) }
    }

    func end() {
        guard let id = activityID else { return }
        activityID = nil
        Task { await Self.endActivities([id], finalState: nil, dismissAt: nil) }
    }

    private func show(_ state: State, staleDate: Date?) {
        if let id = activityID {
            Task { await Self.updateActivity(id, state: state, staleDate: staleDate) }
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        // Left over if the app quit mid-exposure.
        let leftovers = Activity<ExposureTimerAttributes>.activities.map(\.id)
        if !leftovers.isEmpty {
            Task { await Self.endActivities(leftovers, finalState: nil, dismissAt: nil) }
        }
        let content = ActivityContent(state: state, staleDate: staleDate)
        activityID = try? Activity.request(attributes: attributes, content: content).id
    }

    private nonisolated static func updateActivity(_ id: String, state: State, staleDate: Date?) async {
        for activity in Activity<ExposureTimerAttributes>.activities where activity.id == id {
            await activity.update(ActivityContent(state: state, staleDate: staleDate))
        }
    }

    /// Ends immediately when `dismissAt` is nil.
    private nonisolated static func endActivities(_ ids: [String], finalState: State?, dismissAt: Date?) async {
        let content = finalState.map { ActivityContent(state: $0, staleDate: nil) }
        let policy: ActivityUIDismissalPolicy = dismissAt.map { .after($0) } ?? .immediate
        for activity in Activity<ExposureTimerAttributes>.activities where ids.contains(activity.id) {
            await activity.end(content, dismissalPolicy: policy)
        }
    }
}
