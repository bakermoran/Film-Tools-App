// Shared with the ExposureTimerWidget target, which draws the Live Activity.

import ActivityKit
import Foundation

struct ExposureTimerAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// When the exposure ends. Ignored while paused or finished.
        var endDate: Date
        /// Seconds left, set while paused.
        var pausedRemaining: Double?
        var isFinished = false
    }

    var filmName: String
    var duration: Double
}

enum ExposureTimerPhase {
    case running(ClosedRange<Date>)
    case paused(remaining: Double)
    case finished
}

extension ExposureTimerAttributes {
    /// `isStale` is true once the end date passes, which happens while the app is suspended.
    func phase(_ state: ContentState, isStale: Bool) -> ExposureTimerPhase {
        if state.isFinished || isStale { return .finished }
        if let remaining = state.pausedRemaining { return .paused(remaining: remaining) }
        // After a pause the real start is later, but this range gives the right fraction left.
        let start = state.endDate.addingTimeInterval(-duration)
        return state.endDate > start ? .running(start...state.endDate) : .finished
    }
}
