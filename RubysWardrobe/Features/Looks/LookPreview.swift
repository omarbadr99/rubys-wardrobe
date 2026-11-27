import SwiftData
import SwiftUI

/// Size of a piece on the canvas, as a share of the canvas's shorter side.
enum CanvasMetrics {
    static let pieceShare: CGFloat = 0.38

    /// Where a new piece of this category lands on an empty canvas.
    static func slot(for category: Category) -> CGPoint {
        switch category {
        case .outerwear: return CGPoint(x: 0.28, y: 0.2)
        case .top: return CGPoint(x: 0.72, y: 0.22)
        case .dress: return CGPoint(x: 0.5, y: 0.4)
        case .bottom: return CGPoint(x: 0.5, y: 0.52)
        case .shoes: return CGPoint(x: 0.26, y: 0.82)
        case .bag: return CGPoint(x: 0.74, y: 0.78)
        case .accessory: return CGPoint(x: 0.76, y: 0.5)
        }
    }
}

/// A saved look drawn the way she arranged it on the canvas.
struct LookPreview: View {
    let look: Look
    let items: [UUID: Item]

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height) * CanvasMetrics.pieceShare
            ZStack {
                ForEach(look.orderedPieces) { piece in
                    if let item = items[piece.itemID] {
                        StoredImage(file: item.thumbFile)
                            .frame(width: side, height: side)
                            .position(x: piece.x * geo.size.width, y: piece.y * geo.size.height)
                    }
                }
            }
        }
    }
}

/// Small helper so screens can look items up by id.
extension Array where Element == Item {
    var byID: [UUID: Item] { Dictionary(map { ($0.uid, $0) }, uniquingKeysWith: { first, _ in first }) }
}

extension Date {
    var startOfDay: Date { Calendar.current.startOfDay(for: self) }
}
