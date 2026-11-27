import SwiftData
import XCTest
@testable import RubysWardrobe

final class PaletteBuilderTests: XCTestCase {
    private let black = RGB(r: 0.06, g: 0.06, b: 0.07)
    private let white = RGB(r: 0.96, g: 0.95, b: 0.93)
    private let denim = RGB(r: 0.58, g: 0.68, b: 0.73)
    private let lightDenim = RGB(r: 0.60, g: 0.70, b: 0.76)
    private let cognac = RGB(r: 0.55, g: 0.30, b: 0.16)

    func testSimilarColoursShareAStop() {
        let a = UUID(), b = UUID()
        let stops = PaletteBuilder.build(from: [(a, denim), (b, lightDenim)])
        XCTAssertEqual(stops.count, 1)
        XCTAssertEqual(stops.first?.members, [a, b])
    }

    func testStopsAreOrderedDarkToLight() {
        let stops = PaletteBuilder.build(from: [(UUID(), white), (UUID(), cognac), (UUID(), black), (UUID(), denim)])
        XCTAssertEqual(stops.count, 4)
        let lum = stops.map { $0.color.luminance }
        XCTAssertEqual(lum, lum.sorted())
    }

    func testNeutralsAndColoursAreSeparated() {
        XCTAssertTrue(PaletteBuilder.bucket(for: black).hasPrefix("n"))
        XCTAssertTrue(PaletteBuilder.bucket(for: white).hasPrefix("n"))
        XCTAssertTrue(PaletteBuilder.bucket(for: cognac).hasPrefix("h"))
    }

    func testColourOrderPutsNeutralsFirstThenHues() {
        let sorted = [denim, white, cognac, black].sorted(by: PaletteBuilder.colourOrder)
        XCTAssertEqual(sorted, [black, white, cognac, denim])
    }

    func testSliderPositionPicksNearestStop() {
        let stops = PaletteBuilder.build(from: [(UUID(), black), (UUID(), cognac), (UUID(), white)])
        XCTAssertEqual(PaletteBuilder.stop(at: 0, in: stops), stops.first)
        XCTAssertEqual(PaletteBuilder.stop(at: 1, in: stops), stops.last)
        XCTAssertEqual(PaletteBuilder.stop(at: 0.5, in: stops), stops[1])
        XCTAssertNil(PaletteBuilder.stop(at: 0.5, in: []))
    }
}

final class ColourMathTests: XCTestCase {
    func testHueOfPrimaries() {
        XCTAssertEqual(RGB(r: 1, g: 0, b: 0).hsb.h, 0, accuracy: 0.001)
        XCTAssertEqual(RGB(r: 0, g: 1, b: 0).hsb.h, 1.0 / 3, accuracy: 0.001)
        XCTAssertEqual(RGB(r: 0, g: 0, b: 1).hsb.h, 2.0 / 3, accuracy: 0.001)
        XCTAssertEqual(RGB(r: 0.5, g: 0.5, b: 0.5).hsb.s, 0, accuracy: 0.001)
    }

    func testDominantColourPicksTheLargestCluster() {
        let navy = RGB(r: 0.1, g: 0.15, b: 0.4)
        let gold = RGB(r: 0.8, g: 0.65, b: 0.2)
        let pixels = Array(repeating: navy, count: 70) + Array(repeating: gold, count: 30)
        let result = ColorAnalyzer.dominant(in: pixels)
        XCTAssertLessThan(result.distance(to: navy), 0.05)
    }

    func testDominantColourOfNothingIsNeutral() {
        XCTAssertEqual(ColorAnalyzer.dominant(in: []), RGB.neutral)
    }
}

final class CategoryGuesserTests: XCTestCase {
    private func name(_ labels: [String]) -> String? { CategoryGuesser.category(for: labels)?.name }

    func testMapsClassifierLabelsToDetailedCategories() {
        XCTAssertEqual(name(["jeans"]), "Jeans")
        XCTAssertEqual(name(["trousers"]), "Trousers")
        XCTAssertEqual(name(["handbag"]), "Bags")
        XCTAssertEqual(name(["footwear", "shoes"]), "Shoes")
        XCTAssertEqual(name(["coat"]), "Jackets & coats")
        XCTAssertEqual(name(["blazer"]), "Blazers")
        XCTAssertEqual(name(["sweater"]), "Knitwear")
        XCTAssertEqual(name(["sweatshirt"]), "Sweatshirts & hoodies")
        XCTAssertEqual(name(["t-shirt"]), "T-shirts & tanks")
        XCTAssertEqual(name(["shirt"]), "Shirts & blouses")
        XCTAssertEqual(name(["sunglasses"]), "Accessories")
        XCTAssertEqual(name(["gown"]), "Dresses")
        XCTAssertEqual(name(["jumpsuit"]), "Jumpsuits")
    }

    func testFirstConfidentLabelWins() {
        XCTAssertEqual(name(["structure", "skirt", "shirt"]), "Skirts")
        XCTAssertNil(name(["structure", "people"]))
    }

    func testShapeFallback() {
        XCTAssertEqual(CategoryGuesser.category(forAspect: 2.3).name, "Trousers")
        XCTAssertEqual(CategoryGuesser.category(forAspect: 0.5).name, "Shoes")
        XCTAssertEqual(CategoryGuesser.category(forAspect: 1.0).name, "Tops")
    }

    func testEveryCategoryKeywordPointsAtARealCategory() {
        for label in ["shoe", "bag", "jumpsuit", "dress", "swim", "jean", "skirt", "short", "trouser", "blazer", "coat", "scarf", "hoodie", "tank", "knit", "blouse", "top"] {
            XCTAssertNotNil(CategoryGuesser.category(for: [label]), label)
        }
    }

    func testDefaultsForOlderPieces() {
        XCTAssertEqual(Categories.defaultName(for: .bottom), "Trousers")
        XCTAssertEqual(Categories.named("Jeans")?.kind, .bottom)
        XCTAssertEqual(Categories.all(custom: []).count, Categories.builtIn.count)
    }

    func testImportSummary() {
        XCTAssertEqual(ImportFlowView.summary(closet: 7, wishlist: 0), "7 added to your closet")
        XCTAssertEqual(ImportFlowView.summary(closet: 0, wishlist: 2), "2 added to your wishlist")
        XCTAssertEqual(ImportFlowView.summary(closet: 7, wishlist: 2), "7 to closet · 2 to wishlist")
    }
}

final class WearStatsTests: XCTestCase {
    @MainActor
    func testOnlyPastDaysCountAsWorn() throws {
        let container = try ModelContainer(
            for: Item.self, Look.self, LookPiece.self, Lookbook.self, CustomCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)
        let jeans = UUID(), knit = UUID()
        let today = Date()

        let past = Look()
        context.insert(past)
        past.day = Calendar.current.date(byAdding: .day, value: -3, to: today)!.startOfDay
        let p1 = LookPiece(itemID: jeans, x: 0.5, y: 0.5, order: 0)
        let p2 = LookPiece(itemID: knit, x: 0.5, y: 0.2, order: 1)
        context.insert(p1)
        context.insert(p2)
        p1.look = past
        p2.look = past

        let future = Look()
        context.insert(future)
        future.day = Calendar.current.date(byAdding: .day, value: 2, to: today)!.startOfDay
        let p3 = LookPiece(itemID: jeans, x: 0.5, y: 0.5, order: 0)
        context.insert(p3)
        p3.look = future
        try context.save()

        let stats = WearStats.compute(for: jeans, in: [past, future], today: today)
        XCTAssertEqual(stats.times, 1)
        XCTAssertEqual(stats.last, past.day)
        XCTAssertEqual(stats.wornWith, [knit])
    }
}

final class BackupFileTests: XCTestCase {
    func testRoundTrip() throws {
        let item = UUID()
        let file = BackupFile(
            createdAt: Date(timeIntervalSince1970: 1_800_000_000),
            items: [.init(uid: item, kind: "bottom", categoryName: "Jeans", isWishlist: false, imageFile: "a.png",
                          thumbFile: "a-thumb.png", r: 0.5, g: 0.6, b: 0.7, brand: "Zara", createdAt: Date(timeIntervalSince1970: 1_800_000_000))],
            categories: [.init(uid: UUID(), name: "Knit vests", kind: "top", createdAt: Date(timeIntervalSince1970: 1_800_000_000))],
            lookbooks: [.init(uid: UUID(), name: "Shanghai", createdAt: Date(timeIntervalSince1970: 1_800_000_000))],
            looks: [.init(uid: UUID(), createdAt: Date(timeIntervalSince1970: 1_800_000_000), day: nil, lookbookID: nil,
                          pieces: [.init(itemID: item, x: 0.5, y: 0.4, order: 0)])]
        )
        let back = try BackupService.decode(BackupService.encode(file))
        XCTAssertEqual(back.items.first?.categoryName, "Jeans")
        XCTAssertEqual(back.items.first?.brand, "Zara")
        XCTAssertEqual(back.categories.first?.name, "Knit vests")
        XCTAssertEqual(back.lookbooks.first?.name, "Shanghai")
        XCTAssertEqual(back.looks.first?.pieces.first?.itemID, item)
        XCTAssertEqual(back.createdAt, file.createdAt)
    }
}
