import Foundation
import SwiftData

/// Everything eaten in one meal slot on one day.
@Model
final class MealEntry {
    var id: UUID = UUID()
    /// Start of the day this meal belongs to.
    var day: Date = Date()
    var mealRaw: String = Meal.breakfast.rawValue
    var loggedAt: Date = Date()
    @Attribute(.externalStorage) var photo: Data? = nil
    @Relationship(deleteRule: .cascade, inverse: \LoggedFood.entry)
    var foods: [LoggedFood] = []

    init(day: Date, meal: Meal, loggedAt: Date = .now, photo: Data? = nil) {
        self.day = Calendar.current.startOfDay(for: day)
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

    var summary: String {
        let names = sortedFoods.map(\.name)
        switch names.count {
        case 0: return "Nothing yet"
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
    var entry: MealEntry?

    init(food: Food, portion: Portion, quantity: Double, addedAt: Date = .now) {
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

    var grams: Double { gramsPerUnit * quantity * eatenFraction }
    var nutrients: Nutrients { per100g.scaled(grams / 100) }

    var portionDescription: String {
        let q = Fractions.format(quantity)
        return quantity == 1 ? portionLabel : "\(q) × \(portionLabel)"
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
