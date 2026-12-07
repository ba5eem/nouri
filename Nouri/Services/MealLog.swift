import Foundation
import CoreGraphics
import SwiftData

/// Writes meals. One MealEntry per day and slot; new foods are appended to it.
@MainActor
enum MealLog {
    static func entry(for meal: Meal, on day: Date, in entries: [MealEntry]) -> MealEntry? {
        let start = Calendar.current.startOfDay(for: day)
        return entries.first { $0.meal == meal && $0.day == start }
    }

    /// The day's entry for a slot, created if needed.
    static func entry(for meal: Meal, on day: Date, context: ModelContext) -> MealEntry {
        let start = Calendar.current.startOfDay(for: day)
        if let existing = (try? context.fetch(FetchDescriptor<MealEntry>()))?.first(where: { $0.meal == meal && $0.day == start }) {
            return existing
        }
        let entry = MealEntry(day: start, meal: meal)
        context.insert(entry)
        return entry
    }

    /// Adds drafted foods to the day's meal. Returns the foods that were inserted.
    @discardableResult
    static func log(_ drafts: [DraftFood], meal: Meal, day: Date, photo: Data?, note: String = "",
                    method: String, context: ModelContext) -> [LoggedFood] {
        let entry = MealLog.entry(for: meal, on: day, context: context)
        entry.skipped = false
        if let photo { entry.photo = photo }
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { entry.note = entry.note.isEmpty ? trimmed : entry.note + "\n" + trimmed }
        if entry.method.isEmpty { entry.method = method }
        var inserted: [LoggedFood] = []
        let now = Date.now
        for (i, draft) in drafts.enumerated() {
            let food = LoggedFood(food: draft.food, portion: draft.portion, quantity: draft.quantity,
                                  addedAt: now.addingTimeInterval(Double(i) * 0.001), tag: draft.tag)
            context.insert(food)
            food.entry = entry
            inserted.append(food)
        }
        entry.loggedAt = now
        save(context)
        UsageLog.shared.mealLogged(meal, method: method)
        return inserted
    }

    /// "Photo only": a picture with a description and item count, no foods tagged.
    static func logPhotoOnly(photo: Data, note: String, itemCount: Int, meal: Meal, day: Date, context: ModelContext) {
        let entry = MealLog.entry(for: meal, on: day, context: context)
        entry.skipped = false
        entry.photo = photo
        entry.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        entry.itemCount = itemCount
        entry.method = "photoOnly"
        entry.loggedAt = .now
        save(context)
        UsageLog.shared.mealLogged(meal, method: "photoOnly")
    }

    /// "Did not eat". Only for a slot with nothing logged.
    static func skip(_ meal: Meal, day: Date, context: ModelContext) {
        let entry = MealLog.entry(for: meal, on: day, context: context)
        guard entry.foods.isEmpty else { return }
        entry.skipped = true
        entry.loggedAt = .now
        save(context)
        UsageLog.shared.mealLogged(meal, method: "skipped")
    }

    static func unskip(_ entry: MealEntry, context: ModelContext) {
        if entry.foods.isEmpty && entry.photo == nil && entry.note.isEmpty {
            context.delete(entry)
        } else {
            entry.skipped = false
        }
        save(context)
    }

    /// Repeats the foods of an earlier meal.
    @discardableResult
    static func repeatMeal(_ source: MealEntry, as meal: Meal, day: Date, method: String, context: ModelContext) -> [LoggedFood] {
        let entry = MealLog.entry(for: meal, on: day, context: context)
        entry.skipped = false
        let now = Date.now
        var inserted: [LoggedFood] = []
        for (i, old) in source.sortedFoods.enumerated() {
            let food = LoggedFood(copying: old, addedAt: now.addingTimeInterval(Double(i) * 0.001))
            context.insert(food)
            food.entry = entry
            inserted.append(food)
        }
        if entry.method.isEmpty { entry.method = method }
        entry.loggedAt = now
        save(context)
        UsageLog.shared.mealLogged(meal, method: method)
        return inserted
    }

    /// Undo: removes the given foods, and their entry if it ends up empty.
    static func remove(_ foods: [LoggedFood], context: ModelContext) {
        let entries = Set(foods.compactMap(\.entry).map(\.persistentModelID))
        for food in foods { context.delete(food) }
        save(context)
        if let all = try? context.fetch(FetchDescriptor<MealEntry>()) {
            for entry in all where entries.contains(entry.persistentModelID) && entry.foods.isEmpty && entry.photo == nil {
                context.delete(entry)
            }
        }
        save(context)
    }

    static func delete(_ entry: MealEntry, context: ModelContext) {
        UsageLog.shared.record(.mealDeleted, entry.meal.rawValue)
        context.delete(entry)
        save(context)
    }

    static func save(_ context: ModelContext) {
        do { try context.save() } catch { UsageLog.shared.error("Save failed: \(error.localizedDescription)") }
    }

    /// The meal most often eaten in this slot over the last four weeks (needs at least two repeats).
    static func usual(for meal: Meal, before day: Date, in entries: [MealEntry]) -> MealEntry? {
        let start = Calendar.current.startOfDay(for: day)
        guard let cutoff = Calendar.current.date(byAdding: .day, value: -28, to: start) else { return nil }
        let candidates = entries.filter { $0.meal == meal && $0.day < start && $0.day >= cutoff && !$0.foods.isEmpty }
        let groups = Dictionary(grouping: candidates) { $0.signature }
        guard let best = groups.max(by: { $0.value.count < $1.value.count }), best.value.count >= 2 else { return nil }
        return best.value.max { $0.day < $1.day }
    }

    /// Recent meals with foods, newest first, one per distinct set of foods.
    static func recentMeals(in entries: [MealEntry], limit: Int = 8) -> [MealEntry] {
        var seen = Set<String>()
        var result: [MealEntry] = []
        for entry in entries.sorted(by: { $0.loggedAt > $1.loggedAt }) where !entry.foods.isEmpty {
            guard seen.insert(entry.signature).inserted else { continue }
            result.append(entry)
            if result.count == limit { break }
        }
        return result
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

extension MealEntry {
    /// Identifies "the same meal": the same foods, in any order.
    var signature: String { foods.map(\.foodID).sorted().map(String.init).joined(separator: ",") }
}

/// A food chosen in the log sheet but not saved yet.
struct DraftFood: Identifiable {
    let id = UUID()
    var food: Food
    var portion: Portion
    var quantity: Double = 1
    /// Position of its tag in the meal photo (0–1), when photo-tagged.
    var tag: CGPoint? = nil

    var grams: Double { portion.grams * quantity }
    var nutrients: Nutrients { food.per100g.scaled(grams / 100) }
    var amountDescription: String {
        portion.label == Portion.gramsLabel ? "\(Int(quantity.rounded())) g" : "\(Fractions.format(quantity)) × \(portion.label)"
    }
}
