import XCTest
import SwiftData
import UIKit
@testable import Nouri

/// Integration tests against a real (in-memory) SwiftData store: logging, undo, moving, travel, export (#31).
@MainActor
final class PersistenceTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() async throws {
        container = try NouriStore.makeContainer(inMemory: true)
    }

    private let banana = Food(id: 1, name: "Banana, raw", synonyms: [], category: "Fruit", foodType: "", sizeTemplate: "",
                              priority: 4, per100g: Nutrients(calories: 89, fruit: 0.6),
                              portions: [Portion(label: "1 medium", grams: 118)], simplifiedName: "banana")

    private func draft() -> DraftFood { DraftFood(food: banana, portion: banana.portions[0]) }
    private func allEntries() -> [MealEntry] { (try? context.fetch(FetchDescriptor<MealEntry>())) ?? [] }

    func testLogThenUndoRemovesNewMeal() throws {
        let logged = try XCTUnwrap(MealLog.log([draft()], meal: .lunch, day: .now, photo: nil, method: "search", context: context))
        XCTAssertEqual(allEntries().count, 1)
        XCTAssertTrue(MealLog.undo(logged.undo, context: context))
        XCTAssertTrue(allEntries().isEmpty)
    }

    func testUndoKeepsEarlierNoteAndPhoto() throws {
        // A note-only meal (e.g. left after photo clean-up) must survive Undo of a later add (#21).
        let entry = MealLog.entry(for: .dinner, on: .now, context: context)
        entry.note = "Grandma's soup"
        entry.photo = Data([1, 2, 3])
        XCTAssertTrue(MealLog.save(context))

        let logged = try XCTUnwrap(MealLog.log([draft()], meal: .dinner, day: .now, photo: Data([9, 9]), note: "seconds",
                                               method: "photoTag", context: context))
        XCTAssertEqual(entry.photo, Data([9, 9]))
        XCTAssertTrue(MealLog.undo(logged.undo, context: context))

        let remaining = allEntries()
        XCTAssertEqual(remaining.count, 1)
        XCTAssertEqual(remaining.first?.note, "Grandma's soup")
        XCTAssertEqual(remaining.first?.photo, Data([1, 2, 3]))
        XCTAssertTrue(remaining.first?.foods.isEmpty ?? false)
    }

    func testNewPhotoClearsOldTags() throws {
        var tagged = draft()
        tagged.tag = CGPoint(x: 0.3, y: 0.4)
        _ = try XCTUnwrap(MealLog.log([tagged], meal: .breakfast, day: .now, photo: Data([1]), method: "photoTag", context: context))
        _ = try XCTUnwrap(MealLog.log([draft()], meal: .breakfast, day: .now, photo: Data([2]), method: "photoTag", context: context))
        let foods = allEntries().first?.foods ?? []
        XCTAssertEqual(foods.count, 2)
        XCTAssertTrue(foods.allSatisfy { $0.tag == nil }, "tags from the first picture must not sit on the second (#38)")
    }

    func testMealKeepsItsDateAcrossTimeZones() throws {
        // Logged for 1 May in Manila, viewed in Los Angeles (#20).
        var manila = Calendar(identifier: .gregorian)
        manila.timeZone = TimeZone(identifier: "Asia/Manila")!
        var la = Calendar(identifier: .gregorian)
        la.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let mayFirstManila = manila.date(from: DateComponents(year: 2026, month: 5, day: 1, hour: 8))!

        let entry = MealEntry(day: mayFirstManila, meal: .breakfast)
        entry.day = manila.startOfDay(for: mayFirstManila)
        entry.dayKey = 0  // as saved by an older version
        context.insert(entry)
        DayMigration.run(context: context, calendar: manila)
        XCTAssertEqual(entry.dayKey, 20260501)

        DayMigration.run(context: context, calendar: la)
        XCTAssertEqual(entry.dayKey, 20260501)
        XCTAssertEqual(entry.day, la.date(from: DateComponents(year: 2026, month: 5, day: 1)))
        XCTAssertEqual(CivilDay.key(for: entry.day, calendar: la), 20260501)
    }

    func testSplitMealsAreJoined() {
        let a = MealEntry(day: .now, meal: .lunch)
        let b = MealEntry(day: .now, meal: .lunch)
        a.note = "first"
        b.note = "second"
        b.photo = Data([7])
        context.insert(a)
        context.insert(b)
        DayMigration.run(context: context)
        let left = allEntries()
        XCTAssertEqual(left.count, 1)
        XCTAssertEqual(left.first?.note, "first\nsecond")
        XCTAssertEqual(left.first?.photo, Data([7]))
    }

    func testSplitMealsWithTwoPhotosStaySeparate() {
        let a = MealEntry(day: .now, meal: .lunch)
        let b = MealEntry(day: .now, meal: .lunch)
        a.photo = Data([1])
        b.photo = Data([2])
        context.insert(a)
        context.insert(b)
        DayMigration.run(context: context)
        XCTAssertEqual(allEntries().count, 2, "never drop a photo to merge")
    }

    func testJSONExportKeepsPhotoOnlyAndSkippedMeals() throws {
        XCTAssertTrue(MealLog.logPhotoOnly(photo: Data([5, 6]), note: "Picnic", itemCount: 4, meal: .lunch, day: .now, context: context))
        XCTAssertTrue(MealLog.skip(.breakfast, day: .now, context: context))
        XCTAssertNotNil(WaterLog.add(context: context))
        XCTAssertNotNil(WaterLog.add(.glass, context: context))
        let water = (try? context.fetch(FetchDescriptor<WaterSip>())) ?? []
        let data = try DataExport.makeData(entries: allEntries(), water: water, profile: Profile())
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["schemaVersion"] as? Int, 3)
        let splashes = try XCTUnwrap(json["water"] as? [[String: Any]])
        XCTAssertEqual(splashes.count, 2)
        XCTAssertEqual(splashes.compactMap { $0["milliliters"] as? Double }, [250])
        let meals = try XCTUnwrap(json["meals"] as? [[String: Any]])
        let lunch = try XCTUnwrap(meals.first { $0["meal"] as? String == "lunch" })
        XCTAssertEqual(lunch["note"] as? String, "Picnic")
        XCTAssertEqual(lunch["itemCount"] as? Int, 4)
        XCTAssertEqual(lunch["photoJPEG"] as? String, Data([5, 6]).base64EncodedString())
        let breakfast = try XCTUnwrap(meals.first { $0["meal"] as? String == "breakfast" })
        XCTAssertEqual(breakfast["skipped"] as? Bool, true)
    }
}

/// Water (#49): a tap is enough, an amount is optional, and a splash can be taken back.
@MainActor
final class WaterTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() async throws {
        container = try NouriStore.makeContainer(inMemory: true)
    }

    private func all() -> [WaterSip] { (try? context.fetch(FetchDescriptor<WaterSip>())) ?? [] }

    func testTapNeedsNoAmount() throws {
        let sip = try XCTUnwrap(WaterLog.add(context: context))
        XCTAssertEqual(sip.milliliters, 0)
        XCTAssertEqual(sip.dayKey, CivilDay.key(for: .now))
    }

    func testLongPressAmount() throws {
        let sip = try XCTUnwrap(WaterLog.add(.bottle, context: context))
        XCTAssertEqual(sip.milliliters, 500)
    }

    func testTakeBackRemovesOnlyTheLatestOfThatDay() throws {
        let yesterday = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: -1, to: .now))
        WaterLog.add(at: yesterday, context: context)
        WaterLog.add(at: Date.now.addingTimeInterval(-60), context: context)
        let latest = try XCTUnwrap(WaterLog.add(.glass, context: context))
        let today = CivilDay.key(for: .now)
        XCTAssertTrue(WaterLog.removeLast(on: today, from: all(), context: context))
        let left = all()
        XCTAssertEqual(left.count, 2)
        XCTAssertFalse(left.contains { $0.id == latest.id })
        XCTAssertEqual(WaterLog.sips(on: today, in: left).count, 1)
    }

    func testTakeBackOnEmptyDayDoesNothing() {
        XCTAssertFalse(WaterLog.removeLast(on: CivilDay.key(for: .now), from: all(), context: context))
    }

    func testAmountLabels() {
        XCTAssertEqual(WaterAmount.format(250, units: .metric), "250 ml")
        XCTAssertEqual(WaterAmount.format(1000, units: .metric), "1 L")
        XCTAssertEqual(WaterAmount.format(250, units: .imperial), "8 oz")
    }

    func testDropFillsTowardEnoughAndStopsAtOne() throws {
        var profile = Profile()
        profile.sex = .female
        profile.age = 34
        let enough = WaterLog.enough(for: profile)
        XCTAssertEqual(enough, 2200)
        for _ in 0..<4 { WaterLog.add(context: context) }
        XCTAssertEqual(WaterLog.progress(all(), enough: enough), 1000 / 2200, accuracy: 0.001, "a plain tap counts as a glass")
        WaterLog.add(.bigBottle, context: context)
        WaterLog.add(.bigBottle, context: context)
        XCTAssertEqual(WaterLog.progress(all(), enough: enough), 1)
    }

    func testEnoughFollowsLifeStageAndAge() {
        var p = Profile()
        p.sex = .female
        p.age = 30
        p.lifeStage = .breastfeeding
        XCTAssertEqual(WaterLog.enough(for: p), 3100)
        p.sex = .male
        XCTAssertEqual(WaterLog.enough(for: p), 3000, "life stage applies only where it can")
        p.age = 7
        XCTAssertEqual(WaterLog.enough(for: p), 1200)
    }

    func testWaterReminderSlotsFitTheNotificationLimit() {
        let ids = ReminderScheduler.allWaterIdentifiers
        XCTAssertEqual(Set(ids).count, ids.count)
        XCTAssertLessThanOrEqual(ids.count + Meal.allCases.count, 64, "iOS keeps at most 64 pending notifications")
        XCTAssertFalse(ReminderScheduler.waterLines.isEmpty)
    }
}

@MainActor
final class ExportAndLockTests: XCTestCase {
    func testPDFSplitKeepsEveryLine() {
        let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 8.5)]
        let lines = (1...400).map { "Food \($0) — 1 cup" }
        let pieces = PDFExport.split(lines.joined(separator: "\n"), width: 186, maxHeight: 600, attrs: attrs)
        XCTAssertGreaterThan(pieces.count, 1)
        XCTAssertEqual(pieces.joined(separator: "\n"), lines.joined(separator: "\n"))
        for piece in pieces { XCTAssertLessThanOrEqual(PDFExport.measure(piece, width: 186, attrs: attrs), 600) }
    }

    func testPasswordVerifierIsSaltedAndChecks() throws {
        let storage = MemoryStorage()
        let vault = PasswordVault(storage: storage)
        XCTAssertTrue(vault.set("plum"))
        XCTAssertTrue(vault.verify("plum"))
        XCTAssertFalse(vault.verify("pear"))
        let first = try XCTUnwrap(storage.read())
        XCTAssertTrue(vault.set("plum"))
        XCTAssertNotEqual(storage.read(), first, "a new random salt each time")
    }

    func testRepeatedWrongPasswordsWait() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "nouri.tests.lock"))
        defaults.removePersistentDomain(forName: "nouri.tests.lock")
        let store = ProfileStore(defaults: defaults, vault: PasswordVault(storage: MemoryStorage()))
        XCTAssertTrue(store.setPassword("plum"))
        store.isUnlocked = false
        let now = Date()
        for _ in 0..<5 { XCTAssertEqual(store.attemptUnlock("nope", now: now), .wrong) }
        if case .waitUntil = store.attemptUnlock("plum", now: now) {} else { XCTFail("should be waiting") }
        XCTAssertEqual(store.attemptUnlock("plum", now: now.addingTimeInterval(31)), .unlocked)
    }
}
