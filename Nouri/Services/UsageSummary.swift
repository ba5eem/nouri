import Foundation

/// Everything Me → Usage log shows, worked out once from the raw events (#129–#132).
/// Pure and synchronous, so it's tested without SwiftData.
struct UsageSummary {
    struct Item {
        let name: String
        let detail: String
        let date: Date
    }

    struct LoggedMeal {
        let meal: Meal
        let method: String
        let date: Date
    }

    struct Problem: Identifiable {
        let id: Int
        let headline: String
        let help: String
        let detail: String
        let date: Date
    }

    struct Day: Identifiable {
        let day: Date
        /// The meal logged most that day, or nil for a day with nothing logged.
        let meal: Meal?
        let count: Int
        var id: Date { day }
    }

    /// Food saves still standing: a "didn't eat" or an undone save isn't a meal (#129).
    let meals: [LoggedMeal]
    let skipped: Int
    let sessions: Int
    let averageSession: TimeInterval?
    let searchesTyped: Int
    let foodsPicked: Int
    let taps: [(String, Int)]
    let tabs: [(String, Int)]
    let edits: Int
    let deletions: Int
    let exports: Int
    let problems: [Problem]
    let isEmpty: Bool

    init(_ events: [UsageEvent]) {
        self.init(items: events.map { Item(name: $0.name, detail: $0.detail, date: $0.date) })
    }

    init(items: [Item]) {
        var byName: [String: [Item]] = [:]
        for item in items { byName[item.name, default: []].append(item) }
        func all(_ e: UsageLog.Event) -> [Item] { byName[e.rawValue] ?? [] }

        // Each undo cancels the latest earlier save of the same meal and kind. Newer events carry the
        // meal's day, and then only a save for that day counts, so an undo whose save has aged out of
        // the log never takes back a different day's meal (#141). Older events without a day pair as before.
        let logged = all(.mealLogged).sorted { $0.date < $1.date }
        let parts = logged.map { Self.mealParts($0.detail) }
        var cancelled = Set<Int>()
        for undo in all(.mealUndone).sorted(by: { $0.date < $1.date }) {
            let (kind, meal, day) = Self.mealParts(undo.detail)
            let match = logged.indices.last(where: { i in
                let (method, m, d) = parts[i]
                return !cancelled.contains(i) && logged[i].date <= undo.date && m == meal
                    && (method == "skipped") == (kind == "skipped")
                    && (day == nil || d == day)
            })
            if let match { cancelled.insert(match) }
        }
        var meals: [LoggedMeal] = []
        var skipped = 0
        for (i, item) in logged.enumerated() where !cancelled.contains(i) {
            let (method, raw, _) = parts[i]
            if method == "skipped" { skipped += 1; continue }
            guard let meal = Meal(rawValue: raw) else { continue }
            meals.append(LoggedMeal(meal: meal, method: method, date: item.date))
        }
        self.meals = meals
        self.skipped = skipped

        sessions = all(.sessionStart).count
        let lengths = all(.sessionEnd).compactMap { Double($0.detail) }
        averageSession = lengths.isEmpty ? nil : lengths.reduce(0, +) / Double(lengths.count)

        let searches = all(.search)
        foodsPicked = searches.filter { $0.detail == "picked" }.count
        searchesTyped = searches.count - foodsPicked

        taps = Self.ranked(all(.tap).map { Self.tapName($0.detail) })
        tabs = Self.ranked(all(.screen).map(\.detail))
        edits = all(.mealEdited).count
        deletions = all(.mealDeleted).count
        exports = all(.export).count
        problems = all(.error).sorted { $0.date > $1.date }.prefix(10).enumerated().map { i, e in
            let (headline, help) = Self.explain(e.detail)
            return Problem(id: i, headline: headline, help: help, detail: e.detail, date: e.date)
        }
        isEmpty = items.isEmpty
    }

    /// Meals by how often they were logged, most first, ties in day order.
    var mealCounts: [(Meal, Int)] {
        var counts: [Meal: Int] = [:]
        for m in meals { counts[m.meal, default: 0] += 1 }
        return Meal.allCases.compactMap { m in counts[m].map { (m, $0) } }
            .sorted { $0.1 > $1.1 }
    }

    var methods: [(String, Int)] { Self.ranked(meals.map(\.method)) }

    /// The last `count` days, oldest first, each with the meal logged most that day.
    func days(_ count: Int = 14, calendar: Calendar = .current, now: Date = .now) -> [Day] {
        let today = calendar.startOfDay(for: now)
        var byDay: [Date: [Meal]] = [:]
        for m in meals { byDay[calendar.startOfDay(for: m.date), default: []].append(m.meal) }
        return (0..<count).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let list = byDay[day] ?? []
            let top = Self.ranked(list.map(\.rawValue)).first.flatMap { Meal(rawValue: $0.0) }
            return Day(day: day, meal: top, count: list.count)
        }
    }

    // MARK: - Wording

    /// "1 min 59 s", not "1 min" (#129).
    static func duration(_ seconds: TimeInterval) -> String {
        let s = Int(seconds.rounded())
        if s < 60 { return "\(s) s" }
        return s % 60 == 0 ? "\(s / 60) min" : "\(s / 60) min \(s % 60) s"
    }

    static func methodName(_ raw: String) -> String {
        switch raw {
        case "search": return "Search"
        case "photoTag": return "Photo and tags"
        case "photoOnly": return "Photo only"
        case "memory": return "Described it"
        case "recent": return "A recent meal"
        case "usual": return "A usual meal"
        default: return "Other"
        }
    }

    static func methodIcon(_ raw: String) -> String {
        switch raw {
        case "search": return "magnifyingglass"
        case "photoTag": return "camera"
        case "photoOnly": return "photo"
        case "memory": return "text.bubble"
        case "recent": return "arrow.counterclockwise"
        case "usual": return "star"
        default: return "circle"
        }
    }

    /// Plain names for the buttons the log counts, never their code names (#130).
    static func tapName(_ raw: String) -> String {
        switch raw {
        case "add-meal": return "Add a meal"
        case "add-photo": return "Camera"
        case "water": return "Water"
        case "water-amount": return "Water, with an amount"
        default:
            if raw.hasPrefix("video:") { return "Learn: \(raw.dropFirst(6))" }
            return raw.isEmpty ? "Other" : raw
        }
    }

    /// A headline and what it meant for the person, for each kind of recorded error (#130).
    static func explain(_ detail: String) -> (String, String) {
        if detail.hasPrefix("Save failed") {
            return ("A change didn’t save", "Nouri said so at the time and didn’t keep that change. Everything saved before it is unaffected.")
        }
        if detail.hasPrefix("Food list failed") {
            return ("The food list didn’t open", "Search had no foods that time. Quitting and reopening Nouri tries again.")
        }
        if detail.hasPrefix("Saturated fat repair") {
            return ("A data repair will retry", "A one-time fix to saturated fat values couldn’t be stored. Nouri tries again next launch.")
        }
        return ("Something went wrong", "Nouri recorded this to help with bug reports.")
    }

    /// "method|meal" or "method|meal|dayKey".
    private static func mealParts(_ detail: String) -> (String, String, Int?) {
        let p = detail.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        return (p.first ?? "", p.count > 1 ? p[1] : "", p.count > 2 ? Int(p[2]) : nil)
    }

    private static func ranked(_ names: [String]) -> [(String, Int)] {
        var counts: [String: Int] = [:]
        var first: [String: Int] = [:]
        for (i, n) in names.enumerated() {
            counts[n, default: 0] += 1
            if first[n] == nil { first[n] = i }
        }
        return counts.map { ($0.key, $0.value) }
            .sorted { $0.1 != $1.1 ? $0.1 > $1.1 : first[$0.0, default: 0] < first[$1.0, default: 0] }
    }
}
