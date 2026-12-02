// A filter that passes 1/2ⁿ of the light needs n more stops. Factors add in stops, so a stack's
// total is the sum. The meter (or the metered time you type) is taken without filters, and the
// filtered time is what goes through reciprocity correction.

import Foundation

enum FilterGroup: String, CaseIterable, Identifiable {
    case neutralDensity, blackAndWhite, color, other
    var id: String { rawValue }

    var label: LocalizedStringResource {
        switch self {
        case .neutralDensity: "Neutral density"
        case .blackAndWhite: "Black & white contrast"
        case .color: "Color correction"
        case .other: "Other"
        }
    }
}

struct LensFilter: Identifiable {
    let id: String
    let name: LocalizedStringResource
    let group: FilterGroup
    /// In thirds of a stop.
    let thirds: Int

    var stops: Double { Double(thirds) / 3 }

    /// Typical factors. B&W and color filter factors vary by maker, film and light.
    static let all: [LensFilter] = [
        LensFilter(id: "nd2", name: "ND2 (0.3)", group: .neutralDensity, thirds: 3),
        LensFilter(id: "nd4", name: "ND4 (0.6)", group: .neutralDensity, thirds: 6),
        LensFilter(id: "nd8", name: "ND8 (0.9)", group: .neutralDensity, thirds: 9),
        LensFilter(id: "nd64", name: "ND64 (1.8)", group: .neutralDensity, thirds: 18),
        LensFilter(id: "nd1000", name: "ND1000 (3.0)", group: .neutralDensity, thirds: 30),
        LensFilter(id: "nd32000", name: "ND32000 (4.5)", group: .neutralDensity, thirds: 45),
        LensFilter(id: "yellow8", name: "Yellow #8", group: .blackAndWhite, thirds: 3),
        LensFilter(id: "yellow15", name: "Deep yellow #15", group: .blackAndWhite, thirds: 4),
        LensFilter(id: "yellowgreen11", name: "Yellow-green #11", group: .blackAndWhite, thirds: 6),
        LensFilter(id: "orange21", name: "Orange #21", group: .blackAndWhite, thirds: 6),
        LensFilter(id: "red25", name: "Red #25", group: .blackAndWhite, thirds: 9),
        LensFilter(id: "red29", name: "Deep red #29", group: .blackAndWhite, thirds: 13),
        LensFilter(id: "green58", name: "Green #58", group: .blackAndWhite, thirds: 8),
        LensFilter(id: "cc80a", name: "80A (daylight film, tungsten light)", group: .color, thirds: 6),
        LensFilter(id: "cc85b", name: "85B (tungsten film, daylight)", group: .color, thirds: 2),
        LensFilter(id: "cc81a", name: "81A (warming)", group: .color, thirds: 1),
        LensFilter(id: "polarizer", name: "Polarizer", group: .other, thirds: 5),
    ]

    static func filter(id: String) -> LensFilter? { all.first { $0.id == id } }
}

/// The filters on the lens, shared by the Meter and Reciprocity tabs.
struct FilterStack: Equatable {
    var ids: [String] = []
    /// Anything not in the list, like a variable ND or bellows extension, in thirds of a stop.
    var extraThirds = 0

    var filters: [LensFilter] { ids.compactMap(LensFilter.filter(id:)) }
    var stops: Double { Double(filters.map(\.thirds).reduce(extraThirds, +)) / 3 }
    var isEmpty: Bool { filters.isEmpty && extraThirds == 0 }

    func contains(_ filter: LensFilter) -> Bool { ids.contains(filter.id) }

    mutating func toggle(_ filter: LensFilter) {
        if let index = ids.firstIndex(of: filter.id) {
            ids.remove(at: index)
        } else {
            ids.append(filter.id)
        }
    }

    /// The exposure through the filters for an unfiltered metered time.
    func exposure(forMetered seconds: Double) -> Double { seconds * pow(2, stops) }

    /// e.g. "ND1000 + Polarizer". Nil when empty.
    var summary: String? {
        var names = filters.map { String(localized: $0.name) }
        if extraThirds != 0 {
            names.append(String(localized: "Extra \(MeterFormat.thirds(Double(extraThirds) / 3, signed: true))"))
        }
        return names.isEmpty ? nil : names.formatted(.list(type: .and, width: .narrow))
    }

    static func stopsLabel(_ stops: Double) -> String {
        let text = MeterFormat.thirds(stops, signed: true)
        return abs(stops) == 1 ? String(localized: "\(text) stop") : String(localized: "\(text) stops")
    }
}

// Stored in `@AppStorage` as "nd1000,polarizer;2".
extension FilterStack: RawRepresentable {
    init?(rawValue: String) {
        let parts = rawValue.split(separator: ";", omittingEmptySubsequences: false)
        ids = parts.first.map { $0.split(separator: ",").map(String.init) } ?? []
        extraThirds = parts.count > 1 ? Int(parts[1]) ?? 0 : 0
    }

    var rawValue: String { ids.joined(separator: ",") + ";" + String(extraThirds) }
}
