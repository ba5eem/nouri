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
        // Paused: nothing is scheduled, but every reminder keeps its settings (#56).
        for meal in Meal.allCases where !profile.remindersPaused {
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
        await scheduleWater(for: profile)
        return failed
    }

    // MARK: Water (issue #49)

    /// The most water breaks a day (#57).
    static let maxWaterSlots = 6
    /// How many days ahead are scheduled. Each opening of the app rolls this forward with fresh lines.
    static let waterDays = 7

    static let waterLines = [
        "Your cells called. They’d love a splash. 💧",
        "Water you waiting for? 💧",
        "Plants drink water. You’re basically a fancy plant. 🌱",
        "Pip just did a cannonball. Your turn? A glass counts. 🐳",
        "Hydration station, next stop: you. 🚂",
        "Sip happens. Make it water.",
        "Your water bottle says it misses you.",
        "Small sip, big hero energy. 🦸",
        "Splash o’clock! 🌊",
        "Stay cool, stay wavy. 🌊",
        "A glass of water walks into a bar. The bar is you. Cheers!",
        "Fun fact: water is the original refreshing personality.",
        "Psst. The faucet is feeling ignored.",
        "Be like a fish: wet and fabulous. 🐟"
    ]

    static func waterIdentifier(day: Int, slot: Int) -> String { "nouri.water.\(day).\(slot)" }

    static var allWaterIdentifiers: [String] {
        (0..<waterDays).flatMap { day in (0..<maxWaterSlots).map { waterIdentifier(day: day, slot: $0) } }
    }

    /// Replaces the water nudges: one-off notifications for the next week, each with a random line.
    static func scheduleWater(for profile: Profile, from now: Date = .now) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: allWaterIdentifiers)
        guard profile.waterReminders, !profile.remindersPaused else { return }
        let waterTimes = Array(profile.waterTimes.prefix(maxWaterSlots))
        let calendar = Calendar.current
        var lines = waterLines.shuffled()
        for day in 0..<waterDays {
            guard let date = calendar.date(byAdding: .day, value: day, to: calendar.startOfDay(for: now)) else { continue }
            for (slot, time) in waterTimes.enumerated() {
                guard let fire = calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: date),
                      fire > now else { continue }
                if lines.isEmpty { lines = waterLines.shuffled() }
                let content = UNMutableNotificationContent()
                content.title = "Water break"
                content.body = lines.removeLast()
                content.sound = .default
                let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: waterIdentifier(day: day, slot: slot),
                                                            content: content, trigger: trigger))
            }
        }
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
