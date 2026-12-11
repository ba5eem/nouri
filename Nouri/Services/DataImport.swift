import Foundation
import SwiftData
import CoreGraphics

/// Restores a Nouri JSON export (#70). Reads every export version (1–4).
/// Adding a file twice changes nothing: meals, foods and water already on the phone are recognized and skipped.
enum DataImport {
    enum ImportError: LocalizedError {
        case notNouri
        var errorDescription: String? { "This file isn’t a Nouri export." }
    }

    // Tolerant shapes: older versions lack some fields.
    struct FileFood: Decodable, Sendable {
        var foodID: Int?
        var name: String?
        var portion: String?
        var gramsPerUnit: Double?
        var quantity: Double?
        var eatenFraction: Double?
        var grams: Double?
        var addedAt: Date?
        var tag: DataExport.Tag?
        var per100g: Nutrients?
        var nutrients: Nutrients?
    }

    struct FileMeal: Decodable, Sendable {
        var date: String
        var meal: String
        var loggedAt: Date?
        var method: String?
        var skipped: Bool?
        var note: String?
        var itemCount: Int?
        var photoJPEG: String?
        var leftoverPhotoJPEG: String?
        var foods: [FileFood]?
    }

    struct FileWater: Decodable, Sendable {
        var date: String?
        var at: Date
        var milliliters: Double?
    }

    struct File: Decodable, Sendable {
        var app: String?
        var schemaVersion: Int?
        var exportedAt: Date?
        var profile: Profile?
        var meals: [FileMeal]?
        var water: [FileWater]?
        var favorites: [DataExport.ExportedFavorite]?
        var myFoods: [DataExport.ExportedPersonalFood]?
    }

    struct Summary: Equatable, Sendable {
        var meals = 0
        var foods = 0
        var photos = 0
        var water = 0
        var favorites = 0
        var myFoods = 0
        var firstDate: String?
        var lastDate: String?
        var hasProfile = false
        var exportedAt: Date?
    }

    struct Result: Equatable, Sendable {
        var mealsAdded = 0
        var foodsAdded = 0
        var skipped = 0
        var waterAdded = 0
        var favoritesAdded = 0
        var myFoodsAdded = 0
        var profileRestored = false
    }

    static func parse(_ data: Data) throws -> File {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let file = try decoder.decode(File.self, from: data)
        guard file.app == "Nouri" || file.meals != nil else { throw ImportError.notNouri }
        return file
    }

    static func summary(of file: File) -> Summary {
        let meals = file.meals ?? []
        let dates = meals.map(\.date).filter { key(for: $0) != nil }.sorted()
        return Summary(meals: meals.count,
                       foods: meals.reduce(0) { $0 + ($1.foods?.count ?? 0) },
                       photos: meals.reduce(0) { $0 + ($1.photoJPEG == nil ? 0 : 1) + ($1.leftoverPhotoJPEG == nil ? 0 : 1) },
                       water: file.water?.count ?? 0,
                       favorites: file.favorites?.count ?? 0,
                       myFoods: file.myFoods?.count ?? 0,
                       firstDate: dates.first, lastDate: dates.last,
                       hasProfile: file.profile != nil, exportedAt: file.exportedAt)
    }

    /// "2026-12-07" → 20261207.
    static func key(for date: String) -> Int? {
        let parts = date.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]), parts[0] > 1900 else { return nil }
        return parts[0] * 10_000 + parts[1] * 100 + parts[2]
    }

    /// Adds the file to the phone (or replaces meals and water first). Nil if the save failed; nothing is kept then.
    @MainActor
    static func apply(_ file: File, replace: Bool, restoreProfile: Bool, context: ModelContext,
                      profileStore: ProfileStore? = nil) -> Result? {
        var result = Result()
        if replace {
            for entry in (try? context.fetch(FetchDescriptor<MealEntry>())) ?? [] { context.delete(entry) }
            for sip in (try? context.fetch(FetchDescriptor<WaterSip>())) ?? [] { context.delete(sip) }
        }
        let existingEntries = replace ? [] : ((try? context.fetch(FetchDescriptor<MealEntry>())) ?? [])
        var created: [MealEntry] = []

        for item in file.meals ?? [] {
            guard let key = key(for: item.date), let meal = Meal(rawValue: item.meal),
                  let day = CivilDay.start(of: key) else { result.skipped += 1; continue }
            let foods = item.foods ?? []
            let entry: MealEntry
            var isNew = false
            if let found = (existingEntries + created).filter({ $0.meal == meal && $0.dayKey == key })
                .max(by: { $0.loggedAt < $1.loggedAt }) {
                entry = found
            } else {
                entry = MealEntry(day: day, meal: meal, loggedAt: item.loggedAt ?? day)
                context.insert(entry)
                created.append(entry)
                isNew = true
            }
            // Fill in what the phone doesn't have yet; never overwrite.
            if entry.photo == nil, let photo = item.photoJPEG.flatMap({ Data(base64Encoded: $0) }) { entry.photo = photo }
            if entry.leftoverPhoto == nil, let photo = item.leftoverPhotoJPEG.flatMap({ Data(base64Encoded: $0) }) { entry.leftoverPhoto = photo }
            if entry.note.isEmpty, let note = item.note { entry.note = note }
            if entry.itemCount == 0, let count = item.itemCount { entry.itemCount = count }
            if entry.method.isEmpty, let method = item.method { entry.method = method }
            if isNew, item.skipped == true, foods.isEmpty { entry.skipped = true }

            var unmatched = entry.foods
            var addedHere = 0
            for f in foods {
                let quantity = f.quantity ?? 1
                let label = f.portion ?? Portion.gramsLabel
                let addedAt = f.addedAt ?? item.loggedAt ?? day
                if let i = unmatched.firstIndex(where: { same($0, foodID: f.foodID ?? 0, label: label, quantity: quantity, addedAt: addedAt) }) {
                    unmatched.remove(at: i)
                    continue
                }
                let food = loggedFood(from: f, label: label, quantity: quantity, addedAt: addedAt)
                context.insert(food)
                food.entry = entry
                addedHere += 1
            }
            if !isNew && addedHere > 0 { entry.skipped = false }
            result.foodsAdded += addedHere
            if isNew { result.mealsAdded += 1 } else if addedHere == 0 { result.skipped += 1 }
        }

        var existingWater = replace ? [] : ((try? context.fetch(FetchDescriptor<WaterSip>())) ?? [])
        for w in file.water ?? [] {
            if let i = existingWater.firstIndex(where: { abs($0.at.timeIntervalSince(w.at)) < 1 }) {
                existingWater.remove(at: i)
                continue
            }
            context.insert(WaterSip(at: w.at, milliliters: w.milliliters ?? 0))
            result.waterAdded += 1
        }

        let favorites = (try? context.fetch(FetchDescriptor<FavoriteMeal>())) ?? []
        for fav in file.favorites ?? [] where !favorites.contains(where: {
            $0.name.caseInsensitiveCompare(fav.name) == .orderedSame && $0.foods.count == fav.ingredients.count
        }) {
            let made = FavoriteMeal(name: fav.name, servings: fav.servings, pinned: fav.pinned)
            made.createdAt = fav.createdAt
            context.insert(made)
            for (i, ing) in fav.ingredients.enumerated() {
                let food = FavoriteFood(foodID: ing.foodID, name: ing.name, portionLabel: ing.portion,
                                        gramsPerUnit: ing.gramsPerUnit, quantity: ing.quantity, per100g: ing.per100g, order: i)
                context.insert(food)
                food.favorite = made
            }
            result.favoritesAdded += 1
        }

        let mine = (try? context.fetch(FetchDescriptor<PersonalFood>())) ?? []
        for f in file.myFoods ?? [] where !mine.contains(where: {
            $0.foodID == f.foodID || $0.name.caseInsensitiveCompare(f.name) == .orderedSame
        }) {
            let food = PersonalFood(foodID: f.foodID < 0 ? f.foodID : PersonalFood.newFoodID(existing: mine), name: f.name)
            food.groupRaw = f.group
            food.servingLabel = f.servingLabel
            food.servingGrams = f.servingGrams
            food.groupAmount = f.groupAmount
            food.calories = f.calories
            food.saturatedFat = f.saturatedFat
            food.addedSugar = f.addedSugar
            food.createdAt = f.createdAt
            context.insert(food)
            result.myFoodsAdded += 1
        }

        guard MealLog.save(context) else { return nil }
        if restoreProfile, let profile = file.profile, let profileStore {
            profileStore.profile = profile
            ReminderScheduler.refresh(for: profile)
            result.profileRestored = true
        }
        return result
    }

    private static func same(_ food: LoggedFood, foodID: Int, label: String, quantity: Double, addedAt: Date) -> Bool {
        food.foodID == foodID && food.portionLabel == label && abs(food.quantity - quantity) < 0.001
            && abs(food.addedAt.timeIntervalSince(addedAt)) < 1
    }

    private static func loggedFood(from f: FileFood, label: String, quantity: Double, addedAt: Date) -> LoggedFood {
        let gramsPerUnit: Double = {
            if label == Portion.gramsLabel { return 1 }
            if let g = f.gramsPerUnit, g > 0 { return g }
            if let g = f.grams, g > 0, quantity > 0 { return g / (quantity * (f.eatenFraction ?? 1)) }
            return 100
        }()
        let per100g: Nutrients = {
            if let n = f.per100g { return n }
            if let n = f.nutrients, let g = f.grams, g > 0 { return n.scaled(100 / g) }
            return Nutrients()
        }()
        let portion = label == Portion.gramsLabel ? Portion.gram : Portion(label: label, grams: gramsPerUnit)
        let food = Food.snapshot(id: f.foodID ?? 0, name: f.name ?? "Food", per100g: per100g, portion: portion)
        let tag = f.tag.map { CGPoint(x: $0.x, y: $0.y) }
        let logged = LoggedFood(food: food, portion: portion, quantity: quantity, addedAt: addedAt, tag: tag)
        logged.eatenFraction = min(1, max(0, f.eatenFraction ?? 1))
        return logged
    }
}
