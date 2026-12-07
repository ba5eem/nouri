import Foundation
import UIKit
import UserNotifications

/// Gentle, optional meal reminders. Local notifications only.
/// A reminder is shown as on only when notifications are allowed and it was actually scheduled (#26).
enum ReminderScheduler {
    enum Permission { case allowed, denied, notAsked }

    static func permission() async -> Permission {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: return .allowed
        case .denied: return .denied
        case .notDetermined: return .notAsked
        @unknown default: return .denied
        }
    }

    /// Asks if not asked yet. True when reminders can be delivered.
    static func requestPermission() async -> Bool {
        switch await permission() {
        case .allowed: return true
        case .denied: return false
        case .notAsked:
            return (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        }
    }

    /// Replaces Nouri's pending reminders. Returns the meals whose reminder couldn't be scheduled.
    @discardableResult
    static func reschedule(for profile: Profile) async -> [Meal] {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: Meal.allCases.map { "nouri.reminder.\($0.rawValue)" })
        var failed: [Meal] = []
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
            do {
                try await center.add(UNNotificationRequest(identifier: "nouri.reminder.\(meal.rawValue)", content: content, trigger: trigger))
            } catch {
                failed.append(meal)
            }
        }
        return failed
    }

    /// Fire-and-forget version for places that only need the schedule refreshed (erase, launch).
    static func refresh(for profile: Profile) {
        Task { let _: [Meal] = await reschedule(for: profile) }
    }

    @MainActor
    static func openSettings() {
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}
