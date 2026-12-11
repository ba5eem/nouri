import Foundation

/// One or two kind observations about the last 7 days, from the days that were logged (#73).
/// Gaps are never mentioned, nothing is framed as a missed target, and with under 3 logged days there's nothing.
struct WeeklyNote: Identifiable, Equatable {
    enum Icon: Equatable { case group(FoodGroup), meal(Meal), water, food }

    let id: String
    let text: String
    let icon: Icon
    /// The meals behind it, to show when tapped. Empty means there's nothing to open.
    let entryIDs: [UUID]
    let score: Double
}

enum WeeklyObservations {
    static let minimumDays = 3
    static let maximum = 2

    static func make(entries: [MealEntry], waterDays: Set<Int> = [], now: Date = .now,
                     calendar: Calendar = .current) -> [WeeklyNote] {
        let today = calendar.startOfDay(for: now)
        let window = Set((0..<7).compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }.map { CivilDay.key(for: $0, calendar: calendar) })
        let logged = entries.filter { window.contains($0.dayKey) && !$0.foods.isEmpty }
        let days = Set(logged.map(\.dayKey))
        guard days.count >= minimumDays else { return [] }

        var found: [WeeklyNote] = []
        if let o = groupRegular(logged, days: days) { found.append(o) }
        if let o = colorfulSlot(logged) { found.append(o) }
        if let o = regularFood(logged) { found.append(o) }
        if let o = water(waterDays.intersection(days).count, of: days.count) { found.append(o) }
        if found.count < maximum, let o = quietGroup(logged, days: days) { found.append(o) }
        return Array(found.sorted { $0.score > $1.score }.prefix(maximum))
    }

    /// A group counts as present once the recorded amount reaches an eighth of a cup- or ounce-equivalent,
    /// added up in the group's own units. Drawing thresholds play no part (#86).
    static let presence = 0.125

    static func groups(in nutrients: Nutrients) -> Set<FoodGroup> {
        Set(FoodGroup.plateGroups.filter { nutrients.amount(for: $0) >= presence })
    }

    private static func groups(in entry: MealEntry) -> Set<FoodGroup> {
        groups(in: entry.nutrients)
    }

    /// Days whose foods, added together, reach the presence amount: several small bits count.
    static func daysWith(_ group: FoodGroup, in logged: [MealEntry]) -> Set<Int> {
        let byDay = Dictionary(grouping: logged, by: \.dayKey)
        return Set(byDay.filter { $0.value.reduce(0) { $0 + $1.nutrients.amount(for: group) } >= presence }.keys)
    }

    /// "Vegetables showed up on 5 of the 6 days you logged."
    private static func groupRegular(_ logged: [MealEntry], days: Set<Int>) -> WeeklyNote? {
        let best = FoodGroup.plateGroups
            .map { ($0, daysWith($0, in: logged).count) }
            .filter { $0.1 >= minimumDays && Double($0.1) / Double(days.count) >= 0.6 }
            .max { $0.1 < $1.1 }
        guard let best else { return nil }
        let (group, count) = best
        let text = count == days.count
            ? "\(group.name) showed up every day you logged."
            : "\(group.name) showed up on \(count) of the \(days.count) days you logged."
        return WeeklyNote(id: "group-\(group.rawValue)", text: text, icon: .group(group),
                           entryIDs: logged.filter { $0.nutrients.amount(for: group) > 0 }.map(\.id),
                           score: 1 + Double(count) / Double(days.count))
    }

    /// "Your lunches had the most color, about 4 food groups each."
    private static func colorfulSlot(_ logged: [MealEntry]) -> WeeklyNote? {
        let bySlot = Dictionary(grouping: logged, by: \.meal).filter { $0.value.count >= 2 }
        let averages = bySlot.map { meal, list in
            (meal, Double(list.map { groups(in: $0).count }.reduce(0, +)) / Double(list.count), list)
        }
        guard let top = averages.max(by: { $0.1 < $1.1 }), top.1 >= 2.5 else { return nil }
        let (meal, average, list) = top
        return WeeklyNote(id: "slot-\(meal.rawValue)",
                           text: "Your \(plural(meal)) had the most color, about \(Int(average.rounded())) food groups each.",
                           icon: .meal(meal), entryIDs: list.map(\.id), score: 1 + average / 10)
    }

    /// "Banana was a regular, on 4 days."
    private static func regularFood(_ logged: [MealEntry]) -> WeeklyNote? {
        var daysByFood: [String: Set<Int>] = [:]
        for entry in logged {
            // Only foods that were eaten: a plate left untouched isn't a regular (#86).
            for food in entry.foods where food.eatenFraction > 0 { daysByFood[food.name, default: []].insert(entry.dayKey) }
        }
        guard let top = daysByFood.max(by: { ($0.value.count, $1.key) < ($1.value.count, $0.key) }),
              top.value.count >= minimumDays else { return nil }
        let (name, foodDays) = (top.key, top.value)
        let short = name.shortFoodName
        return WeeklyNote(id: "food-\(name)", text: "\(short) was a regular, on \(foodDays.count) days.", icon: .food,
                           entryIDs: logged.filter { $0.foods.contains { $0.name == name && $0.eatenFraction > 0 } }.map(\.id),
                           score: 0.9 + Double(foodDays.count) / 20)
    }

    /// "Water showed up on 6 of the 7 days you logged."
    private static func water(_ count: Int, of days: Int) -> WeeklyNote? {
        guard count >= minimumDays, Double(count) / Double(days) >= 0.6 else { return nil }
        let text = count == days ? "Water showed up every day you logged. 💧"
                                 : "Water showed up on \(count) of the \(days) days you logged. 💧"
        return WeeklyNote(id: "water", text: text, icon: .water, entryIDs: [], score: 0.8 + Double(count) / Double(days) / 10)
    }

    /// Curious, never scolding, and only when nothing else fills the space: "Fruit was quieter this week. Fancy some?"
    private static func quietGroup(_ logged: [MealEntry], days: Set<Int>) -> WeeklyNote? {
        guard days.count >= 4 else { return nil }
        for group in [FoodGroup.fruit, .vegetables, .dairy, .grains, .protein] where daysWith(group, in: logged).count <= 1 {
            return WeeklyNote(id: "quiet-\(group.rawValue)", text: "\(group.name) was quieter this week. Fancy some?",
                               icon: .group(group), entryIDs: [], score: 0.1)
        }
        return nil
    }

    static func plural(_ meal: Meal) -> String {
        let name = meal.name.lowercased()
        return name.hasSuffix("ch") ? name + "es" : name + "s"
    }
}
