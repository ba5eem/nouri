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

    /// Where requests go. Tests swap in a fake.
    @MainActor static var center: NotificationScheduling = UNUserNotificationCenter.current()

    @MainActor private static var queue: Task<[Meal], Never>?
    @MainActor private static var generation = 0

    /// Replaces Nouri's pending reminders, meals and water. Returns the meals whose reminder couldn't be scheduled.
    ///
    /// Replacements run one at a time, and the latest settings win (#66): a newer call waits for the one in progress,
    /// which stops adding as soon as it knows it's out of date, and then the newer call clears and schedules afresh.
    @MainActor @discardableResult
    static func reschedule(for profile: Profile) async -> [Meal] {
        generation += 1
        let mine = generation
        let previous = queue
        let task = Task { @MainActor () -> [Meal] in
            _ = await previous?.value
            guard mine == generation else { return [] }  // a newer call will do the work
            return await replaceAll(for: profile, generation: mine)
        }
        queue = task
        return await task.value
    }

    @MainActor
    private static func replaceAll(for profile: Profile, generation mine: Int) async -> [Meal] {
        center.removePendingNotificationRequests(withIdentifiers: Meal.allCases.map { "nouri.reminder.\($0.rawValue)" }
                                                   + allWaterIdentifiers + legacyWaterIdentifiers)
        var failed: [Meal] = []
        // Paused: nothing is scheduled, but every reminder keeps its settings (#56).
        for meal in Meal.allCases where !profile.remindersPaused {
            let reminder = profile.reminder(for: meal)
            guard reminder.enabled else { continue }
            guard mine == generation else { return failed }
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
        for request in waterRequests(for: profile) {
            guard mine == generation else { return failed }
            try? await center.add(request)
        }
        return failed
    }

    // MARK: Water (issue #49)

    /// The most water breaks a day (#57).
    static let maxWaterSlots = 6
    /// Water breaks repeat weekly, one set per weekday, so they never run out (#67) and each day of the week
    /// has its own jokes. Opening the app reshuffles them.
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

    /// `weekday` is 1 (Sunday) to 7.
    static func waterIdentifier(day weekday: Int, slot: Int) -> String { "nouri.water.\(weekday).\(slot)" }

    static var allWaterIdentifiers: [String] {
        (1...waterDays).flatMap { day in (0..<maxWaterSlots).map { waterIdentifier(day: day, slot: $0) } }
    }

    /// Day 0 was used by the earlier one-week schedule; cleared so nothing old lingers.
    static var legacyWaterIdentifiers: [String] { (0..<maxWaterSlots).map { waterIdentifier(day: 0, slot: $0) } }

    /// Weekly repeating water breaks with shuffled jokes; empty when they're off or paused.
    static func waterRequests(for profile: Profile) -> [UNNotificationRequest] {
        guard profile.waterReminders, !profile.remindersPaused else { return [] }
        let times = Array(profile.waterTimes.prefix(maxWaterSlots))
        var lines = waterLines.shuffled()
        var requests: [UNNotificationRequest] = []
        for weekday in 1...waterDays {
            for (slot, time) in times.enumerated() {
                if lines.isEmpty { lines = waterLines.shuffled() }
                let content = UNMutableNotificationContent()
                content.title = "Water break"
                content.body = lines.removeLast()
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(
                    dateMatching: DateComponents(hour: time.hour, minute: time.minute, weekday: weekday), repeats: true)
                requests.append(UNNotificationRequest(identifier: waterIdentifier(day: weekday, slot: slot),
                                                      content: content, trigger: trigger))
            }
        }
        return requests
    }

    /// Fire-and-forget version for places that only need the schedule refreshed (erase, launch, restore).
    @MainActor
    static func refresh(for profile: Profile) {
        Task { @MainActor in let _: [Meal] = await reschedule(for: profile) }
    }

    @MainActor
    static func openSettings() {
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

/// The part of the notification center Nouri uses, so tests can check the schedule without iOS.
protocol NotificationScheduling: AnyObject {
    func add(_ request: UNNotificationRequest) async throws
    func removePendingNotificationRequests(withIdentifiers identifiers: [String])
}

extension UNUserNotificationCenter: NotificationScheduling {}
