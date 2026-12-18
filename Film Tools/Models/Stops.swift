import Foundation

/// Apertures counted in thirds of a stop from f/1, so 18 is f/8 and 24 is f/16.
enum Aperture {
    private static let nominal: [Double] = [
        1, 1.1, 1.2, 1.4, 1.6, 1.8, 2, 2.2, 2.5, 2.8, 3.2, 3.5, 4, 4.5, 5, 5.6, 6.3, 7.1,
        8, 9, 10, 11, 13, 14, 16, 18, 20, 22, 25, 29, 32, 36, 40, 45, 51, 57, 64,
    ]

    static let widest = 3 // f/1.4
    static let narrowest = 33 // f/45
    static let choices = Array(widest...narrowest)
    static let smallestCommon = 27 // f/22

    static func fNumber(_ thirds: Int) -> Double { pow(2, Double(thirds) / 6) }

    static func nearest(to fNumber: Double) -> Int { Int((6 * log2(fNumber)).rounded()) }

    static func label(_ thirds: Int) -> String {
        let value = nominal.indices.contains(thirds) ? nominal[thirds] : (fNumber(thirds) * 10).rounded() / 10
        return "f/" + value.formattedDecimal()
    }
}

/// Shutter speeds counted in thirds of a stop from 1 s. Positive is faster, so 3 is 1/2 and 21 is 1/125.
enum Shutter {
    private static let fast: [Double] = [
        1, 1.3, 1.6, 2, 2.5, 3, 4, 5, 6, 8, 10, 13, 15, 20, 25, 30, 40, 50, 60, 80, 100, 125, 160, 200,
        250, 320, 400, 500, 640, 800, 1000, 1250, 1600, 2000, 2500, 3200, 4000, 5000, 6400, 8000,
    ]
    private static let slow: [Double] = [1, 1.3, 1.6, 2, 2.5, 3, 4, 5, 6, 8, 10, 13, 15, 20, 25, 30]

    static let slowest = -15 // 30 s
    static let fastest = 39 // 1/8000
    static let choices = Array(slowest...fastest)

    static func seconds(_ thirds: Int) -> Double { pow(2, -Double(thirds) / 3) }

    static func nearest(toSeconds seconds: Double) -> Int { Int((-3 * log2(seconds)).rounded()) }

    static func label(_ thirds: Int) -> String {
        if thirds > 0 {
            let denominator = fast.indices.contains(thirds) ? fast[thirds] : (1 / seconds(thirds)).rounded()
            return "1/" + denominator.formattedDecimal()
        }
        let value = slow.indices.contains(-thirds) ? slow[-thirds] : seconds(thirds).rounded()
        return value.formattedDecimal() + " s"
    }
}
