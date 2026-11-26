import UIKit
import Vision

/// Makes a first guess at the category with Vision's on-device classifier.
/// She can always change it in Add details or Edit.
enum CategoryGuesser {
    static func guess(_ image: UIImage) -> Category {
        guard let cgImage = image.cgImage else { return .top }
        let request = VNClassifyImageRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        guard (try? handler.perform([request])) != nil, let results = request.results else { return .top }
        let labels = results
            .filter { $0.confidence > 0.05 }
            .sorted { $0.confidence > $1.confidence }
            .map { $0.identifier }
        return category(for: labels) ?? .top
    }

    /// Takes classifier labels, most confident first, and returns the first
    /// that maps to a category.
    static func category(for labels: [String]) -> Category? {
        for label in labels {
            let l = label.lowercased()
            for (category, words) in keywords where words.contains(where: { l.contains($0) }) {
                return category
            }
        }
        return nil
    }

    // Order matters: "jumpsuit" before "suit", "handbag" before "hand".
    private static let keywords: [(Category, [String])] = [
        (.shoes, ["shoe", "footwear", "boot", "sneaker", "sandal", "heel", "loafer", "slipper", "clog"]),
        (.bag, ["bag", "purse", "tote", "backpack", "clutch", "luggage", "wallet"]),
        (.dress, ["dress", "gown", "jumpsuit"]),
        (.bottom, ["jean", "denim", "trouser", "pant", "short", "skirt", "legging"]),
        (.outerwear, ["coat", "jacket", "blazer", "parka", "raincoat", "trench", "vest", "suit"]),
        (.accessory, ["sunglass", "eyeglass", "glasses", "hat", "cap", "scarf", "belt", "jewel", "necklace", "earring", "bracelet", "watch", "glove"]),
        (.top, ["shirt", "sweater", "blouse", "sweatshirt", "tank", "top", "cardigan", "knit", "jersey", "hoodie"]),
    ]
}
