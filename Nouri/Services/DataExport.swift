import Foundation
import SwiftData

/// Exports everything the person logged as JSON, to keep or move elsewhere.
/// Schema version 2 (#23) is documented in docs/DATA-EXPORT.md. The on-device usage log is not included.
enum DataExport {
    static let schemaVersion = 2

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

    struct Export: Codable {
        let app: String
        let schemaVersion: Int
        let exportedAt: Date
        let excluded: [String]
        let profile: Profile
        let meals: [ExportedMeal]
    }

    static func makeData(entries: [MealEntry], profile: Profile) throws -> Data {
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
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(Export(app: "Nouri", schemaVersion: schemaVersion, exportedAt: .now,
                                         excluded: ["usage log", "settings password"],
                                         profile: profile, meals: meals))
    }

    static func makeFile(entries: [MealEntry], profile: Profile) throws -> URL {
        let data = try makeData(entries: entries, profile: profile)
        let stamp = Date.now.formatted(.iso8601.year().month().day())
        return try ExportFiles.write(data, named: "nouri-\(stamp).json")
    }

    static func dateString(_ key: Int) -> String {
        String(format: "%04d-%02d-%02d", key / 10_000, (key / 100) % 100, key % 100)
    }
}
