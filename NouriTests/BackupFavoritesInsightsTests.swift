import XCTest
import SwiftData
@testable import Nouri

private let banana = Food(id: 1, name: "Banana, raw", synonyms: [], category: "Fruit", foodType: "", sizeTemplate: "",
                          priority: 4, per100g: Nutrients(calories: 89, fruit: 0.6),
                          portions: [Portion(label: "1 medium", grams: 118)], simplifiedName: "banana")
private let spinach = Food(id: 2, name: "Spinach, raw", synonyms: [], category: "Vegetables", foodType: "", sizeTemplate: "",
                           priority: 4, per100g: Nutrients(calories: 23, vegetables: 1.4),
                           portions: [Portion(label: "1 cup", grams: 30)], simplifiedName: "spinach")
private let rice = Food(id: 3, name: "Rice, white, cooked", synonyms: [], category: "Grains", foodType: "", sizeTemplate: "",
                        priority: 4, per100g: Nutrients(calories: 130, grains: 1.8),
                        portions: [Portion(label: "1 cup", grams: 158)], simplifiedName: "rice")
private let egg = Food(id: 4, name: "Egg, boiled", synonyms: [], category: "Protein", foodType: "", sizeTemplate: "",
                       priority: 4, per100g: Nutrients(calories: 155, protein: 2),
                       portions: [Portion(label: "1 large", grams: 50)], simplifiedName: "egg")

/// Containers stay alive for the whole test run: a ModelContext whose container has been
/// released crashes as soon as a saved model is touched.
@MainActor private var liveContainers: [ModelContainer] = []

@MainActor
private func makeContext() throws -> (ModelContainer, ModelContext) {
    let container = try NouriStore.makeContainer(inMemory: true)
    liveContainers.append(container)
    return (container, container.mainContext)
}

@MainActor
private func daysAgo(_ n: Int) -> Date {
    Calendar.current.date(byAdding: .day, value: -n, to: Calendar.current.startOfDay(for: .now))!.addingTimeInterval(12 * 3600)
}

/// Restore from a backup (#70).
@MainActor
final class RestoreTests: XCTestCase {
    private func export(_ context: ModelContext, profile: Profile = Profile()) throws -> Data {
        try DataExport.makeData(entries: try context.fetch(FetchDescriptor<MealEntry>()),
                                water: try context.fetch(FetchDescriptor<WaterSip>()),
                                favorites: try context.fetch(FetchDescriptor<FavoriteMeal>()),
                                myFoods: try context.fetch(FetchDescriptor<PersonalFood>()),
                                profile: profile)
    }

    private func seed(_ context: ModelContext) {
        MealLog.log([DraftFood(food: banana, portion: banana.portions[0], quantity: 2)], meal: .breakfast, day: daysAgo(1),
                    photo: TestPhoto.red, note: "Sunny", method: "search", context: context)
        MealLog.log([DraftFood(food: rice, portion: .gram, quantity: 150)], meal: .dinner, day: daysAgo(0),
                    photo: nil, method: "search", context: context)
        MealLog.skip(.lunch, day: daysAgo(2), context: context)
        WaterLog.add(.glass, context: context)
        FavoriteStore.save(name: "Rice bowl", servings: 2, ingredients: FavoriteStore.ingredients(from: [DraftFood(food: rice, portion: rice.portions[0])]),
                           context: context)
        let mine = PersonalFood(foodID: -4242, name: "Oat bar")
        mine.group = .grains
        mine.groupAmount = 1
        context.insert(mine)
        _ = MealLog.save(context)
    }

    func testRoundTripToAnEmptyPhone() throws {
        let (_, source) = try makeContext()
        seed(source)
        var profile = Profile()
        profile.age = 41
        let file = try DataImport.parse(try export(source, profile: profile))
        let summary = DataImport.summary(of: file)
        XCTAssertEqual(summary.meals, 3)
        XCTAssertEqual(summary.photos, 1)
        XCTAssertEqual(summary.water, 1)
        XCTAssertEqual(summary.favorites, 1)
        XCTAssertEqual(summary.myFoods, 1)
        XCTAssertTrue(summary.hasProfile)

        let (_, target) = try makeContext()
        let store = ProfileStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        let result = try XCTUnwrap(DataImport.apply(file, replace: false, restoreProfile: true, context: target, profileStore: store))
        XCTAssertEqual(result.mealsAdded, 3)
        XCTAssertEqual(result.foodsAdded, 2)
        XCTAssertTrue(result.profileRestored)
        XCTAssertEqual(store.profile.age, 41)
        let entries = try target.fetch(FetchDescriptor<MealEntry>())
        let breakfast = try XCTUnwrap(entries.first { $0.meal == .breakfast })
        XCTAssertEqual(breakfast.photo, TestPhoto.red)
        XCTAssertEqual(breakfast.note, "Sunny")
        XCTAssertEqual(breakfast.foods.first?.quantity, 2)
        XCTAssertEqual(breakfast.foods.first?.per100g, banana.per100g)
        XCTAssertEqual(breakfast.dayKey, CivilDay.key(for: daysAgo(1)))
        XCTAssertTrue(try XCTUnwrap(entries.first { $0.meal == .lunch }).skipped)
        XCTAssertEqual(try target.fetchCount(FetchDescriptor<WaterSip>()), 1)
        XCTAssertEqual(try target.fetch(FetchDescriptor<FavoriteMeal>()).first?.foods.count, 1)
        XCTAssertEqual(try target.fetch(FetchDescriptor<PersonalFood>()).first?.foodID, -4242)
    }

    func testRestoringTwiceChangesNothing() throws {
        let (_, context) = try makeContext()
        seed(context)
        let file = try DataImport.parse(try export(context))
        let result = try XCTUnwrap(DataImport.apply(file, replace: false, restoreProfile: false, context: context))
        XCTAssertEqual(result.mealsAdded, 0)
        XCTAssertEqual(result.foodsAdded, 0)
        XCTAssertEqual(result.waterAdded, 0)
        XCTAssertEqual(result.favoritesAdded, 0)
        XCTAssertEqual(result.myFoodsAdded, 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<LoggedFood>()), 2)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<MealEntry>()), 3)
    }

    func testMergeAddsToAnOccupiedSlot() throws {
        let (_, source) = try makeContext()
        seed(source)
        let file = try DataImport.parse(try export(source))
        let (_, target) = try makeContext()
        MealLog.log([DraftFood(food: egg, portion: egg.portions[0])], meal: .breakfast, day: daysAgo(1), photo: nil,
                    method: "search", context: target)
        _ = try XCTUnwrap(DataImport.apply(file, replace: false, restoreProfile: false, context: target))
        let breakfasts = try target.fetch(FetchDescriptor<MealEntry>()).filter { $0.meal == .breakfast }
        XCTAssertEqual(breakfasts.count, 1, "one entry per day and slot")
        XCTAssertEqual(Set(breakfasts[0].foods.map(\.foodID)), [banana.id, egg.id])
    }

    func testReplaceRemovesWhatWasHere() throws {
        let (_, source) = try makeContext()
        seed(source)
        let file = try DataImport.parse(try export(source))
        let (_, target) = try makeContext()
        MealLog.log([DraftFood(food: egg, portion: egg.portions[0])], meal: .lunch, day: daysAgo(5), photo: nil,
                    method: "search", context: target)
        _ = try XCTUnwrap(DataImport.apply(file, replace: true, restoreProfile: false, context: target))
        let entries = try target.fetch(FetchDescriptor<MealEntry>())
        XCTAssertEqual(entries.count, 3)
        XCTAssertFalse(entries.contains { $0.foods.contains { $0.foodID == egg.id } })
    }

    func testReadsAVersionOneFile() throws {
        let json = #"{"meals":[{"date":"2026-11-02","meal":"lunch","loggedAt":"2026-11-02T12:00:00Z","foods":[{"foodID":1,"name":"Banana, raw","portion":"1 medium","quantity":1,"grams":118,"nutrients":{"calories":105,"fruit":0.708,"vegetables":0,"grains":0,"protein":0,"dairy":0,"saturatedFat":0,"addedSugar":0}}]}]}"#
        let file = try DataImport.parse(Data(json.utf8))
        let (_, context) = try makeContext()
        let result = try XCTUnwrap(DataImport.apply(file, replace: false, restoreProfile: false, context: context))
        XCTAssertEqual(result.mealsAdded, 1)
        let food = try XCTUnwrap(try context.fetch(FetchDescriptor<LoggedFood>()).first)
        XCTAssertEqual(food.gramsPerUnit, 118, accuracy: 0.01)
        XCTAssertEqual(food.per100g.fruit, 0.6, accuracy: 0.001)
        XCTAssertEqual(food.entry?.dayKey, 20261102)
    }

    func testRejectsOtherFiles() {
        XCTAssertThrowsError(try DataImport.parse(Data(#"{"hello":"world"}"#.utf8)))
        XCTAssertThrowsError(try DataImport.parse(Data("not json".utf8)))
    }
}

/// Favorites and recipes (#71).
@MainActor
final class FavoriteTests: XCTestCase {
    func testServingsScaleTheBasket() throws {
        let (_, context) = try makeContext()
        let favorite = try XCTUnwrap(FavoriteStore.save(
            name: "Fried rice", servings: 4,
            ingredients: FavoriteStore.ingredients(from: [DraftFood(food: rice, portion: rice.portions[0], quantity: 4),
                                                          DraftFood(food: egg, portion: .gram, quantity: 200)]),
            context: context))
        let drafts = FavoriteStore.drafts(for: favorite, servingsHad: 1.5, database: FoodDatabase(foods: [rice]))
        XCTAssertEqual(drafts.count, 2)
        XCTAssertEqual(drafts[0].quantity, 1.5)
        XCTAssertEqual(drafts[0].food.id, rice.id)
        XCTAssertEqual(drafts[1].quantity, 75, "grams round to whole grams")
        XCTAssertEqual(drafts[1].food.name, egg.name, "foods missing from the list come from the saved snapshot")
        XCTAssertEqual(drafts[1].food.per100g, egg.per100g)
    }

    func testPinnedFirst() throws {
        let (_, context) = try makeContext()
        let a = try XCTUnwrap(FavoriteStore.save(name: "A", servings: 1, ingredients: FavoriteStore.ingredients(from: [DraftFood(food: rice, portion: rice.portions[0])]), context: context))
        let b = try XCTUnwrap(FavoriteStore.save(name: "B", servings: 1, pinned: true, ingredients: FavoriteStore.ingredients(from: [DraftFood(food: egg, portion: egg.portions[0])]), context: context))
        XCTAssertEqual(FavoriteStore.ordered([a, b]).map(\.name), ["B", "A"])
    }

    func testNeedsANameAndFood() throws {
        let (_, context) = try makeContext()
        XCTAssertNil(FavoriteStore.save(name: "  ", servings: 1, ingredients: FavoriteStore.ingredients(from: [DraftFood(food: rice, portion: rice.portions[0])]), context: context))
        XCTAssertNil(FavoriteStore.save(name: "Empty", servings: 1, ingredients: [], context: context))
    }
}

/// Personal foods (#72).
@MainActor
final class PersonalFoodTests: XCTestCase {
    func testLabelPerServingBecomesPer100g() {
        let bar = PersonalFood(foodID: -77, name: "Oat bar")
        bar.group = .grains
        bar.groupAmount = 1
        bar.servingLabel = "1 bar"
        bar.servingGrams = 40
        bar.calories = 180
        bar.addedSugar = 8
        let food = bar.food
        XCTAssertEqual(food.id, -77)
        XCTAssertEqual(food.defaultPortion, Portion(label: "1 bar", grams: 40))
        XCTAssertEqual(food.per100g.calories, 450, accuracy: 0.001)
        XCTAssertEqual(food.per100g.grains, 2.5, accuracy: 0.001)
        XCTAssertEqual(food.group, .grains)
        let draft = DraftFood(food: food, portion: food.defaultPortion, quantity: 1)
        XCTAssertEqual(draft.nutrients.addedSugar, 8, accuracy: 0.001)
    }

    func testMatchesNamesLoosely() {
        let f = PersonalFood(foodID: -1, name: "Lola’s Crème Ube Bar")
        XCTAssertTrue(f.matches("ube"))
        XCTAssertTrue(f.matches("creme bar"))
        XCTAssertFalse(f.matches("banana"))
    }

    func testNewIDsAreNegativeAndUnique() {
        let existing = (0..<20).map { PersonalFood(foodID: -1000 - $0, name: "\($0)") }
        let id = PersonalFood.newFoodID(existing: existing)
        XCTAssertLessThan(id, 0)
        XCTAssertFalse(existing.contains { $0.foodID == id })
    }

    func testLoggedPersonalFoodComesBackFromItsSnapshot() throws {
        let (_, context) = try makeContext()
        let bar = PersonalFood(foodID: -88, name: "Ube bar")
        bar.group = .grains
        bar.groupAmount = 1
        let logged = try XCTUnwrap(MealLog.log([DraftFood(food: bar.food, portion: bar.food.defaultPortion)], meal: .morningSnack,
                                               day: .now, photo: nil, method: "search", context: context))
        let food = Food.snapshot(of: try XCTUnwrap(logged.foods.first))
        XCTAssertEqual(food.id, -88)
        XCTAssertEqual(food.name, "Ube bar")
        XCTAssertEqual(food.group, .grains)
    }
}

/// Weekly observations (#73).
@MainActor
final class WeeklyObservationTests: XCTestCase {
    private func log(_ foods: [Food], _ meal: Meal, _ day: Int, _ context: ModelContext) {
        MealLog.log(foods.map { DraftFood(food: $0, portion: $0.portions[0]) }, meal: meal, day: daysAgo(day), photo: nil,
                    method: "search", context: context)
    }

    func testQuietWithFewerThanThreeDays() throws {
        let (_, context) = try makeContext()
        log([spinach], .lunch, 0, context)
        log([spinach], .lunch, 1, context)
        XCTAssertTrue(WeeklyObservations.make(entries: try context.fetch(FetchDescriptor<MealEntry>())).isEmpty)
    }

    func testCountsOnlyLoggedDaysAndShowsAtMostTwo() throws {
        let (_, context) = try makeContext()
        for day in [0, 1, 3, 5] { log([spinach, rice, egg], .lunch, day, context) }
        log([banana], .breakfast, 1, context)
        let notes = WeeklyObservations.make(entries: try context.fetch(FetchDescriptor<MealEntry>()), waterDays: [])
        XCTAssertLessThanOrEqual(notes.count, 2)
        XCTAssertFalse(notes.isEmpty)
        let text = notes.map(\.text).joined(separator: " ")
        XCTAssertTrue(text.contains("every day you logged") || text.contains("lunches"), text)
        XCTAssertFalse(text.lowercased().contains("missed"))
        XCTAssertTrue(notes.allSatisfy { !$0.entryIDs.isEmpty || $0.icon == .water || $0.id.hasPrefix("quiet") })
    }

    func testOlderDaysDontCount() throws {
        let (_, context) = try makeContext()
        for day in [8, 9, 10, 11] { log([spinach], .dinner, day, context) }
        XCTAssertTrue(WeeklyObservations.make(entries: try context.fetch(FetchDescriptor<MealEntry>())).isEmpty)
    }

    func testPlurals() {
        XCTAssertEqual(WeeklyObservations.plural(.lunch), "lunches")
        XCTAssertEqual(WeeklyObservations.plural(.morningSnack), "morning snacks")
        XCTAssertEqual(WeeklyObservations.plural(.dinner), "dinners")
    }
}
