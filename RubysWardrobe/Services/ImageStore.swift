import UIKit

/// Stores cutout images as PNG files in Application Support, outside the
/// database. Each piece has a full image and a 400px thumbnail.
enum ImageStore {
    enum StoreError: Error { case encode }

    private static let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 300
        return c
    }()

    static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Pieces", isDirectory: true)
        if !FileManager.default.fileExists(atPath: base.path) {
            try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        }
        return base
    }

    /// Writes the image and thumbnail, returning their file names.
    static func save(image: UIImage, thumb: UIImage, id: UUID) throws -> (image: String, thumb: String) {
        let imageName = "\(id.uuidString).png"
        let thumbName = "\(id.uuidString)-thumb.png"
        guard let full = image.pngData(), let small = thumb.pngData() else { throw StoreError.encode }
        try full.write(to: directory.appendingPathComponent(imageName), options: .atomic)
        try small.write(to: directory.appendingPathComponent(thumbName), options: .atomic)
        cache.setObject(image, forKey: imageName as NSString)
        cache.setObject(thumb, forKey: thumbName as NSString)
        return (imageName, thumbName)
    }

    static func image(_ name: String) -> UIImage? {
        guard !name.isEmpty else { return nil }
        if let hit = cache.object(forKey: name as NSString) { return hit }
        guard let img = UIImage(contentsOfFile: directory.appendingPathComponent(name).path) else { return nil }
        cache.setObject(img, forKey: name as NSString)
        return img
    }

    static func delete(_ names: [String]) {
        for name in names where !name.isEmpty {
            cache.removeObject(forKey: name as NSString)
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(name))
        }
    }
}

extension UIImage {
    /// Redraws the image upright and no larger than `maxSide` pixels.
    func scaled(maxSide: CGFloat) -> UIImage {
        let pixelSize = CGSize(width: size.width * scale, height: size.height * scale)
        let longest = max(pixelSize.width, pixelSize.height)
        let k = longest > maxSide ? maxSide / longest : 1
        let target = CGSize(width: max(1, (pixelSize.width * k).rounded()), height: max(1, (pixelSize.height * k).rounded()))
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }

    /// Places the image in the middle of a transparent square with a little air around it.
    func paddedSquare(padding: CGFloat = 0.06) -> UIImage {
        let pixelSize = CGSize(width: size.width * scale, height: size.height * scale)
        let side = max(pixelSize.width, pixelSize.height) * (1 + 2 * padding)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            let origin = CGPoint(x: (side - pixelSize.width) / 2, y: (side - pixelSize.height) / 2)
            draw(in: CGRect(origin: origin, size: pixelSize))
        }
    }
}
