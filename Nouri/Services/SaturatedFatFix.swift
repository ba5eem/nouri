import Foundation
import SwiftData

/// One-time repair (issue #5). Foods logged before the data fix carry the old "saturated fat" value,
/// which was really USDA "solid fats". Replace it with the FNDDS saturated fat from the updated food list.
@MainActor
enum SaturatedFatFix {
    private static let key = "nouri.fix.saturatedFat.v1"

    static func runOnce(database: FoodDatabase, context: ModelContext, defaults: UserDefaults = .standard) {
        guard database.isLoaded, !defaults.bool(forKey: key),
              let foods = try? context.fetch(FetchDescriptor<LoggedFood>()) else { return }
        for logged in foods {
            guard let food = database.food(id: logged.foodID) else { continue }
            var values = logged.per100g
            values.saturatedFat = food.per100g.saturatedFat
            logged.per100g = values
        }
        MealLog.save(context)
        defaults.set(true, forKey: key)
    }
}
