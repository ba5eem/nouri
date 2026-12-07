import Foundation

enum Sex: String, Codable, CaseIterable, Identifiable, Sendable {
    case female, male
    var id: String { rawValue }
    var label: String { self == .female ? "Female" : "Male" }
}

/// Matches the original app's physicalActivity values.
enum Activity: String, Codable, CaseIterable, Identifiable, Sendable {
    case lessThan30, between30And60, moreThan60
    var id: String { rawValue }
    var label: String {
        switch self {
        case .lessThan30: return "Less than 30 min a day"
        case .between30And60: return "30–60 min a day"
        case .moreThan60: return "More than 60 min a day"
        }
    }
}

enum EatingPlan: String, Codable, CaseIterable, Identifiable, Sendable {
    case usda, mediterranean
    var id: String { rawValue }
    var label: String { self == .usda ? "USDA healthy" : "Mediterranean" }
}

enum LifeStage: String, Codable, CaseIterable, Identifiable, Sendable {
    case none, pregnant, breastfeeding
    var id: String { rawValue }
    var label: String {
        switch self {
        case .none: return "Neither"
        case .pregnant: return "Pregnant"
        case .breastfeeding: return "Breastfeeding"
        }
    }
}

enum Trimester: String, Codable, CaseIterable, Identifiable, Sendable {
    case first, second, third
    var id: String { rawValue }
    var label: String { rawValue.capitalized + " trimester" }
}

enum BreastfeedingStage: String, Codable, CaseIterable, Identifiable, Sendable {
    case first6months, second6months
    var id: String { rawValue }
    var label: String { self == .first6months ? "0–6 months" : "6–12 months" }
}

enum WeightGoal: String, Codable, CaseIterable, Identifiable, Sendable {
    case maintain, lose, gain
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
}

enum UnitSystem: String, Codable, CaseIterable, Identifiable, Sendable {
    case imperial, metric
    var id: String { rawValue }
    var label: String { self == .imperial ? "lb · ft" : "kg · cm" }
}

struct Reminder: Codable, Equatable, Sendable {
    var enabled: Bool
    var hour: Int
    var minute: Int
}

struct Profile: Codable, Equatable, Sendable {
    var sex: Sex? = nil
    var age: Int? = nil
    var heightCm: Double? = nil
    var weightKg: Double? = nil
    var activity: Activity = .between30And60
    var plan: EatingPlan = .usda
    var lifeStage: LifeStage = .none
    var trimester: Trimester = .first
    var breastfeedingStage: BreastfeedingStage = .first6months
    var weightGoal: WeightGoal = .maintain
    var units: UnitSystem = .imperial
    var pipEnabled: Bool = true
    var reminders: [String: Reminder] = [:]

    var isComplete: Bool { sex != nil && age != nil && heightCm != nil && weightKg != nil }

    func reminder(for meal: Meal) -> Reminder {
        reminders[meal.rawValue] ?? Reminder(enabled: false, hour: meal.defaultTime.hour, minute: meal.defaultTime.minute)
    }
}
