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

/// A saved look drawn the way she arranged it: same places, same relative
/// sizes, zoomed in so the outfit itself fills the space (the empty canvas
/// around it is cropped away) and centred.
struct LookPreview: View {
    let look: Look
    let items: [UUID: Item]
    /// Breathing room around the outfit, as a share of the space.
    var margin: CGFloat = 0.06

    var body: some View {
        GeometryReader { geo in
            let pieces = look.orderedPieces.filter { items[$0.itemID] != nil }
            let frame = OutfitFrame(pieces: pieces.map { (CGPoint(x: $0.x, y: $0.y), CGFloat($0.scale)) }, space: geo.size, margin: margin)
            ZStack {
                ForEach(pieces) { piece in
                    if let item = items[piece.itemID] {
                        StoredImage(file: item.thumbFile)
                            .frame(width: frame.side * piece.scale, height: frame.side * piece.scale)
                            .position(frame.point(for: CGPoint(x: piece.x, y: piece.y)))
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

/// Maps canvas positions (0…1) into a space so the pieces' bounding box,
/// not the whole canvas, fills it.
struct OutfitFrame {
    /// Drawn size of a piece at scale 1.
    let side: CGFloat
    private let scale: CGFloat
    private let center: CGPoint
    private let space: CGSize

    /// Each piece's position (0…1) and its size relative to the standard piece.
    init(pieces: [(CGPoint, CGFloat)], space: CGSize, margin: CGFloat) {
        self.space = space
        // Work in canvas units: width 1, height 1 / aspect.
        let height = 1 / CanvasMetrics.aspect
        let s = CanvasMetrics.pieceShare
        let lefts = pieces.map { $0.0.x - s * $0.1 / 2 }, rights = pieces.map { $0.0.x + s * $0.1 / 2 }
        let tops = pieces.map { $0.0.y * height - s * $0.1 / 2 }, bottoms = pieces.map { $0.0.y * height + s * $0.1 / 2 }
        let minX = lefts.min() ?? 0.5 - s / 2, maxX = rights.max() ?? 0.5 + s / 2
        let minY = tops.min() ?? height / 2 - s / 2, maxY = bottoms.max() ?? height / 2 + s / 2
        let usableW = max(1, space.width * (1 - 2 * margin))
        let usableH = max(1, space.height * (1 - 2 * margin))
        scale = min(usableW / max(maxX - minX, 0.01), usableH / max(maxY - minY, 0.01))
        center = CGPoint(x: (minX + maxX) / 2, y: (minY + maxY) / 2)
        side = s * scale
    }

    func point(for p: CGPoint) -> CGPoint {
        let y = p.y / CanvasMetrics.aspect
        return CGPoint(x: space.width / 2 + (p.x - center.x) * scale,
                       y: space.height / 2 + (y - center.y) * scale)
    }
}

/// Shares a look as a picture: the outfit on white, as styled.
struct ShareLookButton: View {
    let look: Look
    let items: [UUID: Item]

    @State private var image: Image?

    var body: some View {
        Group {
            if let image {
                ShareLink(item: image, preview: SharePreview("Look", image: image)) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 16, weight: .light))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Share look")
            } else {
                Color.clear.frame(width: 44, height: 44)
            }
        }
        .task(id: look.uid) { image = render() }
    }

    @MainActor
    private func render() -> Image? {
        let content = LookPreview(look: look, items: items, margin: 0.08)
            .frame(width: 400, height: 500)
            .background(Color.white)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 3
        return renderer.uiImage.map { Image(uiImage: $0) }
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

extension Array where Element == Look {
    /// The newest look on each day, keyed by the start of the day.
    var byDay: [Date: Look] {
        var map: [Date: Look] = [:]
        for look in self {
            guard let day = look.day?.startOfDay else { continue }
            if let existing = map[day], existing.createdAt > look.createdAt { continue }
            map[day] = look
        }
        return map
    }
}

/// Small helper so screens can look items up by id.
extension Array where Element == Item {
    var byID: [UUID: Item] { Dictionary(map { ($0.uid, $0) }, uniquingKeysWith: { first, _ in first }) }
}

extension Date {
    var startOfDay: Date { Calendar.current.startOfDay(for: self) }
}
