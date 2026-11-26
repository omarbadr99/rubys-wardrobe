import Foundation

/// One colour on the slider: the average colour of a group of her pieces.
struct PaletteStop: Identifiable, Equatable {
    let id: String
    let color: RGB
    let members: Set<UUID>
}

/// Builds the colour slider from the pieces currently in view, so the strip
/// only ever shows colours she actually owns. Ordered dark to light.
enum PaletteBuilder {
    static func build(from colors: [(UUID, RGB)]) -> [PaletteStop] {
        var groups: [String: [(UUID, RGB)]] = [:]
        for entry in colors {
            groups[bucket(for: entry.1), default: []].append(entry)
        }
        return groups
            .map { key, entries in
                PaletteStop(id: key, color: RGB.mean(entries.map { $0.1 }), members: Set(entries.map { $0.0 }))
            }
            .sorted { $0.color.luminance < $1.color.luminance }
    }

    /// Neutrals are grouped by lightness; colours by hue family and lightness.
    static func bucket(for color: RGB) -> String {
        let (h, s, b) = color.hsb
        if s < 0.18 || b < 0.14 {
            switch b {
            case ..<0.22: return "n0-black"
            case ..<0.45: return "n1-charcoal"
            case ..<0.7: return "n2-grey"
            case ..<0.88: return "n3-stone"
            default: return "n4-white"
            }
        }
        let family = Int((h * 12).rounded()) % 12
        let tone = b < 0.5 ? "dark" : "light"
        return "h\(family)-\(tone)"
    }

    /// Order used when sorting the closet by colour: neutrals first, dark to
    /// light, then colours around the hue wheel, dark to light within a hue.
    static func colourOrder(_ a: RGB, _ b: RGB) -> Bool {
        let ka = sortKey(a), kb = sortKey(b)
        if ka.0 != kb.0 { return ka.0 < kb.0 }
        if ka.1 != kb.1 { return ka.1 < kb.1 }
        return ka.2 < kb.2
    }

    private static func sortKey(_ c: RGB) -> (Int, Int, Double) {
        let key = bucket(for: c)
        if key.hasPrefix("n") { return (0, 0, c.luminance) }
        let family = Int((c.hsb.h * 12).rounded()) % 12
        return (1, family, c.luminance)
    }

    /// The stop nearest to a slider position between 0 and 1.
    static func stop(at position: Double, in stops: [PaletteStop]) -> PaletteStop? {
        guard !stops.isEmpty else { return nil }
        let clamped = min(1, max(0, position))
        let index = Int((clamped * Double(stops.count - 1)).rounded())
        return stops[index]
    }
}
