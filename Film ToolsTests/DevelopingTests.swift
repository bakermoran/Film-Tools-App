import Foundation
import Testing
@testable import Film_Tools

private func recipe(_ times: [(Int, Double)], tempC: Double = 20, iso: Int = 400) -> DevRecipe {
    DevRecipe(brand: "Test", stock: "Film", iso: iso, developer: "dev", dilution: "1+1", tempC: tempC,
              times: times.map { DevTime(ei: $0.0, minutes: $0.1) })
}

private func close(_ a: Double, _ b: Double, _ tolerance: Double = 1e-9) -> Bool { abs(a - b) < tolerance }

struct PushPullTests {
    let times = [DevTime(ei: 400, minutes: 6), DevTime(ei: 800, minutes: 9), DevTime(ei: 1600, minutes: 13.5)]

    @Test func publishedEIIsExact() throws {
        let r = try #require(Develop.minutes(in: times, ei: 800))
        #expect(r.minutes == 9)
        #expect(r.match == .published)
    }

    @Test func interpolatesLogTimeInStops() throws {
        // Halfway in stops between 400 and 800 is 400·√2; log-time halfway is √(6·9).
        let ei = Int((400 * 2.0.squareRoot()).rounded())
        let r = try #require(Develop.minutes(in: times, ei: ei))
        #expect(r.match == .interpolated)
        #expect(close(r.minutes, (6.0 * 9).squareRoot(), 0.01))
    }

    @Test func estimatesUpToOneStopPast() throws {
        // The last segment multiplies time by 1.5 per stop.
        let push = try #require(Develop.minutes(in: times, ei: 3200))
        #expect(push.match == .estimate)
        #expect(close(push.minutes, 13.5 * 1.5))

        let pull = try #require(Develop.minutes(in: times, ei: 200))
        #expect(pull.match == .estimate)
        #expect(close(pull.minutes, 6 / 1.5))
    }

    @Test func refusesFurtherOut() {
        #expect(Develop.minutes(in: times, ei: 6400) == nil)
        #expect(Develop.minutes(in: times, ei: 100) == nil)
    }

    @Test func singleEIOnlyMatchesItself() {
        let one = [DevTime(ei: 400, minutes: 6)]
        #expect(Develop.minutes(in: one, ei: 400)?.minutes == 6)
        #expect(Develop.minutes(in: one, ei: 500) == nil)
    }

    @Test func stopsFromBoxSpeed() {
        #expect(Develop.stops(ei: 1600, iso: 400) == 2)
        #expect(Develop.stops(ei: 200, iso: 400) == -1)
    }
}

struct TemperatureTests {
    // A curve that halves the time over 4°C, like a typical B&W developer.
    let curve = TempCurve(id: "test", referenceC: 20, minC: 18, maxC: 24, points: [
        .init(tempC: 18, factor: 2.0.squareRoot()),
        .init(tempC: 20, factor: 1),
        .init(tempC: 24, factor: 0.5),
    ])

    @Test func curveHitsItsPoints() {
        #expect(curve.factor(at: 20) == 1)
        #expect(close(curve.factor(at: 24)!, 0.5))
    }

    @Test func curveInterpolatesInLogSpace() {
        // 22°C is halfway between 20 (×1) and 24 (×0.5) → ×1/√2.
        #expect(close(curve.factor(at: 22)!, 1 / 2.0.squareRoot()))
    }

    @Test func curveRefusesOutsideRange() {
        #expect(curve.factor(at: 17.5) == nil)
        #expect(curve.factor(at: 25) == nil)
    }

    @Test func compensatesFromReference() throws {
        let rows = [recipe([(400, 8)])]
        let r = try Develop.result(rows: rows, ei: 400, tempC: 24, curve: curve).get()
        #expect(close(r.minutes, 4))
        #expect(r.tempMatch == .compensated(fromC: 20))
        #expect(r.eiMatch == .published)
    }

    @Test func outsideCurveIsAnErrorNotAnExtrapolation() {
        let rows = [recipe([(400, 8)])]
        #expect(throws: DevUnavailable.temperatureOutOfRange(minC: 18, maxC: 24)) {
            try Develop.result(rows: rows, ei: 400, tempC: 26, curve: curve).get()
        }
    }

    @Test func noCurveOnlyPublishedTemperatures() throws {
        let rows = [recipe([(400, 8)], tempC: 20), recipe([(400, 6)], tempC: 24)]
        let between = try Develop.result(rows: rows, ei: 400, tempC: 22, curve: nil).get()
        #expect(between.tempMatch == .interpolated)
        #expect(close(between.minutes, (8.0 * 6).squareRoot()))
        let exact = try Develop.result(rows: rows, ei: 400, tempC: 24, curve: nil).get()
        #expect(exact.minutes == 6)
        #expect(exact.tempMatch == .published)
        #expect(throws: DevUnavailable.temperatureOutOfRange(minC: 20, maxC: 24)) {
            try Develop.result(rows: rows, ei: 400, tempC: 18, curve: nil).get()
        }
    }

    @Test func usesTheTemperatureThatHasTheEI() throws {
        // Push data only at 20°C: a 24°C request compensates from 20°C rather than failing.
        let rows = [recipe([(400, 8), (800, 11)], tempC: 20), recipe([(400, 4)], tempC: 24)]
        let r = try Develop.result(rows: rows, ei: 800, tempC: 24, curve: curve).get()
        #expect(close(r.minutes, 5.5))
        #expect(r.tempMatch == .compensated(fromC: 20))
    }

    @Test func missingEIReportsPublishedOnes() {
        let rows = [recipe([(400, 8), (800, 11)])]
        #expect(throws: DevUnavailable.noDataForEI(published: [400, 800])) {
            try Develop.result(rows: rows, ei: 3200, tempC: 20, curve: curve).get()
        }
    }

    @Test func combinedFlagsTakeTheWorse() throws {
        let rows = [recipe([(400, 8), (800, 11)], tempC: 20), recipe([(400, 6), (1600, 12)], tempC: 24)]
        let r = try Develop.result(rows: rows, ei: 800, tempC: 22, curve: nil).get()
        #expect(r.eiMatch == .interpolated)
        #expect(r.tempMatch == .interpolated)
    }

    @Test func personalAdjustment() {
        #expect(close(Develop.adjusted(10, percent: 10), 11))
        #expect(close(Develop.adjusted(10, percent: -20), 8))
    }

    @Test func fahrenheitRoundTrips() {
        #expect(TempUnit.fahrenheit.value(fromCelsius: 20) == 68)
        #expect(close(TempUnit.fahrenheit.celsius(from: 75), 23.888_888, 1e-5))
    }
}

struct AgitationTests {
    @Test func ilfordEveryMinute() {
        let p = AgitationPattern(id: "i", initialSeconds: 10, intervalSeconds: 60, durationSeconds: 10, label: "")
        let w = p.windows(forStepOf: 200)
        #expect(w.map(\.start) == [0, 60, 120, 180])
        #expect(w.last?.end == 190)
    }

    @Test func kodakMergesTheInitialAgitation() {
        let p = AgitationPattern(id: "k", initialSeconds: 30, intervalSeconds: 30, durationSeconds: 5, label: "")
        let w = p.windows(forStepOf: 95)
        #expect(w == [.init(start: 0, end: 35), .init(start: 60, end: 65), .init(start: 90, end: 95)])
    }

    @Test func standAgitatesOnceInTheMiddle() {
        let p = AgitationPattern(id: "s", initialSeconds: 30, intervalSeconds: nil, durationSeconds: 10, midpoint: true, label: "")
        #expect(p.windows(forStepOf: 3600) == [.init(start: 0, end: 30), .init(start: 1800, end: 1810)])
    }
}

struct ColorProcessTests {
    let kit = ColorProcess(
        id: "kit", brand: "Test", name: "C-41", process: .c41,
        steps: [.init(name: "Developer", tempC: 39, minutes: 3.5, agitation: "a"),
                .init(name: "Blix", tempC: 39, minutes: 8),
                .init(name: "Wash", minutes: 3)],
        push: .init(step: "Developer", times: [.init(stops: 1, minutes: 4.5), .init(stops: -1, minutes: 3)]),
        reuse: .init(step: "Developer", percentPerRoll: 2, freeRolls: 8, maxRolls: 24))

    @Test func normalPushAndPull() {
        #expect(kit.developerMinutes(pushStops: 0, rollsDeveloped: 0) == .success(3.5))
        #expect(kit.developerMinutes(pushStops: 1, rollsDeveloped: 0) == .success(4.5))
        #expect(kit.developerMinutes(pushStops: -1, rollsDeveloped: 0) == .success(3))
        #expect(kit.developerMinutes(pushStops: 2, rollsDeveloped: 0) == .failure(.noPushData(stops: 2)))
        #expect(kit.pushChoices == [-1, 0, 1])
    }

    @Test func reuseAddsTimeAfterFreeRolls() throws {
        #expect(try kit.developerMinutes(pushStops: 0, rollsDeveloped: 8).get() == 3.5)
        #expect(close(try kit.developerMinutes(pushStops: 0, rollsDeveloped: 10).get(), 3.5 * 1.04))
        // Push and reuse stack.
        #expect(close(try kit.developerMinutes(pushStops: 1, rollsDeveloped: 10).get(), 4.5 * 1.04))
        #expect(kit.developerMinutes(pushStops: 0, rollsDeveloped: 24) == .failure(.exhausted(maxRolls: 24)))
    }

    @Test func reuseTableScalesFromFirstRow() throws {
        var tabled = kit
        tabled.reuse = .init(step: "Developer", table: [.init(rolls: 0, minutes: 3.5), .init(rolls: 4, minutes: 3.85)], maxRolls: 12)
        #expect(try tabled.developerMinutes(pushStops: 0, rollsDeveloped: 3).get() == 3.5)
        #expect(close(try tabled.developerMinutes(pushStops: 0, rollsDeveloped: 5).get(), 3.85))
    }

    @Test func timerStepsAdjustOnlyTheDeveloper() throws {
        let steps = try #require(kit.timerSteps(pushStops: 1, rollsDeveloped: 0) { _ in nil })
        #expect(steps.map(\.seconds) == [270, 480, 180])
        #expect(steps.first?.tempC == 39)
    }
}

struct DevFormatTests {
    @Test(arguments: [("7", 7.0), ("7.5", 7.5), ("7:30", 7.5), ("0:45", 0.75), ("10,25", 10.25)])
    func parsesMinutes(input: String, minutes: Double) {
        #expect(DevFormat.parseMinutes(input) == minutes)
    }

    @Test(arguments: ["", "abc", "7:75", "0", "-3", "1:2:3"])
    func rejectsBadMinutes(input: String) {
        #expect(DevFormat.parseMinutes(input) == nil)
    }

    @Test func formatsMinutes() {
        #expect(DevFormat.minutes(7.5) == "7:30")
        #expect(DevFormat.minutes(11) == "11:00")
    }

    @Test func storedValuesRoundTrip() throws {
        var ints = KeyedInts()
        ints["a"] = 10
        ints["b"] = 0
        #expect(KeyedInts(rawValue: ints.rawValue) == ints)
        #expect(ints.values.count == 1)
        let steps = PostDevSteps.standard
        #expect(try #require(PostDevSteps(rawValue: steps.rawValue)) == steps)
    }
}

struct DevStoreTests {
    let recipesURL = FileManager.default.temporaryDirectory.appending(path: "dev-\(UUID().uuidString).json")
    let developersURL = FileManager.default.temporaryDirectory.appending(path: "devs-\(UUID().uuidString).json")

    @Test func customDataPersists() throws {
        let store = DevStore(bundled: .init(), customRecipesURL: recipesURL, customDevelopersURL: developersURL)
        let dev = Developer(id: "custom-x", brand: "Mine", name: "Soup", dilutions: ["1+9"])
        try store.addCustom(dev)
        var r = recipe([(400, 7), (800, 9.5)])
        r.developer = dev.id
        r.dilution = "1+9"
        try store.addCustom(r)

        let reloaded = DevStore(bundled: .init(), customRecipesURL: recipesURL, customDevelopersURL: developersURL)
        #expect(reloaded.customDevelopers.first?.isCustom == true)
        #expect(reloaded.customRecipes.first?.isCustom == true)
        #expect(reloaded.films.map(\.id) == ["Test|Film"])
        #expect(reloaded.developers(forFilm: "Test|Film").map(\.id) == [dev.id])
        let result = try reloaded.result(film: "Test|Film", developer: dev.id, dilution: "1+9", ei: 800, tempC: 20).get()
        #expect(result.minutes == 9.5)

        try reloaded.deleteCustomRecipe(id: r.id)
        try reloaded.deleteCustomDeveloper(id: dev.id)
        let empty = DevStore(bundled: .init(), customRecipesURL: recipesURL, customDevelopersURL: developersURL)
        #expect(empty.customRecipes.isEmpty && empty.customDevelopers.isEmpty)
    }

    @Test func savingTheSameRecipeReplacesIt() throws {
        let store = DevStore(bundled: .init(), customRecipesURL: recipesURL, customDevelopersURL: developersURL)
        try store.addCustom(recipe([(400, 7)]))
        try store.addCustom(recipe([(400, 8)]))
        #expect(store.customRecipes.count == 1)
        #expect(store.customRecipes.first?.times.first?.minutes == 8)
    }
}

/// Checks the bundled JSON hangs together. A wrong dev time ruins a roll.
struct BundledDevDataTests {
    let store = DevStore(bundle: .main)

    @Test func loads() {
        #expect(store.loadError == nil)
        #expect(!store.bundledRecipes.isEmpty)
        #expect(!store.bundledDevelopers.isEmpty)
    }

    /// Run docs/dev-data/merge.py and fill in DevData.xcstrings if this fails.
    @Test(arguments: ["es", "fr"]) func displayedTextIsTranslated(language: String) throws {
        let url = try #require(Bundle.main.url(forResource: language, withExtension: "lproj"))
        let bundle = try #require(Bundle(url: url))
        var shown: Set<String> = []
        for p in store.processes {
            shown.formUnion(p.steps.map(\.name))
            shown.formUnion(p.tips ?? [])
            if let page = p.page { shown.insert(page) }
        }
        shown.formUnion(store.agitations.map(\.label))
        shown.formUnion(store.bundledDevelopers.compactMap(\.notes))
        shown.formUnion(store.bundledRecipes.compactMap(\.notes))
        shown.formUnion(store.bundledRecipes.compactMap(\.page))
        let missing = shown.filter { bundle.localizedString(forKey: $0, value: "\u{0}", table: "DevData") == "\u{0}" }
        #expect(missing.isEmpty, "no \(language) translation for: \(missing.sorted())")
    }

    @Test func idsAreUnique() {
        #expect(Set(store.bundledDevelopers.map(\.id)).count == store.bundledDevelopers.count, "duplicate developer IDs")
        #expect(Set(store.bundledRecipes.map(\.id)).count == store.bundledRecipes.count, "more than one row per film/developer/dilution/temperature")
        #expect(Set(store.curves.map(\.id)).count == store.curves.count)
        #expect(Set(store.agitations.map(\.id)).count == store.agitations.count)
        #expect(Set(store.processes.map(\.id)).count == store.processes.count)
    }

    @Test func recipesPointAtRealDevelopersAndDilutions() {
        for r in store.bundledRecipes {
            let dev = store.developer(id: r.developer)
            #expect(dev != nil, "\(r.id): unknown developer")
            #expect(dev?.dilutions.contains(r.dilution) == true, "\(r.id): dilution not listed for \(r.developer)")
            if let a = r.agitation { #expect(store.agitation(id: a) != nil, "\(r.id): unknown agitation \(a)") }
        }
    }

    @Test func recipesAreSane() {
        for r in store.bundledRecipes {
            #expect(!r.times.isEmpty, "\(r.id): no times")
            #expect(Set(r.times.map(\.ei)).count == r.times.count, "\(r.id): EI listed twice")
            #expect(r.source != nil, "\(r.id): needs a source")
            #expect((10...45).contains(r.tempC), "\(r.id): temperature")
            #expect(r.iso > 0)
            for t in r.times {
                #expect(t.minutes > 0 && t.minutes < 180, "\(r.id) EI \(t.ei): \(t.minutes) min")
            }
        }
    }

    @Test func boxSpeedIsConsistentPerFilm() {
        for (film, rows) in Dictionary(grouping: store.bundledRecipes, by: \.filmID) {
            #expect(Set(rows.map(\.iso)).count == 1, "\(film): different box speeds")
        }
    }

    @Test func developersReferenceRealCurvesAndAgitation() {
        for d in store.bundledDevelopers {
            #expect(d.tempCurve == "none" || store.curve(id: d.tempCurve) != nil, "\(d.id): unknown curve \(d.tempCurve)")
            if let a = d.agitation { #expect(store.agitation(id: a) != nil, "\(d.id): unknown agitation \(a)") }
            #expect(!d.dilutions.isEmpty, "\(d.id): no dilutions")
        }
    }

    @Test func curvesCoverTheirRangeAndPassThroughReference() {
        for c in store.curves {
            let temps = c.points.map(\.tempC)
            #expect(temps.min() == c.minC && temps.max() == c.maxC, "\(c.id): points don't span min…max")
            #expect(close(c.factor(at: c.referenceC) ?? 0, 1, 1e-6), "\(c.id): factor at reference should be 1")
            // Warmer is always faster.
            let sorted = c.points.sorted { $0.tempC < $1.tempC }
            for (a, b) in zip(sorted, sorted.dropFirst()) {
                #expect(a.factor > b.factor, "\(c.id): factor must fall as temperature rises")
            }
        }
    }

    @Test func processesAreSane() {
        for p in store.processes {
            #expect(p.process != .bw)
            #expect(!p.steps.isEmpty)
            #expect(p.source != nil, "\(p.id): needs a source")
            for s in p.steps {
                #expect(s.minutes > 0, "\(p.id) \(s.name)")
                if let a = s.agitation { #expect(store.agitation(id: a) != nil, "\(p.id): unknown agitation \(a)") }
            }
            if let push = p.push {
                #expect(p.steps.contains { $0.name == push.step }, "\(p.id): push step \(push.step) missing")
            }
            if let reuse = p.reuse {
                #expect(p.steps.contains { $0.name == reuse.step }, "\(p.id): reuse step \(reuse.step) missing")
            }
        }
    }

    @Test func publishedTimesRiseWithEI() {
        for r in store.bundledRecipes {
            let sorted = r.times.sorted { $0.ei < $1.ei }
            for (a, b) in zip(sorted, sorted.dropFirst()) {
                #expect(a.minutes <= b.minutes, "\(r.id): EI \(b.ei) is shorter than EI \(a.ei)")
            }
        }
    }
}
