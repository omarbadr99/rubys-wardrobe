import UIKit

/// Finds the main colour of a cutout from its visible (non-transparent) pixels.
enum ColorAnalyzer {
    static func dominant(of image: UIImage) -> RGB {
        dominant(in: opaquePixels(of: image))
    }

    /// k-means with k = 3 over the pixels; the biggest cluster wins.
    static func dominant(in pixels: [RGB], k: Int = 3, iterations: Int = 8) -> RGB {
        guard !pixels.isEmpty else { return .neutral }
        let k = min(k, pixels.count)
        // Seed the centres spread across the pixels ordered by lightness.
        let sorted = pixels.sorted { $0.luminance < $1.luminance }
        var centres: [RGB] = []
        for j in 0..<k {
            let position: Int = (j * 2 + 1) * sorted.count / (2 * k)
            centres.append(sorted[min(sorted.count - 1, position)])
        }
        var assignment = [Int](repeating: 0, count: pixels.count)
        for _ in 0..<iterations {
            for (i, p) in pixels.enumerated() {
                var best = 0
                var bestD = Double.greatestFiniteMagnitude
                for (j, c) in centres.enumerated() {
                    let d = p.distance(to: c)
                    if d < bestD { bestD = d; best = j }
                }
                assignment[i] = best
            }
            for j in 0..<k {
                let members = pixels.enumerated().filter { assignment[$0.offset] == j }.map { $0.element }
                if !members.isEmpty { centres[j] = RGB.mean(members) }
            }
        }
        var counts = [Int](repeating: 0, count: k)
        for a in assignment { counts[a] += 1 }
        let winner = counts.enumerated().max { $0.element < $1.element }?.offset ?? 0
        return centres[winner]
    }

    /// Samples the image at 40×40 and keeps pixels that are mostly opaque.
    static func opaquePixels(of image: UIImage, side: Int = 40) -> [RGB] {
        guard let cgImage = image.cgImage else { return [] }
        var bytes = [UInt8](repeating: 0, count: side * side * 4)
        let drawn: Bool = bytes.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(
                data: raw.baseAddress,
                width: side,
                height: side,
                bitsPerComponent: 8,
                bytesPerRow: side * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else { return [] }
        var out: [RGB] = []
        out.reserveCapacity(side * side)
        for i in stride(from: 0, to: bytes.count, by: 4) {
            let a = Double(bytes[i + 3]) / 255
            guard a > 0.6 else { continue }
            out.append(RGB(
                r: Double(bytes[i]) / 255 / a,
                g: Double(bytes[i + 1]) / 255 / a,
                b: Double(bytes[i + 2]) / 255 / a
            ))
        }
        return out
    }
}
