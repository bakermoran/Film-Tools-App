import Foundation
import Testing
@testable import Film_Tools

struct TimerActivityTests {
    private typealias State = ExposureTimerAttributes.ContentState
    private let end = Date(timeIntervalSince1970: 1_000_000)

    private func state(next: String? = nil, runEnd: Date? = nil, paused: Double? = nil, step: Bool = true) -> State {
        State(endDate: end, duration: 60, pausedRemaining: paused,
              step: step ? .init(name: "Developer", number: 1, count: 3, nextName: next, runEndDate: runEnd) : nil)
    }

    @Test func runningAndPaused() {
        #expect(state(next: "Stop").phase(isStale: false, now: end - 10) == .running((end - 60)...end))
        #expect(state(next: "Stop", paused: 20).phase(isStale: false, now: end) == .paused(remaining: 20))
    }

    @Test func exposureFinishesWhenStale() {
        #expect(state(step: false).phase(isStale: true, now: end) == .finished)
    }

    @Test func stepWaitsForATapUnlessItIsTheLast() {
        #expect(state(next: "Stop").phase(isStale: true, now: end) == .waiting(next: "Stop"))
        #expect(state().phase(isStale: true, now: end) == .finished)
    }

    @Test func automaticStepsCountDownToTheEndOfTheRun() {
        let runEnd = end + 300
        #expect(state(next: "Stop", runEnd: runEnd).phase(isStale: true, now: end) == .remainingSteps(end...runEnd))
        #expect(state(next: "Stop", runEnd: runEnd).phase(isStale: true, now: runEnd) == .finished)
    }
}
