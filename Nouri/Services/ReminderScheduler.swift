import Foundation
import UserNotifications

/// Gentle, optional meal reminders. Local notifications only.
enum ReminderScheduler {
    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func reschedule(for profile: Profile) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: Meal.allCases.map { "nouri.reminder.\($0.rawValue)" })
        for meal in Meal.allCases {
            let reminder = profile.reminder(for: meal)
            guard reminder.enabled else { continue }
            let content = UNMutableNotificationContent()
            content.title = "\(meal.name) time"
            content.body = prompt(for: meal)
            content.sound = .default
            var components = DateComponents()
            components.hour = reminder.hour
            components.minute = reminder.minute
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
            center.add(UNNotificationRequest(identifier: "nouri.reminder.\(meal.rawValue)", content: content, trigger: trigger))
        }
    }

    private static func prompt(for meal: Meal) -> String {
        switch meal {
        case .breakfast: return "What's on your plate this morning?"
        case .morningSnack: return "A little something? Add it in a tap."
        case .lunch: return "Enjoy lunch — add it when you're ready."
        case .afternoonSnack: return "Afternoon bite? Pip's curious."
        case .dinner: return "What's for dinner tonight?"
        case .eveningSnack: return "Anything to round off the day?"
        }
    }
}
