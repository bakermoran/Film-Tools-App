import Foundation
import Testing
@testable import Reciprocity_Failure_Calculator

struct FilterTests {
    @Test func stopsAddUp() {
        let stack = FilterStack(ids: ["nd1000", "polarizer"], extraThirds: 1)
        #expect(abs(stack.stops - 12) < 1e-9)
        #expect(FilterStack().stops == 0)
        #expect(FilterStack().isEmpty)
        #expect(!FilterStack(extraThirds: 2).isEmpty)
    }

    @Test func unknownIDsAreIgnored() {
        let stack = FilterStack(ids: ["nd8", "gone"])
        #expect(stack.stops == 3)
        #expect(stack.filters.map(\.id) == ["nd8"])
    }

    @Test func toggles() {
        var stack = FilterStack()
        let red = try! #require(LensFilter.filter(id: "red25"))
        stack.toggle(red)
        #expect(stack.contains(red))
        #expect(stack.stops == 3)
        stack.toggle(red)
        #expect(stack.isEmpty)
    }

    @Test(arguments: ["", "nd8;0", "nd1000,polarizer;2", ";4"])
    func storageRoundTrips(raw: String) throws {
        let stack = try #require(FilterStack(rawValue: raw))
        #expect(FilterStack(rawValue: stack.rawValue) == stack)
    }

    @Test func filterIDsAreUnique() {
        #expect(Set(LensFilter.all.map(\.id)).count == LensFilter.all.count)
    }

    @Test func tenStopNDThenReciprocity() {
        // 1/30 through a 10-stop ND is 1024/30 ≈ 34 s, and HP5+ (t^1.31) turns that into ≈ 102 s.
        let stack = FilterStack(ids: ["nd1000"])
        let filtered = stack.exposure(forMetered: 1.0 / 30)
        #expect(abs(filtered - 1024.0 / 30) < 1e-9)
        let hp5 = ReciprocityModel.power(exponent: 1.31, threshold: 1)
        #expect(hp5.correctedTime(forMetered: filtered).rounded() == 102)
    }
}

struct ExposureTimerPhaseTests {
    let attributes = ExposureTimerAttributes(filmName: "Ilford HP5+", duration: 100)

    @Test func running() {
        let end = Date(timeIntervalSinceReferenceDate: 1000)
        guard case let .running(range) = attributes.phase(.init(endDate: end), isStale: false) else {
            Issue.record("Expected running")
            return
        }
        #expect(range.upperBound == end)
        #expect(range.upperBound.timeIntervalSince(range.lowerBound) == 100)
    }

    @Test func paused() {
        let state = ExposureTimerAttributes.ContentState(endDate: .now, pausedRemaining: 40)
        guard case let .paused(remaining) = attributes.phase(state, isStale: false) else {
            Issue.record("Expected paused")
            return
        }
        #expect(remaining == 40)
    }

    @Test func finishedWhenStaleOrDone() {
        let finished: (ExposureTimerPhase) -> Bool = { if case .finished = $0 { true } else { false } }
        #expect(finished(attributes.phase(.init(endDate: .now), isStale: true)))
        #expect(finished(attributes.phase(.init(endDate: .now, isFinished: true), isStale: false)))
    }
}
