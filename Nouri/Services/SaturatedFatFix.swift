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
        // Marked done only once the repair is stored; a failed save is retried next launch (#22).
        // Re-running is harmless: it sets the same catalog value again.
        do {
            if context.hasChanges { try context.save() }
            defaults.set(true, forKey: key)
        } catch {
            context.rollback()
            UsageLog.shared.error("Saturated fat repair not saved: \(error.localizedDescription)")
        }
    }
}
