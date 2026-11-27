import Foundation
import SwiftData

/// One piece in her wardrobe, owned or on the wishlist.
///
/// Every stored property has a default and nothing is marked unique, so the
/// model can be synced with iCloud later without a migration.
@Model
final class Item {
    var uid: UUID = UUID()
    var categoryRaw: String = Category.top.rawValue
    var isWishlist: Bool = false
    var imageFile: String = ""
    var thumbFile: String = ""
    var colorR: Double = 0.5
    var colorG: Double = 0.5
    var colorB: Double = 0.5
    var brand: String = ""
    /// The detailed category she sees ("Jeans"); empty for older pieces.
    var categoryName: String = ""
    /// No longer edited (pieces only have a brand). Kept so existing data loads.
    var name: String = ""
    var createdAt: Date = Date()
    var timesWorn: Int = 0
    var lastWorn: Date? = nil

    init(uid: UUID = UUID(), category: Category, isWishlist: Bool, imageFile: String, thumbFile: String, color: RGB) {
        self.uid = uid
        self.categoryRaw = category.rawValue
        self.isWishlist = isWishlist
        self.imageFile = imageFile
        self.thumbFile = thumbFile
        self.colorR = color.r
        self.colorG = color.g
        self.colorB = color.b
        self.createdAt = Date()
    }

    var category: Category {
        get { Category(rawValue: categoryRaw) ?? .top }
        set { categoryRaw = newValue.rawValue }
    }

    var rgb: RGB {
        get { RGB(r: colorR, g: colorG, b: colorB) }
        set { colorR = newValue.r; colorG = newValue.g; colorB = newValue.b }
    }

    /// True when the search text matches the brand or category.
    func matches(_ query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return true }
        return brand.lowercased().contains(q)
            || categoryDisplay.lowercased().contains(q)
    }
}
