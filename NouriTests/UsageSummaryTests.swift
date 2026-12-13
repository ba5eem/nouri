import SwiftData
import XCTest
@testable import Nouri

/// Me → Usage log counts (#129–#132).
@MainActor
final class UsageSummaryTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func item(_ e: UsageLog.Event, _ detail: String = "", at minutes: Double) -> UsageSummary.Item {
        UsageSummary.Item(name: e.rawValue, detail: detail, date: start.addingTimeInterval(minutes * 60))
    }

    // #129
    func testDidNotEatIsNotAMeal() {
        let s = UsageSummary(items: [
            item(.mealLogged, "search|breakfast", at: 0),
            item(.mealLogged, "skipped|lunch", at: 1),
            item(.mealLogged, "skipped|lunch", at: 2),
        ])
        XCTAssertEqual(s.meals.count, 1)
        XCTAssertEqual(s.skipped, 2)
        XCTAssertEqual(s.mealCounts.first?.0, .breakfast, "a skipped meal never becomes the most-logged meal")
        XCTAssertEqual(s.methods.map(\.0), ["search"])
    }

    // #129
    func testUndoCancelsTheLatestSaveOfThatMeal() {
        let s = UsageSummary(items: [
            item(.mealLogged, "search|dinner", at: 0),
            item(.mealLogged, "usual|dinner", at: 1),
            item(.mealLogged, "search|lunch", at: 2),
            item(.mealUndone, "|dinner", at: 3),
        ])
        XCTAssertEqual(s.meals.map(\.method), ["search", "search"], "the usual dinner was undone")
        XCTAssertEqual(s.meals.map(\.meal), [.dinner, .lunch])
    }

    // #141
    func testUndoOnlyCancelsTheSameDaysSave() {
        let s = UsageSummary(items: [
            item(.mealLogged, "skipped|lunch|20261210", at: 0),
            item(.mealLogged, "skipped|lunch|20261212", at: 1),
            item(.mealUndone, "skipped|lunch|20261210", at: 2),
        ])
        XCTAssertEqual(s.skipped, 1, "the undo takes back Dec 10, not the later Dec 12 skip")
    }

    // #141
    func testUndoWhoseSaveAgedOutCancelsNothing() {
        let s = UsageSummary(items: [
            item(.mealLogged, "search|dinner|20261212", at: 0),
            item(.mealLogged, "skipped|dinner|20261212", at: 1),
            item(.mealUndone, "skipped|dinner|20261101", at: 2),
        ])
        XCTAssertEqual(s.skipped, 1)
        XCTAssertEqual(s.meals.count, 1)
    }

    // #141: Diary's "I did eat" records the undo of the skip.
    func testMarkEatenRecordsTheUndo() throws {
        let container = try NouriStore.makeContainer(inMemory: true)
        let context = container.mainContext
        UsageLog.shared.configure(container)
        let day = Date()
        XCTAssertTrue(MealLog.skip(.lunch, day: day, context: context))
        let entry = try XCTUnwrap(try context.fetch(FetchDescriptor<MealEntry>()).first)
        XCTAssertTrue(MealLog.markEaten(entry, context: context))
        XCTAssertFalse(entry.skipped)
        let events = try ModelContext(container).fetch(FetchDescriptor<UsageEvent>())
        XCTAssertEqual(UsageSummary(events).skipped, 0, "the Diary's \"I did eat\" takes the skip back")
        XCTAssertTrue(events.contains { $0.detail == "skipped|lunch|\(CivilDay.key(for: day))" })
        withExtendedLifetime(container) {}
    }

    // #129
    func testUndoingDidNotEatOnlyCancelsASkip() {
        let s = UsageSummary(items: [
            item(.mealLogged, "search|lunch", at: 0),
            item(.mealLogged, "skipped|lunch", at: 1),
            item(.mealUndone, "skipped|lunch", at: 2),
            item(.mealUndone, "|lunch", at: 0.5),
            item(.mealLogged, "photoOnly|lunch", at: 3),
        ])
        XCTAssertEqual(s.skipped, 0)
        XCTAssertEqual(s.meals.map(\.method), ["photoOnly"], "an undo never cancels a save made after it")
    }

    // #129
    func testAverageVisitKeepsSeconds() {
        XCTAssertEqual(UsageSummary.duration(119), "1 min 59 s")
        XCTAssertEqual(UsageSummary.duration(120), "2 min")
        XCTAssertEqual(UsageSummary.duration(42), "42 s")
        let s = UsageSummary(items: [item(.sessionEnd, "60", at: 0), item(.sessionEnd, "90", at: 1)])
        XCTAssertEqual(s.averageSession, 75)
    }

    // #130
    func testButtonsHavePlainNames() {
        XCTAssertEqual(UsageSummary.tapName("add-meal"), "Add a meal")
        XCTAssertEqual(UsageSummary.tapName("add-photo"), "Camera")
        XCTAssertEqual(UsageSummary.tapName("water-amount"), "Water, with an amount")
        XCTAssertEqual(UsageSummary.tapName("video:Vegetables"), "Learn: Vegetables")
        for raw in ["search", "photoTag", "photoOnly", "memory", "recent", "usual"] {
            XCTAssertNotEqual(UsageSummary.methodName(raw), "Other", raw)
        }
    }

    // #130
    func testErrorsAreExplained() {
        let s = UsageSummary(items: [
            item(.error, "Save failed: The operation couldn’t be completed.", at: 0),
            item(.error, "Food list failed to load: missing", at: 1),
        ])
        XCTAssertEqual(s.problems.map(\.headline), ["The food list didn’t open", "A change didn’t save"], "newest first")
        XCTAssertEqual(s.problems.last?.detail, "Save failed: The operation couldn’t be completed.", "the raw text stays under Details")
        XCTAssertFalse(s.problems.contains { $0.help.isEmpty })
    }

    // #131
    func testDaysShowTheMealLoggedMost() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let now = start
        let yesterday = now.addingTimeInterval(-86_400)
        let s = UsageSummary(items: [
            UsageSummary.Item(name: UsageLog.Event.mealLogged.rawValue, detail: "search|lunch", date: yesterday),
            UsageSummary.Item(name: UsageLog.Event.mealLogged.rawValue, detail: "recent|lunch", date: yesterday),
            UsageSummary.Item(name: UsageLog.Event.mealLogged.rawValue, detail: "search|dinner", date: yesterday),
            UsageSummary.Item(name: UsageLog.Event.mealLogged.rawValue, detail: "skipped|breakfast", date: now),
        ])
        let days = s.days(14, calendar: cal, now: now)
        XCTAssertEqual(days.count, 14)
        XCTAssertEqual(days[12].meal, .lunch)
        XCTAssertEqual(days[12].count, 3)
        XCTAssertNil(days[13].meal, "a day with only a skip stays blank")
        XCTAssertEqual(days.filter { $0.meal != nil }.count, 1)
    }

    // #130
    func testEmptyLog() {
        let s = UsageSummary(items: [])
        XCTAssertTrue(s.isEmpty)
        XCTAssertNil(s.averageSession)
        XCTAssertTrue(s.mealCounts.isEmpty)
    }
}
