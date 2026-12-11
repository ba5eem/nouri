import XCTest
@testable import Nouri

final class SearchIndexTests: XCTestCase {
    private func food(_ id: Int, _ name: String, simplified: String = "", synonyms: [String] = [], category: String = "",
                      priority: Int = 0, fruit: Double = 0) -> Food {
        Food(id: id, name: name, synonyms: synonyms, category: category, foodType: "", sizeTemplate: "",
             priority: priority, per100g: Nutrients(calories: 50, fruit: fruit), portions: [], simplifiedName: simplified)
    }

    private lazy var index = SearchIndex(foods: [
        food(1, "Banana, raw", simplified: "banana", category: "Fruit", priority: 4, fruit: 0.6),
        food(2, "Banana bread", category: "Grains"),
        food(3, "Apple, raw", simplified: "apple", synonyms: ["apples"], category: "Fruit", priority: 4),
        food(4, "Egg, whole, fried", synonyms: ["fried egg"], category: "Protein", priority: 3),
        food(5, "Pineapple, raw", category: "Fruit"),
        food(6, "Apple juice, 100%", simplified: "apple juice", category: "Beverages"),
        food(7, "Chicken patty, meatless", category: "Protein"),
        food(8, "Chicken breast, roasted", category: "Protein"),
        food(9, "Orange soda", category: "Beverages"),
        food(10, "Orange chicken", category: "Combination Foods")
    ])

    func testExactSimplifiedNameBeatsPrefix() {
        XCTAssertEqual(index.search("banana").first?.id, 1)
    }

    func testCommonFoodPrefersWholeFoodOverDerivative() {
        let results = index.search("apple").map(\.id)
        XCTAssertEqual(results.first, 3)
        XCTAssertLessThan(results.firstIndex(of: 3)!, results.firstIndex(of: 6) ?? Int.max)
    }

    func testMeatlessPenaltyForMeatQuery() {
        let results = index.search("chicken").map(\.id)
        XCTAssertLessThan(results.firstIndex(of: 8)!, results.firstIndex(of: 7)!)
    }

    func testBeveragePenaltyUnlessAskedFor() {
        XCTAssertEqual(index.search("orange c").first?.id, 10)
        XCTAssertEqual(index.search("orange soda").first?.id, 9)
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
        let json = #"[{"id":9,"n":"Kiwi","sn":"kiwi","s":["kiwifruit"],"p":2,"cal":61,"fr":0.6,"as":0,"po":[["1 medium",69]]}]"#
        let foods = try JSONDecoder().decode([Food].self, from: Data(json.utf8))
        XCTAssertEqual(foods.first?.portions.first?.grams, 69)
        XCTAssertEqual(foods.first?.simplifiedName, "kiwi")
        XCTAssertEqual(foods.first?.group, .fruit)
    }

    func testBundledScoresMatchDefaults() {
        XCTAssertEqual(SearchScores.standard.baseScores.exactSynonym, 1000)
        XCTAssertEqual(SearchScores.standard.generalAdjustments.beveragePenalty, -400)
    }
}

final class FoodKeywordTests: XCTestCase {
    func testKinds() {
        XCTAssertEqual(FoodKeywords.kind(name: "Chicken breast, roasted", simplifiedName: "", category: "Protein"), .meatProtein)
        XCTAssertEqual(FoodKeywords.kind(name: "Veggie burger, meatless", simplifiedName: "", category: "Protein"), .meatless)
        XCTAssertEqual(FoodKeywords.kind(name: "Coffee, brewed", simplifiedName: "coffee", category: ""), .beverage)
        XCTAssertEqual(FoodKeywords.kind(name: "Steak, grilled", simplifiedName: "", category: "Protein"), .meatProtein)
    }
}

final class ProfileDecodingTests: XCTestCase {
    func testOldProfileWithoutNewKeysStillDecodes() throws {
        let json = #"{"sex":"female","age":30,"heightCm":165,"weightKg":60,"activity":"lessThan30","plan":"usda","reminders":{"breakfast":{"enabled":true,"hour":7,"minute":30}}}"#
        let p = try JSONDecoder().decode(Profile.self, from: Data(json.utf8))
        XCTAssertEqual(p.age, 30)
        XCTAssertEqual(p.appearance, .light)
        XCTAssertTrue(p.showInsights)
        XCTAssertEqual(p.photoRetentionDays, 0)
        XCTAssertFalse(p.autoRemoveOldPhotos)
        XCTAssertFalse(p.waterReminders)
        XCTAssertEqual(p.pipCharacter, .puff)
        XCTAssertEqual(p.pipColor, .butter)
        XCTAssertEqual(p.reminder(for: .breakfast).hour, 7)
    }
}

final class PipLookDecodingTests: XCTestCase {
    func testCloverBecomesHeart() throws {
        let p = try JSONDecoder().decode(Profile.self, from: Data(#"{"pipCharacter":"clover","pipColor":"mint"}"#.utf8))
        XCTAssertEqual(p.pipCharacter, .heart)
        XCTAssertEqual(p.pipColor, .mint)
    }

    func testUnknownCharacterFallsBackToPuff() throws {
        let p = try JSONDecoder().decode(Profile.self, from: Data(#"{"pipCharacter":"dragon"}"#.utf8))
        XCTAssertEqual(p.pipCharacter, .puff)
    }
}

/// Settings #55–#62.
final class ProfileSettingsTests: XCTestCase {
    func testOldProfilesGetFriendlyDefaults() throws {
        let p = try JSONDecoder().decode(Profile.self, from: Data(#"{"age":40}"#.utf8))
        XCTAssertFalse(p.remindersPaused)
        XCTAssertEqual(p.waterReminderCount, 4)
        XCTAssertTrue(p.pipDaydreams)
        XCTAssertTrue(p.hapticsEnabled)
        XCTAssertTrue(p.showWater)
        XCTAssertFalse(p.simpleToday)
        XCTAssertEqual(p.weekStart, .system)
        XCTAssertTrue(p.backupReminders)
        XCTAssertNil(p.lastBackupAt)
    }

    func testSettingsRoundTrip() throws {
        var p = Profile()
        p.weekStart = .monday
        p.remindersPaused = true
        p.lastBackupAt = Date(timeIntervalSince1970: 1_800_000_000)
        let back = try JSONDecoder().decode(Profile.self, from: JSONEncoder().encode(p))
        XCTAssertEqual(back, p)
    }

    func testWeekStart() {
        var p = Profile()
        p.weekStart = .monday
        XCTAssertEqual(p.weekCalendar.firstWeekday, 2)
        p.weekStart = .sunday
        XCTAssertEqual(p.weekCalendar.firstWeekday, 1)
        p.weekStart = .system
        XCTAssertEqual(p.weekCalendar.firstWeekday, Calendar.current.firstWeekday)
    }

    func testWaterTimesSpreadEvenly() {
        var p = Profile()
        XCTAssertEqual(p.waterTimes.map { $0.hour * 60 + $0.minute }, [600, 750, 900, 1050], "default: 10, 12:30, 3, 5:30")
        p.waterReminderCount = 2
        p.waterFromMinute = 540
        p.waterUntilMinute = 1140
        XCTAssertEqual(p.waterTimes.map { $0.hour * 60 + $0.minute }, [540, 1140])
        p.waterReminderCount = 6
        XCTAssertEqual(p.waterTimes.count, 6)
        p.waterUntilMinute = 300  // before "from": collapses to one time instead of going backwards
        XCTAssertEqual(p.waterTimes.map { $0.hour * 60 + $0.minute }, [540])
    }

    func testBackupNudge() {
        var p = Profile()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertFalse(p.needsBackupNudge(hasMeals: false, now: now), "nothing to back up yet")
        XCTAssertTrue(p.needsBackupNudge(hasMeals: true, now: now))
        p.lastBackupAt = now.addingTimeInterval(-10 * 86_400)
        XCTAssertFalse(p.needsBackupNudge(hasMeals: true, now: now))
        p.lastBackupAt = now.addingTimeInterval(-40 * 86_400)
        XCTAssertTrue(p.needsBackupNudge(hasMeals: true, now: now))
        p.backupNudgeSnoozedAt = now.addingTimeInterval(-3 * 86_400)
        XCTAssertFalse(p.needsBackupNudge(hasMeals: true, now: now))
        p.backupNudgeSnoozedAt = nil
        p.backupReminders = false
        XCTAssertFalse(p.needsBackupNudge(hasMeals: true, now: now))
    }
}

final class ScreenClampTests: XCTestCase {
    func testBubbleStaysOnScreen() {
        XCTAssertEqual(ScreenClamp.shift(midX: 200, width: 100, screenWidth: 400), 0)
        XCTAssertEqual(ScreenClamp.shift(midX: 370, width: 120, screenWidth: 400), -42)  // right edge 388
        XCTAssertEqual(ScreenClamp.shift(midX: 20, width: 80, screenWidth: 400), 32)     // left edge 12
        XCTAssertEqual(ScreenClamp.shift(midX: 100, width: 500, screenWidth: 400), 100) // wider than the screen: centered
    }
}

final class PlateLayoutTests: XCTestCase {
    private let items = (0..<8).map { PlateItem(id: "\($0)", group: FoodGroup.plateGroups[$0 % 5], amount: 0.5 + Double($0 % 3) * 0.3) }

    func testDeterministic() {
        XCTAssertEqual(PlateLayout.layout(items, seed: 20261207), PlateLayout.layout(items, seed: 20261207))
    }

    func testSeedAtYearBoundary() throws {
        let calendar = Calendar.current
        let december = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 31)))
        let january = try XCTUnwrap(calendar.date(from: DateComponents(year: 2027, month: 1, day: 1)))
        XCTAssertEqual(PlateLayout.seed(for: december), 20261231)
        XCTAssertEqual(PlateLayout.seed(for: january), 20270101)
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

final class BundledDataTests: XCTestCase {
    /// Every bundled serving must weigh something (#28).
    func testEveryBundledPortionHasPositiveWeight() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "foods", withExtension: "json"))
        let foods = try JSONDecoder().decode([Food].self, from: Data(contentsOf: url))
        XCTAssertGreaterThan(foods.count, 6000)
        for food in foods {
            for portion in food.portions {
                XCTAssertTrue(portion.grams.isFinite && portion.grams > 0, "\(food.id) \(portion.label)")
            }
        }
    }
}

@MainActor
final class NumberFieldParsingTests: XCTestCase {
    func testRejectsUnsafeInput() {
        let range: ClosedRange<Double> = 1...120
        XCTAssertEqual(NumberField.parse("1e30", decimal: false, range: range), .invalid)
        XCTAssertEqual(NumberField.parse("nan", decimal: true, range: range), .invalid)
        XCTAssertEqual(NumberField.parse("inf", decimal: true, range: range), .invalid)
        XCTAssertEqual(NumberField.parse("-5", decimal: true, range: range), .invalid)
        XCTAssertEqual(NumberField.parse("500", decimal: false, range: range), .invalid)
        XCTAssertEqual(NumberField.parse("30.5", decimal: false, range: range), .invalid)
        XCTAssertEqual(NumberField.parse("1.2.3", decimal: true, range: range), .invalid)
    }

    func testAcceptsValidInput() {
        XCTAssertEqual(NumberField.parse("", decimal: true, range: 0...10), .empty)
        XCTAssertEqual(NumberField.parse("42", decimal: false, range: 1...120), .value(42))
        XCTAssertEqual(NumberField.parse("62,5", decimal: true, range: 10...350), .value(62.5))
    }

    func testSafeIntNeverTraps() {
        XCTAssertEqual(Double.nan.safeInt, 0)
        XCTAssertEqual(Double.infinity.safeInt, 0)
        XCTAssertEqual(1e300.safeInt, 1_000_000_000_000_000)
        XCTAssertEqual(2.6.safeInt, 3)
    }
}

/// Common-sense search on the real food list (#75): plain foods before dishes that contain them.
final class CommonSenseSearchTests: XCTestCase {
    private static let index: SearchIndex? = {
        guard let url = Bundle.main.url(forResource: "foods", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let foods = try? JSONDecoder().decode([Food].self, from: data) else { return nil }
        return SearchIndex(foods: foods)
    }()

    private func top(_ query: String, _ count: Int = 5) throws -> [String] {
        let index = try XCTUnwrap(Self.index)
        return index.search(query, limit: count).map(\.name)
    }

    func testRiceShowsPlainRiceFirst() throws {
        let names = try top("rice")
        XCTAssertEqual(names.first, "Rice, cooked")
        XCTAssertTrue(names.contains("Rice, white, cooked"), "\(names)")
        XCTAssertTrue(names.contains("Rice, brown, cooked"), "\(names)")
        XCTAssertFalse(names.contains { $0.contains(" with ") || $0.contains(" and ") }, "\(names)")
    }

    func testWhiteRiceFindsWhiteRice() throws {
        XCTAssertEqual(try top("white rice").first, "Rice, white, cooked")
        XCTAssertEqual(try top("brown rice").first, "Rice, brown, cooked")
    }

    func testDishesStillFoundWhenAskedFor() throws {
        XCTAssertTrue(try top("spanish rice").contains("Spanish rice"))
        XCTAssertEqual(try top("pasta").first, "Pasta, cooked")
        XCTAssertEqual(try top("apple").first, "Apple, raw")
    }

    func testPlainnessPrefersFewerQualifiers() {
        let plain = SearchIndex.plainness(nameWords: ["rice", "white", "cooked"], leadWords: ["rice"],
                                          category: "grains", query: "rice")
        let dish = SearchIndex.plainness(nameWords: ["beef", "curry", "with", "rice"], leadWords: ["beef", "curry", "with", "rice"],
                                         category: "combination foods", query: "rice")
        XCTAssertGreaterThan(plain, dish + 300)
    }
}
