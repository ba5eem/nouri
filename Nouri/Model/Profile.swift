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

enum Appearance: String, Codable, CaseIterable, Identifiable, Sendable {
    case light, dark, system
    var id: String { rawValue }
    var label: String {
        switch self {
        case .light: return "Light"
        case .dark: return "Dark"
        case .system: return "Match iPhone"
        }
    }
}

/// Pip's look. Purely for fun: it changes nothing else.
enum PipCharacter: String, Codable, CaseIterable, Identifiable, Sendable {
    case puff, blossom, heart, pebble
    var id: String { rawValue }
    var label: String {
        switch self {
        case .puff: return "Puff"
        case .blossom: return "Blossom"
        case .heart: return "Heart"
        case .pebble: return "Pebble"
        }
    }
}

enum PipColor: String, Codable, CaseIterable, Identifiable, Sendable {
    case butter, peach, mint, sky, lavender, berry
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    /// (body, shadow underneath) as hex.
    var hex: (body: UInt32, shade: UInt32) {
        switch self {
        case .butter: return (0xF2D88F, 0xE9C566)
        case .peach: return (0xF8C4A4, 0xEEA57E)
        case .mint: return (0xBFE5C8, 0x96D0A6)
        case .sky: return (0xBFDDF5, 0x93C3E8)
        case .lavender: return (0xD9CCF2, 0xBBA8E4)
        case .berry: return (0xF5B8CE, 0xE891B1)
        }
    }
}

struct Reminder: Codable, Equatable, Sendable {
    var enabled: Bool
    var hour: Int
    var minute: Int
    var message: String

    enum CodingKeys: String, CodingKey { case enabled, hour, minute, message }

    init(enabled: Bool, hour: Int, minute: Int, message: String) {
        self.enabled = enabled
        self.hour = hour
        self.minute = minute
        self.message = message
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
        hour = try c.decodeIfPresent(Int.self, forKey: .hour) ?? 8
        minute = try c.decodeIfPresent(Int.self, forKey: .minute) ?? 0
        message = try c.decodeIfPresent(String.self, forKey: .message) ?? ""
    }
}

extension Meal {
    /// The original app's default reminder messages.
    var defaultReminderMessage: String {
        switch self {
        case .breakfast: return "Time for breakfast!"
        case .morningSnack: return "Snack time!"
        case .lunch: return "Time for lunch!"
        case .afternoonSnack: return "Another snack!"
        case .dinner: return "Time for dinner!"
        case .eveningSnack: return "Evening snack!"
        }
    }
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
    var pipCharacter: PipCharacter = .puff
    var pipColor: PipColor = .butter
    var reminders: [String: Reminder] = [:]
    /// Playful water nudges a few times a day (issue #49). Off by default.
    var waterReminders: Bool = false
    var appearance: Appearance = .light
    /// "Hide screens": the Portion Summary (Insights) and Videos (Learn).
    var showInsights: Bool = true
    var showLearn: Bool = true
    /// Legacy (kept so old profiles decode). Photos are no longer removed automatically (issue #2).
    var photoRetentionDays: Int = 0
    /// Opt-in: remove meal photos older than 28 days at launch. Off by default.
    var autoRemoveOldPhotos: Bool = false

    init() {}

    var isComplete: Bool { sex != nil && age != nil && heightCm != nil && weightKg != nil }

    func reminder(for meal: Meal) -> Reminder {
        reminders[meal.rawValue] ?? Reminder(enabled: false, hour: meal.defaultTime.hour, minute: meal.defaultTime.minute,
                                             message: meal.defaultReminderMessage)
    }

    enum CodingKeys: String, CodingKey {
        case sex, age, heightCm, weightKg, activity, plan, lifeStage, trimester, breastfeedingStage, weightGoal, units
        case pipEnabled, pipCharacter, pipColor, reminders, waterReminders, appearance, showInsights, showLearn, photoRetentionDays, autoRemoveOldPhotos
    }

    /// Every field is optional when reading, so adding settings never wipes a saved profile.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Profile.defaults
        sex = try? c.decodeIfPresent(Sex.self, forKey: .sex)
        age = try? c.decodeIfPresent(Int.self, forKey: .age)
        heightCm = try? c.decodeIfPresent(Double.self, forKey: .heightCm)
        weightKg = try? c.decodeIfPresent(Double.self, forKey: .weightKg)
        activity = (try? c.decodeIfPresent(Activity.self, forKey: .activity)) ?? d.activity
        plan = (try? c.decodeIfPresent(EatingPlan.self, forKey: .plan)) ?? d.plan
        lifeStage = (try? c.decodeIfPresent(LifeStage.self, forKey: .lifeStage)) ?? d.lifeStage
        trimester = (try? c.decodeIfPresent(Trimester.self, forKey: .trimester)) ?? d.trimester
        breastfeedingStage = (try? c.decodeIfPresent(BreastfeedingStage.self, forKey: .breastfeedingStage)) ?? d.breastfeedingStage
        weightGoal = (try? c.decodeIfPresent(WeightGoal.self, forKey: .weightGoal)) ?? d.weightGoal
        units = (try? c.decodeIfPresent(UnitSystem.self, forKey: .units)) ?? d.units
        pipEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .pipEnabled)) ?? d.pipEnabled
        // "clover" was replaced by "heart" (issue #50).
        let character = try? c.decodeIfPresent(String.self, forKey: .pipCharacter)
        pipCharacter = character.flatMap { $0 == "clover" ? .heart : PipCharacter(rawValue: $0) } ?? d.pipCharacter
        pipColor = (try? c.decodeIfPresent(PipColor.self, forKey: .pipColor)) ?? d.pipColor
        reminders = (try? c.decodeIfPresent([String: Reminder].self, forKey: .reminders)) ?? d.reminders
        waterReminders = (try? c.decodeIfPresent(Bool.self, forKey: .waterReminders)) ?? d.waterReminders
        appearance = (try? c.decodeIfPresent(Appearance.self, forKey: .appearance)) ?? d.appearance
        showInsights = (try? c.decodeIfPresent(Bool.self, forKey: .showInsights)) ?? d.showInsights
        showLearn = (try? c.decodeIfPresent(Bool.self, forKey: .showLearn)) ?? d.showLearn
        photoRetentionDays = (try? c.decodeIfPresent(Int.self, forKey: .photoRetentionDays)) ?? d.photoRetentionDays
        autoRemoveOldPhotos = (try? c.decodeIfPresent(Bool.self, forKey: .autoRemoveOldPhotos)) ?? d.autoRemoveOldPhotos
    }

    private static let defaults = Profile()
}
