import Foundation
import SwiftData

/// Removes meal photos older than the retention period (28 days by default, as in Portion Size).
@MainActor
enum PhotoCleanup {
    static func run(retentionDays: Int, context: ModelContext) {
        guard retentionDays > 0,
              let cutoff = Calendar.current.date(byAdding: .day, value: -retentionDays, to: .now),
              let entries = try? context.fetch(FetchDescriptor<MealEntry>()) else { return }
        var changed = false
        for entry in entries where entry.loggedAt < cutoff && (entry.photo != nil || entry.leftoverPhoto != nil) {
            entry.photo = nil
            entry.leftoverPhoto = nil
            MealLog.clearTags(of: entry)  // tags belonged to the removed picture (#38)
            changed = true
        }
        if changed { MealLog.save(context) }
    }
}
