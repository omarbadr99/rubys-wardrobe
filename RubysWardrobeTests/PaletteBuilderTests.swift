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
    func testMapsClassifierLabels() {
        XCTAssertEqual(CategoryGuesser.category(for: ["jeans"]), .bottom)
        XCTAssertEqual(CategoryGuesser.category(for: ["handbag"]), .bag)
        XCTAssertEqual(CategoryGuesser.category(for: ["footwear", "shoes"]), .shoes)
        XCTAssertEqual(CategoryGuesser.category(for: ["coat"]), .outerwear)
        XCTAssertEqual(CategoryGuesser.category(for: ["sweater"]), .top)
        XCTAssertEqual(CategoryGuesser.category(for: ["sunglasses"]), .accessory)
        XCTAssertEqual(CategoryGuesser.category(for: ["gown"]), .dress)
    }

    func testShapeFallback() {
        XCTAssertEqual(CategoryGuesser.category(forAspect: 2.3), .bottom)
        XCTAssertEqual(CategoryGuesser.category(forAspect: 0.5), .shoes)
        XCTAssertEqual(CategoryGuesser.category(forAspect: 1.0), .top)
    }

    func testFirstConfidentLabelWins() {
        XCTAssertEqual(CategoryGuesser.category(for: ["structure", "skirt", "shirt"]), .bottom)
        XCTAssertNil(CategoryGuesser.category(for: ["structure", "people"]))
    }

    func testImportSummary() {
        XCTAssertEqual(ImportFlowView.summary(closet: 7, wishlist: 0), "7 added to your closet")
        XCTAssertEqual(ImportFlowView.summary(closet: 0, wishlist: 2), "2 added to your wishlist")
        XCTAssertEqual(ImportFlowView.summary(closet: 7, wishlist: 2), "7 to closet · 2 to wishlist")
    }
}
