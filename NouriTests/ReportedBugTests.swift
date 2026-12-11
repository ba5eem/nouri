import XCTest
import SwiftData
import UserNotifications
@testable import Nouri

/// Regression tests for issues #63–#69.
@MainActor
final class ReportedBugTests: XCTestCase {
    // #63
    func testOnlyCurrentResultsCanBePicked() {
        XCTAssertTrue(FoodSearchResults.isCurrent(shown: "apple", query: "apple"))
        XCTAssertFalse(FoodSearchResults.isCurrent(shown: "banana", query: "apple"), "old rows wait for the new ranking")
        XCTAssertFalse(FoodSearchResults.isCurrent(shown: "", query: "apple"))
    }

    // #64
    func testCatalogHelpNeverSuggestsDeletingTheApp() {
        let help = FoodSearchResults.catalogHelp
        XCTAssertTrue(help.contains("don’t delete"))
        XCTAssertTrue(help.contains("Offload App"))
        XCTAssertTrue(help.contains("export a backup"))
        XCTAssertFalse(help.contains("reinstalling Nouri from the App Store restores"))
    }

    // #65
    func testTakeBackOnAPastDayRemovesTheNewest() throws {
        let container = try NouriStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let past = Calendar.current.date(byAdding: .day, value: -3, to: Calendar.current.startOfDay(for: .now))!
        let noon = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: past)!
        WaterLog.add(.sips, at: noon, context: context)
        WaterLog.add(.sips, at: noon, context: context)
        let bottle = try XCTUnwrap(WaterLog.add(.bigBottle, at: noon, context: context))
        let all = try context.fetch(FetchDescriptor<WaterSip>())
        XCTAssertEqual(Set(all.map(\.at)).count, 3, "each splash gets its own time")
        XCTAssertTrue(all.allSatisfy { $0.dayKey == CivilDay.key(for: past) })
        XCTAssertTrue(WaterLog.removeLast(on: CivilDay.key(for: past), from: all, context: context))
        let left = try context.fetch(FetchDescriptor<WaterSip>())
        XCTAssertFalse(left.contains { $0.id == bottle.id })
        XCTAssertEqual(left.map(\.milliliters), [100, 100])
    }

    func testOrderedTimeStaysOnWholeSecondsAndMovesForward() {
        let t = Date(timeIntervalSinceReferenceDate: 1000.7)
        XCTAssertEqual(WaterLog.orderedTime(for: t, after: nil).timeIntervalSinceReferenceDate, 1000)
        XCTAssertEqual(WaterLog.orderedTime(for: t, after: Date(timeIntervalSinceReferenceDate: 1000.2)).timeIntervalSinceReferenceDate, 1001)
        XCTAssertEqual(WaterLog.orderedTime(for: t, after: Date(timeIntervalSinceReferenceDate: 400)).timeIntervalSinceReferenceDate, 1000)
    }

    // #66
    func testTurningWaterOffWhileARefreshIsAddingWins() async {
        let fake = FakeCenter()
        ReminderScheduler.center = fake
        defer { ReminderScheduler.center = UNUserNotificationCenter.current() }
        var on = Profile()
        on.waterReminders = true
        var off = on
        off.waterReminders = false

        let first = Task { @MainActor in await ReminderScheduler.reschedule(for: on) }
        var spins = 0
        while fake.addsStarted == 0 && spins < 10_000 { await Task.yield(); spins += 1 }
        _ = await ReminderScheduler.reschedule(for: off)
        _ = await first.value
        XCTAssertTrue(fake.identifiers.allSatisfy { !$0.hasPrefix("nouri.water") }, "\(fake.identifiers.count) left")

        // And the other way round ends with them on.
        _ = await ReminderScheduler.reschedule(for: off)
        _ = await ReminderScheduler.reschedule(for: on)
        XCTAssertEqual(fake.identifiers.filter { $0.hasPrefix("nouri.water") }.count, 7 * on.waterTimes.count)
    }

    // #67
    func testWaterBreaksRepeatWeeklyAndNeverRunOut() throws {
        var p = Profile()
        p.waterReminders = true
        p.waterReminderCount = 6
        let requests = ReminderScheduler.waterRequests(for: p)
        XCTAssertEqual(requests.count, 7 * 6)
        XCTAssertLessThanOrEqual(requests.count + Meal.allCases.count, 64)
        for request in requests {
            let trigger = try XCTUnwrap(request.trigger as? UNCalendarNotificationTrigger)
            XCTAssertTrue(trigger.repeats)
            XCTAssertNotNil(trigger.dateComponents.weekday)
            XCTAssertNil(trigger.dateComponents.day, "no fixed dates that expire")
        }
        p.remindersPaused = true
        XCTAssertTrue(ReminderScheduler.waterRequests(for: p).isEmpty)
    }

    // #68
    func testDayKeysAreGregorianWhateverTheCalendar() throws {
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = TimeZone(identifier: "Asia/Manila")!
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = buddhist.timeZone
        let date = try XCTUnwrap(gregorian.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 9)))
        XCTAssertEqual(CivilDay.key(for: date, calendar: buddhist), 20261211)
        let start = try XCTUnwrap(CivilDay.start(of: 20261211, calendar: buddhist))
        XCTAssertEqual(start, gregorian.startOfDay(for: date))
        XCTAssertEqual(DataExport.dateString(20261211), "2026-12-11")
    }

    func testMigrationRepairsAKeyFromAnotherCalendar() throws {
        let container = try NouriStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let entry = MealEntry(day: .now, meal: .lunch)
        let right = entry.dayKey
        entry.dayKey = right + 543 * 10_000  // Buddhist year, as an earlier version could save
        context.insert(entry)
        let sip = WaterSip()
        sip.dayKey = CivilDay.key(for: .now) + 543 * 10_000
        context.insert(sip)
        try context.save()
        DayMigration.run(context: context)
        XCTAssertEqual(entry.dayKey, right)
        XCTAssertEqual(sip.dayKey, CivilDay.key(for: .now))
        XCTAssertTrue(CivilDay.isPlausible(right))
        XCTAssertFalse(CivilDay.isPlausible(right + 543 * 10_000))
    }

    // #69
    func testFoodsNoLongerInTheListCanBeAddedAgain() throws {
        let container = try NouriStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let dragonFruit = Food(id: 11102667, name: "Dragon fruit, raw", synonyms: [], category: "Fruit", foodType: "",
                               sizeTemplate: "", priority: 1, per100g: Nutrients(calories: 57, fruit: 0.7),
                               portions: [Portion(label: "1 cup", grams: 227)])
        let logged = try XCTUnwrap(MealLog.log([DraftFood(food: dragonFruit, portion: dragonFruit.portions[0])], meal: .breakfast,
                                               day: .now, photo: nil, method: "search", context: context))
        let database = FoodDatabase(foods: [])
        let stored = try XCTUnwrap(logged.foods.first)
        XCTAssertNil(database.food(id: stored.foodID))
        let food = Food.snapshot(of: stored)
        XCTAssertEqual(food.name, "Dragon fruit, raw")
        XCTAssertEqual(food.defaultPortion, Portion(label: "1 cup", grams: 227))
        XCTAssertEqual(food.per100g, dragonFruit.per100g)
    }
}

/// Records requests instead of scheduling them. `add` pauses briefly, as the real center can.
final class FakeCenter: NotificationScheduling, @unchecked Sendable {
    private let lock = NSLock()
    private var pending: [String: UNNotificationRequest] = [:]
    private var started = 0

    var identifiers: [String] { lock.withLock { Array(pending.keys) } }
    var addsStarted: Int { lock.withLock { started } }

    func add(_ request: UNNotificationRequest) async throws {
        lock.withLock { started += 1 }
        for _ in 0..<3 { await Task.yield() }
        lock.withLock { pending[request.identifier] = request }
    }

    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        lock.withLock { identifiers.forEach { pending[$0] = nil } }
    }
}
