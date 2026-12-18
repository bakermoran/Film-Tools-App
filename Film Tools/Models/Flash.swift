// Guide number math for manual flash: GN = distance × f-number.

import Foundation

enum DistanceUnit: String, CaseIterable, Identifiable {
    case meters = "m"
    case feet = "ft"

    var id: String { rawValue }

    /// The unit from the device's region settings. Only the US system maps to feet.
    static var preferred: DistanceUnit {
        Locale.current.measurementSystem == .us ? .feet : .meters
    }
}

/// Flash power counted in thirds of a stop below full, so 0 is 1/1 and -6 is 1/4.
enum FlashPower {
    static func label(_ thirds: Int) -> String {
        let full = Int((Double(thirds) / 3).rounded(.down))
        let extra = thirds - full * 3
        let base = full >= 0 ? "1/1" : "1/\(1 << -full)"
        return base + ["", " +⅓", " +⅔"][extra]
    }

    static func levels(lowest: Int, thirdSteps: Bool) -> [Int] {
        Array(stride(from: 0, through: lowest, by: thirdSteps ? -1 : -3))
    }

    static let lowestChoices = [-12, -15, -18, -21, -24]
}

enum PowerResult: Equatable {
    /// `offBy` is how far the setting is from the exact answer, in stops. Positive means brighter.
    case setting(thirds: Int, offBy: Double)
    case beyondFull(stops: Double)
    case belowLowest(stops: Double)
}

struct FlashSetup: Equatable {
    /// Full-power guide number at `ratedISO`, in the same unit as distances.
    var guideNumber: Double
    var ratedISO: Double = 100
    var lowestThirds: Int = -21
    var thirdSteps: Bool = true

    func guideNumber(iso: Double, powerStops: Double = 0) -> Double {
        guideNumber * (iso / ratedISO).squareRoot() * pow(2, powerStops / 2)
    }

    func guideNumber(iso: Double, powerThirds: Int) -> Double {
        guideNumber(iso: iso, powerStops: Double(powerThirds) / 3)
    }

    func distance(iso: Double, powerThirds: Int, fNumber: Double) -> Double {
        guideNumber(iso: iso, powerThirds: powerThirds) / fNumber
    }

    func fNumber(iso: Double, powerThirds: Int, distance: Double) -> Double {
        guideNumber(iso: iso, powerThirds: powerThirds) / distance
    }

    /// Exact power in stops below full (0 = full) to light a subject at `distance`.
    func exactPower(iso: Double, fNumber: Double, distance: Double, exposure: Double = 0) -> Double {
        let needed = distance * fNumber * pow(2, exposure / 2)
        return 2 * log2(needed / guideNumber(iso: iso))
    }

    func power(iso: Double, fNumber: Double, distance: Double, exposure: Double = 0) -> PowerResult {
        let exact = exactPower(iso: iso, fNumber: fNumber, distance: distance, exposure: exposure)
        let step = thirdSteps ? 1 : 3
        let thirds = Int((exact * 3 / Double(step)).rounded()) * step
        if thirds > 0 { return .beyondFull(stops: exact) }
        if thirds < lowestThirds { return .belowLowest(stops: Double(lowestThirds) / 3 - exact) }
        return .setting(thirds: thirds, offBy: Double(thirds) / 3 - exact)
    }

    func reach(iso: Double, fNumber: Double, exposure: Double = 0) -> (near: Double, far: Double) {
        let scale = fNumber * pow(2, exposure / 2)
        return (guideNumber(iso: iso, powerThirds: lowestThirds) / scale, guideNumber(iso: iso) / scale)
    }
}

enum FillLevel: Int, CaseIterable, Identifiable {
    case balanced = 0
    case strong = -3
    case natural = -5
    case subtle = -6

    var id: Int { rawValue }
    var stops: Double { Double(rawValue) / 3 }

    var label: String {
        switch self {
        case .balanced: "0"
        case .strong: "−1"
        case .natural: "−1⅔"
        case .subtle: "−2"
        }
    }

    var explanation: LocalizedStringResource {
        switch self {
        case .balanced: "Flash matches the daylight. This suits backlit subjects and subjects in shade against a sunlit background."
        case .strong: "Strong fill. Shadows on the subject are one stop darker than the highlights."
        case .natural: "Natural fill. The shadows open up without the photo looking flashed."
        case .subtle: "Subtle fill. The shadows lift slightly."
        }
    }
}

struct AmbientExposure: Equatable {
    var apertureThirds: Int
    var shutterDenominator: Int

    var shutterLabel: String { "1/\(shutterDenominator)" }
}

/// Sunny 16 lighting conditions. Each aperture is correct at a shutter of 1/ISO.
struct DaylightCondition: Identifiable {
    let name: LocalizedStringResource
    let symbol: String
    let sunny16Thirds: Int

    var id: String { symbol }

    static let all = [
        DaylightCondition(name: "Bright sun", symbol: "sun.max", sunny16Thirds: 24),
        DaylightCondition(name: "Hazy sun", symbol: "sun.haze", sunny16Thirds: 21),
        DaylightCondition(name: "Cloudy", symbol: "cloud.sun", sunny16Thirds: 18),
        DaylightCondition(name: "Overcast", symbol: "cloud", sunny16Thirds: 15),
        DaylightCondition(name: "Open shade", symbol: "beach.umbrella", sunny16Thirds: 12),
    ]

    static let syncSpeeds = [30, 50, 60, 90, 125, 200, 250, 500]

    /// Shoots at the sync speed for the widest aperture (least flash power), slowing the shutter
    /// rather than opening wider than f/2.8.
    func exposure(iso: Double, syncDenominator: Int) -> AmbientExposure {
        Self.exposure(sunny16Thirds: sunny16Thirds, iso: iso, syncDenominator: syncDenominator)
    }

    static func exposure(sunny16Thirds: Int, iso: Double, syncDenominator: Int) -> AmbientExposure {
        func aperture(_ denominator: Int) -> Int {
            sunny16Thirds + Int((3 * log2(iso / Double(denominator))).rounded())
        }
        var result = AmbientExposure(apertureThirds: aperture(syncDenominator), shutterDenominator: syncDenominator)
        for slower in [250, 125, 60, 30] where slower < syncDenominator && result.apertureThirds < 9 {
            result = AmbientExposure(apertureThirds: aperture(slower), shutterDenominator: slower)
        }
        return result
    }
}

enum FlashFormat {
    static func number(_ value: Double) -> String {
        guard value.isFinite else { return "—" }
        return value.formattedDecimal(value < 10 ? 1...1 : 0...0)
    }

    static func distance(_ value: Double, _ unit: DistanceUnit) -> String {
        "\(number(value)) \(unit.rawValue)"
    }

    static func parse(_ input: String) -> Double? {
        let text = input.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(text), value.isFinite, value > 0 else { return nil }
        return value
    }
}
