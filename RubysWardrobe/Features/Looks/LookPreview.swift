import SwiftData
import SwiftUI

/// The canvas has one fixed shape (width ÷ height), so a look drawn small in
/// the calendar or a lookbook sits exactly as she arranged it.
enum CanvasMetrics {
    static let aspect: CGFloat = 0.6
    /// Size of a piece, as a share of the canvas width.
    static let pieceShare: CGFloat = 0.38

    /// The largest canvas-shaped size that fits in `space`.
    static func fit(_ space: CGSize) -> CGSize {
        guard space.width > 0, space.height > 0 else { return .zero }
        let width = min(space.width, space.height * aspect)
        return CGSize(width: width, height: width / aspect)
    }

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

/// A saved look drawn the way she arranged it on the canvas: same shape,
/// same places, same piece sizes, scaled to fit and centred.
struct LookPreview: View {
    let look: Look
    let items: [UUID: Item]

    var body: some View {
        CanvasBoard { size in
            let side = size.width * CanvasMetrics.pieceShare
            ForEach(look.orderedPieces) { piece in
                if let item = items[piece.itemID] {
                    StoredImage(file: item.thumbFile)
                        .frame(width: side, height: side)
                        .position(x: piece.x * size.width, y: piece.y * size.height)
                }
            }
        }
    }
}

/// A canvas-shaped area, fitted and centred in the space it gets. The
/// content is laid out in the board's own size.
struct CanvasBoard<Content: View>: View {
    @ViewBuilder var content: (CGSize) -> Content

    var body: some View {
        GeometryReader { geo in
            let size = CanvasMetrics.fit(geo.size)
            ZStack { content(size) }
                .frame(width: size.width, height: size.height)
                .frame(width: geo.size.width, height: geo.size.height)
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
