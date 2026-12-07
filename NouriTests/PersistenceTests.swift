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
        container = try ModelContainer(for: MealEntry.self, LoggedFood.self, UsageEvent.self,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true))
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
        let data = try DataExport.makeData(entries: allEntries(), profile: Profile())
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["schemaVersion"] as? Int, 2)
        let meals = try XCTUnwrap(json["meals"] as? [[String: Any]])
        let lunch = try XCTUnwrap(meals.first { $0["meal"] as? String == "lunch" })
        XCTAssertEqual(lunch["note"] as? String, "Picnic")
        XCTAssertEqual(lunch["itemCount"] as? Int, 4)
        XCTAssertEqual(lunch["photoJPEG"] as? String, Data([5, 6]).base64EncodedString())
        let breakfast = try XCTUnwrap(meals.first { $0["meal"] as? String == "breakfast" })
        XCTAssertEqual(breakfast["skipped"] as? Bool, true)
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
