import Foundation

enum Category: String, CaseIterable, Identifiable, Codable {
    case top, bottom, dress, outerwear, shoes, bag, accessory

    var id: String { rawValue }

    /// Used for the closet tabs.
    var plural: String {
        switch self {
        case .top: return "Tops"
        case .bottom: return "Bottoms"
        case .dress: return "Dresses"
        case .outerwear: return "Outerwear"
        case .shoes: return "Shoes"
        case .bag: return "Bags"
        case .accessory: return "Accessories"
        }
    }

    /// Used for the category picker in Edit and Add details.
    var short: String {
        switch self {
        case .top: return "Top"
        case .bottom: return "Bottom"
        case .dress: return "Dress"
        case .outerwear: return "Outer"
        case .shoes: return "Shoes"
        case .bag: return "Bag"
        case .accessory: return "Other"
        }
    }
}
