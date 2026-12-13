import Foundation
import SwiftData

/// Launch options used only by the screenshot UI tests (NouriUITests). The app is never started with these
/// arguments on a real phone. In this mode nothing touches the person's diary or settings: meals live in memory,
/// settings in a throwaway UserDefaults suite, and the tutorial is skipped.
enum UITestMode {
    private static let arguments = ProcessInfo.processInfo.arguments
    static var isOn: Bool { arguments.contains("-uiTesting") }
    /// Fill the past week with a few ordinary meals, so Diary and Insights have something to show.
    static var seedsMeals: Bool { isOn && arguments.contains("-uiSeed") }
    /// Also fills today's breakfast, lunch and snack, for the App Store screenshots.
    static var seedsToday: Bool { seedsMeals && arguments.contains("-uiSeedToday") }
    static var dark: Bool { isOn && arguments.contains("-uiDark") }

    private static let suiteName = "app.nouri.uitests"

    @MainActor
    static func makeProfileStore() -> ProfileStore {
        guard isOn, let defaults = UserDefaults(suiteName: suiteName) else { return ProfileStore() }
        defaults.removePersistentDomain(forName: suiteName)
        let store = ProfileStore(defaults: defaults)
        store.hasSeenTutorial = true
        if dark { store.profile.appearance = .dark }
        return store
    }

    @MainActor
    static func makeContainer() throws -> ModelContainer {
        try NouriStore.makeContainer(inMemory: isOn)
    }

    @MainActor private static var seeded = false

    /// Six days of meals before today. Today is left empty so the tests can add the first meal themselves,
    /// unless `-uiSeedToday` asks for a day already under way.
    @MainActor
    static func seed(database: FoodDatabase, context: ModelContext) {
        guard seedsMeals, !seeded else { return }
        seeded = true
        let plan: [(Meal, [String])] = [
            (.breakfast, ["oatmeal", "banana", "milk"]),
            (.lunch, ["rice", "broccoli", "chicken"]),
            (.afternoonSnack, ["apple"]),
            (.dinner, ["salmon", "sweet potato", "spinach"]),
        ]
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        for back in (seedsToday ? 0 : 1)...6 {
            guard let day = calendar.date(byAdding: .day, value: -back, to: today) else { continue }
            for (index, slot) in plan.enumerated() where back == 0 ? slot.0 != .dinner : (back + index) % 4 != 0 {
                let drafts = slot.1.compactMap { query -> DraftFood? in
                    guard let food = database.search(query, limit: 1).first else { return nil }
                    return DraftFood(food: food, portion: food.defaultPortion, quantity: 1)
                }
                guard !drafts.isEmpty else { continue }
                MealLog.log(drafts, meal: slot.0, day: day.addingTimeInterval(Double(8 + index * 3) * 3600),
                            photo: nil, method: "search", context: context)
            }
        }
    }
}
