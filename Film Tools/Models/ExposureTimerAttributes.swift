// Shared with the ExposureTimerWidget target, which draws the Live Activity.

import ActivityKit
import Foundation

/// Used by both the exposure timer and the development timer.
struct ExposureTimerAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// When the current countdown ends. Ignored while paused or finished.
        var endDate: Date
        /// Length of the current countdown.
        var duration: Double
        /// Seconds left, set while paused.
        var pausedRemaining: Double?
        var isFinished = false
        /// Set by the development timer, which runs several countdowns in a row.
        var step: Step?
    }

    struct Step: Codable, Hashable {
        var name: String
        var number: Int
        var count: Int
        /// Nil on the last step.
        var nextName: String?
        /// When the last step ends, if the steps start on their own.
        var runEndDate: Date?
    }

    var title: String
}

enum ExposureTimerPhase: Equatable {
    case running(ClosedRange<Date>)
    case paused(remaining: Double)
    /// The step is over and the next one waits for a tap in the app.
    case waiting(next: String)
    /// The app is suspended and the steps are starting on their own. The activity can't be updated
    /// at each step, so this counts down to the end of the last one.
    case remainingSteps(ClosedRange<Date>)
    case finished
}

extension ExposureTimerAttributes.ContentState {
    /// `isStale` is true once the end date passes, which happens while the app is suspended.
    func phase(isStale: Bool, now: Date = .now) -> ExposureTimerPhase {
        if isFinished || isStale {
            guard let step, let next = step.nextName else { return .finished }
            guard let runEnd = step.runEndDate else { return .waiting(next: next) }
            return runEnd > max(now, endDate) ? .remainingSteps(endDate...runEnd) : .finished
        }
        if let pausedRemaining { return .paused(remaining: pausedRemaining) }
        // After a pause the real start is later, but this range gives the right fraction left.
        let start = endDate.addingTimeInterval(-duration)
        return endDate > start ? .running(start...endDate) : .finished
    }
}
