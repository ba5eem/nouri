import Foundation
import CoreGraphics
import SwiftData

/// Everything eaten in one meal slot on one day.
@Model
final class MealEntry {
    var id: UUID = UUID()
    /// Start of the meal's day in the phone's current time zone. A cache of `dayKey`, re-anchored when the zone changes.
    var day: Date = Date()
    /// The calendar date the meal belongs to, as yyyymmdd. Stays the same when travelling (#20). 0 = not migrated yet.
    var dayKey: Int = 0
    var mealRaw: String = Meal.breakfast.rawValue
    var loggedAt: Date = Date()
    @Attribute(.externalStorage) var photo: Data? = nil
    /// Words about the meal: a "from memory" description or a photo-only caption.
    var note: String = ""
    /// Photo-only entries: how many items are in the picture.
    var itemCount: Int = 0
    /// "Did not eat" for this slot.
    var skipped: Bool = false
    /// What was left on the plate afterwards.
    @Attribute(.externalStorage) var leftoverPhoto: Data? = nil
    /// How it was logged (search, photoTag, photoOnly, memory, recent, usual), for the on-device usage log.
    var method: String = ""
    @Relationship(deleteRule: .cascade, inverse: \LoggedFood.entry)
    var foods: [LoggedFood] = []

    init(day: Date, meal: Meal, loggedAt: Date = .now, photo: Data? = nil) {
        self.day = Calendar.current.startOfDay(for: day)
        self.dayKey = CivilDay.key(for: day)
        self.mealRaw = meal.rawValue
        self.loggedAt = loggedAt
        self.photo = photo
    }

    var meal: Meal {
        get { Meal(rawValue: mealRaw) ?? .breakfast }
        set { mealRaw = newValue.rawValue }
    }

    var sortedFoods: [LoggedFood] { foods.sorted { $0.addedAt < $1.addedAt } }

    var nutrients: Nutrients { foods.reduce(.zero) { $0 + $1.nutrients } }

    var isPhotoOnly: Bool { foods.isEmpty && photo != nil && !skipped }

    /// "Didn't eat" is only for a slot with nothing in it, so it never hides a photo, note or food (#84).
    var canSkip: Bool { foods.isEmpty && photo == nil && leftoverPhoto == nil && note.isEmpty }

    /// Share of the whole meal eaten, averaged over its foods.
    var eatenShare: Double {
        guard !foods.isEmpty else { return 1 }
        return foods.reduce(0) { $0 + $1.eatenFraction } / Double(foods.count)
    }

    var summary: String {
        if skipped { return "Didn't eat" }
        let names = sortedFoods.map { $0.name.shortFoodName }
        switch names.count {
        case 0:
            if !note.isEmpty { return note }
            if photo != nil { return itemCount > 0 ? "Photo · \(itemCount) items" : "Photo" }
            return "Nothing yet"
        case 1, 2: return names.joined(separator: " & ")
        default: return "\(names[0]), \(names[1]) +\(names.count - 2)"
        }
    }
}

/// One food in a meal, with a snapshot of its nutrition so history never changes.
@Model
final class LoggedFood {
    var id: UUID = UUID()
    var foodID: Int = 0
    var name: String = ""
    var portionLabel: String = ""
    var gramsPerUnit: Double = 100
    var quantity: Double = 1
    /// Share actually eaten (leftovers): 1 = all of it.
    var eatenFraction: Double = 1
    var per100g: Nutrients = Nutrients()
    var addedAt: Date = Date()
    /// Where this food was tagged in the meal photo (0–1 of width and height); −1 when not tagged.
    var tagX: Double = -1
    var tagY: Double = -1
    var entry: MealEntry?

    init(food: Food, portion: Portion, quantity: Double, addedAt: Date = .now, tag: CGPoint? = nil) {
        if let tag {
            self.tagX = Double(tag.x)
            self.tagY = Double(tag.y)
        }
        self.foodID = food.id
        self.name = food.name
        self.portionLabel = portion.label
        self.gramsPerUnit = portion.grams
        self.quantity = quantity
        self.per100g = food.per100g
        self.addedAt = addedAt
    }

    /// A copy for repeating a meal.
    init(copying other: LoggedFood, addedAt: Date = .now) {
        self.foodID = other.foodID
        self.name = other.name
        self.portionLabel = other.portionLabel
        self.gramsPerUnit = other.gramsPerUnit
        self.quantity = other.quantity
        self.per100g = other.per100g
        self.addedAt = addedAt
    }

    var tag: CGPoint? { tagX >= 0 && tagY >= 0 ? CGPoint(x: tagX, y: tagY) : nil }

    /// True when the amount was typed in grams rather than chosen as a portion.
    var isGrams: Bool { portionLabel == Portion.gramsLabel }

    var grams: Double { gramsPerUnit * quantity * eatenFraction }
    var nutrients: Nutrients { per100g.scaled(grams / 100) }

    var portionDescription: String {
        if isGrams { return "\(quantity.safeInt) g" }
        let q = Fractions.format(quantity)
        return quantity == 1 ? portionLabel : "\(q) × \(portionLabel)"
    }
}

/// Calendar dates that don't depend on the time zone (#20).
/// A meal belongs to the date it was logged for, wherever the phone is when you look at it later.
enum CivilDay {
    /// Keys are always Gregorian yyyymmdd, whatever calendar system the iPhone uses (#68). Only the
    /// calendar's time zone is used, which keeps the time-zone policy of #20.
    static func gregorian(in timeZone: TimeZone = .current) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    static func key(for date: Date, calendar: Calendar = .current) -> Int {
        let c = gregorian(in: calendar.timeZone).dateComponents([.year, .month, .day], from: date)
        return (c.year ?? 2000) * 10_000 + (c.month ?? 1) * 100 + (c.day ?? 1)
    }

    /// Start of that calendar date in `calendar`'s time zone.
    static func start(of key: Int, calendar: Calendar = .current) -> Date? {
        guard key > 0 else { return nil }
        let g = gregorian(in: calendar.timeZone)
        let comps = DateComponents(year: key / 10_000, month: (key / 100) % 100, day: key % 100)
        return g.date(from: comps).map { g.startOfDay(for: $0) }
    }

    /// False for keys from another calendar system, e.g. a Buddhist year 2569 saved by an earlier version.
    static func isPlausible(_ key: Int, now: Date = .now) -> Bool {
        let year = key / 10_000
        let thisYear = gregorian().component(.year, from: now)
        return year > 1900 && year <= thisYear + 1
    }
}

enum Fractions {
    /// 0.5 → "½", 1.5 → "1½", 2 → "2".
    static func format(_ value: Double) -> String {
        let whole = Int(value)
        let rest = value - Double(whole)
        let glyph: String
        switch rest {
        case 0.2..<0.3: glyph = "¼"
        case 0.3..<0.4: glyph = "⅓"
        case 0.4..<0.6: glyph = "½"
        case 0.6..<0.7: glyph = "⅔"
        case 0.7..<0.8: glyph = "¾"
        default: glyph = ""
        }
        if glyph.isEmpty { return value.formatted(.number.precision(.fractionLength(0...1))) }
        return whole == 0 ? glyph : "\(whole)\(glyph)"
    }
}

/// One thing that happened in the app, kept on the phone for the usage dashboard.
@Model
final class UsageEvent {
    var date: Date = Date()
    var name: String = ""
    var detail: String = ""

    init(name: String, detail: String = "", date: Date = .now) {
        self.name = name
        self.detail = detail
        self.date = date
    }
}
