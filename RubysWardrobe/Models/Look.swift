import Foundation
import SwiftData

/// A named group of looks, like a trip or "Office".
@Model
final class Lookbook {
    var uid: UUID = UUID()
    var name: String = ""
    var createdAt: Date = Date()
    @Relationship(deleteRule: .nullify, inverse: \Look.lookbook)
    var looks: [Look]? = []

    init(name: String) {
        self.uid = UUID()
        self.name = name
        self.createdAt = Date()
    }

    var sortedLooks: [Look] {
        (looks ?? []).sorted { ($0.day ?? $0.createdAt) < ($1.day ?? $1.createdAt) }
    }
}

/// An outfit arranged on the canvas. No name: it is known by its day and
/// its lookbook. A look on a day that has passed counts as worn.
@Model
final class Look {
    var uid: UUID = UUID()
    var createdAt: Date = Date()
    /// Start of the day it is planned for, if any.
    var day: Date? = nil
    var lookbook: Lookbook? = nil
    @Relationship(deleteRule: .cascade, inverse: \LookPiece.look)
    var pieces: [LookPiece]? = []

    init() {
        self.uid = UUID()
        self.createdAt = Date()
    }

    var orderedPieces: [LookPiece] {
        (pieces ?? []).sorted { $0.order < $1.order }
    }

    /// Worn = planned on a day that is already over.
    func isWorn(today: Date = Date()) -> Bool {
        guard let day else { return false }
        return day < Calendar.current.startOfDay(for: today)
    }
}

/// One piece on a look's canvas. Positions are 0...1 of the canvas size.
@Model
final class LookPiece {
    var uid: UUID = UUID()
    var itemID: UUID = UUID()
    var x: Double = 0.5
    var y: Double = 0.5
    var order: Int = 0
    /// Size on the canvas, relative to the standard piece size.
    var scale: Double = 1
    var look: Look? = nil

    init(itemID: UUID, x: Double, y: Double, order: Int, scale: Double = 1) {
        self.uid = UUID()
        self.itemID = itemID
        self.x = x
        self.y = y
        self.order = order
        self.scale = scale
    }
}

/// Worn counts are derived from the calendar, never ticked by hand.
struct WearStats {
    var times = 0
    var last: Date?
    /// Other pieces she wore it with, most recent first.
    var wornWith: [UUID] = []

    static func compute(for itemID: UUID, in looks: [Look], today: Date = Date()) -> WearStats {
        var stats = WearStats()
        let worn = looks
            .filter { $0.isWorn(today: today) && ($0.pieces ?? []).contains { $0.itemID == itemID } }
            .sorted { ($0.day ?? .distantPast) > ($1.day ?? .distantPast) }
        stats.times = worn.count
        stats.last = worn.first?.day
        var seen = Set<UUID>([itemID])
        for look in worn {
            for piece in look.orderedPieces where !seen.contains(piece.itemID) {
                seen.insert(piece.itemID)
                stats.wornWith.append(piece.itemID)
            }
        }
        return stats
    }
}
