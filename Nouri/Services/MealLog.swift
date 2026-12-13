import Foundation
import CoreGraphics
import SwiftData

/// Writes meals. One MealEntry per calendar day and slot; new foods are appended to it.
/// Every write reports whether it was saved; on failure the change is rolled back and the person is told (#18).
@MainActor
enum MealLog {
    /// A completed write, with what's needed to undo all of it (#21).
    struct Logged {
        var foods: [LoggedFood]
        var undo: UndoRecord
    }

    /// The meal as it was before a write, so Undo restores it exactly instead of guessing.
    struct UndoRecord {
        let entry: MealEntry
        /// Kept apart from `entry`, which may be gone by the time Undo runs.
        let meal: Meal
        let dayKey: Int
        let createdEntry: Bool
        let photo: Data?
        let note: String
        let itemCount: Int
        let skipped: Bool
        let method: String
        let loggedAt: Date
        /// Photo pins of the foods already there, so Undo can put them back with their picture (#82).
        let pins: [PersistentIdentifier: CGPoint]
        /// The meal as the write left it. Undo only puts back a field that still looks like this,
        /// so a later edit is never reverted by a stale Undo (#89).
        var written: Fields?
        var foods: [LoggedFood]

        struct Fields: Equatable {
            var photo: Data?
            var note: String
            var itemCount: Int
            var skipped: Bool
            var method: String
            var loggedAt: Date

            init(_ entry: MealEntry) {
                photo = entry.photo
                note = entry.note
                itemCount = entry.itemCount
                skipped = entry.skipped
                method = entry.method
                loggedAt = entry.loggedAt
            }
        }

        init(entry: MealEntry, created: Bool, foods: [LoggedFood] = []) {
            self.entry = entry
            self.meal = entry.meal
            self.dayKey = entry.dayKey
            self.createdEntry = created
            self.photo = entry.photo
            self.note = entry.note
            self.itemCount = entry.itemCount
            self.skipped = entry.skipped
            self.method = entry.method
            self.loggedAt = entry.loggedAt
            var pins: [PersistentIdentifier: CGPoint] = [:]
            for food in entry.foods { if let tag = food.tag { pins[food.persistentModelID] = tag } }
            self.pins = pins
            self.foods = foods
        }

        func with(foods: [LoggedFood], written entry: MealEntry) -> UndoRecord {
            var copy = self
            copy.foods = foods
            copy.written = Fields(entry)
            return copy
        }
    }

    static func entry(for meal: Meal, on day: Date, in entries: [MealEntry]) -> MealEntry? {
        let key = CivilDay.key(for: day)
        return entries.filter { $0.meal == meal && $0.dayKey == key }.max { $0.loggedAt < $1.loggedAt }
    }

    /// The day's entry for a slot, created if needed.
    static func entry(for meal: Meal, on day: Date, context: ModelContext) -> MealEntry {
        findOrCreate(meal, on: day, context: context).entry
    }

    private static func findOrCreate(_ meal: Meal, on day: Date, context: ModelContext) -> (entry: MealEntry, created: Bool) {
        let all = (try? context.fetch(FetchDescriptor<MealEntry>())) ?? []
        if let existing = MealLog.entry(for: meal, on: day, in: all) { return (existing, false) }
        let entry = MealEntry(day: day, meal: meal)
        context.insert(entry)
        return (entry, true)
    }

    /// Adds drafted foods to the day's meal. Nil when the save failed (nothing is kept).
    @discardableResult
    static func log(_ drafts: [DraftFood], meal: Meal, day: Date, photo: Data?, note: String = "",
                    method: String, context: ModelContext) -> Logged? {
        let (entry, created) = findOrCreate(meal, on: day, context: context)
        let before = UndoRecord(entry: entry, created: created)
        entry.skipped = false
        if let photo {
            if entry.photo != photo { clearTags(of: entry) }  // old tags pointed at the old picture (#38)
            entry.photo = photo
        }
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
        guard save(context) else { return nil }
        UsageLog.shared.mealLogged(meal, method: method, day: day)
        return Logged(foods: inserted, undo: before.with(foods: inserted, written: entry))
    }

    /// "Photo only": a picture with a description and item count, no foods tagged.
    /// On a meal that already has something, nothing saved is lost (#139): the note is added to, the foods stay,
    /// and the count and logging method are kept. Only the picture is new, so pins on the old one are cleared.
    @discardableResult
    static func logPhotoOnly(photo: Data, note: String, itemCount: Int, meal: Meal, day: Date, context: ModelContext) -> Bool {
        let entry = MealLog.entry(for: meal, on: day, context: context)
        entry.skipped = false
        if entry.photo != photo { clearTags(of: entry) }
        entry.photo = photo
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { entry.note = entry.note.isEmpty ? trimmed : entry.note + "\n" + trimmed }
        if entry.foods.isEmpty || entry.itemCount == 0 { entry.itemCount = itemCount }
        if entry.method.isEmpty { entry.method = "photoOnly" }
        entry.loggedAt = .now
        guard save(context) else { return false }
        UsageLog.shared.mealLogged(meal, method: "photoOnly", day: day)
        return true
    }

    /// "Did not eat". Only for a slot with nothing in it: never hides a photo, note or food (#84).
    @discardableResult
    static func skip(_ meal: Meal, day: Date, context: ModelContext) -> Bool {
        let all = (try? context.fetch(FetchDescriptor<MealEntry>())) ?? []
        let existing = MealLog.entry(for: meal, on: day, in: all)
        guard existing?.canSkip ?? true else { return false }
        let entry = existing ?? MealLog.entry(for: meal, on: day, context: context)
        entry.skipped = true
        entry.loggedAt = .now
        guard save(context) else { return false }
        UsageLog.shared.mealLogged(meal, method: "skipped", day: day)
        return true
    }

    @discardableResult
    static func unskip(_ entry: MealEntry, context: ModelContext) -> Bool {
        let meal = entry.meal, dayKey = entry.dayKey
        if entry.foods.isEmpty && entry.photo == nil && entry.note.isEmpty && entry.leftoverPhoto == nil {
            context.delete(entry)
        } else {
            entry.skipped = false
        }
        guard save(context) else { return false }
        UsageLog.shared.mealUndone(meal, dayKey: dayKey, skipped: true)
        return true
    }

    /// "I did eat" from the Diary: the meal stays (so food can be added to it) and is no longer skipped.
    /// Goes through here, like Undo, so the usage log takes the "didn't eat" back (#141).
    @discardableResult
    static func markEaten(_ entry: MealEntry, context: ModelContext) -> Bool {
        guard entry.skipped else { return true }
        let meal = entry.meal, dayKey = entry.dayKey
        entry.skipped = false
        guard save(context) else { return false }
        UsageLog.shared.mealUndone(meal, dayKey: dayKey, skipped: true)
        return true
    }

    /// Repeats the foods of an earlier meal.
    @discardableResult
    static func repeatMeal(_ source: MealEntry, as meal: Meal, day: Date, method: String, context: ModelContext) -> Logged? {
        let (entry, created) = findOrCreate(meal, on: day, context: context)
        let before = UndoRecord(entry: entry, created: created)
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
        guard save(context) else { return nil }
        UsageLog.shared.mealLogged(meal, method: method, day: day)
        return Logged(foods: inserted, undo: before.with(foods: inserted, written: entry))
    }

    /// Undo a write: removes exactly the foods it added and puts the meal back as it was.
    /// A meal the write created is removed only if nothing else has been added to it since (#21).
    @discardableResult
    static func undo(_ record: UndoRecord, context: ModelContext) -> Bool {
        let added = Set(record.foods.map(\.persistentModelID))
        for food in record.foods where !food.isDeleted { context.delete(food) }
        let entry = record.entry
        if !entry.isDeleted {
            let others = entry.foods.filter { !added.contains($0.persistentModelID) && !$0.isDeleted }
            let now = UndoRecord.Fields(entry)
            let untouched = record.written.map { $0 == now } ?? true
            if record.createdEntry && others.isEmpty && entry.leftoverPhoto == nil && untouched {
                context.delete(entry)
            } else {
                let w = record.written ?? now
                // Each field goes back only if nothing changed it after the write.
                // The old picture returns with its pins: pins are positions on one particular picture (#82).
                if record.photo != w.photo && entry.photo == w.photo {
                    for food in entry.foods where !food.isDeleted && !added.contains(food.persistentModelID) {
                        let pin = record.pins[food.persistentModelID]
                        food.tagX = pin.map { Double($0.x) } ?? -1
                        food.tagY = pin.map { Double($0.y) } ?? -1
                    }
                    entry.photo = record.photo
                }
                if entry.note == w.note { entry.note = record.note }
                if entry.itemCount == w.itemCount { entry.itemCount = record.itemCount }
                if entry.skipped == w.skipped { entry.skipped = record.skipped }
                if entry.method == w.method { entry.method = record.method }
                if entry.loggedAt == w.loggedAt { entry.loggedAt = record.loggedAt }
            }
        }
        guard save(context) else { return false }
        UsageLog.shared.mealUndone(record.meal, dayKey: record.dayKey)
        return true
    }

    @discardableResult
    static func delete(_ entry: MealEntry, context: ModelContext) -> Bool {
        let meal = entry.meal.rawValue
        context.delete(entry)
        guard save(context) else { return false }
        UsageLog.shared.record(.mealDeleted, meal)
        return true
    }

    /// Tags are positions on one particular picture; when the picture changes they no longer mean anything (#38).
    static func clearTags(of entry: MealEntry) {
        for food in entry.foods where food.tag != nil {
            food.tagX = -1
            food.tagY = -1
        }
    }

    /// Saves, or rolls the failed change back and tells the person. Returns whether it was stored.
    @discardableResult
    static func save(_ context: ModelContext) -> Bool {
        guard context.hasChanges else { return true }
        do {
            try context.save()
            return true
        } catch {
            context.rollback()
            SaveProblem.shared.report(error)
            return false
        }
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
        portion.label == Portion.gramsLabel ? "\(quantity.safeInt) g" : "\(Fractions.format(quantity)) × \(portion.label)"
    }
}
