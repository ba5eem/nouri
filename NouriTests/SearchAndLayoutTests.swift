import XCTest
@testable import Nouri

final class SearchIndexTests: XCTestCase {
    private func food(_ id: Int, _ name: String, synonyms: [String] = [], priority: Int = 0, fruit: Double = 0) -> Food {
        Food(id: id, name: name, synonyms: synonyms, category: "", foodType: "", sizeTemplate: "",
             priority: priority, per100g: Nutrients(calories: 50, fruit: fruit), portions: [])
    }

    private lazy var index = SearchIndex(foods: [
        food(1, "Banana, raw", priority: 4, fruit: 0.6),
        food(2, "Banana bread"),
        food(3, "Apple, raw", synonyms: ["apples"], priority: 4),
        food(4, "Egg, whole, fried", synonyms: ["fried egg"], priority: 3),
        food(5, "Pineapple, raw")
    ])

    func testPrefixAndPriorityRankFirst() {
        XCTAssertEqual(index.search("banana").first?.id, 1)
    }

    func testSynonymMatch() {
        XCTAssertEqual(index.search("fried egg").first?.id, 4)
    }

    func testTypoTolerance() {
        XCTAssertEqual(index.search("bananna").first?.id, 1)
    }

    func testEmptyQuery() {
        XCTAssertTrue(index.search("   ").isEmpty)
    }

    func testPhrases() {
        XCTAssertEqual(SearchIndex.phrases(in: "eggs, toast and coffee"), ["eggs", "toast", "coffee"])
    }

    func testDecodesCompactFoodJSON() throws {
        let json = #"[{"id":9,"n":"Kiwi","s":["kiwifruit"],"p":2,"cal":61,"fr":0.6,"as":0,"po":[["1 medium",69]]}]"#
        let foods = try JSONDecoder().decode([Food].self, from: Data(json.utf8))
        XCTAssertEqual(foods.first?.portions.first?.grams, 69)
        XCTAssertEqual(foods.first?.group, .fruit)
    }
}

final class PlateLayoutTests: XCTestCase {
    private let items = (0..<8).map { PlateItem(id: "\($0)", group: FoodGroup.plateGroups[$0 % 5], amount: 0.5 + Double($0 % 3) * 0.3) }

    func testDeterministic() {
        XCTAssertEqual(PlateLayout.layout(items, seed: 20261207), PlateLayout.layout(items, seed: 20261207))
    }

    func testEverythingStaysOnThePlate() {
        let placements = PlateLayout.layout(items, seed: 42)
        XCTAssertFalse(placements.isEmpty)
        for p in placements {
            XCTAssertLessThanOrEqual(hypot(p.x, p.y) + p.radius, 1.05, "shape \(p.id) spills off the plate")
        }
    }

    func testEarlierShapesKeepTheirPlace() {
        let fewer = PlateLayout.layout(Array(items.prefix(3)), seed: 7)
        let more = PlateLayout.layout(items, seed: 7)
        // Re-centering shifts everything equally, so relative positions of the first shapes are unchanged.
        let dxFew = fewer[1].x - fewer[0].x, dxMore = more[1].x - more[0].x
        XCTAssertEqual(dxFew, dxMore, accuracy: 1e-9)
    }

    func testPlateAmountsHalveOunceEquivalents() {
        let amounts = Nutrients(grains: 2, protein: 0).plateAmounts()
        XCTAssertEqual(amounts.first?.1, 1)
    }
}
