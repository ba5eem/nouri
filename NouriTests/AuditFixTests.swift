import XCTest
import SwiftData
import CoreGraphics
@testable import Nouri

private let apple = Food(id: 11, name: "Apple, raw", synonyms: [], category: "Fruit", foodType: "", sizeTemplate: "",
                         priority: 1, per100g: Nutrients(calories: 52, fruit: 0.8),
                         portions: [Portion(label: "1 medium", grams: 180)], simplifiedName: "apple")
private let kale = Food(id: 12, name: "Kale, raw", synonyms: [], category: "Vegetables", foodType: "", sizeTemplate: "",
                        priority: 1, per100g: Nutrients(calories: 35, vegetables: 1.5),
                        portions: [Portion(label: "1 cup", grams: 20)], simplifiedName: "kale")

/// Fixes from the audit issues #78–#89.
@MainActor
final class AuditFixTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() async throws {
        container = try NouriStore.makeContainer(inMemory: true)
    }

    private func entries() -> [MealEntry] { (try? context.fetch(FetchDescriptor<MealEntry>())) ?? [] }

    private func export(profile: Profile = Profile()) throws -> Data {
        try DataExport.makeData(entries: entries(), water: try context.fetch(FetchDescriptor<WaterSip>()),
                                favorites: try context.fetch(FetchDescriptor<FavoriteMeal>()),
                                myFoods: try context.fetch(FetchDescriptor<PersonalFood>()), profile: profile)
    }

    // MARK: #78

    func testShapeSeedsAcceptNegativeIDs() {
        XCTAssertEqual(42.shapeSeed, 42, "catalog foods keep the seed they always had")
        XCTAssertEqual(0.shapeSeed, 0)
        XCTAssertEqual((-1).shapeSeed, UInt64.max)
        XCTAssertEqual(Int.min.shapeSeed, UInt64(Int64.max) + 1)
        XCTAssertEqual((-4242).shapeSeed, (-4242).shapeSeed, "stable")
        XCTAssertNotEqual((-4242).shapeSeed, (-4243).shapeSeed)
    }

    // MARK: #79

    func testReadsTheFirstExportFormat() throws {
        // The very first exports wrote `day` as a moment and had no schemaVersion.
        let json = #"""
        {"app":"Nouri","exportedAt":"2026-06-01T10:00:00Z","profile":{},
         "meals":[{"day":"2026-05-30T12:00:00Z","meal":"lunch","loggedAt":"2026-05-30T12:30:00Z",
                   "foods":[{"foodID":11,"name":"Apple, raw","portion":"1 medium","quantity":1,"eatenFraction":1,"grams":180,
                             "nutrients":{"calories":93.6,"fruit":1.44,"vegetables":0,"grains":0,"protein":0,"dairy":0,"saturatedFat":0,"addedSugar":0}}]}]}
        """#
        let plan = try DataImport.parse(Data(json.utf8))
        XCTAssertEqual(plan.version, 1)
        XCTAssertEqual(plan.meals.count, 1)
        XCTAssertEqual(plan.invalid, 0)
        XCTAssertTrue(plan.usedPhoneTimeZone, "the preview has to say days were read in this phone's zone")
        let result = try XCTUnwrap(DataImport.apply(plan, replace: false, restoreProfile: false, context: context))
        XCTAssertEqual(result.mealsAdded, 1)
        let food = try XCTUnwrap(entries().first?.foods.first)
        XCTAssertEqual(food.gramsPerUnit, 180, accuracy: 0.01)
        XCTAssertEqual(food.per100g.fruit, 0.8, accuracy: 0.001)
    }

    func testRejectsNewerVersionsAndOtherFiles() {
        XCTAssertThrowsError(try DataImport.parse(Data(#"{"app":"Nouri","schemaVersion":99,"meals":[]}"#.utf8))) { error in
            XCTAssertEqual(error as? DataImport.ImportError, .newerVersion(99))
        }
        XCTAssertThrowsError(try DataImport.parse(Data(#"{"app":"Other","meals":[]}"#.utf8)))
        XCTAssertThrowsError(try DataImport.parse(Data("{".utf8)))
    }

    func testBadRecordsAreCountedNotKept() throws {
        let json = #"""
        {"app":"Nouri","schemaVersion":4,"meals":[
          {"date":"2026-02-30","meal":"lunch","foods":[]},
          {"date":"2026-03-01","meal":"brunch","foods":[]},
          {"date":"2026-03-02","meal":"lunch","foods":[{"foodID":1,"portion":"g","quantity":-5,"per100g":{}}]},
          {"date":"2026-03-03","meal":"lunch","photoJPEG":"%%%not base64%%%","foods":[]},
          {"date":"2026-03-04","meal":"lunch","note":"Soup","foods":[]},
          {"nonsense":true}
        ],"water":[{"date":"2026-03-04","at":"2026-03-04T08:00:00Z","milliliters":-5}]}
        """#
        let plan = try DataImport.parse(Data(json.utf8))
        XCTAssertEqual(plan.meals.map(\.dayKey), [20260304])
        XCTAssertEqual(plan.invalid, 6)
        let summary = DataImport.summary(of: plan)
        XCTAssertEqual(summary.meals, 1, "the preview counts only what can be restored")
        XCTAssertEqual(summary.invalid, 6)
        let result = try XCTUnwrap(DataImport.apply(plan, replace: false, restoreProfile: false, context: context))
        XCTAssertEqual(result.invalid, 6)
        XCTAssertEqual(result.mealsAdded, 1)
    }

    func testAnEmptyOrUnreadableBackupNeverReplacesTheDiary() throws {
        MealLog.log([DraftFood(food: apple, portion: apple.portions[0])], meal: .lunch, day: .now, photo: nil,
                    method: "search", context: context)
        let unreadable = try DataImport.parse(Data(#"{"app":"Nouri","schemaVersion":4,"meals":[{"date":"bad","meal":"lunch"}]}"#.utf8))
        XCTAssertFalse(unreadable.canReplace)
        XCTAssertNil(DataImport.apply(unreadable, replace: true, restoreProfile: false, context: context))
        let empty = try DataImport.parse(Data(#"{"app":"Nouri","schemaVersion":4,"meals":[],"water":[]}"#.utf8))
        XCTAssertFalse(empty.hasRecords)
        XCTAssertNil(DataImport.apply(empty, replace: true, restoreProfile: false, context: context))
        XCTAssertEqual(entries().count, 1, "the diary is untouched")
    }

    func testPreviewMatchesTheResult() throws {
        MealLog.log([DraftFood(food: apple, portion: apple.portions[0])], meal: .lunch, day: .now, photo: nil,
                    method: "search", context: context)
        WaterLog.add(.glass, context: context)
        let plan = try DataImport.parse(try export())
        MealLog.log([DraftFood(food: kale, portion: kale.portions[0])], meal: .dinner, day: .now, photo: nil,
                    method: "search", context: context)
        let other = try NouriStore.makeContainer(inMemory: true)
        let preview = DataImport.preview(plan, replace: false, context: other.mainContext)
        let result = try XCTUnwrap(DataImport.apply(plan, replace: false, restoreProfile: false, context: other.mainContext))
        XCTAssertEqual(preview, result)
        let again = DataImport.preview(plan, replace: false, context: other.mainContext)
        XCTAssertEqual(again.mealsAdded + again.foodsAdded + again.waterAdded, 0)
        XCTAssertEqual(again.skipped, 2)
    }

    func testProfileIsLeftAloneWhenNothingIsRestored() throws {
        let store = ProfileStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        store.profile.age = 30
        let empty = try DataImport.parse(Data(#"{"app":"Nouri","schemaVersion":4,"profile":{"age":70},"meals":[]}"#.utf8))
        XCTAssertNil(DataImport.apply(empty, replace: true, restoreProfile: true, context: context, profileStore: store))
        XCTAssertEqual(store.profile.age, 30)
    }

    // MARK: #80

    func testWaterKeepsItsExportedCalendarDate() throws {
        // A late-night splash exported as 3 March, read on a phone whose zone puts that moment on 4 March.
        let json = #"{"app":"Nouri","schemaVersion":4,"water":[{"date":"2026-03-03","at":"2026-03-04T05:30:00Z"}]}"#
        let plan = try DataImport.parse(Data(json.utf8))
        XCTAssertEqual(plan.water.first?.dayKey, 20260303)
        XCTAssertFalse(plan.usedPhoneTimeZone)
        _ = try XCTUnwrap(DataImport.apply(plan, replace: false, restoreProfile: false, context: context))
        XCTAssertEqual(try context.fetch(FetchDescriptor<WaterSip>()).first?.dayKey, 20260303)
    }

    func testSeparateSplashesStaySeparateAndRestoreIsRepeatable() throws {
        let json = #"""
        {"app":"Nouri","schemaVersion":4,"water":[
          {"date":"2026-03-03","at":"2026-03-03T08:00:00Z","milliliters":250},
          {"date":"2026-03-03","at":"2026-03-03T08:00:00Z","milliliters":250},
          {"date":"2026-03-03","at":"2026-03-03T08:00:00Z","milliliters":500}]}
        """#
        let plan = try DataImport.parse(Data(json.utf8))
        XCTAssertEqual(try XCTUnwrap(DataImport.apply(plan, replace: false, restoreProfile: false, context: context)).waterAdded, 3)
        XCTAssertEqual(try XCTUnwrap(DataImport.apply(plan, replace: false, restoreProfile: false, context: context)).waterAdded, 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<WaterSip>()), 3)
    }

    func testDifferentRecipesWithTheSameNameAreBothKept() throws {
        FavoriteStore.save(name: "Bowl", servings: 1, ingredients: FavoriteStore.ingredients(from: [DraftFood(food: apple, portion: apple.portions[0])]),
                           context: context)
        let source = try NouriStore.makeContainer(inMemory: true)
        FavoriteStore.save(name: "Bowl", servings: 1, ingredients: FavoriteStore.ingredients(from: [DraftFood(food: kale, portion: kale.portions[0])]),
                           context: source.mainContext)
        let data = try DataExport.makeData(entries: [], favorites: try source.mainContext.fetch(FetchDescriptor<FavoriteMeal>()), profile: Profile())
        let plan = try DataImport.parse(data)
        let first = try XCTUnwrap(DataImport.apply(plan, replace: false, restoreProfile: false, context: context))
        XCTAssertEqual(first.favoritesAdded, 1)
        XCTAssertEqual(first.keptBoth, 1)
        XCTAssertEqual(Set(try context.fetch(FetchDescriptor<FavoriteMeal>()).map(\.name)), ["Bowl", "Bowl" + DataImport.fromBackup])
        XCTAssertEqual(try XCTUnwrap(DataImport.apply(plan, replace: false, restoreProfile: false, context: context)).favoritesAdded, 0)
    }

    func testPersonalFoodIDConflictsAreRemappedEverywhere() throws {
        let mine = PersonalFood(foodID: -5, name: "Granola")
        mine.servingGrams = 40
        context.insert(mine)
        _ = MealLog.save(context)

        let source = try NouriStore.makeContainer(inMemory: true)
        let theirs = PersonalFood(foodID: -5, name: "Lola’s ube bar")
        theirs.servingGrams = 50
        theirs.calories = 200
        source.mainContext.insert(theirs)
        MealLog.log([DraftFood(food: theirs.food, portion: theirs.food.defaultPortion)], meal: .afternoonSnack, day: .now, photo: nil,
                    method: "search", context: source.mainContext)
        let data = try DataExport.makeData(entries: try source.mainContext.fetch(FetchDescriptor<MealEntry>()),
                                           myFoods: [theirs], profile: Profile())
        let plan = try DataImport.parse(data)
        let result = try XCTUnwrap(DataImport.apply(plan, replace: false, restoreProfile: false, context: context))
        XCTAssertEqual(result.myFoodsAdded, 1)
        let foods = try context.fetch(FetchDescriptor<PersonalFood>())
        let ube = try XCTUnwrap(foods.first { $0.name == "Lola’s ube bar" })
        XCTAssertNotEqual(ube.foodID, -5, "-5 already means Granola here")
        XCTAssertEqual(entries().first?.foods.first?.foodID, ube.foodID, "the meal follows the new ID")
        XCTAssertEqual(entries().first?.foods.first?.name, "Lola’s ube bar", "the meal keeps its snapshot")
        let again = try XCTUnwrap(DataImport.apply(plan, replace: false, restoreProfile: false, context: context))
        XCTAssertEqual(again.myFoodsAdded + again.foodsAdded + again.mealsAdded, 0)
    }

    // MARK: #83

    func testPinsNeverLandOnADifferentPhoto() throws {
        var tagged = DraftFood(food: apple, portion: apple.portions[0])
        tagged.tag = CGPoint(x: 0.2, y: 0.3)
        let source = try NouriStore.makeContainer(inMemory: true)
        MealLog.log([tagged], meal: .lunch, day: .now, photo: TestPhoto.red, method: "photoTag", context: source.mainContext)
        let plan = try DataImport.parse(try DataExport.makeData(entries: try source.mainContext.fetch(FetchDescriptor<MealEntry>()),
                                                                profile: Profile()))
        // This phone already has a different photo for that lunch.
        MealLog.log([], meal: .lunch, day: .now, photo: TestPhoto.blue, method: "photoOnly", context: context)
        let preview = DataImport.preview(plan, replace: false, context: context)
        XCTAssertEqual(preview.pinsLeftOff, 1)
        let result = try XCTUnwrap(DataImport.apply(plan, replace: false, restoreProfile: false, context: context))
        XCTAssertEqual(result.pinsLeftOff, 1)
        let lunch = try XCTUnwrap(entries().first)
        XCTAssertEqual(lunch.photo, TestPhoto.blue)
        XCTAssertNil(lunch.foods.first?.tag)

        // Restored onto an empty slot, the photo comes along and so do its pins.
        let fresh = try NouriStore.makeContainer(inMemory: true)
        _ = try XCTUnwrap(DataImport.apply(plan, replace: false, restoreProfile: false, context: fresh.mainContext))
        let restored = try XCTUnwrap(try fresh.mainContext.fetch(FetchDescriptor<MealEntry>()).first)
        XCTAssertEqual(restored.photo, TestPhoto.red)
        XCTAssertEqual(restored.foods.first?.tag, CGPoint(x: 0.2, y: 0.3))
    }

    // MARK: #82

    func testUndoBringsBackTheOldPhotoWithItsPins() throws {
        var tagged = DraftFood(food: apple, portion: apple.portions[0])
        tagged.tag = CGPoint(x: 0.4, y: 0.5)
        _ = try XCTUnwrap(MealLog.log([tagged], meal: .dinner, day: .now, photo: Data([1]), method: "photoTag", context: context))
        let second = try XCTUnwrap(MealLog.log([DraftFood(food: kale, portion: kale.portions[0])], meal: .dinner, day: .now,
                                               photo: Data([2]), method: "photoTag", context: context))
        let dinner = try XCTUnwrap(entries().first)
        XCTAssertNil(dinner.foods.first { $0.foodID == apple.id }?.tag, "the new photo clears old pins (#38)")
        XCTAssertTrue(MealLog.undo(second.undo, context: context))
        XCTAssertEqual(dinner.photo, Data([1]))
        XCTAssertEqual(dinner.foods.count, 1)
        XCTAssertEqual(dinner.foods.first?.tag, CGPoint(x: 0.4, y: 0.5))
    }

    func testUndoLeavesALaterPhotoAlone() throws {
        _ = try XCTUnwrap(MealLog.log([DraftFood(food: apple, portion: apple.portions[0])], meal: .dinner, day: .now,
                                      photo: Data([1]), method: "photoTag", context: context))
        let second = try XCTUnwrap(MealLog.log([DraftFood(food: kale, portion: kale.portions[0])], meal: .dinner, day: .now,
                                               photo: Data([2]), method: "photoTag", context: context))
        let dinner = try XCTUnwrap(entries().first)
        dinner.photo = Data([3])
        _ = MealLog.save(context)
        XCTAssertTrue(MealLog.undo(second.undo, context: context))
        XCTAssertEqual(dinner.photo, Data([3]))
    }

    // MARK: #84

    func testSkipNeverHidesAPhotoOrNote() throws {
        XCTAssertTrue(MealLog.logPhotoOnly(photo: Data([7]), note: "", itemCount: 1, meal: .breakfast, day: .now, context: context))
        XCTAssertFalse(MealLog.skip(.breakfast, day: .now, context: context))
        let lunch = MealLog.entry(for: .lunch, on: .now, context: context)
        lunch.note = "Leftover curry"
        _ = MealLog.save(context)
        XCTAssertFalse(MealLog.skip(.lunch, day: .now, context: context))
        XCTAssertTrue(entries().allSatisfy { !$0.skipped })
        XCTAssertTrue(MealLog.skip(.dinner, day: .now, context: context), "an empty slot can still be skipped")
        let dinner = try XCTUnwrap(entries().first { $0.meal == .dinner })
        XCTAssertTrue(dinner.skipped)
        XCTAssertTrue(MealLog.unskip(dinner, context: context))
        XCTAssertNil(entries().first { $0.meal == .dinner })
    }

    // MARK: #85

    func testDayEvidenceKeepsGapsApartFromZeros() throws {
        let key = CivilDay.key(for: .now)
        XCTAssertEqual(DayEvidence(dayKey: key, entries: entries()).kind, .nothing)
        MealLog.skip(.breakfast, day: .now, context: context)
        XCTAssertEqual(DayEvidence(dayKey: key, entries: entries()).kind, .skippedOnly)
        MealLog.logPhotoOnly(photo: Data([1]), note: "", itemCount: 0, meal: .lunch, day: .now, context: context)
        XCTAssertEqual(DayEvidence(dayKey: key, entries: entries()).kind, .noAmounts)
        let water = Food(id: 99, name: "Water", synonyms: [], category: "Beverages", foodType: "", sizeTemplate: "",
                         priority: 0, per100g: Nutrients(), portions: [Portion(label: "1 cup", grams: 240)], simplifiedName: "")
        MealLog.log([DraftFood(food: water, portion: water.portions[0])], meal: .dinner, day: .now, photo: nil,
                    method: "search", context: context)
        let day = DayEvidence(dayKey: key, entries: entries())
        XCTAssertEqual(day.kind, .foods, "a recorded zero is still a record")
        XCTAssertEqual(day.total.calories, 0)
        XCTAssertEqual(day.slotsWithoutAmounts, 1)
        XCTAssertEqual(day.skippedSlots, 1)

        let average = DayEvidence.average(of: [day, DayEvidence(kind: .nothing), DayEvidence(kind: .noAmounts)])
        XCTAssertEqual(average.days, 1, "days without amounts aren't averaged in as zeros")
    }

    // MARK: #86

    func testSmallBitsAddUpForWeeklyNotes() throws {
        // A sprinkle of kale at three meals a day: each well under the presence amount, together over it.
        let pinch = DraftFood(food: kale, portion: .gram, quantity: 3)  // 0.045 cup-eq each
        for day in 0..<4 {
            let date = Calendar.current.date(byAdding: .day, value: -day, to: .now)!
            for meal in [Meal.breakfast, .lunch, .dinner] {
                MealLog.log([pinch], meal: meal, day: date, photo: nil, method: "search", context: context)
            }
        }
        XCTAssertTrue(WeeklyObservations.groups(in: pinch.nutrients).isEmpty)
        XCTAssertEqual(WeeklyObservations.daysWith(.vegetables, in: entries()).count, 4)
    }

    func testUntouchedFoodsArentRegulars() throws {
        for day in 0..<4 {
            let date = Calendar.current.date(byAdding: .day, value: -day, to: .now)!
            let logged = try XCTUnwrap(MealLog.log([DraftFood(food: apple, portion: apple.portions[0])], meal: .lunch, day: date,
                                                   photo: nil, method: "search", context: context))
            logged.foods.first?.eatenFraction = 0
            MealLog.log([DraftFood(food: kale, portion: kale.portions[0])], meal: .dinner, day: date, photo: nil,
                        method: "search", context: context)
        }
        _ = MealLog.save(context)
        let notes = WeeklyObservations.make(entries: entries())
        XCTAssertFalse(notes.contains { $0.text.contains("Apple") }, notes.map(\.text).joined(separator: " | "))
    }

    // MARK: #89

    func testStaleUndoKeepsALaterEdit() throws {
        let logged = try XCTUnwrap(MealLog.log([DraftFood(food: apple, portion: apple.portions[0])], meal: .lunch, day: .now,
                                               photo: nil, note: "Picnic", method: "search", context: context))
        let lunch = try XCTUnwrap(entries().first)
        lunch.note = "Picnic in the park"
        MealLog.log([DraftFood(food: kale, portion: kale.portions[0])], meal: .lunch, day: .now, photo: nil,
                    method: "search", context: context)
        XCTAssertTrue(MealLog.undo(logged.undo, context: context))
        XCTAssertEqual(lunch.note, "Picnic in the park", "a later edit survives an old Undo")
        XCTAssertEqual(lunch.foods.map(\.foodID), [kale.id], "only the undone write's food goes")
        XCTAssertFalse(lunch.isDeleted)
    }

    // MARK: #81

    func testOnlyAFinishedShareCountsAsABackup() {
        XCTAssertTrue(BackupShare.counts(completed: true, error: nil))
        XCTAssertFalse(BackupShare.counts(completed: false, error: nil))
        XCTAssertFalse(BackupShare.counts(completed: true, error: CocoaError(.fileWriteUnknown)))
        XCTAssertTrue(BackupShare.message(completed: false, activity: nil).contains("no backup was made"))
    }
}
