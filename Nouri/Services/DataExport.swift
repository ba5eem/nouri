import Foundation
import SwiftData

/// Exports everything the person logged as JSON, to keep or move elsewhere.
/// Schema version 4 adds `favorites` and `myFoods` (#70–#72); 3 added `water` (#49); version 2 (#23) is documented in docs/DATA-EXPORT.md. The on-device usage log is not included.
enum DataExport {
    static let schemaVersion = 4

    struct ExportedFood: Codable {
        let foodID: Int
        let name: String
        let portion: String
        let gramsPerUnit: Double
        let quantity: Double
        let eatenFraction: Double
        let grams: Double
        let addedAt: Date
        /// Where the food was tagged on the meal photo, 0–1 of width and height. Absent when not tagged.
        let tag: Tag?
        let per100g: Nutrients
        let nutrients: Nutrients
    }

    struct Tag: Codable {
        let x: Double
        let y: Double
    }

    struct ExportedMeal: Codable {
        /// Calendar date, yyyy-MM-dd. The same wherever the file is opened.
        let date: String
        let meal: String
        let loggedAt: Date
        let method: String
        let skipped: Bool
        let note: String
        let itemCount: Int
        /// Base64 JPEG, as stored in Nouri.
        let photoJPEG: String?
        let leftoverPhotoJPEG: String?
        let foods: [ExportedFood]
    }

    struct ExportedWater: Codable {
        /// Calendar date, yyyy-MM-dd.
        let date: String
        let at: Date
        /// Only when the person said how much.
        let milliliters: Double?
    }

    struct ExportedIngredient: Codable, Sendable {
        let foodID: Int
        let name: String
        let portion: String
        let gramsPerUnit: Double
        let quantity: Double
        let per100g: Nutrients
    }

    struct ExportedFavorite: Codable, Sendable {
        let name: String
        let pinned: Bool
        let servings: Double
        let createdAt: Date
        let ingredients: [ExportedIngredient]
    }

    /// A food added from a label. Amounts are per serving.
    struct ExportedPersonalFood: Codable, Sendable {
        let foodID: Int
        let name: String
        let group: String
        let servingLabel: String
        let servingGrams: Double
        let groupAmount: Double
        let calories: Double
        let saturatedFat: Double
        let addedSugar: Double
        let createdAt: Date
    }

    struct Export: Codable {
        let app: String
        let schemaVersion: Int
        let exportedAt: Date
        let excluded: [String]
        let profile: Profile
        let meals: [ExportedMeal]
        let water: [ExportedWater]
        let favorites: [ExportedFavorite]
        let myFoods: [ExportedPersonalFood]
    }

    static func makeData(entries: [MealEntry], water: [WaterSip] = [], favorites: [FavoriteMeal] = [],
                         myFoods: [PersonalFood] = [], profile: Profile) throws -> Data {
        let meals = entries.sorted { ($0.dayKey, $0.meal.order) < ($1.dayKey, $1.meal.order) }.map { entry in
            ExportedMeal(
                date: dateString(entry.dayKey),
                meal: entry.meal.rawValue,
                loggedAt: entry.loggedAt,
                method: entry.method,
                skipped: entry.skipped,
                note: entry.note,
                itemCount: entry.itemCount,
                photoJPEG: entry.photo?.base64EncodedString(),
                leftoverPhotoJPEG: entry.leftoverPhoto?.base64EncodedString(),
                foods: entry.sortedFoods.map { food in
                    ExportedFood(foodID: food.foodID, name: food.name, portion: food.portionLabel,
                                 gramsPerUnit: food.gramsPerUnit, quantity: food.quantity,
                                 eatenFraction: food.eatenFraction, grams: food.grams, addedAt: food.addedAt,
                                 tag: food.tag.map { Tag(x: Double($0.x), y: Double($0.y)) },
                                 per100g: food.per100g, nutrients: food.nutrients)
                })
        }
        let splashes = water.sorted { $0.at < $1.at }.map { sip in
            ExportedWater(date: dateString(sip.dayKey), at: sip.at, milliliters: sip.milliliters > 0 ? sip.milliliters : nil)
        }
        let savedFavorites = favorites.sorted { $0.createdAt < $1.createdAt }.map { f in
            ExportedFavorite(name: f.name, pinned: f.pinned, servings: f.servings, createdAt: f.createdAt,
                             ingredients: f.sortedFoods.map {
                                 ExportedIngredient(foodID: $0.foodID, name: $0.name, portion: $0.portionLabel,
                                                    gramsPerUnit: $0.gramsPerUnit, quantity: $0.quantity, per100g: $0.per100g)
                             })
        }
        let savedFoods = myFoods.sorted { $0.createdAt < $1.createdAt }.map { f in
            ExportedPersonalFood(foodID: f.foodID, name: f.name, group: f.groupRaw, servingLabel: f.servingLabel,
                                 servingGrams: f.servingGrams, groupAmount: f.groupAmount, calories: f.calories,
                                 saturatedFat: f.saturatedFat, addedSugar: f.addedSugar, createdAt: f.createdAt)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(Export(app: "Nouri", schemaVersion: schemaVersion, exportedAt: .now,
                                         excluded: ["usage log", "settings password"],
                                         profile: profile, meals: meals, water: splashes,
                                         favorites: savedFavorites, myFoods: savedFoods))
    }

    static func makeFile(entries: [MealEntry], water: [WaterSip] = [], favorites: [FavoriteMeal] = [],
                         myFoods: [PersonalFood] = [], profile: Profile) throws -> URL {
        let data = try makeData(entries: entries, water: water, favorites: favorites, myFoods: myFoods, profile: profile)
        let stamp = Date.now.formatted(.iso8601.year().month().day())
        return try ExportFiles.write(data, named: "nouri-\(stamp).json")
    }

    static func dateString(_ key: Int) -> String {
        String(format: "%04d-%02d-%02d", key / 10_000, (key / 100) % 100, key % 100)
    }
}
