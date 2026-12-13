import Foundation
import SwiftData

/// An on-device usage log, like Portion Size's analytics dashboard. Nothing leaves the phone.
/// It writes through its own context, so logging an event never saves (or is blocked by) a half-finished meal edit (#18).
/// Searches are counted, never stored as text, and events older than `retentionDays` are removed (#29).
@MainActor
final class UsageLog {
    static let retentionDays = 180

    static let shared = UsageLog()

    enum Event: String, CaseIterable {
        case sessionStart = "Session started"
        case sessionEnd = "Session ended"
        case tap = "Tap"
        case search = "Food search"
        case error = "Error"
        case mealLogged = "Meal logged"
        /// An undone save or "didn't eat", so the dashboard stops counting it (#129).
        case mealUndone = "Meal undone"
        case mealEdited = "Meal edited"
        case mealDeleted = "Meal deleted"
        case screen = "Screen"
        case export = "Export"
    }

    private var context: ModelContext?
    private var sessionStart: Date?
    private var lastSearch = ""

    func configure(_ container: ModelContainer) {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        self.context = context
        tidy()
    }

    func record(_ event: Event, _ detail: String = "") {
        guard let context else { return }
        let item = UsageEvent(name: event.rawValue, detail: detail)
        context.insert(item)
        do { try context.save() } catch { context.delete(item) }
    }

    /// Drops old events and removes search text saved by earlier versions.
    private func tidy() {
        guard let context, let all = try? context.fetch(FetchDescriptor<UsageEvent>()) else { return }
        let cutoff = Calendar.current.date(byAdding: .day, value: -Self.retentionDays, to: .now) ?? .distantPast
        for event in all {
            if event.date < cutoff {
                context.delete(event)
            } else if event.name == Event.search.rawValue && event.detail != "picked" && event.detail != "typed" {
                event.detail = "typed"
            }
        }
        try? context.save()
    }

    func tap(_ name: String) { record(.tap, name) }
    func error(_ message: String) { record(.error, message) }
    func screen(_ name: String) { record(.screen, name) }

    /// Counts a search. Only whether a food was picked is kept, never the words typed.
    func search(_ query: String, picked: Bool = false) {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2 else { return }
        if !picked {
            guard q != lastSearch else { return }
            lastSearch = q
        }
        record(.search, picked ? "picked" : "typed")
    }

    /// "method|meal|dayKey". The day lets an undo find its own save, not the same meal on another day (#141).
    func mealLogged(_ meal: Meal, method: String, day: Date) {
        record(.mealLogged, "\(method)|\(meal.rawValue)|\(CivilDay.key(for: day))")
    }

    /// Undoes the latest `mealLogged` for that meal on that day: a food save, or with `skipped` a "didn't eat".
    func mealUndone(_ meal: Meal, dayKey: Int, skipped: Bool = false) {
        record(.mealUndone, "\(skipped ? "skipped" : "")|\(meal.rawValue)|\(dayKey)")
    }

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

    /// Every event, newest first (read from the log's own context).
    func events() -> [UsageEvent] {
        guard let context else { return [] }
        let all = (try? context.fetch(FetchDescriptor<UsageEvent>())) ?? []
        return all.sorted { $0.date > $1.date }
    }

    func clear() {
        guard let context else { return }
        try? context.delete(model: UsageEvent.self)
        try? context.save()
    }
}
