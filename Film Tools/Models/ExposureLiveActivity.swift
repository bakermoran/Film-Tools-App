import ActivityKit
import Foundation

/// Mirrors the exposure or development timer on the lock screen and in the Dynamic Island.
@MainActor
final class ExposureLiveActivity {
    typealias Step = ExposureTimerAttributes.Step
    private typealias State = ExposureTimerAttributes.ContentState

    /// `Activity` isn't `Sendable` in older SDKs, so only its ID leaves the main actor.
    private var activityID: String?
    private let attributes: ExposureTimerAttributes
    /// The last change sent. Each one waits for the one before, so they land in order.
    private var lastChange: Task<Void, Never>?

    init(title: String) {
        attributes = ExposureTimerAttributes(title: title)
    }

    func running(until endDate: Date, duration: Double, step: Step? = nil) {
        show(State(endDate: endDate, duration: duration, step: step), staleDate: endDate)
    }

    func paused(remaining: Double, duration: Double, step: Step? = nil) {
        show(State(endDate: .now, duration: duration, pausedRemaining: remaining, step: step), staleDate: nil)
    }

    /// The step is over and the next one hasn't started.
    func waiting(after step: Step) {
        show(State(endDate: .now, duration: 0, isFinished: true, step: step), staleDate: nil)
    }

    /// Leaves "Done" on the lock screen for a few minutes.
    func finished(step: Step? = nil) {
        guard let id = activityID else { return }
        activityID = nil
        let state = State(endDate: .now, duration: 0, isFinished: true, step: step)
        let dismissAt = Date.now.addingTimeInterval(5 * 60)
        enqueue { await Self.endActivities([id], finalState: state, dismissAt: dismissAt) }
    }

    func end() {
        guard let id = activityID else { return }
        activityID = nil
        enqueue { await Self.endActivities([id], finalState: nil, dismissAt: nil) }
    }

    private func show(_ state: State, staleDate: Date?) {
        if let id = activityID {
            enqueue { await Self.updateActivity(id, state: state, staleDate: staleDate) }
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        // Left over if the app quit while a timer was running.
        let leftovers = Activity<ExposureTimerAttributes>.activities.map(\.id)
        if !leftovers.isEmpty {
            Task { await Self.endActivities(leftovers, finalState: nil, dismissAt: nil) }
        }
        let content = ActivityContent(state: state, staleDate: staleDate)
        activityID = try? Activity.request(attributes: attributes, content: content).id
    }

    private func enqueue(_ change: @escaping @Sendable () async -> Void) {
        let previous = lastChange
        lastChange = Task {
            await previous?.value
            await change()
        }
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
