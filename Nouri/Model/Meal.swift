import Foundation

/// The six meal slots, as in the original Portion Size app.
enum Meal: String, CaseIterable, Codable, Identifiable, Sendable {
    case breakfast, morningSnack, lunch, afternoonSnack, dinner, eveningSnack

    var id: String { rawValue }

    var name: String {
        switch self {
        case .breakfast: return "Breakfast"
        case .morningSnack: return "Morning snack"
        case .lunch: return "Lunch"
        case .afternoonSnack: return "Afternoon snack"
        case .dinner: return "Dinner"
        case .eveningSnack: return "Evening snack"
        }
    }

    /// Short label for chips, so the three snacks stay distinct.
    var shortName: String {
        switch self {
        case .morningSnack: return "Morning"
        case .afternoonSnack: return "Afternoon"
        case .eveningSnack: return "Evening"
        default: return name
        }
    }

    var order: Int { Meal.allCases.firstIndex(of: self) ?? 0 }

    /// Default reminder time (hour, minute).
    var defaultTime: (hour: Int, minute: Int) {
        switch self {
        case .breakfast: return (8, 0)
        case .morningSnack: return (10, 30)
        case .lunch: return (12, 30)
        case .afternoonSnack: return (15, 30)
        case .dinner: return (18, 30)
        case .eveningSnack: return (20, 30)
        }
    }

    /// The meal that fits a time of day.
    static func suggested(for date: Date, calendar: Calendar = .current) -> Meal {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        let minutes = (c.hour ?? 12) * 60 + (c.minute ?? 0)
        switch minutes {
        case 300..<600: return .breakfast        // 5:00–10:00
        case 600..<690: return .morningSnack     // 10:00–11:30
        case 690..<840: return .lunch            // 11:30–14:00
        case 840..<1020: return .afternoonSnack  // 14:00–17:00
        case 1020..<1230: return .dinner         // 17:00–20:30
        default: return .eveningSnack
        }
    }
}
