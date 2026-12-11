import Foundation

enum Sex: String, Codable, CaseIterable, Identifiable, Sendable {
    case female, male
    var id: String { rawValue }
    var label: String { self == .female ? "Female" : "Male" }
}

/// Matches the original app's physicalActivity values.
/// The four activity levels of the 2023 Dietary Reference Intakes for Energy (#105).
/// Raw values are kept from the older three choices so saved profiles still load:
/// "less than 30 min" is inactive, "30–60 min" low active, "more than 60 min" active.
enum Activity: String, Codable, CaseIterable, Identifiable, Sendable {
    case lessThan30, between30And60, moreThan60, veryActive
    var id: String { rawValue }
    var label: String {
        switch self {
        case .lessThan30: return "Mostly sitting"
        case .between30And60: return "Lightly active"
        case .moreThan60: return "Active"
        case .veryActive: return "Very active"
        }
    }
    /// What a typical day looks like, in plain words.
    var example: String {
        switch self {
        case .lessThan30: return "Everyday tasks only: desk work, errands, light chores."
        case .between30And60: return "About an hour of walking a day, or a job on your feet."
        case .moreThan60: return "About two hours of moving a day: a long walk plus a workout, a bike ride or a game of tennis."
        case .veryActive: return "Hard training most days, like a run plus sports, or heavy physical work."
        }
    }
}

/// Eating patterns. The raw value "usda" is kept so saved profiles load; it now means the DGA 2025–2030 (#113).
enum EatingPlan: String, Codable, CaseIterable, Identifiable, Sendable {
    case usda, mediterranean, vegetarian, dash, paleo, keto
    var id: String { rawValue }
    var label: String {
        switch self {
        case .usda: return "Dietary Guidelines"
        case .mediterranean: return "Mediterranean"
        case .vegetarian: return "Vegetarian"
        case .dash: return "DASH"
        case .paleo: return "Paleo"
        case .keto: return "Keto"
        }
    }
    var summary: String {
        switch self {
        case .usda:
            return "Dietary Guidelines for Americans 2025–2030: real food, protein at every meal, full-fat dairy, plenty of vegetables and fruit, whole grains."
        case .mediterranean:
            return "Healthy Mediterranean-Style (DGA 2020–2025, Table A3-5): more fruit and seafood, less dairy."
        case .vegetarian:
            return "Healthy Vegetarian (DGA 2020–2025, Table A3-4): no meat or seafood; protein from eggs, beans, soy, nuts and seeds, with dairy."
        case .dash:
            return "DASH (NIH NHLBI): made to help lower blood pressure. Lots of vegetables, fruit and low-fat dairy, with nuts and beans most days."
        case .paleo:
            return "Paleo: no grains or dairy; more vegetables and protein foods. Nouri’s adaptation, not an official pattern."
        case .keto:
            return "Keto: no grains and very little fruit; vegetables, protein foods and full-fat dairy. Nouri doesn’t count carbs. Nouri’s adaptation, not an official pattern. Talk to a health professional first, especially if you’re pregnant, have diabetes or kidney disease, or take medication."
        }
    }
}

/// Intermittent fasting as an eating window (#112). It works with any pattern and changes no amounts.
enum EatingWindow: String, Codable, CaseIterable, Identifiable, Sendable {
    case off, twelve, ten, eight
    var id: String { rawValue }
    var hours: Int? {
        switch self {
        case .off: return nil
        case .twelve: return 12
        case .ten: return 10
        case .eight: return 8
        }
    }
    var label: String {
        switch self {
        case .off: return "Off"
        case .twelve: return "12 hours (12:12)"
        case .ten: return "10 hours (14:10)"
        case .eight: return "8 hours (16:8)"
        }
    }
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

enum WeekStart: String, Codable, CaseIterable, Identifiable, Sendable {
    case system, sunday, monday
    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: return "Match iPhone"
        case .sunday: return "Sunday"
        case .monday: return "Monday"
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
    /// Intermittent fasting: how long the eating window is, and when it opens (hour of the day) (#112).
    var eatingWindow: EatingWindow = .off
    var eatingWindowStartHour: Int = 10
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
    /// Water breaks a day (2, 4 or 6), spread evenly between these times (minutes after midnight) (#57).
    var waterReminderCount: Int = 4
    var waterFromMinute: Int = 600
    var waterUntilMinute: Int = 1050
    /// One switch that holds every reminder without losing their settings (#56).
    var remindersPaused: Bool = false
    /// Pip's occasional thinking bubbles (#58).
    var pipDaydreams: Bool = true
    /// All of Nouri's vibrations (#59).
    var hapticsEnabled: Bool = true
    /// The water drop on Today and in the Diary (#60).
    var showWater: Bool = true
    /// Today without the usual-meal chips and hint text (#61).
    var simpleToday: Bool = false
    /// First day of the week in the Diary (#55).
    var weekStart: WeekStart = .system
    /// A gentle card in Me suggesting an export now and then (#62).
    var backupReminders: Bool = true
    /// When a backup file was last shared or saved somewhere. Making the file alone doesn’t count (#81).
    var lastBackupAt: Date? = nil
    var backupNudgeSnoozedAt: Date? = nil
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
        case sex, age, heightCm, weightKg, activity, plan, eatingWindow, eatingWindowStartHour, lifeStage, trimester, breastfeedingStage, weightGoal, units
        case pipEnabled, pipCharacter, pipColor, reminders, waterReminders, waterReminderCount, waterFromMinute, waterUntilMinute
        case remindersPaused, pipDaydreams, hapticsEnabled, showWater, simpleToday, weekStart, backupReminders, lastBackupAt
        case backupNudgeSnoozedAt, appearance, showInsights, showLearn, photoRetentionDays, autoRemoveOldPhotos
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
        eatingWindow = (try? c.decodeIfPresent(EatingWindow.self, forKey: .eatingWindow)) ?? d.eatingWindow
        eatingWindowStartHour = min(23, max(0, (try? c.decodeIfPresent(Int.self, forKey: .eatingWindowStartHour)) ?? d.eatingWindowStartHour))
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
        waterReminderCount = (try? c.decodeIfPresent(Int.self, forKey: .waterReminderCount)) ?? d.waterReminderCount
        waterFromMinute = (try? c.decodeIfPresent(Int.self, forKey: .waterFromMinute)) ?? d.waterFromMinute
        waterUntilMinute = (try? c.decodeIfPresent(Int.self, forKey: .waterUntilMinute)) ?? d.waterUntilMinute
        remindersPaused = (try? c.decodeIfPresent(Bool.self, forKey: .remindersPaused)) ?? d.remindersPaused
        pipDaydreams = (try? c.decodeIfPresent(Bool.self, forKey: .pipDaydreams)) ?? d.pipDaydreams
        hapticsEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .hapticsEnabled)) ?? d.hapticsEnabled
        showWater = (try? c.decodeIfPresent(Bool.self, forKey: .showWater)) ?? d.showWater
        simpleToday = (try? c.decodeIfPresent(Bool.self, forKey: .simpleToday)) ?? d.simpleToday
        weekStart = (try? c.decodeIfPresent(WeekStart.self, forKey: .weekStart)) ?? d.weekStart
        backupReminders = (try? c.decodeIfPresent(Bool.self, forKey: .backupReminders)) ?? d.backupReminders
        lastBackupAt = try? c.decodeIfPresent(Date.self, forKey: .lastBackupAt)
        backupNudgeSnoozedAt = try? c.decodeIfPresent(Date.self, forKey: .backupNudgeSnoozedAt)
        appearance = (try? c.decodeIfPresent(Appearance.self, forKey: .appearance)) ?? d.appearance
        showInsights = (try? c.decodeIfPresent(Bool.self, forKey: .showInsights)) ?? d.showInsights
        showLearn = (try? c.decodeIfPresent(Bool.self, forKey: .showLearn)) ?? d.showLearn
        photoRetentionDays = (try? c.decodeIfPresent(Int.self, forKey: .photoRetentionDays)) ?? d.photoRetentionDays
        autoRemoveOldPhotos = (try? c.decodeIfPresent(Bool.self, forKey: .autoRemoveOldPhotos)) ?? d.autoRemoveOldPhotos
    }

    private static let defaults = Profile()

    /// The calendar for weeks in the Diary, starting on the chosen day.
    var weekCalendar: Calendar {
        var calendar = Calendar.current
        switch weekStart {
        case .system: break
        case .sunday: calendar.firstWeekday = 1
        case .monday: calendar.firstWeekday = 2
        }
        return calendar
    }

    /// Water break times (hour, minute), spread evenly from `waterFromMinute` to `waterUntilMinute`, on 5-minute marks.
    var waterTimes: [(hour: Int, minute: Int)] {
        let count = max(1, min(6, waterReminderCount))
        let from = max(0, min(1435, waterFromMinute))
        let until = max(from, min(1435, waterUntilMinute))
        let step = count > 1 ? Double(until - from) / Double(count - 1) : 0
        var seen = Set<Int>()
        return (0..<count).compactMap { i in
            let m = min(287, max(0, Int(((Double(from) + step * Double(i)) / 5).rounded()))) * 5
            guard seen.insert(m).inserted else { return nil }
            return (m / 60, m % 60)
        }
    }

    /// Show the backup card: on, there are meals, the last backup (if any) is over 30 days old,
    /// and it wasn't put off in the last 14 days.
    func needsBackupNudge(hasMeals: Bool, now: Date = .now) -> Bool {
        guard backupReminders, hasMeals else { return false }
        if let last = lastBackupAt, now.timeIntervalSince(last) < 30 * 86_400 { return false }
        if let snoozed = backupNudgeSnoozedAt, now.timeIntervalSince(snoozed) < 14 * 86_400 { return false }
        return true
    }
}

/// The eating window in words, for Today and Me (#112). Never a countdown or a warning.
enum EatingWindowClock {
    static func hourText(_ hour: Int) -> String {
        var parts = DateComponents()
        parts.hour = ((hour % 24) + 24) % 24
        parts.minute = 0
        let date = Calendar.current.date(from: parts) ?? .now
        return date.formatted(date: .omitted, time: .shortened)
    }

    /// Whether `hour` (0–23) falls inside a window that opens at `start` and lasts `length` hours.
    static func isOpen(hour: Int, start: Int, length: Int) -> Bool {
        ((hour - start) % 24 + 24) % 24 < length
    }

    /// For example "Eating window 10 AM – 6 PM", or "Your eating window opens at 10 AM" when it's closed.
    static func line(for profile: Profile, now: Date = .now) -> String? {
        guard let length = profile.eatingWindow.hours else { return nil }
        let start = profile.eatingWindowStartHour
        let hour = Calendar.current.component(.hour, from: now)
        if isOpen(hour: hour, start: start, length: length) {
            return "Eating window \(hourText(start)) – \(hourText(start + length))"
        }
        return "Your eating window opens at \(hourText(start))"
    }
}
