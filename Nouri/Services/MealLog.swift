import Foundation
import SwiftData

/// Writes meals. One MealEntry per day and slot; new foods are appended to it.
enum MealLog {
    static func entry(for meal: Meal, on day: Date, in entries: [MealEntry]) -> MealEntry? {
        let start = Calendar.current.startOfDay(for: day)
        return entries.first { $0.meal == meal && $0.day == start }
    }

    /// Adds drafted foods to the day's meal. Returns the foods that were inserted.
    @discardableResult
    static func log(_ drafts: [DraftFood], meal: Meal, day: Date, photo: Data?, context: ModelContext) -> [LoggedFood] {
        let start = Calendar.current.startOfDay(for: day)
        let existing = (try? context.fetch(FetchDescriptor<MealEntry>()))?.first { $0.meal == meal && $0.day == start }
        let entry: MealEntry
        if let existing {
            entry = existing
            if let photo, existing.photo == nil { existing.photo = photo }
        } else {
            entry = MealEntry(day: start, meal: meal, photo: photo)
            context.insert(entry)
        }
        var inserted: [LoggedFood] = []
        let now = Date.now
        for (i, draft) in drafts.enumerated() {
            let food = LoggedFood(food: draft.food, portion: draft.portion, quantity: draft.quantity,
                                  addedAt: now.addingTimeInterval(Double(i) * 0.001))
            context.insert(food)
            food.entry = entry
            inserted.append(food)
        }
        entry.loggedAt = now
        try? context.save()
        return inserted
    }

    /// Repeats the foods of an earlier meal.
    @discardableResult
    static func repeatMeal(_ source: MealEntry, as meal: Meal, day: Date, context: ModelContext) -> [LoggedFood] {
        let start = Calendar.current.startOfDay(for: day)
        let existing = (try? context.fetch(FetchDescriptor<MealEntry>()))?.first { $0.meal == meal && $0.day == start }
        let entry = existing ?? {
            let e = MealEntry(day: start, meal: meal)
            context.insert(e)
            return e
        }()
        let now = Date.now
        var inserted: [LoggedFood] = []
        for (i, old) in source.sortedFoods.enumerated() {
            let food = LoggedFood(copying: old, addedAt: now.addingTimeInterval(Double(i) * 0.001))
            context.insert(food)
            food.entry = entry
            inserted.append(food)
        }
        try? context.save()
        return inserted
    }

    /// Undo: removes the given foods, and their entry if it ends up empty.
    static func remove(_ foods: [LoggedFood], context: ModelContext) {
        let entries = Set(foods.compactMap(\.entry).map(\.persistentModelID))
        for food in foods { context.delete(food) }
        try? context.save()
        if let all = try? context.fetch(FetchDescriptor<MealEntry>()) {
            for entry in all where entries.contains(entry.persistentModelID) && entry.foods.isEmpty {
                context.delete(entry)
            }
        }
        try? context.save()
    }

    /// The meal most often eaten in this slot over the last four weeks (needs at least two repeats).
    static func usual(for meal: Meal, before day: Date, in entries: [MealEntry]) -> MealEntry? {
        let start = Calendar.current.startOfDay(for: day)
        guard let cutoff = Calendar.current.date(byAdding: .day, value: -28, to: start) else { return nil }
        let candidates = entries.filter { $0.meal == meal && $0.day < start && $0.day >= cutoff && !$0.foods.isEmpty }
        let groups = Dictionary(grouping: candidates) { entry in
            entry.foods.map(\.foodID).sorted().map(String.init).joined(separator: ",")
        }
        guard let best = groups.max(by: { $0.value.count < $1.value.count }), best.value.count >= 2 else { return nil }
        return best.value.max { $0.day < $1.day }
    }

    /// Foods logged recently, newest first, without duplicates.
    static func recentFoods(in entries: [MealEntry], limit: Int = 12) -> [LoggedFood] {
        var seen = Set<Int>()
        var result: [LoggedFood] = []
        for food in entries.flatMap(\.foods).sorted(by: { $0.addedAt > $1.addedAt }) where !seen.contains(food.foodID) {
            seen.insert(food.foodID)
            result.append(food)
            if result.count == limit { break }
        }
        return result
    }
}

/// A food chosen in the log sheet but not saved yet.
struct DraftFood: Identifiable, Hashable {
    let id = UUID()
    var food: Food
    var portion: Portion
    var quantity: Double = 1

    var nutrients: Nutrients { food.per100g.scaled(portion.grams * quantity / 100) }
}
