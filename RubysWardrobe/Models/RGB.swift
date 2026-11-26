import SwiftUI

/// A colour stored as three 0...1 channels. Kept as plain numbers so it is easy
/// to persist, compare and test.
struct RGB: Equatable, Hashable, Codable {
    var r: Double
    var g: Double
    var b: Double

    static let neutral = RGB(r: 0.5, g: 0.5, b: 0.5)

    var color: Color { Color(red: r, green: g, blue: b) }

    /// Hue (0...1), saturation (0...1) and brightness (0...1).
    var hsb: (h: Double, s: Double, b: Double) {
        let maxV = max(r, g, b)
        let minV = min(r, g, b)
        let delta = maxV - minV
        var h = 0.0
        if delta > 0 {
            if maxV == r {
                h = (g - b) / delta
                if h < 0 { h += 6 }
            } else if maxV == g {
                h = (b - r) / delta + 2
            } else {
                h = (r - g) / delta + 4
            }
            h /= 6
        }
        let s = maxV == 0 ? 0 : delta / maxV
        return (h, s, maxV)
    }

    /// Perceived lightness, used to order colours from dark to light.
    var luminance: Double { 0.2126 * r + 0.7152 * g + 0.0722 * b }

    func distance(to other: RGB) -> Double {
        let dr = r - other.r, dg = g - other.g, db = b - other.b
        return (dr * dr + dg * dg + db * db).squareRoot()
    }

    static func mean(_ colors: [RGB]) -> RGB {
        guard !colors.isEmpty else { return .neutral }
        let n = Double(colors.count)
        return RGB(
            r: colors.reduce(0) { $0 + $1.r } / n,
            g: colors.reduce(0) { $0 + $1.g } / n,
            b: colors.reduce(0) { $0 + $1.b } / n
        )
    }
}
