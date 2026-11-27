import UIKit
import Vision

/// Makes a first guess at the category with Vision's on-device classifier.
/// She can always change it in Add details or Edit.
enum CategoryGuesser {
    static func guess(_ image: UIImage) -> CategoryDef {
        var labels: [String] = []
        if let cgImage = image.cgImage {
            let request = VNClassifyImageRequest()
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            if (try? handler.perform([request])) != nil, let results = request.results {
                labels = results
                    .filter { $0.confidence > 0.05 }
                    .sorted { $0.confidence > $1.confidence }
                    .map { $0.identifier }
            }
        }
        return category(for: labels) ?? category(forAspect: contentAspect(of: image))
    }

    /// Takes classifier labels, most confident first, and returns the first
    /// that maps to a category.
    static func category(for labels: [String]) -> CategoryDef? {
        for label in labels {
            let l = label.lowercased()
            for (name, words) in keywords where words.contains(where: { l.contains($0) }) {
                return Categories.named(name)
            }
        }
        return nil
    }

    /// When the classifier has no idea, the shape of the cutout is a good
    /// hint: trousers and jeans are tall and narrow, shoes are wide and low.
    static func category(forAspect heightOverWidth: Double) -> CategoryDef {
        if heightOverWidth >= 1.45 { return Categories.named("Trousers")! }
        if heightOverWidth <= 0.7 { return Categories.named("Shoes")! }
        return Categories.named("Tops")!
    }

    /// Height ÷ width of the visible (non-transparent) part of the cutout.
    static func contentAspect(of image: UIImage, side: Int = 64) -> Double {
        guard let cgImage = image.cgImage else { return 1 }
        var bytes = [UInt8](repeating: 0, count: side * side * 4)
        let drawn: Bool = bytes.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(
                data: raw.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else { return 1 }
        var minX = side, maxX = -1, minY = side, maxY = -1
        for y in 0..<side {
            for x in 0..<side where bytes[(y * side + x) * 4 + 3] > 128 {
                minX = min(minX, x); maxX = max(maxX, x)
                minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxX >= minX, maxY >= minY else { return 1 }
        let width = Double(maxX - minX + 1), height = Double(maxY - minY + 1)
        return height / width
    }

    // Order matters: specific words before general ones
    // ("sweatshirt" before "shirt", "t-shirt" before "shirt", "jumpsuit" before "suit").
    private static let keywords: [(String, [String])] = [
        ("Shoes", ["shoe", "footwear", "boot", "sneaker", "sandal", "heel", "loafer", "slipper", "clog"]),
        ("Bags", ["bag", "purse", "tote", "backpack", "clutch", "luggage", "wallet"]),
        ("Jumpsuits", ["jumpsuit", "playsuit", "romper"]),
        ("Dresses", ["dress", "gown"]),
        ("Swimwear", ["swim", "bikini"]),
        ("Jeans", ["jean", "denim"]),
        ("Skirts", ["skirt"]),
        ("Shorts", ["short"]),
        ("Trousers", ["trouser", "pant", "legging", "jogger", "chino", "slacks"]),
        ("Blazers", ["blazer", "suit"]),
        ("Jackets & coats", ["coat", "jacket", "parka", "raincoat", "trench", "vest", "gilet"]),
        ("Accessories", ["sunglass", "eyeglass", "glasses", "hat", "cap", "scarf", "belt", "jewel", "necklace", "earring", "bracelet", "watch", "glove"]),
        ("Sweatshirts & hoodies", ["sweatshirt", "hoodie", "hooded"]),
        ("T-shirts & tanks", ["t-shirt", "t_shirt", "tshirt", "tank", "tee", "camisole"]),
        ("Knitwear", ["sweater", "cardigan", "knit", "jumper", "pullover"]),
        ("Shirts & blouses", ["shirt", "blouse"]),
        ("Tops", ["top", "jersey"]),
    ]
}
