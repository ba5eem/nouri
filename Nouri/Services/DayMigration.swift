import Foundation
import SwiftData

/// Keeps meals on the calendar date they were logged for when the phone's time zone changes (#20).
///
/// Policy: a meal belongs to a calendar date (`dayKey`), not to an instant. A breakfast logged on 1 May in
/// Manila is still 1 May breakfast when viewed in Los Angeles. `MealEntry.day` is a cache of that date's
/// midnight in the current zone, so every screen can keep comparing `day` to its own `startOfDay`.
@MainActor
enum DayMigration {
    static func run(context: ModelContext, calendar: Calendar = .current) {
        guard let all = try? context.fetch(FetchDescriptor<MealEntry>()) else { return }

        // 0. Earlier versions read keys in the iPhone's calendar system (#68). A key made under, say, the Buddhist
        //    calendar looks centuries off in Gregorian: rebuild it from the meal's midnight, or from when it was
        //    logged if that midnight was already moved.
        for entry in all where entry.dayKey != 0 && !CivilDay.isPlausible(entry.dayKey) {
            let fromDay = CivilDay.key(for: entry.day, calendar: calendar)
            entry.dayKey = CivilDay.isPlausible(fromDay) ? fromDay : CivilDay.key(for: entry.loggedAt, calendar: calendar)
        }
        for sip in (try? context.fetch(FetchDescriptor<WaterSip>())) ?? [] where !CivilDay.isPlausible(sip.dayKey) {
            sip.dayKey = CivilDay.key(for: sip.at, calendar: calendar)
        }

        // 1. Older meals have no dayKey: their stored midnight was made in the zone they were logged in,
        //    which is almost always the zone the phone is in at the first launch of this version.
        for entry in all where entry.dayKey == 0 {
            entry.dayKey = CivilDay.key(for: entry.day, calendar: calendar)
        }

        // 2. Re-anchor the cached midnight to the current zone.
        for entry in all {
            if let start = CivilDay.start(of: entry.dayKey, calendar: calendar), start != entry.day {
                entry.day = start
            }
        }

        // 3. Earlier versions could split one meal into two records after travel. Join them when nothing would be lost.
        let groups = Dictionary(grouping: all.filter { !$0.isDeleted }) { "\($0.dayKey)|\($0.mealRaw)" }
        for (_, group) in groups where group.count > 1 {
            let ordered = group.sorted { $0.loggedAt < $1.loggedAt }
            let keeper = ordered[0]
            for extra in ordered.dropFirst() {
                // Two different photos can't share one meal; keep both records rather than drop a picture.
                if let a = keeper.photo, let b = extra.photo, a != b { continue }
                if let a = keeper.leftoverPhoto, let b = extra.leftoverPhoto, a != b { continue }
                if keeper.photo == nil { keeper.photo = extra.photo }
                if keeper.leftoverPhoto == nil { keeper.leftoverPhoto = extra.leftoverPhoto }
                let notes = [keeper.note, extra.note].filter { !$0.isEmpty }
                keeper.note = notes.joined(separator: "\n")
                keeper.itemCount += extra.itemCount
                keeper.skipped = keeper.skipped && extra.skipped && extra.foods.isEmpty
                if keeper.method.isEmpty { keeper.method = extra.method }
                keeper.loggedAt = max(keeper.loggedAt, extra.loggedAt)
                let moving = extra.foods
                for food in moving { food.entry = keeper }
                if !moving.isEmpty { keeper.skipped = false }
                context.delete(extra)
            }
        }

        MealLog.save(context)
    }
}
