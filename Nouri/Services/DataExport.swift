import Foundation
import SwiftData

/// Exports everything as JSON the person owns, to share however they like.
enum DataExport {
    struct ExportedFood: Codable {
        let foodID: Int
        let name: String
        let portion: String
        let quantity: Double
        let eatenFraction: Double
        let grams: Double
        let nutrients: Nutrients
    }

    struct ExportedMeal: Codable {
        let day: Date
        let meal: String
        let loggedAt: Date
        let foods: [ExportedFood]
    }

    struct Export: Codable {
        let app: String
        let exportedAt: Date
        let profile: Profile
        let meals: [ExportedMeal]
    }

    static func makeFile(entries: [MealEntry], profile: Profile) throws -> URL {
        let meals = entries.sorted { ($0.day, $0.meal.order) < ($1.day, $1.meal.order) }.map { entry in
            ExportedMeal(day: entry.day, meal: entry.meal.rawValue, loggedAt: entry.loggedAt, foods: entry.sortedFoods.map {
                ExportedFood(foodID: $0.foodID, name: $0.name, portion: $0.portionLabel, quantity: $0.quantity,
                             eatenFraction: $0.eatenFraction, grams: $0.grams, nutrients: $0.nutrients)
            })
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(Export(app: "Nouri", exportedAt: .now, profile: profile, meals: meals))
        let stamp = Date.now.formatted(.iso8601.year().month().day())
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("nouri-\(stamp).json")
        try data.write(to: url, options: .atomic)
        return url
    }
}
