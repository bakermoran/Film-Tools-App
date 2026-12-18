import Foundation

extension String {
    /// Text from the bundled developing JSON, translated through DevData.xcstrings (kept in sync by
    /// docs/dev-data/merge.py). Anything without an entry, like notes the user typed, shows as written.
    var devDataLocalized: String { Bundle.main.localizedString(forKey: self, value: self, table: "DevData") }
}

// MARK: - Data

enum DevProcess: String, Codable, CaseIterable, Identifiable {
    case bw, c41, e6
    var id: String { rawValue }

    var label: LocalizedStringResource {
        switch self {
        case .bw: "Black & White"
        case .c41: "C-41"
        case .e6: "E-6"
        }
    }
}

struct Developer: Codable, Identifiable, Hashable {
    var id: String
    var brand: String
    var name: String
    var process: DevProcess = .bw
    var dilutions: [String]
    /// A `TempCurve` id, or `none` when the maker publishes no time/temperature compensation.
    var tempCurve: String = "none"
    /// The default `AgitationPattern` id. A recipe can override it.
    var agitation: String?
    var notes: String?
    var source: URL?
    /// Not stored in JSON; set by `DevStore`.
    var isCustom = false

    var fullName: String { "\(brand) \(name)" }

    private enum CodingKeys: String, CodingKey {
        case id, brand, name, process, dilutions, tempCurve, agitation, notes, source
    }
}

struct DevTime: Codable, Hashable {
    var ei: Int
    var minutes: Double
    /// Some sheets (Foma) give a range. `minutes` is the short end, which gives lower contrast.
    var minutesMax: Double?
}

/// One film in one developer at one dilution and temperature, as published.
struct DevRecipe: Codable, Identifiable, Hashable {
    var brand: String
    var stock: String
    /// Box speed.
    var iso: Int
    var developer: String
    var dilution: String
    var tempC: Double
    var times: [DevTime]
    /// Overrides the developer's agitation pattern.
    var agitation: String?
    /// Overrides the developer's time/temperature curve, e.g. Ilford's chart for Ilford's own times in D-76.
    var tempCurve: String?
    /// Not manufacturer data (e.g. Rodinal stand development).
    var community: Bool?
    var source: URL?
    var page: String?
    var notes: String?
    /// Not stored in JSON; set by `DevStore`.
    var isCustom = false

    var filmID: String { "\(brand)|\(stock)" }
    var filmName: String { "\(brand) \(stock)" }
    /// The film, developer and dilution, shared by the rows at each temperature.
    var comboID: String { "\(filmID)|\(developer)|\(dilution)" }
    var id: String { "\(comboID)|\(tempC.formatted())" }
    var isCommunity: Bool { community == true }

    private enum CodingKeys: String, CodingKey {
        case brand, stock, iso, developer, dilution, tempC, times, agitation, tempCurve, community, source, page, notes
    }
}

struct TempCurve: Codable, Identifiable, Hashable {
    struct Point: Codable, Hashable {
        var tempC: Double
        var factor: Double
    }

    var id: String
    var referenceC: Double
    var minC: Double
    var maxC: Double
    var points: [Point]
    var source: URL?
    var page: String?

    /// Multiplier for the reference-temperature time, interpolated in log space. Nil outside `minC...maxC`.
    func factor(at tempC: Double) -> Double? {
        guard tempC >= minC - 1e-9, tempC <= maxC + 1e-9 else { return nil }
        let sorted = points.sorted { $0.tempC < $1.tempC }
        guard let first = sorted.first, let last = sorted.last,
              tempC >= first.tempC - 1e-9, tempC <= last.tempC + 1e-9
        else { return nil }
        if sorted.count == 1 { return first.factor }
        let upper = sorted.firstIndex { $0.tempC >= tempC } ?? sorted.count - 1
        let a = sorted[max(0, upper - 1)], b = sorted[max(1, upper)]
        return exp(Interpolate.linear(x0: a.tempC, y0: log(a.factor), x1: b.tempC, y1: log(b.factor), at: tempC))
    }
}

struct AgitationPattern: Codable, Identifiable, Hashable {
    var id: String
    /// Continuous agitation at the start of the step.
    var initialSeconds: Double?
    /// Agitate every this many seconds, measured from the start of the step.
    var intervalSeconds: Double?
    /// How long each agitation lasts. Sheets often give inversions instead, so this defaults to 5 s.
    var durationSeconds: Double?
    /// One agitation at the halfway point instead of intervals (stand development).
    var midpoint: Bool?
    /// Agitate for the whole step.
    var continuous: Bool?
    var label: String
    var source: URL?

    static let defaultDuration = 5.0

    struct Window: Hashable {
        var start: Double
        var end: Double
        func contains(_ t: Double) -> Bool { t >= start && t < end }
    }

    /// When to agitate during a step, in seconds from its start. Overlapping windows are merged.
    func windows(forStepOf seconds: Double) -> [Window] {
        guard seconds > 0 else { return [] }
        if continuous == true { return [Window(start: 0, end: seconds)] }
        var windows: [Window] = []
        if let initial = initialSeconds, initial > 0 { windows.append(Window(start: 0, end: min(initial, seconds))) }
        let duration = durationSeconds ?? Self.defaultDuration
        if midpoint == true {
            let mid = seconds / 2
            windows.append(Window(start: mid, end: min(mid + duration, seconds)))
        } else if let interval = intervalSeconds, interval > 0 {
            var t = interval
            while t < seconds - 0.5 {
                windows.append(Window(start: t, end: min(t + duration, seconds)))
                t += interval
            }
        }
        var merged: [Window] = []
        for w in windows.sorted(by: { $0.start < $1.start }) {
            if let last = merged.last, w.start <= last.end {
                merged[merged.count - 1].end = max(last.end, w.end)
            } else {
                merged.append(w)
            }
        }
        return merged
    }
}

/// A color process or kit: a fixed list of steps at fixed temperatures.
struct ColorProcess: Codable, Identifiable, Hashable {
    struct Step: Codable, Hashable {
        var name: String
        var tempC: Double?
        var minutes: Double
        var agitation: String?
    }

    struct Push: Codable, Hashable {
        struct Time: Codable, Hashable {
            var stops: Int
            var minutes: Double
        }
        var step: String
        var times: [Time]
        /// Films (`brand|stock`) the push times are published for, when the maker limits them.
        var appliesTo: [String]?
    }

    struct Reuse: Codable, Hashable {
        struct Row: Codable, Hashable {
            /// Rows already through the chemistry.
            var rolls: Int
            var minutes: Double
        }
        var step: String
        var percentPerRoll: Double?
        var freeRolls: Int?
        var table: [Row]?
        var maxRolls: Int?
    }

    var id: String
    var brand: String
    var name: String
    var process: DevProcess
    var steps: [Step]
    var push: Push?
    var reuse: Reuse?
    var source: URL?
    var page: String?
    /// Where the numbers came from, for whoever maintains the data. Not shown in the app.
    var notes: String?
    /// Advice for the person developing, shown under the process.
    var tips: [String]?

    var fullName: String { "\(brand) \(name)" }

    /// Every push/pull the process publishes, including normal.
    var pushChoices: [Int] { Array(Set([0] + (push?.times.map(\.stops) ?? []))).sorted() }

    var developerTemp: Double? {
        steps.first { $0.name == (push?.step ?? reuse?.step) }?.tempC ?? steps.first?.tempC
    }
}

// MARK: - Calculations

enum Interpolate {
    static func linear(x0: Double, y0: Double, x1: Double, y1: Double, at x: Double) -> Double {
        guard x1 != x0 else { return y1 }
        return y0 + (x - x0) * (y1 - y0) / (x1 - x0)
    }
}

/// How an EI's time was found in a recipe.
enum EIMatch: Int, Comparable {
    case published, interpolated, estimate
    static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
}

/// How the temperature was accounted for.
enum TempMatch: Equatable {
    case published
    /// Between two temperatures the recipe publishes times for.
    case interpolated
    /// Adjusted from the published temperature with a time/temperature curve.
    case compensated(fromC: Double)
}

struct DevResult: Equatable {
    var minutes: Double
    var eiMatch: EIMatch
    var tempMatch: TempMatch
    /// The row whose source backs the result.
    var recipe: DevRecipe
}

enum DevUnavailable: Error, Equatable {
    case noData
    /// No published time for this EI, and it's too far past the published ones to estimate.
    case noDataForEI(published: [Int])
    /// Outside the published temperatures and the curve (if any).
    case temperatureOutOfRange(minC: Double, maxC: Double)
}

enum Develop {
    /// How far past the published EIs an estimate is allowed.
    static let maxExtrapolationStops = 1.0

    static func stops(ei: Int, iso: Int) -> Double { log2(Double(ei) / Double(iso)) }

    /// Time for an EI from one row: published, interpolated in log(time) vs stops, or up to a stop past the ends.
    static func minutes(in times: [DevTime], ei: Int) -> (minutes: Double, match: EIMatch)? {
        let sorted = times.sorted { $0.ei < $1.ei }
        if let exact = sorted.first(where: { $0.ei == ei }) { return (exact.minutes, .published) }
        guard sorted.count >= 2, ei > 0 else { return nil }

        func point(_ t: DevTime) -> (x: Double, y: Double) { (log2(Double(t.ei)), log(t.minutes)) }
        let x = log2(Double(ei))

        let (a, b): (DevTime, DevTime)
        let match: EIMatch
        if ei < sorted[0].ei {
            guard point(sorted[0]).x - x <= maxExtrapolationStops + 1e-9 else { return nil }
            (a, b, match) = (sorted[0], sorted[1], .estimate)
        } else if ei > sorted[sorted.count - 1].ei {
            guard x - point(sorted[sorted.count - 1]).x <= maxExtrapolationStops + 1e-9 else { return nil }
            (a, b, match) = (sorted[sorted.count - 2], sorted[sorted.count - 1], .estimate)
        } else {
            let upper = sorted.firstIndex { $0.ei > ei }!
            (a, b, match) = (sorted[upper - 1], sorted[upper], .interpolated)
        }
        let pa = point(a), pb = point(b)
        return (exp(Interpolate.linear(x0: pa.x, y0: pa.y, x1: pb.x, y1: pb.y, at: x)), match)
    }

    /// Development time for a film/developer/dilution at an EI and temperature.
    /// `rows` are that combination's published rows, one per temperature.
    static func result(rows: [DevRecipe], ei: Int, tempC: Double, curve: TempCurve?) -> Result<DevResult, DevUnavailable> {
        guard !rows.isEmpty else { return .failure(.noData) }
        let usable = rows
            .compactMap { row in minutes(in: row.times, ei: ei).map { (row: row, minutes: $0.minutes, match: $0.match) } }
            .sorted { $0.row.tempC < $1.row.tempC }
        guard !usable.isEmpty else {
            let eis = Set(rows.flatMap { $0.times.map(\.ei) }).sorted()
            return .failure(.noDataForEI(published: eis))
        }

        if let exact = usable.first(where: { abs($0.row.tempC - tempC) < 0.05 }) {
            return .success(DevResult(minutes: exact.minutes, eiMatch: exact.match, tempMatch: .published, recipe: exact.row))
        }

        // The maker's time/temperature chart, from the nearest published temperature it covers.
        if let curve, let to = curve.factor(at: tempC),
           let nearest = usable.filter({ curve.factor(at: $0.row.tempC) != nil })
               .min(by: { abs($0.row.tempC - tempC) < abs($1.row.tempC - tempC) }),
           let from = curve.factor(at: nearest.row.tempC) {
            return .success(DevResult(minutes: nearest.minutes * to / from, eiMatch: nearest.match,
                                      tempMatch: .compensated(fromC: nearest.row.tempC), recipe: nearest.row))
        }

        // No chart (Kodak publishes times per temperature instead): interpolate between published temperatures.
        if let above = usable.firstIndex(where: { $0.row.tempC > tempC }), above > 0 {
            let lo = usable[above - 1], hi = usable[above]
            let y = Interpolate.linear(x0: lo.row.tempC, y0: log(lo.minutes), x1: hi.row.tempC, y1: log(hi.minutes), at: tempC)
            let nearest = abs(lo.row.tempC - tempC) <= abs(hi.row.tempC - tempC) ? lo : hi
            return .success(DevResult(minutes: exp(y), eiMatch: max(lo.match, hi.match),
                                      tempMatch: .interpolated, recipe: nearest.row))
        }

        let temps = usable.map(\.row.tempC)
        let minC = min(curve?.minC ?? .infinity, temps.min()!), maxC = max(curve?.maxC ?? -.infinity, temps.max()!)
        return .failure(.temperatureOutOfRange(minC: minC, maxC: maxC))
    }

    /// Applies a personal ±% adjustment.
    static func adjusted(_ minutes: Double, percent: Int) -> Double { minutes * (1 + Double(percent) / 100) }
}

enum KitUnavailable: Error, Equatable {
    case noPushData(stops: Int)
    case exhausted(maxRolls: Int)
}

extension ColorProcess {
    /// Minutes for the developer step after push/pull and chemistry reuse.
    func developerMinutes(pushStops: Int, rollsDeveloped: Int) -> Result<Double, KitUnavailable> {
        let stepName = push?.step ?? reuse?.step ?? steps.first?.name
        guard let base = steps.first(where: { $0.name == stepName })?.minutes else {
            return .failure(.noPushData(stops: pushStops))
        }
        var minutes = base
        if pushStops != 0 {
            guard let push, let time = push.times.first(where: { $0.stops == pushStops }) else {
                return .failure(.noPushData(stops: pushStops))
            }
            minutes = time.minutes
        }
        if let reuse, reuse.step == stepName {
            if let max = reuse.maxRolls, rollsDeveloped >= max { return .failure(.exhausted(maxRolls: max)) }
            minutes *= reuse.factor(rollsDeveloped: rollsDeveloped, baseMinutes: base)
        }
        return .success(minutes)
    }

    /// The full run, with the developer step adjusted.
    func timerSteps(pushStops: Int, rollsDeveloped: Int, agitation: (String?) -> AgitationPattern?) -> [TimerStep]? {
        guard case let .success(devMinutes) = developerMinutes(pushStops: pushStops, rollsDeveloped: rollsDeveloped)
        else { return nil }
        let adjusted = push?.step ?? reuse?.step ?? steps.first?.name
        return steps.map { step in
            TimerStep(name: step.name.devDataLocalized,
                      seconds: ((step.name == adjusted ? devMinutes : step.minutes) * 60).rounded(),
                      tempC: step.tempC,
                      agitation: agitation(step.agitation))
        }
    }
}

extension ColorProcess.Reuse {
    /// Multiplier for the developer time once `rollsDeveloped` rolls have been through the chemistry.
    func factor(rollsDeveloped: Int, baseMinutes: Double) -> Double {
        if let table, let first = table.min(by: { $0.rolls < $1.rolls }) {
            let row = table.filter { $0.rolls <= rollsDeveloped }.max { $0.rolls < $1.rolls } ?? first
            return row.minutes / first.minutes
        }
        if let percentPerRoll {
            let counted = max(0, rollsDeveloped - (freeRolls ?? 0))
            return 1 + percentPerRoll / 100 * Double(counted)
        }
        return 1
    }
}

// MARK: - Timer steps

/// One step of a development run, ready for the timer.
struct TimerStep: Codable, Hashable, Identifiable {
    var id = UUID()
    var name: String
    var seconds: Double
    var tempC: Double?
    var agitation: AgitationPattern?
}

/// The steps after the developer in a black-and-white run. Stored in `@AppStorage` as JSON.
struct PostDevSteps: Hashable {
    struct Step: Codable, Hashable, Identifiable {
        var id = UUID()
        var name: String
        var seconds: Double
    }

    var steps: [Step]

    static let standard = PostDevSteps(steps: [
        Step(name: String(localized: "Stop bath"), seconds: 60),
        Step(name: String(localized: "Fixer"), seconds: 5 * 60),
        Step(name: String(localized: "Wash"), seconds: 10 * 60),
        Step(name: String(localized: "Wetting agent"), seconds: 60),
    ])
}

extension PostDevSteps: RawRepresentable {
    init?(rawValue: String) {
        guard let data = rawValue.data(using: .utf8),
              let steps = try? JSONDecoder().decode([Step].self, from: data)
        else { return nil }
        self.steps = steps
    }

    var rawValue: String {
        (try? JSONEncoder.sorted.encode(steps)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
    }
}

/// Whole numbers by key, defaulting to 0: personal ±% adjustments per recipe, rolls per color kit.
/// Stored in `@AppStorage` as JSON.
struct KeyedInts: Hashable {
    var values: [String: Int] = [:]

    subscript(key: String) -> Int {
        get { values[key] ?? 0 }
        set { values[key] = newValue == 0 ? nil : newValue }
    }
}

extension KeyedInts: RawRepresentable {
    init?(rawValue: String) {
        guard let data = rawValue.data(using: .utf8),
              let values = try? JSONDecoder().decode([String: Int].self, from: data)
        else { return nil }
        self.values = values
    }

    var rawValue: String {
        (try? JSONEncoder.sorted.encode(values)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }
}

private extension JSONEncoder {
    /// Stable output, so equal values give equal `rawValue`s (which is what `==` compares for these).
    static var sorted: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return encoder
    }
}

// MARK: - Formatting

enum DevFormat {
    /// `7:30`.
    static func minutes(_ minutes: Double) -> String {
        ExposureFormat.clock(fromSeconds: (minutes * 60).rounded())
    }

    /// Accepts `7`, `7.5`, `7:30` (minutes, or minutes:seconds).
    static func parseMinutes(_ input: String) -> Double? {
        let text = input.filter { !$0.isWhitespace }.replacingOccurrences(of: ",", with: ".")
        if text.contains(":") {
            let parts = text.split(separator: ":", omittingEmptySubsequences: false)
            guard parts.count == 2, let m = Double(parts[0]), let s = Double(parts[1]), s < 60, m >= 0, s >= 0
            else { return nil }
            let value = m + s / 60
            return value > 0 ? value : nil
        }
        guard let value = Double(text), value > 0, value.isFinite else { return nil }
        return value
    }

    static func temperature(_ celsius: Double, unit: TempUnit) -> String {
        switch unit {
        case .celsius: celsius.formattedDecimal() + " °C"
        case .fahrenheit: unit.value(fromCelsius: celsius).formattedDecimal() + " °F"
        }
    }

    static func stops(_ stops: Int) -> String {
        switch stops {
        case 0: String(localized: "Normal")
        case 1...: String(localized: "Push +\(stops)")
        default: String(localized: "Pull \(stops)")
        }
    }

    static func eiStops(ei: Int, iso: Int) -> String {
        let s = Develop.stops(ei: ei, iso: iso)
        if abs(s) < 0.05 { return String(localized: "box speed") }
        let text = MeterFormat.thirds(s, signed: true)
        return abs(abs(s) - 1) < 0.05 ? String(localized: "\(text) stop") : String(localized: "\(text) stops")
    }
}

enum TempUnit: String, CaseIterable, Identifiable {
    case celsius = "C", fahrenheit = "F"
    var id: String { rawValue }

    static var preferred: TempUnit {
        Locale.current.measurementSystem == .us ? .fahrenheit : .celsius
    }

    var symbol: String { self == .celsius ? "°C" : "°F" }

    func value(fromCelsius c: Double) -> Double { self == .celsius ? c : c * 9 / 5 + 32 }
    func celsius(from value: Double) -> Double { self == .celsius ? value : (value - 32) * 5 / 9 }
}
