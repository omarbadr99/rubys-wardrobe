import SwiftData
import UIKit

/// A piece that has been lifted but not saved yet.
struct LiftedPiece: Identifiable, @unchecked Sendable {
    let id = UUID()
    let image: UIImage
    let thumb: UIImage
    let color: RGB
    var category: CategoryDef
}

/// Turns picked photos into pieces: lift the background, measure the colour,
/// guess the category, then save. Kept separate from the screens so a share
/// extension can reuse it later.
enum ImportPipeline {
    static func process(_ data: Data) async -> LiftedPiece? {
        await Task.detached(priority: .userInitiated) { () -> LiftedPiece? in
            guard let photo = UIImage(data: data) else { return nil }
            let lifted = BackgroundRemover.lift(photo)
            let thumb = lifted.scaled(maxSide: 400)
            let color = ColorAnalyzer.dominant(of: thumb)
            let category = CategoryGuesser.guess(thumb)
            return LiftedPiece(image: lifted, thumb: thumb, color: color, category: category)
        }.value
    }

    /// Saves the pieces and returns the new items in the order given.
    @MainActor
    static func save(_ pieces: [(LiftedPiece, wishlist: Bool)], in context: ModelContext) -> [Item] {
        var items: [Item] = []
        for (piece, wishlist) in pieces {
            let id = UUID()
            guard let files = try? ImageStore.save(image: piece.image, thumb: piece.thumb, id: id) else { continue }
            let item = Item(
                uid: id,
                category: piece.category.kind,
                isWishlist: wishlist,
                imageFile: files.image,
                thumbFile: files.thumb,
                color: piece.color
            )
            item.categoryName = piece.category.name
            context.insert(item)
            items.append(item)
        }
        try? context.save()
        return items
    }

    @MainActor
    static func delete(_ item: Item, in context: ModelContext) {
        ImageStore.delete([item.imageFile, item.thumbFile])
        context.delete(item)
        try? context.save()
    }
}
