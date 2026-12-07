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
            content.body = reminder.message.isEmpty ? meal.defaultReminderMessage : reminder.message
            content.sound = .default
            var components = DateComponents()
            components.hour = reminder.hour
            components.minute = reminder.minute
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
            center.add(UNNotificationRequest(identifier: "nouri.reminder.\(meal.rawValue)", content: content, trigger: trigger))
        }
    }

}
