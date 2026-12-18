// EV = log2(N² / t) at ISO 100. Each doubling of ISO adds one EV.

import Foundation

enum MeterMode: String, CaseIterable, Identifiable {
    case spot
    case incident
    var id: String { rawValue }

    var label: LocalizedStringResource {
        switch self {
        case .spot: "Spot"
        case .incident: "Incident"
        }
    }
}

enum MeterPriority: String, CaseIterable, Identifiable {
    case aperture
    case shutter
    var id: String { rawValue }

    var label: LocalizedStringResource {
        switch self {
        case .aperture: "Aperture priority"
        case .shutter: "Shutter priority"
        }
    }
}

enum LightMeter {
    static func ev100(fNumber: Double, seconds: Double, iso: Double) -> Double {
        log2(fNumber * fNumber / seconds) - log2(iso / 100)
    }

    static func ev(_ ev100: Double, iso: Double) -> Double { ev100 + log2(iso / 100) }

    static func seconds(ev: Double, fNumber: Double) -> Double { fNumber * fNumber / pow(2, ev) }

    static func fNumber(ev: Double, seconds: Double) -> Double { (seconds * pow(2, ev)).squareRoot() }

    static let isoChoices = [
        25, 32, 40, 50, 64, 80, 100, 125, 160, 200, 250, 320, 400, 500, 640, 800, 1000, 1250, 1600, 2000,
        2500, 3200, 6400,
    ]

    static let pairApertures = Array(stride(from: 3, through: Aperture.smallestCommon, by: 3))
}

enum MeterFormat {
    static func thirds(_ value: Double, signed: Bool = false) -> String {
        let total = Int((value * 3).rounded())
        let sign = total < 0 ? "−" : (signed && total > 0 ? "+" : "")
        let whole = abs(total) / 3
        let fraction = ["", "⅓", "⅔"][abs(total) % 3]
        return sign + (whole == 0 && !fraction.isEmpty ? "" : String(whole)) + fraction
    }

    static func ev(_ value: Double) -> String { String(localized: "EV \(thirds(value))") }

    static func shutter(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else { return "—" }
        if seconds < 1 { return Shutter.label(Shutter.nearest(toSeconds: seconds)) }
        return ExposureFormat.string(fromSeconds: seconds)
    }

    /// Must round-trip through `ExposureFormat.parse`, including a `,` decimal separator.
    static func reciprocityInput(_ seconds: Double) -> String {
        // A filtered handoff can be a fraction of a second, which needs to stay a fraction.
        // Snap it to a shutter speed so a live reading shows 1/250, not 1/237.4.
        if seconds < 1 {
            let thirds = Shutter.nearest(toSeconds: seconds)
            return thirds > 0 ? Shutter.label(thirds) : "1/" + (1 / seconds).formattedDecimal()
        }
        // Round half up first; the formatter alone would round 1.25 to even (1.2).
        if seconds < 10 { return ((seconds * 10).rounded() / 10).formattedDecimal() }
        let total = Int(seconds.rounded())
        if total < 60 { return String(total) }
        let remainder = total % 60
        return "\(total / 60)m" + (remainder == 0 ? "" : (remainder < 10 ? "0" : "") + "\(remainder)s")
    }
}
