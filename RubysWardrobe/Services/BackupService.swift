import Foundation
import SwiftData

/// Everything in the wardrobe as plain data, written to `data.json`.
struct BackupFile: Codable {
    var version = 1
    var createdAt: Date
    var items: [ItemDTO]
    var categories: [CategoryDTO]
    var lookbooks: [LookbookDTO]
    var looks: [LookDTO]

    struct ItemDTO: Codable {
        var uid: UUID
        var kind: String
        var categoryName: String
        var isWishlist: Bool
        var imageFile: String
        var thumbFile: String
        var r: Double
        var g: Double
        var b: Double
        var brand: String
        var createdAt: Date
    }

    struct CategoryDTO: Codable {
        var uid: UUID
        var name: String
        var kind: String
        var createdAt: Date
    }

    struct LookbookDTO: Codable {
        var uid: UUID
        var name: String
        var createdAt: Date
    }

    struct LookDTO: Codable {
        var uid: UUID
        var createdAt: Date
        var day: Date?
        var lookbookID: UUID?
        var pieces: [PieceDTO]
    }

    struct PieceDTO: Codable {
        var itemID: UUID
        var x: Double
        var y: Double
        var order: Int
        /// Missing in backups made before pieces could be resized.
        var scale: Double?
    }
}

/// Backups go to a folder she picks once (usually in iCloud Drive). Each
/// backup is its own dated folder with `data.json` and the images; the last
/// five are kept. While the app is open it backs up by itself every 3 days.
enum BackupService {
    enum BackupError: LocalizedError {
        case noFolder, noBackupFound
        var errorDescription: String? {
            switch self {
            case .noFolder: return "Choose a folder for backups first"
            case .noBackupFound: return "No backup found in that folder"
            }
        }
    }

    static let folderKey = "backupFolderBookmark"
    static let lastKey = "lastBackupAt"
    static let autoKey = "autoBackup"
    static let prefix = "Wardrobe Backup"
    static let keep = 5
    static let interval: TimeInterval = 3 * 24 * 60 * 60

    // MARK: Folder

    static func saveFolder(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        if let data = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
            UserDefaults.standard.set(data, forKey: folderKey)
        }
    }

    static func resolveFolder() -> URL? {
        guard let data = UserDefaults.standard.data(forKey: folderKey) else { return nil }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data, options: [], relativeTo: nil, bookmarkDataIsStale: &stale) else { return nil }
        if stale { saveFolder(url) }
        return url
    }

    static var folderName: String? { resolveFolder()?.lastPathComponent }

    static var lastBackup: Date? {
        let t = UserDefaults.standard.double(forKey: lastKey)
        return t > 0 ? Date(timeIntervalSince1970: t) : nil
    }

    // MARK: Snapshot

    @MainActor
    static func snapshot(_ context: ModelContext) throws -> BackupFile {
        let items = try context.fetch(FetchDescriptor<Item>())
        let categories = try context.fetch(FetchDescriptor<CustomCategory>())
        let books = try context.fetch(FetchDescriptor<Lookbook>())
        let looks = try context.fetch(FetchDescriptor<Look>())
        return BackupFile(
            createdAt: Date(),
            items: items.map {
                BackupFile.ItemDTO(uid: $0.uid, kind: $0.categoryRaw, categoryName: $0.categoryName, isWishlist: $0.isWishlist,
                      imageFile: $0.imageFile, thumbFile: $0.thumbFile, r: $0.colorR, g: $0.colorG, b: $0.colorB,
                      brand: $0.brand, createdAt: $0.createdAt)
            },
            categories: categories.map { BackupFile.CategoryDTO(uid: $0.uid, name: $0.name, kind: $0.kindRaw, createdAt: $0.createdAt) },
            lookbooks: books.map { BackupFile.LookbookDTO(uid: $0.uid, name: $0.name, createdAt: $0.createdAt) },
            looks: looks.map { look in
                BackupFile.LookDTO(
                    uid: look.uid, createdAt: look.createdAt, day: look.day, lookbookID: look.lookbook?.uid,
                    pieces: look.orderedPieces.map { BackupFile.PieceDTO(itemID: $0.itemID, x: $0.x, y: $0.y, order: $0.order, scale: $0.scale) }
                )
            }
        )
    }

    static func encode(_ file: BackupFile) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(file)
    }

    static func decode(_ data: Data) throws -> BackupFile {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(BackupFile.self, from: data)
    }

    // MARK: Back up

    @discardableResult @MainActor
    static func backUpNow(_ context: ModelContext) throws -> Date {
        guard let folder = resolveFolder() else { throw BackupError.noFolder }
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH.mm"
        let now = Date()
        let target = folder.appendingPathComponent("\(prefix) \(formatter.string(from: now))", isDirectory: true)
        let fm = FileManager.default
        if fm.fileExists(atPath: target.path) { try fm.removeItem(at: target) }
        let images = target.appendingPathComponent("images", isDirectory: true)
        try fm.createDirectory(at: images, withIntermediateDirectories: true)

        try encode(snapshot(context)).write(to: target.appendingPathComponent("data.json"), options: .atomic)
        for name in (try? fm.contentsOfDirectory(atPath: ImageStore.directory.path)) ?? [] {
            try? fm.copyItem(at: ImageStore.directory.appendingPathComponent(name), to: images.appendingPathComponent(name))
        }

        // Keep only the most recent backups.
        let existing = ((try? fm.contentsOfDirectory(atPath: folder.path)) ?? [])
            .filter { $0.hasPrefix(prefix) }
            .sorted(by: >)
        for old in existing.dropFirst(keep) {
            try? fm.removeItem(at: folder.appendingPathComponent(old))
        }

        UserDefaults.standard.set(now.timeIntervalSince1970, forKey: lastKey)
        return now
    }

    /// Called when the app comes to the front.
    @MainActor
    static func autoBackupIfDue(_ context: ModelContext) {
        let defaults = UserDefaults.standard
        let auto = defaults.object(forKey: autoKey) as? Bool ?? true
        guard auto, resolveFolder() != nil else { return }
        if let last = lastBackup, Date().timeIntervalSince(last) < interval { return }
        guard let count = try? context.fetchCount(FetchDescriptor<Item>()), count > 0 else { return }
        _ = try? backUpNow(context)
    }

    // MARK: Restore

    /// Replaces everything with the backup in `folder` (a backup folder, or
    /// the folder that holds them, in which case the newest is used).
    @discardableResult @MainActor
    static func restore(from folder: URL, into context: ModelContext) throws -> Int {
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        let fm = FileManager.default

        var source = folder
        if !fm.fileExists(atPath: folder.appendingPathComponent("data.json").path) {
            let newest = ((try? fm.contentsOfDirectory(atPath: folder.path)) ?? [])
                .filter { $0.hasPrefix(prefix) }
                .sorted(by: >)
                .first { fm.fileExists(atPath: folder.appendingPathComponent($0).appendingPathComponent("data.json").path) }
            guard let newest else { throw BackupError.noBackupFound }
            source = folder.appendingPathComponent(newest)
        }
        let file = try decode(Data(contentsOf: source.appendingPathComponent("data.json")))

        // Start clean.
        for item in try context.fetch(FetchDescriptor<Item>()) { context.delete(item) }
        for look in try context.fetch(FetchDescriptor<Look>()) { context.delete(look) }
        for book in try context.fetch(FetchDescriptor<Lookbook>()) { context.delete(book) }
        for category in try context.fetch(FetchDescriptor<CustomCategory>()) { context.delete(category) }

        let images = source.appendingPathComponent("images", isDirectory: true)
        for name in (try? fm.contentsOfDirectory(atPath: images.path)) ?? [] {
            let dest = ImageStore.directory.appendingPathComponent(name)
            try? fm.removeItem(at: dest)
            try? fm.copyItem(at: images.appendingPathComponent(name), to: dest)
        }

        for c in file.categories {
            let category = CustomCategory(name: c.name, kind: Category(rawValue: c.kind) ?? .top)
            category.uid = c.uid
            category.createdAt = c.createdAt
            context.insert(category)
        }
        for i in file.items {
            let item = Item(uid: i.uid, category: Category(rawValue: i.kind) ?? .top, isWishlist: i.isWishlist,
                            imageFile: i.imageFile, thumbFile: i.thumbFile, color: RGB(r: i.r, g: i.g, b: i.b))
            item.categoryName = i.categoryName
            item.brand = i.brand
            item.createdAt = i.createdAt
            context.insert(item)
        }
        var books: [UUID: Lookbook] = [:]
        for b in file.lookbooks {
            let book = Lookbook(name: b.name)
            book.uid = b.uid
            book.createdAt = b.createdAt
            context.insert(book)
            books[b.uid] = book
        }
        for l in file.looks {
            let look = Look()
            look.uid = l.uid
            look.createdAt = l.createdAt
            look.day = l.day
            context.insert(look)
            look.lookbook = l.lookbookID.flatMap { books[$0] }
            look.pieces = l.pieces.map { LookPiece(itemID: $0.itemID, x: $0.x, y: $0.y, order: $0.order, scale: $0.scale ?? 1) }
        }
        try context.save()
        Joined.update(context)
        return file.items.count
    }
}
