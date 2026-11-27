import Foundation
import SwiftData

/// A category she sees (like "Jeans"), and the kind it belongs to (like a
/// bottom). The kind decides where a piece lands on the canvas and what it
/// can be swapped or shuffled with.
struct CategoryDef: Identifiable, Hashable {
    let name: String
    let kind: Category
    var id: String { name }
}

/// A category she made herself.
@Model
final class CustomCategory {
    var uid: UUID = UUID()
    var name: String = ""
    var kindRaw: String = Category.top.rawValue
    var createdAt: Date = Date()

    init(name: String, kind: Category) {
        self.uid = UUID()
        self.name = name
        self.kindRaw = kind.rawValue
        self.createdAt = Date()
    }

    var kind: Category { Category(rawValue: kindRaw) ?? .top }
    var def: CategoryDef { CategoryDef(name: name, kind: kind) }
}

enum Categories {
    /// Built-in categories, in the order the closet tabs show them.
    static let builtIn: [CategoryDef] = [
        CategoryDef(name: "T-shirts & tanks", kind: .top),
        CategoryDef(name: "Shirts & blouses", kind: .top),
        CategoryDef(name: "Tops", kind: .top),
        CategoryDef(name: "Knitwear", kind: .top),
        CategoryDef(name: "Sweatshirts & hoodies", kind: .top),
        CategoryDef(name: "Trousers", kind: .bottom),
        CategoryDef(name: "Jeans", kind: .bottom),
        CategoryDef(name: "Shorts", kind: .bottom),
        CategoryDef(name: "Skirts", kind: .bottom),
        CategoryDef(name: "Dresses", kind: .dress),
        CategoryDef(name: "Jumpsuits", kind: .dress),
        CategoryDef(name: "Jackets & coats", kind: .outerwear),
        CategoryDef(name: "Blazers", kind: .outerwear),
        CategoryDef(name: "Shoes", kind: .shoes),
        CategoryDef(name: "Bags", kind: .bag),
        CategoryDef(name: "Accessories", kind: .accessory),
        CategoryDef(name: "Swimwear", kind: .dress),
        CategoryDef(name: "Sportswear", kind: .top),
    ]

    /// Used for pieces saved before detailed categories existed.
    static func defaultName(for kind: Category) -> String {
        switch kind {
        case .top: return "Tops"
        case .bottom: return "Trousers"
        case .dress: return "Dresses"
        case .outerwear: return "Jackets & coats"
        case .shoes: return "Shoes"
        case .bag: return "Bags"
        case .accessory: return "Accessories"
        }
    }

    static func named(_ name: String) -> CategoryDef? {
        builtIn.first { $0.name == name }
    }

    /// Built-ins first, then hers, oldest first.
    static func all(custom: [CustomCategory]) -> [CategoryDef] {
        let builtInNames = Set(builtIn.map(\.name))
        let mine = custom
            .sorted { $0.createdAt < $1.createdAt }
            .map(\.def)
            .filter { !builtInNames.contains($0.name) }
        return builtIn + mine
    }
}

extension Item {
    /// The category she sees.
    var categoryDisplay: String {
        categoryName.isEmpty ? Categories.defaultName(for: category) : categoryName
    }

    var categoryDef: CategoryDef { CategoryDef(name: categoryDisplay, kind: category) }

    func setCategory(_ def: CategoryDef) {
        categoryName = def.name
        category = def.kind
    }
}
