import Foundation
import SwiftData

/// An on-device usage log, like Portion Size's analytics dashboard. Nothing leaves the phone.
@MainActor
final class UsageLog {
    static let shared = UsageLog()

    enum Event: String, CaseIterable {
        case sessionStart = "Session started"
        case sessionEnd = "Session ended"
        case tap = "Tap"
        case search = "Food search"
        case error = "Error"
        case mealLogged = "Meal logged"
        case mealEdited = "Meal edited"
        case mealDeleted = "Meal deleted"
        case screen = "Screen"
        case export = "Export"
    }

    private var context: ModelContext?
    private var sessionStart: Date?
    private var lastSearch = ""

    func configure(_ context: ModelContext) { self.context = context }

    func record(_ event: Event, _ detail: String = "") {
        guard let context else { return }
        context.insert(UsageEvent(name: event.rawValue, detail: detail))
        try? context.save()
    }

    func tap(_ name: String) { record(.tap, name) }
    func error(_ message: String) { record(.error, message) }
    func screen(_ name: String) { record(.screen, name) }

    func search(_ query: String) {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2, q != lastSearch else { return }
        lastSearch = q
        record(.search, q)
    }

    func mealLogged(_ meal: Meal, method: String) { record(.mealLogged, "\(method)|\(meal.rawValue)") }

    func startSession() {
        guard sessionStart == nil else { return }
        sessionStart = .now
        record(.sessionStart)
    }

    func endSession() {
        guard let start = sessionStart else { return }
        sessionStart = nil
        record(.sessionEnd, String(Int(Date.now.timeIntervalSince(start))))
    }

    func clear() {
        guard let context else { return }
        try? context.delete(model: UsageEvent.self)
        try? context.save()
    }
}
