import Foundation

enum ExposureFormat {
    /// Returns seconds. Accepts `30`, `0.5`, `1/4`, `30s`, `2m`, `2m30s`, `1h5m`, `1:30`, `1:02:30`.
    static func parse(_ input: String) -> Double? {
        let text = input.lowercased()
            .filter { !$0.isWhitespace }
            .replacingOccurrences(of: ",", with: ".")
        guard !text.isEmpty else { return nil }

        let seconds: Double?
        if text.contains("/") {
            seconds = parseFraction(text.hasSuffix("s") ? String(text.dropLast()) : text)
        } else if text.contains(":") {
            seconds = parseClock(text)
        } else if text.contains(where: { "hms".contains($0) }) {
            seconds = parseUnits(text)
        } else {
            seconds = Double(text)
        }

        guard let seconds, seconds.isFinite, seconds > 0 else { return nil }
        return seconds
    }

    private static func parseFraction(_ text: String) -> Double? {
        let parts = text.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2, let n = Double(parts[0]), let d = Double(parts[1]), d != 0
        else { return nil }
        return n / d
    }

    private static func parseClock(_ text: String) -> Double? {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false).map { Double($0) }
        guard (2...3).contains(parts.count), parts.allSatisfy({ $0 != nil }) else { return nil }
        return parts.reduce(0) { $0 * 60 + $1! }
    }

    private static func parseUnits(_ text: String) -> Double? {
        var total = 0.0
        var number = ""
        var seenUnits = Set<Character>()
        for ch in text {
            if ch.isNumber || ch == "." {
                number.append(ch)
            } else if let multiplier = ["h": 3600.0, "m": 60, "s": 1][ch] {
                guard let value = Double(number), !seenUnits.contains(ch) else { return nil }
                seenUnits.insert(ch)
                total += value * multiplier
                number = ""
            } else {
                return nil
            }
        }
        // A trailing bare number is seconds, so `2m30` means 2m30s.
        if !number.isEmpty {
            guard let value = Double(number), !seenUnits.contains("s") else { return nil }
            total += value
        }
        return total
    }

    static func string(fromSeconds seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else { return "—" }

        if seconds < 1 {
            let denominator = (1 / seconds).rounded()
            // Show as a shutter fraction when it is one (within 2%).
            if denominator >= 2, abs(1 / denominator - seconds) / seconds < 0.02 {
                return "1/\(Int(denominator)) s"
            }
            return seconds.formattedDecimal(1...1) + " s"
        }
        if seconds < 10 { return seconds.formattedDecimal() + " s" }

        let total = Int(seconds.rounded())
        if total < 60 { return "\(total) s" }
        return Duration.seconds(total)
            .formatted(.units(allowed: [.hours, .minutes, .seconds], width: .narrow))
    }

    static func clock(fromSeconds seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded(.up)))
        return Duration.seconds(total)
            .formatted(.time(pattern: total >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }

    static func stops(_ stops: Double) -> String {
        let rounded = roundedStops(abs(stops))
        let text = rounded.formattedDecimal()
        return rounded == 1 ? String(localized: "\(text) stop") : String(localized: "\(text) stops")
    }

    static func extraStops(_ stops: Double) -> String {
        let rounded = roundedStops(stops)
        if rounded <= 0 { return String(localized: "no change") }
        let text = rounded.formattedDecimal()
        return rounded == 1 ? String(localized: "+\(text) stop") : String(localized: "+\(text) stops")
    }

    private static func roundedStops(_ stops: Double) -> Double { (stops * 10).rounded() / 10 }
}

extension Double {
    func formattedDecimal(_ fractionDigits: ClosedRange<Int> = 0...1) -> String {
        formatted(.number.precision(.fractionLength(fractionDigits)).grouping(.never))
    }
}
